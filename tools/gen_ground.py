"""땅 장식 생성기.

땅과 발판의 몸통은 셰이더(shaders/terrain.gdshader)가 칸 지도로 그리고,
여기서는 그 위에 띄엄띄엄 붙일 작은 그림만 만든다. 테마마다 128x64 한 장 (16x16 칸, 8열 4행).
  0행 윗면 위: 맨 아래 줄이 땅 바로 위 공기. 풀, 돌, 떨어진 잎.
  1행 윗면 속: 맨 위 줄이 땅 표면. 붓선(위 2~3줄) 아래로 뿌리, 묻힌 돌, 금.
  2행 천장 아래: 맨 위 줄이 천장. 늘어진 뿌리, 이끼, 거미줄.
  3행 발판: 외톨이, 왼끝, 가운데 둘, 오른끝. 위 5줄이 밟는 면.
그리고 숨은 가시(spikes.png, 16x16)도 여기서 만든다.

값은 회색조 밝기 (255 먹선, 낮을수록 어두운 면). 투명한 곳은 그리지 않은 곳.

실행: python3 tools/gen_ground.py [미리보기 폴더]
"""
import math

from PIL import Image

from art_common import out_path, preview, rng_for

T = 16
THEMES = ["bamboo", "village", "temple", "tower"]
LINE = 255      # 먹선
GRASS = 205     # 풀잎 밑동
TIP = 150       # 풀잎 끝
ROOT = 120      # 땅속 뿌리
DIM = 60        # 어두운 면


class Bit:
    """16x16 작은 그림. 칸마다 밝기 하나, 비어 있으면 None."""

    def __init__(self, w=T, h=T):
        self.w, self.h = w, h
        self.v = [[None] * w for _ in range(h)]

    def put(self, x, y, lum, keep_brighter=True):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            cur = self.v[y][x]
            if cur is None or not keep_brighter or lum > cur:
                self.v[y][x] = int(max(0, min(255, lum)))

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.v[y][x]
        return None

    def line(self, x0, y0, x1, y1, lum, lum1=None):
        """한 픽셀 선. lum1 을 주면 끝으로 갈수록 그 밝기로 바뀐다."""
        x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for k in range(n + 1):
            t = k / n
            v = lum if lum1 is None else lum + (lum1 - lum) * t
            self.put(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, v)

    def path(self, pts, lum, lum1=None):
        total = len(pts) - 1
        for i in range(total):
            a = lum if lum1 is None else lum + (lum1 - lum) * i / total
            b = lum if lum1 is None else lum + (lum1 - lum) * (i + 1) / total
            self.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], a, b)

    def shape(self, inside, edge, fill, light=None, open_bottom=False):
        """inside(x, y) 로 정한 모양: 둘레는 edge, 안은 fill, 둘레 바로 아래 줄은 light (위에서 받는 빛)."""
        mask = [[inside(x + 0.5, y + 0.5) for x in range(self.w)] for y in range(self.h)]

        def m(x, y):
            if y >= self.h and open_bottom:
                return True
            return 0 <= x < self.w and 0 <= y < self.h and mask[y][x]

        for y in range(self.h):
            for x in range(self.w):
                if not mask[y][x]:
                    continue
                if not (m(x - 1, y) and m(x + 1, y) and m(x, y - 1) and m(x, y + 1)):
                    self.put(x, y, edge, keep_brighter=False)
                elif light is not None and not m(x, y - 2):
                    self.put(x, y, light, keep_brighter=False)
                else:
                    self.put(x, y, fill, keep_brighter=False)

    def stamp(self, rows, x0, y0, legend):
        """글자 그림을 찍는다. legend: 글자 → 밝기 (없는 글자는 건너뜀)."""
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch in legend:
                    self.put(x0 + i, y0 + j, legend[ch], keep_brighter=False)

    def image(self):
        img = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        px = img.load()
        for y in range(self.h):
            for x in range(self.w):
                v = self.v[y][x]
                if v is not None:
                    px[x, y] = (v, v, v, 255)
        return img


def ellipse(cx, cy, rx, ry):
    return lambda x, y: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0


def polygon(pts):
    def inside(x, y):
        hit = False
        n = len(pts)
        for i in range(n):
            x1, y1 = pts[i]
            x2, y2 = pts[(i + 1) % n]
            if (y1 > y) != (y2 > y) and x < x1 + (y - y1) * (x2 - x1) / (y2 - y1):
                hit = not hit
        return hit
    return inside


def union(*fns):
    return lambda x, y: any(f(x, y) for f in fns)


# ---------------------------------------------------------------- 공통 그림 조각

def tuft(b, rng, cx, n, hmin, hmax, spread, base=GRASS, tip=TIP):
    """풀 한 무더기: 가운데는 곧게, 바깥 잎은 바깥으로 휜다."""
    for i in range(n):
        side = (i - (n - 1) / 2.0) / max(1.0, (n - 1) / 2.0)
        x0 = cx + side * spread / 2.0 + rng.uniform(-0.4, 0.4)
        h = rng.randint(hmin, hmax)
        if abs(side) < 0.4:
            h = min(hmax + 1, h + 1)
        lean = side * rng.uniform(0.9, 1.5) + rng.uniform(-0.3, 0.3)
        for k in range(h):
            t = k / max(1, h - 1)
            x = x0 + lean * (t ** 1.7) * h / 3.0
            b.put(x, 15 - k, base + (tip - base) * t)


def pebble(b, cx, cy, rx, ry, edge=190, fill=46, light=110):
    b.shape(ellipse(cx, cy, rx, ry), edge, fill, light)


def leaf_shape(x0, y0, ang, length, width):
    """뾰족한 잎 하나의 다각형 (밑동 x0,y0 에서 ang 방향)."""
    ca, sa = math.cos(ang), math.sin(ang)
    px_, py_ = -sa, ca

    def at(t, s):
        return (x0 + ca * length * t + px_ * s, y0 + sa * length * t + py_ * s)

    return polygon([at(0, 0), at(0.35, width / 2), at(1.0, 0), at(0.35, -width / 2)])


def roots_down(b, rng, x, y, length, dx, lum=ROOT, end=40, branch=0.18):
    """땅속으로 뻗는 뿌리: 아래로 가며 옆으로 비틀리고 가끔 갈라진다."""
    x, y = float(x), float(y)
    for k in range(length):
        t = k / max(1, length - 1)
        b.put(x, y, lum + (end - lum) * t)
        y += 1
        if rng.random() < 0.5:
            x += dx if rng.random() < 0.75 else -dx
        if length > 4 and rng.random() < branch:
            roots_down(b, rng, x - dx, y, length // 2, -dx, lum + (end - lum) * t, end, 0.0)


def hanging(b, rng, x, length, lum=150, end=80, kink=0.3):
    """천장에서 늘어진 실뿌리 한 가닥."""
    x = float(x)
    for y in range(length):
        t = y / max(1, length - 1)
        b.put(x, y, lum + (end - lum) * t)
        if rng.random() < kink:
            x += rng.choice((-1, 1))


def moss(b, rng, x0, x1, base_y, top, edge=185, fill=70, ceiling=False):
    """작은 둥근 덩이를 이어 붙인 이끼. ceiling 이면 아래로 늘어진다."""
    blobs = []
    x = x0
    while x <= x1:
        r = rng.uniform(1.2, 2.2)
        h = rng.uniform(0.6, 1.0) * top
        blobs.append(ellipse(x, base_y + (h - r) if ceiling else base_y - (h - r), r, r * 0.9))
        x += rng.uniform(1.4, 2.4)
    b.shape(union(*blobs), edge, fill, None, open_bottom=not ceiling)
    for _ in range(3):
        xx = rng.randint(x0, x1)
        yy = base_y + 1 if ceiling else base_y - 1
        if b.get(xx, yy) == fill:
            b.put(xx, yy, 115, keep_brighter=False)


# ---------------------------------------------------------------- 대숲

def bamboo_top(i):
    rng = rng_for("ground", "bamboo", 0, i)
    b = Bit()
    if i == 0:
        tuft(b, rng, 7, 4, 2, 4, 4)
    elif i == 1:
        tuft(b, rng, 8, 8, 3, 7, 8)
    elif i == 2:
        # 떨어진 댓잎 두 장
        b.shape(leaf_shape(2, 15, -0.12, 9, 2.6), 185, 55)
        b.shape(leaf_shape(13, 15, math.pi + 0.35, 7, 2.4), 170, 50)
    elif i == 3:
        pebble(b, 7.5, 15.6, 3.6, 2.6)
        tuft(b, rng, 12, 3, 2, 4, 2)
    elif i == 4:
        # 죽순: 겹겹이 싼 껍질이 뾰족하게
        b.shape(polygon([(5.0, 16.0), (11.0, 16.0), (8.6, 7.5), (8.0, 5.0), (7.4, 7.5)]), 200, 52, 95, open_bottom=True)
        for y, (xa, xb) in ((13, (6, 9)), (10, (7, 9))):
            b.line(xa, y + 1, xb, y, 150)
        tuft(b, rng, 12, 2, 1, 3, 2)
    elif i == 5:
        # 낮은 풀포기: 잎 세 장이 벌어진다
        for ang, ln in ((-2.5, 7), (-1.7, 8), (-0.7, 7)):
            b.shape(leaf_shape(8, 15.5, ang, ln, 2.4), 180, 50)
        b.put(8, 15, 200)
    elif i == 6:
        # 떨어진 잔가지
        b.path([(1, 15), (6, 14), (11, 14), (15, 13)], 175)
        b.line(6, 14, 8, 12, 150)
        b.line(11, 14, 12, 12, 140)
        b.put(12, 11, 150)
    else:
        pebble(b, 4.5, 15.7, 2.2, 1.7, 175, 40, 95)
        pebble(b, 9.5, 15.8, 1.6, 1.3, 160, 40, 90)
        tuft(b, rng, 13, 2, 1, 3, 1)
    return b


def bamboo_inside(i):
    rng = rng_for("ground", "bamboo", 1, i)
    b = Bit()
    if i in (0, 1, 5):
        roots_down(b, rng, 5 + i, 3, 10 - i, 1 if i != 1 else -1)
        if i == 5:
            pebble(b, 11.5, 8.5, 2.6, 1.8, 105, 28, 60)
    elif i in (2, 4):
        pebble(b, 6.5, 7.0, 3.2, 2.0, 110, 30, 65)
        if i == 4:
            pebble(b, 11.5, 10.5, 1.8, 1.3, 95, 26, 55)
    elif i == 3:
        # 땅속줄기: 마디 진 가로 줄기와 실뿌리
        b.line(0, 6, 15, 7, 110)
        for x in (4, 10):
            b.line(x, 5, x, 7, 135)
            roots_down(b, rng, x, 8, 4, 1, 85, 35, 0.0)
    elif i == 6:
        roots_down(b, rng, 3, 3, 6, 1, 105)
        roots_down(b, rng, 12, 3, 8, -1, 115)
    else:
        b.line(2, 9, 6, 9, 80)
        b.line(9, 11, 14, 10, 70)
    return b


def bamboo_ceiling(i):
    rng = rng_for("ground", "bamboo", 2, i)
    b = Bit()
    if i in (0, 3, 6):
        for x, ln in ((4, 7 + i // 3), (7, 11 - i // 3), (11, 5 + i // 2)):
            hanging(b, rng, x, ln)
    elif i in (1, 4):
        moss(b, rng, 3, 12, 0, 3.0, ceiling=True)
        hanging(b, rng, 6, 6, 130)
    elif i == 2:
        # 덩굴: 늘어진 줄기에 작은 잎
        hanging(b, rng, 8, 12, 150, 110, 0.15)
        for y, d in ((3, -1), (6, 1), (9, -1)):
            b.shape(leaf_shape(8 + d, y, math.pi / 2 + d * 0.9, 4, 2.2), 160, 50)
    elif i == 5:
        hanging(b, rng, 9, 9)
    else:
        moss(b, rng, 5, 10, 0, 2.2, ceiling=True)
    return b


def bamboo_plank(kind):
    """대나무 장대 두 개를 엮은 발판. kind: 0 외톨이, 1 왼끝, 2·3 가운데, 4 오른끝."""
    b = Bit()
    left = kind in (0, 1)
    right = kind in (0, 4)
    x0 = 1 if left else 0
    x1 = 14 if right else 15
    for x in range(x0, x1 + 1):
        b.put(x, 0, LINE)
        b.put(x, 1, 120)
        b.put(x, 2, 150)   # 두 장대 사이 금
        b.put(x, 3, 62)
        b.put(x, 4, 180)
    # 마디: 장대마다 자리가 엇갈린다
    for x in ((5, 12) if kind in (2, 0) else (3, 10)):
        if x0 < x < x1:
            b.put(x, 1, 200)
            b.put(x, 3, 170)
    # 끝은 비스듬히 자른 단면과 새끼줄 매듭
    for edge_x, step in ((x0, 1), (x1, -1)):
        if (step == 1 and left) or (step == -1 and right):
            for y in range(5):
                b.put(edge_x, y, LINE if y != 2 else 190, keep_brighter=False)
            for k in range(3):
                bx = edge_x + step * (2 + k)
                b.put(bx, k + 1, 230, keep_brighter=False)
                b.put(bx, k, 100, keep_brighter=False)
            hx = edge_x + step * 3
            b.line(hx, 5, hx - step, 8, 150, 100)
            b.line(hx + step, 5, hx + step, 7, 140, 100)
    return b


# ---------------------------------------------------------------- 마을

def village_top(i):
    rng = rng_for("ground", "village", 0, i)
    b = Bit()
    if i in (0, 6):
        tuft(b, rng, 7, 4, 2, 4, 4)
        if i == 6:
            pebble(b, 13.5, 15.6, 2.0, 1.6, 170, 40, 90)
    elif i == 1:
        tuft(b, rng, 8, 6, 4, 8, 7, 195, 130)
    elif i == 2:
        pebble(b, 5.0, 15.6, 3.0, 2.2)
        pebble(b, 10.5, 15.8, 1.8, 1.4, 165, 40, 90)
    elif i == 3:
        # 흩어진 짚 오라기
        b.line(1, 15, 7, 13, 175)
        b.line(4, 15, 11, 15, 160)
        b.line(9, 14, 14, 12, 150)
    elif i == 4:
        # 깨진 기와 조각: 둥글게 휜 얇은 판
        b.shape(polygon([(3.0, 16.0), (4.0, 13.2), (8.0, 12.0), (12.0, 13.2), (13.0, 16.0), (11.0, 16.0), (10.5, 14.3), (8.0, 13.6), (5.5, 14.3), (5.0, 16.0)]), 195, 55, None, open_bottom=True)
    elif i == 5:
        # 민들레: 가는 꽃대 끝에 둥근 솜털
        b.path([(8, 15), (8, 11), (9, 7)], 170, 150)
        b.shape(ellipse(9.0, 5.5, 2.2, 2.2), 150, 60)
        b.put(9, 5, 140)
        tuft(b, rng, 6, 3, 1, 3, 3)
    elif i == 7:
        # 토끼풀 잎
        for cx, cy in ((5.5, 14.0), (8.0, 13.0), (10.5, 14.0)):
            b.shape(ellipse(cx, cy, 1.6, 1.4), 170, 55)
        b.line(8, 14, 8, 15, 150)
    return b


def village_inside(i):
    rng = rng_for("ground", "village", 1, i)
    b = Bit()
    if i in (0, 5):
        pebble(b, 7.5, 8.5, 4.0, 2.6, 115, 30, 70)
    elif i in (1, 4, 7):
        roots_down(b, rng, 6 + i % 3, 3, 9 - i % 3, 1 if i != 4 else -1, 105)
    elif i == 2:
        # 묻힌 옹기 조각
        b.path([(3, 9), (5, 7), (9, 6), (12, 7)], 120)
        b.path([(4, 10), (6, 8), (9, 7), (11, 8)], 70)
    elif i == 3:
        for cx, cy in ((4, 6), (7, 8), (11, 6), (13, 9)):
            b.put(cx, cy, 95)
            b.put(cx + 1, cy, 60)
    else:
        b.path([(1, 7), (5, 8), (8, 7), (12, 9), (15, 9)], 70)
    return b


def village_ceiling(i):
    rng = rng_for("ground", "village", 2, i)
    b = Bit()
    if i in (0, 2, 5):
        for x, ln in ((5, 6 + i), (9, 9 - i // 2)):
            hanging(b, rng, x, ln, 140)
    elif i in (1, 6):
        # 늘어진 짚
        for x in (4, 6, 9, 11):
            b.line(x, 0, x + rng.choice((-1, 0, 1)), rng.randint(3, 6), 150, 100)
    elif i == 3:
        moss(b, rng, 4, 11, 0, 2.4, 160, 55, ceiling=True)
    else:
        hanging(b, rng, 8, 7, 130)
    return b


def village_plank(kind):
    """널빤지 발판: 나뭇결, 끝마다 못 두 개."""
    b = Bit()
    left = kind in (0, 1)
    right = kind in (0, 4)
    x0 = 1 if left else 0
    x1 = 14 if right else 15
    rng = rng_for("plank", "village", kind)
    for x in range(x0, x1 + 1):
        b.put(x, 0, LINE)
        b.put(x, 1, 95)
        b.put(x, 2, 48)
        b.put(x, 3, 44)
        b.put(x, 4, 170)
    gx = rng.randint(2, 6)
    b.line(max(x0 + 1, gx), 2, min(x1 - 1, gx + 6), 2, 92)
    b.line(max(x0 + 1, gx + 4), 3, min(x1 - 1, gx + 9), 3, 78)
    if kind == 3:
        b.line(7, 1, 7, 3, 150)   # 널 이음매
    for edge_x, step, on in ((x0, 1, left), (x1, -1, right)):
        if on:
            for y in range(5):
                b.put(edge_x, y, LINE, keep_brighter=False)
            b.put(edge_x + step * 2, 2, 230, keep_brighter=False)
            # 끝에 매단 새끼줄
            b.line(edge_x + step * 3, 5, edge_x + step * 3, 7, 140, 90)
    return b


# ---------------------------------------------------------------- 절

def temple_top(i):
    rng = rng_for("ground", "temple", 0, i)
    b = Bit()
    if i in (0, 7):
        moss(b, rng, 3, 12 if i == 0 else 14, 16, 3.0 if i == 0 else 2.0)
    elif i == 1:
        moss(b, rng, 4, 9, 16, 2.4)
        tuft(b, rng, 11, 3, 2, 4, 2)
    elif i == 2:
        # 흩어진 솔잎
        for x, y, d in ((2, 15, 1), (5, 14, -1), (8, 15, 1), (11, 14, 1), (13, 15, -1)):
            b.line(x, y, x + 2 * d, y - 1, 160)
    elif i == 3:
        # 솔방울: 비늘이 엇갈린 작은 덩이
        b.shape(ellipse(8.0, 13.6, 2.4, 2.6), 195, 55)
        for y, xs in ((12, (7, 9)), (14, (8,))):
            for x in xs:
                b.put(x, y, 140, keep_brighter=False)
    elif i == 4:
        # 떨어진 단풍잎 둘
        leaf = ["..#..", "#.#.#", ".###.", "..#.."]
        b.stamp(leaf, 2, 12, {"#": 175})
        b.stamp(leaf, 9, 12, {"#": 150})
        b.put(4, 15, 120)
        b.put(11, 15, 110)
    elif i == 5:
        b.shape(polygon([(4.0, 16.0), (5.0, 13.0), (9.0, 12.5), (11.0, 16.0)]), 190, 50, 100, open_bottom=True)
    else:
        tuft(b, rng, 8, 4, 1, 3, 3, 185, 130)
    return b


def temple_inside(i):
    rng = rng_for("ground", "temple", 1, i)
    b = Bit()
    if i in (0, 3, 7):
        # 위에서 아래로 갈라진 금
        x = 5 + i
        y = 3
        pts = [(x, 2)]
        while y < 12 - (i // 3):
            x += rng.choice((-1, 0, 1))
            pts.append((x, y))
            y += rng.randint(1, 2)
        b.path(pts, 140, 70)
    elif i in (1, 4):
        # 윗모서리에서 흘러내린 이끼
        for x in range(3, 13):
            ln = rng.choice((0, 1, 1, 2, 3)) if i == 1 else rng.choice((0, 0, 1, 2))
            for y in range(3, 3 + ln):
                b.put(x, y, 105 - (y - 3) * 15)
    elif i == 2:
        # 연꽃잎 돋을새김
        b.path([(4, 10), (5, 7), (8, 5), (11, 7), (12, 10)], 115)
        b.path([(6, 10), (8, 7), (10, 10)], 95)
        b.line(4, 10, 12, 10, 85)
    elif i == 5:
        # 물빠짐 구멍
        b.shape(polygon([(6.0, 6.0), (10.0, 6.0), (10.0, 9.0), (6.0, 9.0)]), 120, 4)
    else:
        for cx, cy in ((5, 6), (10, 8)):
            b.shape(ellipse(cx + 0.5, cy + 0.5, 1.7, 1.4), 95, 30)
    return b


def temple_ceiling(i):
    rng = rng_for("ground", "temple", 2, i)
    b = Bit()
    if i in (0, 3, 5):
        moss(b, rng, 3, 12, 0, 2.8, 170, 60, ceiling=True)
        if i != 0:
            hanging(b, rng, 5 + i, 5 + i // 2, 130, 70)
    elif i in (1, 6):
        # 석회가 흘러 굳은 작은 고드름
        for x, ln in ((5, 4), (9, 6), (12, 3)):
            b.shape(polygon([(x - 1.0, 0.0), (x + 2.0, 0.0), (x + 0.5, float(ln))]), 160, 50)
    elif i == 2:
        hanging(b, rng, 8, 10, 140, 70)
    else:
        moss(b, rng, 6, 10, 0, 2.0, 160, 55, ceiling=True)
    return b


def temple_plank(kind):
    """단청 무늬를 그린 나무 들보."""
    b = Bit()
    left = kind in (0, 1)
    right = kind in (0, 4)
    x0 = 1 if left else 0
    x1 = 14 if right else 15
    for x in range(x0, x1 + 1):
        b.put(x, 0, LINE)
        b.put(x, 1, 60)
        b.put(x, 2, 40)
        b.put(x, 3, 60)
        b.put(x, 4, 175)
        # 마름모를 이은 단청 띠
        if (x + 1) % 8 in (0, 4):
            b.put(x, 2, 165, keep_brighter=False)
        elif (x + 1) % 8 in (1, 3, 5, 7):
            b.put(x, 1 if (x + 1) % 8 in (1, 7) else 3, 120, keep_brighter=False)
            b.put(x, 3 if (x + 1) % 8 in (1, 7) else 1, 120, keep_brighter=False)
    for edge_x, step, on in ((x0, 1, left), (x1, -1, right)):
        if on:
            # 쇠로 감싼 끝
            for y in range(5):
                b.put(edge_x, y, LINE, keep_brighter=False)
                b.put(edge_x + step, y, 200, keep_brighter=False)
                b.put(edge_x + step * 2, y, 70, keep_brighter=False)
            b.put(edge_x + step, 2, 90, keep_brighter=False)
    return b


# ---------------------------------------------------------------- 종루

def tower_top(i):
    rng = rng_for("ground", "tower", 0, i)
    b = Bit()
    if i in (0, 7):
        for x, y, d in ((3, 15, 1), (7, 15, -1), (10, 14, 1)):
            b.line(x, y, x + 2 * d, y, 150)
            b.put(x + d, y - 1 if i == 7 else y, 120)
    elif i == 1:
        # 녹아내린 초 토막
        b.shape(polygon([(6.0, 16.0), (6.0, 11.0), (9.0, 11.0), (9.0, 16.0)]), 195, 60, 110, open_bottom=True)
        b.put(9, 12, 170)
        b.put(10, 15, 150)
        b.line(5, 15, 10, 15, 150)
        b.put(7, 10, 120)
    elif i == 2:
        # 땅에 떨어진 밧줄 토막
        for x in range(2, 14):
            y = 15 if (x // 3) % 2 == 0 else 14
            b.put(x, y, 175 if x % 2 == 0 else 120)
    elif i == 3:
        # 찢어진 부적 종이
        b.shape(polygon([(4.0, 16.0), (5.0, 13.0), (11.0, 13.4), (12.0, 16.0)]), 180, 70, None, open_bottom=True)
        b.path([(6, 15), (7, 14), (8, 15), (9, 14)], 130)
    elif i == 4:
        for x in range(2, 14, 3):
            b.line(x, 15, x + 1, 14 + (x % 2), 140)
    elif i == 5:
        # 공양 그릇
        b.shape(polygon([(4.0, 12.0), (12.0, 12.0), (10.5, 15.0), (9.0, 16.0), (7.0, 16.0), (5.5, 15.0)]), 195, 55, 100, open_bottom=True)
    else:
        b.line(5, 15, 10, 14, 180)
        b.put(4, 15, 200)
    return b


def tower_inside(i):
    rng = rng_for("ground", "tower", 1, i)
    b = Bit()
    if i in (0, 4, 7):
        # 옹이
        cx, cy = 7.5 + (i % 3), 8.0 if i != 4 else 6.5
        b.shape(ellipse(cx, cy, 3.2 if i != 4 else 2.2, 1.8), 115, 20)
        b.put(cx, cy, 80)
    elif i == 1:
        # 쇠 띠쇠와 못
        b.shape(polygon([(3.0, 5.0), (13.0, 5.0), (13.0, 9.0), (3.0, 9.0)]), 130, 35)
        b.put(5, 7, 200, keep_brighter=False)
        b.put(11, 7, 200, keep_brighter=False)
    elif i == 2:
        # 그을린 자국
        for y in range(4, 11):
            for x in range(3, 13):
                if ((x - 8) / 5.0) ** 2 + ((y - 7) / 3.4) ** 2 < 1.0 - rng.random() * 0.4:
                    b.put(x, y, 6, keep_brighter=False)
    elif i == 3:
        for x in (3, 8, 13):
            b.put(x, 5, 190)
    elif i == 5:
        # 결 따라 쪼개진 금
        b.path([(1, 8), (4, 8), (6, 9), (10, 9), (12, 10), (15, 10)], 120, 70)
    else:
        b.line(0, 6, 15, 6, 120)
        b.line(0, 8, 15, 8, 120)
        for x in (3, 9, 14):
            b.put(x, 7, 200)
    return b


def tower_ceiling(i):
    rng = rng_for("ground", "tower", 2, i)
    b = Bit()
    if i in (0, 4):
        # 거미줄: 천장 두 점에서 늘어진 그물
        a, c, tip = (2, 0), (13, 0), (8, 9 if i == 0 else 7)
        b.line(a[0], a[1], tip[0], tip[1], 120)
        b.line(c[0], c[1], tip[0], tip[1], 120)
        b.line(8, 0, tip[0], tip[1], 110)
        for k, y in enumerate((2, 4, 6)):
            if y >= tip[1]:
                break
            w = (tip[1] - y) * 0.65
            b.path([(8 - w, y), (8, y + 1), (8 + w, y)], 90)
    elif i in (1, 5):
        # 매달린 부적
        b.line(8, 0, 8, 2, 140)
        b.shape(polygon([(6.0, 3.0), (10.0, 3.0), (10.0, 10.0), (6.0, 10.0)]), 185, 60)
        b.path([(7, 5), (9, 6), (7, 7), (9, 8)], 135)
    elif i == 2:
        # 늘어진 밧줄 끝
        for y in range(0, 11):
            b.put(8 + (1 if y % 4 == 2 else 0), y, 170 if y % 2 == 0 else 120)
        b.line(7, 11, 9, 11, 150)
        b.line(7, 12, 7, 13, 110)
        b.line(9, 12, 10, 13, 110)
    elif i == 3:
        hanging(b, rng, 6, 4, 110, 70)
    else:
        b.line(4, 0, 4, 2, 120)
        b.line(11, 0, 11, 3, 120)
    return b


def tower_plank(kind):
    """종루 들보: 못 박은 굵은 나무, 끝은 쇠띠."""
    b = Bit()
    left = kind in (0, 1)
    right = kind in (0, 4)
    x0 = 1 if left else 0
    x1 = 14 if right else 15
    for x in range(x0, x1 + 1):
        b.put(x, 0, LINE)
        b.put(x, 1, 90)
        b.put(x, 2, 45)
        b.put(x, 3, 55)
        b.put(x, 4, 185)
    for x in ((4, 12) if kind in (2, 0) else (8,)):
        if x0 < x < x1:
            b.put(x, 2, 210, keep_brighter=False)
    b.line(max(x0 + 1, 2), 3, min(x1 - 1, 7), 3, 80)
    for edge_x, step, on in ((x0, 1, left), (x1, -1, right)):
        if on:
            for y in range(5):
                b.put(edge_x, y, LINE, keep_brighter=False)
                b.put(edge_x + step * 2, y, 160, keep_brighter=False)
            # 들보를 받치는 쇠 갈고리
            b.line(edge_x + step * 2, 5, edge_x + step * 2, 7, 170)
            b.put(edge_x + step * 3, 7, 170)
    return b


# ---------------------------------------------------------------- 가시

def spikes():
    """끝을 비스듬히 깎은 죽창 넷. 땅에 박힌 자리는 흙이 살짝 덮는다."""
    b = Bit()
    for x, h, cut in ((1, 9, 1), (5, 12, -1), (9, 8, 1), (12, 11, -1)):
        top = 15 - h
        for y in range(top, 16):
            b.put(x, y, LINE, keep_brighter=False)
            b.put(x + 2, y, LINE, keep_brighter=False)
            b.put(x + 1, y, 70, keep_brighter=False)
        # 비스듬히 깎은 끝: 한쪽이 길다
        hi = x if cut == 1 else x + 2
        lo = x + 2 if cut == 1 else x
        b.put(hi, top - 2, LINE, keep_brighter=False)
        b.put(hi, top - 1, LINE, keep_brighter=False)
        b.put(x + 1, top - 1, 220, keep_brighter=False)
        b.put(lo, top, LINE, keep_brighter=False)
        b.put(x + 1, top + 4, 160, keep_brighter=False)   # 마디
    for x in range(0, 16):
        b.put(x, 15, LINE, keep_brighter=False)
    return b


DRAW = {
    "bamboo": (bamboo_top, bamboo_inside, bamboo_ceiling, bamboo_plank),
    "village": (village_top, village_inside, village_ceiling, village_plank),
    "temple": (temple_top, temple_inside, temple_ceiling, temple_plank),
    "tower": (tower_top, tower_inside, tower_ceiling, tower_plank),
}


def build():
    out = {}
    for theme in THEMES:
        top, inside, ceiling, plank = DRAW[theme]
        atlas = Image.new("RGBA", (T * 8, T * 4), (0, 0, 0, 0))
        for i in range(8):
            atlas.paste(top(i).image(), (i * T, 0))
            atlas.paste(inside(i).image(), (i * T, T))
            atlas.paste(ceiling(i).image(), (i * T, 2 * T))
        for kind in range(5):
            atlas.paste(plank(kind).image(), (kind * T, 3 * T))
        atlas.save(out_path("tiles", "ground_%s.png" % theme))
        out["ground_" + theme] = atlas
    img = spikes().image()
    img.save(out_path("sprites", "spikes.png"))
    out["spikes"] = img
    return out


if __name__ == "__main__":
    import sys
    imgs = build()
    if len(sys.argv) > 1:
        for name, img in imgs.items():
            preview(img, "%s/%s_preview.png" % (sys.argv[1], name), 6)
    print("ground done")
