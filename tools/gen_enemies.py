"""적 스프라이트 시트 생성기 (산적, 맨발 자객, 소리흉내 요괴, 북 요괴).

사람 크기 적은 프레임 48x32 (발바닥 y=31, 몸 중심 x=24), 북 요괴는 64x48 (발바닥 y=47, 중심 x=32).
행 순서는 scripts/enemy/enemy.gd 의 animation_table 과 같아야 한다.
  0 idle(4) 1 walk(6) 2 run(6) 3 windup(3) 4 attack(4) 5 stagger(3) 6 hurt(2) 7 die(4)

실행: python3 tools/gen_enemies.py [미리보기 폴더]
"""
import math

from art_common import BRIGHT, DIM, INK, MID, Layered, out_path, preview, sheet

ROWS = ["idle", "walk", "run", "windup", "attack", "stagger", "hurt", "die"]


def pose(**kw):
    p = dict(bob=0, crouch=0, lean=0, feet=((-3, 0), (3, 0)), arm=(7, 6), back_arm=(-5, 7),
             weapon=None, tail=1, wave=0, lying=0, tilt=0, sparks=())
    p.update(kw)
    return p


def walk_cycle(n, stride, lift, **kw):
    out = []
    for i in range(n):
        s = math.sin(i / n * math.tau)
        c = math.cos(i / n * math.tau)
        q = dict(kw)
        q.setdefault("bob", 1 if abs(s) > 0.7 else 0)
        q["feet"] = ((round(-stride * s), lift if s < -0.3 else 0), (round(stride * s), lift if s > 0.3 else 0))
        q["swing"] = c
        q["wave"] = i % 2
        out.append(pose(**q))
    return out


def vary(q, **kw):
    """걸음 프레임에 자세를 덧씌운다."""
    d = dict(q)
    d.update(kw)
    return d


def blade_from(hand, angle_deg, length):
    a = math.radians(angle_deg)
    return (hand, (hand[0] + math.cos(a) * length, hand[1] + math.sin(a) * length))


# ---------------------------------------------------------------- 산적

def draw_bandit(p):
    FW, FH, CX, GY = 48, 32, 24, 31
    L = Layered(FW, FH)
    if p["lying"]:
        k = p["lying"]
        L.poly([(CX - 12, GY - 4 - (2 - k)), (CX + 8, GY - 5), (CX + 9, GY), (CX - 13, GY)])
        L.rect(CX + 9, GY - 5, CX + 12, GY - 1)
        L.prop([(CX - 18, GY), (CX - 6, GY - 1)], value=BRIGHT, width=2)
        L.detail([(CX - 7, GY - 3), (CX + 5, GY - 3)], value=MID)
        return L.render()
    sy = 13 + p["crouch"] + p["bob"]          # 어깨
    hx = CX + p["lean"]
    hy = sy - 4
    hip = (CX, 23 + p["crouch"] // 2)
    for fx, lift in p["feet"]:
        foot = (CX + fx, GY - lift)
        knee = ((hip[0] + foot[0]) / 2 + 1, (hip[1] + foot[1]) / 2 - 1)
        L.limb_path([hip, knee, foot], width=3)
        L.limb(foot, (foot[0] + 2, foot[1]), width=2)
    # 처진 어깨, 넓은 몸통과 배
    L.poly([(hx - 6, sy + 2), (hx - 2, sy - 1), (hx + 2, sy - 1), (hx + 6, sy + 2),
            (CX + 5, hip[1] + 1), (CX - 5, hip[1] + 1)])
    L.ellipse(CX - 4, sy + 5, CX + 7, hip[1] + 2)
    L.detail([(hx - 1, sy), (CX - 1, hip[1] - 3)], value=DIM)  # 조끼 여밈
    # 팔
    arm = (CX + p["arm"][0], sy + p["arm"][1])
    L.limb((hx + 4, sy + 1), arm, width=3)
    back = (CX + p["back_arm"][0], sy + p["back_arm"][1])
    L.limb((hx - 4, sy + 1), back, width=3)
    # 머리, 상투, 머리띠
    L.rect(hx - 2, hy - 2, hx + 2, hy + 2)
    L.rect(hx - 1, hy - 4, hx, hy - 3)
    L.detail([(hx - 2, hy - 1), (hx + 2, hy - 1)], value=MID)
    L.prop([(hx - 3, hy - 1), (hx - 5 - p["tail"], hy + p["wave"])], value=150)
    # 수염과 띠
    L.detail([(hx + 1, hy + 2), (hx + 2, hy + 3)], value=DIM)
    L.detail([(CX - 5, hip[1] - 2), (CX + 5, hip[1] - 2)], value=MID)
    # 큰 칼 (손에서 뻗는다, 끝이 넓다)
    if p["weapon"] is not None:
        ang, length = p["weapon"]
        a, b = blade_from(arm, ang, length)
        L.prop([a, b], value=BRIGHT, width=2)
        L.prop([((a[0] + b[0]) / 2, (a[1] + b[1]) / 2), b], value=INK, width=1)
    for sx, sy2 in p["sparks"]:
        L.prop_px(CX + sx, sy + sy2, INK)
    return L.render()


def bandit_frames():
    r = {}
    r["idle"] = [pose(bob=b, weapon=(110, 11), arm=(7, 7)) for b in (0, 0, 1, 1)]
    r["walk"] = [vary(q, weapon=(105, 11), arm=(7 + round(q["swing"]), 7), lean=1)
                 for q in walk_cycle(6, 3, 1)]
    r["run"] = [vary(q, weapon=(160, 11), arm=(5, 6), lean=3, crouch=1)
                for q in walk_cycle(6, 5, 2)]
    r["windup"] = [
        pose(arm=(2, 3), weapon=(205, 12), lean=-1, feet=((-4, 0), (4, 0))),
        pose(arm=(0, 1), weapon=(218, 12), lean=-2, feet=((-5, 0), (4, 0)), crouch=1),
        pose(arm=(-1, 0), weapon=(226, 12), lean=-2, feet=((-5, 0), (5, 0)), crouch=1, sparks=((-9, -8),)),
    ]
    r["attack"] = [
        pose(arm=(8, 1), weapon=(-30, 13), lean=3, feet=((-5, 0), (6, 0))),
        pose(arm=(10, 5), weapon=(10, 14), lean=4, feet=((-5, 0), (7, 0)), crouch=1),
        pose(arm=(9, 8), weapon=(50, 13), lean=3, feet=((-5, 0), (7, 0)), crouch=2),
        pose(arm=(7, 8), weapon=(80, 12), lean=2, feet=((-4, 0), (5, 0)), crouch=1),
    ]
    r["stagger"] = [
        pose(arm=(3, 3), back_arm=(-9, 2), weapon=(200, 10), lean=-3, feet=((-5, 0), (2, 1)), tilt=-1),
        pose(arm=(4, 1), back_arm=(-10, 0), weapon=(220, 10), lean=-4, feet=((-6, 0), (2, 0))),
        pose(arm=(4, 4), back_arm=(-9, 3), weapon=(190, 10), lean=-3, feet=((-5, 0), (3, 0)), bob=1),
    ]
    r["hurt"] = [
        pose(arm=(4, 5), weapon=(150, 10), lean=-3, bob=1, feet=((-4, 0), (2, 1))),
        pose(arm=(5, 6), weapon=(130, 11), lean=-2, feet=((-4, 0), (3, 0))),
    ]
    r["die"] = [
        pose(arm=(4, 6), weapon=(150, 10), lean=-3, crouch=2),
        pose(arm=(5, 8), weapon=(120, 10), lean=-1, crouch=5, feet=((-5, 0), (4, 0))),
        pose(lying=1),
        pose(lying=2),
    ]
    return [[draw_bandit(q) for q in r[name]] for name in ROWS]


# ---------------------------------------------------------------- 맨발 자객

def draw_assassin(p):
    FW, FH, CX, GY = 48, 32, 24, 31
    L = Layered(FW, FH)
    if p["lying"]:
        L.poly([(CX - 10, GY - 3), (CX + 7, GY - 3), (CX + 8, GY), (CX - 11, GY)])
        L.poly([(CX + 8, GY - 4), (CX + 12, GY - 2), (CX + 8, GY)])
        L.prop([(CX - 14, GY - 1), (CX - 22, GY)], value=150)
        return L.render()
    sy = 16 + p["crouch"] + p["bob"]
    hx = CX + p["lean"]
    hy = sy - 4
    hip = (CX - 1, 24 + p["crouch"] // 2)
    for fx, lift in p["feet"]:
        foot = (CX + fx, GY - lift)
        knee = ((hip[0] + foot[0]) / 2 + 2, (hip[1] + foot[1]) / 2 - 2)
        L.limb_path([hip, knee, foot], width=2)
    # 좁은 몸통 (앞으로 숙였다)
    L.poly([(hx - 3, sy), (hx + 2, sy), (hip[0] + 3, hip[1]), (hip[0] - 3, hip[1])])
    arm = (CX + p["arm"][0], sy + p["arm"][1])
    L.limb((hx + 1, sy + 1), arm, width=2)
    back = (CX + p["back_arm"][0], sy + p["back_arm"][1])
    L.limb((hx - 2, sy + 1), back, width=2)
    # 두건: 머리 뒤로 뾰족하게
    L.poly([(hx - 2, hy - 2), (hx + 2, hy - 2), (hx + 2, hy + 2), (hx - 2, hy + 2), (hx - 5, hy + 3)])
    L.detail([(hx, hy), (hx + 2, hy)], value=INK)       # 눈구멍 틈
    # 목도리 꼬리
    t = p["tail"]
    L.prop([(hx - 2, sy), (hx - 6 - t, sy + 1 + p["wave"]), (hx - 9 - t, sy + p["wave"])], value=150)
    # 짧은 칼 (거꾸로 쥠)
    if p["weapon"] is not None:
        ang, length = p["weapon"]
        a, b = blade_from(arm, ang, length)
        L.prop([a, b], value=INK)
    for sx, sy2 in p["sparks"]:
        L.prop_px(CX + sx, sy + sy2, INK)
    return L.render()


def assassin_frames():
    r = {}
    r["idle"] = [pose(crouch=2, lean=1, bob=b, arm=(4, 7), back_arm=(-3, 8), weapon=(100, 5), tail=t, wave=i % 2)
                 for i, (b, t) in enumerate([(0, 1), (0, 2), (1, 2), (1, 1)])]
    r["walk"] = [vary(q, crouch=3, lean=2, arm=(4, 7), back_arm=(-3, 8), weapon=(100, 5), tail=2)
                 for q in walk_cycle(6, 3, 1)]
    r["run"] = [vary(q, crouch=4, lean=5, arm=(3, 8), back_arm=(-6, 6), weapon=(170, 5), tail=4)
                for q in walk_cycle(6, 5, 2)]
    r["windup"] = [
        pose(crouch=4, lean=0, arm=(-2, 3), back_arm=(4, 6), weapon=(200, 6), feet=((-5, 0), (3, 0))),
        pose(crouch=5, lean=-1, arm=(-4, 2), back_arm=(5, 5), weapon=(215, 6), feet=((-6, 0), (3, 0))),
        pose(crouch=5, lean=-1, arm=(-4, 1), back_arm=(5, 5), weapon=(220, 6), feet=((-6, 0), (4, 0)), sparks=((-8, -2),)),
    ]
    r["attack"] = [
        pose(crouch=3, lean=5, arm=(10, 3), back_arm=(-6, 6), weapon=(-10, 7), feet=((-6, 0), (7, 0)), tail=4),
        pose(crouch=3, lean=6, arm=(12, 5), back_arm=(-7, 6), weapon=(20, 7), feet=((-6, 0), (8, 0)), tail=5),
        pose(crouch=4, lean=4, arm=(9, 8), back_arm=(-6, 7), weapon=(70, 6), feet=((-5, 0), (7, 0)), tail=4),
        pose(crouch=3, lean=2, arm=(5, 7), back_arm=(-4, 8), weapon=(100, 5), feet=((-4, 0), (5, 0)), tail=3),
    ]
    r["stagger"] = [
        pose(crouch=1, lean=-3, arm=(2, 2), back_arm=(-8, 1), weapon=(240, 5), feet=((-5, 0), (2, 1))),
        pose(crouch=0, lean=-4, arm=(3, 0), back_arm=(-9, 0), weapon=(250, 5), feet=((-6, 0), (2, 0))),
        pose(crouch=1, lean=-3, arm=(3, 3), back_arm=(-8, 2), weapon=(230, 5), feet=((-5, 0), (3, 0)), bob=1),
    ]
    r["hurt"] = [
        pose(crouch=2, lean=-3, arm=(3, 6), weapon=(150, 5), bob=1),
        pose(crouch=2, lean=-2, arm=(4, 7), weapon=(130, 5)),
    ]
    r["die"] = [
        pose(crouch=4, lean=-2, arm=(3, 7), weapon=(150, 5)),
        pose(crouch=7, lean=1, arm=(5, 6), weapon=(120, 5), feet=((-5, 0), (4, 0))),
        pose(lying=1),
        pose(lying=2),
    ]
    return [[draw_assassin(q) for q in r[name]] for name in ROWS]


# ---------------------------------------------------------------- 소리흉내 요괴

def draw_mimic(p):
    FW, FH, CX, GY = 48, 32, 24, 31
    L = Layered(FW, FH)
    if p["lying"]:
        L.poly([(CX - 12, GY - 3), (CX + 6, GY - 4), (CX + 7, GY), (CX - 13, GY)])
        L.limb((CX + 6, GY - 1), (CX + 16, GY), width=1)
        L.limb((CX - 12, GY - 1), (CX - 20, GY), width=1)
        L.limb((CX + 10, GY - 4), (CX + 18, GY - 2), width=1)  # 깨진 갓 챙
        return L.render()
    sy = 15 + p["crouch"] + p["bob"]
    hx = CX + 3 + p["lean"]
    hy = sy - 2
    hip = (CX - 3, 22 + p["crouch"] // 2)
    # 뒤로 꺾인 가는 다리
    for fx, lift in p["feet"]:
        foot = (CX + fx, GY - lift)
        knee = (hip[0] + (foot[0] - hip[0]) * 0.3 - 3, (hip[1] + foot[1]) / 2)
        L.limb_path([hip, knee, foot], width=1)
        L.limb(foot, (foot[0] + 2, foot[1]), width=1)
    # 굽은 등
    L.poly([(hip[0] - 3, hip[1]), (hip[0] - 4, sy + 2), (hx - 2, sy - 1), (hx + 2, sy + 1), (hip[0] + 3, hip[1] + 1)])
    # 땅에 닿을 듯 긴 팔과 갈고리 손톱
    for (ax, ay), shoulder in ((p["arm"], (hx, sy + 1)), (p["back_arm"], (hx - 3, sy + 2))):
        hand = (CX + ax, sy + ay)
        elbow = ((shoulder[0] + hand[0]) / 2 + 2, (shoulder[1] + hand[1]) / 2 - 2)
        L.limb_path([shoulder, elbow, hand], width=1)
        for k in (-1, 0, 1):
            L.prop([hand, (hand[0] + 2, hand[1] + 1 + k)], value=INK)
    # 가면 같은 얼굴과 비뚤어진 갓 (주인공을 흉내 낸다)
    L.ellipse(hx - 2, hy - 2, hx + 3, hy + 3)
    tilt = 2 + p["tilt"]
    L.limb((hx - 6, hy - 3 - tilt), (hx + 6, hy - 2 + tilt), width=1)
    L.rect(hx - 1, hy - 7 - tilt // 2, hx + 2, hy - 4)
    L.detail_px(hx + 2, hy, INK)
    L.detail_px(hx, hy, INK)
    L.detail([(hx, hy + 2), (hx + 2, hy + 2)], value=MID)
    for sx, sy2 in p["sparks"]:
        L.prop_px(CX + sx, sy + sy2, INK)
    return L.render()


def mimic_frames():
    r = {}
    r["idle"] = [pose(crouch=c, arm=(9, 14), back_arm=(4, 15), tilt=t) for c, t in ((0, 0), (1, 0), (1, 1), (0, 1))]
    r["walk"] = [vary(q, arm=(9 + round(q["swing"] * 2), 14), back_arm=(4 - round(q["swing"] * 2), 15), crouch=1)
                 for q in walk_cycle(6, 3, 1)]
    r["run"] = [vary(q, arm=(12, 12), back_arm=(1, 14), crouch=3, lean=3)
                for q in walk_cycle(6, 5, 2)]
    r["windup"] = [
        pose(crouch=-1, lean=-1, arm=(10, 2), back_arm=(-6, 3), tilt=1),
        pose(crouch=-2, lean=-2, arm=(9, -3), back_arm=(-8, 0), tilt=2),
        pose(crouch=-2, lean=-2, arm=(9, -4), back_arm=(-9, -1), tilt=2, sparks=((6, -6), (8, -5))),
    ]
    r["attack"] = [
        pose(crouch=1, lean=4, arm=(17, 4), back_arm=(-5, 6), feet=((-5, 0), (5, 0))),
        pose(crouch=2, lean=5, arm=(18, 10), back_arm=(-3, 9), feet=((-5, 0), (6, 0))),
        pose(crouch=2, lean=4, arm=(14, 14), back_arm=(0, 12), feet=((-5, 0), (6, 0))),
        pose(crouch=1, lean=2, arm=(10, 14), back_arm=(3, 15)),
    ]
    r["stagger"] = [
        pose(crouch=-1, lean=-4, arm=(4, 0), back_arm=(-9, 2), tilt=3, feet=((-5, 0), (2, 1))),
        pose(crouch=-1, lean=-5, arm=(5, -2), back_arm=(-10, 0), tilt=4),
        pose(crouch=0, lean=-4, arm=(5, 2), back_arm=(-9, 4), tilt=3, bob=1),
    ]
    r["hurt"] = [pose(crouch=0, lean=-3, arm=(6, 8), back_arm=(-4, 10), tilt=3), pose(crouch=1, lean=-2, arm=(7, 12), back_arm=(0, 13), tilt=2)]
    r["die"] = [
        pose(crouch=2, lean=-3, arm=(6, 10), back_arm=(-2, 12), tilt=4),
        pose(crouch=6, lean=0, arm=(8, 12), back_arm=(2, 13), tilt=5),
        pose(lying=1),
        pose(lying=2),
    ]
    return [[draw_mimic(q) for q in r[name]] for name in ROWS]


# ---------------------------------------------------------------- 북 요괴

def draw_drum(p):
    FW, FH, CX, GY = 64, 48, 32, 47
    L = Layered(FW, FH)
    if p["lying"]:
        L.ellipse(CX - 20, GY - 14, CX + 14, GY)
        L.ellipse(CX + 6, GY - 16, CX + 22, GY - 1)
        L.detail([(CX + 9, GY - 8), (CX + 19, GY - 8)], value=MID)
        L.detail([(CX + 14, GY - 13), (CX + 14, GY - 3)], value=MID)
        return L.render()
    by = 18 + p["crouch"] + p["bob"]        # 몸통 위쪽
    bx = CX + p["lean"]
    # 짧고 굵은 다리
    for fx, lift in p["feet"]:
        L.limb((CX + fx, by + 22), (CX + fx * 1.4, GY - lift), width=4)
        L.limb((CX + fx * 1.4 - 2, GY - lift), (CX + fx * 1.4 + 3, GY - lift), width=2)
    # 둥근 몸
    L.ellipse(bx - 14, by, bx + 13, by + 24)
    # 뿔과 머리
    L.ellipse(bx - 5, by - 7, bx + 6, by + 3)
    L.poly([(bx - 4, by - 5), (bx - 9, by - 13), (bx - 2, by - 6)])
    L.poly([(bx + 4, by - 5), (bx + 8, by - 13), (bx + 2, by - 6)])
    L.detail_px(bx + 2, by - 3, INK)
    L.detail_px(bx + 4, by - 3, INK)
    L.detail([(bx, by), (bx + 4, by)], value=MID)
    # 배에 붙은 북: 테두리와 가죽 무늬
    dx, dy = bx + 4, by + 13
    L.detail([(dx - 7, dy - 6), (dx + 7, dy - 6), (dx + 8, dy), (dx + 7, dy + 6), (dx - 7, dy + 6), (dx - 8, dy), (dx - 7, dy - 6)], value=INK)
    L.detail([(dx - 3, dy - 2), (dx, dy - 4), (dx + 3, dy - 1), (dx, dy + 2), (dx - 3, dy - 2)], value=MID)
    for k in (-6, 0, 6):
        L.detail_px(dx + k, dy - 6, BRIGHT)
        L.detail_px(dx + k, dy + 6, BRIGHT)
    # 팔과 북채
    for (ax, ay), sh in ((p["arm"], (bx + 10, by + 6)), (p["back_arm"], (bx - 11, by + 6))):
        hand = (CX + ax, by + ay)
        L.limb(sh, hand, width=3)
        stick_end = (hand[0] + 5, hand[1] - 6) if ay < 4 else (hand[0] + 6, hand[1] + 3)
        L.prop([hand, stick_end], value=BRIGHT, width=2)
        L.prop_px(stick_end[0], stick_end[1], INK)
    for sx, sy2 in p["sparks"]:
        L.prop_px(CX + sx, by + sy2, INK)
    return L.render()


def drum_frames():
    r = {}
    r["idle"] = [pose(bob=b, feet=((-6, 0), (6, 0)), arm=(14, 10), back_arm=(-14, 10)) for b in (0, 0, 1, 1)]
    walk = []
    for i in range(6):
        s = math.sin(i / 6 * math.tau)
        walk.append(pose(bob=1 if abs(s) > 0.7 else 0, feet=((-6 + round(-2 * s), 1 if s < -0.3 else 0), (6 + round(2 * s), 1 if s > 0.3 else 0)),
                         arm=(14, 10 + round(s)), back_arm=(-14, 10 - round(s)), lean=round(s)))
    r["walk"] = walk
    r["run"] = [vary(q, crouch=1) for q in walk]
    r["windup"] = [
        pose(crouch=-1, feet=((-7, 0), (7, 0)), arm=(16, -2), back_arm=(-16, -2)),
        pose(crouch=-2, feet=((-7, 0), (7, 0)), arm=(15, -7), back_arm=(-15, -7)),
        pose(crouch=-2, feet=((-7, 0), (7, 0)), arm=(14, -8), back_arm=(-14, -8), sparks=((18, -16), (-12, -16))),
    ]
    r["attack"] = [
        pose(crouch=2, feet=((-7, 0), (7, 0)), arm=(10, 8), back_arm=(-6, 9), sparks=((12, 8), (14, 6), (10, 4))),
        pose(crouch=3, feet=((-8, 0), (8, 0)), arm=(9, 10), back_arm=(-5, 10), sparks=((15, 9), (17, 12), (13, 15))),
        pose(crouch=1, feet=((-7, 0), (7, 0)), arm=(12, 9), back_arm=(-10, 9)),
        pose(crouch=0, feet=((-6, 0), (6, 0)), arm=(14, 10), back_arm=(-14, 10)),
    ]
    r["stagger"] = [
        pose(lean=-3, crouch=1, feet=((-8, 0), (5, 1)), arm=(10, 0), back_arm=(-16, 2)),
        pose(lean=-4, crouch=0, feet=((-8, 0), (5, 0)), arm=(11, -2), back_arm=(-17, 0)),
        pose(lean=-3, crouch=1, feet=((-7, 0), (6, 0)), arm=(11, 2), back_arm=(-16, 4), bob=1),
    ]
    r["hurt"] = [pose(lean=-3, crouch=1, arm=(12, 6), back_arm=(-15, 8)), pose(lean=-2, arm=(13, 8), back_arm=(-14, 9))]
    r["die"] = [
        pose(lean=-3, crouch=3, arm=(12, 10), back_arm=(-14, 12)),
        pose(lean=-1, crouch=8, feet=((-8, 0), (8, 0)), arm=(14, 14), back_arm=(-14, 14)),
        pose(lying=1),
        pose(lying=2),
    ]
    return [[draw_drum(q) for q in r[name]] for name in ROWS]


def build():
    out = {}
    for name, frames, fw, fh in (
        ("bandit", bandit_frames(), 48, 32),
        ("assassin", assassin_frames(), 48, 32),
        ("mimic", mimic_frames(), 48, 32),
        ("drum_yokai", drum_frames(), 64, 48),
    ):
        img = sheet(frames, fw, fh, 6)
        img.save(out_path("sprites", name + ".png"))
        out[name] = img
    return out


if __name__ == "__main__":
    import sys
    imgs = build()
    if len(sys.argv) > 1:
        for name, img in imgs.items():
            preview(img, "%s/%s_preview.png" % (sys.argv[1], name), 4)
    print("enemies done")
