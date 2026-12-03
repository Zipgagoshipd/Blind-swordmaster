"""주인공 스프라이트 시트 생성기 (검객, 무녀). 뼈대 인형(tools/puppet.py)으로 그린다.

프레임은 64x48, 발바닥이 y=48 선, 몸 중심이 x=32 (좌우 반전해도 제자리). 오른쪽을 보고 그린다.
행 순서는 scripts/player 의 animation_table() 과 같아야 한다.
  0 idle 1 walk 2 run 3 jump 4 attack 5 block 6 special 7 hurt 8 down 9 tap 10 sneak

실행: python3 tools/gen_characters.py [미리보기 폴더]
"""
import math

from art_common import out_path
from puppet import FOLD, INNER, Mat, Puppet, add, from_angle, ik, preview, rot, sheet

FW, FH = 64, 48
CX = 32.0
GROUND = 48.0
COLS = 8
ROWS = ["idle", "walk", "run", "jump", "attack", "block", "special", "hurt", "down", "tap", "sneak"]


def cycle(i, n, shift=0.0):
    """걸음 같은 되풀이 동작의 위상 (0..1 을 한 바퀴로)."""
    return math.tau * (i / n + shift)


# ================================================================ 검객

SW_ROBE = Mat(30, rim=58, shade=20, inner=120, group="robe")
SW_ROBE_BACK = Mat(20, rim=36, shade=14, inner=None, group="robe")
SW_SLEEVE = Mat(40, rim=40, shade=40, inner=140)
SW_SLEEVE_BACK = Mat(20, rim=20, shade=20, inner=None, group="robe")
SW_ARM = Mat(30, rim=58, shade=20, inner=None, group="robe")
SW_LEG = Mat(26, rim=26, shade=26, inner=110)
SW_LEG_BACK = Mat(16, rim=16, shade=16, inner=None)
SW_FACE = Mat(24, rim=24, shade=24, inner=None, group="head")
SW_HAND = Mat(70, rim=70, shade=70, inner=120)
SW_BEARD = Mat(150, rim=150, shade=150, inner=None, group="head")
SW_HAT = Mat(16, rim=16, shade=16, inner=None, group="head")

# 머리는 손으로 찍는다. O 윤곽, h 갓, k 얼굴(챙 그늘), b 흰 수염. 기준점은 얼굴 가운데 (4, 7).
# 갓 챙은 따로 선으로 긋는다 (5번 줄을 가로지른다).
SW_HEAD = [
    "...OOO...",
    "..OhhhO..",
    ".OhhhhhO.",
    ".OhhhhhO.",
    ".OhhhhhO.",
    ".OkkkkkO.",
    ".OkkkkkO.",
    ".OkkkkkkO",
    ".OkkkkkO.",
    "..ObbbbO.",
    "...ObbbO.",
    "...ObbO..",
    "....OO...",
]
SW_HEAD_FWD = [
    "....OOO..",
    "...OhhhO.",
    "..OhhhhhO",
    ".OhhhhhO.",
    ".OhhhhhO.",
    ".OkkkkkO.",
    ".OkkkkkO.",
    ".OkkkkkkO",
    ".OkkkkkO.",
    "..ObbbbO.",
    "...ObbbO.",
    "...ObbO..",
    "....OO...",
]
SW_HEAD_BACK = [
    "..OOO....",
    ".OhhhO...",
    "OhhhhhO..",
    ".OhhhhhO.",
    ".OhhhhhO.",
    ".OkkkkkO.",
    ".OkkkkkO.",
    ".OkkkkkkO",
    ".OkkkkkO.",
    "..ObbbbO.",
    "..ObbbO..",
    "..ObbO...",
    "...OO....",
]


def sw_pose(**kw):
    p = dict(
        x=0.0,            # 몸 전체를 옆으로
        drop=0.0,         # 엉덩이를 낮춘 정도 (아래로 +)
        lean=4.0,         # 상체 기울기 (도, 앞으로 +)
        ff=(2.0, 0.0),    # 앞발 (몸 중심에서 x, 들린 높이)
        bf=(-2.5, 0.0),   # 뒷발
        fh=(6.2, 2.6),    # 앞손 (앞어깨에서)
        bh=(-1.0, 6.5),   # 뒷손 (뒷어깨에서)
        cane=(-4.0, None),  # 지팡이 (기울기 도: + 면 위쪽이 앞으로, 쥔 자리 0=위끝 1=아래끝, None 이면 땅을 짚음)
        cane_in="front",  # 지팡이를 쥔 손 ("front", "back", "both", None)
        blade=None,       # 뽑은 칼 (각도, 길이) 앞손에서
        flap=0.25,        # 뒷자락 날림 0..1
        wave=0.0,         # 자락 물결 위상 (라디안)
        sleeve=0.0,       # 소매 끝이 뒤로 끌리는 정도 (픽셀)
        tilt=0.0,         # 갓 기울기 (도)
        sparks=(),        # 지팡이 끝 불티 (프레임 좌표 점)
    )
    p.update(kw)
    return p


def draw_swordsman(p):
    P = Puppet(FW, FH, light=1)
    X = CX + p["x"]
    hip = (X, 37.0 + p["drop"])
    lean = p["lean"]
    up = from_angle(-90 + lean, 1.0)

    def body(v):
        return rot(v, lean)

    chest = add(hip, up, 5.2)
    neck = add(hip, up, 8.6)
    head = add(hip, up, 11.6)
    sh_f = add(neck, body((1.0, 1.5)))
    sh_b = add(neck, body((-1.6, 1.6)))
    hem_y = min(45.4, hip[1] + 8.4)

    def leg(foot, side):
        h = add(hip, (0.9 * side, 0.4))
        ankle = (X + foot[0], GROUND - 1.6 - foot[1])
        knee = ik(h, ankle, 5.6, 5.4, (1.0, 0.15))
        return h, knee, ankle

    legs_f = leg(p["ff"], 1)
    legs_b = leg(p["bf"], -1)
    hand_f = add(sh_f, p["fh"])
    elbow_f = ik(sh_f, hand_f, 4.3, 4.1, (-0.5, 1.0))
    hand_b = add(sh_b, p["bh"])
    elbow_b = ik(sh_b, hand_b, 4.3, 4.1, (-0.6, 1.0))

    cane_hand = {"front": hand_f, "back": hand_b, "both": hand_f}.get(p["cane_in"])
    cane = None
    if cane_hand is not None:
        ang, grip = p["cane"]
        d = (-math.sin(math.radians(ang)), math.cos(math.radians(ang)))
        length = 25.0 if p["cane_in"] != "back" else 19.0
        if grip is None:
            # 끝이 땅에 닿도록 쥔 자리를 정한다
            grip = 1.0 - (GROUND - 0.6 - cane_hand[1]) / max(d[1], 0.2) / length
        cane = (add(cane_hand, d, -grip * length), add(cane_hand, d, (1.0 - grip) * length))

    flap = p["flap"]
    wv = math.sin(p["wave"])

    # 1. 뒷자락 (도포 뒤 트임 자락이 바람에 뜬다)
    back = P.part(SW_ROBE_BACK)
    waist_b = add(chest, body((-2.8, 2.0)))
    tip = (hip[0] - 5.8 - 5.0 * flap, hem_y - 0.6 - 3.4 * flap + 0.9 * wv * flap)
    mid = (hip[0] - 4.8 - 2.8 * flap, (waist_b[1] + hem_y) * 0.5 + 0.6 * wv)
    P.poly(back, [waist_b, add(waist_b, (1.6, 0.0)), (hip[0] - 1.2, hem_y + 0.2), tip, mid])

    # 2. 뒷팔
    sb = P.part(SW_SLEEVE_BACK)
    _sleeve(P, sb, sb, sh_b, elbow_b, hand_b, drape=3.4, trail=p["sleeve"] * 0.6)
    skin_b = P.part(SW_HAND)
    P.ellipse(skin_b, hand_b[0], hand_b[1], 1.1, 1.1)
    if p["cane_in"] == "back" and cane:
        _cane(P, cane)

    # 3. 다리와 짚신 (도포 밑으로 정강이와 발만 보인다)
    for parts, mat in ((legs_b, SW_LEG_BACK), (legs_f, SW_LEG)):
        h, knee, ankle = parts
        lab = P.part(mat)
        P.capsule(lab, h, knee, 1.7, 1.4)
        P.capsule(lab, knee, ankle, 1.35, 1.1)
        toe = add(ankle, (2.7, 0.9))
        P.poly(lab, [add(ankle, (-1.3, -0.5)), add(ankle, (0.9, -0.6)), add(toe, (0.5, 0.2)), add(toe, (0.3, 1.1)),
                     add(ankle, (-1.4, 1.6))])

    # 4. 도포 몸판
    robe = P.part(SW_ROBE)
    open_f = (legs_f[1][0] - X) * 0.3
    open_b = (legs_b[1][0] - X) * 0.25
    P.poly(robe, [
        add(neck, body((-2.2, 0.5))),
        add(neck, body((1.8, 0.4))),
        add(neck, body((3.4, 1.8))),
        add(chest, body((3.6, 0.6))),
        add(hip, body((4.0, -1.2))),
        (hip[0] + 5.2 + max(open_f, -1.0), hem_y - 0.2),
        (hip[0] + 1.2 + open_f * 0.4, hem_y + 0.5),
        (hip[0] - 4.8 + min(open_b, 1.0), hem_y + 0.1),
        add(hip, body((-3.8, -1.0))),
        add(chest, body((-3.6, 0.6))),
        add(neck, body((-3.4, 1.8))),
    ])
    # 흰 동정 (목둘레 깃)
    P.line([add(neck, body((-2.0, 0.6))), add(neck, body((0.4, 1.2))), add(neck, body((1.8, 2.6)))], 175, clip=robe)

    # 5. 앞팔과 넓은 소매 (수염은 그 앞에 늘어진다)
    upper = P.part(SW_ARM)
    sf = P.part(SW_SLEEVE)
    _sleeve(P, upper, sf, sh_f, elbow_f, hand_f, drape=4.4, trail=p["sleeve"])
    hand = P.part(SW_HAND)
    P.ellipse(hand, hand_f[0], hand_f[1], 1.2, 1.2)

    # 6. 머리: 갓, 챙 그늘 속 얼굴, 흰 수염 (손으로 찍은 그림) 과 넓은 챙
    tilt = p["tilt"]
    hat = P.part(SW_HAT)
    face = P.part(SW_FACE)
    beard = P.part(SW_BEARD)
    look = lean * 0.5 + tilt
    head_map = SW_HEAD_FWD if look >= 9.0 else (SW_HEAD_BACK if look <= -5.0 else SW_HEAD)
    hx, hy = int(math.floor(head[0] + 0.5)) - 4, int(math.floor(head[1] + 0.5)) - 7
    P.stamp(head_map, hx, hy, {"O": (face, 255), "h": (hat, None), "k": (face, None), "b": (beard, None)})
    brim = (hx + 4.5, hy + 5.5)
    ba = math.radians(look * 0.7)

    def brim_pt(dx, dy):
        return (brim[0] + dx * math.cos(ba) - dy * math.sin(ba), brim[1] + dx * math.sin(ba) + dy * math.cos(ba))

    P.line([brim_pt(-9.6, 1.0), brim_pt(-7.2, 0.0), brim_pt(7.2, 0.0), brim_pt(9.6, 1.0)], 255)


    # 8. 지팡이와 칼
    if p["cane_in"] in ("front", "both") and cane:
        _cane(P, cane)
    if p["blade"] is not None:
        ang, length = p["blade"]
        P.line([add(hand_f, from_angle(ang, -2.6)), hand_f], 200)
        P.line([hand_f, add(hand_f, from_angle(ang, length))], 255)
    for sx, sy in p["sparks"]:
        P.dot(X + sx, sy, 255)
    return P.render()


def _sleeve(P, upper, fore, sh, elbow, hand, drape, trail):
    """팔과 넓은 소매. 위팔(upper)은 몸판과 한 덩어리로 두고, 팔뚝(fore) 밑으로 소매 자락이 늘어진다."""
    P.capsule(upper, sh, elbow, 1.6, 1.5)
    d = (hand[0] - elbow[0], hand[1] - elbow[1])
    n = math.hypot(*d) or 1.0
    ux, uy = d[0] / n, d[1] / n
    px, py = -uy, ux
    if py < 0 or (abs(py) < 1e-3 and px > 0):
        px, py = -px, -py       # 아래(무게) 쪽 수직
    cuff = add(hand, (-ux * 1.2, -uy * 1.2))
    P.capsule(fore, elbow, cuff, 1.5, 1.9)
    mid = (elbow[0] + (cuff[0] - elbow[0]) * 0.45, elbow[1] + (cuff[1] - elbow[1]) * 0.45)
    P.poly(fore, [
        add(elbow, (px * 1.4, py * 1.4)),
        add(cuff, (px * 1.8, py * 1.8)),
        add(cuff, (-trail, max(drape, py * 1.8 + 0.5))),
        add(mid, (-trail * 0.5, max(drape * 0.8, py * 1.6))),
    ])


def _cane(P, cane):
    top, bottom = cane
    P.line([top, bottom], 205)
    P.dot(top[0], top[1], 255)


def swordsman_frames():
    rows = {}
    # 대기: 지팡이를 짚고 숨을 고른다. 도포 자락이 바람에 조금씩.
    idle = []
    for i in range(6):
        ph = cycle(i, 6)
        idle.append(sw_pose(drop=0.4 + 0.4 * math.sin(ph), flap=0.22 + 0.06 * math.sin(ph + 1.0), wave=ph,
                            fh=(6.2, 2.6 + 0.3 * math.sin(ph)), cane=(-5.0, None)))
    rows["idle"] = idle

    # 걷기: 지팡이 끝으로 앞을 더듬으며
    walk = []
    for i in range(8):
        ph = cycle(i, 8)
        s, c = math.sin(ph), math.cos(ph)
        walk.append(sw_pose(
            lean=6.0, drop=0.6 * abs(math.sin(ph)) - 0.2,
            ff=(4.2 * s + 0.5, max(0.0, 1.8 * c)), bf=(-4.2 * s + 0.5, max(0.0, -1.8 * c)),
            fh=(4.6 + 1.0 * c, 5.0), bh=(-1.4 - 1.2 * c, 6.2),
            cane=(-14.0 + 7.0 * c, 0.3), flap=0.4 + 0.1 * s, wave=ph * 2, sleeve=0.6))
    rows["walk"] = walk

    # 달리기: 몸을 숙이고 지팡이를 비스듬히 앞에 낮게
    run = []
    for i in range(8):
        ph = cycle(i, 8)
        s, c = math.sin(ph), math.cos(ph)
        run.append(sw_pose(
            lean=16.0, drop=1.0 + 0.8 * abs(math.sin(ph)), x=1.0,
            ff=(6.5 * s + 1.0, max(0.0, 3.0 * c)), bf=(-6.5 * s + 1.0, max(0.0, -3.0 * c)),
            fh=(4.0, 4.0), bh=(-3.5 - 1.5 * c, 4.5),
            cane=(-58.0, 0.45), flap=0.85 + 0.15 * s, wave=ph * 2, sleeve=2.2))
    rows["run"] = run

    # 점프: 오름, 꼭대기, 떨어짐
    rows["jump"] = [
        sw_pose(lean=8.0, drop=-0.5, ff=(3.0, 3.5), bf=(-3.5, 1.5), fh=(4.0, 2.5), bh=(-3.0, 4.0),
                cane=(-35.0, 0.4), flap=0.15, wave=1.0, sleeve=-1.0),
        sw_pose(lean=6.0, drop=0.5, ff=(3.5, 4.0), bf=(-2.5, 3.0), fh=(4.5, 3.0), bh=(-3.5, 3.0),
                cane=(-40.0, 0.4), flap=0.45, wave=2.0, sleeve=0.5),
        sw_pose(lean=2.0, drop=-0.5, ff=(2.5, 1.0), bf=(-2.5, 2.0), fh=(4.5, 1.5), bh=(-4.0, 1.5),
                cane=(-20.0, 0.35), flap=0.7, wave=3.0, sleeve=1.5),
    ]

    # 베기: 칼집(지팡이)을 뒷손에 두고 앞손으로 뽑아 올려 베어 내린다
    blade_hand = dict(cane_in="back", cane=(-66.0, 0.5))
    rows["attack"] = [
        sw_pose(lean=2.0, drop=1.2, ff=(3.0, 0.0), bf=(-3.5, 0.0), fh=(0.5, 6.0), bh=(0.5, 6.4),
                flap=0.3, **blade_hand, blade=(150.0, 3.0)),
        sw_pose(lean=10.0, drop=0.8, ff=(4.5, 0.0), bf=(-4.0, 0.0), fh=(5.5, -2.5), bh=(-0.5, 6.4),
                flap=0.45, **blade_hand, blade=(-60.0, 14.0)),
        sw_pose(lean=14.0, drop=1.0, ff=(5.5, 0.0), bf=(-4.0, 0.0), fh=(7.0, 1.0), bh=(-1.0, 6.4),
                flap=0.6, sleeve=1.0, **blade_hand, blade=(-5.0, 15.0)),
        sw_pose(lean=12.0, drop=1.6, ff=(5.5, 0.0), bf=(-4.0, 0.0), fh=(6.0, 5.0), bh=(-1.0, 6.4),
                flap=0.55, sleeve=1.2, **blade_hand, blade=(55.0, 14.0)),
        sw_pose(lean=8.0, drop=1.4, ff=(4.5, 0.0), bf=(-4.0, 0.0), fh=(4.5, 6.5), bh=(-1.0, 6.4),
                flap=0.4, **blade_hand, blade=(80.0, 13.0)),
        sw_pose(lean=4.0, drop=0.6, ff=(3.0, 0.0), bf=(-3.0, 0.0), fh=(1.5, 6.0), bh=(0.5, 6.2),
                flap=0.3, **blade_hand, blade=(165.0, 5.0)),
    ]

    # 막기: 지팡이를 가로로 들어 칼을 받는다
    rows["block"] = [
        sw_pose(lean=-2.0, drop=1.0, ff=(3.5, 0.0), bf=(-4.0, 0.0), fh=(4.0, -1.0), bh=(3.5, 0.0),
                cane=(-80.0, 0.5), cane_in="both", flap=0.3, sleeve=-0.5),
        sw_pose(lean=-4.0, drop=1.8, ff=(3.5, 0.0), bf=(-4.5, 0.0), fh=(4.5, -1.5), bh=(4.0, -0.5),
                cane=(-84.0, 0.5), cane_in="both", flap=0.35, sleeve=-0.5),
    ]

    # 발도: 낮은 자세(0번은 자세 잡기) → 뛰어들며 가로 베기 → 칼을 거둔다
    rows["special"] = [
        sw_pose(lean=18.0, drop=3.4, ff=(5.5, 0.0), bf=(-6.0, 0.0), fh=(-0.5, 5.5), bh=(-0.5, 6.0),
                flap=0.35, **blade_hand, blade=(165.0, 2.5)),
        sw_pose(lean=30.0, drop=3.0, x=2.0, ff=(8.0, 0.5), bf=(-8.5, 1.0), fh=(1.5, 6.0), bh=(-1.0, 6.0),
                flap=1.0, sleeve=3.0, **blade_hand, blade=(170.0, 3.0)),
        sw_pose(lean=26.0, drop=2.4, x=3.0, ff=(8.5, 0.0), bf=(-8.0, 1.5), fh=(9.0, 2.5), bh=(-1.0, 6.0),
                flap=1.0, sleeve=3.0, **blade_hand, blade=(-4.0, 17.0)),
        sw_pose(lean=20.0, drop=2.4, x=2.0, ff=(7.5, 0.0), bf=(-7.0, 0.0), fh=(8.0, 2.0), bh=(-1.0, 6.0),
                flap=0.8, sleeve=2.0, **blade_hand, blade=(10.0, 16.0)),
        sw_pose(lean=10.0, drop=1.6, x=1.0, ff=(5.0, 0.0), bf=(-5.0, 0.0), fh=(4.0, 5.5), bh=(-0.5, 6.2),
                flap=0.5, sleeve=0.8, **blade_hand, blade=(95.0, 12.0)),
        sw_pose(lean=5.0, drop=0.8, ff=(3.0, 0.0), bf=(-3.0, 0.0), fh=(1.0, 6.0), bh=(0.5, 6.2),
                flap=0.3, **blade_hand, blade=(165.0, 4.0)),
    ]

    # 맞음: 뒤로 젖혀지고 갓이 기운다
    rows["hurt"] = [
        sw_pose(lean=-14.0, drop=0.5, x=-1.0, ff=(3.0, 1.0), bf=(-3.5, 0.0), fh=(2.5, 2.0), bh=(-3.0, 3.0),
                cane=(12.0, 0.3), flap=0.1, sleeve=-1.5, tilt=-10.0),
        sw_pose(lean=-8.0, drop=1.2, x=-1.0, ff=(3.0, 0.0), bf=(-3.5, 0.0), fh=(3.5, 4.0), bh=(-2.0, 5.0),
                cane=(4.0, 0.3), flap=0.15, sleeve=-0.8, tilt=-6.0),
    ]

    # 쓰러짐: 무릎이 꺾이고, 엎어진다 (마지막 장은 따로 그린 누운 모습)
    rows["down"] = [
        sw_pose(lean=20.0, drop=4.5, ff=(4.0, 0.0), bf=(-4.0, 0.0), fh=(5.0, 5.5), bh=(-1.0, 6.0),
                cane=(-20.0, 0.3), flap=0.2, tilt=8.0),
        sw_pose(lean=38.0, drop=7.0, ff=(5.0, 0.0), bf=(-5.0, 0.0), fh=(6.0, 6.5), bh=(1.0, 6.5),
                cane=(-55.0, 0.2), flap=0.1, tilt=16.0),
        None,
    ]

    # 지팡이 두드리기: 들었다가 땅을 딱
    rows["tap"] = [
        sw_pose(lean=3.0, drop=0.2, fh=(4.5, 1.5), cane=(-6.0, 0.4), flap=0.25),
        sw_pose(lean=6.0, drop=0.9, fh=(5.0, 4.8), cane=(-9.0, 0.3), flap=0.3,
                sparks=((10.5, 46.5), (13.5, 45.5), (8.0, 45.0))),
        sw_pose(lean=5.0, drop=0.7, fh=(4.8, 4.6), cane=(-8.0, 0.3), flap=0.28),
        sw_pose(lean=4.0, drop=0.4, fh=(4.3, 4.8), cane=(-5.0, 0.28), flap=0.24),
    ]

    # 조용히 걷기: 낮게 웅크려 발끝으로
    sneak = []
    for i in range(8):
        ph = cycle(i, 8)
        s, c = math.sin(ph), math.cos(ph)
        sneak.append(sw_pose(
            lean=14.0, drop=2.8 + 0.3 * abs(s),
            ff=(3.0 * s + 1.5, max(0.0, 1.0 * c)), bf=(-3.0 * s + 1.0, max(0.0, -1.0 * c)),
            fh=(3.8, 6.0), bh=(-0.5, 6.0), cane=(-32.0, 0.3), flap=0.2, wave=ph))
    rows["sneak"] = sneak

    out = []
    for name in ROWS:
        frames = []
        for pz in rows[name]:
            frames.append(draw_swordsman_lying() if pz is None else draw_swordsman(pz))
        out.append(frames)
    return out


def draw_swordsman_lying():
    """엎어져 누운 모습. 갓은 벗겨져 옆에 떨어졌다."""
    P = Puppet(FW, FH, light=1)
    X = CX
    back = P.part(SW_ROBE_BACK)
    P.poly(back, [(X - 12.0, 45.0), (X - 4.0, 44.0), (X - 3.0, 48.0), (X - 14.0, 48.0)])
    leg = P.part(SW_LEG)
    P.capsule(leg, (X - 6.0, 46.0), (X - 15.0, 46.6), 1.4, 1.1)
    robe = P.part(SW_ROBE)
    P.poly(robe, [(X - 9.0, 44.0), (X + 5.0, 42.6), (X + 7.0, 46.0), (X + 6.0, 48.0), (X - 10.0, 48.0)])
    face = P.part(SW_FACE)
    P.ellipse(face, X + 9.0, 45.5, 2.4, 2.3)
    beard = P.part(SW_BEARD)
    P.poly(beard, [(X + 9.0, 46.6), (X + 12.0, 46.4), (X + 15.0, 47.8), (X + 9.0, 48.0)])
    sleeve = P.part(SW_SLEEVE)
    P.poly(sleeve, [(X + 1.0, 44.0), (X + 8.0, 45.0), (X + 9.0, 48.0), (X + 1.0, 48.0)])
    hat = P.part(SW_HAT)
    P.poly(hat, [(X + 18.0, 46.8), (X + 23.0, 46.8), (X + 22.4, 42.6), (X + 18.6, 42.6)])
    P.line([(X + 13.0, 47.5), (X + 28.0, 47.5)], 255)
    P.line([(X - 22.0, 47.5), (X - 4.0, 46.5)], 205)   # 떨어진 지팡이
    return P.render()


# ================================================================ 무녀

MK_SKIRT = Mat(26, rim=52, shade=18, inner=120, group="skirt")
MK_SKIRT_BACK = Mat(18, rim=32, shade=12, inner=None, group="skirt")
MK_JACKET = Mat(44, rim=70, shade=30, inner=130, group="jacket")
MK_ARM = Mat(44, rim=70, shade=30, inner=None, group="jacket")
MK_SLEEVE = Mat(50, rim=50, shade=50, inner=140)
MK_SLEEVE_BACK = Mat(22, rim=22, shade=22, inner=None, group="skirt")
MK_LEG = Mat(30, rim=30, shade=30, inner=110)
MK_FACE = Mat(30, rim=30, shade=30, inner=None, group="head")
MK_HAIR = Mat(12, rim=12, shade=12, inner=None, group="head")
MK_HAND = Mat(70, rim=70, shade=70, inner=120)
MK_BRAID = Mat(14, rim=14, shade=14, inner=None, group="braid")
MK_FAN = Mat(70, rim=96, shade=50, inner=170)
MK_PAPER = Mat(100, rim=110, shade=86, inner=190)
MK_BELL = Mat(200, rim=200, shade=200, inner=None, group="bells")

# 머리는 손으로 찍는다. O 윤곽, H 머리카락, k 얼굴, w 흰 눈가리개. 기준점은 얼굴 가운데 (4, 4).
MK_HEAD = [
    "..OOOO...",
    ".OHHHHO..",
    "OHHHHHHO.",
    "OwwwwwwwO",
    "OHHHkkkO.",
    "OHHkkkkkO",
    ".OHkkkkO.",
    "..OkkkO..",
    "...OOO...",
]
MK_HEAD_FWD = [
    "...OOOO..",
    "..OHHHHO.",
    ".OHHHHHHO",
    "OwwwwwwwO",
    "OHHHkkkO.",
    "OHHkkkkkO",
    ".OHkkkkO.",
    "..OkkkO..",
    "...OOO...",
]
MK_HEAD_BACK = [
    ".OOOO....",
    "OHHHHO...",
    "OHHHHHHO.",
    "OwwwwwwwO",
    "OHHHkkkO.",
    "OHHkkkkkO",
    ".OHkkkkO.",
    "..OkkkO..",
    "...OOO...",
]


def mk_pose(**kw):
    p = dict(
        x=0.0, drop=0.0, lean=2.0,
        ff=(1.6, 0.0), bf=(-1.8, 0.0),
        fh=(3.4, 4.6),       # 앞손 (부채)
        bh=(-1.4, 5.6),      # 뒷손 (방울)
        fan="closed",        # "closed", "open", None
        fan_ang=-60.0,       # 부채가 향한 각도 (0=앞, -90=위)
        bells_shake=0.0,     # 방울이 흔들리는 정도
        talisman=False,      # 앞손에 부적
        flare=0.2,           # 치마 뒷자락이 뜨는 정도
        wave=0.0,
        tails=0.3,           # 눈가리개 끈, 댕기, 옷고름이 뒤로 날리는 정도
        sway=0.0,            # 땋은 머리 흔들림 (-1..1)
        tilt=0.0,
        sparks=(),
    )
    p.update(kw)
    return p


def draw_miko(p):
    P = Puppet(FW, FH, light=1)
    X = CX + p["x"]
    hip = (X, 38.2 + p["drop"])
    lean = p["lean"]
    up = from_angle(-90 + lean, 1.0)

    def body(v):
        return rot(v, lean)

    chest = add(hip, up, 4.8)
    neck = add(hip, up, 8.2)
    head = add(hip, up, 11.2)
    sh_f = add(neck, body((0.9, 1.3)))
    sh_b = add(neck, body((-1.4, 1.4)))
    hem_y = min(46.0, hip[1] + 7.6)
    t = p["tails"]
    wv = math.sin(p["wave"])

    def leg(foot, side):
        h = add(hip, (0.8 * side, 0.2))
        ankle = (X + foot[0], GROUND - 1.4 - foot[1])
        knee = ik(h, ankle, 4.8, 4.6, (1.0, 0.15))
        return h, knee, ankle

    legs_f = leg(p["ff"], 1)
    legs_b = leg(p["bf"], -1)
    hand_f = add(sh_f, p["fh"])
    elbow_f = ik(sh_f, hand_f, 3.8, 3.6, (-0.5, 1.0))
    hand_b = add(sh_b, p["bh"])
    elbow_b = ik(sh_b, hand_b, 3.8, 3.6, (-0.6, 1.0))

    # 1. 치마 뒷자락
    back = P.part(MK_SKIRT_BACK)
    fl = p["flare"]
    P.poly(back, [add(chest, body((-2.6, 1.0))), (hip[0] - 1.0, hem_y + 0.4),
                  (hip[0] - 6.2 - 4.2 * fl, hem_y - 0.2 - 2.6 * fl + 0.8 * wv * fl),
                  (hip[0] - 5.0 - 2.0 * fl, hip[1] - 1.0 + 0.5 * wv)])

    # 2. 뒷팔과 방울
    sb = P.part(MK_SLEEVE_BACK)
    _sleeve(P, sb, sb, sh_b, elbow_b, hand_b, drape=2.4, trail=t * 0.8)
    hb = P.part(MK_HAND)
    P.ellipse(hb, hand_b[0], hand_b[1], 1.0, 1.0)
    _bells(P, hand_b, p["bells_shake"])

    # 3. 다리와 꽃신 (치마 밑으로 코만 보인다)
    for parts, mat in ((legs_b, MK_LEG), (legs_f, MK_LEG)):
        h, knee, ankle = parts
        lab = P.part(mat)
        P.capsule(lab, h, knee, 1.5, 1.2)
        P.capsule(lab, knee, ankle, 1.2, 1.0)
        toe = add(ankle, (2.4, 0.6))
        P.poly(lab, [add(ankle, (-1.2, -0.4)), add(ankle, (0.8, -0.5)), add(toe, (0.6, -0.6)), add(toe, (0.2, 0.9)),
                     add(ankle, (-1.2, 1.4))])

    # 4. 치마 (가슴께에서 종 모양으로 퍼진다)
    skirt = P.part(MK_SKIRT)
    open_f = (legs_f[1][0] - X) * 0.35
    open_b = (legs_b[1][0] - X) * 0.25
    P.poly(skirt, [
        add(chest, body((-2.6, -0.6))),
        add(chest, body((2.6, -0.8))),
        add(chest, body((3.4, 1.6))),
        add(hip, body((4.4, 0.4))),
        (hip[0] + 5.8 + max(open_f, -1.0), hem_y - 0.2),
        (hip[0] + 1.0 + open_f * 0.4, hem_y + 0.5),
        (hip[0] - 5.2 + min(open_b, 1.0), hem_y + 0.1),
        add(hip, body((-4.2, 0.2))),
        add(chest, body((-3.2, 1.6))),
    ])

    # 5. 저고리 (짧은 윗옷)
    jacket = P.part(MK_JACKET)
    P.poly(jacket, [
        add(neck, body((-2.0, 0.4))),
        add(neck, body((1.6, 0.3))),
        add(neck, body((2.9, 1.6))),
        add(chest, body((3.0, 0.4))),
        add(chest, body((2.2, 1.2))),
        add(chest, body((-2.8, 1.0))),
        add(neck, body((-2.9, 1.6))),
    ])

    # 6. 앞팔 (저고리 소매)
    upper = P.part(MK_ARM)
    sf = P.part(MK_SLEEVE)
    _sleeve(P, upper, sf, sh_f, elbow_f, hand_f, drape=2.8, trail=t * 1.2)
    hf = P.part(MK_HAND)
    P.ellipse(hf, hand_f[0], hand_f[1], 1.1, 1.1)

    # 7. 머리: 머리카락, 얼굴, 흰 눈가리개 (손으로 찍은 그림)
    hair = P.part(MK_HAIR)
    face = P.part(MK_FACE)
    look = lean * 0.5 + p["tilt"]
    head_map = MK_HEAD_FWD if look >= 8.0 else (MK_HEAD_BACK if look <= -5.0 else MK_HEAD)
    hx, hy = int(math.floor(head[0] + 0.5)) - 4, int(math.floor(head[1] + 0.5)) - 4
    P.stamp(head_map, hx, hy, {"O": (hair, 255), "H": (hair, None), "k": (face, None), "w": (face, 235)})
    # 땋아 내린 머리와 끝의 댕기
    braid = P.part(MK_BRAID)
    sway = p["sway"]
    nape = (hx + 1.5, hy + 6.5)
    prev = nape
    for k in range(1, 4):
        pt = add(nape, (-0.5 * k - sway * 0.5 * k - t * 0.9 * k, 1.6 * k - t * 0.5 * k))
        P.capsule(braid, prev, pt, 0.9, 0.8)
        prev = pt
    ribbon = add(prev, (-0.6 - t * 1.6, 1.6 - t * 0.6))
    P.line([prev, ribbon, add(ribbon, (-1.0 - t, 1.2 - t * 0.6))], 200)
    # 눈가리개 끈이 뒤로 날린다
    knot = (hx + 0.5, hy + 3.5)
    tail = 3.5 + t * 3.0
    P.line([knot, add(knot, (-tail * 0.55, 0.9 - t * 0.6 + 0.5 * wv)), add(knot, (-tail, 2.0 - t * 1.4 - 0.4 * wv))], 215)

    # 8. 부채 / 부적
    if p["fan"] == "closed":
        tip = add(hand_f, from_angle(p["fan_ang"], 5.6))
        P.line([add(hand_f, from_angle(p["fan_ang"], -1.0)), tip], 205)
        P.dot(tip[0], tip[1], 255)
    elif p["fan"] == "open":
        _fan_open(P, hand_f, p["fan_ang"])
    if p["talisman"]:
        tal = P.part(MK_PAPER)
        c = add(hand_f, (1.6, -1.4))
        P.poly(tal, [add(c, (-1.0, -2.6)), add(c, (1.4, -2.4)), add(c, (1.2, 2.6)), add(c, (-1.2, 2.4))])
        P.line([add(c, (0.0, -1.4)), add(c, (0.1, 1.4))], 30, clip=tal)

    # 9. 옷고름 (가슴에 맨 긴 고름)
    go = add(chest, body((2.4, -0.4)))
    P.line([go, add(go, (-0.4 - t * 1.4, 3.0)), add(go, (-1.0 - t * 3.6, 6.2 - t * 1.8 + 0.5 * wv))], 140)

    for sx, sy in p["sparks"]:
        P.dot(X + sx, sy, 255)
    return P.render()


def _bells(P, hand, shake):
    """무구 방울: 손잡이 위에 작은 방울이 송이로 달렸다."""
    top = add(hand, (0.0, -2.2))
    P.line([hand, top], 170)
    bell = P.part(MK_BELL)
    for k, (dx, dy) in enumerate(((-1.3, -0.4), (0.0, -1.5), (1.3, -0.4))):
        j = shake * (1.0 if k % 2 == 0 else -1.0)
        P.ellipse(bell, top[0] + dx + j, top[1] + dy + abs(j) * 0.3, 0.85, 0.85)


def _fan_open(P, hand, ang):
    """펼친 부채: 손을 사북으로 반원이 퍼진다."""
    fan = P.part(MK_FAN)
    pts = [hand]
    for k in range(9):
        a = ang - 70.0 + 140.0 * k / 8
        pts.append(add(hand, from_angle(a, 7.0)))
    P.poly(fan, pts)
    for a in (ang - 35.0, ang, ang + 35.0):
        P.line([add(hand, from_angle(a, 1.6)), add(hand, from_angle(a, 6.0))], 130, clip=fan)


def miko_frames():
    rows = {}
    idle = []
    for i in range(6):
        ph = cycle(i, 6)
        idle.append(mk_pose(drop=0.3 + 0.3 * math.sin(ph), tails=0.25 + 0.12 * math.sin(ph + 0.8), wave=ph,
                            sway=0.3 * math.sin(ph), fh=(3.4, 4.6 + 0.3 * math.sin(ph))))
    rows["idle"] = idle

    walk = []
    for i in range(8):
        ph = cycle(i, 8)
        s, c = math.sin(ph), math.cos(ph)
        walk.append(mk_pose(
            lean=4.0, drop=0.5 * abs(s) - 0.2,
            ff=(3.0 * s + 0.4, max(0.0, 1.4 * c)), bf=(-3.0 * s + 0.4, max(0.0, -1.4 * c)),
            fh=(3.2 + 0.8 * c, 4.4), bh=(-1.6 - 1.0 * c, 5.2), flare=0.35 + 0.1 * s, wave=ph * 2,
            tails=0.5, sway=0.5 * s, bells_shake=0.4 * s))
    rows["walk"] = walk

    run = []
    for i in range(8):
        ph = cycle(i, 8)
        s, c = math.sin(ph), math.cos(ph)
        run.append(mk_pose(
            lean=14.0, drop=0.9 + 0.7 * abs(s), x=1.0,
            ff=(5.2 * s + 0.8, max(0.0, 2.6 * c)), bf=(-5.2 * s + 0.8, max(0.0, -2.6 * c)),
            fh=(3.0 + 1.2 * c, 3.2), bh=(-3.2 - 1.2 * c, 3.6), fan_ang=-20.0, flare=0.85 + 0.15 * s,
            wave=ph * 2, tails=1.0, sway=-0.8 + 0.3 * s, bells_shake=0.8 * s))
    rows["run"] = run

    rows["jump"] = [
        mk_pose(lean=6.0, drop=-0.4, ff=(2.4, 3.0), bf=(-2.8, 1.2), fh=(3.6, 2.0), bh=(-2.8, 3.0), flare=0.1,
                tails=-0.2, sway=0.6, fan_ang=-80.0),
        mk_pose(lean=4.0, drop=0.4, ff=(2.8, 3.4), bf=(-2.0, 2.4), fh=(4.0, 1.4), bh=(-3.2, 2.0), flare=0.4,
                tails=0.5, sway=0.0, fan_ang=-50.0, wave=2.0),
        mk_pose(lean=0.0, drop=-0.4, ff=(2.0, 0.8), bf=(-2.0, 1.6), fh=(4.0, 0.6), bh=(-3.6, 0.6), flare=0.75,
                tails=1.0, sway=-0.6, fan_ang=-30.0, wave=3.0),
    ]

    # 부채 치기: 뒤로 젖혔다가 펼치며 앞으로 휘두른다
    rows["attack"] = [
        mk_pose(lean=-2.0, drop=0.6, fh=(-1.6, 1.0), fan="closed", fan_ang=-150.0, bh=(-0.6, 5.0), tails=0.2),
        mk_pose(lean=4.0, drop=0.8, ff=(3.0, 0.0), fh=(2.0, -2.6), fan="open", fan_ang=-100.0, tails=0.4),
        mk_pose(lean=10.0, drop=1.0, ff=(3.6, 0.0), fh=(6.0, 0.4), fan="open", fan_ang=-10.0, tails=0.8,
                flare=0.5, sway=-0.4),
        mk_pose(lean=10.0, drop=1.2, ff=(3.6, 0.0), fh=(5.6, 3.0), fan="open", fan_ang=40.0, tails=0.8,
                flare=0.5, sway=-0.6),
        mk_pose(lean=6.0, drop=0.9, ff=(3.0, 0.0), fh=(4.4, 4.2), fan="closed", fan_ang=60.0, tails=0.5, flare=0.35),
        mk_pose(lean=3.0, drop=0.4, fh=(3.6, 4.4), fan="closed", fan_ang=-40.0, tails=0.3),
    ]

    # 막기: 부적을 앞으로 내민다
    rows["block"] = [
        mk_pose(lean=-3.0, drop=0.8, ff=(2.6, 0.0), bf=(-3.0, 0.0), fh=(5.6, -0.4), fan=None, talisman=True,
                tails=0.1, sway=0.4),
        mk_pose(lean=-5.0, drop=1.4, ff=(2.6, 0.0), bf=(-3.4, 0.0), fh=(6.0, -0.8), fan=None, talisman=True,
                tails=-0.1, sway=0.6),
    ]

    # 기도(0번)와 정화: 방울을 높이 들고 흔들며 부채를 펼쳐 한 바퀴
    rows["special"] = [
        mk_pose(lean=6.0, drop=1.4, fh=(2.4, 1.2), bh=(2.0, 1.0), fan="closed", fan_ang=-80.0, tails=0.2),
        mk_pose(lean=-4.0, drop=0.2, fh=(3.0, -4.6), bh=(-2.0, -4.8), fan="open", fan_ang=-90.0, bells_shake=1.0,
                tails=0.6, flare=0.4),
        mk_pose(lean=-6.0, drop=-0.2, fh=(4.6, -3.4), bh=(-3.6, -3.6), fan="open", fan_ang=-60.0, bells_shake=-1.0,
                tails=1.0, flare=0.9, sway=-0.8),
        mk_pose(lean=-4.0, drop=0.0, fh=(5.0, -1.6), bh=(-4.4, -2.0), fan="open", fan_ang=-30.0, bells_shake=1.0,
                tails=0.9, flare=0.8, sway=0.8),
        mk_pose(lean=0.0, drop=0.6, fh=(4.0, 2.0), bh=(-2.6, 1.0), fan="closed", fan_ang=-50.0, bells_shake=-0.5,
                tails=0.5, flare=0.4),
        mk_pose(lean=2.0, drop=0.3, fh=(3.4, 4.0), bh=(-1.6, 5.0), fan="closed", fan_ang=-55.0, tails=0.3),
    ]

    rows["hurt"] = [
        mk_pose(lean=-14.0, drop=0.4, x=-1.0, fh=(2.0, 1.6), bh=(-2.6, 2.4), tails=-0.4, sway=1.0, tilt=-10.0,
                fan_ang=-120.0),
        mk_pose(lean=-8.0, drop=1.0, x=-1.0, fh=(3.0, 3.6), bh=(-2.0, 4.4), tails=-0.2, sway=0.6, tilt=-6.0),
    ]
    rows["down"] = [
        mk_pose(lean=18.0, drop=3.8, fh=(4.0, 5.0), bh=(-0.6, 5.0), tails=0.0, sway=0.4, tilt=8.0),
        mk_pose(lean=36.0, drop=6.2, fh=(5.0, 6.0), bh=(1.0, 6.0), tails=-0.2, sway=1.0, tilt=14.0),
        None,
    ]

    # 방울 울리기: 뒷손을 머리 위로 들어 흔든다
    rows["tap"] = [
        mk_pose(lean=0.0, drop=0.2, bh=(-1.6, -2.0), bells_shake=0.4, tails=0.3),
        mk_pose(lean=-3.0, drop=0.0, bh=(-1.0, -5.2), bells_shake=1.2, tails=0.5,
                sparks=((-4.0, 25.0), (-7.0, 23.5), (-1.5, 23.0))),
        mk_pose(lean=-2.0, drop=0.1, bh=(-1.4, -4.6), bells_shake=-1.2, tails=0.6),
        mk_pose(lean=0.0, drop=0.2, bh=(-1.6, -1.0), bells_shake=0.5, tails=0.4),
    ]

    sneak = []
    for i in range(8):
        ph = cycle(i, 8)
        s, c = math.sin(ph), math.cos(ph)
        sneak.append(mk_pose(
            lean=12.0, drop=2.4 + 0.3 * abs(s),
            ff=(2.4 * s + 1.0, max(0.0, 0.8 * c)), bf=(-2.4 * s + 0.6, max(0.0, -0.8 * c)),
            fh=(3.0, 4.6), bh=(-0.6, 4.6), flare=0.2, wave=ph, tails=0.2, sway=0.2 * s))
    rows["sneak"] = sneak

    out = []
    for name in ROWS:
        out.append([draw_miko_lying() if pz is None else draw_miko(pz) for pz in rows[name]])
    return out


def draw_miko_lying():
    """쓰러져 누운 모습. 부채가 손에서 빠져 옆에 떨어졌다."""
    P = Puppet(FW, FH, light=1)
    X = CX
    skirt = P.part(MK_SKIRT)
    P.poly(skirt, [(X - 13.0, 48.0), (X - 11.0, 44.4), (X - 2.0, 43.6), (X + 2.0, 45.0), (X + 2.0, 48.0)])
    jacket = P.part(MK_JACKET)
    P.poly(jacket, [(X + 1.0, 44.0), (X + 6.0, 43.8), (X + 7.0, 48.0), (X + 0.0, 48.0)])
    face = P.part(MK_FACE)
    P.ellipse(face, X + 9.6, 45.6, 2.4, 2.3)
    hair = P.part(MK_HAIR)
    P.poly(hair, [(X + 8.0, 43.4), (X + 11.0, 43.2), (X + 12.4, 44.6), (X + 9.0, 44.6), (X + 7.6, 46.4)])
    P.line([(X + 7.4, 44.0), (X + 3.0, 47.0), (X - 2.0, 47.4)], 120)      # 풀린 머리
    P.line([(X + 8.0, 44.6), (X + 12.0, 44.8)], 235)                      # 눈가리개
    P.line([(X + 16.0, 47.5), (X + 21.0, 46.8)], 205)                     # 떨어진 부채
    return P.render()


# ================================================================ 내보내기

def build():
    sw = sheet(swordsman_frames(), FW, FH, COLS)
    sw.save(out_path("sprites", "swordsman.png"))
    mk = sheet(miko_frames(), FW, FH, COLS)
    mk.save(out_path("sprites", "miko.png"))
    return sw, mk


if __name__ == "__main__":
    import sys
    sw, mk = build()
    if len(sys.argv) > 1:
        preview(sw, sys.argv[1] + "/swordsman_preview.png", 3)
        preview(mk, sys.argv[1] + "/miko_preview.png", 3)
    print("characters done")
