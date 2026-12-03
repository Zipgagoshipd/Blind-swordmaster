"""소품 생성기: 장승(체크포인트), 옛 비석, 솟대(출구), 종루의 범종(보스).

뼈대 인형(tools/puppet.py)으로 도형을 겹쳐 4배로 칠했다가 줄이고, 얼굴 같은 잔 무늬는 손으로 찍는다.
월드에 그려지는 것이라 소리가 지나갈 때만 윤곽이 드러난다. 값 255 는 먹선, 낮은 값은 안쪽 면.

  jangseung.png    16x32 두 칸: 잠든 장승, 금줄과 방울을 건 깨어난 장승
  stele.png        20x28: 거북 받침 위의 비석, 용 무늬 머릿돌
  sotdae.png       16x48: 장대 끝의 나무 새, 금줄
  temple_bell.png  40x48 세 칸: 눈 뜬 요괴 종, 눈 감고 금 간 종, 맑아진 종

실행: python3 tools/gen_props.py [미리보기 폴더]
"""
import math

from art_common import out_path
from puppet import Mat, Puppet, preview, sheet

POST = Mat(34, rim=64, shade=22, inner=150)
FACE = Mat(46, rim=76, shade=32, inner=170)
HAT = Mat(14, rim=36, shade=10, inner=150)
STONE = Mat(40, rim=82, shade=26, inner=165)
SHELL = Mat(30, rim=66, shade=20, inner=160)
BRONZE = Mat(34, rim=78, shade=22, inner=170)
ROPE = Mat(60, rim=120, shade=44, inner=190)
PAPER = Mat(96, rim=150, shade=70, inner=200)


# ---------------------------------------------------------------- 장승

# 얼굴: b 눈썹, E 퉁방울눈, p 눈동자, n 코, m 입술, t 송곳니. 왼쪽 위가 (3, 8).
JS_FACE = [
    "..........",
    ".bbb..bbb.",
    ".EEE..EEE.",
    ".EpE..EpE.",
    ".EEE..EEE.",
    "....nn....",
    "...nnnn...",
    ".mmmmmmmm.",
    ".mt.mm.tm.",
    "..mmmmmm..",
]
JS_LEGEND = {"b": (None, 205), "E": (None, 235), "p": (None, 18), "n": (None, 170), "m": (None, 200), "t": (None, 245)}


def jangseung(active):
    P = Puppet(16, 32)
    body = P.part(POST)
    P.poly(body, [(4.0, 32.0), (12.0, 32.0), (11.4, 16.0), (4.6, 16.0)])
    face = P.part(FACE)
    P.poly(face, [(3.0, 18.5), (13.0, 18.5), (13.0, 9.0), (12.0, 7.6), (4.0, 7.6), (3.0, 9.0)])
    # 관모: 둥근 머리에 양옆으로 짧은 날개
    hat = P.part(HAT)
    P.poly(hat, [(4.4, 8.0), (11.6, 8.0), (11.8, 4.0), (10.6, 1.2), (5.4, 1.2), (4.2, 4.0)])
    for d in (-1, 1):
        P.capsule(P.part(HAT), (8.0 + d * 3.6, 5.2), (8.0 + d * 6.4, 4.4), 1.0, 0.8)
    P.line([(5.0, 6.5), (11.0, 6.5)], 130, clip=hat)
    P.line([(6.5, 2.5), (6.5, 5.5)], 90, clip=hat)
    P.stamp(JS_FACE, 3, 8, JS_LEGEND)
    # 몸에 판 홈: 글자 대신 굵고 가는 칼자국이 세로로 이어진다
    for y, w in ((21, 2), (24, 1), (26, 2), (29, 1)):
        P.line([(8 - w * 0.5, y), (8 + w * 0.5, y)], 120, clip=body)
    P.line([(8.0, 20.0), (8.0, 30.0)], 90, clip=body)
    if active:
        # 금줄: 비스듬히 두른 새끼줄, 하얀 종이 세 자락, 작은 방울
        P.line([(2.0, 19.0), (6.0, 20.0), (10.0, 20.0), (14.0, 19.0)], 230)
        P.line([(2.0, 20.0), (6.0, 21.0), (10.0, 21.0), (14.0, 20.0)], 150)
        for x in (4.0, 8.0, 12.0):
            P.line([(x, 22.0), (x + 1, 23.0), (x, 24.0), (x + 1, 25.0)], 245)
        P.line([(14.0, 20.0), (15.0, 22.0)], 160)
        P.dot(15, 23, 255)
        P.dot(14, 24, 230)
        P.dot(15, 24, 230)
    return P.render()


# ---------------------------------------------------------------- 비석

def stele():
    P = Puppet(20, 28)
    # 거북 받침: 앞발과 뒷발, 고개를 든 머리, 육각 무늬 등껍질
    for x in (4.5, 15.5):
        P.ellipse(P.part(SHELL), x, 26.8, 2.2, 1.3)
    head = P.part(SHELL)
    P.capsule(head, (4.0, 25.0), (1.8, 22.6), 1.7, 1.9)
    shell = P.part(SHELL)
    P.ellipse(shell, 10.8, 25.6, 8.2, 3.8)
    for x0, x1 in ((6, 9), (11, 14), (15, 17)):
        P.line([(x0, 25.0), (x0 + 1, 23.0), (x1 - 1, 23.0), (x1, 25.0), (x1 - 1, 27.0), (x0 + 1, 27.0), (x0, 25.0)], 140, clip=shell)
    P.dot(1, 22, 235)
    P.line([(0.5, 24.0), (2.0, 24.0)], 150, clip=head)
    # 비신: 판판한 돌, 닳은 글줄
    slab = P.part(STONE)
    P.poly(slab, [(5.5, 23.0), (14.5, 23.0), (14.5, 7.0), (5.5, 7.0)])
    for x in (8.0, 10.5, 13.0):
        y = 9.0
        k = 0
        while y < 21.0:
            ln = (1.0, 2.0, 1.0)[k % 3]
            P.line([(x - 0.5, y), (x - 0.5, y + ln)], 115, clip=slab)
            y += ln + 1.5
            k += 1
    # 머릿돌: 비신보다 넓고 둥근 지붕, 용이 몸을 감은 무늬
    cap = P.part(STONE)
    P.poly(cap, [(3.5, 8.5), (16.5, 8.5), (16.5, 6.0), (15.0, 3.0), (12.0, 1.0), (8.0, 1.0), (5.0, 3.0), (3.5, 6.0)])
    P.line([(5.0, 6.0), (6.5, 3.5), (9.0, 3.0), (10.0, 4.5), (8.5, 5.5), (11.0, 6.0), (13.5, 4.0), (15.0, 6.0)], 160, clip=cap)
    return P.render()


# ---------------------------------------------------------------- 솟대

def sotdae():
    P = Puppet(16, 48)
    pole = P.part(POST)
    P.poly(pole, [(6.6, 48.0), (9.0, 48.0), (8.6, 9.0), (7.2, 9.0)])
    for y in (16.0, 30.0, 41.0):
        P.line([(7.0, y), (8.5, y + 1)], 110, clip=pole)
    # 나무 새: 통통한 몸, 길게 뺀 목과 부리, 들린 꼬리
    bird = P.part(Mat(40, rim=84, shade=26, inner=170))
    P.ellipse(bird, 7.6, 7.4, 4.6, 2.3)
    P.capsule(bird, (10.2, 6.6), (12.6, 3.4), 1.3, 1.2)
    P.poly(bird, [(4.0, 6.0), (0.8, 3.2), (1.6, 6.0), (3.8, 8.6)])
    P.line([(13.6, 3.4), (15.4, 3.8)], 230)
    P.dot(12, 3, 230)
    P.line([(5.0, 7.0), (8.5, 7.0)], 130, clip=bird)
    # 금줄
    P.line([(6.0, 22.0), (8.0, 23.0), (10.0, 22.0)], 220)
    for x in (6.0, 10.0):
        P.line([(x, 24.0), (x + 1, 25.0), (x, 26.0), (x + 1, 27.0)], 240)
    return P.render()


# ---------------------------------------------------------------- 범종

def temple_bell(face):
    """face: 0 눈 뜬 요괴, 1 눈 감은 요괴(맞았을 때, 몸에 금), 2 맑아진 종(연꽃 당좌)."""
    P = Puppet(40, 48)
    cx = 20.0
    # 용뉴(종을 매다는 용 고리)와 음통
    tube = P.part(BRONZE)
    P.poly(tube, [(24.0, 7.0), (27.0, 7.0), (27.0, 1.0), (24.0, 1.0)])
    P.line([(24.5, 3.0), (26.5, 3.0)], 150, clip=tube)
    dragon = P.part(BRONZE)
    P.capsule(dragon, (13.5, 7.0), (16.0, 2.0), 1.4, 1.3)
    P.capsule(dragon, (16.0, 2.0), (21.5, 1.8), 1.3, 1.3)
    P.capsule(dragon, (21.5, 1.8), (22.5, 6.5), 1.3, 1.5)
    P.dot(14, 3, 220)
    # 종 몸: 어깨에서 아래로 넓어지고 입 쪽이 살짝 오므라든다
    body = P.part(BRONZE)
    pts = []
    for k in range(13):
        t = k / 12.0
        half = 13.0 + 5.2 * math.sin(t * math.pi * 0.55) - 0.8 * max(0.0, t - 0.85) * 6
        pts.append((cx + half, 7.0 + t * 40.0))
    P.poly(body, [(cx - (x - cx), y) for x, y in reversed(pts)] + pts)
    P.ellipse(P.part(BRONZE), cx, 7.4, 13.0, 1.6)
    # 상대와 하대: 위아래 띠와 그 안의 물결
    for y0 in (9.5, 40.0):
        half = 13.4 if y0 < 20 else 17.6
        P.line([(cx - half + 1, y0), (cx + half - 1, y0)], 165, clip=body)
        P.line([(cx - half + 1, y0 + 3), (cx + half - 1, y0 + 3)], 165, clip=body)
        for x in range(int(cx - half + 3), int(cx + half - 2), 4):
            P.line([(x, y0 + 2), (x + 1, y0 + 1), (x + 2, y0 + 2)], 120, clip=body)
    # 유곽: 어깨 아래 네모 칸, 안에 꼭지 아홉
    for x0 in (cx - 12.0, cx + 5.0):
        P.line([(x0, 14.0), (x0 + 7, 14.0), (x0 + 7, 21.0), (x0, 21.0), (x0, 14.0)], 150, clip=body)
        for dx in (2, 4, 6):
            for dy in (16, 18, 20):
                if dy < 21:
                    P.dot(x0 + dx - 0.5, dy - 0.5, 215)
    # 몸에 흐르는 구름 무늬
    for x0, d in ((cx - 15.0, 1), (cx + 15.0, -1)):
        P.line([(x0, 34.0), (x0 + d * 3, 31.0), (x0 + d * 5, 33.0), (x0 + d * 3, 35.0)], 110, clip=body)
    ey = 30.0
    if face == 0:
        # 부릅뜬 요괴 눈: 아몬드꼴 테두리, 세로로 찢어진 눈동자, 눈 밑 핏발
        P.line([(cx - 7, ey), (cx - 4, ey - 3), (cx + 4, ey - 3), (cx + 7, ey), (cx + 4, ey + 3), (cx - 4, ey + 3), (cx - 7, ey)], 255, clip=body)
        P.line([(cx - 5, ey), (cx - 3, ey - 2), (cx + 3, ey - 2), (cx + 5, ey), (cx + 3, ey + 2), (cx - 3, ey + 2), (cx - 5, ey)], 150, clip=body)
        P.line([(cx, ey - 2), (cx, ey + 2)], 255, clip=body)
        P.line([(cx - 1, ey - 1), (cx - 1, ey + 1)], 200, clip=body)
        P.line([(cx - 6, ey + 4), (cx - 8, ey + 7)], 130, clip=body)
        P.line([(cx + 5, ey + 4), (cx + 7, ey + 8)], 130, clip=body)
    elif face == 1:
        # 질끈 감은 눈, 몸을 타고 내려간 금
        P.line([(cx - 7, ey - 1), (cx - 4, ey + 1), (cx, ey - 1), (cx + 4, ey + 1), (cx + 7, ey - 1)], 255, clip=body)
        P.line([(cx - 6, ey - 3), (cx - 3, ey - 2)], 170, clip=body)
        P.line([(cx + 6, ey - 3), (cx + 3, ey - 2)], 170, clip=body)
        P.line([(cx + 9, 12.0), (cx + 7, 18.0), (cx + 10, 23.0), (cx + 8, 28.0), (cx + 11, 35.0)], 230, clip=body)
    else:
        # 연꽃 당좌: 꽃잎 여덟 장과 가운데 씨방
        for a in range(8):
            ang = a * math.pi / 4.0
            x1, y1 = cx + math.cos(ang) * 2.0, ey + math.sin(ang) * 2.0
            x2, y2 = cx + math.cos(ang) * 4.6, ey + math.sin(ang) * 4.6
            P.line([(x1, y1), (x2, y2)], 170, clip=body)
        P.line([(cx - 5, ey), (cx - 3, ey - 4), (cx, ey - 5), (cx + 3, ey - 4), (cx + 5, ey), (cx + 3, ey + 4), (cx, ey + 5), (cx - 3, ey + 4), (cx - 5, ey)], 200, clip=body)
        P.dot(cx - 0.5, ey - 0.5, 255)
    return P.render()


def build():
    out = {}
    img = sheet([[jangseung(False), jangseung(True)]], 16, 32, 2)
    img.save(out_path("sprites", "jangseung.png"))
    out["jangseung"] = img
    img = stele()
    img.save(out_path("sprites", "stele.png"))
    out["stele"] = img
    img = sotdae()
    img.save(out_path("sprites", "sotdae.png"))
    out["sotdae"] = img
    img = sheet([[temple_bell(0), temple_bell(1), temple_bell(2)]], 40, 48, 3)
    img.save(out_path("sprites", "temple_bell.png"))
    out["temple_bell"] = img
    return out


if __name__ == "__main__":
    import sys
    imgs = build()
    if len(sys.argv) > 1:
        for name, img in imgs.items():
            preview(img, "%s/%s_preview.png" % (sys.argv[1], name), 8)
    print("props done")
