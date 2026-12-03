"""풍경 그리기: 부위를 겹쳐 칠한 뒤 먹선 그림으로 굽는다.

규칙은 puppet.py 와 같다 (나중에 칠한 부위가 앞, 바깥 윤곽이 가장 밝고, 앞 부위가 뒤 부위를 가린 자리에
안쪽 윤곽, 윗가장자리 안쪽은 빛을 받아 조금 밝다). 다만 크게 칠했다 줄이지 않고 1배로 바로 칠해서
화면만 한 큰 그림(먼 배경, 배경 소품)도 빨리 만든다.

render(level) 은 바깥 윤곽 밝기를 level 로 맞춰 전체를 눌러 준다. 먼 것일수록 낮게.
가로로 이어 붙일 그림은 tile=True 로 만들고 물체를 wrap() 으로 세 번 그린다 (가운데만 잘라 쓴다).
"""
import math

import numpy as np
from PIL import Image, ImageDraw

from puppet import Mat, _polyline_pixels  # noqa: F401  (Mat 은 풍경 그림에서도 같이 쓴다)

OUTER = 255


class Scene:
    def __init__(self, w, h, light=1, tile=False):
        """tile 이면 폭 w 짜리 그림을 가로로 이어 붙일 수 있게 세 배 폭에 그렸다가 가운데를 잘라 낸다."""
        self.w, self.h = w, h
        self.tile = tile
        self.cw = w * 3 if tile else w
        self.light = light
        self.img = Image.new("I", (self.cw, h), 0)
        self.d = ImageDraw.Draw(self.img)
        self.mats = [None]
        self.strokes = []   # (z, 점들, 밝기, 가둘 부위)
        self.dots = []

    def wrap(self, fn, x):
        """x 자리에 물체 하나. 이어 붙이는 그림이면 한 폭씩 밀어 세 번 그린다."""
        if self.tile:
            for k in range(3):
                fn(x + self.w * k)
        else:
            fn(x)

    # ------------------------------------------------------------ 부위

    def part(self, mat):
        self.mats.append(mat)
        return len(self.mats) - 1

    def poly(self, label, pts):
        if len(pts) >= 3:
            self.d.polygon([(round(x), round(y)) for x, y in pts], fill=label)

    def ellipse(self, label, cx, cy, rx, ry):
        self.d.ellipse([round(cx - rx), round(cy - ry), round(cx + rx), round(cy + ry)], fill=label)

    def rect(self, label, x0, y0, x1, y1):
        self.d.rectangle([round(x0), round(y0), round(x1), round(y1)], fill=label)

    def capsule(self, label, p0, p1, r0, r1=None):
        """끝이 둥근 막대. 두께가 r0 에서 r1 로 가늘어진다."""
        r1 = r0 if r1 is None else r1
        dx, dy = p1[0] - p0[0], p1[1] - p0[1]
        dist = math.hypot(dx, dy) or 1e-6
        nx, ny = -dy / dist, dx / dist
        self.poly(label, [(p0[0] + nx * r0, p0[1] + ny * r0), (p1[0] + nx * r1, p1[1] + ny * r1),
                          (p1[0] - nx * r1, p1[1] - ny * r1), (p0[0] - nx * r0, p0[1] - ny * r0)])
        for (cx, cy), r in ((p0, r0), (p1, r1)):
            if r >= 1.0:
                self.ellipse(label, cx, cy, r, r)

    def stroke(self, label, pts, width):
        """굵은 꺾은선 (줄기, 가지). 폭이 1 이면 한 픽셀 선 부위."""
        self.d.line([(round(x), round(y)) for x, y in pts], fill=label, width=max(1, int(round(width))))

    # ------------------------------------------------------------ 선과 점

    def line(self, pts, lum, clip=None):
        """한 칸 굵기 선. clip 을 주면 그 부위 안에만 긋는다 (결, 무늬). 아니면 밖으로도 나간다 (가지 끝, 줄)."""
        self.strokes.append((len(self.mats), [(float(x), float(y)) for x, y in pts], lum, clip))

    def dot(self, x, y, lum):
        self.dots.append((len(self.mats), x, y, lum))

    # ------------------------------------------------------------ 굽기

    def render(self, level=OUTER):
        lab = np.asarray(self.img, np.int32).copy()
        h, w = lab.shape
        n = len(self.mats)
        # 맨 가장자리는 이어진다고 보고 윤곽을 긋지 않는다 (잘린 줄기, 땅에 묻힌 아랫단)
        pad = np.pad(lab, 1, mode="edge")
        up, down = pad[:-2, 1:-1], pad[2:, 1:-1]
        left, right = pad[1:-1, :-2], pad[1:-1, 2:]
        filled = lab > 0
        outer = filled & ((up == 0) | (down == 0) | (left == 0) | (right == 0))
        names = {}
        gid = np.array([0] + [names.setdefault(m.group, len(names) + 1) if m.group is not None else 1000 + k
                              for k, m in enumerate(self.mats[1:], 1)])
        g = gid[lab]

        def behind(nb):
            return (nb != 0) & (nb < lab) & (gid[nb] != g)

        inner = filled & ~outer & (behind(up) | behind(down) | behind(left) | behind(right))
        interior = filled & ~outer
        po = np.pad(outer, 1, mode="edge")
        o_up, o_down = po[:-2, 1:-1], po[2:, 1:-1]
        o_left, o_right = po[1:-1, :-2], po[1:-1, 2:]
        o_lit, o_dark = (o_right, o_left) if self.light > 0 else (o_left, o_right)
        rim = interior & (o_up | o_lit)
        shade = interior & (o_down | o_dark) & ~rim

        fill = np.array([0] + [m.fill for m in self.mats[1:]])
        rimv = np.array([0] + [m.rim for m in self.mats[1:]])
        shadev = np.array([0] + [m.shade for m in self.mats[1:]])
        innerv = np.array([0] + [(m.inner if m.inner is not None else -1) for m in self.mats[1:]])
        lum = np.zeros((h, w), np.int32)
        lum[filled] = fill[lab[filled]]
        lum[shade] = shadev[lab[shade]]
        lum[rim] = rimv[lab[rim]]
        iv = innerv[lab]
        draw_inner = inner & (iv >= 0)
        lum[draw_inner] = iv[draw_inner]
        lum[outer] = OUTER
        alpha = filled.copy()
        edge = outer | draw_inner

        for z, pts, v, clip in self.strokes:
            for x, y in _polyline_pixels(pts):
                if not (0 <= x < w and 0 <= y < h):
                    continue
                under = lab[y, x]
                if clip is not None:
                    if under != clip or edge[y, x]:
                        continue
                elif under >= z:
                    continue
                lum[y, x] = v
                alpha[y, x] = True
        for z, x, y, v in self.dots:
            x, y = int(math.floor(x)), int(math.floor(y))
            if 0 <= x < w and 0 <= y < h and lab[y, x] < z:
                lum[y, x] = v
                alpha[y, x] = True

        if self.tile:
            lum = lum[:, self.w:self.w * 2]
            alpha = alpha[:, self.w:self.w * 2]
        v8 = np.clip(lum * (level / OUTER), 0, 255).astype(np.uint8)
        out = np.zeros(v8.shape + (4,), np.uint8)
        out[..., 0] = v8
        out[..., 1] = v8
        out[..., 2] = v8
        out[..., 3] = np.where(alpha, 255, 0).astype(np.uint8)
        return Image.fromarray(out, "RGBA")


def stack(images):
    """뒤에서 앞으로 겹친다 (먼 것부터)."""
    out = Image.new("RGBA", images[0].size, (0, 0, 0, 0))
    for im in images:
        out.alpha_composite(im)
    return out
