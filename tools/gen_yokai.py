"""새 요괴 스프라이트 시트 생성기: 도깨비, 창귀, 여우불, 왕거미, 땅귀. 뼈대 인형(tools/puppet.py)으로 그린다.

프레임 크기와 발바닥 자리:
  도깨비  80x64 (발바닥 y=64, 몸 중심 x=40)
  창귀    64x48 (꼬리 끝 y=46, 몸 중심 x=32)  떠다닌다
  여우불  64x48 (발바닥 y=48, 몸 중심 x=32)  네 발
  왕거미  64x48 (발끝 y=48, 몸 중심 x=32)    줄에 매달린 그림이 한 줄 더 있다
  땅귀    64x48 (발바닥 y=48, 몸 중심 x=32)  흙 둔덕과 파고드는 그림이 두 줄 더 있다
한 줄에 8칸. 첫 여덟 줄의 순서는 scripts/enemy/enemy.gd 의 animation_table 과 같다.
  0 idle(6) 1 walk(8) 2 run(8) 3 windup(4) 4 attack(5) 5 stagger(4) 6 hurt(2) 7 die(5)
  왕거미 8 hang(4) / 땅귀 8 mound(6) 9 sink(4)

실행: python3 tools/gen_yokai.py [미리보기 폴더]
"""
import math
import random

from art_common import out_path
from gen_enemies import COLS, ROWS, Rig, cycle, gait, glint, head_stamp, pose
from puppet import Mat, Puppet, add, from_angle, ik, preview, rot, sheet


def lerp_pt(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


# ================================================================ 도깨비: 외뿔, 덥수룩한 갈기, 쇠못 박은 방망이

GW, GH, GCX, GGROUND = 80, 64, 40.0, 64.0

DK_SKIN = Mat(48, rim=78, shade=30, inner=150)
DK_SKIN_BACK = Mat(24, rim=24, shade=24, inner=None, group="back")
DK_CHEST = Mat(48, rim=78, shade=30, inner=None, group="torso")
DK_LOIN = Mat(30, rim=58, shade=20, inner=150, group="torso")
DK_LEG_BACK = Mat(20, rim=20, shade=20, inner=None, group="back")
DK_FACE = Mat(46, rim=46, shade=46, inner=None, group="head")
DK_HAIR = Mat(12, rim=26, shade=10, inner=None, group="hair")
DK_HORN = Mat(104, rim=136, shade=72, inner=210)
DK_CLUB = Mat(54, rim=88, shade=34, inner=170)

# O 윤곽, k 얼굴, b 짙은 눈썹, E 번뜩이는 눈, n 콧구멍, w 엄니, m 입 속. 기준점 (6, 5) 은 얼굴 가운데.
DK_HEAD = [
    "...OOOOOOO...",
    "..OkkkkkkkO..",
    ".OkkkkkkkkkO.",
    "OkbbbkkkbbbkO",
    "OkkEEkkkkEEkO",
    "OkkkkkkkkkkkO",
    "OkkkkknnkkkkO",
    "OkwkkkkkkkwkO",
    "OkwOOOOOOOwkO",
    "OkOmmmmmmmOkO",
    ".OkOOOOOOOkO.",
    "..OOOOOOOOO..",
]


def dk_pose(**kw):
    q = dict(club=(70.0, 26.0), hair=0.0, ff=(5.0, 0.0), bf=(-6.0, 0.0), fh=(5.0, 15.0), bh=(-3.0, 15.0))
    q.update(kw)
    return pose(**q)


def club(P, hand, ang, length):
    """쇠못 박은 방망이: 손잡이는 가늘고 끝으로 갈수록 굵다."""
    d = from_angle(ang, 1.0)
    n = (-d[1], d[0])
    P.line([add(hand, d, -3.4), add(hand, d, 2.0)], 170)
    lab = P.part(DK_CLUB)
    base = add(hand, d, 1.6)
    tip = add(hand, d, length)
    P.poly(lab, [add(base, n, -1.6), add(add(tip, d, -2.6), n, -4.0), add(add(tip, d, -0.4), n, -3.0),
                 add(add(tip, d, -0.4), n, 3.0), add(add(tip, d, -2.6), n, 4.0), add(base, n, 1.6)])
    # 쇠못: 굵은 쪽 양옆으로 삐죽
    for k in (0.42, 0.6, 0.78, 0.94):
        m = add(hand, d, length * k)
        w = 1.4 + 3.0 * k
        P.dot(*add(m, n, w + 1.2), 235)
        P.dot(*add(m, n, -w - 1.2), 235)
    P.line([add(base, n, 0.4), add(add(tip, d, -3.0), n, 1.6)], 120, clip=lab)
    return tip


def draw_dokkaebi(p):
    P = Puppet(GW, GH, light=1)
    if p["lying"]:
        return dokkaebi_lying(P, p["lying"])
    R = Rig(p, GCX, GGROUND, 41.0, torso=(8.6, 17.0, 23.6), leg=(12.2, 11.8), arm=(9.6, 9.2),
            shoulders=((7.2, 2.6), (-7.6, 3.0)))
    wv = math.sin(p["wave"])
    # 1. 덥수룩한 갈기 (머리 뒤로 삐죽삐죽)
    hair = P.part(DK_HAIR)
    hc = add(R.head, (-1.6, 0.4))
    spikes = []
    for k in range(11):
        a = -215.0 + k * 21.0 + p["hair"] * 5.0
        r = 11.0 if k % 2 == 0 else 7.4
        spikes.append(add(hc, from_angle(a + 3.0 * wv * (k % 3 - 1), r)))
    P.poly(hair, [add(hc, (3.0, 7.0))] + spikes + [add(hc, (4.0, -4.0))])
    # 2. 뒷팔
    arm_b = P.part(DK_SKIN_BACK)
    P.capsule(arm_b, R.sh_b, R.elbow_b, 4.0, 3.4)
    P.capsule(arm_b, R.elbow_b, R.hand_b, 3.4, 3.0)
    P.ellipse(arm_b, R.hand_b[0], R.hand_b[1], 3.2, 3.2)
    # 3. 다리: 굵은 넓적다리와 맨발
    for (h, knee, ankle), mat in ((R.legs_b, DK_LEG_BACK), (R.legs_f, DK_SKIN)):
        lab = P.part(mat)
        P.capsule(lab, h, knee, 5.0, 4.0)
        P.capsule(lab, knee, ankle, 3.8, 2.8)
        toe = add(ankle, (5.4, 1.2))
        P.poly(lab, [add(ankle, (-3.0, -0.8)), add(ankle, (1.4, -1.4)), add(toe, (1.0, 0.0)), add(toe, (0.6, 1.4)),
                     add(ankle, (-3.2, 1.6))])
        if mat is DK_SKIN:
            P.line([add(knee, (-2.2, -1.2)), add(knee, (1.4, -0.6))], 120, clip=lab)
            P.line([add(ankle, (-2.4, -2.6)), add(ankle, (2.0, -2.6))], 150, clip=lab)
    # 4. 몸통: 떡 벌어진 어깨, 불룩한 배
    torso = P.part(DK_CHEST)
    P.poly(torso, [R.at(R.neck, (-5.4, -0.6)), R.at(R.neck, (5.0, -1.0)), R.at(R.neck, (10.0, 2.0)),
                   R.at(R.chest, (9.4, -1.0)), R.at(R.chest, (8.6, 3.0)), R.at(R.hip, (6.4, -2.0)), R.at(R.hip, (5.4, 1.0)),
                   R.at(R.hip, (-5.4, 1.0)), R.at(R.hip, (-6.2, -2.4)), R.at(R.chest, (-8.4, 0.0)),
                   R.at(R.neck, (-10.0, 2.4))])
    P.line([R.at(R.neck, (0.6, 3.0)), R.at(R.chest, (1.2, -0.6)), R.at(R.chest, (7.0, -1.4))], 130, clip=torso)
    P.line([R.at(R.chest, (1.6, 1.4)), R.at(R.hip, (1.6, -3.0))], 110, clip=torso)
    P.line([R.at(R.chest, (-0.6, 4.2)), R.at(R.chest, (4.6, 4.2))], 100, clip=torso)
    P.line([R.at(R.neck, (-4.0, 2.0)), R.at(R.chest, (-4.6, 2.0))], 100, clip=torso)
    # 범 가죽 두렁이: 허리에 두르고 줄무늬
    loin = P.part(DK_LOIN)
    hem = R.hip[1] + 7.0 + 0.6 * wv
    P.poly(loin, [R.at(R.hip, (-6.6, -2.6)), R.at(R.hip, (6.6, -2.6)), (R.hip[0] + 7.4, hem - 1.0), (R.hip[0] + 3.0, hem + 0.6),
                  (R.hip[0] - 1.0, hem - 0.6), (R.hip[0] - 5.0, hem + 1.0), (R.hip[0] - 7.6, hem - 0.6)])
    for k in (-4.6, -1.2, 2.2, 5.4):
        P.line([R.at(R.hip, (k - 0.8, -1.6)), R.at(R.hip, (k + 0.4, 1.2)), R.at(R.hip, (k - 0.2, 4.0))], 150, clip=loin)
    P.line([R.at(R.hip, (-6.6, -2.2)), R.at(R.hip, (6.6, -2.2))], 200, clip=loin)
    # 5. 머리와 외뿔
    face = P.part(DK_FACE)
    x0, y0 = head_stamp(P, DK_HEAD, (6, 5), add(R.head, (p["tilt"] * 0.12, 0.0)),
                        {"O": (face, 255), "k": (face, None), "b": (face, 130), "E": (face, 250), "n": (face, 120),
                         "w": (face, 230), "m": (face, 8)})
    horn = P.part(DK_HORN)
    hb = (x0 + 6.5, y0 + 0.8)
    P.poly(horn, [add(hb, (-3.0, 0.8)), add(hb, (-2.0, -4.0)), add(hb, (0.6, -8.0)), add(hb, (3.4, -10.4)),
                  add(hb, (3.2, -7.0)), add(hb, (2.6, -3.0)), add(hb, (3.2, 0.8))])
    P.line([add(hb, (-1.6, -2.0)), add(hb, (1.6, -2.4))], 150, clip=horn)
    # 6. 앞팔과 방망이
    arm = P.part(DK_SKIN)
    P.capsule(arm, R.sh_f, R.elbow_f, 4.2, 3.6)
    P.capsule(arm, R.elbow_f, R.hand_f, 3.6, 3.2)
    P.ellipse(arm, R.hand_f[0], R.hand_f[1], 3.4, 3.4)
    P.line([add(R.elbow_f, (-1.4, -2.0)), add(R.elbow_f, (1.8, -1.6))], 120, clip=arm)
    if p["club"] is not None:
        tip = club(P, R.hand_f, p["club"][0], p["club"][1])
        if p["glint"]:
            glint(P, tip)
    for sx, sy in p["sparks"]:
        P.dot(R.x + sx, GGROUND - 1 - sy, 255)
    return P.render()


def dokkaebi_lying(P, k):
    """벌렁 나자빠진 도깨비. k=2 는 방망이가 굴러간 뒤."""
    X = GCX - 4.0
    legs = P.part(DK_SKIN)
    P.capsule(legs, (X - 10.0, 59.0), (X - 25.0, 61.0), 4.4, 3.0)
    P.capsule(legs, (X - 8.0, 58.0), (X - 22.0, 54.0 + k), 4.0, 2.8)
    hair = P.part(DK_HAIR)
    P.ellipse(hair, X + 17.0, 57.0, 7.0, 7.0)
    torso = P.part(DK_CHEST)
    P.poly(torso, [(X - 12.0, 54.0), (X + 9.0, 52.0), (X + 13.0, 57.0), (X + 12.0, 64.0), (X - 13.0, 64.0)])
    loin = P.part(DK_LOIN)
    P.poly(loin, [(X - 14.0, 55.0), (X - 8.0, 54.0), (X - 7.0, 63.0), (X - 15.0, 63.0)])
    face = P.part(DK_FACE)
    P.ellipse(face, X + 17.0, 58.6, 5.0, 5.0)
    horn = P.part(DK_HORN)
    P.poly(horn, [(X + 20.0, 55.0), (X + 28.0, 52.0), (X + 27.4, 54.0), (X + 21.4, 58.0)])
    P.line([(X + 24.0 + 2 * k, 63.0), (X + 40.0 + 2 * k, 61.6)], 230)
    P.line([(X + 28.0 + 2 * k, 60.6), (X + 39.0 + 2 * k, 59.6)], 160)
    return P.render()


def dokkaebi_frames():
    r = {}
    r["idle"] = [dk_pose(lean=6.0, drop=0.8 + 0.8 * math.sin(cycle(i, 6)), fh=(5.0, 14.0 - 0.6 * math.sin(cycle(i, 6))),
                         club=(66.0 + 3.0 * math.sin(cycle(i, 6)), 26.0), hair=math.sin(cycle(i, 6)), wave=cycle(i, 6))
                 for i in range(6)]
    r["walk"] = gait(8, 6.0, 3.0, lean=10.0, drop=lambda s, c: 1.0 + 1.2 * abs(s), fh=lambda s, c: (6.0 + 1.6 * c, 14.0),
                     bh=lambda s, c: (-3.0 - 2.4 * c, 15.0), club=lambda s, c: (62.0 + 6.0 * c, 26.0), hair=lambda s, c: s)
    r["run"] = gait(8, 9.0, 4.4, lean=20.0, drop=lambda s, c: 2.0 + 1.4 * abs(s), fh=lambda s, c: (-2.0 + 4.0 * c, 13.0),
                    bh=lambda s, c: (4.0 - 4.0 * c, 11.0), club=lambda s, c: (150.0 + 8.0 * c, 26.0), hair=lambda s, c: 2.0)
    r["windup"] = [
        dk_pose(lean=0.0, drop=0.6, ff=(6.0, 0.0), bf=(-7.0, 0.0), fh=(5.0, -2.0), bh=(-4.0, 8.0), club=(-40.0, 26.0)),
        dk_pose(lean=-8.0, drop=1.6, ff=(7.0, 0.0), bf=(-8.0, 0.0), fh=(1.0, -9.0), bh=(-1.0, -7.0), club=(-138.0, 26.0)),
        dk_pose(lean=-14.0, drop=2.6, ff=(7.6, 0.0), bf=(-9.0, 0.0), fh=(1.0, -12.6), bh=(-2.0, -11.0), club=(-150.0, 26.0),
                hair=-2.0),
        dk_pose(lean=-14.0, drop=2.6, ff=(7.6, 0.0), bf=(-9.0, 0.0), fh=(1.0, -13.0), bh=(-2.0, -11.4), club=(-153.0, 26.0),
                hair=-2.0, glint=True),
    ]
    r["attack"] = [
        dk_pose(lean=8.0, drop=1.0, ff=(9.0, 0.0), bf=(-8.0, 0.0), fh=(9.0, -8.0), bh=(5.0, -5.0), club=(-30.0, 26.0)),
        dk_pose(lean=22.0, drop=4.0, ff=(10.0, 0.0), bf=(-8.0, 0.0), fh=(15.0, 0.0), bh=(11.0, 2.0), club=(18.0, 26.0)),
        dk_pose(lean=30.0, drop=6.0, ff=(10.4, 0.0), bf=(-8.0, 0.0), fh=(15.0, 8.0), bh=(12.0, 8.0), club=(48.0, 26.0),
                sparks=((36.0, 0.0), (40.0, 2.0), (33.0, 3.0), (43.0, 0.0), (38.0, 5.0))),
        dk_pose(lean=28.0, drop=5.4, ff=(10.0, 0.0), bf=(-8.0, 0.0), fh=(14.0, 9.0), bh=(11.0, 9.0), club=(52.0, 26.0)),
        dk_pose(lean=16.0, drop=3.0, ff=(8.0, 0.0), bf=(-7.0, 0.0), fh=(9.0, 10.0), bh=(4.0, 11.0), club=(64.0, 26.0)),
    ]
    r["stagger"] = [
        dk_pose(lean=-16.0 - 3.0 * math.sin(cycle(i, 4)), drop=1.4, x=-1.0 * math.sin(cycle(i, 4)),
                ff=(6.0, 2.0 if i == 0 else 0.0), bf=(-8.0, 0.0), fh=(6.0, -6.0), bh=(-8.0, 2.0),
                club=(-18.0 + 10.0 * math.sin(cycle(i, 4)), 26.0), tilt=-8.0, hair=-1.0) for i in range(4)
    ]
    r["hurt"] = [
        dk_pose(lean=-14.0, drop=1.4, x=-1.4, ff=(6.0, 1.4), bf=(-7.0, 0.0), fh=(4.0, 8.0), bh=(-7.0, 9.0), club=(130.0, 26.0)),
        dk_pose(lean=-8.0, drop=1.6, x=-1.4, ff=(6.0, 0.0), bf=(-7.0, 0.0), fh=(4.0, 11.0), bh=(-5.0, 12.0), club=(100.0, 26.0)),
    ]
    r["die"] = [
        dk_pose(lean=-18.0, drop=2.0, ff=(6.0, 1.4), bf=(-7.0, 0.0), fh=(6.0, 0.0), bh=(-9.0, 5.0), club=(-20.0, 26.0)),
        dk_pose(lean=-30.0, drop=8.0, ff=(9.0, 3.0), bf=(-7.0, 0.0), fh=(9.0, -8.0), bh=(-12.0, -2.0), club=(0.0, 26.0)),
        dk_pose(lean=-46.0, drop=14.0, ff=(12.0, 6.0), bf=(-6.0, 0.0), fh=(11.0, -10.0), bh=(-13.0, -5.0), club=None),
        dk_pose(lying=1),
        dk_pose(lying=2),
    ]
    return [[draw_dokkaebi(q) for q in r[name]] for name in ROWS]


# ================================================================ 창귀: 범에게 물려 죽은 넋. 풀어헤친 머리, 너덜한 수의, 연기처럼 흩어지는 아랫몸

WW, WH, WCX = 64, 48, 32.0

WR_ROBE = Mat(92, rim=112, shade=62, inner=180, group="robe")
WR_ROBE_BACK = Mat(40, rim=40, shade=40, inner=None, group="back")
WR_HAND = Mat(96, rim=112, shade=70, inner=170)
WR_HAND_BACK = Mat(40, rim=40, shade=40, inner=None, group="back")
WR_HAIR = Mat(10, rim=22, shade=8, inner=None, group="hair")
WR_FACE = Mat(84, rim=84, shade=84, inner=None, group="face")


def wr_pose(**kw):
    q = dict(x=0.0, y=0.0, lean=0.0, fh=(8.0, 2.0), bh=(-1.0, 7.0), sway=0.0, tail=1.0, mouth=0.0,
             hair=0.0, wave=0.0, claws=0.0, body=1.0, glint=False, wisps=())
    q.update(kw)
    return q


def tail_outline(root, tip, width, sway, wave, rags):
    """아랫몸 꼬리: 뿌리에서 끝으로 가늘어지며 물결친다. rags 만큼 옆으로 너덜한 자락이 삐죽 나온다."""
    def center(t):
        return (root[0] + (tip[0] - root[0]) * t + sway * math.sin(wave + t * 3.4) * t,
                root[1] + (tip[1] - root[1]) * t)
    left, right = [], []
    n = 10
    for i in range(n + 1):
        t = i / n
        c = center(t)
        c2 = center(min(1.0, t + 0.06))
        if t >= 1.0:
            c2 = add(c, (c[0] - center(0.94)[0], c[1] - center(0.94)[1]))
        d = (c2[0] - c[0], c2[1] - c[1])
        ln = math.hypot(*d) or 1.0
        nrm = (-d[1] / ln, d[0] / ln)
        w = width * (1.0 - t) ** 1.1 + 0.3
        jag = rags * (1.4 if i % 4 == 2 else 0.0)
        left.append(add(c, nrm, w + jag))
        right.append(add(c, nrm, -w - jag * 0.5))
    return left + right[::-1]


def draw_wraith(p):
    P = Puppet(WW, WH, light=1)
    C = (WCX + p["x"], 21.0 + p["y"])
    L = p["lean"]
    b = p["body"]          # 1 이면 온몸, 0 에 가까울수록 흩어져 사라진다

    def at(v):
        return add(C, rot((v[0] * b, v[1] * b), L))

    wv = p["wave"]
    hf = p["hair"]         # 머리채가 뒤로 날리는 정도
    head = at((3.0, -12.0))
    # 1. 뒷머리: 정수리에서 등 뒤로 허리까지 늘어진 머리채
    hair = P.part(WR_HAIR)
    ends = [at((-9.0 - 5.0 * hf + 1.4 * math.sin(wv + k), 4.0 + 3.4 * k - 3.0 * hf)) for k in (0.0, 1.0, 2.0)]
    P.poly(hair, [add(head, (-3.0, -5.0)), add(head, (2.4, -5.8)), add(head, (4.6, -3.0)), at((-2.0, -6.0)),
                  ends[2], at((-9.0 - 4.0 * hf, 6.0 - hf)), ends[1], at((-11.0 - 4.0 * hf, 3.0 - hf)), ends[0],
                  at((-10.0 - 2.0 * hf, -2.0)), add(head, (-5.4, 1.0))])
    for k in range(3):
        P.line([add(head, (-2.0 + k, -3.0)), at((-3.4 - 1.6 * hf + k, 0.0)), ends[k]], 70, clip=hair)
    # 2. 뒷팔: 앞으로 늘어뜨린 소매
    sh_b = at((-2.0, -6.0))
    hand_b = add(sh_b, p["bh"])
    elbow_b = ik(sh_b, hand_b, 6.6, 6.0, (0.2, 1.0))
    if b > 0.4:
        arm_b = P.part(WR_ROBE_BACK)
        P.capsule(arm_b, sh_b, elbow_b, 2.4, 2.4)
        P.capsule(arm_b, elbow_b, hand_b, 2.4, 2.8)
        hb = P.part(WR_HAND_BACK)
        P.ellipse(hb, hand_b[0] + 1.0, hand_b[1] + 1.6, 1.4, 1.8)
    # 3. 수의와 세 갈래로 흩어지는 아랫몸
    robe = P.part(WR_ROBE)
    if b > 0.2:
        P.poly(robe, [at((-5.0, -7.6)), at((1.0, -8.6)), at((6.0, -6.4)), at((7.4, -1.0)), at((6.6, 5.0)),
                      at((-6.6, 5.0)), at((-7.0, -2.0))])
        t = p["tail"]
        for root, tip, w in (((-0.6, 3.0), (-8.0 - 6.0 * t, 20.0 + 3.0 * t), 6.6),
                             ((3.6, 3.0), (2.0 - 3.0 * t, 14.0 + 2.0 * t), 3.0),
                             ((-4.6, 2.0), (-13.0 - 4.0 * t, 10.0 + 1.0 * t), 2.6)):
            P.poly(robe, tail_outline(at(root), at(tip), w * b, p["sway"] * (w / 6.6), wv + w, 1.0))
        # 옷깃: 왼섶이 위로 (수의)
        P.line([at((0.6, -8.4)), at((3.8, -3.0)), at((3.0, 4.0))], 180, clip=robe)
        P.line([at((-1.0, -8.0)), at((1.6, -4.0))], 140, clip=robe)
        P.line([at((-3.0, 1.0)), at((-5.0, 8.0)), at((-9.0, 13.0))], 130, clip=robe)
        P.line([at((2.0, 4.0)), at((0.4, 10.0))], 130, clip=robe)
    # 4. 얼굴: 늘어진 앞머리 틈으로 한쪽 눈과 벌린 입
    face = P.part(WR_FACE)
    P.ellipse(face, head[0], head[1], 4.0, 5.0)
    front = P.part(WR_HAIR)
    P.poly(front, [add(head, (-4.6, -4.4)), add(head, (2.6, -5.8)), add(head, (5.0, -3.4)), add(head, (1.0, -2.4)),
                   add(head, (0.0, 2.0)), at((-0.4 + 1.6 * hf, -3.0)), add(head, (-2.0, 4.0)), add(head, (-4.4, 2.0))])
    P.line([add(head, (-1.0, -3.0)), add(head, (-1.6, 3.0))], 70, clip=front)
    # 얼굴 앞으로 흘러내린 머리카락 두 가닥
    P.line([add(head, (2.0, -3.0)), add(head, (1.6, 1.0)), add(head, (2.0 - hf, 5.6))], 16)
    P.line([add(head, (4.0, -3.0)), add(head, (4.4, 0.0))], 16)
    P.dot(head[0] + 3.0, head[1] - 0.6, 255)
    P.dot(head[0] + 3.0, head[1] + 0.4, 150)
    if p["mouth"] > 0.0:
        mo = p["mouth"]
        m = add(head, (2.8, 2.2))
        h = 1.0 + 2.4 * mo
        P.line([add(m, (-1.0, 0.0)), add(m, (-1.0, h)), add(m, (1.2, h)), add(m, (1.2, 0.0))], 250)
        for yy in range(1, int(h)):
            P.dot(m[0], m[1] + yy, 4)
    # 5. 앞팔: 앞으로 내민 팔, 축 늘어진 손목과 긴 손톱, 아래로 처진 소매
    sh_f = at((4.4, -5.6))
    hand_f = add(sh_f, p["fh"])
    elbow_f = ik(sh_f, hand_f, 6.6, 6.0, (0.2, 1.0))
    if b > 0.4:
        arm = P.part(WR_ROBE)
        P.capsule(arm, sh_f, elbow_f, 2.4, 2.4)
        P.capsule(arm, elbow_f, hand_f, 2.4, 2.6)
        d = (hand_f[0] - elbow_f[0], hand_f[1] - elbow_f[1])
        ln = math.hypot(*d) or 1.0
        d = (d[0] / ln, d[1] / ln)
        P.poly(arm, [add(elbow_f, (0.0, 1.4)), add(hand_f, (0.0, 2.0)), add(add(hand_f, d, -1.6), (-0.4, 5.4 + 0.8 * math.sin(wv))),
                     add(add(elbow_f, d, 2.0), (0.0, 3.6))])
        hand = P.part(WR_HAND)
        wrist = add(hand_f, d, 1.4)
        droop = 1.0 - p["claws"]          # 늘어진 손목이 할퀼 때는 앞으로 펴진다
        palm = add(wrist, (d[0] * (1.0 + p["claws"]) + 0.6 * droop, 1.6 * droop + d[1]))
        P.capsule(hand, wrist, palm, 1.4, 1.2)
        claw = 2.8 + 2.4 * p["claws"]
        base_a = math.degrees(math.atan2(palm[1] - wrist[1], palm[0] - wrist[0]))
        for k in (-1.0, 0.0, 1.0):
            st = add(palm, (0.4 * k, 0.3 * k))
            P.line([st, add(st, from_angle(base_a + 14.0 * k + 30.0 * droop, claw))], 235)
        if p["glint"]:
            glint(P, add(palm, from_angle(base_a, claw + 1.0)))
    for wx, wy in p["wisps"]:
        P.dot(C[0] + wx, C[1] + wy, 200)
        P.dot(C[0] + wx - 1, C[1] + wy + 1, 110)
    return P.render()


def wraith_frames():
    r = {}
    r["idle"] = [wr_pose(y=1.2 * math.sin(cycle(i, 6)), sway=1.4, wave=cycle(i, 6), hair=0.2 * math.sin(cycle(i, 6)),
                         fh=(7.0, 5.0 + 0.6 * math.sin(cycle(i, 6)))) for i in range(6)]
    r["walk"] = [wr_pose(y=1.0 * math.sin(cycle(i, 8)), lean=8.0, sway=2.0, wave=cycle(i, 8), hair=0.6,
                         fh=(8.0, 4.0 + 0.6 * math.sin(cycle(i, 8))), bh=(-1.0, 6.0)) for i in range(8)]
    r["run"] = [wr_pose(y=0.6 * math.sin(cycle(i, 8)), lean=30.0, tail=1.6, sway=2.6, wave=cycle(i, 8) * 2, hair=1.4,
                        fh=(9.0, 0.0), bh=(4.0, 2.0)) for i in range(8)]
    r["windup"] = [
        wr_pose(lean=-6.0, y=-0.6, fh=(4.0, -2.0), bh=(-4.0, 2.0), mouth=0.4, sway=1.0, hair=-0.2),
        wr_pose(lean=-12.0, y=-1.6, fh=(2.0, -8.0), bh=(-6.0, -4.0), mouth=0.8, sway=1.6, hair=-0.4, claws=0.6),
        wr_pose(lean=-16.0, y=-2.4, fh=(1.0, -10.0), bh=(-6.0, -7.0), mouth=1.0, sway=2.0, hair=-0.6, claws=1.0),
        wr_pose(lean=-16.0, y=-2.6, fh=(1.0, -10.4), bh=(-6.0, -7.4), mouth=1.0, sway=2.0, hair=-0.6, claws=1.0, glint=True),
    ]
    r["attack"] = [
        wr_pose(lean=20.0, y=0.0, fh=(9.0, -2.0), bh=(6.0, -2.0), mouth=1.0, tail=1.4, hair=1.0, claws=1.0, sway=2.0),
        wr_pose(lean=40.0, y=2.0, fh=(10.0, 3.0), bh=(8.0, 2.0), mouth=0.8, tail=1.8, hair=1.6, claws=1.0, sway=2.4),
        wr_pose(lean=46.0, y=3.0, fh=(9.0, 6.0), bh=(8.0, 5.0), mouth=0.6, tail=1.8, hair=1.8, claws=0.8, sway=2.4),
        wr_pose(lean=30.0, y=2.0, fh=(7.0, 7.0), bh=(4.0, 7.0), mouth=0.3, tail=1.4, hair=1.2, claws=0.4, sway=2.0),
        wr_pose(lean=12.0, y=1.0, fh=(7.0, 6.0), bh=(-1.0, 7.0), tail=1.0, hair=0.6, sway=1.6),
    ]
    r["stagger"] = [
        wr_pose(lean=-20.0 - 4.0 * math.sin(cycle(i, 4)), x=-1.0 * math.sin(cycle(i, 4)), y=1.0, fh=(3.0, 8.0), bh=(-4.0, 8.0),
                sway=2.4, wave=cycle(i, 4), hair=-0.8, mouth=0.3) for i in range(4)
    ]
    r["hurt"] = [
        wr_pose(lean=-22.0, x=-1.4, fh=(2.0, 3.0), bh=(-6.0, 4.0), sway=2.4, hair=-1.0, mouth=0.8),
        wr_pose(lean=-12.0, x=-1.4, fh=(4.0, 5.0), bh=(-4.0, 6.0), sway=2.0, hair=-0.6, mouth=0.4),
    ]
    r["die"] = [
        wr_pose(lean=-24.0, y=-1.0, fh=(1.0, -9.0), bh=(-6.0, -7.0), mouth=1.0, hair=-1.0, sway=2.6, claws=1.0),
        wr_pose(lean=-30.0, y=-2.0, fh=(0.0, -10.0), bh=(-6.0, -8.0), mouth=1.0, hair=-1.2, sway=3.0, body=0.86, tail=0.6,
                wisps=((-12.0, 10.0), (8.0, 14.0), (-4.0, 18.0))),
        wr_pose(lean=-34.0, y=0.0, mouth=0.6, hair=-1.4, sway=3.0, body=0.6, tail=0.2,
                wisps=((-14.0, 4.0), (10.0, 8.0), (-6.0, 14.0), (4.0, 18.0), (-10.0, 16.0))),
        wr_pose(lean=-30.0, y=6.0, hair=-1.4, body=0.36, tail=0.0,
                wisps=((-16.0, 0.0), (12.0, 2.0), (-8.0, 8.0), (6.0, 12.0), (-2.0, 20.0), (14.0, 18.0))),
        wr_pose(lean=-20.0, y=14.0, hair=-1.0, body=0.16, tail=0.0,
                wisps=((-18.0, -6.0), (14.0, -4.0), (-10.0, 6.0), (8.0, 10.0), (0.0, 18.0))),
    ]
    return [[draw_wraith(q) for q in r[name]] for name in ROWS]


# ================================================================ 여우불: 세 꼬리 여우. 꼬리 끝마다 도깨비불이 붙어 있다

FX_FUR = Mat(44, rim=70, shade=28, inner=160)
FX_FUR_BACK = Mat(22, rim=22, shade=22, inner=None, group="back")
FX_BODY = Mat(44, rim=70, shade=28, inner=None, group="body")
FX_PALE = Mat(96, rim=112, shade=74, inner=None, group="body")
FX_TAIL = Mat(36, rim=60, shade=24, inner=170)
FX_TIP = Mat(104, rim=120, shade=84, inner=None)
FX_HEAD = Mat(44, rim=70, shade=28, inner=None, group="head")
FX_HEAD_PALE = Mat(100, rim=112, shade=80, inner=None, group="head")


def fx_pose(**kw):
    q = dict(x=0.0, drop=0.0, pitch=0.0, head=(0.0, 0.0), htilt=0.0, mouth=0.0,
             fn=(2.0, 0.0), ff=(-1.0, 0.0), rn=(1.0, 0.0), rf=(-2.0, 0.0),
             spread=1.0, sway=0.0, wave=0.0, droop=0.0, stream=0.0, fire=0.0, tipfire=1.0,
             ears=0.0, glint=False, lying=0, sparks=())
    q.update(kw)
    return q


def fox_fire(P, at, size, flick):
    """도깨비불: 위로 가늘어지는 불꽃 몇 점."""
    x, y = at
    P.dot(x, y, 255)
    P.dot(x + 1, y, 210)
    P.dot(x, y - 1, 230)
    if size > 0.5:
        P.dot(x + (1 if flick > 0 else -1), y - 2, 190)
        P.dot(x - 1, y + 1, 150)
        P.dot(x + 1, y + 1, 150)
    if size > 1.0:
        P.dot(x, y - 3, 140)
        P.dot(x + 2, y - 1, 120)
        P.dot(x - 1, y - 1, 200)


def draw_fox(p):
    P = Puppet(WW, WH, light=1)
    if p["lying"]:
        return fox_lying(P, p["lying"])
    B = (WCX + p["x"], 37.0 + p["drop"])
    pitch = p["pitch"]

    def at(v):
        return add(B, rot(v, pitch))

    wv = p["wave"]
    sh = at((7.0, 0.0))          # 어깨 (앞다리 뿌리)
    hip = at((-7.0, 0.0))        # 엉덩이 (뒷다리 뿌리)
    ground = WH - 1.2

    def leg(root, foot, mat, front):
        paw = (root[0] + foot[0], ground - foot[1])
        joint = ik(root, paw, 5.6, 5.6, (-1.0, 0.2) if front else (1.0, 0.0))
        lab = P.part(mat)
        P.capsule(lab, root, joint, 1.9 if front else 2.6, 1.3)
        P.capsule(lab, joint, paw, 1.2, 1.0)
        P.ellipse(lab, paw[0] + 0.8, paw[1] - 0.2, 1.4, 0.9)
        return lab

    # 1. 저쪽 다리
    leg(at((-6.0, 1.0)), p["rf"], FX_FUR_BACK, False)
    leg(at((6.0, 1.0)), p["ff"], FX_FUR_BACK, True)
    # 2. 세 꼬리: 엉덩이에서 위로 휘어 오르고 끝이 희다
    root = at((-9.0, -1.6))
    tips = []
    for k, (base, ln) in enumerate(((-150.0, 15.0), (-122.0, 13.0), (-174.0, 13.0))):
        a = base + (base + 150.0) * (p["spread"] - 1.0) - p["droop"] * (60.0 + 10.0 * k) - p["stream"] * (base + 180.0) * 0.9
        a += p["sway"] * math.sin(wv + k * 1.7) * 6.0
        mid = add(root, from_angle(a + 25.0, ln * 0.55))
        tip = add(mid, from_angle(a - 20.0 - 10.0 * (1.0 - p["droop"]), ln * 0.55))
        lab = P.part(FX_TAIL)
        pts = []
        for t in (0.0, 0.25, 0.5, 0.75, 1.0):
            c = (root[0] * (1 - t) ** 2 + 2 * mid[0] * t * (1 - t) + tip[0] * t * t,
                 root[1] * (1 - t) ** 2 + 2 * mid[1] * t * (1 - t) + tip[1] * t * t)
            pts.append(c)
        for (c0, c1), t in zip(zip(pts, pts[1:]), (0.0, 0.25, 0.5, 0.75)):
            P.capsule(lab, c0, c1, 2.0 + 1.6 * math.sin(math.pi * (t + 0.15)), 2.0 + 1.6 * math.sin(math.pi * (t + 0.4)))
        P.line([pts[1], pts[2], pts[3]], 120, clip=lab)
        tp = P.part(FX_TIP)
        d = (tip[0] - pts[3][0], tip[1] - pts[3][1])
        ln2 = math.hypot(*d) or 1.0
        P.ellipse(tp, tip[0] - d[0] / ln2 * 0.6, tip[1] - d[1] / ln2 * 0.6, 2.2, 2.2)
        tips.append(add(tip, (d[0] / ln2 * 2.6, d[1] / ln2 * 2.6)))
    # 3. 몸통, 가슴 털
    body = P.part(FX_BODY)
    P.poly(body, [at((8.0, -3.6)), at((0.0, -4.4)), at((-8.0, -3.8)), at((-10.4, -1.0)), at((-9.0, 2.2)),
                  at((-5.0, 3.4)), at((4.0, 3.0)), at((8.6, 2.6)), at((10.6, -0.6))])
    P.line([at((-4.0, -2.0)), at((2.0, -2.6))], 120, clip=body)
    hx, hy = p["head"]
    hc = at((13.0 + hx, -8.0 + hy))
    pale = P.part(FX_PALE)
    P.poly(pale, [at((7.0, -2.0)), add(hc, (-1.0, 2.0)), add(hc, (2.0, 3.6)), at((11.6, 1.0)), at((9.0, 3.4)), at((6.0, 2.6))])
    P.poly(body, [at((5.0, -3.8)), add(hc, (-3.0, -1.0)), add(hc, (-1.6, 2.4)), at((8.0, -0.4))])
    # 4. 머리: 뾰족한 귀, 긴 주둥이, 가는 눈
    ht = p["htilt"]

    def hp(v):
        return add(hc, rot(v, ht))

    head = P.part(FX_HEAD)
    P.ellipse(head, hc[0], hc[1], 3.6, 3.2)
    fl = p["ears"]       # 귀를 뒤로 눕힌 정도
    P.poly(head, [hp((-3.0, -1.6)), hp((-3.6 - 2.0 * fl, -6.4 + 3.0 * fl)), hp((-1.0, -2.8))])
    P.poly(head, [hp((-0.8, -2.6)), hp((0.2 - 3.0 * fl, -7.4 + 4.0 * fl)), hp((1.8, -2.0))])
    P.poly(head, [hp((0.6, -2.4)), hp((8.4, -0.4)), hp((8.2, 0.8)), hp((1.6, 1.4))])
    mo = p["mouth"]
    jaw = P.part(FX_HEAD_PALE)
    P.poly(jaw, [hp((0.6, 1.0)), hp((7.4, 1.2 + 1.6 * mo)), hp((6.6, 2.2 + 2.6 * mo)), hp((0.0, 3.0))])
    P.line([hp((1.0, -0.4)), hp((2.4, -0.9))], 250)
    P.dot(*hp((8.2, -0.2)), 255)
    if mo > 0.3:
        P.line([hp((3.0, 1.4)), hp((7.0, 1.2 + 0.8 * mo))], 8)
    # 5. 이쪽 다리
    leg(hip, p["rn"], FX_FUR, False)
    leg(sh, p["fn"], FX_FUR, True)
    # 6. 도깨비불: 꼬리 끝과 입
    for k, tp_ in enumerate(tips):
        if p["tipfire"] > 0.0:
            fox_fire(P, tp_, p["tipfire"], math.sin(wv * 2.0 + k))
    if p["fire"] > 0.0:
        fox_fire(P, hp((10.0, 1.0 + mo)), p["fire"] * 1.6, math.sin(wv))
    if p["glint"]:
        glint(P, hp((10.4, 0.6 + mo)))
    for sx, sy in p["sparks"]:
        P.dot(B[0] + sx, B[1] + sy, 230)
    return P.render()


def fox_lying(P, k):
    """옆으로 쓰러진 여우. 꼬리불이 꺼져 간다."""
    X = WCX
    for a in (190.0, 205.0, 172.0):
        lab = P.part(FX_TAIL)
        P.capsule(lab, (X - 9.0, 44.0), add((X - 9.0, 44.0), from_angle(a, 12.0)), 2.6, 1.6)
    body = P.part(FX_BODY)
    P.ellipse(body, X, 43.8, 10.0, 3.6)
    legs = P.part(FX_FUR)
    P.capsule(legs, (X + 4.0, 45.0), (X + 10.0, 46.6), 1.4, 1.0)
    P.capsule(legs, (X - 5.0, 45.0), (X + 1.0, 46.8), 1.6, 1.0)
    head = P.part(FX_HEAD)
    P.ellipse(head, X + 12.0, 44.6, 3.2, 2.6)
    P.poly(head, [(X + 13.0, 43.6), (X + 19.4, 45.0), (X + 13.0, 46.4)])
    P.poly(head, [(X + 10.0, 42.6), (X + 8.0, 39.6), (X + 12.0, 42.0)])
    if k == 1:
        for tx in (-20.0, -22.0, -19.0):
            P.dot(X + tx, 41.0, 180)
    return P.render()


def fox_frames():
    r = {}
    r["idle"] = [fx_pose(drop=0.3 * math.sin(cycle(i, 6)), head=(0.0, 0.4 * math.sin(cycle(i, 6))), sway=1.0,
                         wave=cycle(i, 6)) for i in range(6)]
    walk = []
    for i in range(8):
        s_, c_ = math.sin(cycle(i, 8)), math.cos(cycle(i, 8))
        walk.append(fx_pose(drop=0.4 * abs(s_), fn=(2.0 + 3.0 * s_, max(0.0, 1.6 * c_)), rf=(-2.0 + 3.0 * s_, max(0.0, 1.6 * c_)),
                            ff=(-1.0 - 3.0 * s_, max(0.0, -1.6 * c_)), rn=(1.0 - 3.0 * s_, max(0.0, -1.6 * c_)),
                            head=(0.6, 0.6), sway=1.4, wave=cycle(i, 8), spread=0.9))
    r["walk"] = walk
    run = []
    for i in range(8):
        s_, c_ = math.sin(cycle(i, 8)), math.cos(cycle(i, 8))
        run.append(fx_pose(drop=-1.0 + 1.6 * abs(c_), pitch=4.0 * s_, x=0.0,
                           fn=(5.0 + 4.0 * c_, max(0.0, 3.0 * s_)), ff=(3.0 + 4.0 * c_, max(0.0, 3.0 * s_ - 1.0)),
                           rn=(-4.0 - 4.0 * c_, max(0.0, -3.0 * s_)), rf=(-6.0 - 4.0 * c_, max(0.0, -3.0 * s_ - 1.0)),
                           head=(2.0, 3.0), htilt=10.0, stream=1.0, sway=2.0, wave=cycle(i, 8) * 2, ears=0.6))
    r["run"] = run
    r["windup"] = [
        fx_pose(drop=1.2, pitch=6.0, head=(1.0, 3.0), htilt=8.0, mouth=0.2, fire=0.3, spread=1.2, sway=1.0, ears=0.3),
        fx_pose(drop=2.2, pitch=10.0, head=(1.4, 4.4), htilt=10.0, mouth=0.5, fire=0.6, spread=1.4, sway=1.4, ears=0.5, wave=1.0),
        fx_pose(drop=2.8, pitch=12.0, head=(1.6, 5.0), htilt=8.0, mouth=0.8, fire=0.9, spread=1.5, sway=1.6, ears=0.6, wave=2.0),
        fx_pose(drop=2.8, pitch=12.0, head=(1.6, 5.0), htilt=6.0, mouth=0.9, fire=1.0, spread=1.5, sway=1.6, ears=0.6, wave=3.0,
                glint=True),
    ]
    r["attack"] = [
        fx_pose(drop=-0.6, pitch=-8.0, head=(3.0, -1.0), htilt=-16.0, mouth=1.0, fire=1.0, spread=1.3, ears=0.2, fn=(6.0, 0.0)),
        fx_pose(drop=-0.4, pitch=-6.0, head=(3.0, -0.6), htilt=-12.0, mouth=1.0, fire=0.0, spread=1.2, ears=0.1, fn=(6.0, 0.0),
                sparks=((24.0, -9.0), (27.0, -11.0), (26.0, -6.0))),
        fx_pose(drop=0.0, pitch=-2.0, head=(1.6, 0.0), htilt=-6.0, mouth=0.6, spread=1.1, fn=(4.0, 0.0)),
        fx_pose(drop=0.4, pitch=0.0, head=(0.6, 0.4), mouth=0.3, spread=1.0, fn=(3.0, 0.0)),
        fx_pose(drop=0.2, head=(0.0, 0.2), mouth=0.0, spread=1.0),
    ]
    r["stagger"] = [
        fx_pose(drop=2.0, pitch=-4.0 + 3.0 * math.sin(cycle(i, 4)), x=-0.8 * math.sin(cycle(i, 4)), head=(-1.0, 5.0),
                htilt=20.0 + 6.0 * math.sin(cycle(i, 4)), droop=0.6, ears=1.0, tipfire=0.4, wave=cycle(i, 4)) for i in range(4)
    ]
    r["hurt"] = [
        fx_pose(drop=1.0, pitch=-10.0, x=-1.4, head=(-2.0, 1.0), htilt=-14.0, mouth=0.6, ears=1.0, droop=0.3),
        fx_pose(drop=0.6, pitch=-5.0, x=-1.0, head=(-1.0, 1.0), htilt=-6.0, mouth=0.2, ears=0.8, droop=0.2),
    ]
    r["die"] = [
        fx_pose(drop=1.6, pitch=-12.0, head=(-2.0, 0.0), htilt=-24.0, mouth=1.0, ears=1.0, droop=0.4, tipfire=0.8),
        fx_pose(drop=4.0, pitch=8.0, head=(0.0, 6.0), htilt=30.0, mouth=0.4, ears=1.0, droop=0.8, tipfire=0.4,
                fn=(4.0, 0.0), ff=(2.0, 0.0), rn=(-2.0, 0.0), rf=(-4.0, 0.0)),
        fx_pose(drop=6.0, pitch=4.0, head=(1.0, 8.0), htilt=40.0, ears=1.0, droop=1.0, tipfire=0.0,
                fn=(6.0, 0.0), ff=(4.0, 0.0), rn=(-4.0, 0.0), rf=(-6.0, 0.0)),
        fx_pose(lying=1),
        fx_pose(lying=2),
    ]
    return [[draw_fox(q) for q in r[name]] for name in ROWS]


# ================================================================ 왕거미: 사람 머리만 한 몸통, 여덟 다리, 갈고리 엄니. 천장에 줄을 걸고 매달린다

SP_LEG = Mat(30, rim=54, shade=20, inner=150)
SP_LEG_BACK = Mat(16, rim=16, shade=16, inner=None, group="back")
SP_ABDOMEN = Mat(34, rim=62, shade=20, inner=170)
SP_HEAD = Mat(40, rim=66, shade=26, inner=170)
SP_FANG = Mat(110, rim=130, shade=80, inner=None)

SP_ROWS = ROWS + ["hang"]


def sp_pose(**kw):
    q = dict(x=0.0, drop=0.0, pitch=0.0, step=0.0, lift=1.0, reach=0.0, fangs=0.0, curl=0.0, hang=False,
             legs_up=0.0, glint=False, lying=0, sparks=(), splay=1.0)
    q.update(kw)
    return q


def draw_spider(p):
    P = Puppet(WW, WH, light=1)
    if p["lying"]:
        return spider_lying(P, p["lying"])
    if p["hang"]:
        return spider_hanging(P, p)
    B = (WCX + p["x"], 38.0 + p["drop"])
    pitch = p["pitch"]

    def at(v):
        return add(B, rot(v, pitch))

    ground = WH - 1.0
    st = p["step"]
    # 다리 뿌리는 머리가슴 둘레, 발끝은 몸 앞뒤로 넓게 벌린다. (뿌리 x, 발끝 x, 들림 위상)
    roots = [(4.2, 21.0, 0.0), (2.8, 12.0, 1.0), (1.4, -9.0, 0.0), (0.0, -19.0, 1.0)]

    def leg(k, side, mat):
        rx, fx, ph = roots[k]
        root = at((rx, -1.6))
        phase = st + ph * math.pi + (0.5 * math.pi if side < 0 else 0.0)
        lift = max(0.0, math.sin(phase)) * 3.0 * p["lift"]
        fx = fx * p["splay"] + (-2.0 if side < 0 else 0.0) * (1.0 if fx > 0 else -1.0)
        foot = (B[0] + fx + 2.6 * math.cos(phase) * p["lift"] + p["reach"] * (6.0 if k < 2 else 2.0),
                ground - lift)
        if k < 2 and p["legs_up"] > 0.0:
            up = p["legs_up"]
            foot = (foot[0] - 4.0 * up, foot[1] - up * (16.0 - 4.0 * k))
        # 무릎은 몸보다 높이 솟는다
        knee = (root[0] + (foot[0] - root[0]) * 0.4, B[1] - 12.0 + 1.2 * k + p["curl"] * 6.0 - (2.0 if side < 0 else 0.0))
        lab = P.part(mat)
        P.capsule(lab, root, knee, 1.4, 1.1)
        P.capsule(lab, knee, foot, 1.0, 0.5)
        return lab

    # 1. 저쪽 다리
    for k in range(4):
        leg(k, -1, SP_LEG_BACK)
    # 2. 배: 뒤로 불룩, 등에 무늬
    ab = P.part(SP_ABDOMEN)
    ac = at((-8.0, -3.6))
    P.ellipse(ab, ac[0], ac[1], 8.4, 6.8)
    P.line([at((-14.0, -5.0)), at((-8.0, -8.6)), at((-2.6, -6.0))], 150, clip=ab)
    P.line([at((-13.0, -2.0)), at((-8.0, -4.6)), at((-3.6, -2.6))], 120, clip=ab)
    P.line([at((-8.0, -9.0)), at((-8.0, 1.0))], 100, clip=ab)
    P.dot(*at((-9.0, -6.6)), 200)
    P.dot(*at((-6.6, -6.6)), 200)
    # 3. 머리가슴과 눈 여럿
    hd = P.part(SP_HEAD)
    hc = at((3.0, -2.6))
    P.ellipse(hd, hc[0], hc[1], 5.4, 4.2)
    for ex, ey, v in ((3.0, -2.2, 255), (1.6, -2.8, 220), (4.0, -1.0, 200), (2.2, -1.2, 170)):
        P.dot(hc[0] + ex, hc[1] + ey, v)
    # 4. 갈고리 엄니
    fg = P.part(SP_FANG)
    fo = p["fangs"]
    for k in (0.0, 1.0):
        base = add(hc, (4.6 - k * 0.8, 1.0 + k * 0.6))
        P.poly(fg, [add(base, (-0.8, -0.6)), add(base, (1.4 + 1.6 * fo, 1.0 - 1.0 * fo)), add(base, (0.6 + 2.0 * fo, 3.4 - 0.6 * fo)),
                    add(base, (-0.4, 1.0))])
    # 5. 이쪽 다리
    for k in range(4):
        leg(k, 1, SP_LEG)
    if p["glint"]:
        glint(P, add(hc, (7.4, 3.0)))
    for sx, sy in p["sparks"]:
        P.dot(B[0] + sx, B[1] + sy, 230)
    return P.render()


def spider_hanging(P, p):
    """줄에 거꾸로 매달린 모습: 배가 위, 머리가 아래, 다리는 오므려 몸을 감싼다. 줄은 게임에서 따로 긋는다."""
    X = WCX + p["x"]
    top = 16.0 + p["drop"]     # 줄은 그림 위 y=17 쯤에 붙는다 (scripts/enemy/spider.gd 의 SILK_TOP)
    ab = P.part(SP_ABDOMEN)
    P.ellipse(ab, X, top + 8.0, 6.4, 7.6)
    P.line([(X - 4.0, top + 4.0), (X, top + 2.0), (X + 4.0, top + 4.0)], 150, clip=ab)
    P.line([(X, top + 2.0), (X, top + 14.0)], 110, clip=ab)
    hd = P.part(SP_HEAD)
    P.ellipse(hd, X, top + 18.0, 4.6, 4.0)
    sw = p["step"]
    for side in (-1, 1):
        for k in range(4):
            root = (X + side * 2.4, top + 16.0 + k * 0.8)
            ang = 90.0 - side * (40.0 + 34.0 * k) + 8.0 * math.sin(sw + k) + side * p["curl"] * 25.0
            knee = add(root, from_angle(ang, 7.4))
            tip = add(knee, from_angle(ang + side * 70.0 + side * p["curl"] * 30.0, 8.0))
            lab = P.part(SP_LEG if side > 0 else SP_LEG_BACK)
            P.capsule(lab, root, knee, 1.3, 1.0)
            P.capsule(lab, knee, tip, 1.0, 0.5)
    fg = P.part(SP_FANG)
    for side in (-1, 1):
        b = (X + side * 1.2, top + 21.4)
        P.poly(fg, [add(b, (-0.6, 0.0)), add(b, (0.6, 0.0)), add(b, (side * 0.8, 3.0))])
    for ex in (-1.6, -0.4, 0.8, 2.0):
        P.dot(X + ex, top + 19.6, 230)
    return P.render()


def spider_lying(P, k):
    """뒤집혀 다리를 오므린 왕거미."""
    X = WCX
    ab = P.part(SP_ABDOMEN)
    P.ellipse(ab, X - 6.0, 42.0, 8.0, 5.6)
    hd = P.part(SP_HEAD)
    P.ellipse(hd, X + 5.0, 43.0, 4.6, 3.6)
    for j in range(4):
        base = (X - 2.0 + j * 2.4, 38.6)
        lab = P.part(SP_LEG)
        knee = (base[0] + (j - 1.5) * 2.4, 32.0 + k * 2.0)
        P.capsule(lab, base, knee, 1.2, 1.0)
        P.capsule(lab, knee, (knee[0] + (j - 1.5) * 1.2 - 1.0, knee[1] + 3.6 + k), 1.0, 0.6)
    return P.render()


def spider_frames():
    r = {}
    r["idle"] = [sp_pose(drop=0.4 * math.sin(cycle(i, 6)), step=0.3 * math.sin(cycle(i, 6)), lift=0.2) for i in range(6)]
    r["walk"] = [sp_pose(step=cycle(i, 8), lift=1.0, drop=0.3 * math.sin(cycle(i, 8) * 2)) for i in range(8)]
    r["run"] = [sp_pose(step=cycle(i, 8), lift=1.4, drop=-0.6 + 0.4 * math.sin(cycle(i, 8) * 2), pitch=4.0, splay=1.15)
                for i in range(8)]
    r["windup"] = [
        sp_pose(drop=-1.0, pitch=-8.0, legs_up=0.3, fangs=0.3, lift=0.0),
        sp_pose(drop=-2.0, pitch=-14.0, legs_up=0.7, fangs=0.7, lift=0.0),
        sp_pose(drop=-2.6, pitch=-18.0, legs_up=1.0, fangs=1.0, lift=0.0),
        sp_pose(drop=-2.6, pitch=-18.0, legs_up=1.0, fangs=1.0, lift=0.0, glint=True),
    ]
    r["attack"] = [
        sp_pose(x=4.0, drop=-1.0, pitch=10.0, reach=1.0, fangs=1.0, lift=0.0),
        sp_pose(x=7.0, drop=0.6, pitch=16.0, reach=1.2, fangs=0.2, lift=0.0, sparks=((16.0, 0.0), (18.0, -2.0), (15.0, 2.0))),
        sp_pose(x=6.0, drop=0.6, pitch=12.0, reach=0.8, fangs=0.0, lift=0.0),
        sp_pose(x=3.0, drop=0.2, pitch=4.0, reach=0.3, fangs=0.0, lift=0.0),
        sp_pose(x=0.0, drop=0.0, pitch=0.0, fangs=0.0, lift=0.0),
    ]
    r["stagger"] = [
        sp_pose(drop=1.6, pitch=-6.0 + 4.0 * math.sin(cycle(i, 4)), x=-0.8 * math.sin(cycle(i, 4)), curl=0.4,
                step=cycle(i, 4), lift=0.6) for i in range(4)
    ]
    r["hurt"] = [
        sp_pose(drop=1.2, pitch=-12.0, x=-1.6, curl=0.6, lift=0.0, fangs=0.8),
        sp_pose(drop=0.6, pitch=-6.0, x=-1.0, curl=0.3, lift=0.0, fangs=0.4),
    ]
    r["die"] = [
        sp_pose(drop=1.0, pitch=-16.0, curl=0.6, fangs=1.0, lift=0.0),
        sp_pose(drop=3.0, pitch=-8.0, curl=1.0, fangs=0.6, lift=0.0, splay=0.8),
        sp_pose(drop=5.0, pitch=0.0, curl=1.4, fangs=0.0, lift=0.0, splay=0.6),
        sp_pose(lying=1),
        sp_pose(lying=2),
    ]
    r["hang"] = [sp_pose(hang=True, step=cycle(i, 4), drop=0.4 * math.sin(cycle(i, 4)), curl=0.2) for i in range(4)]
    return [[draw_spider(q) for q in r[name]] for name in SP_ROWS]


# ================================================================ 땅귀: 땅속을 다니는 눈 없는 요괴. 별 모양 코, 삽 같은 앞발, 등에 흙덩이

BR_SKIN = Mat(58, rim=82, shade=38, inner=150)
BR_SKIN_BACK = Mat(26, rim=26, shade=26, inner=None, group="back")
BR_BODY = Mat(58, rim=82, shade=38, inner=None, group="body")
BR_HEAD = Mat(62, rim=84, shade=40, inner=None, group="body")
BR_DIRT = Mat(26, rim=48, shade=16, inner=140)
BR_CLAW = Mat(124, rim=150, shade=92, inner=210)

BR_ROWS = ROWS + ["mound", "sink", "rise"]


def br_pose(**kw):
    q = dict(club=None, mouth=0.0, nose=0.0, sink=0.0, mound=0.0, pebbles=())
    q.update(kw)
    p = pose(**q)
    return p


def dirt_mound(P, x, w, h, wave, pebbles):
    """흙 둔덕: 가운데가 불룩한 흙더미와 튀는 돌 부스러기."""
    if h <= 0.0:
        return
    lab = P.part(BR_DIRT)
    g = WH
    pts = [(x - w, g)]
    for i in range(1, 8):
        t = i / 8.0
        bump = math.sin(math.pi * t) * h + 0.8 * math.sin(wave + t * 9.0) * (h / 6.0)
        pts.append((x - w + 2.0 * w * t, g - bump))
    pts.append((x + w, g))
    P.poly(lab, pts)
    P.line([(x - w * 0.5, g - h * 0.5), (x - w * 0.1, g - h * 0.8), (x + w * 0.2, g - h * 0.6)], 120, clip=lab)
    P.line([(x + w * 0.1, g - h * 0.3), (x + w * 0.5, g - h * 0.45)], 120, clip=lab)
    for px, py in pebbles:
        P.dot(x + px, g - py, 210)


def draw_burrower(p):
    P = Puppet(WW, WH, light=1)
    if p["lying"]:
        return burrower_lying(P, p["lying"])
    sink = p["sink"]
    R = Rig(p, WCX, WH + sink, 37.0 + sink, torso=(6.4, 11.4, 15.6), leg=(5.4, 5.4), arm=(6.6, 6.4),
            shoulders=((2.8, 1.6), (-3.2, 1.8)))
    wv = p["wave"]

    def claws(hand, elbow, mat_claw, lum_scale=1.0):
        d = (hand[0] - elbow[0], hand[1] - elbow[1])
        ln = math.hypot(*d) or 1.0
        d = (d[0] / ln, d[1] / ln)
        n = (-d[1], d[0])
        lab = P.part(mat_claw)
        for k in (-1.0, 0.0, 1.0):
            base = add(hand, n, 1.4 * k)
            tip = add(add(base, d, 5.6 - abs(k) * 1.0), n, 1.6 * k + 1.4)
            P.poly(lab, [add(base, n, -0.7), add(base, n, 0.7), tip])
        return lab

    # 1. 뒷팔과 발톱
    arm_b = P.part(BR_SKIN_BACK)
    P.capsule(arm_b, R.sh_b, R.elbow_b, 2.8, 2.6)
    P.capsule(arm_b, R.elbow_b, R.hand_b, 3.0, 3.2)
    claws(R.hand_b, R.elbow_b, BR_SKIN_BACK)
    # 2. 짧은 다리
    for (h, knee, ankle), mat in ((R.legs_b, BR_SKIN_BACK), (R.legs_f, BR_SKIN)):
        lab = P.part(mat)
        P.capsule(lab, h, knee, 3.4, 2.8)
        P.capsule(lab, knee, ankle, 2.4, 1.8)
        P.poly(lab, [add(ankle, (-2.0, -0.6)), add(ankle, (1.0, -1.0)), add(ankle, (4.0, 1.2)), add(ankle, (-2.2, 1.6))])
    # 3. 굽은 등과 흙덩이
    body = P.part(BR_BODY)
    P.poly(body, [R.at(R.neck, (-3.0, -1.0)), R.at(R.neck, (3.0, -0.6)), R.at(R.neck, (5.0, 2.0)), R.at(R.chest, (5.4, 0.0)),
                  R.at(R.hip, (4.4, -1.6)), R.at(R.hip, (3.0, 1.4)), R.at(R.hip, (-4.6, 1.4)), R.at(R.hip, (-5.6, -2.0)),
                  R.at(R.chest, (-7.0, -1.0)), R.at(R.neck, (-6.0, 1.0))])
    P.line([R.at(R.chest, (-2.0, 2.0)), R.at(R.hip, (-1.0, -1.0))], 110, clip=body)
    P.line([R.at(R.neck, (1.0, 3.0)), R.at(R.chest, (3.0, 1.0))], 110, clip=body)
    for dx, dy, r in ((-5.0, -1.4, 2.2), (-2.4, -2.4, 1.8), (-6.4, 2.6, 1.6)):
        c = R.at(R.chest, (dx, dy))
        lab = P.part(BR_DIRT)
        P.ellipse(lab, c[0], c[1], r, r * 0.8)
    # 4. 머리: 눈 없는 둥근 머리, 별 모양 코, 이빨
    head = P.part(BR_HEAD)
    hc = R.at(R.head, (1.6, 0.6))
    P.ellipse(head, hc[0], hc[1], 4.4, 3.6)
    sn = R.at(R.head, (5.6, 1.4))
    P.poly(head, [add(hc, (0.0, -2.4)), add(sn, (0.0, -1.4)), add(sn, (0.6, 1.0)), add(hc, (1.0, 3.0))])
    mo = p["mouth"]
    P.line([add(hc, (0.4, 2.2)), add(sn, (-0.6, 1.6 + 1.6 * mo))], 8)
    for k in range(3):
        P.dot(*add(hc, (1.4 + 1.2 * k, 1.8 + 0.4 * k)), 230)
        if mo > 0.3:
            P.dot(*add(hc, (1.8 + 1.2 * k, 3.0 + 1.2 * mo)), 210)
    nz = p["nose"]
    for k in range(5):
        a = -80.0 + k * 40.0 + 12.0 * math.sin(wv * 2.0 + k + nz * 3.0)
        st = add(sn, (0.8, 0.0))
        P.line([st, add(st, from_angle(a, 1.8 + 0.6 * (k % 2)))], 200)
    # 5. 앞팔: 삽 같은 손과 긴 발톱
    arm = P.part(BR_SKIN)
    P.capsule(arm, R.sh_f, R.elbow_f, 3.0, 2.8)
    P.capsule(arm, R.elbow_f, R.hand_f, 3.2, 3.6)
    P.line([add(R.elbow_f, (-1.2, -1.4)), add(R.elbow_f, (1.4, -1.0))], 120, clip=arm)
    claws(R.hand_f, R.elbow_f, BR_CLAW)
    if p["glint"]:
        glint(P, add(R.hand_f, (3.0, -3.0)))
    # 6. 흙: 파고들거나 올라올 때 앞을 덮는다
    if p["mound"] > 0.0:
        dirt_mound(P, WCX + p["x"], 10.0 + 6.0 * p["mound"], 1.4 + 6.0 * p["mound"], wv, p["pebbles"])
    for sx, sy in p["sparks"]:
        P.dot(R.x + sx, WH - 1 - sy, 210)
    return P.render()


def burrower_lying(P, k):
    """벌렁 뒤집혀 발톱을 하늘로."""
    X = WCX
    body = P.part(BR_BODY)
    P.ellipse(body, X - 1.0, 43.0, 11.0, 4.6)
    for dx in (-6.0, -2.0):
        lab = P.part(BR_DIRT)
        P.ellipse(lab, X + dx, 46.6, 2.2, 1.4)
    head = P.part(BR_HEAD)
    P.ellipse(head, X + 11.0, 44.0, 4.0, 3.2)
    arm = P.part(BR_SKIN)
    P.capsule(arm, (X + 4.0, 41.0), (X + 6.0, 36.0 + k), 2.6, 2.2)
    lab = P.part(BR_CLAW)
    for j in (-1.0, 0.0, 1.0):
        b = (X + 6.0 + j * 1.4, 35.0 + k)
        P.poly(lab, [(b[0] - 0.6, b[1]), (b[0] + 0.6, b[1]), (b[0] + j * 1.6, b[1] - 4.0)])
    return P.render()


def burrower_frames():
    r = {}
    r["idle"] = [br_pose(lean=40.0, drop=0.4 * math.sin(cycle(i, 6)), ff=(3.0, 0.0), bf=(-3.0, 0.0), fh=(6.0, 8.0),
                         bh=(3.0, 9.0), nose=i * 0.5, wave=cycle(i, 6)) for i in range(6)]
    r["walk"] = gait(8, 3.0, 1.6, lean=50.0, drop=lambda s_, c_: 1.0 + 0.6 * abs(s_), fh=lambda s_, c_: (7.0 + 3.0 * s_, 9.0 - max(0.0, 2.0 * c_)),
                     bh=lambda s_, c_: (5.0 - 3.0 * s_, 10.0 - max(0.0, -2.0 * c_)))
    r["walk"] = [dict(q, mouth=0.0, nose=i * 0.7, sink=0.0, mound=0.0, pebbles=()) for i, q in enumerate(r["walk"])]
    r["run"] = gait(8, 5.0, 2.6, lean=58.0, drop=lambda s_, c_: 2.0 + 1.0 * abs(s_), fh=lambda s_, c_: (9.0 + 4.0 * s_, 8.0 - max(0.0, 3.0 * c_)),
                    bh=lambda s_, c_: (7.0 - 4.0 * s_, 8.0 - max(0.0, -3.0 * c_)))
    r["run"] = [dict(q, mouth=0.4, nose=i * 1.0, sink=0.0, mound=0.0, pebbles=()) for i, q in enumerate(r["run"])]
    r["windup"] = [
        br_pose(lean=24.0, drop=0.4, ff=(3.0, 0.0), bf=(-4.0, 0.0), fh=(4.0, -2.0), bh=(1.0, -1.0), mouth=0.4),
        br_pose(lean=6.0, drop=-0.4, ff=(3.0, 0.0), bf=(-4.0, 0.0), fh=(2.0, -9.0), bh=(-1.0, -8.0), mouth=0.8),
        br_pose(lean=-4.0, drop=-0.8, ff=(3.0, 0.0), bf=(-4.6, 0.0), fh=(0.0, -11.0), bh=(-3.0, -10.0), mouth=1.0),
        br_pose(lean=-4.0, drop=-0.8, ff=(3.0, 0.0), bf=(-4.6, 0.0), fh=(0.0, -11.4), bh=(-3.0, -10.4), mouth=1.0, glint=True),
    ]
    r["attack"] = [
        br_pose(lean=40.0, drop=4.0, ff=(4.0, 0.0), bf=(-4.0, 0.0), fh=(9.0, 6.0), bh=(7.0, 7.0), mouth=1.0, mound=0.4,
                sparks=((12.0, 2.0), (15.0, 5.0), (9.0, 7.0))),
        br_pose(lean=20.0, drop=1.0, ff=(5.0, 0.0), bf=(-4.0, 0.0), fh=(10.0, -4.0), bh=(8.0, -2.0), mouth=1.0, mound=0.2,
                sparks=((14.0, 8.0), (18.0, 12.0), (11.0, 14.0))),
        br_pose(lean=-6.0, drop=-1.6, ff=(5.0, 1.0), bf=(-4.0, 0.0), fh=(7.0, -13.0), bh=(5.0, -12.0), mouth=0.8),
        br_pose(lean=-4.0, drop=-1.2, ff=(5.0, 0.0), bf=(-4.0, 0.0), fh=(6.0, -12.0), bh=(4.0, -11.0), mouth=0.5),
        br_pose(lean=20.0, drop=0.0, ff=(4.0, 0.0), bf=(-3.0, 0.0), fh=(6.0, 4.0), bh=(3.0, 5.0), mouth=0.2),
    ]
    r["stagger"] = [
        br_pose(lean=10.0 - 6.0 * math.sin(cycle(i, 4)), drop=1.0, x=-0.8 * math.sin(cycle(i, 4)), ff=(3.0, 0.0), bf=(-4.0, 0.0),
                fh=(4.0, 6.0), bh=(-3.0, 5.0), mouth=0.6, nose=i * 2.0, wave=cycle(i, 4)) for i in range(4)
    ]
    r["hurt"] = [
        br_pose(lean=6.0, drop=1.0, x=-1.4, ff=(3.0, 1.0), bf=(-4.0, 0.0), fh=(1.0, 2.0), bh=(-4.0, 3.0), mouth=1.0),
        br_pose(lean=20.0, drop=0.8, x=-1.0, ff=(3.0, 0.0), bf=(-4.0, 0.0), fh=(3.0, 5.0), bh=(-1.0, 6.0), mouth=0.6),
    ]
    r["die"] = [
        br_pose(lean=0.0, drop=1.0, ff=(3.0, 1.0), bf=(-4.0, 0.0), fh=(1.0, -4.0), bh=(-4.0, -2.0), mouth=1.0),
        br_pose(lean=-20.0, drop=5.0, ff=(4.0, 2.0), bf=(-4.0, 0.0), fh=(2.0, -6.0), bh=(-5.0, -4.0), mouth=0.8),
        br_pose(lean=-40.0, drop=9.0, ff=(5.0, 4.0), bf=(-4.0, 0.0), fh=(4.0, -8.0), bh=(-6.0, -6.0), mouth=0.4),
        br_pose(lying=1),
        br_pose(lying=2),
    ]
    under = dict(lean=60.0, ff=(3.0, 0.0), bf=(-3.0, 0.0), fh=(8.0, 8.0), bh=(6.0, 8.0))
    r["mound"] = [br_pose(sink=40.0, mound=0.6 + 0.2 * math.sin(cycle(i, 6)), wave=cycle(i, 6),
                          pebbles=((-4.0 + 2.0 * math.sin(cycle(i, 6)), 7.0 + 2.0 * abs(math.sin(cycle(i, 6)))),
                                   (5.0, 6.0 + 2.0 * abs(math.cos(cycle(i, 6)))), (-9.0, 4.0 + 1.6 * abs(math.sin(cycle(i, 6) + 1.0))),
                                   (9.0, 3.0 + 1.6 * abs(math.cos(cycle(i, 6) + 1.0)))), **under) for i in range(6)]
    sink = [
        br_pose(sink=2.0, mound=0.2, mouth=0.4, pebbles=((10.0, 3.0), (13.0, 5.0)), **under),
        br_pose(sink=10.0, mound=0.4, pebbles=((-8.0, 6.0), (9.0, 8.0), (2.0, 10.0)), **under),
        br_pose(sink=20.0, mound=0.8, pebbles=((-6.0, 9.0), (7.0, 11.0), (0.0, 13.0), (12.0, 6.0)), **under),
        br_pose(sink=40.0, mound=0.6, pebbles=((-4.0, 7.0), (5.0, 6.0)), **under),
    ]
    r["sink"] = sink
    r["rise"] = sink[::-1]
    return [[draw_burrower(q) for q in r[name]] for name in BR_ROWS]


# ================================================================ 내보내기

SHEETS = (
    ("dokkaebi", dokkaebi_frames, GW, GH),
    ("wraith", wraith_frames, WW, WH),
    ("fox", fox_frames, WW, WH),
    ("spider", spider_frames, WW, WH),
    ("burrower", burrower_frames, WW, WH),
)


def build():
    out = {}
    for name, make, fw, fh in SHEETS:
        img = sheet(make(), fw, fh, COLS)
        img.save(out_path("sprites", name + ".png"))
        out[name] = img
    return out


if __name__ == "__main__":
    import sys
    imgs = build()
    if len(sys.argv) > 1:
        for name, img in imgs.items():
            preview(img, "%s/%s_preview.png" % (sys.argv[1], name), 3)
    print("yokai done")
