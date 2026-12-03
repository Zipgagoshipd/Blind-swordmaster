"""뼈대 인형 그리기: 몸의 부위를 도형으로 겹쳐 놓고, 4배로 크게 칠한 뒤 줄여서 깨끗한 픽셀 선화로 만든다.

색은 회색조 밝기 하나뿐이다. 게임 안에서 소리 색으로 물들인다.
  255   바깥 윤곽 (가장 밝은 먹선)
  ~185  앞 부위가 뒤 부위를 가리는 자리의 안쪽 윤곽
  ~120  주름, 무늬 같은 잔선
  20~80 안쪽 면 (빛 받는 쪽 가장자리는 조금 밝고 반대쪽은 어둡다)

부위 번호가 곧 그린 순서다. 나중에 만든 부위가 앞에 온다.
선(line)도 만든 때의 순서를 기억해서, 그보다 앞에 있는 부위 밑으로는 그려지지 않는다.
"""
import math

import numpy as np
from PIL import Image, ImageDraw

S = 4            # 크게 칠하는 배율
OUTER = 255
INNER = 185
FOLD = 120
FAINT = 80


class Mat:
    """부위의 면 성질: 바탕 밝기, 빛 받는 가장자리, 그늘 가장자리, 안쪽 윤곽 밝기 (None 이면 안 그음).
    group 이 같은 부위끼리는 맞닿아도 안쪽 윤곽을 긋지 않는다 (한 덩어리로 보이게)."""

    def __init__(self, fill, rim=None, shade=None, inner=INNER, group=None):
        self.fill = fill
        self.rim = min(fill + 26, 110) if rim is None else rim
        self.shade = max(fill - 12, 12) if shade is None else shade
        self.inner = inner
        self.group = group


class Puppet:
    def __init__(self, w, h, light=1, weight=None):
        """light: 빛이 오는 쪽 (1 이면 오른쪽 위, -1 이면 왼쪽 위).
        weight: 밝기를 주면 아래쪽 윤곽 안쪽에 한 칸 더 그어 붓으로 누른 듯 굵게 한다."""
        self.w, self.h = w, h
        self.light = light
        self.weight = weight
        self.big = np.zeros((h * S, w * S), np.int32)
        self.mats = [None]
        self.strokes = []   # (z, 점들, 밝기, 가둘 부위)
        self.dots = []      # (z, x, y, 밝기)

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
        """손으로 찍은 픽셀 그림을 붙인다. (x0, y0) 는 그림 왼쪽 위 칸.
        legend: 글자 → (부위 번호 또는 None, 밝기 또는 None).
        부위 번호가 있으면 그 칸을 그 부위로 채우고, 밝기가 있으면 다 구운 뒤 그 밝기로 덮어 칠한다
        (나중에 만든 부위에 가려지면 안 칠한다). '.' 은 빈칸."""
        z = len(self.mats)
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch == "." or ch not in legend:
                    continue
                label, lum = legend[ch]
                x, y = x0 + i, y0 + j
                if not (0 <= x < self.w and 0 <= y < self.h):
                    continue
                if label is not None:
                    self.big[y * S:(y + 1) * S, x * S:(x + 1) * S] = label
                if lum is not None:
                    self.dots.append((z, x, y, lum))

    # ------------------------------------------------------------ 선과 점 (1배 크기에 바로 긋는다)

    def line(self, pts, lum, clip=None):
        """한 칸 굵기 선. clip 을 주면 그 부위 안에만 긋는다 (주름). 아니면 몸 밖으로도 나간다 (지팡이, 칼, 끈)."""
        self.strokes.append((len(self.mats), [(float(x), float(y)) for x, y in pts], lum, clip))

    def dot(self, x, y, lum):
        self.dots.append((len(self.mats), x, y, lum))

    # ------------------------------------------------------------ 굽기

    def render(self):
        h, w = self.h, self.w
        n = len(self.mats)
        blocks = self.big.reshape(h, S, w, S).transpose(0, 2, 1, 3).reshape(h, w, S * S)
        counts = np.stack([(blocks == k).sum(-1) for k in range(n)], -1)
        # 가장 많이 덮은 부위 (같으면 앞에 그린 것). 빈 자리가 열 칸 이상이면 비운다.
        score = counts[..., 1:] * 1000 + np.arange(1, n)[None, None, :]
        lab = np.argmax(score, -1) + 1
        lab[counts[..., 0] >= 10] = 0

        lum = np.zeros((h, w), np.int32)
        pad = np.pad(lab, 1)
        up, down = pad[:-2, 1:-1], pad[2:, 1:-1]
        left, right = pad[1:-1, :-2], pad[1:-1, 2:]
        filled = lab > 0
        outer = filled & ((up == 0) | (down == 0) | (left == 0) | (right == 0))
        names = {}
        gid = np.array([0] + [names.setdefault(m.group, len(names) + 1) if m.group is not None else 1000 + k
                              for k, m in enumerate(self.mats[1:], 1)])
        g = gid[lab]
        behind = lambda nb: (nb != 0) & (nb < lab) & (gid[nb] != g)
        inner = filled & ~outer & (behind(up) | behind(down) | behind(left) | behind(right))
        # 빛 받는 쪽 / 그늘 쪽 띠: 바깥 윤곽 바로 안쪽 한 칸 (부위끼리 맞닿은 곳에는 띠를 두지 않는다)
        interior = filled & ~outer
        po = np.pad(outer, 1)
        o_up, o_down = po[:-2, 1:-1], po[2:, 1:-1]
        o_left, o_right = po[1:-1, :-2], po[1:-1, 2:]
        o_lit, o_dark = (o_right, o_left) if self.light > 0 else (o_left, o_right)
        rim = interior & (o_up | o_lit)
        shade = interior & (o_down | o_dark) & ~rim

        fill = np.array([0] + [m.fill for m in self.mats[1:]])
        rimv = np.array([0] + [m.rim for m in self.mats[1:]])
        shadev = np.array([0] + [m.shade for m in self.mats[1:]])
        innerv = np.array([0] + [(m.inner if m.inner is not None else -1) for m in self.mats[1:]])
        lum[filled] = fill[lab[filled]]
        lum[shade] = shadev[lab[shade]]
        lum[rim] = rimv[lab[rim]]
        if self.weight is not None:
            # 붓 누름: 아래쪽 윤곽을 한 칸 더 굵게 (먹이 고인 듯)
            heavy = interior & o_down
            lum[heavy] = np.maximum(lum[heavy], self.weight)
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

        out = np.zeros((h, w, 4), np.uint8)
        v8 = np.clip(lum, 0, 255).astype(np.uint8)
        out[..., 0] = v8
        out[..., 1] = v8
        out[..., 2] = v8
        out[..., 3] = np.where(alpha, 255, 0).astype(np.uint8)
        return Image.fromarray(out, "RGBA")


def _polyline_pixels(pts):
    """꺾은선을 픽셀 단위 선으로 (모서리 겹침 없이)."""
    out = []
    seen = set()
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        for p in _line(x0, y0, x1, y1):
            if p not in seen:
                seen.add(p)
                out.append(p)
    if len(pts) == 1:
        out.append((int(math.floor(pts[0][0])), int(math.floor(pts[0][1]))))
    return _pixel_perfect(out)


def _line(x0, y0, x1, y1):
    """두 점 사이 픽셀 (가로세로 한 칸씩, 떨림 없이)."""
    ax, ay = int(math.floor(x0)), int(math.floor(y0))
    bx, by = int(math.floor(x1)), int(math.floor(y1))
    dx, dy = abs(bx - ax), -abs(by - ay)
    sx = 1 if ax < bx else -1
    sy = 1 if ay < by else -1
    err = dx + dy
    pts = []
    while True:
        pts.append((ax, ay))
        if ax == bx and ay == by:
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            ax += sx
        if e2 <= dx:
            err += dx
            ay += sy
    return pts


def _pixel_perfect(pts):
    """ㄴ자로 꺾인 군더더기 픽셀을 뺀다 (선이 한 칸 굵기로 매끈하게)."""
    if len(pts) < 3:
        return pts
    keep = [pts[0]]
    i = 1
    while i < len(pts) - 1:
        a, b, c = keep[-1], pts[i], pts[i + 1]
        if (a[0] == b[0] or a[1] == b[1]) and (b[0] == c[0] or b[1] == c[1]) and a[0] != c[0] and a[1] != c[1]:
            i += 1
            continue
        keep.append(b)
        i += 1
    keep.append(pts[-1])
    return keep


# ------------------------------------------------------------ 자세 도우미

def ik(root, target, l1, l2, prefer):
    """두 마디 팔다리: 뿌리와 끝 사이의 관절 자리. prefer 쪽으로 굽은 답을 고른다."""
    dx, dy = target[0] - root[0], target[1] - root[1]
    d = math.hypot(dx, dy)
    d = max(min(d, l1 + l2 - 1e-3), abs(l1 - l2) + 1e-3, 1e-3)
    a0 = math.atan2(dy, dx)
    c = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
    off = math.acos(max(-1.0, min(1.0, c)))
    best = None
    for s in (1, -1):
        a = a0 + s * off
        j = (root[0] + l1 * math.cos(a), root[1] + l1 * math.sin(a))
        score = (j[0] - root[0]) * prefer[0] + (j[1] - root[1]) * prefer[1]
        if best is None or score > best[0]:
            best = (score, j)
    return best[1]


def lerp(a, b, t):
    return a + (b - a) * t


def add(p, q, k=1.0):
    return (p[0] + q[0] * k, p[1] + q[1] * k)


def rot(v, deg):
    a = math.radians(deg)
    return (v[0] * math.cos(a) - v[1] * math.sin(a), v[0] * math.sin(a) + v[1] * math.cos(a))


def from_angle(deg, length):
    """0도는 오른쪽, 90도는 아래 (화면 좌표)."""
    a = math.radians(deg)
    return (math.cos(a) * length, math.sin(a) * length)


def sheet(rows, fw, fh, cols):
    img = Image.new("RGBA", (fw * cols, fh * len(rows)), (0, 0, 0, 0))
    for r, frames in enumerate(rows):
        for c, fr in enumerate(frames):
            img.paste(fr, (c * fw, r * fh))
    return img


def preview(img, path, scale=4, bg=(14, 14, 22)):
    big = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    base = Image.new("RGBA", big.size, bg + (255,))
    base.alpha_composite(big)
    base.save(path)
