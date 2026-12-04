"""앱 아이콘: 어둠 속에서 지팡이 소리로 드러난 검객.

게임 속 잔상과 같은 방식으로 물들인다 (먹선은 청백, 안쪽 면은 같은 색을 어둡게).
지팡이 끝에서 소리 고리가 퍼지고, 발밑 땅이 호박빛으로 드러난다.
작은 칸에 픽셀로 그린 뒤 정수배로 키운다.

실행: python3 tools/gen_icon.py
결과: assets/icons/icon.png      256x256, 프로젝트 아이콘 (창, exe, 옛 안드로이드)
      assets/icons/icon_fg.png   432x432, 안드로이드 적응형 아이콘 앞 (투명 바탕)
      assets/icons/icon_bg.png   432x432, 안드로이드 적응형 아이콘 뒤
      assets/icons/icon_mono.png 432x432, 안드로이드 단색 테마 아이콘 (흰색, 밝은 선일수록 진하다)
"""
import math
import os

from PIL import Image

from art_common import ASSETS, out_path

INK_BG = (5, 5, 8)
P1 = (0xbf, 0xe3, 0xff)          # 1P 청백 (sound_vision.gd 의 COL_P1)
ENV = (0xf0, 0xa8, 0x30)         # 환경 호박 (COL_ENV)

FRAME_W, FRAME_H = 64, 48        # 검객 그림 한 칸
SOLID = 0.85                     # ghost.gdshader 와 같은 값
FILL_DARK = 0.14


def smoothstep(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def ghost_figure():
    """검객 서 있는 첫 칸을 잔상 색으로 물들여 꼭 맞게 잘라 돌려준다."""
    sheet = Image.open(os.path.join(ASSETS, "sprites", "swordsman.png")).convert("RGBA")
    frame = sheet.crop((0, 0, FRAME_W, FRAME_H))
    out = Image.new("RGBA", frame.size, (0, 0, 0, 0))
    src, dst = frame.load(), out.load()
    for y in range(FRAME_H):
        for x in range(FRAME_W):
            r, g, b, a = src[x, y]
            if a == 0:
                continue
            lum = (r + g + b) / (3 * 255)
            line = smoothstep(0.32, 0.9, lum)
            k = (FILL_DARK + lum * 0.55) * (1.0 - line) + line
            alpha = a / 255 * (SOLID * (1.0 - line) + line)
            # 먹빛 바탕 위에 얹은 색으로 굳힌다 (뒤의 고리가 몸을 뚫고 보이지 않게)
            col = [P1[i] * k * alpha + INK_BG[i] * (1.0 - alpha) for i in range(3)]
            dst[x, y] = tuple(round(c) for c in col) + (255 if a >= 128 else 0,)
    return out.crop(out.getbbox())


def blend(px, x, y, col, a):
    """한 칸 위에 색을 a 만큼 얹는다 (바탕이 투명해도 된다)."""
    if a <= 0.0:
        return
    r, g, b, da = px[x, y]
    da /= 255
    oa = a + da * (1.0 - a)
    if oa <= 0.0:
        return
    mix = [(col[i] * a + (r, g, b)[i] * da * (1.0 - a)) / oa for i in range(3)]
    px[x, y] = tuple(round(c) for c in mix) + (round(oa * 255),)


def ring(px, size, cx, cy, radius, col, a, floor_y):
    """땅 위로만 보이는 한 칸 두께의 소리 고리"""
    steps = max(24, int(radius * 8))
    seen = set()
    for i in range(steps):
        t = math.pi * i / (steps - 1)
        x = round(cx + math.cos(t) * radius)
        y = round(cy - math.sin(t) * radius)
        if (x, y) in seen or not (0 <= x < size and 0 <= y < floor_y):
            continue
        seen.add((x, y))
        blend(px, x, y, col, a)


def foreground(size, view):
    """검객, 소리 고리, 드러난 땅 (바탕은 투명). view 는 가운데 보이는 칸 수."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    fig = ghost_figure()
    margin = (size - view) // 2
    fx = (size - fig.width) // 2
    floor_y = margin + round(view * 0.70)          # 고리가 위로 퍼질 자리를 남긴다
    fy = floor_y - fig.height + 1
    px = img.load()
    cx = size / 2 - 0.5
    # 소리 고리: 발밑에서 퍼진다. 가슴께와 갓 위를 지나게 그림 키에 맞춘다.
    # 안쪽 고리가 밝고 바깥은 옅다, 고리마다 안쪽에 흐린 꼬리
    for k, a in ((0.55, 0.6), (1.07, 0.32)):
        radius = round(fig.height * k)
        ring(px, size, cx, floor_y, radius, P1, a, floor_y)
        ring(px, size, cx, floor_y, radius - 1.0, P1, a * 0.3, floor_y)
    # 드러난 땅: 가운데가 밝고 양끝으로 옅어지는 호박빛 줄
    half = view * 0.42
    for x in range(size):
        d = abs(x + 0.5 - size / 2) / half
        if d >= 1.0:
            continue
        a = 1.0 - d * d
        blend(px, x, floor_y + 1, ENV, 0.95 * a)
        if floor_y + 2 < size:
            blend(px, x, floor_y + 2, ENV, 0.3 * a)
    img.alpha_composite(fig, (fx, fy))
    return img


def monochrome(img):
    """단색 테마 아이콘: 흰색에 밝기만큼의 진하기 (먹선은 또렷하고 안쪽 면은 옅다)"""
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    src, dst = img.load(), out.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = src[x, y]
            if a == 0:
                continue
            lum = max(r, g, b) / 255
            k = min(1.0, max(0.0, (lum - 0.08) / 0.7))
            dst[x, y] = (255, 255, 255, round(a * k))
    return out


def background(size):
    """먹빛 바탕에 가운데가 아주 조금 밝은 층 셋"""
    img = Image.new("RGBA", (size, size), INK_BG + (255,))
    px = img.load()
    c = size / 2
    for y in range(size):
        for x in range(size):
            d = math.hypot(x + 0.5 - c, y + 0.5 - c) / (size * 0.5)
            step = 3 - min(3, int(d * 3.2))        # 0..3 층
            if step <= 0:
                continue
            blend(px, x, y, P1, 0.022 * step)
    return img


def scaled(img, factor):
    return img.resize((img.width * factor, img.height * factor), Image.NEAREST)


def main():
    # 프로젝트 아이콘: 52칸을 5배로 키워 가운데 256 을 쓴다
    full = background(52)
    full.alpha_composite(foreground(52, 52))
    scaled(full, 5).crop((2, 2, 258, 258)).save(out_path("icons", "icon.png"))
    # 적응형 아이콘: 72칸을 6배 (432). 가운데 48칸이 보이는 자리다.
    fg = foreground(72, 48)
    scaled(fg, 6).save(out_path("icons", "icon_fg.png"))
    scaled(background(72), 6).save(out_path("icons", "icon_bg.png"))
    scaled(monochrome(fg), 6).save(out_path("icons", "icon_mono.png"))
    print("icons: icon.png, icon_fg.png, icon_bg.png, icon_mono.png")


if __name__ == "__main__":
    main()
