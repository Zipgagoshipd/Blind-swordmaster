"""배경 소품 생성기: 테마마다 64x96 칸 4개짜리 한 줄 시트. 아랫단이 땅에 닿는다.

대숲(대나무 무리, 바위와 풀), 마을(초가, 장독대, 싸리 울타리, 감나무),
절(석등, 석탑, 소나무, 기와 얹은 담), 종루(기둥과 공포, 띠살 창, 청사초롱, 사려 둔 밧줄).
지형보다 어둡게(바깥 윤곽 130) 눌러 그려서 소리가 지나갈 때 뒤쪽 풍경처럼 드러난다.
같은 그림 조각을 먼 배경(gen_far.py)과 같이 쓴다 (tools/scenery.py).

실행: python3 tools/gen_backdrop.py [미리보기 폴더]
"""
from art_common import out_path, preview, rng_for, sheet
from scene import Mat, Scene
import scenery as sn

W, H = 64, 96
GROUND = 96
LEVEL = 130    # 배경 바깥 윤곽 밝기 (지형 255 보다 흐리게)


def new():
    return Scene(W, H)


# ---------------------------------------------------------------- 대숲

def bamboo_group(seed, stalks):
    """대나무 무리: 굵기와 기울기가 다른 줄기 몇 대. 꼭대기는 그림 위로 잘려 나간다."""
    rng = rng_for("backdrop", "bamboo", seed)
    sc = new()
    xs = sorted(rng.sample(range(10, 54, 5), stalks))
    for k, x in enumerate(xs):
        width = rng.choice((3, 4, 4, 5))
        sn.bamboo(sc, rng, x, GROUND, rng.uniform(-30, -6), width, rng.uniform(-7, 7),
                  leafy=1.0, leaf_size=1.35, node_lum=190, twig_lum=165)
    # 밑동에 풀
    grass = sc.part(sn.LEAF)
    for x in xs:
        for d in (-1, 1):
            sc.poly(grass, [(x + d * 2, GROUND), (x + d * 5, GROUND - rng.uniform(4, 7)), (x + d * 4, GROUND)])
    return sc.render(LEVEL)


def rocks_and_ferns():
    """낮은 바위 둘과 고사리: 천장이 낮은 자리에 서는 작은 소품."""
    rng = rng_for("backdrop", "bamboo", "rocks")
    sc = new()
    big = sc.part(sn.STONE)
    sc.poly(big, [(10, GROUND), (13, GROUND - 12), (22, GROUND - 18), (33, GROUND - 15), (38, GROUND - 6), (40, GROUND)])
    sc.line([(20, GROUND - 16), (24, GROUND - 9), (23, GROUND - 3)], 150, clip=big)
    sc.line([(31, GROUND - 13), (34, GROUND - 7)], 120, clip=big)
    small = sc.part(sn.STONE)
    sc.poly(small, [(36, GROUND), (39, GROUND - 7), (46, GROUND - 9), (51, GROUND - 4), (52, GROUND)])
    fern = sc.part(sn.LEAF)
    for base, ang, ln in ((8, -2.4, 14), (9, -1.9, 16), (49, -1.1, 13), (51, -0.6, 12)):
        sn.leaves(sc, rng, fern, base, GROUND - 1, -1 if ang < -1.57 else 1, 3, 1.4)
    return sc.render(LEVEL)


# ---------------------------------------------------------------- 마을

def thatched_house():
    rng = rng_for("backdrop", "village", "house")
    sc = new()
    sn.thatched_house(sc, rng, 9, GROUND, 46, 44)
    return sc.render(LEVEL)


def jar_terrace():
    """장독대: 두 단 돌 위에 크고 작은 옹기."""
    sc = new()
    base = sc.part(Mat(30, rim=70, shade=20, inner=150, group="terrace"))
    sc.rect(base, 4, GROUND - 6, 60, GROUND)
    sc.rect(base, 8, GROUND - 10, 56, GROUND - 6)
    for x in (16, 30, 44):
        sc.line([(x, GROUND - 5), (x, GROUND - 1)], 120, clip=base)
    for x, w, h in ((15, 14, 17), (44, 13, 15), (29, 18, 23), (54, 8, 9), (8, 8, 8)):
        sn.onggi(sc, x, GROUND - 10 if 8 < x < 56 else GROUND - 6, w, h)
    return sc.render(LEVEL)


def fence():
    rng = rng_for("backdrop", "village", "fence")
    sc = new()
    sn.brush_fence(sc, rng, 3, 60, GROUND, 30)
    # 울타리에 걸친 박 덩굴
    gourd = sc.part(Mat(50, rim=100, shade=34, inner=170))
    sc.line([(10, GROUND - 31), (22, GROUND - 34), (36, GROUND - 31), (48, GROUND - 33)], 150)
    sc.ellipse(gourd, 22, GROUND - 28, 4, 3.5)
    sc.ellipse(gourd, 22, GROUND - 33, 2.2, 2)
    leaf = sc.part(sn.LEAF)
    for x in (14, 30, 42):
        sc.ellipse(leaf, x, GROUND - 35, 3, 2)
    return sc.render(LEVEL)


def persimmon_tree():
    rng = rng_for("backdrop", "village", "persimmon")
    sc = new()
    sn.persimmon(sc, rng, 32, GROUND, 84)
    return sc.render(LEVEL)


# ---------------------------------------------------------------- 절

def lantern():
    rng = rng_for("backdrop", "temple", "lantern")
    sc = new()
    sn.stone_lantern(sc, rng, 32, GROUND, 62)
    return sc.render(LEVEL)


def pagoda():
    rng = rng_for("backdrop", "temple", "pagoda")
    sc = new()
    sn.stone_pagoda(sc, rng, 32, GROUND, 92, tiers=3)
    return sc.render(LEVEL)


def pine_tree():
    rng = rng_for("backdrop", "temple", "pine")
    sc = new()
    sn.pine(sc, rng, 40, GROUND, 86, lean=-1)
    return sc.render(LEVEL)


def temple_wall():
    """기와를 얹은 절 담장과 둥근 문."""
    rng = rng_for("backdrop", "temple", "wall")
    sc = new()
    sn.stone_wall(sc, rng, 2, 61, GROUND, 34)
    gate = sc.part(Mat(6, rim=10, shade=4, inner=200))
    sc.ellipse(gate, 32, GROUND - 14, 9, 11)
    sc.rect(gate, 23, GROUND - 14, 41, GROUND)
    return sc.render(LEVEL)


# ---------------------------------------------------------------- 종루

def pillar():
    """굵은 기둥과 그 위 공포(받침 나무를 층층이 짠 것), 기둥에 붙은 부적."""
    sc = new()
    sn.wooden_post(sc, 32, 0, GROUND, 10)
    br = sc.part(Mat(30, rim=70, shade=20, inner=160, group="bracket"))
    for k, w in enumerate((12, 18, 24)):
        y = 8 + k * 5
        sc.rect(br, 32 - w, y, 32 + w, y + 3)
        sc.line([(32 - w + 1, y + 1), (32 + w - 1, y + 1)], 120, clip=br)
    paper = sc.part(Mat(60, rim=110, shade=40, inner=180))
    sc.rect(paper, 29, 44, 35, 58)
    sc.line([(31, 47), (33, 49), (31, 51), (33, 53), (31, 55)], 150, clip=paper)
    return sc.render(LEVEL)


def window():
    sc = new()
    wall = sc.part(Mat(14, rim=30, shade=10, inner=140))
    sc.rect(wall, 4, GROUND - 70, 60, GROUND)
    sn.lattice_window(sc, 14, GROUND - 60, 36, 34)
    sn.wooden_post(sc, 6, GROUND - 76, GROUND, 6)
    sn.wooden_post(sc, 58, GROUND - 76, GROUND, 6)
    sc.rect(sc.part(sn.WOOD), 2, GROUND - 76, 62, GROUND - 71)
    return sc.render(LEVEL)


def lantern_hanging():
    sc = new()
    sn.hanging_lantern(sc, 32, 0, 34, 16, 20)
    return sc.render(LEVEL)


def rope_and_bucket():
    sc = new()
    sn.rope_coil(sc, 22, GROUND, 13)
    bucket = sc.part(Mat(32, rim=76, shade=20, inner=160))
    sc.poly(bucket, [(40, GROUND - 14), (56, GROUND - 14), (54, GROUND), (42, GROUND)])
    for y in (GROUND - 11, GROUND - 4):
        sc.line([(41, y), (55, y)], 150, clip=bucket)
    sc.line([(41, GROUND - 14), (44, GROUND - 22), (52, GROUND - 22), (55, GROUND - 14)], 160)
    return sc.render(LEVEL)


THEMES = {
    "bamboo": lambda: [bamboo_group(1, 3), bamboo_group(2, 2), rocks_and_ferns(), bamboo_group(3, 4)],
    "village": lambda: [thatched_house(), jar_terrace(), fence(), persimmon_tree()],
    "temple": lambda: [lantern(), pagoda(), pine_tree(), temple_wall()],
    "tower": lambda: [pillar(), window(), lantern_hanging(), rope_and_bucket()],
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
