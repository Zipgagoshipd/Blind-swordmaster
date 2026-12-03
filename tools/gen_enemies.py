"""적 스프라이트 시트 생성기 (산적, 맨발 자객, 소리흉내 요괴, 북 요괴). 뼈대 인형(tools/puppet.py)으로 그린다.

사람 크기 적은 프레임 64x48 (발바닥 y=48, 몸 중심 x=32), 북 요괴는 80x64 (발바닥 y=64, 중심 x=40).
한 줄에 8칸. 행 순서와 장수는 scripts/enemy/enemy.gd 의 animation_table 과 같아야 한다.
  0 idle(6) 1 walk(8) 2 run(8) 3 windup(4) 4 attack(5) 5 stagger(4) 6 hurt(2) 7 die(5)

실행: python3 tools/gen_enemies.py [미리보기 폴더]
"""
import math

from art_common import out_path
from puppet import Mat, Puppet, add, from_angle, ik, preview, rot, sheet

COLS = 8
ROWS = ["idle", "walk", "run", "windup", "attack", "stagger", "hurt", "die"]

BLADE = Mat(118, rim=150, shade=92, inner=210)


def cycle(i, n, shift=0.0):
    return math.tau * (i / n + shift)


def pose(**kw):
    p = dict(
        x=0.0, drop=0.0, lean=0.0,
        ff=(2.0, 0.0), bf=(-2.5, 0.0),   # 앞발, 뒷발 (몸 중심에서 x, 들린 높이)
        fh=(3.0, 6.0), bh=(-1.0, 6.5),   # 앞손, 뒷손 (어깨에서)
        weapon=None,                     # (각도, 길이) 앞손에서
        tilt=0.0,                        # 머리 기울기
        wave=0.0,                        # 천 자락 물결 위상
        flow=0.3,                        # 끈, 자락이 뒤로 날리는 정도
        glint=False,                     # 칼끝 번쩍 (공격 직전)
        sparks=(),                       # 몸 중심 기준 불티 점
        lying=0,                         # 1 이상이면 쓰러져 누운 그림
    )
    p.update(kw)
    return p


def gait(n, stride, lift, **kw):
    """걸음 한 바퀴. kw 값이 함수면 (sin, cos) 를 받아 그 프레임 값을 낸다."""
    out = []
    for i in range(n):
        ph = cycle(i, n)
        s, c = math.sin(ph), math.cos(ph)
        q = {k: (v(s, c) if callable(v) else v) for k, v in kw.items()}
        q.setdefault("drop", 0.5 * abs(s))
        q["ff"] = (stride * s + 0.5, max(0.0, lift * c))
        q["bf"] = (-stride * s + 0.5, max(0.0, -lift * c))
        q["wave"] = ph * 2
        out.append(pose(**q))
    return out


class Rig:
    """몸 관절 자리. 엉덩이에서 기울기만큼 상체를 세우고, 무릎과 팔꿈치는 발과 손 자리로부터 잡는다."""

    def __init__(self, p, cx, ground, hip_y, torso, leg, arm, shoulders, knee=(1.0, 0.15)):
        self.x = cx + p["x"]
        self.lean = p["lean"]
        self.hip = (self.x, hip_y + p["drop"])
        up = from_angle(-90 + self.lean, 1.0)
        self.chest = add(self.hip, up, torso[0])
        self.neck = add(self.hip, up, torso[1])
        self.head = add(self.hip, up, torso[2])
        self.sh_f = self.at(self.neck, shoulders[0])
        self.sh_b = self.at(self.neck, shoulders[1])
        self.legs_f = self._leg(p["ff"], 1, ground, leg, knee)
        self.legs_b = self._leg(p["bf"], -1, ground, leg, knee)
        self.hand_f = add(self.sh_f, p["fh"])
        self.elbow_f = ik(self.sh_f, self.hand_f, arm[0], arm[1], (-0.5, 1.0))
        self.hand_b = add(self.sh_b, p["bh"])
        self.elbow_b = ik(self.sh_b, self.hand_b, arm[0], arm[1], (-0.6, 1.0))

    def at(self, base, v):
        """몸 기울기를 따르는 상대 자리."""
        return add(base, rot(v, self.lean))

    def _leg(self, foot, side, ground, leg, knee):
        h = add(self.hip, (0.9 * side, 0.4))
        ankle = (self.x + foot[0], ground - 1.6 - foot[1])
        return h, ik(h, ankle, leg[0], leg[1], knee), ankle


def head_stamp(P, rows, anchor, at, legend):
    """손으로 찍은 머리를 얼굴 기준점이 at 에 오게 붙이고, 그림 왼쪽 위 칸을 돌려준다."""
    x0 = int(math.floor(at[0] + 0.5)) - anchor[0]
    y0 = int(math.floor(at[1] + 0.5)) - anchor[1]
    P.stamp(rows, x0, y0, legend)
    return x0, y0


def broad_blade(P, hand, ang, length, width):
    """넓적한 칼: 손잡이는 선, 칼날은 끝으로 갈수록 배가 부른 면."""
    d = from_angle(ang, 1.0)
    n = (-d[1], d[0])
    P.line([add(hand, d, -3.0), hand], 170)
    lab = P.part(BLADE)
    base = add(hand, d, 1.0)
    tip = add(hand, d, length)
    P.poly(lab, [add(base, n, -0.6), add(tip, n, -0.6), add(add(tip, d, 1.4), n, 0.3),
                 add(add(tip, d, -1.0), n, width), add(base, n, 1.2)])
    return tip


def glint(P, at):
    """칼끝에 걸린 작은 십자 빛."""
    x, y = at
    P.dot(x, y, 255)
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        P.dot(x + dx, y + dy, 200)
    for dx, dy in ((-2, 0), (2, 0), (0, -2), (0, 2)):
        P.dot(x + dx, y + dy, 120)


# ================================================================ 산적: 웃통을 드러낸 덩치, 넓적한 칼

FW, FH, CX, GROUND = 64, 48, 32.0, 48.0

BD_SKIN = Mat(62, rim=84, shade=44, inner=130)
BD_SKIN_BACK = Mat(30, rim=30, shade=30, inner=None, group="back")
BD_VEST = Mat(20, rim=42, shade=14, inner=None, group="torso")
BD_CHEST = Mat(52, rim=52, shade=52, inner=None, group="torso")
BD_PANTS = Mat(30, rim=50, shade=20, inner=120)
BD_PANTS_BACK = Mat(18, rim=18, shade=18, inner=None, group="back")
BD_FACE = Mat(42, rim=42, shade=42, inner=None, group="head")
BD_BEARD = Mat(18, rim=18, shade=18, inner=None, group="head")

# O 윤곽, k 얼굴, w 머리띠, B 수염. 기준점 (4, 6) 은 얼굴 가운데.
BD_HEAD = [
    "..OO....",
    ".OkkO...",
    ".OOOOO..",
    "OkkkkkO.",
    "OwwwwwwO",
    "OkkkkkkO",
    "OkkkkkkkO",
    "OBBkkkkO.",
    ".OBBBBO..",
    "..OOOO...",
]


def draw_bandit(p):
    P = Puppet(FW, FH, light=1)
    if p["lying"]:
        return bandit_lying(P, p["lying"])
    R = Rig(p, CX, GROUND, 36.6, torso=(5.6, 9.4, 12.0), leg=(5.6, 5.6), arm=(4.8, 4.4),
            shoulders=((2.4, 1.4), (-3.0, 1.6)))
    # 1. 뒷팔
    arm_b = P.part(BD_SKIN_BACK)
    P.capsule(arm_b, R.sh_b, R.elbow_b, 1.9, 1.7)
    P.capsule(arm_b, R.elbow_b, R.hand_b, 1.7, 1.5)
    P.ellipse(arm_b, R.hand_b[0], R.hand_b[1], 1.6, 1.6)
    # 2. 다리: 통 넓은 바지, 정강이는 행전으로 감쌌다
    for (h, knee, ankle), mat in ((R.legs_b, BD_PANTS_BACK), (R.legs_f, BD_PANTS)):
        lab = P.part(mat)
        P.capsule(lab, h, knee, 2.4, 2.0)
        P.capsule(lab, knee, ankle, 1.6, 1.2)
        toe = add(ankle, (2.6, 0.9))
        P.poly(lab, [add(ankle, (-1.4, -0.4)), add(ankle, (0.8, -0.6)), add(toe, (0.6, 0.2)), add(toe, (0.3, 1.1)),
                     add(ankle, (-1.5, 1.6))])
        if mat is BD_PANTS:
            P.line([add(knee, (-1.4, 2.0)), add(knee, (1.2, 2.6))], 110, clip=lab)
    # 3. 몸통: 소매 없는 조끼, 앞이 벌어져 가슴이 보인다
    torso = P.part(BD_VEST)
    P.poly(torso, [R.at(R.neck, (-3.2, 0.2)), R.at(R.neck, (2.6, 0.0)), R.at(R.neck, (4.8, 1.6)),
                   R.at(R.chest, (5.2, 0.4)), R.at(R.hip, (4.2, -1.2)), R.at(R.hip, (3.2, 1.0)),
                   R.at(R.hip, (-3.6, 1.0)), R.at(R.hip, (-4.2, -1.4)), R.at(R.chest, (-5.0, 0.4)),
                   R.at(R.neck, (-4.8, 1.6))])
    chest = P.part(BD_CHEST)
    P.poly(chest, [R.at(R.neck, (1.0, 0.4)), R.at(R.neck, (3.4, 1.4)), R.at(R.chest, (4.2, 0.6)),
                   R.at(R.hip, (3.4, -1.8)), R.at(R.hip, (2.0, -1.6))])
    # 허리띠와 늘어진 끈
    belt_b, belt_f = R.at(R.hip, (-3.8, -0.6)), R.at(R.hip, (3.8, -0.6))
    P.line([belt_b, belt_f], 150, clip=torso)
    P.line([belt_b, belt_f], 150, clip=chest)
    tail = R.at(R.hip, (-3.6, -0.4))
    P.line([tail, add(tail, (-1.6 - p["flow"] * 2.0, 2.6 - p["flow"])),
            add(tail, (-2.6 - p["flow"] * 3.4, 5.0 - p["flow"] * 2.0 + 0.6 * math.sin(p["wave"])))], 120)
    # 4. 앞팔: 굵은 팔뚝과 주먹
    arm = P.part(BD_SKIN)
    P.capsule(arm, R.sh_f, R.elbow_f, 2.1, 1.9)
    P.capsule(arm, R.elbow_f, R.hand_f, 1.9, 1.6)
    P.ellipse(arm, R.hand_f[0], R.hand_f[1], 1.7, 1.7)
    # 5. 머리와 머리띠 끈
    face = P.part(BD_FACE)
    beard = P.part(BD_BEARD)
    x0, y0 = head_stamp(P, BD_HEAD, (3, 6), add(R.head, (p["tilt"] * 0.1, 0.0)),
                        {"O": (face, 255), "k": (face, None), "w": (face, 225), "B": (beard, None)})
    knot = (x0 + 0.5, y0 + 4.5)
    fl = p["flow"]
    wv = math.sin(p["wave"])
    P.line([knot, add(knot, (-2.2 - fl * 1.6, 1.0 - fl * 0.6 + 0.4 * wv)), add(knot, (-3.6 - fl * 3.0, 2.4 - fl * 1.6 - 0.4 * wv))], 200)
    # 6. 칼
    if p["weapon"] is not None:
        tip = broad_blade(P, R.hand_f, p["weapon"][0], p["weapon"][1], 2.4)
        if p["glint"]:
            glint(P, tip)
    for sx, sy in p["sparks"]:
        P.dot(R.x + sx, R.hip[1] + sy, 255)
    return P.render()


def bandit_lying(P, k):
    """엎어진 산적. k=2 는 칼을 놓친 뒤 조금 더 퍼진 모습."""
    X = CX
    legs = P.part(BD_PANTS)
    P.capsule(legs, (X - 6.0, 45.6), (X - 15.0, 46.4), 2.0, 1.4)
    torso = P.part(BD_VEST)
    P.poly(torso, [(X - 8.0, 43.4), (X + 5.0, 42.6), (X + 7.0, 46.0), (X + 6.0, 48.0), (X - 9.0, 48.0)])
    arm = P.part(BD_SKIN)
    P.capsule(arm, (X + 3.0, 45.0), (X + 9.0 + k, 46.6), 1.8, 1.5)
    face = P.part(BD_FACE)
    P.ellipse(face, X + 9.0, 44.8, 2.6, 2.4)
    P.line([(X + 6.6, 43.0), (X + 11.4, 43.2)], 225)
    P.line([(X + 14.0 + k, 47.5), (X + 26.0 + k, 46.5)], 200)
    return P.render()


def bandit_frames():
    r = {}
    r["idle"] = [pose(lean=4.0, drop=0.4 + 0.4 * math.sin(cycle(i, 6)), fh=(2.6, 6.2), weapon=(68.0 + 3.0 * math.sin(cycle(i, 6)), 15.0),
                      flow=0.2 + 0.1 * math.sin(cycle(i, 6)), wave=cycle(i, 6)) for i in range(6)]
    r["walk"] = gait(8, 3.6, 1.6, lean=6.0, fh=lambda s, c: (2.8 + 1.0 * c, 6.0), bh=lambda s, c: (-1.0 - 1.2 * c, 6.2),
                     weapon=lambda s, c: (62.0 + 8.0 * c, 15.0), flow=0.4)
    r["run"] = gait(8, 6.0, 2.8, lean=16.0, drop=lambda s, c: 1.2 + 0.8 * abs(s), fh=lambda s, c: (-1.0 + 2.0 * c, 5.0),
                    bh=lambda s, c: (2.0 - 2.0 * c, 4.4), weapon=lambda s, c: (150.0 + 6.0 * c, 15.0), flow=1.0)
    r["windup"] = [
        pose(lean=-2.0, drop=0.4, ff=(3.0, 0.0), bf=(-3.5, 0.0), fh=(2.0, -2.0), weapon=(-120.0, 15.0), flow=0.2),
        pose(lean=-6.0, drop=0.9, ff=(3.5, 0.0), bf=(-4.0, 0.0), fh=(0.6, -6.0), weapon=(-150.0, 15.0), flow=0.1),
        pose(lean=-8.0, drop=1.1, ff=(3.5, 0.0), bf=(-4.5, 0.0), fh=(-0.4, -7.0), weapon=(-165.0, 15.0), flow=0.0),
        pose(lean=-8.0, drop=1.1, ff=(3.5, 0.0), bf=(-4.5, 0.0), fh=(-0.4, -7.2), weapon=(-168.0, 15.0), flow=0.0,
             glint=True),
    ]
    r["attack"] = [
        pose(lean=6.0, drop=0.4, ff=(5.0, 0.0), bf=(-4.0, 0.0), fh=(4.0, -4.0), weapon=(-70.0, 15.0), flow=0.5),
        pose(lean=14.0, drop=1.2, ff=(6.0, 0.0), bf=(-4.5, 0.0), fh=(6.2, 0.0), weapon=(-15.0, 16.0), flow=0.8),
        pose(lean=18.0, drop=2.2, ff=(6.5, 0.0), bf=(-4.5, 0.0), fh=(6.0, 4.0), weapon=(35.0, 16.0), flow=0.9),
        pose(lean=16.0, drop=2.6, ff=(6.5, 0.0), bf=(-4.5, 0.0), fh=(5.0, 6.0), weapon=(70.0, 15.0), flow=0.7),
        pose(lean=10.0, drop=1.6, ff=(5.5, 0.0), bf=(-4.0, 0.0), fh=(4.0, 6.0), weapon=(80.0, 15.0), flow=0.5),
    ]
    r["stagger"] = [
        pose(lean=-12.0 - 3.0 * math.sin(cycle(i, 4)), drop=0.6, x=-0.6 * math.sin(cycle(i, 4)), ff=(3.0, 1.0 if i == 0 else 0.0),
             bf=(-5.0, 0.0), fh=(1.0, -1.0), bh=(-4.0, 2.0), weapon=(-110.0 + 8.0 * math.sin(cycle(i, 4)), 15.0),
             tilt=-6.0, flow=0.0) for i in range(4)
    ]
    r["hurt"] = [
        pose(lean=-12.0, drop=0.8, x=-1.0, ff=(3.0, 1.0), bf=(-4.0, 0.0), fh=(2.0, 3.0), weapon=(140.0, 15.0), flow=-0.2),
        pose(lean=-7.0, drop=1.0, x=-1.0, ff=(3.0, 0.0), bf=(-4.0, 0.0), fh=(2.4, 5.0), weapon=(110.0, 15.0), flow=0.0),
    ]
    r["die"] = [
        pose(lean=-14.0, drop=1.0, ff=(3.0, 1.0), bf=(-4.0, 0.0), fh=(1.0, 2.0), weapon=(150.0, 15.0)),
        pose(lean=10.0, drop=5.0, ff=(4.0, 0.0), bf=(-4.0, 0.0), fh=(4.0, 6.0), weapon=(100.0, 15.0)),
        pose(lean=30.0, drop=8.0, ff=(5.0, 0.0), bf=(-5.0, 0.0), fh=(5.0, 7.0), bh=(1.0, 7.0)),
        pose(lying=1),
        pose(lying=2),
    ]
    return [[draw_bandit(q) for q in r[name]] for name in ROWS]


# ================================================================ 맨발 자객: 낮게 웅크린 검은 몸, 거꾸로 쥔 단검

AS_CLOTH = Mat(18, rim=36, shade=12, inner=120, group="cloth")
AS_CLOTH_BACK = Mat(12, rim=12, shade=12, inner=None, group="back")
AS_SKIN = Mat(56, rim=56, shade=56, inner=110)
AS_HOOD = Mat(14, rim=14, shade=14, inner=None, group="head")
AS_SCARF = Mat(34, rim=34, shade=34, inner=None, group="scarf")

# O 윤곽, k 복면, e 눈 틈. 기준점 (4, 3).
AS_HEAD = [
    "..OOOO..",
    ".OkkkkO.",
    "OkkkkkkO",
    "OkkkeeeO",
    "OkkkkkkO",
    ".OkkkkO.",
    "..OOOO..",
]


def draw_assassin(p):
    P = Puppet(FW, FH, light=1)
    if p["lying"]:
        return assassin_lying(P, p["lying"])
    R = Rig(p, CX, GROUND, 39.0, torso=(4.6, 7.8, 10.6), leg=(5.0, 5.0), arm=(4.0, 3.8),
            shoulders=((0.8, 1.2), (-1.4, 1.3)))
    fl = p["flow"]
    wv = math.sin(p["wave"])
    # 1. 목도리 자락 (목에서 뒤로 길게 날린다)
    scarf = P.part(AS_SCARF)
    root = R.at(R.neck, (-1.4, 0.6))
    mid = add(root, (-4.0 - fl * 3.0, 1.0 - fl * 1.4 + 0.8 * wv))
    end = add(root, (-7.0 - fl * 6.0, 3.0 - fl * 3.0 - 0.8 * wv))
    P.poly(scarf, [add(root, (0.0, -0.9)), add(mid, (0.0, -0.7)), end, add(mid, (0.2, 0.8)), add(root, (0.4, 1.2))])
    # 2. 뒷팔
    arm_b = P.part(AS_CLOTH_BACK)
    P.capsule(arm_b, R.sh_b, R.elbow_b, 1.3, 1.1)
    P.capsule(arm_b, R.elbow_b, R.hand_b, 1.1, 0.9)
    # 3. 다리 (맨발)
    for (h, knee, ankle), mat in ((R.legs_b, AS_CLOTH_BACK), (R.legs_f, AS_CLOTH)):
        lab = P.part(mat)
        P.capsule(lab, h, knee, 1.6, 1.3)
        P.capsule(lab, knee, ankle, 1.2, 0.9)
        foot = P.part(AS_SKIN if mat is AS_CLOTH else AS_CLOTH_BACK)
        P.poly(foot, [add(ankle, (-0.8, -0.4)), add(ankle, (0.6, -0.4)), add(ankle, (2.8, 1.0)), add(ankle, (2.6, 1.6)),
                      add(ankle, (-1.0, 1.6))])
    # 4. 몸통: 몸에 붙는 검은 옷, 허리를 질끈 묶었다
    torso = P.part(AS_CLOTH)
    P.poly(torso, [R.at(R.neck, (-1.8, 0.4)), R.at(R.neck, (1.6, 0.3)), R.at(R.chest, (2.8, 0.2)),
                   R.at(R.hip, (2.6, -0.6)), R.at(R.hip, (2.4, 1.4)), R.at(R.hip, (-2.8, 1.4)),
                   R.at(R.hip, (-3.0, -0.8)), R.at(R.chest, (-2.8, 0.6))])
    P.line([R.at(R.hip, (-2.8, -0.4)), R.at(R.hip, (2.6, -0.4))], 110, clip=torso)
    # 5. 앞팔과 거꾸로 쥔 단검
    arm = P.part(AS_CLOTH)
    P.capsule(arm, R.sh_f, R.elbow_f, 1.3, 1.2)
    P.capsule(arm, R.elbow_f, R.hand_f, 1.2, 1.0)
    hand = P.part(AS_SKIN)
    P.ellipse(hand, R.hand_f[0], R.hand_f[1], 1.0, 1.0)
    # 6. 머리: 복면 사이로 눈 틈만 빛난다
    hood = P.part(AS_HOOD)
    head_stamp(P, AS_HEAD, (4, 3), R.head, {"O": (hood, 255), "k": (hood, None), "e": (hood, 200)})
    if p["weapon"] is not None:
        ang, length = p["weapon"]
        tip = add(R.hand_f, from_angle(ang, length))
        P.line([add(R.hand_f, from_angle(ang, -1.6)), R.hand_f], 160)
        P.line([R.hand_f, tip], 245)
        if p["glint"]:
            glint(P, tip)
    for sx, sy in p["sparks"]:
        P.dot(R.x + sx, R.hip[1] + sy, 255)
    return P.render()


def assassin_lying(P, k):
    X = CX
    scarf = P.part(AS_SCARF)
    P.poly(scarf, [(X + 4.0, 45.0), (X + 12.0 + k * 2.0, 46.6), (X + 4.0, 46.6)])
    legs = P.part(AS_CLOTH)
    P.capsule(legs, (X - 4.0, 46.0), (X - 12.0, 46.6), 1.5, 1.0)
    P.poly(legs, [(X - 6.0, 44.0), (X + 4.0, 44.0), (X + 5.0, 48.0), (X - 7.0, 48.0)])
    hood = P.part(AS_HOOD)
    P.ellipse(hood, X + 7.0, 45.6, 2.4, 2.2)
    P.line([(X + 11.0 + k, 47.5), (X + 16.0 + k, 47.0)], 230)
    return P.render()


def assassin_frames():
    r = {}
    r["idle"] = [pose(lean=22.0, drop=1.6 + 0.4 * math.sin(cycle(i, 6)), ff=(3.4, 0.0), bf=(-3.2, 0.0), fh=(3.2, 3.4),
                      bh=(-0.6, 5.4), weapon=(100.0, 5.5), flow=0.35 + 0.15 * math.sin(cycle(i, 6)), wave=cycle(i, 6))
                 for i in range(6)]
    r["walk"] = gait(8, 3.0, 1.2, lean=24.0, drop=lambda s, c: 2.0 + 0.4 * abs(s), fh=(3.2, 3.6), bh=(-0.8, 5.2),
                     weapon=(100.0, 5.5), flow=0.6)
    r["run"] = gait(8, 6.0, 2.6, lean=34.0, drop=lambda s, c: 2.4 + 0.8 * abs(s), x=1.0, fh=lambda s, c: (2.0 + 1.6 * c, 4.4),
                    bh=lambda s, c: (-3.4 - 1.6 * c, 3.0), weapon=(160.0, 5.5), flow=1.2)
    r["windup"] = [
        pose(lean=14.0, drop=2.6, ff=(4.0, 0.0), bf=(-4.5, 0.0), fh=(-1.4, 2.0), bh=(2.0, 3.4), weapon=(-150.0, 5.5), flow=0.3),
        pose(lean=8.0, drop=3.2, ff=(4.4, 0.0), bf=(-5.4, 0.0), fh=(-3.0, 1.0), bh=(2.4, 3.0), weapon=(-160.0, 5.5), flow=0.2),
        pose(lean=6.0, drop=3.6, ff=(4.6, 0.0), bf=(-5.8, 0.0), fh=(-3.6, 0.4), bh=(2.6, 2.8), weapon=(-165.0, 5.5), flow=0.1),
        pose(lean=6.0, drop=3.6, ff=(4.6, 0.0), bf=(-5.8, 0.0), fh=(-3.6, 0.2), bh=(2.6, 2.8), weapon=(-166.0, 5.5), flow=0.1,
             glint=True),
    ]
    r["attack"] = [
        pose(lean=30.0, drop=2.4, x=1.0, ff=(6.4, 0.0), bf=(-5.6, 0.0), fh=(6.0, 1.0), bh=(-3.6, 3.0), weapon=(-20.0, 6.0), flow=1.0),
        pose(lean=34.0, drop=2.6, x=2.0, ff=(7.4, 0.0), bf=(-6.0, 0.0), fh=(7.4, 3.0), bh=(-4.0, 3.0), weapon=(20.0, 6.0), flow=1.2),
        pose(lean=30.0, drop=3.0, x=2.0, ff=(7.0, 0.0), bf=(-5.6, 0.0), fh=(6.0, 5.0), bh=(-3.0, 4.0), weapon=(70.0, 6.0), flow=0.9),
        pose(lean=26.0, drop=2.6, x=1.0, ff=(5.4, 0.0), bf=(-4.6, 0.0), fh=(4.4, 4.4), bh=(-1.6, 5.0), weapon=(95.0, 5.5), flow=0.6),
        pose(lean=22.0, drop=2.0, ff=(4.0, 0.0), bf=(-3.6, 0.0), fh=(3.4, 3.6), bh=(-0.8, 5.2), weapon=(100.0, 5.5), flow=0.4),
    ]
    r["stagger"] = [
        pose(lean=-6.0 - 3.0 * math.sin(cycle(i, 4)), drop=0.8, x=-0.6 * math.sin(cycle(i, 4)), ff=(3.0, 1.0 if i == 0 else 0.0),
             bf=(-4.4, 0.0), fh=(1.4, -1.6), bh=(-4.0, 1.0), weapon=(-120.0, 5.5), tilt=-6.0, flow=0.0) for i in range(4)
    ]
    r["hurt"] = [
        pose(lean=-6.0, drop=1.0, x=-1.0, ff=(3.0, 1.0), bf=(-4.0, 0.0), fh=(2.0, 2.0), weapon=(150.0, 5.5), flow=-0.1),
        pose(lean=4.0, drop=1.6, x=-1.0, ff=(3.0, 0.0), bf=(-4.0, 0.0), fh=(2.6, 3.4), weapon=(120.0, 5.5), flow=0.1),
    ]
    r["die"] = [
        pose(lean=-10.0, drop=1.4, ff=(3.0, 1.0), bf=(-4.0, 0.0), fh=(1.6, 2.0), weapon=(160.0, 5.5)),
        pose(lean=20.0, drop=5.0, ff=(4.0, 0.0), bf=(-4.0, 0.0), fh=(4.0, 6.0), weapon=(110.0, 5.5)),
        pose(lean=44.0, drop=7.6, ff=(5.0, 0.0), bf=(-5.0, 0.0), fh=(5.0, 6.0), bh=(1.0, 6.0)),
        pose(lying=1),
        pose(lying=2),
    ]
    return [[draw_assassin(q) for q in r[name]] for name in ROWS]


# ================================================================ 소리흉내 요괴: 검객을 비틀어 흉내 낸 것

MM_ROBE = Mat(22, rim=40, shade=16, inner=120, group="robe")
MM_ROBE_BACK = Mat(14, rim=14, shade=14, inner=None, group="robe")
MM_LIMB = Mat(36, rim=36, shade=36, inner=110)
MM_LIMB_BACK = Mat(20, rim=20, shade=20, inner=None, group="back")
MM_MASK = Mat(110, rim=110, shade=110, inner=None, group="head")
MM_HAT = Mat(14, rim=14, shade=14, inner=150)

# O 윤곽, m 하얀 탈, e 눈구멍, g 찢어진 입. 기준점 (4, 3).
MM_HEAD = [
    "..OOOO...",
    ".OmmmmO..",
    "OmmememO.",
    "OmmmmmmmO",
    "OmeeeeemO",
    ".OmmmmmO.",
    "..OOOOO..",
]


def draw_mimic(p):
    P = Puppet(FW, FH, light=1)
    if p["lying"]:
        return mimic_lying(P, p["lying"])
    # 굽은 등, 뒤로 꺾인 가는 다리, 땅에 끌리는 긴 팔
    R = Rig(p, CX, GROUND, 36.0, torso=(4.6, 8.4, 10.8), leg=(5.6, 6.0), arm=(6.4, 6.6),
            shoulders=((1.0, 1.4), (-1.6, 1.6)), knee=(-1.0, 0.2))
    wv = math.sin(p["wave"])
    # 1. 뒷팔
    arm_b = P.part(MM_LIMB_BACK)
    P.capsule(arm_b, R.sh_b, R.elbow_b, 1.1, 1.0)
    P.capsule(arm_b, R.elbow_b, R.hand_b, 1.0, 0.8)
    _claws(P, R.hand_b, R.elbow_b, 150)
    # 2. 다리: 무릎이 뒤로 꺾이고 발가락이 길다
    for (h, knee, ankle), mat in ((R.legs_b, MM_LIMB_BACK), (R.legs_f, MM_LIMB)):
        lab = P.part(mat)
        P.capsule(lab, h, knee, 1.3, 1.0)
        P.capsule(lab, knee, ankle, 1.0, 0.8)
        P.line([ankle, add(ankle, (3.4, 1.4))], 170 if mat is MM_LIMB else 110)
    # 3. 해진 도포: 등이 굽고 밑단이 들쭉날쭉하다
    back = P.part(MM_ROBE_BACK)
    hem = R.hip[1] + 6.0
    P.poly(back, [R.at(R.chest, (-2.8, 1.4)), (R.hip[0] - 1.0, hem), (R.hip[0] - 6.0 - 2.0 * p["flow"], hem - 1.0 + wv),
                  (R.hip[0] - 4.4, R.hip[1] - 1.0)])
    robe = P.part(MM_ROBE)
    rag = [((R.hip[0] + 3.4, hem - 1.0)), (R.hip[0] + 2.0, hem + 0.8), (R.hip[0] + 0.6, hem - 0.6),
           (R.hip[0] - 1.0, hem + 1.2), (R.hip[0] - 2.6, hem - 0.4), (R.hip[0] - 4.0, hem + 0.6)]
    P.poly(robe, [R.at(R.neck, (-2.4, 0.2)), R.at(R.neck, (1.8, 0.0)), R.at(R.chest, (3.4, 0.0)),
                  R.at(R.hip, (3.6, -1.0))] + rag + [R.at(R.hip, (-4.0, -1.4)), R.at(R.chest, (-4.0, 0.2)),
                                                     R.at(R.neck, (-3.6, 1.8))])
    P.line([R.at(R.neck, (-1.4, 0.6)), R.at(R.neck, (0.6, 1.2)), R.at(R.chest, (2.4, -0.4))], 140, clip=robe)
    # 4. 앞팔: 너무 긴 팔과 갈고리 손톱
    arm = P.part(MM_LIMB)
    P.capsule(arm, R.sh_f, R.elbow_f, 1.2, 1.1)
    P.capsule(arm, R.elbow_f, R.hand_f, 1.1, 0.9)
    _claws(P, R.hand_f, R.elbow_f, 235)
    # 5. 하얀 탈과 깨진 갓
    mask = P.part(MM_MASK)
    tilt = p["tilt"]
    x0, y0 = head_stamp(P, MM_HEAD, (4, 3), R.head, {"O": (mask, 255), "m": (mask, None), "e": (mask, 16)})
    hat = P.part(MM_HAT)
    hc = (x0 + 4.2, y0 - 0.2)
    ta = 18.0 + tilt * 4.0

    def hp(dx, dy):
        return add(hc, rot((dx, dy), ta))

    P.poly(hat, [hp(-2.2, 0.0), hp(2.2, 0.0), hp(1.8, -3.8), hp(0.2, -4.6), hp(-1.8, -3.4)])
    P.line([hp(-7.6, 0.6), hp(-2.4, 0.2)], 255)              # 챙 한쪽
    P.line([hp(2.6, 0.2), hp(5.4, 0.4), hp(7.2, 2.4)], 255)  # 꺾여 늘어진 다른 쪽
    for sx, sy in p["sparks"]:
        P.dot(R.x + sx, R.hip[1] + sy, 255)
    return P.render()


def _claws(P, hand, elbow, lum):
    """손끝에서 앞으로 굽은 손톱 셋."""
    d = (hand[0] - elbow[0], hand[1] - elbow[1])
    n = math.hypot(*d) or 1.0
    ux, uy = d[0] / n, d[1] / n
    for k in (-1.0, 0.0, 1.0):
        a = rot((ux, uy), k * 28.0)
        mid = add(hand, a, 1.8)
        tip = add(mid, rot(a, 35.0), 1.6)
        P.line([hand, mid, tip], lum)


def mimic_lying(P, k):
    X = CX
    robe = P.part(MM_ROBE)
    P.poly(robe, [(X - 10.0, 48.0), (X - 8.0, 44.6), (X + 4.0, 44.0), (X + 6.0, 48.0)])
    limb = P.part(MM_LIMB)
    P.capsule(limb, (X + 4.0, 46.6), (X + 16.0, 47.0), 1.0, 0.8)
    P.capsule(limb, (X - 8.0, 46.6), (X - 18.0, 46.8), 1.0, 0.8)
    mask = P.part(MM_MASK)
    P.ellipse(mask, X + 7.0, 45.4, 2.4, 2.2)
    P.dot(X + 7.0, 45.0, 16)
    P.dot(X + 8.6, 45.0, 16)
    P.line([(X + 12.0 + k, 47.5), (X + 20.0 + k, 47.0)], 255)
    P.line([(X + 20.0 + k, 47.0), (X + 22.0 + k, 45.2)], 255)
    return P.render()


def mimic_frames():
    r = {}
    r["idle"] = [pose(lean=34.0 + 3.0 * math.sin(cycle(i, 6)), drop=0.6 + 0.6 * math.sin(cycle(i, 6)), ff=(3.0, 0.0), bf=(-3.0, 0.0),
                      fh=(5.0, 9.6), bh=(2.6, 9.8), tilt=1.0 + math.sin(cycle(i, 6, 0.25)), flow=0.2, wave=cycle(i, 6))
                 for i in range(6)]
    r["walk"] = gait(8, 3.2, 1.6, lean=36.0, drop=lambda s, c: 0.8 + 0.6 * abs(s), fh=lambda s, c: (5.4 + 1.4 * c, 9.4),
                     bh=lambda s, c: (2.4 - 1.4 * c, 9.8), tilt=lambda s, c: 1.0 + 0.8 * s, flow=0.4)
    r["run"] = gait(8, 5.4, 3.0, lean=48.0, drop=lambda s, c: 1.6 + 1.0 * abs(s), x=1.0, fh=lambda s, c: (7.6 + 1.6 * c, 6.0),
                    bh=lambda s, c: (6.0 - 1.6 * c, 7.4), tilt=1.6, flow=1.0)
    r["windup"] = [
        pose(lean=16.0, drop=-0.4, ff=(3.4, 0.0), bf=(-4.0, 0.0), fh=(4.0, 0.0), bh=(-3.0, 1.0), tilt=1.6),
        pose(lean=4.0, drop=-1.2, ff=(3.6, 0.0), bf=(-4.4, 0.0), fh=(3.0, -6.0), bh=(-4.6, -3.0), tilt=2.4),
        pose(lean=-2.0, drop=-1.6, ff=(3.6, 0.0), bf=(-4.6, 0.0), fh=(2.4, -8.6), bh=(-5.4, -5.0), tilt=3.0),
        pose(lean=-2.0, drop=-1.6, ff=(3.6, 0.0), bf=(-4.6, 0.0), fh=(2.4, -8.8), bh=(-5.4, -5.2), tilt=3.0,
             sparks=((4.0, -22.0), (6.0, -21.0))),
    ]
    r["attack"] = [
        pose(lean=30.0, drop=0.4, ff=(5.4, 0.0), bf=(-4.6, 0.0), fh=(10.0, -2.0), bh=(0.0, -2.0), tilt=1.0, flow=0.8),
        pose(lean=42.0, drop=1.4, x=1.0, ff=(6.4, 0.0), bf=(-5.0, 0.0), fh=(11.0, 4.0), bh=(4.0, 3.0), tilt=0.6, flow=1.0),
        pose(lean=46.0, drop=2.0, x=1.0, ff=(6.4, 0.0), bf=(-5.0, 0.0), fh=(8.0, 9.0), bh=(6.0, 7.0), tilt=0.4, flow=0.8),
        pose(lean=40.0, drop=1.6, ff=(5.4, 0.0), bf=(-4.4, 0.0), fh=(6.0, 9.6), bh=(4.0, 9.6), tilt=0.8, flow=0.5),
        pose(lean=36.0, drop=1.0, ff=(3.6, 0.0), bf=(-3.4, 0.0), fh=(5.0, 9.6), bh=(2.6, 9.8), tilt=1.0, flow=0.3),
    ]
    r["stagger"] = [
        pose(lean=10.0 - 4.0 * math.sin(cycle(i, 4)), drop=0.0, x=-0.6 * math.sin(cycle(i, 4)), ff=(3.0, 1.0 if i == 0 else 0.0),
             bf=(-4.6, 0.0), fh=(2.0, -3.0), bh=(-5.0, 0.0), tilt=3.4 + math.sin(cycle(i, 4)), flow=0.0) for i in range(4)
    ]
    r["hurt"] = [
        pose(lean=14.0, drop=0.4, x=-1.0, ff=(3.0, 1.0), bf=(-4.0, 0.0), fh=(3.0, 4.0), bh=(-3.0, 5.0), tilt=3.0),
        pose(lean=24.0, drop=0.8, x=-1.0, ff=(3.0, 0.0), bf=(-4.0, 0.0), fh=(4.0, 8.0), bh=(0.0, 9.0), tilt=2.0),
    ]
    r["die"] = [
        pose(lean=10.0, drop=1.0, ff=(3.0, 1.0), bf=(-4.0, 0.0), fh=(3.0, 2.0), bh=(-4.0, 3.0), tilt=4.0),
        pose(lean=40.0, drop=5.0, ff=(4.0, 0.0), bf=(-4.0, 0.0), fh=(6.0, 9.0), bh=(3.0, 9.0), tilt=5.0),
        pose(lean=60.0, drop=8.0, ff=(5.0, 0.0), bf=(-5.0, 0.0), fh=(9.0, 6.0), bh=(6.0, 6.0), tilt=6.0),
        pose(lying=1),
        pose(lying=2),
    ]
    return [[draw_mimic(q) for q in r[name]] for name in ROWS]


# ================================================================ 북 요괴: 배에 북을 단 뿔 달린 덩치

DW, DH, DCX, DGROUND = 80, 64, 40.0, 64.0

DR_BODY = Mat(30, rim=56, shade=20, inner=130, group="body")
DR_LIMB = Mat(36, rim=58, shade=24, inner=130)
DR_LIMB_BACK = Mat(20, rim=20, shade=20, inner=None, group="back")
DR_PANTS = Mat(24, rim=40, shade=16, inner=120)
DR_DRUM = Mat(64, rim=86, shade=46, inner=220)
DR_HORN = Mat(90, rim=110, shade=70, inner=200)
DR_FACE = Mat(40, rim=40, shade=40, inner=None, group="head")
DR_STICK = Mat(80, rim=80, shade=80, inner=180)

# O 윤곽, k 얼굴, E 빛나는 눈, w 송곳니, m 입 속. 기준점 (6, 5). 오른쪽으로 비스듬히 본다.
DR_HEAD = [
    "...OOOOOO...",
    "..OkkkkkkO..",
    ".OkkkkkkkkO.",
    "OkkkkEkkkEkO",
    "OkkkkkkkkkkO",
    "OkkkOOOOOOOO",
    "OkkOwmwmwmwO",
    "OkkOmmmmmmmO",
    ".OkOwmwmwmO.",
    "..OOOOOOOO..",
]


def drum_pose(**kw):
    p = dict(x=0.0, drop=0.0, lean=0.0, ff=(-6.0, 0.0), bf=(6.0, 0.0), fh=(13.0, 1.0), bh=(-13.0, 1.0),
             stick=(-40.0, -40.0), wave=0.0, sparks=(), lying=0, shock=0.0)
    p.update(kw)
    return p


def draw_drum(p):
    P = Puppet(DW, DH, light=1)
    if p["lying"]:
        return drum_lying(P, p["lying"])
    X = DCX + p["x"]
    by = 40.0 + p["drop"]                   # 몸통 가운데
    lean = p["lean"]
    cx = X + lean * 0.3
    # 1. 뒷팔과 북채
    sh_b = (cx - 11.0, by - 8.0)
    hand_b = add(sh_b, p["bh"])
    elbow_b = ik(sh_b, hand_b, 7.0, 6.6, (-0.4, 1.0))
    arm_b = P.part(DR_LIMB_BACK)
    P.capsule(arm_b, sh_b, elbow_b, 2.6, 2.4)
    P.capsule(arm_b, elbow_b, hand_b, 2.4, 2.2)
    P.ellipse(arm_b, hand_b[0], hand_b[1], 2.4, 2.4)
    _drumstick(P, hand_b, p["stick"][1], 150)
    # 2. 짧고 굵은 다리 (호피 바지)
    for (fx, lift), mat in ((p["bf"], DR_LIMB_BACK), (p["ff"], DR_PANTS)):
        hip = (cx + (6.0 if fx > 0 else -6.0) * 0.7, by + 8.0)
        foot = (X + fx, DGROUND - 2.0 - lift)
        knee = ik(hip, foot, 7.0, 7.0, (1.0, 0.1))
        lab = P.part(mat)
        P.capsule(lab, hip, knee, 4.2, 3.4)
        P.capsule(lab, knee, foot, 3.0, 2.4)
        P.poly(lab, [add(foot, (-3.0, -1.0)), add(foot, (2.0, -1.4)), add(foot, (5.0, 1.0)), add(foot, (4.6, 2.0)),
                     add(foot, (-3.2, 2.0))])
        if mat is DR_PANTS:
            for k in (0.3, 0.6):
                m = (hip[0] + (knee[0] - hip[0]) * k, hip[1] + (knee[1] - hip[1]) * k)
                P.line([add(m, (-3.0, -0.8)), add(m, (-0.6, 0.6)), add(m, (1.6, -0.4))], 100, clip=lab)
    # 3. 둥근 몸
    body = P.part(DR_BODY)
    P.ellipse(body, cx, by, 13.0, 12.6)
    P.ellipse(body, cx + 1.0, by - 9.0, 9.0, 6.0)
    # 4. 배에 붙은 북: 테두리 못과 세 갈래 소용돌이
    drum = P.part(DR_DRUM)
    dx, dy = cx + 4.0, by + 1.0
    P.ellipse(drum, dx, dy, 7.6, 8.6)
    for k in range(10):
        a = math.tau * k / 10
        P.dot(dx + math.cos(a) * 6.4, dy + math.sin(a) * 7.4, 235)
    for k in range(3):
        a0 = math.tau * k / 3 + p["wave"] * 0.2
        pts = [(dx + math.cos(a0 + t * 1.6) * (0.6 + t * 4.4), dy + math.sin(a0 + t * 1.6) * (0.6 + t * 5.0))
               for t in (0.0, 0.25, 0.5, 0.75, 1.0)]
        P.line(pts, 150, clip=drum)
    if p["shock"] > 0.0:
        r = 9.0 + 4.0 * p["shock"]
        pts = [(dx + math.cos(a) * r, dy + math.sin(a) * (r + 1.0)) for a in [math.tau * k / 24 for k in range(25)]]
        P.line(pts, 230)
    # 5. 머리와 뿔
    horn = P.part(DR_HORN)
    hx, hy = cx + 2.0, by - 17.0
    P.poly(horn, [(hx - 4.4, hy - 2.0), (hx - 9.0, hy - 9.0), (hx - 7.6, hy - 9.4), (hx - 2.0, hy - 3.6)])
    P.poly(horn, [(hx + 3.6, hy - 2.6), (hx + 6.0, hy - 10.6), (hx + 7.2, hy - 10.0), (hx + 5.8, hy - 2.0)])
    face = P.part(DR_FACE)
    head_stamp(P, DR_HEAD, (6, 5), (hx, hy), {"O": (face, 255), "k": (face, None), "E": (face, 240), "w": (face, 220),
                                             "m": (face, 10)})
    # 6. 앞팔과 북채
    sh_f = (cx + 10.0, by - 8.0)
    hand_f = add(sh_f, p["fh"])
    elbow_f = ik(sh_f, hand_f, 7.0, 6.6, (0.3, 1.0))
    arm = P.part(DR_LIMB)
    P.capsule(arm, sh_f, elbow_f, 2.8, 2.6)
    P.capsule(arm, elbow_f, hand_f, 2.6, 2.3)
    P.ellipse(arm, hand_f[0], hand_f[1], 2.6, 2.6)
    _drumstick(P, hand_f, p["stick"][0], 255)
    for sx, sy in p["sparks"]:
        P.dot(X + sx, by + sy, 255)
    return P.render()


def _drumstick(P, hand, ang, lum):
    """북채: 손에서 뻗은 막대와 둥근 머리."""
    tip = add(hand, from_angle(ang, 9.0))
    P.line([add(hand, from_angle(ang, -1.6)), tip], lum)
    lab = P.part(DR_STICK)
    P.ellipse(lab, tip[0], tip[1], 1.6, 1.6)


def drum_lying(P, k):
    X = DCX
    body = P.part(DR_BODY)
    P.ellipse(body, X - 4.0, 56.0, 15.0, 8.4)
    drum = P.part(DR_DRUM)
    P.ellipse(drum, X - 2.0, 54.0, 7.0, 5.6)
    face = P.part(DR_FACE)
    P.ellipse(face, X + 14.0, 57.0, 5.0, 5.0)
    horn = P.part(DR_HORN)
    P.poly(horn, [(X + 16.0, 53.0), (X + 22.0, 50.0), (X + 22.6, 51.2), (X + 18.0, 54.4)])
    P.line([(X + 20.0 + k, 63.4), (X + 30.0 + k, 62.4)], 200)
    return P.render()


def drum_frames():
    r = {}
    r["idle"] = [drum_pose(drop=0.6 * math.sin(cycle(i, 6)), fh=(5.0, 11.0 + 0.6 * math.sin(cycle(i, 6))),
                           bh=(-5.0, 11.0 - 0.6 * math.sin(cycle(i, 6))), stick=(-20.0, -160.0), wave=cycle(i, 6))
                 for i in range(6)]
    walk = []
    for i in range(8):
        s, c = math.sin(cycle(i, 8)), math.cos(cycle(i, 8))
        walk.append(drum_pose(drop=0.8 * abs(s), lean=3.0 * s, ff=(-6.0 - 2.6 * s, max(0.0, 2.0 * c)),
                              bf=(6.0 + 2.6 * s, max(0.0, -2.0 * c)), fh=(5.0 + 1.4 * s, 11.0), bh=(-5.0 + 1.4 * s, 11.0),
                              stick=(-20.0, -160.0), wave=cycle(i, 8)))
    r["walk"] = walk
    run = []
    for i in range(8):
        s, c = math.sin(cycle(i, 8)), math.cos(cycle(i, 8))
        run.append(drum_pose(drop=1.2 * abs(s) + 0.6, lean=6.0 + 3.0 * s, ff=(-6.0 - 4.0 * s, max(0.0, 3.4 * c)),
                             bf=(6.0 + 4.0 * s, max(0.0, -3.4 * c)), fh=(7.0 + 2.0 * s, 8.0), bh=(-7.0 + 2.0 * s, 8.0),
                             stick=(-10.0, -170.0), wave=cycle(i, 8) * 2))
    r["run"] = run
    r["windup"] = [
        drum_pose(drop=-0.6, fh=(8.0, -4.0), bh=(-8.0, -4.0), stick=(-60.0, -120.0)),
        drum_pose(drop=-1.6, fh=(6.0, -9.0), bh=(-6.0, -9.0), stick=(-80.0, -100.0)),
        drum_pose(drop=-2.2, fh=(5.0, -11.0), bh=(-5.0, -11.0), stick=(-95.0, -85.0)),
        drum_pose(drop=-2.2, fh=(5.0, -11.4), bh=(-5.0, -11.4), stick=(-98.0, -82.0), sparks=((12.0, -40.0), (-4.0, -40.0))),
    ]
    r["attack"] = [
        drum_pose(drop=2.0, fh=(-1.0, 7.0), bh=(4.0, 7.0), stick=(40.0, 20.0), shock=0.3,
                  sparks=((14.0, -2.0), (16.0, 4.0), (13.0, 9.0))),
        drum_pose(drop=3.0, fh=(-1.0, 7.6), bh=(4.0, 7.6), stick=(46.0, 24.0), shock=1.0,
                  sparks=((18.0, -4.0), (20.0, 6.0), (17.0, 12.0))),
        drum_pose(drop=1.6, fh=(3.0, 6.0), bh=(-2.0, 6.0), stick=(20.0, -20.0)),
        drum_pose(drop=0.6, fh=(6.0, 8.0), bh=(-6.0, 8.0), stick=(-10.0, -140.0)),
        drum_pose(drop=0.0, fh=(5.0, 11.0), bh=(-5.0, 11.0), stick=(-20.0, -160.0)),
    ]
    r["stagger"] = [
        drum_pose(lean=-6.0 - 2.0 * math.sin(cycle(i, 4)), drop=0.6, ff=(-7.0, 0.0), bf=(5.0, 1.0 if i == 0 else 0.0),
                  fh=(12.0, -4.0), bh=(-14.0, -2.0), stick=(-70.0, -110.0)) for i in range(4)
    ]
    r["hurt"] = [
        drum_pose(lean=-6.0, drop=0.8, x=-1.0, fh=(12.0, 2.0), bh=(-13.0, 3.0), stick=(-50.0, -140.0)),
        drum_pose(lean=-3.0, drop=0.6, x=-1.0, fh=(12.0, 4.0), bh=(-12.0, 5.0), stick=(-40.0, -150.0)),
    ]
    r["die"] = [
        drum_pose(lean=-6.0, drop=1.6, fh=(12.0, 4.0), bh=(-13.0, 5.0), stick=(-60.0, -140.0)),
        drum_pose(lean=4.0, drop=6.0, ff=(-8.0, 0.0), bf=(8.0, 0.0), fh=(12.0, 9.0), bh=(-12.0, 9.0), stick=(20.0, 160.0)),
        drum_pose(lean=8.0, drop=10.0, ff=(-9.0, 0.0), bf=(9.0, 0.0), fh=(13.0, 10.0), bh=(-13.0, 10.0), stick=(10.0, 170.0)),
        drum_pose(lying=1),
        drum_pose(lying=2),
    ]
    return [[draw_drum(q) for q in r[name]] for name in ROWS]


# ================================================================ 내보내기

def build():
    out = {}
    for name, frames, fw, fh in (
        ("bandit", bandit_frames(), FW, FH),
        ("assassin", assassin_frames(), FW, FH),
        ("mimic", mimic_frames(), FW, FH),
        ("drum_yokai", drum_frames(), DW, DH),
    ):
        img = sheet(frames, fw, fh, COLS)
        img.save(out_path("sprites", name + ".png"))
        out[name] = img
    return out


if __name__ == "__main__":
    import sys
    imgs = build()
    if len(sys.argv) > 1:
        for name, img in imgs.items():
            preview(img, "%s/%s_preview.png" % (sys.argv[1], name), 3)
    print("enemies done")
