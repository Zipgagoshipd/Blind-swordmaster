"""소품 생성기: 장승(체크포인트), 바위 글씨 비석, 솟대(출구), 종루의 범종(보스).

월드에 그려지는 것이라 소리가 지나갈 때만 윤곽이 드러난다.
값 255는 먹선, 낮은 값은 안쪽 면. 회색조로만 그린다.

실행: python3 tools/gen_props.py [미리보기 폴더]
"""
import math

from art_common import BRIGHT, DIM, INK, MID, Layered, out_path, preview, sheet


def jangseung(active):
    """장승: 큰 눈, 팔자 수염, 관모. 활성화되면 금줄과 작은 방울이 걸린다."""
    W, H = 16, 32
    L = Layered(W, H)
    cx = 8
    # 관모
    L.rect(cx - 4, 1, cx + 3, 4)
    L.rect(cx - 6, 4, cx + 5, 5)
    # 얼굴과 몸 기둥
    L.rect(cx - 4, 5, cx + 3, 31)
    # 큰 눈
    for ex in (cx - 3, cx + 1):
        L.detail([(ex, 8), (ex + 1, 8)], value=INK)
        L.detail_px(ex, 9, MID)
    # 주먹코와 팔자 수염
    L.detail([(cx - 1, 9), (cx - 1, 11), (cx, 11)], value=MID)
    L.detail([(cx - 3, 13), (cx - 1, 12), (cx, 12), (cx + 2, 13)], value=BRIGHT)
    # 이빨 드러낸 입
    L.detail([(cx - 2, 14), (cx + 1, 14)], value=DIM)
    # 몸에 새긴 글씨 줄
    for y in range(18, 30, 3):
        L.detail([(cx - 1, y), (cx, y)], value=MID)
        L.detail_px(cx - 1, y + 1, DIM)
    # 땅에 박힌 부분
    L.detail([(cx - 4, 30), (cx + 3, 30)], value=DIM)
    if active:
        # 금줄 (새끼줄에 매단 종이)
        L.prop([(cx - 6, 16), (cx - 3, 17), (cx + 2, 17), (cx + 5, 16)], value=BRIGHT)
        for x in (cx - 4, cx, cx + 4):
            L.prop([(x, 18), (x, 20)], value=MID)
        # 작은 방울
        L.prop([(cx + 5, 16), (cx + 6, 19)], value=MID)
        L.prop_px(cx + 6, 20, INK)
        L.prop_px(cx + 7, 20, INK)
        L.prop_px(cx + 6, 21, INK)
    return L.render()


def hint_stone():
    """바위 글씨 비석: 둥근 머리의 돌판에 세로 글줄이 새겨져 있다."""
    W, H = 20, 28
    L = Layered(W, H)
    L.ellipse(3, 2, 16, 12)
    L.rect(3, 7, 16, 25)
    L.rect(1, 24, 18, 27)
    for x in (6, 9, 12):
        y = 9
        while y < 22:
            L.detail([(x, y), (x, y + 1)], value=MID)
            y += 3
    L.detail([(4, 24), (15, 24)], value=DIM)
    return L.render()


def sotdae():
    """솟대: 긴 장대 끝에 나무 새. 출구 자리에 서서 바람 소리를 낸다."""
    W, H = 16, 48
    L = Layered(W, H)
    L.limb([7, 47], [7, 10], 2)
    # 나무 새: 몸통, 목, 부리, 꼬리
    L.ellipse(3, 6, 12, 10)
    L.limb([10, 7], [12, 3], 1)
    L.limb([12, 3], [14, 3], 1)
    L.limb([3, 7], [1, 5], 1)
    L.detail([(5, 8), (9, 8)], value=MID)
    # 금줄과 종이
    L.prop([(4, 20), (7, 21), (10, 20)], value=MID)
    for x in (5, 9):
        L.prop([(x, 22), (x, 25)], value=DIM)
    L.detail([(7, 40), (8, 46)], value=DIM)
    return L.render()


def temple_bell(face):
    """종루의 범종. face: 0 눈 뜬 요괴, 1 눈 감은 요괴(맞았을 때), 2 맑아진 종."""
    W, H = 40, 48
    L = Layered(W, H)
    cx = 20
    # 용뉴(고리)와 음통
    L.rect(cx - 4, 0, cx + 2, 5)
    L.rect(cx + 4, 1, cx + 6, 6)
    # 종 몸: 어깨에서 아래로 살짝 벌어진다
    L.poly([(cx - 13, 6), (cx + 13, 6), (cx + 17, 43), (cx + 18, 47), (cx - 18, 47), (cx - 17, 43)])
    L.detail_px(cx - 2, 2, 0)
    # 상대와 하대 띠
    L.detail([(cx - 13, 9), (cx + 13, 9)], value=MID)
    L.detail([(cx - 16, 39), (cx + 16, 39)], value=MID)
    for x in range(cx - 15, cx + 16, 4):
        L.detail([(x, 41), (x + 2, 43)], value=DIM)
    # 어깨의 유곽(네모 안의 꼭지)
    for x0 in (cx - 12, cx + 5):
        L.detail([(x0, 12), (x0 + 6, 12), (x0 + 6, 19), (x0, 19), (x0, 12)], value=MID)
        for dx in (2, 4):
            for dy in (14, 17):
                L.detail_px(x0 + dx, dy, BRIGHT)
    # 당좌: 요괴의 눈 또는 연꽃
    ey = 29
    if face == 0:
        L.detail([(cx - 6, ey), (cx - 3, ey - 2), (cx + 3, ey - 2), (cx + 6, ey), (cx + 3, ey + 2), (cx - 3, ey + 2), (cx - 6, ey)], value=INK)
        L.detail([(cx, ey - 2), (cx, ey + 2)], value=INK)
        L.detail_px(cx - 1, ey, BRIGHT)
        L.detail_px(cx + 1, ey, BRIGHT)
    elif face == 1:
        # 질끈 감은 눈과 몸에 간 금
        L.detail([(cx - 6, ey), (cx - 3, ey - 2), (cx, ey + 1), (cx + 3, ey - 2), (cx + 6, ey)], value=INK)
        L.detail([(cx + 9, 10), (cx + 7, 16), (cx + 10, 22), (cx + 8, 26)], value=BRIGHT)
    else:
        for a in range(8):
            ang = a * math.pi / 4
            L.detail_px(round(cx + math.cos(ang) * 4), round(ey + math.sin(ang) * 4), MID)
        L.detail_px(cx, ey, BRIGHT)
    return L.render()


def build():
    out = {}
    img = sheet([[jangseung(False), jangseung(True)]], 16, 32, 2)
    img.save(out_path("sprites", "jangseung.png"))
    out["jangseung"] = img
    img = hint_stone()
    img.save(out_path("sprites", "hint_stone.png"))
    out["hint_stone"] = img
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
            preview(img, "%s/%s_preview.png" % (sys.argv[1], name), 6)
    print("props done")
