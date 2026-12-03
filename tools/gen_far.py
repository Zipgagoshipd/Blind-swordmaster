"""먼 배경 생성기: 테마마다 두 겹 (0 이 가장 멀다). 가로로 이어 붙일 수 있는 그림.

카메라보다 느리게 움직이며 소리가 닿을 때만 아주 희미하게 드러난다 (scripts/stage/far_layers.gd).
먼 겹일수록 윤곽을 어둡게 눌러서 가까운 땅(255), 배경 소품(130)보다 늘 흐리다.
그림 아래쪽은 어두운 면으로 채워져 있어서 그 아래는 같은 색으로 이어 칠한다.

  대숲  0 겹겹의 산 능선   1 먼 대숲
  마을  0 둥근 산과 먼 탑  1 초가 마을과 정자나무
  절    0 높은 봉우리와 구름 1 법당 지붕, 석탑, 소나무
  종루  0 큰 들보와 기둥 (세로로도 이어짐)  1 늘어진 밧줄과 사슬 (세로로도 이어짐)

실행: python3 tools/gen_far.py [미리보기 폴더]
"""
import math

from art_common import out_path, preview, rng_for
from scene import Mat, Scene, stack
import scenery as sn

W = 480          # 한 폭 (이어 붙이는 단위)
H = 320
GROUND = 200     # 먼 땅 높이 (카메라가 기준 높이일 때 화면 y 96 쯤, 가까운 땅보다 조금 위에 온다)


def ground_band(sc, rng, y, mat=sn.FAR, terms=((3, 1.5), (7, 1.0))):
    """먼 땅: 살짝 굽이치는 윗선 아래를 어둡게 채운다."""
    sn.ridge(sc, rng, mat, y, terms)


# ---------------------------------------------------------------- 대숲

def bamboo_far():
    rng = rng_for("far", "bamboo", 0)
    far = Scene(W, H, tile=True)
    sn.ridge(far, rng, sn.FAR, GROUND - 52, ((1, 14), (2, 9), (3, 7), (5, 4), (9, 2)), cun=18, cun_lum=150)
    near = Scene(W, H, tile=True)
    sn.ridge(near, rng, sn.FAR, GROUND - 22, ((1, 8), (2, 10), (4, 5), (7, 3), (11, 1.5)), cun=22, cun_lum=150)
    return stack([far.render(42), near.render(58)])


def bamboo_mid():
    rng = rng_for("far", "bamboo", 1)
    back = Scene(W, H, tile=True)
    front = Scene(W, H, tile=True)
    for sc, count, lv in ((back, 22, 0.8), (front, 14, 1.0)):
        xs = sorted(rng.uniform(0, W) for _ in range(count))
        for x in xs:
            width = rng.choice((2, 2, 3)) if sc is back else rng.choice((3, 3, 4))
            top = rng.uniform(-40, 30)
            lean = rng.uniform(-8, 8)
            seed = rng.random()

            def one(xx, width=width, top=top, lean=lean, seed=seed):
                r = rng_for("stalk", seed)
                sn.bamboo(sc, r, xx, GROUND + 4, top, width, lean, sn.STALK, sn.LEAF, leafy=lv,
                          leaf_size=0.8 if sc is back else 1.0)
            sc.wrap(one, x)
    ground = Scene(W, H, tile=True)
    ground_band(ground, rng, GROUND)
    return stack([back.render(62), front.render(84), ground.render(70)])


# ---------------------------------------------------------------- 마을

def village_far():
    rng = rng_for("far", "village", 0)
    far = Scene(W, H, tile=True)
    sn.ridge(far, rng, sn.FAR, GROUND - 48, ((1, 10), (2, 12), (3, 5), (6, 2)), cun=12, cun_lum=140)
    near = Scene(W, H, tile=True)
    f = sn.ridge(near, rng, sn.FAR, GROUND - 20, ((1, 6), (2, 7), (5, 3), (9, 1.5)), cun=14, cun_lum=140)
    # 먼 언덕 위의 작은 탑
    px = 330.0
    near.wrap(lambda xx: sn.stone_pagoda(near, rng, xx, GROUND - 20 - f(xx) + 2, 26, tiers=4, stone=sn.FAR), px)
    return stack([far.render(40), near.render(56)])


def village_mid():
    rng = rng_for("far", "village", 1)
    sc = Scene(W, H, tile=True)
    spots = [(20, "tree"), (70, "house"), (128, "wall"), (165, "house"), (222, "persimmon"), (262, "house"),
             (330, "wall"), (360, "house"), (420, "tree")]
    for x, kind in spots:
        seed = rng.random()

        def one(xx, kind=kind, seed=seed):
            r = rng_for("village", seed)
            if kind == "house":
                sn.thatched_house(sc, r, xx, GROUND + 1, r.randint(34, 46), r.randint(26, 32))
            elif kind == "tree":
                sn.round_tree(sc, r, xx, GROUND + 1, r.randint(70, 84))
            elif kind == "persimmon":
                sn.persimmon(sc, r, xx, GROUND + 1, r.randint(46, 56))
            else:
                sn.stone_wall(sc, r, xx, xx + r.randint(26, 36), GROUND + 1, 9)
        sc.wrap(one, x)
    ground = Scene(W, H, tile=True)
    ground_band(ground, rng, GROUND)
    return stack([sc.render(84), ground.render(70)])


# ---------------------------------------------------------------- 절

def temple_far():
    rng = rng_for("far", "temple", 0)
    far = Scene(W, H, tile=True)
    sn.ridge(far, rng, sn.FAR, GROUND - 70, ((1, 22), (2, 16), (3, 12), (5, 6), (8, 3)), cun=26, cun_lum=150)
    for x, y, s in ((60, 74, 6), (250, 60, 7), (400, 88, 5)):
        far.wrap(lambda xx, y=y, s=s: sn.cloud(far, xx, y, s, 150), x)
    near = Scene(W, H, tile=True)
    sn.ridge(near, rng, sn.FAR, GROUND - 26, ((1, 9), (2, 12), (4, 6), (7, 3)), cun=20, cun_lum=150)
    return stack([far.render(42), near.render(58)])


def temple_mid():
    rng = rng_for("far", "temple", 1)
    sc = Scene(W, H, tile=True)
    spots = [(30, "pine"), (70, "hall"), (170, "pagoda"), (215, "pine"), (262, "hall"), (360, "pine"), (400, "lantern")]
    for x, kind in spots:
        seed = rng.random()

        def one(xx, kind=kind, seed=seed):
            r = rng_for("temple", seed)
            if kind == "hall":
                sn.temple_hall(sc, r, xx, GROUND + 1, r.randint(56, 66), r.randint(34, 40))
            elif kind == "pagoda":
                sn.stone_pagoda(sc, r, xx, GROUND + 1, 50, tiers=3)
            elif kind == "lantern":
                sn.stone_lantern(sc, r, xx, GROUND + 1, 24)
            else:
                sn.pine(sc, r, xx, GROUND + 1, r.randint(50, 64))
        sc.wrap(one, x)
    ground = Scene(W, H, tile=True)
    ground_band(ground, rng, GROUND)
    return stack([sc.render(84), ground.render(70)])


# ---------------------------------------------------------------- 종루 (안쪽, 세로로도 이어짐)

TW, TH = 240, 240


def tower_far():
    """큰 들보와 기둥, 엇갈린 버팀목. 위아래로도 이어진다."""
    sc = Scene(TW, TH)
    wood = Mat(14, rim=34, shade=10, inner=150)
    for x in (30, 150):
        lb = sc.part(wood)
        sc.rect(lb, x, 0, x + 12, TH)
        sc.line([(x + 4, 0), (x + 4, TH)], 110, clip=lb)
    for y in (40, 160):
        lb = sc.part(wood)
        sc.rect(lb, 0, y, TW, y + 8)
        sc.line([(0, y + 3), (TW, y + 3)], 110, clip=lb)
        for x in (30, 150):
            sc.dot(x + 6, y + 4, 200)
    for x0, y0, x1, y1 in ((42, 48, 150, 160), (162, 48, 240, 128), (0, 128, 30, 160)):
        sc.capsule(sc.part(wood), (x0, y0), (x1, y1), 2.5)
    return sc.render(46)


def tower_mid():
    """늘어진 밧줄과 사슬, 도르래. 위아래로도 이어진다."""
    rng = rng_for("far", "tower", 1)
    sc = Scene(TW, TH)
    rope = Mat(30, rim=70, shade=20, inner=160)
    for x in (40, 118, 196):
        lb = sc.part(rope)
        sc.rect(lb, x, 0, x + 2, TH)
        for y in range(0, TH, 4):
            sc.line([(x, y), (x + 2, y + 2)], 140, clip=lb)
    # 사슬
    for x in (78, 160):
        for y in range(0, TH, 8):
            sc.ellipse(sc.part(Mat(10, rim=40, shade=8, inner=180)), x, y + 4, 2, 3.6)
    # 도르래
    pl = sc.part(Mat(26, rim=60, shade=18, inner=170))
    sc.ellipse(pl, 119, 92, 8, 8)
    sc.ellipse(sc.part(Mat(8, rim=20, shade=6, inner=200)), 119, 92, 2.5, 2.5)
    for a in range(6):
        ang = a * math.pi / 3
        sc.line([(119 + math.cos(ang) * 3, 92 + math.sin(ang) * 3), (119 + math.cos(ang) * 6, 92 + math.sin(ang) * 6)], 140, clip=pl)
    return sc.render(70)


def build():
    out = {
        "far_bamboo_0": bamboo_far(), "far_bamboo_1": bamboo_mid(),
        "far_village_0": village_far(), "far_village_1": village_mid(),
        "far_temple_0": temple_far(), "far_temple_1": temple_mid(),
        "far_tower_0": tower_far(), "far_tower_1": tower_mid(),
    }
    for name, img in out.items():
        img.save(out_path("sprites", name + ".png"))
    return out


if __name__ == "__main__":
    import sys
    imgs = build()
    if len(sys.argv) > 1:
        for name, img in imgs.items():
            preview(img, "%s/%s_preview.png" % (sys.argv[1], name), 2)
    print("far done")
