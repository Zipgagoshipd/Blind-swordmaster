"""색 인형: puppet.py 와 같은 방식(부위를 4배로 칠한 뒤 줄이기)으로 그리되, 부위마다 색을 준다.

이야기 장면처럼 눈으로 보는 화면에 쓴다.
  바깥 윤곽      그 부위 색을 아주 어둡게 한 선 (검정 대신 제 색이 남아 덜 딱딱하다)
  안쪽 윤곽      앞 부위가 뒤 부위를 가리는 자리, 부위 색을 어둡게
  빛 받는 쪽     윤곽 바로 안쪽 한 칸을 밝게
  그늘 쪽        윤곽 바로 안쪽 두 칸을 어둡게

gray=True 로 구우면 같은 그림을 게임 속 먹선(회색조) 그림으로 굽는다 (소리로만 보이는 장면용).
"""
import math

import numpy as np
from PIL import Image, ImageDraw

from puppet import S, _polyline_pixels

WARM_LIGHT = (255, 238, 205)
COOL_DARK = (18, 14, 38)
LINE_DARK = (12, 8, 22)


def rgb(c):
    """'#rrggbb' 또는 (r, g, b) → (r, g, b)"""
    if isinstance(c, str):
        c = c.lstrip("#")
        return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16))
    return tuple(int(v) for v in c[:3])


def mix(a, b, t):
    a, b = rgb(a), rgb(b)
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def brightness(c):
    r, g, b = rgb(c)
    return (r * 299 + g * 587 + b * 114) / 1000.0


class CMat:
    """부위의 색: 바탕, 밝은 쪽, 그늘, 윤곽선. 안 주면 바탕에서 만든다.
    group 이 같은 부위끼리는 맞닿아도 안쪽 윤곽을 긋지 않는다. inner=False 면 이 부위는 안쪽 윤곽이 없다."""

    def __init__(self, base, light=None, dark=None, line=None, group=None, inner=True):
        self.base = rgb(base)
        self.light = rgb(light) if light is not None else mix(self.base, WARM_LIGHT, 0.3)
        self.dark = rgb(dark) if dark is not None else mix(self.base, COOL_DARK, 0.38)
        self.line = rgb(line) if line is not None else mix(self.base, LINE_DARK, 0.75)
        self.group = group
        self.inner = inner

    def gray(self):
        """먹선 그림으로 구울 때의 밝기 (바탕, 밝은 쪽, 그늘)"""
        v = int(18 + brightness(self.base) * 0.33)
        return v, min(v + 24, 120), max(v - 10, 10)


class CPuppet:
    def __init__(self, w, h, light=1, gray=False):
        """light: 빛이 오는 쪽 (1 이면 오른쪽 위, -1 이면 왼쪽 위)"""
        self.w, self.h = w, h
        self.light = light
        self.gray = gray
        self.big = np.zeros((h * S, w * S), np.int32)
        self.mats = [None]
        self.strokes = []   # (z, 점들, 색, 가둘 부위)
        self.dots = []      # (z, x, y, 색)

    # ------------------------------------------------------------ 부위

    def part(self, mat):
        self.mats.append(mat)
        return len(self.mats) - 1

    def _stamp(self, label, draw_fn):
        m = Image.new("L", (self.w * S, self.h * S), 0)
        draw_fn(ImageDraw.Draw(m))
        self.big[np.asarray(m) > 127] = label

    def poly(self, label, pts):
        if len(pts) < 3:
            return
        self._stamp(label, lambda d: d.polygon([(x * S, y * S) for x, y in pts], fill=255))

    def ellipse(self, label, cx, cy, rx, ry):
        self._stamp(label, lambda d: d.ellipse([(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S], fill=255))

    def capsule(self, label, p0, p1, r0, r1=None):
        """끝이 둥근 막대 (팔다리). 두께가 r0 에서 r1 로 가늘어진다."""
        r1 = r0 if r1 is None else r1
        dx, dy = p1[0] - p0[0], p1[1] - p0[1]
        d = math.hypot(dx, dy) or 1e-6
        nx, ny = -dy / d, dx / d
        quad = [(p0[0] + nx * r0, p0[1] + ny * r0), (p1[0] + nx * r1, p1[1] + ny * r1),
                (p1[0] - nx * r1, p1[1] - ny * r1), (p0[0] - nx * r0, p0[1] - ny * r0)]

        def draw(dr):
            dr.polygon([(x * S, y * S) for x, y in quad], fill=255)
            for (cx, cy), r in ((p0, r0), (p1, r1)):
                dr.ellipse([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=255)
        self._stamp(label, draw)

    def stamp(self, rows, x0, y0, legend):
        """손으로 찍은 픽셀 그림. legend: 글자 → (부위 번호 또는 None, 색 또는 None).
        부위 번호가 있으면 그 칸을 그 부위로 채우고, 색이 있으면 다 구운 뒤 그 색으로 덮는다. '.' 은 빈칸."""
        z = len(self.mats)
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch == "." or ch not in legend:
                    continue
                label, col = legend[ch]
                x, y = x0 + i, y0 + j
                if not (0 <= x < self.w and 0 <= y < self.h):
                    continue
                if label is not None:
                    self.big[y * S:(y + 1) * S, x * S:(x + 1) * S] = label
                if col is not None:
                    self.dots.append((z, x, y, rgb(col)))

    # ------------------------------------------------------------ 선과 점 (1배 크기에 바로 긋는다)

    def line(self, pts, col, clip=None):
        """한 칸 굵기 선. clip 을 주면 그 부위 안에만 (윤곽은 건드리지 않고) 긋는다."""
        self.strokes.append((len(self.mats), [(float(x), float(y)) for x, y in pts], rgb(col), clip))

    def dot(self, x, y, col):
        self.dots.append((len(self.mats), x, y, rgb(col)))

    # ------------------------------------------------------------ 굽기

    def _labels(self):
        h, w = self.h, self.w
        n = len(self.mats)
        blocks = self.big.reshape(h, S, w, S).transpose(0, 2, 1, 3).reshape(h, w, S * S)
        counts = np.stack([(blocks == k).sum(-1) for k in range(n)], -1)
        score = counts[..., 1:] * 1000 + np.arange(1, n)[None, None, :]
        lab = np.argmax(score, -1) + 1
        lab[counts[..., 0] >= 10] = 0
        return lab

    def render(self):
        h, w = self.h, self.w
        lab = self._labels()
        filled = lab > 0

        def shifted(a, dx, dy, fill=False):
            p = np.pad(a, 2, constant_values=fill)
            return p[2 + dy:2 + dy + h, 2 + dx:2 + dx + w]

        empty = ~filled
        outer = filled & (shifted(empty, 0, -1, True) | shifted(empty, 0, 1, True)
                          | shifted(empty, -1, 0, True) | shifted(empty, 1, 0, True))
        names = {}
        gid = np.array([0] + [names.setdefault(m.group, len(names) + 1) if m.group is not None else 1000 + k
                              for k, m in enumerate(self.mats[1:], 1)])
        g = gid[lab]
        inner_ok = np.array([False] + [bool(m.inner) for m in self.mats[1:]])

        def behind(dx, dy):
            nb = shifted(lab, dx, dy)
            return (nb != 0) & (nb < lab) & (gid[nb] != g)
        inner = filled & ~outer & (behind(0, -1) | behind(0, 1) | behind(-1, 0) | behind(1, 0)) & inner_ok[lab]

        interior = filled & ~outer & ~inner
        edge = outer | inner
        lit_dx = 1 if self.light > 0 else -1
        # 빛 받는 쪽: 위나 빛 쪽 한 칸 바깥이 윤곽
        rim = interior & (shifted(edge, 0, -1) | shifted(edge, lit_dx, 0))
        # 그늘: 아래나 반대쪽 두 칸 안에 윤곽
        shade = interior & ~rim & (shifted(edge, 0, 1) | shifted(edge, 0, 2) | shifted(edge, -lit_dx, 0)
                                   | shifted(edge, -lit_dx, 1))

        out = np.zeros((h, w, 4), np.uint8)
        if self.gray:
            vals = [(0, 0, 0)] + [m.gray() for m in self.mats[1:]]
            fill = np.array([v[0] for v in vals])
            rimv = np.array([v[1] for v in vals])
            shadev = np.array([v[2] for v in vals])
            lum = np.zeros((h, w), np.int32)
            lum[filled] = fill[lab[filled]]
            lum[shade] = shadev[lab[shade]]
            lum[rim] = rimv[lab[rim]]
            lum[inner] = 185
            lum[outer] = 255
            for c in range(3):
                out[..., c] = np.clip(lum, 0, 255)
        else:
            table = {"base": [], "light": [], "dark": [], "line": []}
            for m in [None] + self.mats[1:]:
                for k in table:
                    table[k].append((0, 0, 0) if m is None else getattr(m, k))
            arr = {k: np.array(v, np.int32) for k, v in table.items()}
            col = arr["base"][lab]
            col[shade] = arr["dark"][lab[shade]]
            col[rim] = arr["light"][lab[rim]]
            # 안쪽 윤곽은 바탕과 그늘 사이 (너무 진하면 그림이 조각난다)
            inner_col = (arr["dark"][lab] * 2 + arr["line"][lab]) // 3
            col[inner] = inner_col[inner]
            col[outer] = arr["line"][lab[outer]]
            out[..., :3] = np.clip(col, 0, 255)
        alpha = filled.copy()

        for z, pts, c, clip in self.strokes:
            for x, y in _polyline_pixels(pts):
                if not (0 <= x < w and 0 <= y < h):
                    continue
                under = lab[y, x]
                if clip is not None:
                    if under != clip or edge[y, x]:
                        continue
                elif under >= z:
                    continue
                out[y, x, :3] = self._paint(c)
                alpha[y, x] = True
        for z, x, y, c in self.dots:
            x, y = int(math.floor(x)), int(math.floor(y))
            if 0 <= x < w and 0 <= y < h and lab[y, x] < z:
                out[y, x, :3] = self._paint(c)
                alpha[y, x] = True
        out[..., 3] = np.where(alpha, 255, 0).astype(np.uint8)
        return Image.fromarray(out, "RGBA")

    def _paint(self, c):
        if not self.gray:
            return c
        v = int(min(255, 110 + brightness(c) * 0.6))
        return (v, v, v)


def sheet(rows, fw, fh, cols):
    """rows: [[이미지, ...], ...] → 한 장 (줄마다 동작 하나)"""
    img = Image.new("RGBA", (fw * cols, fh * len(rows)), (0, 0, 0, 0))
    for r, frames in enumerate(rows):
        for c, fr in enumerate(frames[:cols]):
            img.alpha_composite(fr, (c * fw, r * fh))
    return img
