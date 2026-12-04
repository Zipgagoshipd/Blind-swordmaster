"""이야기 장면의 인물 (눈으로 보는 천연색). 색 인형(tools/cpuppet.py)으로 그린다.

인물마다 한 장. 칸은 64x64, 발바닥 y=62, 몸 중심 x=32, 오른쪽을 본다. 한 줄에 동작 하나 (8칸까지).
  captain     내금위장 (눈을 잃기 전의 검객): 붉은 주립, 남색 철릭, 환도
  guard       내금위 군사: 검은 전립, 청색 철릭, 창
  king        왕: 곤룡포, 익선관
  king_armor  싸움에 나선 왕: 두정갑, 투구
  hero        눈먼 검객 (정수를 마신 뒤): 갓, 잿빛 도포, 죽장검
  elder       노인: 흰 두루마기, 굽은 지팡이
  elder_ink   노인의 먹선 그림 (소리로만 보이는 장면)
  daewang_true 노인의 참모습, 대왕 요괴: 아홉 꼬리 여우 (칸 128x120, 발바닥 y=118)
줄 순서는 scripts/story/story_cast.gd 의 동작표와 같다.

실행: python3 tools/gen_story_people.py [미리보기 폴더]
"""
import math
import os
import sys

from PIL import Image

from art_common import out_path
from cpuppet import CMat, CPuppet, mix, rgb, sheet
from puppet import add, from_angle, ik, preview, rot

FW, FH = 64, 64
CX, GROUND = 32.0, 62.0
COLS = 8


def cycle(i, n, shift=0.0):
    return math.tau * (i / n + shift)


# ================================================================ 색

SKIN = CMat("#e6ad84", light="#f6cba2", dark="#bd7d58", line="#5a2f22", group="head")
SKIN_HAND = CMat("#e6ad84", light="#f6cba2", dark="#bd7d58", line="#5a2f22")
SKIN_OLD = CMat("#d9a07c", light="#ecbd98", dark="#a8704f", line="#55301f", group="head")
HAIR = CMat("#211c22", light="#3d3640", dark="#151116", line="#0a080b", group="head")
WHITE_HAIR = CMat("#e8e4dc", light="#ffffff", dark="#b9b2a6", line="#6b655c", group="head")

NAVY = CMat("#2c3d6b", light="#4a62a0", dark="#1c2547", line="#0d1126", group="robe")
NAVY_BACK = CMat("#1f2b4f", light="#2c3d6b", dark="#151c36", line="#0a0d1d", group="robe")
TEAL = CMat("#2f5a6e", light="#4d8399", dark="#1e3c4b", line="#0c1a22", group="robe")
TEAL_BACK = CMat("#22414f", light="#2f5a6e", dark="#172d38", line="#091419", group="robe")
ROYAL = CMat("#c0262b", light="#e8563f", dark="#841822", line="#3c060d", group="robe")
ROYAL_BACK = CMat("#8f1a22", light="#b0262b", dark="#64111a", line="#300509", group="robe")
CRIMSON = CMat("#9c2027", light="#c63c34", dark="#681419", line="#30060a", group="robe")
CRIMSON_BACK = CMat("#701419", light="#8e1d23", dark="#4c0d11", line="#240407", group="robe")
ASH = CMat("#b7b4ab", light="#dedbd2", dark="#86837c", line="#3c3a37", group="robe")
ASH_BACK = CMat("#8f8c85", light="#a9a69e", dark="#6b6964", line="#2e2d2a", group="robe")
WHITE_ROBE = CMat("#e2ddd0", light="#fbf8f0", dark="#b0a998", line="#58534a", group="robe")
WHITE_BACK = CMat("#bdb7a9", light="#d6d0c2", dark="#948e80", line="#4a463e", group="robe")

BOOT = CMat("#26232a", light="#46424d", dark="#16141a", line="#09080b")
TROUSER = CMat("#ddd6c4", light="#f4efe2", dark="#ada593", line="#55503f")
LEG_WRAP = CMat("#d8d2c2", light="#f0ebde", dark="#a8a090", line="#4f4b40")
STRAW = CMat("#c49a52", light="#e0bd74", dark="#93703a", line="#4a3518")

RED_HAT = CMat("#b52a26", light="#e05a3c", dark="#771a1b", line="#360809", group="hat")
BLACK_HAT = CMat("#25232b", light="#4a4652", dark="#15131a", line="#07060a", group="hat")
GAT = CMat("#2b2a30", light="#57545e", dark="#1a191e", line="#09090c", group="hat")
HELMET = CMat("#3a3438", light="#6a6066", dark="#241f23", line="#0c0a0c", group="hat")
FLAP = CMat("#9c2027", light="#c63c34", dark="#681419", line="#30060a")

GOLD = (232, 184, 74)
GOLD_LIGHT = (255, 226, 140)
GOLD_DARK = (160, 112, 34)
JADE = (126, 196, 170)
STEEL = (206, 216, 226)
STEEL_DARK = (118, 132, 150)
WOOD = (122, 82, 50)
WOOD_DARK = (78, 50, 30)
BAMBOO = (196, 170, 96)
BAMBOO_DARK = (128, 104, 52)
FEATHER = (246, 244, 236)
TASSEL = (214, 46, 40)
FLAME = [(255, 246, 196), (255, 206, 92), (244, 128, 40), (196, 60, 28)]
EYE = (34, 22, 26)
BROW = (40, 30, 30)
LIP = (150, 72, 62)

# ================================================================ 머리 (오른쪽을 본다)
# k 살갗  h 머리카락  w 흰 머리/수염  e 눈  b 눈썹  m 입  n 콧방울 그늘  s 수염(검은)
# 기준점은 머리 한가운데 (4, 6).

HEAD_YOUNG = [
    "...hhhhh...",
    "..hhhhhhhh.",
    ".hhhhhhhhhk",
    ".hhhhhhkkkk",
    "hhhhhhkkbbkk",
    "hhhhhkkkkekk",
    "hhhhrkkkkkkkk",
    ".hhhrkkkkkkn.",
    ".hhhkkkkkkm.",
    "..hhkkkkkkk.",
    "...kkkkkkk..",
    "....kkkkk...",
]
HEAD_MUSTACHE = [
    "...hhhhh...",
    "..hhhhhhhh.",
    ".hhhhhhhhhk",
    ".hhhhhhkkkk",
    "hhhhhhkkbbkk",
    "hhhhhkkkkekk",
    "hhhhrkkkkkkkk",
    ".hhhrkkkkkkn.",
    ".hhhkkkksssss",
    "..hhkkkkkkk.",
    "...kkkkkss..",
    "....kkkkk...",
]
HEAD_KING = [
    "...hhhhh...",
    "..hhhhhhhh.",
    ".hhhhhhhhhk",
    ".hhhhhhkkkk",
    "hhhhhhkkbbkk",
    "hhhhhkkkkekk",
    "hhhhrkkkkkkkk",
    ".hhhrkkkkkkn.",
    ".hhhkkkksssss",
    "..hhkkkkkkk.",
    "...kkkkssss.",
    "....kkssss..",
    ".......sss..",
    "........s...",
]
HEAD_ELDER = [
    "...wwwww...",
    "..wwwwwwww.",
    ".wwwwwwwwwk",
    ".wwwwwwkkkk",
    "wwwwwwkkwwkk",
    "wwwwwkkkkekk",
    "wwwwrkkkkkkkk",
    ".wwwrkkkkkkn.",
    ".wwwkkkwwwwww",
    "..wwkkwwwwwww",
    "...kwwwwwwww.",
    "....wwwwwwww.",
    "....wwwwwww..",
    ".....wwwwww..",
    "......wwww...",
    ".......ww....",
]


# ================================================================ 자세

def pose(**kw):
    p = dict(
        x=0.0,            # 몸 전체를 옆으로
        drop=0.0,         # 엉덩이를 낮춘 정도
        lean=3.0,         # 상체 기울기 (도, 앞으로 +)
        ff=(2.0, 0.0),    # 앞발 (엉덩이에서 x, 들린 높이)
        bf=(-2.5, 0.0),   # 뒷발
        fk=None,          # 앞무릎을 손으로 정할 때 (엉덩이에서)
        bk=None,          # 뒷무릎
        fh=(4.6, 8.4),    # 앞손 (앞어깨에서)
        bh=(-1.4, 8.6),   # 뒷손 (뒷어깨에서)
        look=0.0,         # 고개 숙임 (도, 아래 +)
        eyes="open",      # open / closed / shut (질끈)
        mouth=False,      # 입을 벌림
        blade=None,       # 뽑은 칼 (각도, 길이) 앞손에서
        cane=None,        # 지팡이 (각도) 앞손에 쥐고 끝이 땅에
        spear=None,       # 창 (각도) 뒷손에
        torch=None,       # 횃불 불꽃 위상 (뒷손에)
        sheath=True,      # 허리에 찬 칼집
        flap=0.0,         # 자락 날림 0..1
        wave=0.0,
        hands_to_face=False,
    )
    p.update(kw)
    return p


class Spec:
    """인물의 옷차림"""

    def __init__(self, robe, robe_back, head, hat, hem, sleeve_drape, belt, legs="boot", skin=SKIN,
                 armor=False, royal=False, collar=None, beard=None):
        self.robe, self.robe_back = robe, robe_back
        self.head, self.hat = head, hat
        self.hem = hem                    # 자락 끝 높이 (발바닥에서 위로)
        self.sleeve_drape = sleeve_drape  # 소매 자락이 처지는 정도
        self.belt = belt                  # 허리띠 색 (None 이면 없음)
        self.legs = legs                  # boot / wrap (행전과 짚신)
        self.skin = skin
        self.armor = armor
        self.royal = royal
        self.collar = collar


SPECS = {
    "captain": Spec(NAVY, NAVY_BACK, HEAD_YOUNG, "jurip", hem=7.0, sleeve_drape=2.6, belt=(196, 40, 40)),
    "guard": Spec(TEAL, TEAL_BACK, HEAD_MUSTACHE, "jeollip", hem=7.0, sleeve_drape=2.2, belt=(40, 34, 40)),
    "king": Spec(ROYAL, ROYAL_BACK, HEAD_KING, "ikseon", hem=2.4, sleeve_drape=4.2, belt=None, royal=True),
    "king_armor": Spec(CRIMSON, CRIMSON_BACK, HEAD_KING, "helmet", hem=8.5, sleeve_drape=1.2, belt=GOLD, armor=True),
    "hero": Spec(ASH, ASH_BACK, HEAD_YOUNG, "gat", hem=6.0, sleeve_drape=3.6, belt=(70, 64, 80), legs="wrap"),
    "elder": Spec(WHITE_ROBE, WHITE_BACK, HEAD_ELDER, "topknot", hem=2.2, sleeve_drape=3.8, belt=None, legs="wrap",
                  skin=SKIN_OLD),
}


# ================================================================ 그리기

def draw_person(kind, p, gray=False):
    sp = SPECS[kind]
    P = CPuppet(FW, FH, light=1, gray=gray)
    X = CX + p["x"]
    hip = (X, 47.0 + p["drop"])
    lean = p["lean"]
    up = from_angle(-90 + lean, 1.0)

    def body(v):
        return rot(v, lean)

    chest = add(hip, up, 6.5)
    neck = add(hip, up, 12.6)
    head = add(hip, up, 16.2)
    head = (head[0] + p["look"] * 0.06, head[1] + abs(p["look"]) * 0.03)
    sh_f = add(neck, body((1.2, 1.8)))
    sh_b = add(neck, body((-1.8, 1.9)))
    hem_y = min(GROUND - sp.hem, hip[1] + 15.0)

    def leg(foot, knee_at, side):
        h = add(hip, (0.9 * side, 0.4))
        ankle = (X + foot[0], GROUND - 1.8 - foot[1])
        if knee_at is not None:
            knee = add(hip, knee_at)
        else:
            knee = ik(h, ankle, 7.8, 7.4, (1.0, 0.1))
        return h, knee, ankle

    legs_f = leg(p["ff"], p["fk"], 1)
    legs_b = leg(p["bf"], p["bk"], -1)
    if p["hands_to_face"]:
        face = add(head, (3.0, 1.5))
        hand_f, hand_b = add(face, (0.5, 0.5)), add(face, (-0.6, 1.8))
    else:
        hand_f = add(sh_f, p["fh"])
        hand_b = add(sh_b, p["bh"])
    elbow_f = ik(sh_f, hand_f, 5.4, 5.0, (-0.4, 1.0))
    elbow_b = ik(sh_b, hand_b, 5.4, 5.0, (-0.6, 1.0))
    wv = math.sin(p["wave"])

    # 1. 뒷자락 (뒤로 날리는 옷자락)
    back = P.part(sp.robe_back)
    waist_b = add(chest, body((-3.4, 2.6)))
    flap = p["flap"]
    tip = (hip[0] - 6.6 - 5.0 * flap, hem_y - 0.4 - 3.0 * flap + 0.8 * wv * flap)
    P.poly(back, [waist_b, add(waist_b, (2.0, 0.0)), (hip[0] - 1.0, hem_y + 0.3), tip,
                  (hip[0] - 5.4 - 2.6 * flap, (waist_b[1] + hem_y) * 0.5 + 0.5 * wv)])

    # 2. 뒷팔과 뒷손, 뒷손에 든 것
    sb = P.part(sp.robe_back)
    _arm(P, sb, sb, sh_b, elbow_b, hand_b, sp.sleeve_drape * 0.8, armor=sp.armor)
    hb = P.part(SKIN_HAND)
    P.ellipse(hb, hand_b[0], hand_b[1], 1.3, 1.3)
    if p["spear"] is not None:
        _spear(P, hand_b, p["spear"])

    # 3. 다리
    for parts, front in ((legs_b, False), (legs_f, True)):
        _leg(P, sp, parts, front)

    # 4. 몸판과 치마
    robe = P.part(sp.robe)
    open_f = (legs_f[1][0] - X) * 0.35
    open_b = (legs_b[1][0] - X) * 0.25
    flare = 1.6 if sp.hem > 5 else 0.6
    outline = [
        add(neck, body((-2.8, 0.5))),
        add(neck, body((2.2, 0.3))),
        add(neck, body((4.4, 2.0))),
        add(chest, body((5.0, 0.8))),
        add(hip, body((4.8, -1.6))),
        (hip[0] + 5.6 + flare + max(open_f, -1.0), hem_y - 0.2),
        (hip[0] + 1.4 + open_f * 0.4, hem_y + 0.6),
        (hip[0] - 5.0 - flare + min(open_b, 1.0), hem_y + 0.2),
        add(hip, body((-4.8, -1.2))),
        add(chest, body((-4.8, 0.8))),
        add(neck, body((-4.4, 2.0))),
    ]
    P.poly(robe, outline)
    waist = add(hip, body((0.0, -2.2)))
    # 치마 주름 (철릭은 촘촘하게, 긴 옷은 성기게)
    step = 1.6 if sp.hem > 5 else 2.6
    fold = sp.robe.dark
    k = -4.0
    while k <= 5.0:
        top = (waist[0] + k * 0.6, waist[1] + 2.6)
        bot = (hip[0] + k * (1.0 + flare * 0.18) + open_f * 0.2, hem_y - 0.6)
        P.line([top, bot], fold, clip=robe)
        k += step
    # 깃: 곧은 깃 (철릭, 도포, 두루마기) 또는 둥근 깃 (곤룡포)
    if sp.royal:
        P.line([add(neck, body((-1.6, 0.4))), add(neck, body((0.6, 1.4))), add(neck, body((2.4, 0.9)))],
               (238, 232, 214), clip=robe)
        _roundel(P, add(chest, body((1.6, -0.6))))
    elif sp.armor:
        _studs(P, robe, neck, hip, hem_y, body)
    else:
        P.line([add(neck, body((-2.0, 0.6))), add(neck, body((0.6, 1.6))), add(neck, body((2.2, 3.4))),
                add(chest, body((2.6, 0.6)))], (236, 230, 216), clip=robe)
    # 허리띠
    if sp.belt is not None:
        _belt(P, robe, waist, body, sp.belt, sp)
    if sp.royal:
        _jade_belt(P, waist, body)
    if p["sheath"] and kind in ("captain", "guard", "king_armor"):
        _sheath(P, waist, body)

    # 5. 앞팔과 앞손
    upper = P.part(sp.robe)
    sf = P.part(CMat(sp.robe.base, sp.robe.light, sp.robe.dark, sp.robe.line))
    _arm(P, upper, sf, sh_f, elbow_f, hand_f, sp.sleeve_drape, armor=sp.armor)
    if sp.armor:
        _shoulder_guard(P, sh_f, body)
    hf = P.part(SKIN_HAND)
    P.ellipse(hf, hand_f[0], hand_f[1], 1.3, 1.3)

    # 6. 머리와 모자
    _head(P, sp, head, p)

    # 7. 손에 든 것 (앞)
    if p["blade"] is not None:
        ang, length = p["blade"]
        P.line([add(hand_f, from_angle(ang, -3.0)), hand_f], (60, 36, 30))
        P.dot(hand_f[0] + math.cos(math.radians(ang)) * 0.9, hand_f[1] + math.sin(math.radians(ang)) * 0.9, GOLD)
        tip = add(hand_f, from_angle(ang, length))
        P.line([add(hand_f, from_angle(ang, 1.5)), tip], STEEL)
        P.line([add(hand_f, from_angle(ang, 2.0)), add(tip, from_angle(ang + 90, 0.0))], STEEL)
    if p["cane"] is not None:
        _cane(P, hand_f, p["cane"], kind)
    if p["torch"] is not None:
        _torch(P, hand_f, p["torch"])
    return P.render()


def _arm(P, upper, fore, sh, elbow, hand, drape, armor=False):
    """팔과 넓은 소매. 위팔은 몸판과 한 덩어리, 팔뚝 밑으로 소매 자락이 처진다."""
    P.capsule(upper, sh, elbow, 2.2, 1.9)
    d = (hand[0] - elbow[0], hand[1] - elbow[1])
    n = math.hypot(*d) or 1.0
    ux, uy = d[0] / n, d[1] / n
    px, py = -uy, ux
    if py < 0 or (abs(py) < 1e-3 and px > 0):
        px, py = -px, -py
    cuff = add(hand, (-ux * 1.3, -uy * 1.3))
    P.capsule(fore, elbow, cuff, 1.9, 2.1 if not armor else 1.6)
    if drape > 0.5:
        mid = (elbow[0] + (cuff[0] - elbow[0]) * 0.45, elbow[1] + (cuff[1] - elbow[1]) * 0.45)
        P.poly(fore, [
            add(elbow, (px * 1.5, py * 1.5)),
            add(cuff, (px * 1.9, py * 1.9)),
            add(cuff, (0.0, max(drape, py * 1.9 + 0.5))),
            add(mid, (0.0, max(drape * 0.8, py * 1.7))),
        ])


def _leg(P, sp, parts, front):
    h, knee, ankle = parts
    if sp.legs == "wrap":
        mat = LEG_WRAP if front else CMat(LEG_WRAP.dark, LEG_WRAP.base, LEG_WRAP.dark, LEG_WRAP.line)
        foot_mat = STRAW if front else CMat(STRAW.dark, STRAW.base, STRAW.dark, STRAW.line)
    else:
        mat = BOOT if front else CMat(BOOT.dark, BOOT.base, BOOT.dark, BOOT.line)
        foot_mat = None
    lab = P.part(mat)
    P.capsule(lab, h, knee, 2.0, 1.7)
    P.capsule(lab, knee, ankle, 1.6, 1.3)
    toe = add(ankle, (3.0, 1.0))
    foot = P.part(foot_mat) if foot_mat is not None else lab
    P.poly(foot, [add(ankle, (-1.5, -0.6)), add(ankle, (1.0, -0.8)), add(toe, (0.6, 0.2)), add(toe, (0.4, 1.3)),
                  add(ankle, (-1.6, 1.8))])


def _belt(P, robe, waist, body, col, sp):
    a, b = add(waist, body((-4.4, 0.0))), add(waist, body((4.6, 0.0)))
    P.line([a, b], col, clip=robe)
    if sp.hem > 6.5:
        # 철릭의 넓은 띠는 두 줄
        P.line([add(a, (0, 1)), add(b, (0, 1))], mix(col, (0, 0, 0), 0.3), clip=robe)
    if not sp.armor:
        # 매듭과 늘어진 술
        knot = add(waist, body((4.0, 0.6)))
        P.dot(knot[0], knot[1], col)
        P.line([knot, add(knot, (0.6, 5.0))], col)
        P.line([add(knot, (-0.6, 0.8)), add(knot, (-0.4, 5.6))], mix(col, (0, 0, 0), 0.25))


def _jade_belt(P, waist, body):
    """곤룡포의 옥대: 몸에서 둥글게 떠 있는 띠"""
    band = P.part(CMat((54, 40, 46), light=(90, 72, 80), dark=(30, 22, 28), line=(14, 8, 12)))
    a = add(waist, body((-6.0, 0.2)))
    b = add(waist, body((6.2, -0.4)))
    P.poly(band, [a, b, add(b, (0.0, 1.8)), add(a, (0.0, 2.0))])
    for t in (0.2, 0.45, 0.7, 0.9):
        x = a[0] + (b[0] - a[0]) * t
        y = a[1] + (b[1] - a[1]) * t + 0.9
        P.dot(x, y, JADE if t != 0.45 else GOLD)


def _roundel(P, at):
    """가슴의 금실 용 무늬 (보)"""
    disc = P.part(CMat((214, 160, 58), light=GOLD_LIGHT, dark=GOLD_DARK, line=(110, 60, 20)))
    P.ellipse(disc, at[0], at[1], 2.6, 2.6)
    P.dot(at[0], at[1], (178, 40, 40))
    P.dot(at[0] - 1, at[1] + 1, (178, 40, 40))


def _studs(P, robe, neck, hip, hem_y, body):
    """두정갑: 촘촘히 박은 금빛 못"""
    top = add(neck, body((0.0, 2.6)))
    for row in range(9):
        y = top[1] + row * 2.2
        if y > hem_y - 1.0:
            break
        for col in range(-3, 4):
            x = hip[0] + col * 2.2 + (row % 2) * 1.1 + (y - hip[1]) * -0.02
            P.line([(x, y), (x, y)], GOLD, clip=robe)


def _shoulder_guard(P, sh, body):
    g = P.part(CMat((150, 30, 36), light=(196, 64, 54), dark=(100, 18, 24), line=(44, 6, 10)))
    P.poly(g, [add(sh, body((-2.4, -1.2))), add(sh, body((2.6, -1.4))), add(sh, body((3.2, 2.8))),
               add(sh, body((-2.6, 3.2)))])
    for dx in (-1.2, 1.0):
        P.dot(sh[0] + dx, sh[1] + 1.0, GOLD)


def _sheath(P, waist, body):
    """허리에 찬 환도: 칼자루는 앞으로, 칼집은 뒤로 비스듬히"""
    grip = add(waist, body((3.2, 0.6)))
    P.line([add(grip, (2.6, -1.6)), grip], (54, 34, 28))
    P.dot(grip[0], grip[1], GOLD)
    end = add(grip, (-10.0, 3.6))
    P.line([grip, end], (40, 28, 26))
    P.line([add(grip, (0, 1)), add(end, (0, 1))], (24, 16, 16))
    P.dot(end[0], end[1], GOLD)


def _spear(P, hand, ang):
    """창: 손에서 위아래로 긴 자루, 끝에 날과 붉은 술"""
    d = from_angle(ang, 1.0)
    top = add(hand, d, -22.0)
    bottom = add(hand, d, 12.0)
    P.line([bottom, top], WOOD)
    tip = add(top, d, -4.0)
    P.line([top, tip], STEEL)
    P.dot(top[0], top[1] + 1, TASSEL)
    P.dot(top[0] - 1, top[1] + 2, TASSEL)
    P.dot(top[0] + 1, top[1] + 2, TASSEL)


def _torch(P, hand, phase):
    top = add(hand, (1.4, -9.0))
    P.line([add(hand, (-0.6, 3.0)), top], WOOD_DARK)
    k = math.sin(phase)
    pts = [(0, 0, 0), (0, -1, 1), (-1, -1, 1), (1, -1, 2), (0, -2, 1), (0, -3, 2), (-1, -2, 2), (1, -3 + k, 3),
           (0, -4 + k, 2), (-1, -4, 3)]
    for dx, dy, c in pts:
        P.dot(top[0] + dx, top[1] + dy, FLAME[c])


def _cane(P, hand, ang, kind):
    d = from_angle(90 - ang, 1.0)
    length = (GROUND - 0.6 - hand[1]) / max(d[1], 0.2)
    top = add(hand, d, -4.0)
    bottom = add(hand, d, length)
    if kind == "elder":
        P.line([top, bottom], WOOD)
        P.line([top, add(top, (-1.6, -0.6)), add(top, (-2.4, 0.6))], WOOD)
    else:
        P.line([top, bottom], BAMBOO)
        for t in (0.25, 0.55, 0.85):
            q = add(top, d, (length + 4.0) * t)
            P.dot(q[0], q[1], BAMBOO_DARK)


def _head(P, sp, head, p):
    hx, hy = int(math.floor(head[0] + 0.5)) - 5, int(math.floor(head[1] + 0.5)) - 6
    neck = P.part(sp.skin)
    P.capsule(neck, (head[0] - 0.8, head[1] + 4.0), (head[0] - 1.4, head[1] + 6.8), 1.9)
    face = P.part(sp.skin)
    elder = sp.head is HEAD_ELDER
    hair = P.part(WHITE_HAIR if elder else HAIR)
    beard = P.part(WHITE_HAIR if elder else HAIR)
    legend = {"k": (face, None), "h": (hair, None), "w": (hair, None), "s": (beard, None),
              "e": (face, EYE if p["eyes"] == "open" else None), "b": (face, BROW),
              "m": (face, LIP if not p["mouth"] else (96, 32, 32)), "n": (face, sp.skin.dark),
              "r": (face, sp.skin.dark)}
    P.stamp(sp.head, hx, hy, legend)
    if p["eyes"] != "open":
        # 감은 눈: 가는 선 (질끈 감으면 눈썹까지 찌푸린다)
        P.dot(hx + 8, hy + 5, sp.skin.line)
        P.dot(hx + 9, hy + 5, sp.skin.line)
        if p["eyes"] == "shut":
            P.dot(hx + 9, hy + 4, sp.skin.line)
    if p["mouth"]:
        P.dot(hx + 10, hy + 9, (96, 32, 32))
    _hat(P, sp.hat, hx + 5.5, hy + 2.6)


def _hat(P, kind, cx, brim_y):
    """모자. cx 는 머리 가운데, brim_y 는 이마 위 챙 높이."""
    if kind == "jurip":
        crown = P.part(RED_HAT)
        P.poly(crown, [(cx - 3.4, brim_y + 0.4), (cx - 2.8, brim_y - 5.4), (cx + 3.0, brim_y - 5.4),
                       (cx + 3.6, brim_y + 0.4)])
        brim = P.part(RED_HAT)
        P.poly(brim, [(cx - 9.4, brim_y - 0.2), (cx + 10.0, brim_y - 0.4), (cx + 9.4, brim_y + 1.4),
                      (cx - 9.0, brim_y + 1.6)])
        P.line([(cx - 2.8, brim_y - 1.0), (cx + 3.2, brim_y - 1.0)], (240, 206, 110), clip=crown)
        # 흰 깃(호수): 갓 뒤쪽에서 뒤로 휘어 오른다
        P.line([(cx - 2.6, brim_y - 4.6), (cx - 3.8, brim_y - 7.0), (cx - 5.6, brim_y - 8.4)], FEATHER)
        P.dot(cx - 6.4, brim_y - 8.4, (226, 222, 210))
    elif kind == "jeollip":
        crown = P.part(BLACK_HAT)
        P.ellipse(crown, cx, brim_y - 2.4, 3.8, 3.4)
        brim = P.part(BLACK_HAT)
        P.poly(brim, [(cx - 8.4, brim_y - 1.4), (cx - 6.6, brim_y - 0.2), (cx + 7.2, brim_y - 0.2),
                      (cx + 9.0, brim_y - 1.6), (cx + 8.4, brim_y + 1.2), (cx - 8.0, brim_y + 1.4)])
        for dx, dy in ((0, -6), (-1, -6), (0, -7), (1, -6), (-1, -5), (1, -7)):
            P.dot(cx + dx, brim_y + dy, TASSEL)
        P.dot(cx - 2.6, brim_y - 4.0, (238, 200, 96))
    elif kind == "ikseon":
        back = P.part(BLACK_HAT)
        P.poly(back, [(cx - 5.8, brim_y + 0.6), (cx - 6.0, brim_y - 4.4), (cx - 3.0, brim_y - 5.8),
                      (cx - 2.4, brim_y + 0.6)])
        crown = P.part(BLACK_HAT)
        P.poly(crown, [(cx - 3.8, brim_y + 1.0), (cx - 3.6, brim_y - 4.4), (cx - 1.0, brim_y - 6.2),
                       (cx + 2.6, brim_y - 5.4), (cx + 3.8, brim_y + 0.8)])
        wing = P.part(CMat((40, 38, 46), light=(78, 74, 88), dark=(22, 20, 26), line=(6, 6, 8)))
        P.ellipse(wing, cx - 7.0, brim_y - 7.6, 1.7, 2.8)
        P.line([(cx - 3.4, brim_y - 0.2), (cx + 3.4, brim_y - 0.2)], (226, 186, 80), clip=crown)
    elif kind == "helmet":
        flap = P.part(FLAP)
        P.poly(flap, [(cx - 6.0, brim_y - 0.6), (cx - 1.4, brim_y - 0.2), (cx - 1.6, brim_y + 9.4),
                      (cx - 7.0, brim_y + 8.6)])
        for yy in (2.4, 5.4, 8.0):
            P.dot(cx - 5.0, brim_y + yy, GOLD)
            P.dot(cx - 3.0, brim_y + yy, GOLD)
        bowl = P.part(HELMET)
        P.ellipse(bowl, cx - 0.2, brim_y - 2.2, 4.8, 4.4)
        visor = P.part(HELMET)
        P.poly(visor, [(cx - 4.2, brim_y + 0.2), (cx + 7.0, brim_y - 0.4), (cx + 6.4, brim_y + 1.2),
                       (cx - 3.8, brim_y + 1.6)])
        P.line([(cx - 4.2, brim_y - 1.0), (cx + 4.4, brim_y - 1.2)], GOLD, clip=bowl)
        P.line([(cx, brim_y - 6.4), (cx + 0.2, brim_y - 9.4)], GOLD)
        for dx, dy in ((0, -10), (-1, -10), (1, -10), (-1, -9), (0, -11), (-2, -9), (-1, -8)):
            P.dot(cx + dx + 0.2, brim_y + dy, TASSEL)
    elif kind == "gat":
        crown = P.part(GAT)
        P.poly(crown, [(cx - 3.0, brim_y + 0.4), (cx - 2.6, brim_y - 6.0), (cx + 2.8, brim_y - 6.0),
                       (cx + 3.2, brim_y + 0.4)])
        brim = P.part(GAT)
        P.poly(brim, [(cx - 11.0, brim_y - 0.2), (cx + 11.4, brim_y - 0.4), (cx + 10.8, brim_y + 1.2),
                      (cx - 10.4, brim_y + 1.4)])
        P.line([(cx - 2.4, brim_y - 1.2), (cx + 2.6, brim_y - 1.2)], (96, 92, 104), clip=crown)
    elif kind == "topknot":
        band = P.part(CMat((40, 36, 42), light=(70, 64, 74), dark=(24, 20, 26), line=(8, 6, 10)))
        P.poly(band, [(cx - 4.6, brim_y - 1.6), (cx + 4.4, brim_y - 1.8), (cx + 4.4, brim_y - 0.2),
                      (cx - 4.6, brim_y)])
        knot = P.part(WHITE_HAIR)
        P.ellipse(knot, cx + 0.4, brim_y - 4.0, 1.8, 2.0)


# ================================================================ 동작

def stand(i, n=2, **kw):
    """숨 쉬듯 살짝 오르내리는 선 자세"""
    kw["drop"] = kw.get("drop", 0.0) + math.sin(cycle(i, n)) * 0.4
    return pose(**kw)


def walk(i, n=6, **kw):
    a = cycle(i, n)
    s = math.sin(a)
    lift_f = max(0.0, math.sin(a + math.pi * 0.5)) * 2.2
    lift_b = max(0.0, math.sin(a - math.pi * 0.5)) * 2.2
    base = dict(drop=abs(math.cos(a)) * -0.6 + 0.4, lean=5.0, ff=(3.6 * s + 0.8, lift_f), bf=(-3.6 * s - 0.8, lift_b),
                fh=(4.0 - 2.4 * s, 8.6), bh=(-1.4 + 2.4 * s, 8.6), flap=0.35, wave=a)
    base.update(kw)
    return pose(**base)


def attention(**kw):
    """두 손을 앞에 모으고 반듯이 선 자세"""
    base = dict(lean=2.0, look=6.0, ff=(1.6, 0.0), bf=(-1.8, 0.0), fh=(3.4, 7.8), bh=(4.6, 8.0))
    base.update(kw)
    return pose(**base)


def bow(deep=0.0, **kw):
    """두 손을 모으고 허리를 굽혀 절한다. deep 이 1 이면 깊이."""
    base = dict(lean=20.0 + deep * 14.0, look=10.0 + deep * 8.0, drop=0.4 + deep * 0.6, ff=(2.0, 0.0),
                bf=(-2.6, 0.0), fh=(4.6, 6.4), bh=(5.0, 6.8))
    base.update(kw)
    return pose(**base)


def rotate_rows(rows, turn):
    """글자 그림을 90도 돌린다. turn=1 이면 반시계 (오른쪽을 보던 얼굴이 하늘을 본다), -1 이면 시계."""
    w = max(len(r) for r in rows)
    g = [r.ljust(w, ".") for r in rows]
    h = len(g)
    if turn == 1:
        return ["".join(g[x][w - 1 - y] for x in range(h)) for y in range(w)]
    return ["".join(g[h - 1 - x][y] for x in range(h)) for y in range(w)]


LYING_SHIFT = 3   ## 쓰러진 몸을 오른쪽으로 옮기는 칸 (머리 곁에 모자 놓을 자리)


def draw_lying(kind, face_up=True, hand_on_chest=False):
    """쓰러진 몸: 머리가 왼쪽, 발이 오른쪽으로 땅에 반듯이 누웠다 (face_up) 또는 엎드렸다.
    모자(투구)는 벗겨져 머리 곁에 떨어져 있고, 군사의 창은 몸 뒤에 떨어져 있다."""
    sp = SPECS[kind]
    P = CPuppet(FW, FH, light=1)
    g = GROUND
    lift = 0.0 if face_up else 0.4

    # 0. 몸 뒤에 떨어진 무기
    if kind == "guard":
        P.line([(13.0, g - 1.4), (63.0, g - 3.2)], WOOD)
        P.line([(13.0, g - 1.4), (9.6, g - 1.2)], STEEL)
        for dx, dy in ((14.0, -2.4), (15.0, -2.6), (14.6, -1.8)):
            P.dot(dx, g + dy, TASSEL)
    else:
        P.line([(44.0, g - 0.8), (60.0, g - 1.4)], STEEL)
        P.line([(41.0, g - 0.6), (44.0, g - 0.8)], (60, 36, 30))
        P.dot(44.0, g - 0.8, GOLD)

    # 1. 다리: 먼 다리 먼저, 가까운 다리 나중
    for front in (False, True):
        mat = BOOT if front else CMat(BOOT.dark, BOOT.base, BOOT.dark, BOOT.line)
        lab = P.part(mat)
        dy = -1.4 if front else 0.0
        hip = (37.0, g - 3.4 + dy)
        knee = (45.0, g - 2.8 + dy * 0.7)
        ankle = (52.4 + (0.8 if front else 0.0), g - 2.4 + dy * 0.6)
        P.capsule(lab, hip, knee, 2.2, 1.9)
        P.capsule(lab, knee, ankle, 1.8, 1.4)
        if face_up:
            # 발끝이 하늘을 본다
            P.poly(lab, [add(ankle, (-1.2, 1.8)), add(ankle, (1.6, 1.6)), add(ankle, (2.4, -3.6)),
                         add(ankle, (0.8, -4.2)), add(ankle, (-0.8, -1.2))])
        else:
            # 엎드린 발: 발등이 땅에 닿고 뒤꿈치가 하늘로
            P.poly(lab, [add(ankle, (-1.0, -1.8)), add(ankle, (1.4, -2.6)), add(ankle, (3.8, 1.6)),
                         add(ankle, (1.0, 2.0)), add(ankle, (-0.8, 1.2))])

    # 2. 목 (몸판이 덮는다)
    neck = P.part(sp.skin)
    P.capsule(neck, (19.6, g - 4.6), (23.0, g - 4.4), 1.9)

    # 3. 몸판과 다리를 덮은 치마
    robe = P.part(sp.robe)
    if face_up:
        top = [(20.6, g - 6.6), (23.4, g - 9.2), (27.6, g - 10.0), (31.6, g - 9.6), (34.6, g - 8.6),
               (37.6, g - 8.0), (44.0, g - 6.8)]
    else:
        top = [(20.6, g - 6.4), (23.6, g - 8.8), (27.0, g - 9.6), (31.0, g - 9.0), (34.0, g - 8.2),
               (38.0, g - 8.8), (44.0, g - 7.0)]
    hem = 48.6 if sp.hem > 5 else 50.0
    outline = top + [(hem, g - 4.4 - lift), (hem + 1.0, g - 0.4), (37.0, g - 0.2), (24.0, g - 0.3), (20.8, g - 2.2)]
    P.poly(robe, outline)
    # 치마 주름: 허리에서 자락 끝으로
    for k in range(4):
        P.line([(36.4 + k * 0.4, g - 7.6 + k * 1.6), (hem - 0.6, g - 4.8 + k * 1.2)], sp.robe.dark, clip=robe)
    if sp.armor:
        for row in range(4):
            for col in range(6):
                x = 23.0 + col * 2.2 + (row % 2) * 1.1
                y = g - 8.4 + row * 2.0
                P.line([(x, y), (x, y)], GOLD, clip=robe)
    elif face_up:
        # 곧은 깃
        P.line([(21.6, g - 6.8), (24.2, g - 8.8), (26.8, g - 8.6), (28.4, g - 7.2)], (236, 230, 216), clip=robe)
    # 허리띠
    if sp.belt is not None:
        P.line([(34.4, g - 8.8), (34.8, g - 0.6)], sp.belt, clip=robe)
        if sp.hem > 6.5:
            P.line([(35.4, g - 8.6), (35.8, g - 0.6)], mix(sp.belt, (0, 0, 0), 0.3), clip=robe)

    # 4. 가까운 팔
    sleeve = P.part(CMat(sp.robe.base, sp.robe.light, sp.robe.dark, sp.robe.line))
    hand = P.part(SKIN_HAND)
    if face_up and hand_on_chest:
        sh, el, hd = (24.6, g - 6.0), (29.4, g - 3.4), (31.6, g - 8.0)
    elif face_up:
        sh, el, hd = (24.6, g - 5.6), (30.0, g - 4.4), (35.6, g - 3.6)
    else:
        # 엎드려 앞으로 뻗은 팔
        sh, el, hd = (24.4, g - 5.0), (17.6, g - 2.6), (11.4, g - 1.8)
    P.capsule(sleeve, sh, el, 2.3, 2.0)
    P.capsule(sleeve, el, add(hd, ((el[0] - hd[0]) * 0.2, (el[1] - hd[1]) * 0.2)), 2.0, 2.2)
    if sp.armor:
        g2 = P.part(CMat((150, 30, 36), light=(196, 64, 54), dark=(100, 18, 24), line=(44, 6, 10)))
        P.ellipse(g2, sh[0] - 0.4, sh[1] - 0.6, 2.8, 2.4)
    P.ellipse(hand, hd[0], hd[1], 1.4, 1.3)

    # 5. 머리: 반듯이 누우면 얼굴이 하늘을, 엎드리면 땅을 본다 (눈은 감았다)
    face = P.part(sp.skin)
    hair = P.part(HAIR)
    beard = P.part(HAIR)
    rows = [r.replace("e", "c") for r in sp.head]
    rows = rotate_rows(rows, 1)
    if not face_up:
        rows = rows[::-1]
    legend = {"k": (face, None), "h": (hair, None), "s": (beard, None), "c": (face, sp.skin.line),
              "b": (face, BROW), "m": (face, LIP), "n": (face, sp.skin.dark), "r": (face, sp.skin.dark)}
    hw, hh = len(rows[0]), len(rows)
    P.stamp(rows, int(round(21.0 - hw)), int(round(g - hh)), legend)
    # 상투
    knot = P.part(HAIR)
    kx = 21.0 - hw - 0.6
    P.ellipse(knot, kx, g - hh * 0.5 - (1.0 if face_up else -1.0), 1.6, 1.8)

    # 6. 몸을 조금 오른쪽으로 옮기고, 벗겨진 모자를 머리 곁에 따로 놓는다
    body = P.render()
    hat = CPuppet(FW, FH, light=1)
    _dropped_hat(hat, sp.hat, 4.6, g)
    out = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    out.alpha_composite(hat.render())
    out.alpha_composite(body.crop((0, 0, FW - LYING_SHIFT, FH)), (LYING_SHIFT, 0))
    return _ground_shadow(out, 2, 60)


def _dropped_hat(P, kind, cx, g):
    """머리 곁 땅에 떨어진 모자. cx 는 모자 가운데."""
    if kind == "jeollip":
        crown = P.part(BLACK_HAT)
        P.ellipse(crown, cx + 0.6, g - 4.6, 3.6, 3.0)
        brim = P.part(BLACK_HAT)
        P.poly(brim, [(cx - 5.4, g - 2.0), (cx + 6.6, g - 2.4), (cx + 6.0, g - 0.4), (cx - 5.0, g - 0.2)])
        for dx, dy in ((0.6, -8.2), (-0.4, -8.4), (1.4, -8.6), (0.4, -9.2)):
            P.dot(cx + dx, g + dy, TASSEL)
    elif kind == "helmet":
        flap = P.part(FLAP)
        P.poly(flap, [(cx - 5.6, g - 3.0), (cx + 0.6, g - 3.4), (cx + 1.2, g - 0.2), (cx - 6.4, g - 0.2)])
        for xx in (-4.4, -2.0):
            P.dot(cx + xx, g - 1.6, GOLD)
        bowl = P.part(HELMET)
        P.ellipse(bowl, cx + 1.6, g - 4.4, 4.4, 4.0)
        P.line([(cx - 2.6, g - 3.0), (cx + 5.8, g - 3.2)], GOLD, clip=bowl)
        P.line([(cx + 1.6, g - 8.4), (cx + 3.6, g - 10.6)], GOLD)
        for dx, dy in ((4.2, -11.0), (5.0, -11.4), (4.6, -10.2), (5.6, -10.6), (3.8, -11.8)):
            P.dot(cx + dx, g + dy, TASSEL)


def _ground_shadow(img, x0, x1):
    """몸 밑 땅에 짙은 그늘을 깐다 (몸이 땅에 붙어 보이게)"""
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    px = out.load()
    y = int(GROUND)
    for x in range(x0, x1):
        edge = min(x - x0, x1 - 1 - x)
        a = 80 if edge > 2 else 40
        px[x, y] = (16, 12, 20, a)
        if y + 1 < img.height and edge > 4:
            px[x, y + 1] = (16, 12, 20, a // 2)
    out.alpha_composite(img)
    return out


def frames_captain():
    k = "captain"
    rows = [
        [draw_person(k, stand(i)) for i in range(2)],
        [draw_person(k, walk(i)) for i in range(6)],
        [draw_person(k, attention()), draw_person(k, bow())],
        [draw_person(k, pose(lean=8.0, drop=1.4, ff=(5.0, 0.0), bf=(-5.0, 0.0), fh=(6.0, 3.0), bh=(3.6, 4.6),
                             blade=(-40.0, 15.0), sheath=True)),
         draw_person(k, pose(lean=2.0, drop=1.0, ff=(4.0, 0.0), bf=(-5.4, 0.0), fh=(-2.0, -3.6), bh=(-0.6, -2.0),
                             blade=(-150.0, 15.0))),
         draw_person(k, pose(lean=14.0, drop=2.2, ff=(6.4, 0.0), bf=(-6.0, 0.0), fh=(8.4, 2.2), bh=(6.0, 3.8),
                             blade=(10.0, 16.0), flap=0.6)),
         draw_person(k, pose(lean=16.0, drop=2.8, ff=(6.8, 0.0), bf=(-6.4, 0.0), fh=(7.0, 6.6), bh=(5.0, 7.0),
                             blade=(50.0, 16.0), flap=0.4))],
        [draw_person(k, pose(lean=-10.0, drop=0.8, ff=(2.0, 0.0), bf=(-4.0, 0.0), hands_to_face=True, eyes="shut",
                             mouth=True)),
         draw_person(k, pose(lean=-16.0, drop=1.6, ff=(0.6, 0.0), bf=(-5.6, 0.0), hands_to_face=True, eyes="shut",
                             mouth=True)),
         draw_person(k, pose(lean=18.0, look=14.0, drop=1.0, ff=(3.0, 0.0), bf=(-4.0, 0.0), hands_to_face=True,
                             eyes="shut"))],
    ]
    return rows


def frames_guard():
    k = "guard"
    sp = 84.0
    rows = [
        [draw_person(k, stand(i, bh=(1.0, 6.0), spear=sp)) for i in range(2)],
        [draw_person(k, walk(i, bh=(1.0, 6.0), spear=sp)) for i in range(6)],
        [draw_person(k, attention(bh=(1.0, 6.0), spear=84.0)),
         draw_person(k, bow(bh=(1.0, 5.0), spear=78.0))],
        [draw_person(k, pose(lean=10.0, ff=(4.0, 0.0), bf=(-4.0, 0.0), fh=(9.0, 1.6), bh=(1.0, 6.0), spear=80.0,
                             mouth=True)),
         draw_person(k, pose(lean=4.0, ff=(3.0, 0.0), bf=(-3.6, 0.0), fh=(6.0, -5.0), bh=(1.0, 6.0), spear=80.0,
                             mouth=True))],
        [draw_person(k, walk(i, fh=(5.0, 0.6), torch=i * 1.3)) for i in range(6)],
        [draw_person(k, pose(lean=12.0, drop=1.6, ff=(5.4, 0.0), bf=(-5.4, 0.0), fh=(6.4, 3.0), bh=(3.0, 3.6),
                             blade=(-30.0, 14.0)))],
    ]
    rows.append([draw_lying(k, True), draw_lying(k, False), draw_lying(k, True, hand_on_chest=True)])
    return rows


def frames_king():
    k = "king"
    return [
        [draw_person(k, stand(i, fh=(3.0, 8.6))) for i in range(2)],
        [draw_person(k, pose(lean=2.0, fh=(9.6, -1.0), mouth=True))],
    ]


def frames_king_armor():
    k = "king_armor"
    rows = [
        [draw_person(k, stand(i)) for i in range(2)],
        [draw_person(k, walk(i)) for i in range(6)],
        [draw_person(k, pose(lean=4.0, fh=(9.0, 1.0), mouth=True))],
        [draw_person(k, pose(lean=6.0, drop=1.0, ff=(4.0, 0.0), bf=(-4.6, 0.0), fh=(6.0, 2.0), bh=(3.6, 4.0),
                             blade=(-50.0, 15.0)))],
    ]
    rows.append([draw_lying(k, True)])
    return rows


def frames_hero():
    k = "hero"
    cane = 8.0
    rows = [
        [draw_person(k, stand(i, eyes="closed", cane=cane, fh=(4.4, 6.0))) for i in range(2)],
        [draw_person(k, walk(i, eyes="closed", cane=6.0 + 4.0 * math.sin(cycle(i, 6)), fh=(4.4, 6.0)))
         for i in range(6)],
        [draw_person(k, stand(0, cane=cane, fh=(4.4, 6.0))), draw_person(k, pose(look=-10.0, cane=cane, fh=(4.4, 6.0)))],
        [draw_person(k, pose(lean=6.0, look=22.0, eyes="closed", fh=(3.4, 7.8), bh=(4.6, 8.0))),
         draw_person(k, pose(lean=-6.0, look=-16.0, hands_to_face=True, eyes="closed")),
         draw_person(k, bow(deep=0.6, fh=(4.0, 8.0), bh=(4.4, 8.4))),
         draw_person(k, pose(lean=10.0, look=20.0, fh=(5.0, 4.4), bh=(3.6, 6.0), blade=(100.0, 14.0)))],
        [draw_person(k, pose(lean=6.0, drop=1.0, ff=(4.0, 0.0), bf=(-4.6, 0.0), fh=(6.0, 2.0), bh=(3.6, 4.0),
                             blade=(-40.0, 15.0), eyes="closed"))],
    ]
    return rows


def frames_elder(gray=False):
    k = "elder"

    def d(p):
        return draw_person(k, p, gray=gray)
    bent = dict(lean=18.0, drop=1.6, cane=10.0, fh=(5.6, 5.0), bh=(-2.6, 3.8))
    return [
        [d(stand(i, **bent)) for i in range(2)],
        [d(stand(0, mouth=True, **bent)), d(stand(1, **bent))],
        [d(pose(lean=12.0, drop=1.0, cane=10.0, fh=(5.0, 5.4), bh=(-3.0, 4.0), mouth=True)) for _ in range(1)]
        + [d(pose(lean=10.0, drop=1.0, cane=None, fh=(10.0, -4.0), bh=(-2.6, 4.0), mouth=True))],
        [d(pose(lean=4.0, drop=0.4, cane=10.0, fh=(5.0, 5.6), bh=(-2.0, 2.0), mouth=True)),
         d(pose(lean=0.0, drop=0.0, cane=10.0, fh=(5.0, 5.6), bh=(-2.4, 1.4), mouth=True, look=-8.0))],
    ]


# ================================================================ 대왕 요괴의 참모습 (노인이 둔갑을 푼 모습)

TW, TH = 128, 120
T_GROUND = 118.0
T_ROBE = CMat("#3a2346", light="#5c3a6c", dark="#24152e", line="#0e0714", group="robe")
T_ROBE_BACK = CMat("#2a1934", light="#3a2346", dark="#1a0f22", line="#0a0510")
T_FUR = CMat("#efeaf3", light="#ffffff", dark="#b3a8c6", line="#4b4060")
T_FUR_HEAD = CMat("#efeaf3", light="#ffffff", dark="#b3a8c6", line="#4b4060", group="head")
T_RUFF = CMat("#e4dcec", light="#ffffff", dark="#a99cc0", line="#4b4060", group="ruff")
T_TIP = CMat("#c7b3e6", light="#e6dbf7", dark="#9580b8", line="#3e2f58")
T_EAR = (216, 138, 160)
T_CLAW = (246, 240, 226)
T_EYE = (255, 64, 44)
T_EYE_CORE = (255, 236, 180)
T_MOUTH = (96, 20, 34)


def _plume(P, root, ang, length, curl):
    """꼬리 하나: 뿌리는 가늘고 가운데가 부풀었다가 끝이 뾰족한 털 다발. curl 만큼 휘어 오른다."""
    n = 8
    pts = [root]
    a = ang
    x, y = root
    for i in range(n):
        a += curl / n
        x += math.cos(math.radians(a)) * length / n
        y += math.sin(math.radians(a)) * length / n
        pts.append((x, y))
    body = P.part(T_FUR)
    for i in range(n - 1):
        t0, t1 = i / n, (i + 1) / n
        r0 = 2.6 + 5.6 * math.sin(math.pi * min(1.0, t0 * 1.1))
        r1 = 2.6 + 5.6 * math.sin(math.pi * min(1.0, t1 * 1.1))
        P.capsule(body, pts[i], pts[i + 1], max(1.4, r0), max(1.4, r1))
    tip = P.part(T_TIP)
    P.capsule(tip, pts[n - 1], pts[n], 2.4, 1.0)
    # 털결
    mid = pts[n // 2]
    P.line([pts[2], mid], (190, 178, 210), clip=body)


def _hpt(head, v, tilt):
    return add(head, rot(v, tilt))


def draw_daewang_true(k):
    """k: 0 웅크려 솟아오름, 1 팔을 벌리고 섰다, 2 고개를 젖히고 웃는다"""
    P = CPuppet(TW, TH, light=1)
    cx, g = 62.0, T_GROUND
    low = 18.0 if k == 0 else 0.0
    tilt = -24.0 if k == 2 else 0.0
    # 1. 아홉 꼬리
    root = (cx - 8.0, g - 38.0 + low * 0.6)
    for i in range(9):
        ang = -212.0 + i * 30.5
        side = -1 if ang < -90.0 else 1
        length = (36.0 if k == 0 else 70.0) - abs(i - 4) * 3.0
        _plume(P, root, ang, length, 64.0 * -side * (0.5 if k == 0 else 1.0))
    # 2. 뒷소매
    sh_b = (cx - 10.0, g - 78.0 + low)
    if k == 0:
        hand_b = (cx - 16.0, g - 44.0 + low * 0.4)
    elif k == 1:
        hand_b = (cx - 40.0, g - 82.0)
    else:
        hand_b = (cx - 30.0, g - 108.0)
    sleeve_b = P.part(T_ROBE_BACK)
    d = (hand_b[0] - sh_b[0], hand_b[1] - sh_b[1])
    ln = math.hypot(*d) or 1.0
    nx, ny = -d[1] / ln, d[0] / ln
    P.poly(sleeve_b, [add(sh_b, (nx * 5.0, ny * 5.0)), add(hand_b, (nx * 7.0, ny * 7.0)), add(hand_b, (-nx * 7.0, -ny * 7.0)),
                      add(sh_b, (-nx * 5.0, -ny * 5.0))])
    # 3. 몸: 너덜너덜한 긴 옷
    robe = P.part(T_ROBE)
    top_y = g - 80.0 + low
    hem = []
    for j in range(15):
        t = j / 14.0
        hem.append((cx - 28.0 + 56.0 * t, g - (0.0 if j % 2 == 0 else 7.0) - low * 0.2))
    P.poly(robe, [(cx - 13.0, top_y), (cx + 13.0, top_y), (cx + 18.0, top_y + 22.0), (cx + 28.0, g - 9.0)]
           + hem[::-1] + [(cx - 28.0, g - 9.0), (cx - 18.0, top_y + 22.0)])
    for j in range(5):
        x = cx - 14.0 + j * 7.0
        P.line([(x, top_y + 24.0), (x - 4.0 + j * 2.0, g - 9.0)], (24, 12, 32), clip=robe)
    # 앞섶: 안쪽이 더 어둡게 트였다
    inner = P.part(CMat("#1c1024", light="#2c1a38", dark="#12091a", line="#08040c", group="robe"))
    P.poly(inner, [(cx + 3.0, top_y + 8.0), (cx + 9.0, top_y + 8.0), (cx + 16.0, g - 8.0), (cx + 2.0, g - 4.0)])
    P.line([(cx + 2.0, top_y + 8.0), (cx + 1.0, g - 4.0)], (214, 200, 230), clip=robe)
    P.line([(cx - 17.0, top_y + 30.0), (cx + 17.0, top_y + 30.0)], (150, 40, 60), clip=robe)
    P.line([(cx - 17.0, top_y + 31.0), (cx + 17.0, top_y + 31.0)], (110, 28, 46), clip=robe)
    # 4. 목둘레 털
    ruff = P.part(T_RUFF)
    rc = (cx + 2.0, top_y + 2.0)
    pts = []
    for j in range(16):
        a = math.tau * j / 16
        r = 13.0 if j % 2 == 0 else 9.0
        pts.append((rc[0] + math.cos(a) * r * 1.15, rc[1] + math.sin(a) * r * 0.75))
    P.poly(ruff, pts)
    # 5. 머리: 길쭉한 주둥이와 뾰족한 귀
    head = (cx + 4.0, g - 92.0 + low)
    fur = P.part(T_FUR_HEAD)
    for ear in (((-7.0, -3.0), (-10.0, -19.0), (-1.0, -7.0)), ((-1.0, -6.0), (2.0, -21.0), (6.0, -5.0))):
        P.poly(fur, [_hpt(head, v, tilt) for v in ear])
    P.ellipse(fur, head[0], head[1], 7.6, 7.0)
    P.poly(fur, [_hpt(head, v, tilt) for v in ((2.0, -3.0), (9.0, -1.0), (17.0, 2.4), (16.0, 4.8), (8.0, 7.0),
                                               (1.0, 7.0))])
    # 귀 안쪽, 눈, 코, 입, 송곳니
    for ear_in in (((-7.6, -6.0), (-9.0, -14.0)), ((1.0, -8.0), (2.2, -16.0))):
        P.line([_hpt(head, v, tilt) for v in ear_in], T_EAR, clip=fur)
    e0, e1 = _hpt(head, (3.0, -2.0), tilt), _hpt(head, (6.0, -1.0), tilt)
    P.line([e0, e1], T_EYE)
    P.dot(e1[0], e1[1], T_EYE_CORE)
    nose = _hpt(head, (16.6, 3.0), tilt)
    P.dot(nose[0], nose[1], (40, 26, 44))
    open_ = 2.6 if k == 2 else 0.0
    m0, m1 = _hpt(head, (15.0, 5.0), tilt), _hpt(head, (5.0, 5.4 + open_ * 0.3), tilt)
    P.line([m0, m1], T_MOUTH)
    if open_:
        P.line([_hpt(head, (13.0, 5.8 + open_), tilt), _hpt(head, (6.0, 6.0 + open_), tilt)], T_MOUTH)
    for fx in (7.0, 12.0):
        f = _hpt(head, (fx, 6.2), tilt)
        P.dot(f[0], f[1], T_CLAW)
    # 6. 앞소매와 발톱 손
    sh_f = (cx + 12.0, g - 78.0 + low)
    if k == 0:
        hand_f = (cx + 20.0, g - 42.0 + low * 0.4)
    elif k == 1:
        hand_f = (cx + 44.0, g - 80.0)
    else:
        hand_f = (cx + 36.0, g - 108.0)
    sleeve = P.part(T_ROBE)
    d = (hand_f[0] - sh_f[0], hand_f[1] - sh_f[1])
    ln = math.hypot(*d) or 1.0
    nx, ny = -d[1] / ln, d[0] / ln
    P.poly(sleeve, [add(sh_f, (nx * 6.0, ny * 6.0)), add(hand_f, (nx * 8.0, ny * 8.0)), add(hand_f, (-nx * 8.0, -ny * 8.0)),
                    add(sh_f, (-nx * 6.0, -ny * 6.0))])
    for hp, dirv in ((hand_f, (d[0] / ln, d[1] / ln)), (hand_b, None)):
        paw = P.part(T_FUR)
        if dirv is None:
            db = (hand_b[0] - sh_b[0], hand_b[1] - sh_b[1])
            lb = math.hypot(*db) or 1.0
            dirv = (db[0] / lb, db[1] / lb)
        c0 = add(hp, dirv, 3.0)
        P.ellipse(paw, c0[0], c0[1], 3.6, 3.6)
        base_ang = math.degrees(math.atan2(dirv[1], dirv[0]))
        for j in range(4):
            dd = from_angle(base_ang - 36.0 + j * 24.0, 1.0)
            P.line([add(c0, dd, 3.0), add(c0, dd, 9.5)], T_CLAW)
    return P.render()


def frames_daewang_true():
    return [[draw_daewang_true(k) for k in range(3)]]


CAST = {
    "captain": frames_captain,
    "guard": frames_guard,
    "king": frames_king,
    "king_armor": frames_king_armor,
    "hero": frames_hero,
    "elder": frames_elder,
    "elder_ink": lambda: frames_elder(gray=True),
    "daewang_true": frames_daewang_true,
}
SIZES = {"daewang_true": (TW, TH)}


def build(preview_dir=None):
    for name, fn in CAST.items():
        rows = fn()
        fw, fh = SIZES.get(name, (FW, FH))
        img = sheet(rows, fw, fh, COLS if fw == FW else 3)
        img.save(out_path("story", name + ".png"))
        if preview_dir:
            preview(img, os.path.join(preview_dir, "story_" + name + ".png"), scale=4)
        print(name, img.size)


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else None)
