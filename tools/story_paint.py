"""이야기 장면 배경을 칠하는 붓들. 한 칸이 한 점인 픽셀 그림을 바로 칠한다.

하늘처럼 넓게 번지는 색은 4x4 바이어 무늬로 두 색을 섞고(디더), 건물은 점 하나하나 자리를 정해 그린다.
"""
import math
import random

from PIL import Image, ImageDraw

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def rgb(c):
    if isinstance(c, str):
        c = c.lstrip("#")
        return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16))
    return tuple(int(v) for v in c[:3])


def mix(a, b, t):
    a, b = rgb(a), rgb(b)
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def dither(x, y, t):
    """t(0..1) 만큼 섞을 때 이 점은 두 번째 색인가"""
    return t * 16.0 > BAYER[y % 4][x % 4] + 0.5


class Canvas:
    def __init__(self, w, h, fill=(0, 0, 0)):
        self.w, self.h = w, h
        self.img = Image.new("RGB", (w, h), rgb(fill))
        self.d = ImageDraw.Draw(self.img)
        self.px = self.img.load()

    # ------------------------------------------------------------ 점, 선, 면

    def put(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = rgb(c)

    def get(self, x, y):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[x, y]
        return (0, 0, 0)

    def blend(self, x, y, c, a):
        """반투명으로 덧칠 (a: 0..1)"""
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h and a > 0.0:
            self.px[x, y] = mix(self.px[x, y], c, min(a, 1.0))

    def rect(self, x0, y0, x1, y1, c):
        """양 끝을 포함하는 네모"""
        if x1 < x0 or y1 < y0:
            return
        self.d.rectangle([int(x0), int(y0), int(x1), int(y1)], fill=rgb(c))

    def hline(self, x0, x1, y, c):
        self.rect(min(x0, x1), y, max(x0, x1), y, c)

    def vline(self, x, y0, y1, c):
        self.rect(x, min(y0, y1), x, max(y0, y1), c)

    def line(self, pts, c, width=1):
        self.d.line([(round(x), round(y)) for x, y in pts], fill=rgb(c), width=width)

    def poly(self, pts, c):
        self.d.polygon([(round(x), round(y)) for x, y in pts], fill=rgb(c))

    def ellipse(self, cx, cy, rx, ry, c):
        self.d.ellipse([round(cx - rx), round(cy - ry), round(cx + rx), round(cy + ry)], fill=rgb(c))

    # ------------------------------------------------------------ 번지는 색

    def vgrad(self, x0, y0, x1, y1, stops):
        """위에서 아래로 여러 색을 차례로 (stops: [(0..1, 색), ...]) 디더로 섞는다."""
        stops = [(t, rgb(c)) for t, c in stops]
        hh = max(1, y1 - y0)
        for y in range(max(0, y0), min(self.h, y1 + 1)):
            t = (y - y0) / hh
            for i in range(len(stops) - 1):
                if stops[i][0] <= t <= stops[i + 1][0]:
                    a, b = stops[i], stops[i + 1]
                    f = (t - a[0]) / max(1e-6, b[0] - a[0])
                    break
            else:
                a = b = stops[-1]
                f = 0.0
            for x in range(max(0, x0), min(self.w, x1 + 1)):
                self.px[x, y] = b[1] if dither(x, y, f) else a[1]

    def bands(self, x0, y0, x1, y1, colors, soft=3):
        """하늘처럼 고르게 나뉜 색 띠. 띠 경계 soft 픽셀만 디더로 섞어 계단이 덜 보이게 한다."""
        colors = [rgb(c) for c in colors]
        n = len(colors)
        hh = max(1, y1 - y0 + 1)
        for y in range(max(0, y0), min(self.h, y1 + 1)):
            pos = (y - y0) / hh * n
            i = min(n - 1, int(pos))
            frac = pos - i
            band_h = hh / n
            dist_next = (1.0 - frac) * band_h
            a = colors[i]
            b = colors[min(n - 1, i + 1)]
            f = 0.0
            if dist_next < soft and i < n - 1:
                f = 0.5 * (1.0 - dist_next / soft)
            dist_prev = frac * band_h
            if dist_prev < soft and i > 0:
                b = colors[i - 1]
                f = 0.5 * (1.0 - dist_prev / soft)
            for x in range(max(0, x0), min(self.w, x1 + 1)):
                self.px[x, y] = b if dither(x, y, f) else a

    def glow(self, cx, cy, r, c, strength=1.0, steps=4):
        """둥근 빛 번짐: 가운데로 갈수록 진하게, 가장자리는 디더로 흩어진다."""
        c = rgb(c)
        for y in range(int(cy - r), int(cy + r) + 1):
            for x in range(int(cx - r), int(cx + r) + 1):
                d = math.hypot(x - cx, y - cy) / r
                if d >= 1.0 or not (0 <= x < self.w and 0 <= y < self.h):
                    continue
                k = (1.0 - d) ** 1.6 * strength
                level = math.floor(k * steps + (BAYER[y % 4][x % 4] / 16.0)) / steps
                if level > 0:
                    self.px[x, y] = mix(self.px[x, y], c, min(level, 1.0) * 0.85)

    def haze(self, y0, y1, c, top_a, bottom_a, x0=0, x1=None):
        """옅은 안개 띠: 위에서 아래로 짙어지거나 옅어진다 (디더)"""
        x1 = self.w - 1 if x1 is None else x1
        for y in range(max(0, y0), min(self.h, y1 + 1)):
            t = (y - y0) / max(1, y1 - y0)
            a = top_a + (bottom_a - top_a) * t
            for x in range(max(0, x0), min(self.w, x1 + 1)):
                if dither(x, y, a * 2.0 if a < 0.5 else 1.0):
                    self.px[x, y] = mix(self.px[x, y], c, min(0.55, a + 0.2))

    def ring_glow(self, cx, cy, r0, r1, c, a0, steps=5):
        """둥근 빛: r0 에서 r1 까지 몇 겹의 고리로 옅어진다 (픽셀 그림처럼 계단이 진다)."""
        for y in range(int(cy - r1), int(cy + r1) + 1):
            for x in range(int(cx - r1), int(cx + r1) + 1):
                d = math.hypot(x - cx, y - cy)
                if d < r0 or d > r1:
                    continue
                t = (d - r0) / max(1e-6, r1 - r0)
                self.blend(x, y, c, a0 * math.ceil((1.0 - t) * steps) / steps)

    def soft_haze(self, y0, y1, c, a_mid, seed, x0=0, x1=None, steps=6):
        """안개 띠: 가운데가 짙고 위아래로 옅어진다. 옆으로는 물결처럼 짙고 옅음이 바뀐다."""
        x1 = self.w - 1 if x1 is None else x1
        n = Noise1D(seed, 34)
        for x in range(max(0, x0), min(self.w, x1 + 1)):
            k = 0.45 + n(x) * 1.1
            for y in range(max(0, y0), min(self.h, y1 + 1)):
                t = (y - y0) / max(1, y1 - y0)
                a = a_mid * k * math.sin(t * math.pi)
                self.blend(x, y, c, round(a * steps) / steps)

    def save(self, path):
        self.img.save(path)


class Layer(Canvas):
    """빈 곳이 있는 한 겹 (빈 곳은 KEY 색). 다 그린 뒤 grade 로 색을 고쳐 다른 그림 위에 얹는다."""
    KEY = (255, 0, 255)

    def __init__(self, w, h):
        super().__init__(w, h, self.KEY)

    def blend(self, x, y, c, a):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h and self.px[x, y] != self.KEY:
            super().blend(x, y, c, a)

    def onto(self, dst, grade=None):
        for y in range(self.h):
            for x in range(self.w):
                p = self.px[x, y]
                if p != self.KEY:
                    dst.px[x, y] = grade(p, x, y) if grade else p


# ------------------------------------------------------------ 잔물결 같은 1차원 잡음

class Noise1D:
    def __init__(self, seed, scale, octaves=3):
        self.rng = random.Random(seed)
        self.scale = scale
        self.octaves = octaves
        self.vals = [self.rng.random() for _ in range(4096)]

    def _v(self, i):
        return self.vals[i % len(self.vals)]

    def _smooth(self, x):
        i = math.floor(x)
        f = x - i
        f = f * f * (3 - 2 * f)
        return self._v(i) * (1 - f) + self._v(i + 1) * f

    def __call__(self, x):
        total, amp, freq, norm = 0.0, 1.0, 1.0 / self.scale, 0.0
        for o in range(self.octaves):
            total += self._smooth(x * freq + o * 31.7) * amp
            norm += amp
            amp *= 0.5
            freq *= 2.0
        return total / norm


def ridge_line(width, seed, base, height, scale, peaks=()):
    """산등성이 높이 (x 마다 y). peaks: [(x, 높이, 너비)] 로 봉우리를 솟게 한다."""
    n = Noise1D(seed, scale)
    ys = []
    for x in range(width):
        h = n(x) * height
        for px, ph, pw in peaks:
            d = (x - px) / pw
            h += ph * math.exp(-d * d)
        ys.append(base - h)
    return ys
