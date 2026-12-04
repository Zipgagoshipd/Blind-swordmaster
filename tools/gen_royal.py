"""마지막 마당의 적을 소리로만 본 모습 (회색조 먹선). 눈먼 검객에게는 요괴로 들린 이들이다.

  royal_guard.png  호위 요괴: 전립을 쓰고 창을 든 군사. 64x48 (발바닥 y=48, 몸 중심 x=32)
                   줄 순서는 gen_enemies 의 ROWS 와 같다 (idle, walk, run, windup, attack, stagger, hurt, die).
  daewang.png      대왕 요괴: 투구와 갑옷 차림의 큰 몸, 긴 칼. 96x80 (발바닥 y=78, 몸 중심 x=48), 한 줄 8칸.
      0 idle(6) 1 walk(8) 2 sweep(8: 준비 4 + 베기 4) 3 dash(8: 준비 3 + 돌진 2 + 멈춤 3)
      4 leap(8: 웅크림 2 + 솟음 2 + 떨어짐 1 + 내려찍기 3) 5 summon(6) 6 volley(6)
      7 stagger(4) 8 hurt(2) 9 die(6, 마지막은 쓰러진 몸)
  scripts/boss/daewang_boss.gd 의 ANIMS 와 줄 순서가 같아야 한다.

실행: python3 tools/gen_royal.py [미리보기 폴더]
"""
import math
import sys

from art_common import out_path
from gen_enemies import BLADE, COLS, ROWS, Rig, broad_blade, cycle, gait, glint, head_stamp, pose
from puppet import Mat, Puppet, add, from_angle, preview, sheet

# ================================================================ 호위 요괴 (창 든 군사)

FW, FH, CX, GROUND = 64, 48, 32.0, 48.0

GD_COAT = Mat(24, rim=46, shade=16, inner=130, group="coat")
GD_COAT_BACK = Mat(14, rim=14, shade=14, inner=None, group="back")
GD_SLEEVE = Mat(30, rim=54, shade=20, inner=140)
GD_PANTS = Mat(20, rim=38, shade=14, inner=120)
GD_PANTS_BACK = Mat(12, rim=12, shade=12, inner=None, group="back")
GD_HAND = Mat(48, rim=60, shade=40, inner=130)
GD_FACE = Mat(42, rim=42, shade=42, inner=None, group="head")
GD_HAT = Mat(14, rim=32, shade=10, inner=None, group="head")

# O 윤곽, k 얼굴, h 전립 몸, B 챙, t 꼭대기 술 (밝게). 기준점 (5, 6) 은 얼굴 가운데.
GD_HEAD = [
    "....OtO....",
    "...OtttO...",
    "...OhhhO...",
    "..OhhhhhO..",
    "OBBBBBBBBBO",
    ".OOkkkkkOO.",
    "...OkkkkkO.",
    "...OkkkkO..",
    "....OkkO...",
    ".....OO....",
]


def spear(P, hand, ang, length, back=7.0):
    """창: 손에서 뒤로 back, 앞으로 length 만큼 자루, 그 끝에 날과 술."""
    d = from_angle(ang, 1.0)
    n = (-d[1], d[0])
    butt = add(hand, d, -back)
    neck = add(hand, d, length)
    P.line([butt, neck], 165)
    lab = P.part(BLADE)
    tip = add(neck, d, 5.5)
    P.poly(lab, [add(neck, n, -1.0), add(add(neck, d, 1.6), n, -1.5), tip, add(add(neck, d, 1.6), n, 1.5),
                 add(neck, n, 1.0)])
    for k in (0.4, 1.4):
        P.dot(*add(add(neck, d, -k), n, 1.3), 200)
    P.dot(*add(add(neck, d, -1.2), n, 2.3), 140)
    return tip


def draw_guard(p):
    P = Puppet(FW, FH, light=1)
    if p["lying"]:
        return guard_lying(P, p["lying"])
    R = Rig(p, CX, GROUND, 36.0, torso=(5.4, 9.2, 11.8), leg=(5.6, 5.6), arm=(4.6, 4.2),
            shoulders=((2.0, 1.4), (-2.6, 1.6)))
    # 1. 뒷팔
    arm_b = P.part(GD_COAT_BACK)
    P.capsule(arm_b, R.sh_b, R.elbow_b, 1.7, 1.5)
    P.capsule(arm_b, R.elbow_b, R.hand_b, 1.5, 1.3)
    P.ellipse(arm_b, R.hand_b[0], R.hand_b[1], 1.4, 1.4)
    # 2. 다리: 행전 감은 바지와 목 긴 신
    for (h, knee, ankle), mat in ((R.legs_b, GD_PANTS_BACK), (R.legs_f, GD_PANTS)):
        lab = P.part(mat)
        P.capsule(lab, h, knee, 2.1, 1.8)
        P.capsule(lab, knee, ankle, 1.6, 1.3)
        toe = add(ankle, (2.4, 0.8))
        P.poly(lab, [add(ankle, (-1.3, -1.2)), add(ankle, (0.9, -1.2)), add(toe, (0.6, 0.2)), add(toe, (0.2, 1.1)),
                     add(ankle, (-1.4, 1.6))])
        if mat is GD_PANTS:
            P.line([add(knee, (-1.2, 1.4)), add(knee, (1.0, 1.8))], 120, clip=lab)
            P.line([add(ankle, (-1.2, -2.0)), add(ankle, (1.0, -1.8))], 150, clip=lab)
    # 3. 몸통: 무릎까지 오는 군복, 아래가 조금 퍼진다
    fl = p["flow"]
    wv = math.sin(p["wave"])
    coat = P.part(GD_COAT)
    hem_b = (R.hip[0] - 5.2 - fl * 1.6, R.hip[1] + 6.6 - fl * 0.6 + 0.3 * wv)
    hem_f = (R.hip[0] + 4.4 + fl * 0.4, R.hip[1] + 6.4)
    P.poly(coat, [R.at(R.neck, (-3.0, 0.2)), R.at(R.neck, (2.4, 0.0)), R.at(R.neck, (4.2, 1.6)),
                  R.at(R.chest, (4.4, 0.6)), R.at(R.hip, (3.6, -0.6)), hem_f,
                  (hem_f[0] - 3.0, hem_f[1] + 0.4), (hem_b[0] + 3.0, hem_b[1] + 0.2), hem_b,
                  R.at(R.hip, (-3.8, -0.6)), R.at(R.chest, (-4.4, 0.6)), R.at(R.neck, (-4.2, 1.6))])
    # 앞섶과 허리띠 (광다회)
    P.line([R.at(R.neck, (2.0, 0.4)), R.at(R.chest, (0.6, 0.0)), R.at(R.hip, (-0.6, 0.4))], 130, clip=coat)
    belt_b, belt_f = R.at(R.hip, (-3.8, -1.4)), R.at(R.hip, (3.8, -1.4))
    P.line([belt_b, belt_f], 200, clip=coat)
    knot = R.at(R.hip, (-3.2, -1.2))
    P.line([knot, add(knot, (-1.2 - fl * 1.8, 2.6 - fl * 0.8 + 0.4 * wv)),
            add(knot, (-1.8 - fl * 2.6, 4.6 - fl * 1.4 - 0.4 * wv))], 170)
    # 4. 앞팔
    arm = P.part(GD_SLEEVE)
    P.capsule(arm, R.sh_f, R.elbow_f, 1.9, 1.7)
    P.capsule(arm, R.elbow_f, R.hand_f, 1.7, 1.4)
    hand = P.part(GD_HAND)
    P.ellipse(hand, R.hand_f[0], R.hand_f[1], 1.5, 1.5)
    # 5. 머리: 전립
    face = P.part(GD_FACE)
    hat = P.part(GD_HAT)
    head_stamp(P, GD_HEAD, (5, 6), add(R.head, (p["tilt"] * 0.1, 0.0)),
               {"O": (face, 255), "k": (face, None), "h": (hat, None), "B": (hat, 230), "t": (hat, 205)})
    # 6. 창
    if p["weapon"] is not None:
        tip = spear(P, R.hand_f, p["weapon"][0], p["weapon"][1])
        if p["glint"]:
            glint(P, tip)
    return P.render()


def guard_lying(P, k):
    """쓰러진 군사. k=2 는 창을 놓친 뒤."""
    X = CX
    legs = P.part(GD_PANTS)
    P.capsule(legs, (X - 6.0, 45.6), (X - 15.0, 46.2), 1.9, 1.4)
    coat = P.part(GD_COAT)
    P.poly(coat, [(X - 9.0, 43.6), (X + 5.0, 42.8), (X + 7.0, 46.0), (X + 6.0, 48.0), (X - 10.0, 48.0)])
    arm = P.part(GD_SLEEVE)
    P.capsule(arm, (X + 3.0, 45.0), (X + 9.0 + k, 46.4), 1.7, 1.4)
    face = P.part(GD_FACE)
    P.ellipse(face, X + 9.0, 44.8, 2.4, 2.2)
    hat = P.part(GD_HAT)
    P.poly(hat, [(X + 7.0, 40.8), (X + 13.0, 41.6), (X + 12.6, 43.0), (X + 6.6, 42.4)])
    P.line([(X + 6.0, 41.6), (X + 14.2, 42.8)], 230)
    P.line([(X - 4.0 + k * 3, 47.4), (X + 20.0 + k * 3, 47.0)], 165)
    return P.render()


def guard_frames():
    r = {}
    r["idle"] = [pose(lean=2.0, drop=0.3 + 0.3 * math.sin(cycle(i, 6)), fh=(3.0, 4.6), bh=(-1.0, 6.4),
                      weapon=(-84.0, 17.0), flow=0.2 + 0.1 * math.sin(cycle(i, 6)), wave=cycle(i, 6))
                 for i in range(6)]
    r["walk"] = gait(8, 3.4, 1.5, lean=5.0, fh=lambda s, c: (3.0 + 0.6 * c, 4.2), bh=lambda s, c: (-1.0 - 1.2 * c, 6.2),
                     weapon=lambda s, c: (-72.0 + 4.0 * c, 17.0), flow=0.4)
    r["run"] = gait(8, 5.6, 2.6, lean=14.0, drop=lambda s, c: 1.0 + 0.8 * abs(s), fh=lambda s, c: (4.0 + 1.0 * c, 3.0),
                    bh=lambda s, c: (-0.5, 3.8), weapon=lambda s, c: (-14.0 + 3.0 * c, 13.0), flow=1.0)
    r["windup"] = [
        pose(lean=-4.0, drop=0.6, ff=(4.0, 0.0), bf=(-4.5, 0.0), fh=(1.0, 4.0), bh=(-3.0, 4.6), weapon=(-6.0, 13.0),
             flow=0.2),
        pose(lean=-8.0, drop=1.0, ff=(4.5, 0.0), bf=(-5.0, 0.0), fh=(-1.0, 4.4), bh=(-5.0, 4.8), weapon=(-4.0, 13.0),
             flow=0.1),
        pose(lean=-10.0, drop=1.2, ff=(4.5, 0.0), bf=(-5.5, 0.0), fh=(-2.4, 4.6), bh=(-6.0, 5.0), weapon=(-3.0, 13.0),
             flow=0.0),
        pose(lean=-10.0, drop=1.2, ff=(4.5, 0.0), bf=(-5.5, 0.0), fh=(-2.6, 4.6), bh=(-6.2, 5.0), weapon=(-3.0, 13.0),
             flow=0.0, glint=True),
    ]
    r["attack"] = [
        pose(lean=10.0, drop=1.0, x=2.0, ff=(7.0, 0.0), bf=(-5.0, 0.0), fh=(6.0, 3.6), bh=(1.0, 4.2),
             weapon=(-2.0, 12.0), flow=0.6),
        pose(lean=20.0, drop=2.0, x=3.0, ff=(9.0, 0.0), bf=(-6.0, 0.0), fh=(9.0, 3.0), bh=(4.0, 3.6),
             weapon=(0.0, 12.0), flow=0.9),
        pose(lean=22.0, drop=2.2, x=3.0, ff=(9.0, 0.0), bf=(-6.0, 0.0), fh=(9.4, 3.0), bh=(4.4, 3.6),
             weapon=(0.0, 12.0), flow=0.9),
        pose(lean=14.0, drop=1.6, x=2.0, ff=(8.0, 0.0), bf=(-5.5, 0.0), fh=(6.6, 3.6), bh=(1.6, 4.2),
             weapon=(4.0, 12.0), flow=0.6),
        pose(lean=6.0, drop=0.8, x=1.0, ff=(5.0, 0.0), bf=(-4.5, 0.0), fh=(4.0, 4.4), bh=(-1.0, 5.4),
             weapon=(-30.0, 14.0), flow=0.4),
    ]
    r["stagger"] = [
        pose(lean=-12.0 - 3.0 * math.sin(cycle(i, 4)), drop=0.6, x=-0.6 * math.sin(cycle(i, 4)),
             ff=(3.0, 1.0 if i == 0 else 0.0), bf=(-5.0, 0.0), fh=(1.0, 1.0), bh=(-4.0, 2.0),
             weapon=(-110.0 + 8.0 * math.sin(cycle(i, 4)), 14.0), tilt=-6.0, flow=0.0) for i in range(4)
    ]
    r["hurt"] = [
        pose(lean=-12.0, drop=0.8, x=-1.0, ff=(3.0, 1.0), bf=(-4.0, 0.0), fh=(2.0, 3.0), weapon=(-120.0, 14.0),
             flow=-0.2),
        pose(lean=-7.0, drop=1.0, x=-1.0, ff=(3.0, 0.0), bf=(-4.0, 0.0), fh=(2.4, 4.6), weapon=(-100.0, 15.0),
             flow=0.0),
    ]
    r["die"] = [
        pose(lean=-14.0, drop=1.0, ff=(3.0, 1.0), bf=(-4.0, 0.0), fh=(1.0, 2.0), weapon=(-130.0, 14.0)),
        pose(lean=10.0, drop=5.0, ff=(4.0, 0.0), bf=(-4.0, 0.0), fh=(4.0, 6.0), weapon=(170.0, 14.0)),
        pose(lean=30.0, drop=8.0, ff=(5.0, 0.0), bf=(-5.0, 0.0), fh=(5.0, 7.0), bh=(1.0, 7.0)),
        pose(lying=1),
        pose(lying=2),
    ]
    return [[draw_guard(q) for q in r[name]] for name in ROWS]


# ================================================================ 대왕 요괴 (투구와 갑옷의 큰 몸)

BW, BH, BCX, BGROUND = 96, 80, 48.0, 78.0
BOSS_ROWS = ["idle", "walk", "sweep", "dash", "leap", "summon", "volley", "stagger", "hurt", "die"]

DW_ARMOR = Mat(28, rim=56, shade=18, inner=150, group="armor")
DW_ARMOR_BACK = Mat(14, rim=14, shade=14, inner=None, group="back")
DW_SKIRT = Mat(20, rim=42, shade=14, inner=130, group="armor")
DW_PAULDRON = Mat(36, rim=66, shade=22, inner=175)
DW_SLEEVE = Mat(22, rim=44, shade=14, inner=140)
DW_GAUNT = Mat(40, rim=62, shade=28, inner=160)
DW_PANTS = Mat(18, rim=36, shade=12, inner=120)
DW_PANTS_BACK = Mat(10, rim=10, shade=10, inner=None, group="back")
DW_BOOT = Mat(12, rim=30, shade=10, inner=160)
DW_HELMET = Mat(32, rim=66, shade=20, inner=None, group="head")
DW_FACE = Mat(16, rim=16, shade=16, inner=None, group="head")
DW_FLAP = Mat(22, rim=40, shade=16, inner=None, group="head")

# 투구: O 윤곽, s 정수리 뿔, h 투구, B 챙, d 드림(목 가리개), k 얼굴(어둡게), e 번뜩이는 눈. 기준점 (6, 9).
DW_HEAD = [
    "......O......",
    ".....OsO.....",
    ".....OsO.....",
    "....OOsOO....",
    "....OhhhO....",
    "...OhhhhhO...",
    "..OhhhhhhhO..",
    "..OhhhhhhhO..",
    ".OBBBBBBBBBBO",
    ".OdOkkkkkkO..",
    ".OdOkkkeekeO.",
    ".OdOkkkkkkkO.",
    ".OddOkkkkkO..",
    ".OdddOkkkO...",
    "..OddOOOOO...",
    "...OOO.......",
]

# 쓰러진 투구 (옆으로 누운)
DW_HEAD_LYING = [
    "..OOOOOO....",
    ".OhhhhhhOO..",
    "OhhhhhhhhsO.",
    "OBhhhhhhhsso",
    "OBkkkkkhhOO.",
    ".OkkkkkOO...",
    "..OOOOO.....",
]


def boss_pose(**kw):
    q = dict(plume=0.0)
    q.update(kw)
    return pose(**q)


def draw_daewang(p):
    P = Puppet(BW, BH, light=1)
    if p["lying"]:
        return daewang_lying(P, p["lying"])
    R = Rig(p, BCX, BGROUND, 58.0, torso=(9.6, 16.4, 21.4), leg=(10.2, 10.2), arm=(8.4, 7.8),
            shoulders=((4.2, 2.6), (-5.0, 2.8)), knee=(1.0, 0.2))
    fl = p["flow"]
    wv = math.sin(p["wave"])
    # 1. 뒷팔
    arm_b = P.part(DW_ARMOR_BACK)
    P.capsule(arm_b, R.sh_b, R.elbow_b, 3.2, 2.8)
    P.capsule(arm_b, R.elbow_b, R.hand_b, 2.8, 2.4)
    P.ellipse(arm_b, R.hand_b[0], R.hand_b[1], 2.6, 2.6)
    # 2. 다리: 두툼한 바지와 목 긴 가죽신
    for (h, knee, ankle), mat in ((R.legs_b, DW_PANTS_BACK), (R.legs_f, DW_PANTS)):
        lab = P.part(mat)
        P.capsule(lab, h, knee, 3.8, 3.2)
        P.capsule(lab, knee, ankle, 3.0, 2.4)
        boot = P.part(DW_BOOT if mat is DW_PANTS else DW_PANTS_BACK)
        toe = add(ankle, (4.4, 1.2))
        P.poly(boot, [add(ankle, (-2.4, -4.4)), add(ankle, (2.2, -4.4)), add(ankle, (2.4, -1.0)),
                      add(toe, (0.8, 0.0)), add(toe, (0.4, 1.6)), add(ankle, (-2.6, 1.6))])
    # 3. 갑옷 아랫자락 (두정갑): 무릎 아래까지, 징이 박혔다
    skirt = P.part(DW_SKIRT)
    hem_b = (R.hip[0] - 9.6 - fl * 2.6, R.hip[1] + 13.0 - fl * 1.0 + 0.6 * wv)
    hem_f = (R.hip[0] + 8.4 + fl * 0.6, R.hip[1] + 12.6)
    P.poly(skirt, [R.at(R.hip, (-6.8, -2.0)), R.at(R.hip, (6.6, -2.0)), hem_f, (hem_f[0] - 2.0, hem_f[1] + 1.2),
                   ((hem_f[0] + hem_b[0]) / 2, hem_f[1] + 0.4), (hem_b[0] + 2.0, hem_b[1] + 1.0), hem_b])
    for k in range(5):
        t = (k + 0.5) / 5.0
        top = R.at(R.hip, (-6.0 + 12.0 * t, 0.0))
        bot = (hem_b[0] + (hem_f[0] - hem_b[0]) * t, hem_b[1] + (hem_f[1] - hem_b[1]) * t - 1.0)
        P.line([top, bot], 150, clip=skirt)
        for j in (0.35, 0.7):
            P.dot(top[0] + (bot[0] - top[0]) * j + 1.6, top[1] + (bot[1] - top[1]) * j, 200)
    # 4. 몸통 갑옷
    torso = P.part(DW_ARMOR)
    P.poly(torso, [R.at(R.neck, (-5.6, 0.4)), R.at(R.neck, (4.4, 0.0)), R.at(R.neck, (7.6, 2.6)),
                   R.at(R.chest, (8.0, 1.0)), R.at(R.hip, (6.8, -1.2)), R.at(R.hip, (6.4, 1.0)),
                   R.at(R.hip, (-7.0, 1.0)), R.at(R.hip, (-7.6, -1.6)), R.at(R.chest, (-8.2, 1.0)),
                   R.at(R.neck, (-8.4, 2.6))])
    # 가슴의 둥근 호심경과 비늘 줄
    mirror = R.at(R.chest, (2.4, -1.6))
    P.line([add(mirror, (-2.4, 0.0)), add(mirror, (0.0, -2.4)), add(mirror, (2.4, 0.0)), add(mirror, (0.0, 2.4)),
            add(mirror, (-2.4, 0.0))], 220, clip=torso)
    P.dot(mirror[0], mirror[1], 255)
    for k in range(3):
        a = R.at(R.chest, (-7.0, 3.0 + k * 2.6))
        b = R.at(R.chest, (6.6, 3.0 + k * 2.6))
        P.line([a, b], 120, clip=torso)
    belt_b, belt_f = R.at(R.hip, (-7.4, -2.6)), R.at(R.hip, (6.8, -2.6))
    P.line([belt_b, belt_f], 230, clip=torso)
    P.line([add(belt_b, (0.0, 1.0)), add(belt_f, (0.0, 1.0))], 180, clip=torso)
    # 5. 앞팔: 소매, 어깨 가리개, 손등 가리개
    arm = P.part(DW_SLEEVE)
    P.capsule(arm, R.sh_f, R.elbow_f, 3.4, 3.0)
    gaunt = P.part(DW_GAUNT)
    P.capsule(gaunt, R.elbow_f, R.hand_f, 3.0, 2.6)
    P.ellipse(gaunt, R.hand_f[0], R.hand_f[1], 2.8, 2.8)
    pad = P.part(DW_PAULDRON)
    sh = R.sh_f
    P.poly(pad, [add(sh, (-5.0, -2.6)), add(sh, (2.0, -3.6)), add(sh, (5.0, -1.0)), add(sh, (4.6, 3.6)),
                 add(sh, (-1.0, 4.4)), add(sh, (-5.2, 2.0))])
    for k in range(2):
        P.line([add(sh, (-4.4, -0.4 + k * 2.4)), add(sh, (4.2, 0.2 + k * 2.4))], 150, clip=pad)
    # 6. 머리: 투구와 상모 (꼭대기 깃털이 뒤로 날린다)
    face = P.part(DW_FACE)
    helm = P.part(DW_HELMET)
    flap = P.part(DW_FLAP)
    x0, y0 = head_stamp(P, DW_HEAD, (6, 9), add(R.head, (p["tilt"] * 0.12, 0.0)),
                        {"O": (helm, 255), "s": (helm, 235), "h": (helm, None), "B": (helm, 230),
                         "d": (flap, None), "k": (face, None), "e": (face, 255)})
    top = (x0 + 6.5, y0 + 0.5)
    sway = p.get("plume", 0.0) + fl
    for k in range(3):
        P.line([top, add(top, (-3.0 - sway * 3.0 - k, -2.6 + k * 1.2 + 0.6 * wv)),
                add(top, (-7.0 - sway * 5.0 - k * 1.4, -1.0 + k * 1.6 - 0.8 * wv))], 215 - k * 30)
    # 7. 칼: 길고 넓은 환도
    if p["weapon"] is not None:
        tip = broad_blade(P, R.hand_f, p["weapon"][0], p["weapon"][1], 3.4)
        if p["glint"]:
            glint(P, tip)
    for sx, sy in p["sparks"]:
        P.dot(R.x + sx, BGROUND - 1 + sy, 255)
    return P.render()


def daewang_lying(P, k):
    """쓰러진 대왕 요괴 (갑옷 입은 몸이 엎드려 누웠다). k=2 는 칼을 놓친 뒤."""
    X = BCX
    G = BGROUND
    legs = P.part(DW_PANTS)
    P.capsule(legs, (X - 10.0, G - 4.0), (X - 26.0, G - 3.0), 3.4, 2.6)
    boot = P.part(DW_BOOT)
    P.poly(boot, [(X - 26.0, G - 6.6), (X - 33.0, G - 5.8), (X - 34.0, G - 2.6), (X - 33.0, G), (X - 25.0, G)])
    skirt = P.part(DW_SKIRT)
    P.poly(skirt, [(X - 14.0, G - 9.0), (X - 2.0, G - 9.4), (X, G), (X - 16.0, G)])
    torso = P.part(DW_ARMOR)
    P.poly(torso, [(X - 4.0, G - 11.0), (X + 10.0, G - 11.4), (X + 13.0, G - 5.0), (X + 12.0, G), (X - 4.0, G)])
    for j in range(3):
        P.line([(X - 2.0 + j * 4.0, G - 10.0), (X - 2.0 + j * 4.0, G - 1.0)], 130, clip=torso)
    pad = P.part(DW_PAULDRON)
    P.poly(pad, [(X + 4.0, G - 13.0), (X + 11.0, G - 13.4), (X + 12.0, G - 8.0), (X + 5.0, G - 7.0)])
    arm = P.part(DW_GAUNT)
    P.capsule(arm, (X + 10.0, G - 3.0), (X + 22.0 + k, G - 2.0), 2.6, 2.2)
    face = P.part(DW_FACE)
    helm = P.part(DW_HELMET)
    P.stamp(DW_HEAD_LYING, int(X + 12), int(G - 9), {"O": (helm, 255), "h": (helm, None), "s": (helm, 235),
                                                      "o": (helm, 200), "B": (helm, 230), "k": (face, None)})
    # 손에서 놓친 칼
    P.line([(X + 18.0 + k * 3, G - 0.6), (X + 44.0 + k * 3, G - 1.6)], 210)
    P.line([(X + 18.0 + k * 3, G - 1.6), (X + 21.0 + k * 3, G - 1.8)], 170)
    return P.render()


def daewang_frames():
    r = {}
    r["idle"] = [boss_pose(lean=3.0, drop=0.6 + 0.6 * math.sin(cycle(i, 6)), ff=(4.0, 0.0), bf=(-5.0, 0.0),
                           fh=(5.0, 9.0), bh=(-2.4, 10.4), weapon=(66.0 + 3.0 * math.sin(cycle(i, 6)), 26.0),
                           flow=0.2 + 0.1 * math.sin(cycle(i, 6)), wave=cycle(i, 6)) for i in range(6)]
    r["walk"] = gait(8, 6.0, 2.4, lean=6.0, drop=lambda s, c: 0.8 * abs(s), fh=lambda s, c: (5.0 + 1.2 * c, 9.0),
                     bh=lambda s, c: (-2.0 - 2.0 * c, 10.0), weapon=lambda s, c: (58.0 + 6.0 * c, 26.0), flow=0.4)
    # 휘두르기: 칼을 어깨 뒤로 크게 젖혔다가 (번쩍) 앞으로 크게 가른다
    r["sweep"] = [
        boss_pose(lean=-2.0, drop=0.8, ff=(5.0, 0.0), bf=(-6.0, 0.0), fh=(2.0, -2.0), bh=(-3.0, 6.0),
                  weapon=(-120.0, 26.0), flow=0.2),
        boss_pose(lean=-8.0, drop=1.6, ff=(6.0, 0.0), bf=(-7.0, 0.0), fh=(-1.0, -9.0), bh=(-4.0, 4.0),
                  weapon=(-150.0, 26.0), flow=0.1),
        boss_pose(lean=-12.0, drop=2.0, ff=(6.0, 0.0), bf=(-7.5, 0.0), fh=(-3.0, -11.0), bh=(-5.0, 3.0),
                  weapon=(-168.0, 26.0), flow=0.0),
        boss_pose(lean=-12.0, drop=2.0, ff=(6.0, 0.0), bf=(-7.5, 0.0), fh=(-3.2, -11.4), bh=(-5.0, 3.0),
                  weapon=(-172.0, 26.0), flow=0.0, glint=True),
        boss_pose(lean=8.0, drop=1.4, x=3.0, ff=(9.0, 0.0), bf=(-7.0, 0.0), fh=(7.0, -6.0), bh=(-3.0, 6.0),
                  weapon=(-60.0, 27.0), flow=0.6),
        boss_pose(lean=18.0, drop=3.0, x=5.0, ff=(11.0, 0.0), bf=(-8.0, 0.0), fh=(11.0, 0.0), bh=(-2.0, 7.0),
                  weapon=(-8.0, 28.0), flow=0.9),
        boss_pose(lean=22.0, drop=4.0, x=5.0, ff=(11.0, 0.0), bf=(-8.0, 0.0), fh=(10.0, 7.0), bh=(-2.0, 8.0),
                  weapon=(40.0, 27.0), flow=0.9),
        boss_pose(lean=14.0, drop=3.0, x=4.0, ff=(10.0, 0.0), bf=(-7.0, 0.0), fh=(7.0, 9.0), bh=(-2.0, 9.0),
                  weapon=(72.0, 26.0), flow=0.6),
    ]
    # 돌진: 낮게 웅크려 칼을 뒤로 (번쩍) → 몸을 던져 찌른다 → 멈춰 선다
    r["dash"] = [
        boss_pose(lean=10.0, drop=3.0, ff=(6.0, 0.0), bf=(-8.0, 0.0), fh=(-2.0, 8.0), bh=(-5.0, 6.0),
                  weapon=(160.0, 26.0), flow=0.3),
        boss_pose(lean=16.0, drop=4.6, ff=(7.0, 0.0), bf=(-9.0, 0.0), fh=(-4.0, 8.0), bh=(-6.0, 6.0),
                  weapon=(170.0, 26.0), flow=0.3),
        boss_pose(lean=18.0, drop=5.0, ff=(7.0, 0.0), bf=(-9.5, 0.0), fh=(-4.6, 8.0), bh=(-6.4, 6.0),
                  weapon=(172.0, 26.0), flow=0.3, glint=True),
        boss_pose(lean=30.0, drop=4.0, x=4.0, ff=(10.0, 2.0), bf=(-11.0, 1.0), fh=(12.0, 2.0), bh=(-8.0, 2.0),
                  weapon=(-4.0, 28.0), flow=1.2),
        boss_pose(lean=32.0, drop=4.4, x=5.0, ff=(11.0, 0.0), bf=(-12.0, 0.0), fh=(13.0, 2.4), bh=(-8.0, 3.0),
                  weapon=(0.0, 28.0), flow=1.4),
        boss_pose(lean=22.0, drop=3.6, x=4.0, ff=(10.0, 0.0), bf=(-9.0, 0.0), fh=(10.0, 5.0), bh=(-5.0, 6.0),
                  weapon=(20.0, 27.0), flow=0.9),
        boss_pose(lean=12.0, drop=2.4, x=2.0, ff=(8.0, 0.0), bf=(-7.0, 0.0), fh=(7.0, 8.0), bh=(-3.0, 8.0),
                  weapon=(55.0, 26.0), flow=0.5),
        boss_pose(lean=6.0, drop=1.2, ff=(5.0, 0.0), bf=(-6.0, 0.0), fh=(5.0, 9.0), bh=(-2.4, 10.0),
                  weapon=(64.0, 26.0), flow=0.3),
    ]
    # 뛰어올라 내려찍기
    r["leap"] = [
        boss_pose(lean=14.0, drop=5.0, ff=(6.0, 0.0), bf=(-7.0, 0.0), fh=(4.0, 4.0), bh=(-4.0, 6.0),
                  weapon=(-60.0, 26.0), flow=0.2),
        boss_pose(lean=18.0, drop=7.0, ff=(6.5, 0.0), bf=(-7.5, 0.0), fh=(3.0, 2.0), bh=(-5.0, 4.0),
                  weapon=(-80.0, 26.0), flow=0.1, glint=True),
        boss_pose(lean=4.0, drop=-6.0, ff=(4.0, 7.0), bf=(-5.0, 4.0), fh=(1.0, -12.0), bh=(-4.0, -6.0),
                  weapon=(-100.0, 26.0), flow=-0.6),
        boss_pose(lean=0.0, drop=-7.0, ff=(5.0, 9.0), bf=(-5.0, 6.0), fh=(-1.0, -13.0), bh=(-5.0, -8.0),
                  weapon=(-120.0, 26.0), flow=-0.8),
        boss_pose(lean=10.0, drop=-4.0, ff=(6.0, 4.0), bf=(-6.0, 2.0), fh=(6.0, -8.0), bh=(-2.0, -2.0),
                  weapon=(-70.0, 27.0), flow=-0.4),
        boss_pose(lean=26.0, drop=7.0, ff=(9.0, 0.0), bf=(-9.0, 0.0), fh=(11.0, 8.0), bh=(-2.0, 9.0),
                  weapon=(70.0, 26.0), flow=1.0, sparks=((26.0, 0.0), (30.0, -2.0), (22.0, -3.0), (34.0, -1.0))),
        boss_pose(lean=22.0, drop=6.0, ff=(9.0, 0.0), bf=(-9.0, 0.0), fh=(10.0, 9.0), bh=(-2.0, 9.0),
                  weapon=(76.0, 26.0), flow=0.6, sparks=((34.0, -4.0), (20.0, -5.0))),
        boss_pose(lean=12.0, drop=3.0, ff=(7.0, 0.0), bf=(-7.0, 0.0), fh=(7.0, 9.0), bh=(-2.4, 10.0),
                  weapon=(70.0, 26.0), flow=0.3),
    ]
    # 호위를 부른다: 칼을 땅에 짚고 뒷손을 높이 들어 외친다
    r["summon"] = [
        boss_pose(lean=0.0, drop=1.0, ff=(5.0, 0.0), bf=(-6.0, 0.0), fh=(7.0, 10.0), bh=(-4.0, 2.0),
                  weapon=(84.0, 26.0), flow=0.2),
        boss_pose(lean=-4.0, drop=1.2, ff=(5.0, 0.0), bf=(-6.0, 0.0), fh=(7.0, 10.0), bh=(-5.0, -8.0),
                  weapon=(86.0, 26.0), flow=0.3, tilt=-4.0),
        boss_pose(lean=-8.0, drop=1.4, ff=(5.0, 0.0), bf=(-6.0, 0.0), fh=(7.0, 10.0), bh=(-4.0, -15.0),
                  weapon=(86.0, 26.0), flow=0.5, tilt=-10.0, plume=0.6),
    ] + [boss_pose(lean=-8.0, drop=1.4 + 0.3 * math.sin(cycle(i, 3)), ff=(5.0, 0.0), bf=(-6.0, 0.0), fh=(7.0, 10.0),
                   bh=(-4.0, -15.4), weapon=(86.0, 26.0), flow=0.6 + 0.2 * math.sin(cycle(i, 3)), tilt=-12.0,
                   plume=0.8, wave=cycle(i, 3)) for i in range(3)]
    # 화살비를 부른다: 칼끝을 하늘로 세웠다가 앞으로 내리친다
    r["volley"] = [
        boss_pose(lean=-2.0, drop=0.8, ff=(5.0, 0.0), bf=(-6.0, 0.0), fh=(4.0, -6.0), bh=(-3.0, 8.0),
                  weapon=(-92.0, 26.0), flow=0.2),
        boss_pose(lean=-6.0, drop=1.0, ff=(5.0, 0.0), bf=(-6.0, 0.0), fh=(3.0, -12.0), bh=(-4.0, 6.0),
                  weapon=(-96.0, 26.0), flow=0.3, tilt=-6.0),
        boss_pose(lean=-6.0, drop=1.0, ff=(5.0, 0.0), bf=(-6.0, 0.0), fh=(3.0, -12.4), bh=(-4.0, 6.0),
                  weapon=(-98.0, 26.0), flow=0.3, tilt=-6.0, glint=True),
        boss_pose(lean=6.0, drop=1.4, x=2.0, ff=(7.0, 0.0), bf=(-6.0, 0.0), fh=(8.0, -4.0), bh=(-3.0, 8.0),
                  weapon=(-40.0, 27.0), flow=0.6),
        boss_pose(lean=10.0, drop=1.8, x=2.0, ff=(7.0, 0.0), bf=(-6.0, 0.0), fh=(9.0, 0.0), bh=(-3.0, 8.0),
                  weapon=(-14.0, 27.0), flow=0.6),
        boss_pose(lean=6.0, drop=1.2, ff=(5.0, 0.0), bf=(-6.0, 0.0), fh=(6.0, 6.0), bh=(-2.4, 9.0),
                  weapon=(40.0, 26.0), flow=0.3),
    ]
    r["stagger"] = [
        boss_pose(lean=-12.0 - 3.0 * math.sin(cycle(i, 4)), drop=1.6, x=-1.0 * math.sin(cycle(i, 4)),
                  ff=(5.0, 2.0 if i == 0 else 0.0), bf=(-8.0, 0.0), fh=(2.0, -1.0), bh=(-7.0, 3.0),
                  weapon=(-120.0 + 10.0 * math.sin(cycle(i, 4)), 26.0), tilt=-8.0, flow=0.0) for i in range(4)
    ]
    r["hurt"] = [
        boss_pose(lean=-10.0, drop=1.6, x=-1.0, ff=(5.0, 1.0), bf=(-6.0, 0.0), fh=(3.0, 4.0), bh=(-4.0, 6.0),
                  weapon=(130.0, 26.0), flow=-0.2),
        boss_pose(lean=-6.0, drop=1.4, x=-1.0, ff=(5.0, 0.0), bf=(-6.0, 0.0), fh=(4.0, 7.0), bh=(-3.0, 8.0),
                  weapon=(100.0, 26.0), flow=0.0),
    ]
    r["die"] = [
        boss_pose(lean=-14.0, drop=2.0, ff=(5.0, 2.0), bf=(-6.0, 0.0), fh=(2.0, 2.0), bh=(-5.0, 5.0),
                  weapon=(150.0, 26.0), tilt=-10.0),
        boss_pose(lean=6.0, drop=8.0, ff=(6.0, 0.0), bf=(-6.0, 0.0), fh=(6.0, 12.0), bh=(-2.0, 12.0),
                  weapon=(80.0, 26.0)),
        boss_pose(lean=18.0, drop=13.0, ff=(7.0, 0.0), bf=(-8.0, 0.0), fh=(8.0, 14.0), bh=(0.0, 14.0),
                  weapon=(60.0, 26.0)),
        boss_pose(lean=38.0, drop=16.0, ff=(8.0, 0.0), bf=(-9.0, 0.0), fh=(10.0, 13.0), bh=(2.0, 13.0)),
        boss_pose(lying=1),
        boss_pose(lying=2),
    ]
    return [[draw_daewang(q) for q in r[name]] for name in BOSS_ROWS]


# ================================================================ 내보내기

def build(preview_dir=None):
    for name, frames, fw, fh in (("royal_guard", guard_frames(), FW, FH),
                                 ("daewang", daewang_frames(), BW, BH)):
        img = sheet(frames, fw, fh, COLS)
        img.save(out_path("sprites", name + ".png"))
        if preview_dir:
            preview(img, "%s/%s_preview.png" % (preview_dir, name), 3)
        print(name, img.size)


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else None)
