"""배경 소품 생성기: 장승(체크포인트), 바위 글씨 받침돌 등.

월드에 그려지는 것이라 소리가 지나갈 때만 윤곽이 드러난다.
값 255는 먹선, 낮은 값은 안쪽 면. 회색조로만 그린다.

실행: python3 tools/gen_props.py [미리보기 폴더]
"""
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


def build():
    frames = [[jangseung(False), jangseung(True)]]
    img = sheet(frames, 16, 32, 2)
    img.save(out_path("sprites", "jangseung.png"))
    return {"jangseung": img}


if __name__ == "__main__":
    import sys
    imgs = build()
    if len(sys.argv) > 1:
        for name, img in imgs.items():
            preview(img, "%s/%s_preview.png" % (sys.argv[1], name), 6)
    print("props done")
