"""처음 화면의 제목 글씨 '청검'을 붓글씨처럼 그린다.

획마다 붓털 여러 가닥이 나란히 지나가고, 바깥 털은 먼저 끝나서
획 끝이 갈라지는(비백) 느낌이 난다. 4배로 그린 뒤 줄여서 픽셀로 만든다.

실행: python3 tools/gen_title.py
결과: assets/sprites/title_logo.png (회색조, 흰색 = 먹선, 회색 = 번진 가장자리)
"""
import math
import os
import random

from PIL import Image

from art_common import ROOT, out_path, preview

SS = 4                 # 크게 그릴 배율
W, H = 132, 64         # 결과 크기
CELL = 58              # 글자 한 칸
GAP = 10               # 글자 사이


def catmull(points, steps=24):
    """점들을 부드럽게 잇는다."""
    if len(points) < 3:
        out = []
        (x0, y0), (x1, y1) = points
        for i in range(steps + 1):
            t = i / steps
            out.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t))
        return out
    pts = [points[0]] + points + [points[-1]]
    out = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[i + 2]
        for s in range(steps):
            t = s / steps
            t2, t3 = t * t, t * t * t
            x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2
                       + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2
                       + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            out.append((x, y))
    out.append(points[-1])
    return out


def resample(path, spacing):
    """일정한 간격으로 다시 찍는다. (점, 진행도 0..1) 목록."""
    lengths = [0.0]
    for i in range(1, len(path)):
        lengths.append(lengths[-1] + math.dist(path[i - 1], path[i]))
    total = lengths[-1] or 1.0
    out = []
    n = max(2, int(total / spacing))
    j = 0
    for k in range(n + 1):
        d = total * k / n
        while j < len(lengths) - 2 and lengths[j + 1] < d:
            j += 1
        seg = (lengths[j + 1] - lengths[j]) or 1.0
        t = (d - lengths[j]) / seg
        x = path[j][0] + (path[j + 1][0] - path[j][0]) * t
        y = path[j][1] + (path[j + 1][1] - path[j][1]) * t
        out.append(((x, y), d / total))
    return out


def profile(kind, t):
    """획 굵기 배율. press: 눌러 시작해 가늘게 빠진다, stop: 끝을 눌러 멈춘다, dot: 짧고 굵게."""
    if kind == "press":
        head = 1.0 + 0.35 * math.exp(-t * 14.0)
        return head * (1.0 - 0.55 * t ** 1.6)
    if kind == "stop":
        head = 1.0 + 0.3 * math.exp(-t * 14.0)
        tail = 1.0 + 0.25 * math.exp(-(1.0 - t) * 12.0)
        return head * tail * 0.92
    if kind == "dot":
        return 1.15 - 0.4 * t
    return 1.0


class Canvas:
    def __init__(self):
        self.w, self.h = W * SS, H * SS
        self.px = [[0.0] * self.w for _ in range(self.h)]

    def stamp(self, cx, cy, r, value=1.0):
        x0, x1 = int(cx - r - 1), int(cx + r + 2)
        y0, y1 = int(cy - r - 1), int(cy + r + 2)
        rr = r * r
        for y in range(max(0, y0), min(self.h, y1)):
            row = self.px[y]
            dy = (y + 0.5 - cy) ** 2
            for x in range(max(0, x0), min(self.w, x1)):
                if (x + 0.5 - cx) ** 2 + dy <= rr:
                    if row[x] < value:
                        row[x] = value

    def stroke(self, points, width, kind, rng, ox, oy, dry=0.6):
        """붓털 가닥을 나란히 끌어 한 획을 긋는다."""
        path = catmull([((x + ox) * SS, (y + oy) * SS) for x, y in points])
        samples = resample(path, 0.6 * SS)
        hairs = 13
        for k in range(hairs):
            o = -1.0 + 2.0 * k / (hairs - 1)                 # 털의 자리 (-1 바깥 ~ 1 바깥)
            edge = abs(o)
            # 바깥 털일수록 일찍 끝나고, 가끔은 가운데 털도 끊긴다
            end = 1.0 - dry * (edge ** 1.2) * rng.uniform(0.3, 1.0)
            start = rng.uniform(0.0, 0.05) * edge
            gap_at = rng.uniform(0.45, 0.95) if rng.random() < 0.45 * dry else -1.0
            gap_len = rng.uniform(0.05, 0.14)
            hair_r = width * SS * 0.17
            for i, ((x, y), t) in enumerate(samples):
                if t < start or t > end:
                    continue
                if gap_at > 0.0 and abs(t - gap_at) < gap_len:
                    continue
                # 진행 방향의 수직
                (xa, ya), _ = samples[max(0, i - 1)]
                (xb, yb), _ = samples[min(len(samples) - 1, i + 1)]
                dx, dy = xb - xa, yb - ya
                n = math.hypot(dx, dy) or 1.0
                nx, ny = -dy / n, dx / n
                half = width * SS * 0.5 * profile(kind, t)
                # 먹이 마를수록 털이 가늘어져 획 뒤쪽에 갈라진 결(비백)이 드러난다
                thin = 1.0 - dry * 0.6 * max(0.0, t - 0.35) ** 1.3
                self.stamp(x + nx * o * half, y + ny * o * half, hair_r * (0.8 + 0.4 * profile(kind, t)) * thin)

    def ring(self, cx, cy, rx, ry, width, rng, ox, oy, start_deg=-80, sweep=372):
        """ㅇ: 위에서 시작해 한 바퀴 돌고, 끝은 살짝 비운다."""
        pts = []
        for i in range(25):
            a = math.radians(start_deg - sweep * i / 24)
            pts.append((cx + rx * math.cos(a), cy + ry * math.sin(a)))
        self.stroke(pts, width, "press", rng, ox, oy, dry=0.5)

    def to_image(self):
        img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        for y in range(H):
            for x in range(W):
                total = 0.0
                for sy in range(SS):
                    row = self.px[y * SS + sy]
                    for sx in range(SS):
                        total += row[x * SS + sx]
                cover = total / (SS * SS)
                if cover >= 0.55:
                    img.putpixel((x, y), (255, 255, 255, 255))
                elif cover >= 0.33:
                    img.putpixel((x, y), (175, 175, 175, 255))
                elif cover >= 0.16:
                    img.putpixel((x, y), (95, 95, 95, 255))
        return img

    def splash(self, rng, x, y, ox, oy, n=4, spread=5.0):
        """붓을 뗄 때 튄 먹방울."""
        for _ in range(n):
            a = rng.uniform(0, math.tau)
            d = rng.uniform(1.5, spread)
            self.stamp((x + ox + math.cos(a) * d) * SS, (y + oy + math.sin(a) * d) * SS, rng.uniform(0.5, 1.1) * SS)


def cheong(c, rng, ox, oy):
    """청: ㅊ + ㅓ + ㅇ"""
    c.stroke([(15, 1.5), (17.5, 5), (19.5, 9)], 4.6, "press", rng, ox, oy, dry=0.3)
    c.stroke([(5, 15), (17, 13.5), (30, 12)], 4.6, "press", rng, ox, oy, dry=0.5)
    c.stroke([(18, 15), (15, 22), (6, 31)], 4.4, "press", rng, ox, oy, dry=0.8)
    c.stroke([(17, 20), (24, 26), (32, 30)], 4.8, "press", rng, ox, oy, dry=0.7)
    c.stroke([(42, 0), (43.5, 20), (43, 42)], 6.0, "press", rng, ox, oy, dry=0.5)
    c.stroke([(33, 19), (42, 18.5)], 4.0, "press", rng, ox, oy, dry=0.3)
    c.ring(24, 46, 10, 7.5, 4.4, rng, ox, oy)


def geom(c, rng, ox, oy):
    """검: ㄱ + ㅓ + ㅁ"""
    c.stroke([(4, 9), (17, 7.5), (29, 6.5)], 4.8, "press", rng, ox, oy, dry=0.3)
    c.stroke([(29, 6.5), (28, 17), (19, 27), (8, 31)], 4.6, "press", rng, ox, oy, dry=0.8)
    c.stroke([(42, 0), (43.5, 20), (43, 42)], 6.0, "press", rng, ox, oy, dry=0.5)
    c.stroke([(33, 17), (42, 16.5)], 4.0, "press", rng, ox, oy, dry=0.3)
    c.stroke([(11, 37), (11.5, 46), (11, 55)], 4.2, "stop", rng, ox, oy, dry=0.3)
    c.stroke([(11, 37), (25, 36), (37, 35.5), (36, 46), (36.5, 54)], 4.4, "stop", rng, ox, oy, dry=0.4)
    c.stroke([(11, 54), (24, 54.5), (37, 54)], 4.2, "press", rng, ox, oy, dry=0.5)


# 낙관 글자 '검': # 자리를 칼로 파낸다 (도장 안쪽 9x9)
SEAL_GLYPH = [
    ".........",
    ".###..#..",
    "...#..#..",
    "...#.##..",
    "......#..",
    ".######..",
    ".#....#..",
    ".######..",
    ".........",
]


def seal(img, x0, y0, size=11):
    """낙관: 밝게 찍힌 네모 도장에 '검' 자를 파낸 모양. 귀퉁이는 닳아서 조금 떨어져 나갔다."""
    px = img.load()
    worn = {(0, 0), (size - 1, size - 1), (0, size - 1), (size - 1, 0), (0, 4), (size - 1, 7), (6, 0)}
    for y in range(size):
        for x in range(size):
            if (x, y) in worn:
                continue
            edge = x in (0, size - 1) or y in (0, size - 1)
            gx, gy = x - 1, y - 1
            carved = 0 <= gx < 9 and 0 <= gy < 9 and SEAL_GLYPH[gy][gx] == "#"
            v = 30 if carved else (235 if edge else 200)
            px[x0 + x, y0 + y] = (v, v, v, 255)


def main():
    rng = random.Random(1907)
    c = Canvas()
    cheong(c, rng, 3, 2)
    geom(c, rng, 3 + CELL + GAP - 12, 2)
    c.splash(rng, 44, 43, 3, 2, 3, 4.0)
    c.splash(rng, 37, 54, 3 + CELL + GAP - 12, 2, 4, 5.0)
    img = c.to_image()
    seal(img, W - 13, H - 14)
    path = out_path("sprites", "title_logo.png")
    img.save(path)
    os.makedirs(os.path.join(ROOT, "tools", "_preview"), exist_ok=True)
    preview(img, os.path.join(ROOT, "tools", "_preview", "title_logo.png"), scale=4)
    print("저장:", path)


if __name__ == "__main__":
    main()
