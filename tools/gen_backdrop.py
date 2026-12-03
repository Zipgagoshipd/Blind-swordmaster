"""배경 소품 생성기: 테마마다 64x96 칸 4개짜리 한 줄 시트.

대숲(대나무), 마을(초가, 장독대, 울타리, 감나무), 절(석등, 석탑, 소나무, 담장),
종루(기둥, 창살, 등롱, 밧줄 더미).
지형보다 어둡게(먹선 130) 그려서 소리가 지나갈 때 뒤쪽 풍경처럼 희미하게 드러난다.

실행: python3 tools/gen_backdrop.py [미리보기 폴더]
"""
import math

from art_common import Layered, out_path, preview, rng_for, sheet

W, H = 64, 96
INK_BG = 130    # 배경 먹선 (지형 255 보다 흐리게)
MID_BG = 85
DIM_BG = 55
FILL_BG = 16


def new():
    return Layered(W, H)


def done(L):
    return L.render(fill=FILL_BG, ink=INK_BG)


# ---------------------------------------------------------------- 대숲

def stalk(L, x, top, lean, rng, width=3):
    """대나무 줄기 하나: 마디마다 가로 금, 끝에 잎."""
    pts = []
    for y in range(top, H):
        t = (H - y) / float(H - top)
        pts.append((x + lean * t * t, y))
    L.limb_path(pts, width)
    y = H - rng.randint(8, 14)
    while y > top + 6:
        t = (H - y) / float(H - top)
        cx = x + lean * t * t
        L.detail([(cx - 1, y), (cx + width - 2, y)], value=MID_BG)
        # 마디에서 뻗은 잔가지와 잎
        if rng.random() < 0.35 and y < H - 30:
            d = rng.choice((-1, 1))
            L.prop([(cx, y), (cx + d * 6, y - 4)], value=DIM_BG)
            L.prop([(cx + d * 6, y - 4), (cx + d * 11, y - 3)], value=MID_BG)
        y -= rng.randint(11, 16)
    tx = x + lean
    for k in range(4):
        d = -1 if k % 2 == 0 else 1
        ly = top + 2 + k * 4
        L.prop([(tx, ly), (tx + d * (7 + k), ly + 3)], value=MID_BG)


def bamboo_grove(seed, count):
    L = new()
    rng = rng_for("bamboo", seed)
    xs = sorted(rng.sample(range(10, 54), count))
    for x in xs:
        stalk(L, x, rng.randint(4, 30), rng.randint(-6, 6), rng, width=rng.choice((2, 3, 3)))
    # 밑동 풀
    for _ in range(10):
        gx = rng.randint(4, 60)
        L.prop([(gx, H - 1), (gx + rng.randint(-3, 3), H - rng.randint(3, 7))], value=DIM_BG)
    return done(L)


def rocks():
    L = new()
    rng = rng_for("rocks")
    L.poly([(8, 95), (12, 80), (22, 74), (34, 76), (40, 86), (42, 95)])
    L.poly([(36, 95), (40, 84), (50, 82), (58, 88), (60, 95)])
    L.detail([(16, 84), (24, 80), (30, 82)], value=MID_BG)
    L.detail([(44, 90), (50, 87)], value=DIM_BG)
    for _ in range(8):
        gx = rng.randint(2, 62)
        L.prop([(gx, H - 1), (gx + rng.randint(-2, 2), H - rng.randint(3, 8))], value=DIM_BG)
    stalk(L, 54, 30, 4, rng, width=2)
    return done(L)


# ---------------------------------------------------------------- 마을

def thatched_house():
    L = new()
    # 초가 지붕: 둥근 볏짚 더미
    L.ellipse(2, 46, 62, 74)
    L.rect(6, 60, 58, 66)
    # 벽과 기둥
    L.rect(9, 66, 55, 95)
    for x in (9, 31, 54):
        L.detail([(x, 67), (x, 95)], value=MID_BG)
    # 창호지 문: 살 무늬
    for x0 in (14, 37):
        L.detail([(x0, 72), (x0 + 12, 72), (x0 + 12, 92), (x0, 92), (x0, 72)], value=MID_BG)
        for k in range(1, 4):
            L.detail([(x0 + k * 3, 73), (x0 + k * 3, 91)], value=DIM_BG)
        for k in range(1, 5):
            L.detail([(x0 + 1, 72 + k * 4), (x0 + 11, 72 + k * 4)], value=DIM_BG)
    # 지붕 새끼줄
    for x in range(8, 58, 7):
        L.detail([(x, 50), (x - 2, 64)], value=DIM_BG)
    # 툇마루
    L.prop([(6, 88), (58, 88)], value=MID_BG)
    return done(L)


def jar_terrace():
    L = new()
    L.rect(4, 86, 60, 95)
    L.detail([(4, 90), (60, 90)], value=DIM_BG)
    for cx, w, h in ((14, 9, 18), (32, 11, 22), (50, 8, 15)):
        top = 86 - h
        L.ellipse(cx - w, top + 4, cx + w, 86)
        L.rect(cx - w + 3, top, cx + w - 3, top + 5)
        L.detail([(cx - w + 2, top + 10), (cx + w - 2, top + 10)], value=MID_BG)
    return done(L)


def brush_fence():
    L = new()
    rng = rng_for("fence")
    for x in range(2, 62, 3):
        top = 64 + rng.randint(-3, 3)
        L.limb([(x), top], [(x + rng.randint(-1, 1)), 95], 1)
    L.rect(0, 72, 63, 73)
    L.rect(0, 85, 63, 86)
    # 사립문 기둥
    L.rect(28, 56, 30, 95)
    L.rect(44, 56, 46, 95)
    return done(L)


def persimmon_tree():
    L = new()
    rng = rng_for("persimmon")
    L.limb_path([(32, 95), (31, 80), (33, 66), (30, 54)], 4)

    def branch(x, y, ang, length, depth):
        if depth == 0 or length < 4:
            return
        x2 = x + math.cos(ang) * length
        y2 = y - math.sin(ang) * length
        L.limb([x, y], [x2, y2], 2 if depth > 2 else 1)
        if depth <= 2 and rng.random() < 0.5:
            L.prop_px(int(x2), int(y2) + 2, INK_BG)
            L.prop_px(int(x2) + 1, int(y2) + 2, MID_BG)
        branch(x2, y2, ang + rng.uniform(0.25, 0.6), length * 0.72, depth - 1)
        branch(x2, y2, ang - rng.uniform(0.25, 0.6), length * 0.7, depth - 1)

    branch(30, 56, math.pi / 2, 16, 4)
    branch(32, 72, math.pi * 0.2, 12, 3)
    branch(31, 76, math.pi * 0.8, 11, 3)
    return done(L)


# ---------------------------------------------------------------- 절

def stone_lantern():
    L = new()
    cx = 32
    L.rect(cx - 12, 88, cx + 12, 95)       # 받침
    L.rect(cx - 7, 82, cx + 7, 88)
    L.rect(cx - 3, 56, cx + 3, 82)        # 기둥
    L.rect(cx - 9, 50, cx + 9, 56)        # 받침돌
    L.rect(cx - 7, 36, cx + 7, 50)        # 불집
    L.poly([(cx - 14, 36), (cx, 26), (cx + 14, 36)])  # 지붕돌
    L.rect(cx - 2, 20, cx + 2, 26)        # 보주
    L.detail([(cx - 3, 40), (cx + 3, 40), (cx + 3, 47), (cx - 3, 47), (cx - 3, 40)], value=MID_BG)
    L.detail([(cx - 10, 91), (cx + 10, 91)], value=DIM_BG)
    return done(L)


def stone_pagoda():
    L = new()
    cx = 32
    L.rect(cx - 18, 86, cx + 18, 95)
    y = 86
    for tier, w in enumerate((14, 11, 8)):
        body = 12 - tier * 2
        L.rect(cx - w + 3, y - body, cx + w - 3, y)
        y -= body
        L.poly([(cx - w - 3, y), (cx - w + 1, y - 4), (cx + w - 1, y - 4), (cx + w + 3, y)])
        L.detail([(cx - w - 2, y - 1), (cx + w + 2, y - 1)], value=MID_BG)
        y -= 4
    L.rect(cx - 1, y - 12, cx + 1, y)
    for k in range(3):
        L.detail([(cx - 3, y - 3 - k * 4), (cx + 3, y - 3 - k * 4)], value=MID_BG)
    return done(L)


def pine_tree():
    L = new()
    rng = rng_for("pine")
    trunk = [(30, 95), (32, 84), (29, 72), (34, 60), (31, 46), (35, 30)]
    L.limb_path(trunk, 4)
    for (x, y), w in (((35, 30), 16), ((31, 46), 20), ((34, 60), 15), ((29, 72), 12)):
        side = rng.choice((-1, 1))
        L.ellipse(x - w + side * 6, y - 6, x + w + side * 6, y + 2)
        for k in range(5):
            nx = x + side * 6 + rng.randint(-w + 2, w - 2)
            L.detail([(nx, y - 4), (nx + 2, y - 1)], value=MID_BG)
    L.detail([(31, 88), (33, 80)], value=DIM_BG)
    return done(L)


def temple_wall():
    L = new()
    L.rect(0, 62, 63, 95)
    L.poly([(0, 62), (4, 52), (60, 52), (63, 62)])
    for x in range(2, 62, 5):
        L.detail([(x, 53), (x, 61)], value=MID_BG)
    for y in range(68, 95, 8):
        off = 0 if (y // 8) % 2 == 0 else 6
        L.detail([(0, y), (63, y)], value=DIM_BG)
        for x in range(off, 64, 12):
            L.detail([(x, y), (x, y + 8)], value=DIM_BG)
    # 무너진 자리
    L.detail([(40, 62), (46, 70), (52, 64)], value=INK_BG)
    return done(L)


# ---------------------------------------------------------------- 종루

def wood_pillar():
    L = new()
    L.rect(26, 16, 37, 95)
    L.rect(14, 10, 49, 16)       # 창방
    L.rect(20, 4, 43, 10)        # 공포
    for x in (16, 24, 32, 40, 47):
        L.detail([(x, 11), (x, 15)], value=MID_BG)
    L.detail([(29, 20), (29, 90)], value=DIM_BG)
    L.detail([(34, 30), (34, 80)], value=DIM_BG)
    L.rect(22, 90, 41, 95)       # 주춧돌
    return done(L)


def lattice_window():
    L = new()
    L.rect(10, 30, 54, 76)
    L.detail([(12, 32), (52, 32), (52, 74), (12, 74), (12, 32)], value=INK_BG)
    for x in range(16, 52, 6):
        L.detail([(x, 33), (x, 73)], value=MID_BG)
    for y in range(38, 74, 6):
        L.detail([(13, y), (51, y)], value=MID_BG)
    return done(L)


def hanging_lantern():
    L = new()
    L.prop([(32, 0), (32, 30)], value=MID_BG)
    L.ellipse(22, 30, 42, 54)
    L.rect(26, 28, 38, 31)
    L.rect(26, 53, 38, 56)
    for x in (27, 32, 37):
        L.detail([(x, 32), (x, 52)], value=MID_BG)
    L.prop([(30, 56), (29, 64)], value=DIM_BG)
    L.prop([(34, 56), (35, 64)], value=DIM_BG)
    return done(L)


def rope_coil():
    L = new()
    L.ellipse(12, 78, 52, 95)
    L.ellipse(18, 70, 46, 86)
    for k in range(4):
        L.detail([(16 + k * 2, 86 - k * 3), (48 - k * 2, 86 - k * 3)], value=MID_BG)
    L.prop([(46, 74), (52, 60), (50, 44)], value=MID_BG)
    return done(L)


THEMES = {
    "bamboo": lambda: [bamboo_grove(1, 3), bamboo_grove(2, 2), rocks(), bamboo_grove(3, 4)],
    "village": lambda: [thatched_house(), jar_terrace(), brush_fence(), persimmon_tree()],
    "temple": lambda: [stone_lantern(), stone_pagoda(), pine_tree(), temple_wall()],
    "tower": lambda: [wood_pillar(), lattice_window(), hanging_lantern(), rope_coil()],
}


def build():
    out = {}
    for theme, make in THEMES.items():
        img = sheet([make()], W, H, 4)
        img.save(out_path("sprites", "backdrop_%s.png" % theme))
        out["backdrop_" + theme] = img
    return out


if __name__ == "__main__":
    import sys
    imgs = build()
    if len(sys.argv) > 1:
        for name, img in imgs.items():
            preview(img, "%s/%s_preview.png" % (sys.argv[1], name), 4)
    print("backdrop done")
