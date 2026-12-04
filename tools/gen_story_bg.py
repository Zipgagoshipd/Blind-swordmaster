"""이야기 장면 배경 (눈으로 보는 천연색). 높이 180, 너비는 장면마다 (카메라가 옆으로 훑는다).

  palace        궁궐 정전 앞마당, 아침. 월대 위에 왕이, 마당에 내금위가 선다.
  battle        밤 산길. 달빛과 횃불 아래에서 내금위가 요괴와 싸운다.
  village_dawn  새벽 마을 마당. 정수를 마신 뒤 처음 보는 풍경.
  village_dusk  해 질 녘 같은 마을 마당. 왕과 내금위가 들어오던 날.

실행: python3 tools/gen_story_bg.py [미리보기 폴더]
"""
import math
import os
import random
import sys

from art_common import out_path
from story_paint import Canvas, Layer, Noise1D, dither, mix, rgb, ridge_line

H = 180

# ================================================================ 기와지붕과 단청 (정면)

TILE = {"base": "#4a4f58", "light": "#6b717b", "dark": "#2e3138", "line": "#1b1c21", "ridge": "#d8d4cb"}
DAN_GREEN = "#3b8b6b"
DAN_GREEN_L = "#6cc29b"
DAN_BLUE = "#2f5d9d"
DAN_RED = "#b6473a"
DAN_WHITE = "#efe8d6"
DAN_OCHRE = "#d6a54a"
DAN_LINE = "#1d1d22"
PILLAR = {"base": "#9a3a2d", "light": "#c2583f", "dark": "#6b261e"}
PAPER = "#ede1c3"
PAPER_DARK = "#cfc09c"
LATTICE = "#9c4230"
STONE = {"base": "#cfc8bb", "light": "#e7e2d7", "dark": "#a29b8e", "line": "#6e695f"}


def upturn(x, x0, x1, rise, reach):
    """처마 끝이 하늘로 들린 정도 (양 끝 reach 픽셀 안에서 rise 만큼)"""
    d = min(x - x0, x1 - x)
    if d >= reach:
        return 0.0
    k = 1.0 - d / reach
    return rise * k * k


def tile_roof(c, x0, x1, y_eave, top_x0, top_x1, y_top, rise=6, reach=26, col=TILE, light=None):
    """정면에서 본 기와지붕 면: 아래 처마선(들린 끝)에서 위로 좁아진다. 골기와 줄무늬와 막새 줄."""
    light = light or col["light"]
    for x in range(int(x0), int(x1) + 1):
        lift = upturn(x, x0, x1, rise, reach)
        y_bottom = y_eave - lift
        # 이 x 에서 지붕 윗변 높이: 위로 좁아지는 사다리꼴 (옆은 내림마루가 비스듬히)
        if x < top_x0:
            t = (x - x0) / max(1, top_x0 - x0)
            y_up = y_bottom - (y_bottom - y_top) * min(1.0, t * 1.08)
        elif x > top_x1:
            t = (x1 - x) / max(1, x1 - top_x1)
            y_up = y_bottom - (y_bottom - y_top) * min(1.0, t * 1.08)
        else:
            y_up = y_top
        ya, yb = int(round(y_up)), int(round(y_bottom))
        for y in range(ya, yb + 1):
            k = (y - ya) / max(1, yb - ya)
            groove = (x % 3 == 0)
            if groove:
                cc = col["dark"]
            elif x % 3 == 1:
                cc = mix(light, col["base"], 0.3 + k * 0.5)
            else:
                cc = mix(col["base"], col["dark"], k * 0.45)
            c.put(x, y, cc)
        # 처마 끝 막새 줄
        c.put(x, yb, col["line"])
        c.put(x, yb - 1, col["base"] if x % 3 else col["light"])
        c.put(x, yb + 1, col["line"])
    # 내림마루 (양옆 비스듬한 마루): 밝은 회 줄
    for side in (-1, 1):
        xa = x0 if side < 0 else x1
        xb = top_x0 if side < 0 else top_x1
        steps = int(abs(xb - xa))
        for i in range(steps + 1):
            x = xa + (xb - xa) * i / max(1, steps)
            lift = upturn(x, x0, x1, rise, reach)
            y_b = y_eave - lift
            t = i / max(1, steps)
            y = y_b - (y_b - y_top) * min(1.0, t * 1.08)
            c.put(x, y, col["ridge"])
            c.put(x, y + 1, col["line"])
            c.put(x, y - 1, col["line"])


def ridge(c, x0, x1, y, col=TILE, ends=True):
    """용마루: 흰 회반죽 띠와 양 끝의 취두"""
    c.rect(x0, y - 2, x1, y + 1, col["ridge"])
    c.hline(x0, x1, y - 3, col["line"])
    c.hline(x0, x1, y + 2, col["line"])
    c.hline(x0, x1, y + 1, mix(col["ridge"], col["line"], 0.35))
    if ends:
        for x, s in ((x0, -1), (x1, 1)):
            c.poly([(x - 1 * s, y + 2), (x + 3 * s, y + 2), (x + 4 * s, y - 5), (x + 2 * s, y - 7), (x, y - 4)],
                   col["line"])
            c.put(x + 2 * s, y - 5, col["light"])


def rafters(c, x0, x1, y, y_eave_fn=None):
    """처마 밑 서까래 끝: 둥근 마구리가 나란히"""
    for x in range(int(x0), int(x1) + 1):
        yy = y if y_eave_fn is None else y_eave_fn(x)
        if x % 3 == 0:
            c.put(x, yy, DAN_LINE)
            c.put(x, yy + 1, DAN_LINE)
        else:
            c.put(x, yy, DAN_OCHRE if x % 3 == 1 else DAN_WHITE)
            c.put(x, yy + 1, DAN_GREEN)
        c.put(x, yy + 2, mix(DAN_GREEN, DAN_LINE, 0.4))


def brackets(c, x0, x1, y0, y1, step=12):
    """공포 (다포): 기둥 위와 사이에 촘촘한 받침. 녹색 바탕에 붉은 테, 흰 선."""
    c.rect(x0, y0, x1, y1, mix(DAN_GREEN, DAN_LINE, 0.45))
    h = y1 - y0
    x = x0 + 3
    while x <= x1 - 3:
        # 아래에서 위로 넓어지는 받침 덩이
        for k in range(h):
            yy = y1 - k
            half = 1 + (k * 4) // max(1, h)
            col = DAN_GREEN if (k // 2) % 2 == 0 else DAN_BLUE
            c.hline(x - half, x + half, yy, col)
            c.put(x - half, yy, DAN_RED if k % 2 else DAN_WHITE)
            c.put(x + half, yy, DAN_RED if k % 2 else DAN_WHITE)
        c.put(x, y1 - 1, DAN_OCHRE)
        c.hline(x - 1, x + 1, y0 + 1, DAN_WHITE)
        x += step


def lintel(c, x0, x1, y0, y1, bays):
    """창방: 녹색 띠, 칸 양 끝에 머리초(청·적·백 띠)"""
    c.rect(x0, y0, x1, y1, DAN_GREEN)
    c.hline(x0, x1, y0, DAN_GREEN_L)
    c.hline(x0, x1, y1, mix(DAN_GREEN, DAN_LINE, 0.5))
    for bx0, bx1 in bays:
        for edge, s in ((bx0, 1), (bx1, -1)):
            for i, col in enumerate((DAN_BLUE, DAN_WHITE, DAN_RED, DAN_WHITE, DAN_BLUE)):
                xx = edge + s * (1 + i)
                c.vline(xx, y0 + 1, y1 - 1, col)
        mid = (bx0 + bx1) // 2
        c.put(mid, (y0 + y1) // 2, DAN_OCHRE)


def pillar(c, x, y0, y1, w=4, col=PILLAR):
    c.rect(x - w // 2, y0, x + w // 2 - 1, y1, col["base"])
    c.vline(x - w // 2, y0, y1, col["light"])
    c.vline(x + w // 2 - 1, y0, y1, col["dark"])
    c.hline(x - w // 2 - 1, x + w // 2, y1, mix(col["dark"], "#000000", 0.3))


def doors(c, x0, x1, y0, y1, leaves=4):
    """창호 문짝: 창살과 창호지, 아래는 나무 궁창"""
    c.rect(x0, y0, x1, y1, LATTICE)
    w = (x1 - x0 + 1) / leaves
    for i in range(leaves):
        a = int(x0 + i * w) + 1
        b = int(x0 + (i + 1) * w) - 1
        low = y1 - max(3, (y1 - y0) // 4)
        c.rect(a, y0 + 1, b, low - 1, PAPER)
        for yy in range(y0 + 2, low - 1, 3):
            c.hline(a, b, yy, LATTICE)
        for xx in range(a + 1, b, 3):
            c.vline(xx, y0 + 1, low - 1, LATTICE)
        c.rect(a, low + 1, b, y1 - 1, mix(LATTICE, "#000000", 0.25))
        c.vline(a, y0 + 1, low - 1, PAPER_DARK)


def stone_block_face(c, x0, x1, y0, y1, rng, col=STONE, course=4):
    """잘 다듬은 돌로 쌓은 면 (석축)"""
    c.rect(x0, y0, x1, y1, col["base"])
    y = y0
    row = 0
    while y <= y1:
        x = x0 - (row % 2) * 6
        while x <= x1:
            w = rng.randint(9, 15)
            shade = rng.choice([col["base"], col["base"], col["light"], mix(col["base"], col["dark"], 0.3)])
            c.rect(max(x0, x + 1), y + 1, min(x1, x + w - 1), min(y1, y + course - 1), shade)
            c.vline(x, y, min(y1, y + course), col["dark"])
            x += w
        c.hline(x0, x1, y, col["dark"])
        y += course
        row += 1
    c.hline(x0, x1, y0, col["light"])


def balustrade(c, x0, x1, y, h=5, col=STONE, gap=None):
    """돌난간: 기둥과 두 줄 난간대. gap=(a, b) 는 계단 자리라 비운다."""
    def free(x):
        return gap is None or not (gap[0] <= x <= gap[1])
    for x in range(int(x0), int(x1) + 1):
        if free(x):
            c.put(x, y - h + 1, col["light"])
            c.put(x, y - h + 2, col["dark"])
            c.put(x, y - 2, col["base"])
    x = x0
    while x <= x1:
        if free(x) and free(x + 1):
            c.rect(x, y - h - 1, x + 1, y, col["base"])
            c.put(x, y - h - 1, col["light"])
            c.vline(x + 1, y - h, y, col["dark"])
            c.put(x, y - h - 2, col["line"])
            c.put(x + 1, y - h - 2, col["line"])
        x += 9


def stairs(c, x0, x1, y0, y1, col=STONE, carved=True):
    """돌계단과 가운데 답도"""
    for y in range(y0, y1 + 1):
        k = (y - y0) % 2
        c.hline(x0, x1, y, col["light"] if k == 0 else col["dark"])
    if carved:
        mid = (x0 + x1) // 2
        c.rect(mid - 4, y0, mid + 4, y1, mix(col["base"], col["light"], 0.4))
        c.vline(mid - 5, y0, y1, col["line"])
        c.vline(mid + 5, y0, y1, col["line"])
        # 봉황 새김 (점 몇 개)
        for dx, dy in ((-1, 2), (0, 1), (1, 2), (2, 3), (-2, 3), (0, 4), (0, 5)):
            c.put(mid + dx, (y0 + y1) // 2 - 3 + dy, col["dark"])


def pine(c, rng, x, ground, h, dark="#2f4a3a", mid="#46664f", light="#6f8f6a", trunk="#7a4a33", lean=0.0):
    """소나무: 굽은 줄기 위로 층층이 얹힌 납작한 솔잎 덩이 (아래는 그늘, 윗가는 빛)"""
    trunk_d = mix(trunk, "#000000", 0.4)
    pts = []
    for i in range(int(h * 0.92) + 1):
        t = i / h
        pts.append((x + math.sin(t * 2.4 + lean) * 3 * t + lean * t * 6, ground - i))
    for i, (px, py) in enumerate(pts):
        c.put(px, py, trunk)
        c.put(px + 1, py, trunk_d)
        if i < h * 0.3:
            c.put(px - 1, py, trunk)
    tiers = [0.4, 0.54, 0.67, 0.8, 0.93]
    for k, t in enumerate(tiers):
        px, py = pts[min(len(pts) - 1, int(t * h))]
        side = -1 if k % 2 == 0 else 1
        rx = (1.12 - t) * h * 0.34 + 4
        ry = 2.2 + rx * 0.2
        ccx = px + side * rx * 0.35 + rng.uniform(-1.5, 1.5)
        # 가지
        for j in range(int(rx * 0.5)):
            c.put(px + side * j, py + 1 - j * 0.25, trunk_d)
        for yy in range(int(py - ry * 1.1), int(py + ry * 0.7) + 1):
            for xx in range(int(ccx - rx), int(ccx + rx) + 1):
                dx = (xx - ccx) / rx
                dy = (yy - py) / (ry if yy < py else ry * 0.6)
                d = dx * dx + dy * dy
                if d > 1.0 or (d > 0.8 and rng.random() < 0.45):
                    continue
                if dy < -0.5:
                    col = light
                elif dy > 0.2:
                    col = dark
                else:
                    col = mid
                if rng.random() < 0.1:
                    col = dark if col != dark else mid
                c.put(xx, yy, col)


def foliage(c, rng, cx, cy, r, dark, mid, light, squash=0.8, n=None):
    """활엽수 잎 덩이: 작은 덩이 여럿이 겹친다. 위 덩이부터 그려 아래 덩이가 앞에 온다."""
    n = n or int(6 + r * 0.7)
    c_ = c
    for yy in range(int(cy - r * squash * 0.85), int(cy + r * squash * 0.85) + 1):
        for xx in range(int(cx - r * 1.05), int(cx + r * 1.05) + 1):
            dx, dy = (xx - cx) / (r * 1.05), (yy - cy) / (r * squash * 0.85)
            if dx * dx + dy * dy <= 1.0:
                c_.put(xx, yy, dark)
    clumps = []
    for _ in range(n):
        a = rng.random() * math.tau
        d = math.sqrt(rng.random()) * r * 0.72
        clumps.append((cx + math.cos(a) * d * 1.2, cy + math.sin(a) * d * squash, r * (0.3 + rng.random() * 0.22)))
    clumps.sort(key=lambda q: q[1])
    for (qx, qy, rr) in clumps:
        rx, ry = rr * 1.15, rr * squash
        for yy in range(int(qy - ry), int(qy + ry) + 1):
            for xx in range(int(qx - rx), int(qx + rx) + 1):
                dx, dy = (xx - qx) / rx, (yy - qy) / ry
                dd = dx * dx + dy * dy
                if dd > 1.0 or (dd > 0.82 and rng.random() < 0.5):
                    continue
                if dy < -0.35 and dx < 0.5:
                    col = light
                elif dy > 0.3 or dx > 0.62:
                    col = dark
                else:
                    col = mid
                c_.put(xx, yy, col)


def blob_tree(c, rng, cx, cy, r, dark, mid, light):
    """둥근 활엽수 덩이"""
    foliage(c, rng, cx, cy, r, dark, mid, light)


# ================================================================ 하늘, 산과 땅

def cloud(c, rng, x, y, w, top="#fbfbf7", mid="#eef1f1", low="#d5dee6", rim="#ffffff"):
    """뭉게구름: 바닥이 평평하고 위로 몽글몽글. 아래는 그늘, 위 가장자리는 밝게."""
    puffs = []
    px = x + 4
    while px < x + w - 4:
        r = 2.5 + rng.random() * (4.5 if w > 60 else 2.6)
        # 가운데 덩이가 크다
        k = 1.0 - abs((px - x) / w - 0.5) * 1.2
        puffs.append((px, y - r * 0.55 * (0.6 + k), r * (0.7 + k * 0.6)))
        px += r * 1.1
    for yy in range(int(y - 16), y + 1):
        for xx in range(x, x + w + 1):
            inside = any(math.hypot((xx - pcx) * 0.8, yy - pcy) <= pr for (pcx, pcy, pr) in puffs)
            if not inside:
                continue
            edge_top = not any(math.hypot((xx - pcx) * 0.8, yy - 2 - pcy) <= pr for (pcx, pcy, pr) in puffs)
            if yy >= y - 1:
                col = low
            elif yy >= y - 3:
                col = mid if dither(xx, yy, 0.5) else low
            elif edge_top:
                col = rim
            else:
                col = top if yy < y - 5 else mid
            c.put(xx, yy, col)


def mountain_layer(c, ys, y_bottom, base, light, dark, rng=None, trees=None, rock=None, rock_x=None):
    """산 한 겹: 왼쪽 위에서 빛이 온다. 왼쪽을 보는 비탈은 밝게, 오른쪽을 보는 비탈은 어둡게.
    trees 를 주면 능선 아래에 나무 점무늬, rock 을 주면 rock_x 범위에 바위 결."""
    W = len(ys)
    for x in range(W):
        top = int(ys[x])
        slope = ys[min(W - 1, x + 2)] - ys[max(0, x - 2)]   # + 면 오른쪽으로 내려간다 (왼쪽을 본다)
        for y in range(max(0, top), y_bottom + 1):
            depth = y - top
            if depth <= 1:
                col = light if slope > 0.4 else (dark if slope < -0.4 else base)
            elif slope > 0.8 and depth < 7:
                col = light if dither(x, y, 0.6 - depth * 0.08) else base
            elif slope < -0.8 and depth < 9:
                col = dark if dither(x, y, 0.7 - depth * 0.07) else base
            else:
                col = base
            c.put(x, y, col)
        if trees and rng is not None and x % 2 == 0:
            for k in range(3):
                yy = top + 2 + rng.randint(0, 10) + k * 5
                if yy < y_bottom - 1:
                    c.put(x, yy, trees[0])
                    c.put(x, yy - 1, trees[1])
        if rock and rock_x and rock_x[0] <= x <= rock_x[1] and rng is not None:
            for k in range(2):
                yy = top + 3 + rng.randint(0, 14)
                if yy < y_bottom - 2:
                    c.put(x, yy, rock)
                    if rng.random() < 0.5:
                        c.put(x, yy + 1, rock)


def paving(c, rng, x0, x1, y0, y1, horizon, cx, colors, gap, light, scale=6.0, row_k=0.0013):
    """박석: 너른 돌을 줄지어 깐 바닥. 줄 높이는 지평에서 멀수록 (가까울수록) 커지고,
    이음매는 소실점(cx, horizon)으로 모인다. 아주 먼 줄은 고른 색 줄무늬로만 남긴다."""
    def s_at(y):
        return max(0.05, (y - horizon) / scale)   # 바닥 한 단위가 이 줄에서 몇 픽셀인가
    yb = float(y1 + 1)
    while yb > y0:
        h = row_k * (yb - horizon) ** 2 * (0.85 + rng.random() * 0.3)
        ya = max(float(y0), yb - max(1.0, h))
        top, bot = int(round(ya)), int(round(yb)) - 1
        if h < 2.2:
            # 먼 줄: 돌 하나가 한두 점이라 줄 색만 번갈아
            col = colors[rng.randrange(len(colors))]
            for y in range(top, bot + 1):
                c.hline(x0, x1, y, col)
            c.hline(x0, x1, top, mix(col, gap, 0.45))
            yb = ya
            continue
        # 이 줄의 돌들: 바닥 단위 X 로 왼쪽 끝부터 너비를 골라 채운다
        sa = s_at(ya)
        X = (x0 - cx) / sa - rng.random() * 1.6
        X_end = (x1 - cx) / sa + 1.6
        stones = []
        while X < X_end:
            w = 0.9 + rng.random() * 0.9
            stones.append((X, X + w, rng.randrange(len(colors)), rng.random() < 0.5 and h >= 5))
            X += w
        for (Xa, Xb, ci, raised) in stones:
            col = colors[ci]
            col_l = mix(col, light, 0.55)
            col_d = mix(col, gap, 0.3)
            for y in range(top, bot + 1):
                s = s_at(y + 0.5)
                xa, xb = int(round(cx + Xa * s)), int(round(cx + Xb * s)) - 1
                if xb < x0 or xa > x1:
                    continue
                for x in range(max(x0, xa), min(x1, xb) + 1):
                    if x == xa:
                        cc = gap
                    elif y == top or (raised and y == top + 1 and x < xb):
                        cc = gap if y == top else col_l
                    elif y == top + 1:
                        cc = col_l
                    elif y == bot and h >= 4:
                        cc = col_d
                    else:
                        cc = col
                        # 화강암 알갱이
                        if rng.random() < 0.035:
                            cc = col_d if rng.random() < 0.7 else col_l
                    c.put(x, y, cc)
        yb = ya


# ================================================================ 궁궐

def palace():
    W = 480
    c = Canvas(W, H)
    rng = random.Random(11)
    cx = 340                     # 정전 한가운데
    # 하늘: 맑은 아침 (위는 푸르고 지평은 따뜻하게)
    c.bands(0, 0, W - 1, 112, ["#5b8cc2", "#6698ca", "#73a3d1", "#83afd7", "#95bbdc", "#a9c7df", "#bed3e1",
                               "#d2dee0", "#e3e3d8", "#efe5cc"], soft=3)
    for (x, y, w) in ((20, 30, 120), (214, 38, 96), (380, 18, 84), (128, 52, 44), (452, 44, 40), (300, 12, 40)):
        cloud(c, rng, x, y, w)
    # 먼 산 (인왕산, 북악산의 흰 바위)
    far = ridge_line(W, 5, 98, 16, 38, peaks=((70, 30, 34), (356, 58, 40), (455, 22, 30)))
    mountain_layer(c, far, 112, "#91a7bc", "#b4c6d4", "#7d93a9", rng, rock="#c3cfd9", rock_x=(318, 398))
    near = ridge_line(W, 9, 106, 10, 24, peaks=((150, 13, 40), (290, 18, 36), (425, 14, 34)))
    mountain_layer(c, near, 114, "#5d7d6f", "#7d9b8a", "#4b6a5d", rng, trees=("#456356", "#86a394"))
    c.haze(100, 114, "#ece6d4", 0.0, 0.5)

    # 행각 (둘레 회랑): 마당 뒤를 가로지른다
    _corridor(c, 0, W - 1, 100, 120)
    for x, hh in ((30, 32), (200, 26), (470, 30)):
        pine(c, rng, x, 101, hh)

    # 마당: 박석
    paving(c, rng, 0, W - 1, 121, H - 1, 96.0, cx, ["#cfc6b4", "#c4bba9", "#d5cdbe", "#bfb5a3", "#c9c0ae"],
           "#968c7d", "#ebe5d8")
    _royal_path(c, 121, W, cx)
    # 월대 두 층과 정전
    _hall(c, rng, cx)
    # 월대 그늘이 마당 오른쪽으로 진다
    for y in range(132, 146):
        reach = int((y - 132) * 1.6)
        for x in range(cx + 113, min(W, cx + 113 + 14 + reach)):
            c.blend(x, y, "#3f3a4a", 0.22)
    _rank_stones(c, cx, 121)
    # 마당 앞쪽 깃발 (왼쪽)
    for x, col in ((40, "#c9342c"), (74, "#2f5d9d"), (108, "#e2b23c")):
        _banner(c, x, 94, 158, col)
    # 아래 가장자리를 조금 어둡게 (화면이 앞으로 닫힌다)
    for y in range(H - 12, H):
        a = (y - (H - 12)) / 12.0 * 0.22
        for x in range(W):
            c.blend(x, y, "#3a3540", a)
    return c


def _banner(c, x, top, ground, col):
    c.vline(x, top, ground, "#5a3a26")
    c.vline(x + 1, top, ground, "#3a2418")
    c.put(x, top - 1, DAN_OCHRE)
    c.put(x + 1, top - 1, DAN_OCHRE)
    c.rect(x - 2, ground, x + 3, ground + 1, STONE["dark"])
    dark = mix(col, "#000000", 0.32)
    light = mix(col, "#ffffff", 0.22)
    for yy in range(top + 2, top + 18):
        for xx in range(x + 2, x + 13):
            wav = math.sin((xx - x) * 0.55 + yy * 0.25)
            cc = light if wav > 0.55 else (dark if wav < -0.6 else col)
            c.put(xx, yy + (1 if wav > 0.7 else 0), cc)
    for xx in range(x + 2, x + 13, 2):
        c.put(xx, top + 18, DAN_OCHRE)


def _royal_path(c, y0, W, cx):
    """어도: 가운데로 곧게 뻗은 세 갈래 길 (멀어질수록 좁다)"""
    horizon = 96.0
    for yy in range(y0 + 18, H):
        depth = (yy - horizon) / (H - horizon)
        half = int(9 + depth * 30)
        lane = int(half * 0.36)
        seam = (yy % 5 == 0)
        c.hline(cx - half, cx + half, yy, "#d3cbbb" if not seam else "#b9b0a0")
        c.hline(cx - lane, cx + lane, yy, "#ddd6c7" if not seam else "#c2b9a9")
        for x in (cx - half - 1, cx + half + 1):
            c.put(x, yy, "#857c6d")
        for x in (cx - lane - 1, cx + lane + 1):
            c.put(x, yy, "#a2988a")


def _rank_stones(c, cx, y0):
    """품계석: 어도 양옆에 줄지어 선 작은 비석"""
    horizon = 96.0
    for k in range(8):
        yy = int(H - 6 - k * 4.6 - k * k * 0.25)
        if yy < y0 + 22:
            break
        depth = (yy - horizon) / (H - horizon)
        off = int(16 + depth * 46)
        w = max(1, int(depth * 3.2))
        h = max(2, int(depth * 6.4))
        for sgn in (-1, 1):
            x = cx + sgn * off
            c.rect(x - w, yy - h, x + w, yy, STONE["base"])
            c.vline(x - w, yy - h, yy, STONE["light"])
            c.vline(x + w, yy - h, yy, STONE["dark"])
            c.hline(x - w + 1, x + w - 1, yy - h - 1, STONE["light"])
            c.hline(x - w - 1, x + w + 2, yy + 1, "#7d7466")
            c.blend(x + w + 1, yy, "#4b4652", 0.4)


def _corridor(c, x0, x1, y_roof, y_base):
    """행각: 단층 회랑 (지붕, 처마 그늘, 붉은 기둥, 흰 벽과 살창)"""
    eave = y_roof + 7
    for x in range(x0, x1 + 1):
        for y in range(y_roof, eave):
            k = (y - y_roof) / 7
            c.put(x, y, TILE["dark"] if x % 3 == 0 else mix(TILE["light"], TILE["base"], 0.3 + k * 0.6))
        c.put(x, y_roof - 1, TILE["ridge"])
        c.put(x, y_roof - 2, TILE["line"])
        c.put(x, eave, TILE["line"])
    rafters(c, x0, x1, eave + 1)
    c.rect(x0, eave + 4, x1, y_base - 1, "#e9e2cf")
    c.rect(x0, eave + 4, x1, eave + 5, mix(DAN_GREEN, DAN_LINE, 0.3))
    x = x0 + 4
    while x < x1:
        pillar(c, x, eave + 4, y_base - 1, w=2)
        # 살창
        c.rect(x + 5, eave + 8, x + 10, eave + 11, LATTICE)
        for xx in range(x + 6, x + 10, 2):
            c.vline(xx, eave + 8, eave + 11, PAPER)
        x += 16
    c.rect(x0, y_base - 1, x1, y_base, STONE["dark"])


def _hall(c, rng, cx):
    """근정전 같은 이층 정전: 두 층 월대, 기둥과 문, 공포, 두 겹 지붕"""
    # 아래층 월대
    lo0, lo1 = cx - 112, cx + 112
    c.rect(lo0 + 4, 129, lo1 - 4, 131, STONE["light"])
    stone_block_face(c, lo0, lo1, 131, 141, rng)
    for x in range(lo0, lo1 + 1):
        c.blend(x, 142, "#3e3944", 0.35)
        c.blend(x, 143, "#3e3944", 0.18)
    stairs(c, cx - 15, cx + 15, 130, 141)
    balustrade(c, lo0, lo1, 130, gap=(cx - 16, cx + 16))
    # 위층 월대
    up0, up1 = cx - 86, cx + 86
    c.rect(up0 + 3, 119, up1 - 3, 121, STONE["light"])
    stone_block_face(c, up0, up1, 121, 129, rng)
    for x in range(up0, up1 + 1):
        c.blend(x, 130, "#3e3944", 0.3)
    stairs(c, cx - 13, cx + 13, 120, 129)
    balustrade(c, up0, up1, 120, gap=(cx - 14, cx + 14))
    # 기단과 아래층 몸채
    b0, b1 = cx - 66, cx + 66
    stone_block_face(c, b0, b1, 114, 119, rng, course=3)
    bay = 22
    cols = [b0 + 6 + i * bay for i in range(7) if b0 + 6 + i * bay <= b1 - 4]
    c.rect(b0 + 2, 93, b1 - 2, 113, "#5a2a22")
    for i in range(len(cols) - 1):
        doors(c, cols[i] + 3, cols[i + 1] - 3, 95, 113)
    for x in cols:
        pillar(c, x, 92, 113)
    lintel(c, b0, b1, 89, 92, [(cols[i], cols[i + 1]) for i in range(len(cols) - 1)])
    brackets(c, b0 - 2, b1 + 2, 81, 88)
    # 처마 밑 (서까래가 줄지은 그늘진 반자)
    e0, e1 = cx - 94, cx + 94
    for x in range(e0 + 6, e1 - 5):
        lift = int(upturn(x, e0, e1, 6, 24))
        for y in range(79 - lift, 81):
            c.put(x, y, "#2f3b36" if x % 2 else "#45524b")
    for x in range(b0 - 2, b1 + 3):
        c.blend(x, 88, "#000000", 0.35)
        c.blend(x, 89, "#000000", 0.2)
    # 아래 지붕
    tile_roof(c, e0, e1, 77, cx - 64, cx + 64, 68, rise=7, reach=26)
    rafters(c, e0 + 5, e1 - 5, 78, lambda x: int(78 - upturn(x, e0, e1, 7, 26)))
    # 위층 몸채
    u0, u1 = cx - 52, cx + 52
    c.rect(u0, 57, u1, 67, DAN_GREEN)
    ub = 18
    ucols = [u0 + 4 + i * ub for i in range(7) if u0 + 4 + i * ub <= u1 - 2]
    for i in range(len(ucols) - 1):
        a, b = ucols[i] + 3, ucols[i + 1] - 3
        c.rect(a, 59, b, 66, "#e8dcc0")
        for xx in range(a + 1, b, 2):
            c.vline(xx, 60, 65, LATTICE)
        c.hline(a, b, 59, LATTICE)
    for x in ucols:
        pillar(c, x, 57, 67, w=3)
    lintel(c, u0, u1, 54, 57, [(ucols[i], ucols[i + 1]) for i in range(len(ucols) - 1)])
    brackets(c, u0 - 2, u1 + 2, 46, 53, step=11)
    E0, E1 = cx - 100, cx + 100
    for x in range(E0 + 6, E1 - 5):
        lift = int(upturn(x, E0, E1, 9, 32))
        for y in range(43 - lift, 46):
            c.put(x, y, "#2f3b36" if x % 2 else "#45524b")
    for x in range(u0 - 2, u1 + 3):
        c.blend(x, 53, "#000000", 0.35)
    # 위 지붕과 용마루
    tile_roof(c, E0, E1, 42, cx - 50, cx + 50, 24, rise=9, reach=32)
    rafters(c, E0 + 6, E1 - 6, 43, lambda x: int(43 - upturn(x, E0, E1, 9, 32)))
    ridge(c, cx - 52, cx + 52, 23)
    # 잡상: 내림마루 끝에 앉은 작은 짐승들
    for sgn in (-1, 1):
        for k in range(4):
            x = cx + sgn * (90 - k * 5)
            y = 42 - upturn(x, E0, E1, 9, 32) - 6 - k * 2
            c.put(x, y, TILE["line"])
            c.put(x, y - 1, TILE["line"])
            c.put(x + sgn, y - 1, TILE["dark"])


# ================================================================ 밤 산길 (내금위와 요괴의 싸움)

def moon(c, cx, cy, r):
    """보름달: 둥근 빛무리, 왼쪽 가장자리는 밝고 오른쪽은 조금 어둡다. 옅은 바다 무늬."""
    c.ring_glow(cx, cy, r, r * 2.8, "#5d6a96", 0.55, steps=4)
    for y in range(cy - r, cy + r + 1):
        for x in range(cx - r, cx + r + 1):
            d = math.hypot(x - cx, y - cy)
            if d > r:
                continue
            col = "#f4eed8"
            if d > r - 1.3:
                col = "#fffbea" if x <= cx else "#d6cfb4"
            c.put(x, y, col)
    for (dx, dy, rr) in ((-4, -3, 3), (3, 2, 4), (-1, 6, 2), (5, -5, 2)):
        for y in range(cy + dy - rr, cy + dy + rr + 1):
            for x in range(cx + dx - rr, cx + dx + rr + 1):
                if math.hypot(x - cx - dx, y - cy - dy) <= rr and math.hypot(x - cx, y - cy) < r - 1.5:
                    c.put(x, y, "#ddd5bb")


def stars(c, rng, n, y1, avoid=None):
    for _ in range(n):
        x, y = rng.randrange(c.w), rng.randrange(y1)
        if avoid and math.hypot(x - avoid[0], y - avoid[1]) < avoid[2]:
            continue
        b = rng.random()
        if b > 0.94:
            c.put(x, y, "#f2f4ff")
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                c.blend(x + dx, y + dy, "#aab6e0", 0.5)
        elif b > 0.6:
            c.put(x, y, "#b8c2e6")
        else:
            c.blend(x, y, "#9aa6cf", 0.5)


FLAME = ["..f..",
         ".fof.",
         ".oyo.",
         "foyyof",
         "oywyo",
         ".oyo.",
         "..o.."]
FLAME_COL = {"f": "#c2341e", "o": "#ff8a2a", "y": "#ffd36a", "w": "#fff6cf"}


def torch_post(c, x, ground, h=30):
    """횃대: 땅에 꽂은 장대 끝의 불. 둘레를 따뜻하게 물들인다 (불빛은 장면에서 따로 일렁인다)."""
    top = ground - h
    c.ring_glow(x, top - 2, 3, 34, "#ff9a48", 0.24, steps=4)
    for yy in range(ground - 3, ground + 8):
        for xx in range(x - 30, x + 31):
            k = 1.0 - math.hypot((xx - x) / 30.0, (yy - ground - 2) / 8.0)
            if k > 0:
                c.blend(xx, yy, "#ff9a48", round(k * 3) / 3 * 0.16)
    c.vline(x, top + 2, ground, "#3b2a1e")
    c.vline(x + 1, top + 2, ground, "#24180f")
    c.rect(x - 2, top, x + 3, top + 2, "#2a2a2e")
    for j, row in enumerate(FLAME):
        for i, ch in enumerate(row):
            if ch in FLAME_COL:
                c.put(x - 2 + i, top - 7 + j, FLAME_COL[ch])


def boulder(c, x, y, rx, ry, base, rim, dark):
    for yy in range(int(y - ry), int(y + ry) + 1):
        for xx in range(int(x - rx), int(x + rx) + 1):
            dx, dy = (xx - x) / rx, (yy - y) / ry
            if dx * dx + dy * dy > 1.0 or yy > y + ry * 0.4:
                continue
            col = base
            if dx > 0.25 and dy < 0.1 and dx * dx + dy * dy > 0.55:
                col = rim
            elif dx < -0.3 or dy > 0.1:
                col = dark
            c.put(xx, yy, col)


def battle():
    W = 400
    c = Canvas(W, H)
    rng = random.Random(23)
    c.bands(0, 0, W - 1, 122, ["#060914", "#080c1a", "#0b1021", "#0e1428", "#121a31", "#17203a", "#1c2643",
                               "#222d4c", "#293555"], soft=3)
    stars(c, rng, 140, 100, avoid=(300, 34, 30))
    moon(c, 300, 34, 12)
    # 먼 산 (달빛이 오른쪽 비탈에 닿는다)
    far = ridge_line(W, 21, 96, 16, 40, peaks=((90, 22, 40), (250, 14, 30), (370, 26, 34)))
    mountain_layer(c, far, 122, "#1a2340", "#2f3b63", "#141b33")
    c.soft_haze(86, 112, "#3d4a78", 0.42, 3)
    mid = ridge_line(W, 27, 112, 10, 26, peaks=((40, 10, 30), (200, 16, 36), (330, 8, 28)))
    mountain_layer(c, mid, 140, "#121a30", "#243058", "#0d1325", rng,
                   trees=("#0b1122", "#1d2848"))
    for x, hh in ((16, 34), (120, 26), (176, 30), (262, 22), (352, 28), (392, 32)):
        pine(c, rng, x, int(mid[min(W - 1, x)]) + 6, hh, dark="#090d1a", mid="#0c1222", light="#1a2544",
             trunk="#0b0f1c")
    c.soft_haze(112, 140, "#34406a", 0.36, 9)
    # 땅: 둑과 산길
    gy = 142
    n = Noise1D(31, 12)
    for x in range(W):
        top = gy + int(n(x) * 4) - 1
        for y in range(top, H):
            if y == top:
                col = "#3a4366"
            elif y < 150:
                col = "#1c1f2c"
            elif y < 170:
                col = "#2c2d3a" if (y not in (156, 163)) else "#24242f"
            else:
                col = "#171a25"
            c.put(x, y, col)
        if rng.random() < 0.35:
            for k in range(rng.randint(1, 3)):
                c.put(x, top - k - 1, "#22283e" if k else "#3a4366")
    for _ in range(140):
        x, y = rng.randrange(W), rng.randrange(150, 170)
        c.put(x, y, "#3d3e50" if rng.random() < 0.6 else "#22232d")
    for (x, y, rx, ry) in ((60, 148, 11, 6), (150, 147, 7, 4), (318, 149, 13, 7), (384, 147, 8, 5)):
        boulder(c, x, y, rx, ry, "#252a3c", "#4a5478", "#181b28")
    # 앞 풀숲 (검은 그림자)
    for x in range(W):
        hh = int(3 + abs(math.sin(x * 0.37) * 4 + math.sin(x * 0.13) * 3))
        for k in range(hh):
            c.put(x, H - 1 - k, "#0a0d16")
    # 횃불 (내금위가 꽂아 둔)
    for x in (54, 196, 344):
        torch_post(c, x, 151)
    # 양 끝 가까운 소나무 그림자
    pine(c, rng, 4, H - 4, 92, dark="#05070d", mid="#070a12", light="#141c33", trunk="#05070d")
    pine(c, rng, W - 8, H - 4, 84, dark="#05070d", mid="#070a12", light="#141c33", trunk="#05070d", lean=-0.6)
    return c


# ================================================================ 마을 마당 (새벽, 해 질 녘)

VILLAGE_PAL = {
    "dawn": {
        "sky": ["#26305a", "#2f3a66", "#3c4673", "#4d5580", "#62678d", "#7b7a99", "#9790a5", "#b6a5ad",
                "#d2b6ae", "#e6c4ad"],
        "sun": (372, 104, "#ffe9c8", 0.35),
        "mult": (0.74, 0.78, 0.94), "add": (8, 10, 22),
        "fog": "#a8a6bf",
        "mtn": ("#4f587e", "#69719a", "#424a6c"),
        "hill": ("#3b4b55", "#566a6d", "#2f3c47"),
    },
    "dusk": {
        "sky": ["#231a3c", "#33204a", "#4a2752", "#673057", "#8a3b55", "#ae4b4e", "#cc6045", "#e37f42",
                "#f0a24b", "#f7c46a"],
        "sun": (86, 100, "#ffd98a", 0.6),
        "mult": (1.02, 0.76, 0.6), "add": (10, 0, 6),
        "fog": "#d98b5e",
        "mtn": ("#5a3550", "#7d4558", "#472b45"),
        "hill": ("#3d2b3c", "#5d3a44", "#2e2232"),
    },
}

WOOD = "#6b4a32"
WOOD_D = "#45301f"
EARTH_WALL = "#cdb68f"
EARTH_WALL_D = "#a48d68"
THATCH = {"base": "#c49d5a", "light": "#e0c07c", "dark": "#8c6a38", "rope": "#a7844a", "line": "#5e4423"}


def grade(pal, fog_a):
    mult, add, fog = pal["mult"], pal["add"], rgb(pal["fog"])

    def g(p, x, y):
        q = tuple(min(255, int(p[i] * mult[i] + add[i])) for i in range(3))
        return mix(q, fog, fog_a)
    return g


def thatched_house(c, rng, x0, x1, wall_top, base_y):
    """초가: 흙벽과 나무 기둥, 창호와 툇마루, 둥근 볏짚 지붕"""
    # 주춧돌과 기단
    c.rect(x0 + 2, base_y - 3, x1 - 2, base_y, "#9a9384")
    c.hline(x0 + 2, x1 - 2, base_y - 3, "#b7b0a1")
    # 벽
    c.rect(x0 + 4, wall_top, x1 - 4, base_y - 4, EARTH_WALL)
    for x in range(x0 + 4, x1 - 3):
        for y in range(wall_top, base_y - 3):
            if rng.random() < 0.06:
                c.put(x, y, EARTH_WALL_D)
    posts = list(range(x0 + 4, x1 - 3, 16))
    if posts[-1] != x1 - 5:
        posts.append(x1 - 5)
    for i, x in enumerate(posts):
        c.rect(x, wall_top, x + 1, base_y - 4, WOOD)
        c.vline(x + 1, wall_top, base_y - 4, WOOD_D)
        if i < len(posts) - 1 and i % 2 == 0:
            a, b = x + 4, posts[i + 1] - 3
            if b - a >= 5:
                c.rect(a, wall_top + 3, b, base_y - 8, "#e8dcbf")
                c.rect(a, wall_top + 3, b, wall_top + 3, WOOD_D)
                for xx in range(a + 2, b, 3):
                    c.vline(xx, wall_top + 4, base_y - 8, "#8a6a4a")
                for yy in range(wall_top + 6, base_y - 8, 3):
                    c.hline(a, b, yy, "#8a6a4a")
    c.hline(x0 + 4, x1 - 4, wall_top, WOOD_D)
    # 툇마루
    c.rect(x0 + 3, base_y - 7, x1 - 3, base_y - 5, "#8a6644")
    c.hline(x0 + 3, x1 - 3, base_y - 7, "#a98361")
    # 지붕: 둥근 볏짚 더미. 처마가 벽 밖으로 나오고 위는 둥글다
    ex0, ex1 = x0 - 6, x1 + 6
    eave = wall_top + 2
    peak = wall_top - int((x1 - x0) * 0.24) - 6
    w2 = (ex1 - ex0) / 2
    mid = (ex0 + ex1) / 2
    for x in range(ex0, ex1 + 1):
        t = (x - mid) / w2
        top = peak + (eave - peak) * (abs(t) ** 2.6)
        bot = eave + int(abs(t) < 0.92) - (1 if abs(t) > 0.85 else 0)
        for y in range(int(top), bot + 1):
            k = (y - top) / max(1, bot - top)
            col = THATCH["light"] if k < 0.18 else (THATCH["base"] if k < 0.7 else THATCH["dark"])
            if (x * 7 + y * 3) % 5 == 0:
                col = mix(col, THATCH["line"], 0.35)
            c.put(x, y, col)
        c.put(x, int(top), THATCH["line"])
        c.put(x, bot + 1, THATCH["line"])
        if rng.random() < 0.5:
            c.put(x, bot + 2, THATCH["dark"])   # 처마 끝 삐죽한 짚
    # 새끼줄 그물
    for k in range(-6, 7):
        for d in range(0, 60):
            for sgn in (-1, 1):
                x = mid + k * 9 + sgn * d * 0.55
                t = (x - mid) / w2
                if abs(t) > 0.95:
                    continue
                top = peak + (eave - peak) * (abs(t) ** 2.6)
                y = top + d * 0.62
                if top + 1 < y < eave - 1:
                    c.put(x, y, THATCH["rope"])
    # 처마 그늘이 벽에
    for x in range(x0 + 4, x1 - 3):
        c.blend(x, wall_top + 1, "#000000", 0.35)
        c.blend(x, wall_top + 2, "#000000", 0.2)


def tiled_house(c, rng, x0, x1, wall_top, base_y):
    """기와집: 흰 회벽, 나무 기둥과 창호, 높은 기단, 기와지붕"""
    c.rect(x0, base_y - 5, x1, base_y, "#a79f90")
    for y in (base_y - 5, base_y - 2):
        c.hline(x0, x1, y, "#c4bcad")
    for x in range(x0 + 5, x1, 9):
        c.vline(x, base_y - 4, base_y - 3, "#8d8577")
        c.vline(x + 4, base_y - 1, base_y, "#8d8577")
    c.rect(x0 + 4, wall_top, x1 - 4, base_y - 6, "#ebe4d2")
    posts = list(range(x0 + 4, x1 - 3, 18))
    if posts[-1] != x1 - 6:
        posts.append(x1 - 6)
    for i in range(len(posts) - 1):
        a, b = posts[i] + 4, posts[i + 1] - 2
        c.rect(a, wall_top + 2, b, base_y - 8, "#e6dbbd")
        for xx in range(a + 1, b, 2):
            c.vline(xx, wall_top + 3, base_y - 9, "#7d5a3c")
        for yy in range(wall_top + 4, base_y - 8, 3):
            c.hline(a, b, yy, "#7d5a3c")
        c.rect(a - 1, wall_top + 1, b + 1, wall_top + 1, WOOD_D)
    for x in posts:
        c.rect(x, wall_top, x + 2, base_y - 6, "#7a5236")
        c.vline(x + 2, wall_top, base_y - 6, WOOD_D)
    c.rect(x0 + 2, wall_top - 3, x1 - 2, wall_top - 1, "#7a5236")
    c.hline(x0 + 2, x1 - 2, wall_top - 1, WOOD_D)
    # 서까래
    for x in range(x0 - 4, x1 + 5):
        c.put(x, wall_top - 4, "#5a3e28" if x % 3 else "#3a281a")
    tile_roof(c, x0 - 14, x1 + 14, wall_top - 6, x0 + 12, x1 - 12, wall_top - 26, rise=5, reach=18)
    ridge(c, x0 + 10, x1 - 10, wall_top - 27)
    for x in range(x0 + 4, x1 - 3):
        c.blend(x, wall_top, "#000000", 0.25)


def stone_wall(c, rng, x0, x1, top, bottom, cap=True):
    """돌담: 둥근 막돌을 쌓고 흙으로 메운 담. 위에 짧은 기와를 얹는다."""
    c.rect(x0, top, x1, bottom, "#8c7f6a")
    y = bottom
    while y > top + 1:
        hh = rng.randint(3, 5)
        x = x0 - rng.randint(0, 4)
        while x < x1:
            w = rng.randint(4, 8)
            col = rng.choice(["#a49a8a", "#988e7d", "#b1a796", "#8f8676", "#a59780"])
            for yy in range(y - hh + 1, y + 1):
                for xx in range(x + 1, x + w):
                    ex = abs((xx - x - w / 2) / (w / 2))
                    ey = abs((yy - y + hh / 2) / (hh / 2))
                    if ex * ex + ey * ey <= 1.25 and x0 <= xx <= x1 and top <= yy <= bottom:
                        cc = col
                        if yy == y - hh + 1 or (ey < 0.6 and ex > 0.75 and xx < x + w / 2):
                            cc = mix(col, "#ffffff", 0.22)
                        elif yy == y:
                            cc = mix(col, "#000000", 0.25)
                        c.put(xx, yy, cc)
            x += w
        y -= hh
    if cap:
        for x in range(x0 - 2, x1 + 3):
            c.put(x, top - 1, TILE["line"])
            c.put(x, top - 2, TILE["base"] if x % 3 else TILE["light"])
            c.put(x, top - 3, TILE["dark"] if x % 3 == 0 else TILE["base"])
            c.put(x, top - 4, TILE["line"])
            c.put(x, top - 5, TILE["ridge"] if x % 2 else TILE["line"])
        for x in range(x0, x1 + 1):
            c.blend(x, top, "#000000", 0.3)


def jars(c, rng, x0, ground):
    """장독대: 낮은 돌 단 위에 크고 작은 옹기"""
    c.rect(x0 - 3, ground - 3, x0 + 40, ground, "#9a9384")
    c.hline(x0 - 3, x0 + 40, ground - 3, "#bab3a4")
    x = x0
    for (w, h) in ((11, 13), (9, 10), (12, 15), (7, 8)):
        cx = x + w / 2
        for yy in range(ground - 3 - h, ground - 3):
            t = (yy - (ground - 3 - h)) / h
            half = w / 2 * (0.7 + 0.45 * math.sin(t * math.pi * 0.9 + 0.2))
            for xx in range(int(cx - half), int(cx + half) + 1):
                k = (xx - cx) / max(1, half)
                col = "#5a3826"
                if k < -0.45:
                    col = "#7f5236"
                if -0.4 < k < -0.15 and 0.15 < t < 0.6:
                    col = "#a7795a"
                if k > 0.55:
                    col = "#3c2518"
                c.put(xx, yy, col)
        lid = ground - 3 - h
        c.hline(int(cx - w * 0.36), int(cx + w * 0.36), lid, "#3c2518")
        c.hline(int(cx - w * 0.28), int(cx + w * 0.28), lid - 1, "#6e4a33")
        x += w + 1


SOTDAE_BIRD = ["......hb",
               ".tbbbbbk",
               "ttbbbbb.",
               "..ddd..."]


def sotdae(c, x, ground, h, bird_dir=1):
    """솟대: 장대 끝에 앉은 나무 새 (부리는 bird_dir 쪽)"""
    c.rect(x, ground - h, x + 1, ground, "#7a5a3e")
    c.vline(x + 1, ground - h, ground, "#4e3826")
    cols = {"b": "#9a7a56", "h": "#b8986e", "k": "#3a2a1c", "t": "#6e5038", "d": "#5e4430"}
    for j, row in enumerate(SOTDAE_BIRD):
        for i, ch in enumerate(row):
            if ch in cols:
                xx = x + (i - 4) * bird_dir
                c.put(xx, ground - h - 4 + j, cols[ch])


def zelkova(c, rng, x, ground, h, r):
    """느티나무: 굵게 갈라지는 줄기와 넓게 퍼진 잎 덩이"""
    trunk, trunk_d, trunk_l = "#5b4636", "#3b2c22", "#7d6450"
    for i in range(h):
        t = i / h
        w = int(5 - t * 2)
        cx = x + math.sin(t * 2.0) * 3
        for dx in range(-w, w + 1):
            col = trunk_l if dx < -w + 2 else (trunk_d if dx > w - 2 else trunk)
            c.put(cx + dx, ground - i, col)
    # 가지
    top = ground - h
    for (ang, ln) in ((-2.3, 26), (-1.9, 20), (-1.2, 22), (-0.8, 28), (-1.55, 16)):
        for k in range(ln):
            px = x + math.cos(ang) * k
            py = top + 4 + math.sin(ang) * k * 0.7
            c.put(px, py, trunk_d)
            c.put(px + 1, py, trunk)
    # 잎 덩이 여러 개
    for (dx, dy, rr) in ((-22, -18, r * 0.62), (18, -20, r * 0.66), (0, -30, r * 0.7), (-34, -6, r * 0.45),
                         (32, -8, r * 0.5), (-8, -10, r * 0.55), (12, -36, r * 0.45)):
        blob_tree(c, rng, x + dx, top + dy, rr, "#3e4a26", "#5f6d34", "#879445")


def village(pal_name):
    pal = VILLAGE_PAL[pal_name]
    W = 448
    c = Canvas(W, H)
    rng = random.Random(41)
    c.bands(0, 0, W - 1, 118, pal["sky"], soft=3)
    sx, sy, scol, sa = pal["sun"]
    c.ring_glow(sx, sy, 4, 60, scol, sa, steps=6)
    for (x, y, w) in ((40, 34, 70), (190, 22, 90), (330, 40, 60)):
        cloud(c, rng, x, y, w, top=mix(pal["sky"][7], "#ffffff", 0.3), mid=mix(pal["sky"][6], "#ffffff", 0.15),
              low=pal["sky"][4], rim=mix(pal["sky"][9], "#ffffff", 0.4))
    m = pal["mtn"]
    far = ridge_line(W, 51, 96, 14, 38, peaks=((120, 18, 44), (300, 26, 50)))
    mountain_layer(c, far, 124, m[0], m[1], m[2])
    hl = pal["hill"]
    hill = ridge_line(W, 57, 110, 8, 24, peaks=((60, 8, 40), (400, 10, 30)))
    mountain_layer(c, hill, 130, hl[0], hl[1], hl[2], rng, trees=(hl[2], hl[1]))
    c.soft_haze(100, 128, pal["fog"], 0.4, 5)

    # 뒤 나무와 집들 (한 겹에 그린 뒤 색을 고친다)
    back = Layer(W, H)
    for y in range(124, 149):
        for x in range(W):
            back.put(x, y, "#9a8062" if (x * 5 + y * 3) % 17 else "#8a7056")
    for (x, y, r) in ((128, 98, 14), (262, 96, 12), (300, 100, 10), (424, 100, 13)):
        blob_tree(back, rng, x, y, r, "#2f4a32", "#456a42", "#64875a")
    tiled_house(back, rng, 150, 252, 108, 132)
    thatched_house(back, rng, 24, 112, 114, 134)
    thatched_house(back, rng, 292, 392, 113, 134)
    # 감나무 (주홍 감)
    blob_tree(back, rng, 276, 104, 13, "#4f4a24", "#6d6a2e", "#8e8a3c")
    for _ in range(14):
        ang = rng.random() * math.tau
        rr = rng.random() * 11
        back.put(276 + math.cos(ang) * rr * 1.2, 104 + math.sin(ang) * rr, "#f08a2c")
    back.onto(c, grade(pal, 0.14))

    mid_l = Layer(W, H)
    stone_wall(mid_l, rng, 0, 262, 132, 148)
    stone_wall(mid_l, rng, 290, W - 1, 132, 148)
    # 사립문 기둥
    for x in (264, 288):
        mid_l.rect(x, 124, x + 2, 148, "#6b4a32")
        mid_l.vline(x + 2, 124, 148, WOOD_D)
    jars(mid_l, rng, 330, 152)
    mid_l.onto(c, grade(pal, 0.05))

    # 마당 흙
    ground = Layer(W, H)
    n = Noise1D(61, 20)
    for y in range(148, H):
        for x in range(W):
            t = (y - 148) / (H - 148)
            col = mix("#a08466", "#8a6f53", t)
            if (x * 13 + y * 7) % 23 == 0 or rng.random() < 0.04:
                col = mix(col, "#c2a685", 0.5)
            elif rng.random() < 0.05:
                col = mix(col, "#5e4a38", 0.4)
            ground.put(x, y, col)
    for x in range(W):
        ground.put(x, 148, "#6e5a44")
        if n(x) > 0.55:
            ground.put(x, 147, "#5f6b3a")
    for _ in range(36):
        x, y = rng.randrange(W), rng.randrange(152, H - 2)
        ground.put(x, y, "#c9b394")
        ground.put(x + 1, y, "#6e5a44")
    zelkova(ground, rng, 34, 156, 58, 30)
    sotdae(ground, 418, 154, 46, -1)
    sotdae(ground, 428, 155, 38, -1)
    ground.onto(c, grade(pal, 0.0))
    # 땅 가까이 옅은 안개
    c.soft_haze(138, 160, pal["fog"], 0.22 if pal_name == "dawn" else 0.12, 13)
    return c


# ================================================================ 저장

def build(preview_dir=None):
    scenes = {"palace": palace, "battle": battle, "village_dawn": lambda: village("dawn"),
              "village_dusk": lambda: village("dusk")}
    for name, fn in scenes.items():
        c = fn()
        c.save(out_path("story", "bg_" + name + ".png"))
        if preview_dir:
            big = c.img.resize((c.w * 3, c.h * 3), 0)
            big.save(os.path.join(preview_dir, "bg_" + name + ".png"))
        print(name, c.w, c.h)


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else None)
