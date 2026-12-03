"""주인공 스프라이트 시트 생성기 (검객, 무녀).

프레임은 48x32, 발바닥이 y=31, 몸 중심이 x=24 (좌우 반전해도 제자리).
행 순서는 scripts/player 의 ANIMS 표와 같아야 한다.
  0 idle 1 walk 2 run 3 jump 4 attack 5 block 6 special 7 hurt 8 down 9 tap 10 sneak

실행: python3 tools/gen_characters.py
"""
import math

from art_common import DIM, INK, MID, Layered, out_path, preview, sheet

FW, FH = 48, 32
CX, GY = 24, 31
ROWS = ["idle", "walk", "run", "jump", "attack", "block", "special", "hurt", "down", "tap", "sneak"]


def base_pose(**kw):
    p = dict(
        bob=0, crouch=0, lean=0, feet=((-2, 0), (2, 0)), tail=1, wave=0, hem_lift=0,
        hand=(6, 5), staff=((6, -7), (6, 15)), blade=None, hat_tilt=0, lying=False,
        sparks=(), back_hand=None,
    )
    p.update(kw)
    return p


# ---------------------------------------------------------------- 검객

def draw_swordsman(p):
    L = Layered(FW, FH)
    if p["lying"]:
        _swordsman_lying(L)
        return L.render()
    cx = CX
    sy = 16 + p["crouch"] + p["bob"]          # 어깨 높이
    hx = cx + p["lean"]                        # 머리 x
    hy = sy - 3                                # 머리 중심 y
    hem = 29 - p["hem_lift"]

    # 다리 (도포 자락 아래로 조금 보인다)
    hip = (cx, 25 + p["crouch"] // 2)
    for fx, lift in p["feet"]:
        foot = (cx + fx, GY - lift)
        knee = ((hip[0] + foot[0]) / 2 + 1, (hip[1] + foot[1]) / 2 - 1)
        L.limb_path([hip, knee, foot], width=2)
        L.limb((foot[0], foot[1]), (foot[0] + 2, foot[1]), width=1)

    # 도포 몸통
    L.poly([(hx - 3, sy), (hx + 3, sy), (cx + 5, hem), (cx - 5, hem)])
    # 뒷자락 날림
    t = p["tail"]
    if t > 0:
        wv = 1 if p["wave"] else 0
        L.poly([(cx - 3, sy + 5), (cx - 5, hem), (cx - 5 - t, hem - 1 - t // 2 + wv), (cx - 4 - t // 2, sy + 7)])
    # 소매와 손
    hand = (cx + p["hand"][0], sy + p["hand"][1])
    L.limb((hx + 1, sy + 2), hand, width=3)
    if p["back_hand"] is not None:
        bh = (cx + p["back_hand"][0], sy + p["back_hand"][1])
        L.limb((hx - 1, sy + 2), bh, width=2)
    # 머리 (작게 그려서 통째로 밝은 덩어리가 되게)
    L.rect(hx - 1, hy - 2, hx + 1, hy + 1)
    # 갓: 넓은 챙과 높은 대우
    tilt = p["hat_tilt"]
    L.limb((hx - 7, hy - 3 + max(0, tilt)), (hx + 7, hy - 3 + max(0, -tilt)), width=1)
    L.rect(hx - 2, hy - 7, hx + 2, hy - 4)

    # 세조대(허리띠)와 주름
    L.detail([(hx - 3, sy + 6), (cx + 4, sy + 6)], value=MID)
    L.detail([(cx + 1, sy + 8), (cx + 2, hem - 1)], value=DIM)
    L.detail([(hx + 1, sy + 1), (hx, sy + 4)], value=DIM)
    # 갓끈
    L.detail_px(hx + 1, hy + 2, MID)

    # 띠 꼬리 (몸 밖으로)
    L.prop([(cx - 4, sy + 6), (cx - 6 - t // 2, sy + 10)], value=150)
    # 지팡이와 칼날
    if p["staff"] is not None:
        a, b = p["staff"]
        L.prop([(cx + a[0], sy + a[1]), (cx + b[0], sy + b[1])], value=200)
        # 대나무 마디
        for k in (0.3, 0.65):
            mx = cx + a[0] + (b[0] - a[0]) * k
            my = sy + a[1] + (b[1] - a[1]) * k
            L.prop_px(round(mx), round(my), 245)
    if p["blade"] is not None:
        a, b = p["blade"]
        L.prop([(cx + a[0], sy + a[1]), (cx + b[0], sy + b[1])], value=INK)
    for sx, sy2 in p["sparks"]:
        L.prop_px(cx + sx, GY + sy2, INK)
    return L.render()


def _swordsman_lying(L):
    cx = CX
    L.poly([(cx - 11, 27), (cx + 7, 26), (cx + 8, 31), (cx - 12, 31)])
    L.ellipse(cx + 8, 27, cx + 11, 30)
    # 벗겨진 갓
    L.limb((cx + 13, 31), (cx + 21, 31), width=1)
    L.rect(cx + 15, 28, cx + 18, 30)
    L.detail([(cx - 6, 28), (cx + 4, 28)], value=MID)
    L.prop([(cx - 16, 31), (cx - 4, 30)], value=200)


def swordsman_frames():
    rows = {}
    rows["idle"] = [base_pose(bob=b, tail=t, wave=i % 2) for i, (b, t) in enumerate([(0, 1), (0, 2), (1, 2), (1, 1)])]

    walk = []
    for i in range(6):
        s = math.sin(i / 6 * math.tau)
        c = math.cos(i / 6 * math.tau)
        walk.append(base_pose(
            lean=1, bob=1 if abs(s) > 0.7 else 0,
            feet=((round(-3 * s), 1 if s < -0.3 else 0), (round(3 * s), 1 if s > 0.3 else 0)),
            hand=(6 + round(1.5 * c), 5),
            staff=((5 + round(c), -6), (7 + round(2 * c), 15)),
            tail=1 + i % 2, wave=i % 2))
    rows["walk"] = walk

    run = []
    for i in range(6):
        s = math.sin(i / 6 * math.tau)
        run.append(base_pose(
            lean=3, crouch=1, bob=[0, 1, 1, 0, 1, 1][i],
            feet=((round(-5 * s), 2 if s > 0.2 else 0), (round(5 * s), 2 if s < -0.2 else 0)),
            hand=(4, 6), staff=((-7, 9), (8, 4)),
            tail=3 + i % 3, wave=i % 2))
    rows["run"] = run

    rows["jump"] = [
        base_pose(feet=((-2, 3), (3, 2)), tail=2, hand=(5, 3), staff=((-4, 12), (9, -4))),
        base_pose(feet=((-3, 2), (3, 3)), tail=3, wave=1, hand=(5, 3), staff=((-4, 12), (9, -4))),
        base_pose(feet=((-2, 0), (2, 1)), tail=4, hem_lift=2, hand=(6, 1), staff=((7, -8), (6, 12))),
    ]

    rows["attack"] = [
        base_pose(crouch=1, lean=1, feet=((-3, 0), (3, 0)), hand=(3, 5), staff=((-8, 7), (4, 5))),
        base_pose(lean=3, feet=((-4, 0), (4, 0)), hand=(8, 1), staff=((-9, 8), (1, 6)), blade=((8, 1), (18, -6)), tail=2, back_hand=(0, 7)),
        base_pose(lean=3, feet=((-4, 0), (5, 0)), hand=(9, 5), staff=((-9, 8), (1, 6)), blade=((9, 5), (21, 8)), tail=2, wave=1, back_hand=(0, 7)),
        base_pose(lean=2, crouch=1, feet=((-4, 0), (5, 0)), hand=(7, 8), staff=((-9, 8), (1, 6)), blade=((7, 8), (16, 14)), tail=1, back_hand=(0, 7)),
        base_pose(lean=1, feet=((-3, 0), (3, 0)), hand=(5, 5), staff=((-7, 7), (6, 5)), blade=((5, 5), (10, 3))),
    ]

    rows["block"] = [
        base_pose(lean=-1, feet=((-4, 0), (2, 0)), hand=(6, 4), staff=((7, -6), (7, 13))),
        base_pose(crouch=1, feet=((-4, 0), (2, 0)), hand=(7, 4), staff=((8, -5), (8, 13))),
    ]

    rows["special"] = [
        base_pose(crouch=3, lean=1, feet=((-5, 0), (4, 0)), hand=(3, 5), staff=((-9, 8), (4, 6)), tail=1),
        base_pose(crouch=2, lean=6, feet=((-8, 1), (6, 0)), hand=(6, 6), staff=((-10, 9), (5, 7)), tail=5),
        base_pose(crouch=1, lean=5, feet=((-7, 0), (7, 0)), hand=(10, 3), staff=((-10, 8), (0, 6)), blade=((10, 3), (22, 2)), tail=5, wave=1, back_hand=(0, 7)),
        base_pose(crouch=1, lean=2, feet=((-5, 0), (5, 0)), hand=(3, 5), staff=((-7, 7), (6, 5)), tail=3),
        base_pose(lean=1, hand=(6, 5), tail=2),
    ]

    rows["hurt"] = [
        base_pose(lean=-3, bob=1, feet=((-3, 0), (2, 1)), hand=(4, 6), staff=((2, -6), (8, 15)), tail=0, hat_tilt=-1),
        base_pose(lean=-2, feet=((-3, 0), (2, 0)), hand=(4, 6), staff=((3, -6), (8, 15)), tail=0, hat_tilt=-1),
    ]

    rows["down"] = [
        base_pose(crouch=4, lean=2, feet=((-3, 0), (4, 0)), hand=(7, 4), staff=((7, -4), (8, 11)), tail=0),
        base_pose(crouch=5, lean=4, feet=((-4, 0), (5, 0)), hand=(8, 6), staff=((9, 0), (10, 10)), tail=0, hat_tilt=1),
        base_pose(lying=True),
    ]

    rows["tap"] = [
        base_pose(hand=(6, 2), staff=((7, -10), (8, 11))),
        base_pose(hand=(7, 5), staff=((7, -6), (9, 15)), sparks=((7, -1), (11, -1), (9, -3))),
        base_pose(hand=(6, 5), tail=2),
    ]

    sneak = []
    for i in range(6):
        s = math.sin(i / 6 * math.tau)
        sneak.append(base_pose(
            crouch=2, lean=2,
            feet=((round(-2 * s), 1 if s < -0.5 else 0), (round(2 * s), 1 if s > 0.5 else 0)),
            hand=(5, 6), staff=((6, -3), (7, 13)), tail=1, wave=i % 2))
    rows["sneak"] = sneak
    return [[draw_swordsman(p) for p in rows[name]] for name in ROWS]


# ---------------------------------------------------------------- 무녀

def miko_pose(**kw):
    p = dict(
        bob=0, crouch=0, lean=0, feet=((-2, 0), (2, 0)), tail=1, wave=0, hem_lift=0,
        fan_hand=(6, 6), fan=None, bell_hand=(-5, 7), bell_up=False, lying=False,
        talisman=False, sparks=(), sleeve=2,
    )
    p.update(kw)
    return p


def draw_miko(p):
    L = Layered(FW, FH)
    if p["lying"]:
        cx = CX
        L.poly([(cx - 12, 27), (cx + 6, 27), (cx + 8, 31), (cx - 13, 31)])
        L.ellipse(cx + 7, 26, cx + 11, 30)
        L.detail([(cx + 7, 28), (cx + 11, 28)], value=INK)   # 눈가리개
        L.prop([(cx - 17, 31), (cx - 13, 30)], value=200)    # 떨어진 부채
        L.prop_px(cx + 14, 30, INK)                          # 굴러간 방울
        L.prop_px(cx + 15, 31, INK)
        return L.render()
    cx = CX
    sy = 17 + p["crouch"] + p["bob"]          # 어깨
    hx = cx + p["lean"]
    hy = sy - 3
    hem = 30 - p["hem_lift"]
    # 발 (치마 밑으로 살짝)
    for fx, lift in p["feet"]:
        L.limb((cx + fx, hem), (cx + fx + 1, GY - lift), width=1)
        L.limb((cx + fx, GY - lift), (cx + fx + 2, GY - lift), width=1)
    # 저고리와 종 모양 치마
    L.poly([(hx - 3, sy), (hx + 3, sy), (cx + 3, sy + 5)])
    L.poly([(hx - 3, sy), (cx - 3, sy + 5), (cx + 3, sy + 5)])
    w = 7 + p["wave"]
    L.poly([(cx - 3, sy + 4), (cx + 3, sy + 4), (cx + w, hem), (cx - w - p["tail"], hem)])
    # 넓은 소매와 손
    fh = (cx + p["fan_hand"][0], sy + p["fan_hand"][1])
    L.limb((hx + 1, sy + 1), fh, width=2 + (1 if p["sleeve"] > 2 else 0))
    bh = (cx + p["bell_hand"][0], sy + p["bell_hand"][1])
    L.limb((hx - 1, sy + 1), bh, width=2)
    # 머리와 쪽진 머리, 비녀
    L.rect(hx - 1, hy - 2, hx + 1, hy + 1)
    L.ellipse(hx - 4, hy - 2, hx - 1, hy + 1)
    L.prop([(hx - 6, hy - 1), (hx - 1, hy - 1)], value=200)
    # 눈가리개: 눈을 지나는 띠와 뒤로 날리는 끈
    L.detail([(hx - 1, hy - 1), (hx + 1, hy - 1)], value=INK)
    t = p["tail"]
    L.prop([(hx - 2, hy - 1), (hx - 5 - t, hy + 1 + p["wave"])], value=MID)
    L.prop([(hx - 2, hy), (hx - 4 - t, hy + 3)], value=DIM)
    # 고름과 치마 주름
    L.detail([(hx, sy + 2), (hx + 1, sy + 5)], value=MID)
    L.detail([(cx - 1, sy + 7), (cx - 2, hem - 1)], value=DIM)
    L.detail([(cx + 3, sy + 8), (cx + 4, hem - 1)], value=DIM)
    # 부채: 접힌 것은 짧은 선, 펼친 것은 부챗살
    if p["fan"] is None:
        L.prop([fh, (fh[0] + 1, fh[1] - 4)], value=200)
    else:
        a0, a1, r = p["fan"]
        for k in range(5):
            a = math.radians(a0 + (a1 - a0) * k / 4)
            L.prop([fh, (fh[0] + math.cos(a) * r, fh[1] + math.sin(a) * r)], value=200 if k % 2 else INK)
    # 방울: 손잡이 끝에 매달린 작은 방울 송이
    if p["bell_up"]:
        top = (bh[0], bh[1] - 5)
        L.prop([bh, top], value=MID)
        for dx, dy in ((0, -1), (-1, 0), (1, 0)):
            L.prop_px(top[0] + dx, top[1] + dy, INK)
    else:
        L.prop([bh, (bh[0], bh[1] + 3)], value=MID)
        for dx, dy in ((0, 4), (-1, 5), (1, 5)):
            L.prop_px(bh[0] + dx, bh[1] + dy, INK)
    if p["talisman"]:
        tx, ty = cx + 9, sy - 1
        L.prop([(tx, ty), (tx, ty + 7)], value=INK)
        L.prop([(tx + 2, ty), (tx + 2, ty + 7)], value=INK)
        L.prop([(tx, ty), (tx + 2, ty)], value=INK)
        L.prop([(tx, ty + 7), (tx + 2, ty + 7)], value=INK)
        L.prop_px(tx + 1, ty + 2, MID)
        L.prop_px(tx + 1, ty + 4, MID)
    for sx, sy2 in p["sparks"]:
        L.prop_px(cx + sx, sy + sy2, INK)
    return L.render()


def miko_frames():
    rows = {}
    rows["idle"] = [miko_pose(bob=b, tail=t, wave=i % 2) for i, (b, t) in enumerate([(0, 1), (0, 2), (1, 2), (1, 1)])]
    walk = []
    for i in range(6):
        s = math.sin(i / 6 * math.tau)
        c = math.cos(i / 6 * math.tau)
        walk.append(miko_pose(lean=1, bob=1 if abs(s) > 0.7 else 0,
                              feet=((round(-3 * s), 1 if s < -0.3 else 0), (round(3 * s), 1 if s > 0.3 else 0)),
                              fan_hand=(6 + round(c), 6), bell_hand=(-5 - round(c), 7), tail=1 + i % 2, wave=i % 2))
    rows["walk"] = walk
    run = []
    for i in range(6):
        s = math.sin(i / 6 * math.tau)
        run.append(miko_pose(lean=3, crouch=1, bob=[0, 1, 1, 0, 1, 1][i],
                             feet=((round(-5 * s), 2 if s > 0.2 else 0), (round(5 * s), 2 if s < -0.2 else 0)),
                             fan_hand=(5, 5), bell_hand=(-7, 4), tail=3 + i % 3, wave=i % 2))
    rows["run"] = run
    rows["jump"] = [
        miko_pose(feet=((-2, 3), (3, 2)), tail=2, hem_lift=2, fan_hand=(6, 2), bell_hand=(-6, 2)),
        miko_pose(feet=((-3, 2), (3, 3)), tail=3, wave=1, hem_lift=2, fan_hand=(7, 3), bell_hand=(-7, 3)),
        miko_pose(feet=((-2, 0), (2, 1)), tail=4, hem_lift=1, fan_hand=(6, 5), bell_hand=(-6, 6)),
    ]
    rows["attack"] = [
        miko_pose(lean=-1, fan_hand=(2, 1), fan=(200, 290, 6), sleeve=3),
        miko_pose(lean=2, fan_hand=(8, 2), fan=(-80, 10, 7), sleeve=3, tail=2),
        miko_pose(lean=3, fan_hand=(10, 5), fan=(-40, 50, 8), sleeve=3, tail=3, wave=1),
        miko_pose(lean=2, fan_hand=(9, 8), fan=(0, 90, 7), sleeve=3, tail=2),
        miko_pose(lean=1, fan_hand=(7, 6), sleeve=3),
    ]
    rows["block"] = [
        miko_pose(lean=-1, fan_hand=(8, 2), talisman=True, feet=((-4, 0), (2, 0))),
        miko_pose(crouch=1, fan_hand=(8, 2), talisman=True, feet=((-4, 0), (2, 0)), wave=1),
    ]
    rows["special"] = [
        miko_pose(crouch=1, fan_hand=(4, 3), bell_hand=(-4, 3), bell_up=True),
        miko_pose(crouch=0, fan_hand=(6, -3), fan=(-120, -60, 6), bell_hand=(-5, -4), bell_up=True, tail=2),
        miko_pose(crouch=-1, fan_hand=(7, -5), fan=(-140, -40, 7), bell_hand=(-6, -6), bell_up=True, tail=3, wave=1,
                  sparks=((-6, -13), (8, -12), (1, -15))),
        miko_pose(crouch=0, fan_hand=(6, -2), fan=(-120, -60, 6), bell_hand=(-5, -3), bell_up=True, tail=2),
        miko_pose(fan_hand=(6, 5), tail=2),
    ]
    rows["hurt"] = [
        miko_pose(lean=-3, bob=1, feet=((-3, 0), (2, 1)), fan_hand=(4, 7), tail=0),
        miko_pose(lean=-2, feet=((-3, 0), (2, 0)), fan_hand=(4, 7), tail=0),
    ]
    rows["down"] = [
        miko_pose(crouch=4, lean=2, fan_hand=(7, 5)),
        miko_pose(crouch=6, lean=4, fan_hand=(8, 6), bell_hand=(-2, 8)),
        miko_pose(lying=True),
    ]
    rows["tap"] = [
        miko_pose(bell_hand=(-4, -2), bell_up=True),
        miko_pose(bell_hand=(-3, -5), bell_up=True, sparks=((-4, -12), (-1, -13), (-7, -11))),
        miko_pose(bell_hand=(-4, -3), bell_up=True, tail=2),
    ]
    sneak = []
    for i in range(6):
        s = math.sin(i / 6 * math.tau)
        sneak.append(miko_pose(crouch=2, lean=2,
                               feet=((round(-2 * s), 1 if s < -0.5 else 0), (round(2 * s), 1 if s > 0.5 else 0)),
                               fan_hand=(5, 6), bell_hand=(-3, 8), tail=1, wave=i % 2))
    rows["sneak"] = sneak
    return [[draw_miko(p) for p in rows[name]] for name in ROWS]


def build():
    img = sheet(swordsman_frames(), FW, FH, 6)
    img.save(out_path("sprites", "swordsman.png"))
    mk = sheet(miko_frames(), FW, FH, 6)
    mk.save(out_path("sprites", "miko.png"))
    return img, mk


if __name__ == "__main__":
    import sys
    sw, mk = build()
    if len(sys.argv) > 1:
        preview(sw, sys.argv[1] + "/swordsman_preview.png", 4)
        preview(mk, sys.argv[1] + "/miko_preview.png", 4)
    print("characters done")
