"""지형 타일 생성기.

타일 하나는 16x16. 열(0~15)은 공기와 맞닿은 면의 비트(위1, 오른2, 아래4, 왼8),
행 0~2는 같은 모양의 변형, 행 3은 발판(외톨이, 왼끝, 가운데, 오른끝).
먹으로 그은 듯 바깥 면에만 굵기가 흔들리는 선을 긋고 안쪽은 어둡게 둔다.

실행: python3 tools/gen_tiles.py
"""
from PIL import Image, ImageDraw

from art_common import FILL, INK, out_path, preview, rng_for

T = 16
THEMES = ["bamboo", "village", "temple", "tower"]
UP, RIGHT, DOWN, LEFT = 1, 2, 4, 8


def ink_edge(px, rng, side, thick_max=2):
    """한 면에 붓선. 양 끝은 타일 경계에 맞추고 가운데만 굵기를 흔든다."""
    for i in range(T):
        # 끝 두 칸은 이웃 타일과 이어지도록 굵기 1로 고정
        thick = 1 if i in (0, T - 1) else rng.choice([1, 1, 2, 2, 2] if thick_max == 2 else [1])
        dry = rng.random() < 0.08  # 마른 붓 자국
        for t in range(thick):
            if side == UP:
                x, y = i, t
            elif side == DOWN:
                x, y = i, T - 1 - t
            elif side == LEFT:
                x, y = t, i
            else:
                x, y = T - 1 - t, i
            v = 170 if (dry and t == 0) else INK
            px[x, y] = max(px[x, y], v)


def hatch_near(px, rng, mask):
    """드러난 면 가까이에 짧은 빗금. 깊이감용."""
    for _ in range(5):
        side = rng.choice([s for s in (UP, RIGHT, DOWN, LEFT) if mask & s] or [0])
        if side == 0:
            return
        a = rng.randint(3, T - 5)
        d = rng.randint(3, 5)
        for k in range(2):
            if side == UP:
                x, y = a + k, d + k
            elif side == DOWN:
                x, y = a + k, T - 1 - d + k
            elif side == LEFT:
                x, y = d + k, a + k
            else:
                x, y = T - 1 - d + k, a + k
            if 0 <= x < T and 0 <= y < T:
                px[x, y] = max(px[x, y], 100)


def texture(px, rng, theme, var):
    """안쪽 무늬. 소리가 닿으면 희미하게 결이 보인다."""
    if theme == "bamboo":
        for _ in range(7):
            px[rng.randrange(T), rng.randrange(T)] = rng.choice([52, 60, 70])
        if var == 1:  # 작은 돌
            x, y = rng.randint(3, 10), rng.randint(5, 11)
            for dx, dy in ((0, 0), (1, 0), (2, 0), (0, 1), (2, 1), (1, 2)):
                px[x + dx, y + dy] = 78
        if var == 2:  # 뿌리
            x, y = rng.randint(2, 6), rng.randint(4, 8)
            for k in range(7):
                px[min(T - 1, x + k), min(T - 1, y + k // 3)] = 64
    elif theme == "village":
        for row in (5, 11):
            off = rng.randint(0, 3)
            for x in range(T):
                if (x + off) % 9 != 0:
                    px[x, row] = 48
        for _ in range(4):
            px[rng.randrange(T), rng.randrange(T)] = 62
    elif theme == "temple":
        stagger = 4 if var % 2 else 0
        for x in range(T):
            px[x, 7] = 56
            px[x, 15] = max(px[x, 15], 44)
        for y in range(T):
            x0 = (stagger + (0 if y < 8 else 8)) % T
            px[x0, y] = 56
        for _ in range(3):
            px[rng.randrange(T), rng.randrange(T)] = 70
    elif theme == "tower":
        for row in (3, 7, 11, 15):
            for x in range(T):
                if rng.random() < 0.85:
                    px[x, row] = 50
        kx, ky = rng.randint(3, 12), rng.choice([5, 9, 13])
        px[kx, ky] = 80
        px[kx + 1, ky] = 66


def top_dressing(px, rng, theme):
    """윗면 장식: 대숲은 풀, 마을은 흙덩이, 절은 이끼, 종루는 못."""
    if theme == "bamboo":
        for _ in range(3):
            x = rng.randint(1, T - 2)
            h = rng.randint(1, 2)
            for y in range(2, 2 + h):
                px[x, y] = 140
    elif theme == "temple":
        for _ in range(2):
            x = rng.randint(1, T - 3)
            px[x, 2] = 120
            px[x + 1, 2] = 120
    elif theme == "tower":
        x = rng.choice([3, 12])
        px[x, 3] = 150
    else:
        for _ in range(2):
            px[rng.randint(1, T - 2), 2] = 110


def solid_tile(theme, mask, var):
    rng = rng_for("tile", theme, mask, var)
    img = Image.new("L", (T, T), FILL - 8)
    px = img.load()
    texture(px, rng, theme, var)
    hatch_near(px, rng, mask)
    if mask & UP:
        top_dressing(px, rng, theme)
    for side in (UP, RIGHT, DOWN, LEFT):
        if mask & side:
            ink_edge(px, rng, side, 2 if side in (UP, DOWN) else 2)
    rgba = Image.new("RGBA", (T, T))
    rp = rgba.load()
    for y in range(T):
        for x in range(T):
            v = px[x, y]
            rp[x, y] = (v, v, v, 255)
    return rgba


def platform_tile(theme, kind):
    """kind: 0 외톨이, 1 왼끝, 2 가운데, 3 오른끝. 윗쪽 5픽셀만 쓴다."""
    rng = rng_for("plat", theme, kind)
    img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x0 = 1 if kind in (0, 1) else 0
    x1 = T - 2 if kind in (0, 3) else T - 1
    body = (FILL, FILL, FILL, 255)
    d.rectangle([x0, 0, x1, 4], fill=body)
    if theme == "bamboo":
        # 대나무 장대 두 개를 묶은 발판
        d.line([x0, 0, x1, 0], fill=(INK,) * 3 + (255,))
        d.line([x0, 4, x1, 4], fill=(170,) * 3 + (255,))
        d.line([x0, 2, x1, 2], fill=(90,) * 3 + (255,))
        for x in range(x0 + 3, x1, 6):
            d.line([x, 0, x, 4], fill=(120,) * 3 + (255,))
    else:
        d.line([x0, 0, x1, 0], fill=(INK,) * 3 + (255,))
        d.line([x0, 4, x1, 4], fill=(150,) * 3 + (255,))
        grain = rng.randint(1, 3)
        d.line([x0 + 1, grain, x1 - 1, grain], fill=(70,) * 3 + (255,))
        if theme == "tower":
            for x in range(x0 + 4, x1, 8):
                d.point((x, 2), fill=(180,) * 3 + (255,))
    if kind in (0, 1):
        d.line([x0, 0, x0, 4], fill=(INK,) * 3 + (255,))
        if theme != "bamboo":
            d.line([x0 + 2, 5, x0 + 2, 8], fill=(120,) * 3 + (255,))  # 받침
    if kind in (0, 3):
        d.line([x1, 0, x1, 4], fill=(INK,) * 3 + (255,))
        if theme != "bamboo":
            d.line([x1 - 2, 5, x1 - 2, 8], fill=(120,) * 3 + (255,))
    return img


def spikes_tile():
    """땅 가시. 소리를 내지 않아 지팡이나 방울로만 드러난다."""
    img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    w = (INK, INK, INK, 255)
    for i, x in enumerate(range(1, T, 4)):
        h = 6 if i % 2 == 0 else 5
        d.line([x, T - 1, x + 1, T - 1 - h], fill=w)
        d.line([x + 1, T - 1 - h, x + 3, T - 1], fill=w)
    d.line([0, T - 1, T - 1, T - 1], fill=w)
    return img


def build():
    for theme in THEMES:
        atlas = Image.new("RGBA", (T * 16, T * 4), (0, 0, 0, 0))
        for var in range(3):
            for mask in range(16):
                atlas.paste(solid_tile(theme, mask, var), (mask * T, var * T))
        for kind in range(4):
            atlas.paste(platform_tile(theme, kind), (kind * T, 3 * T))
        atlas.save(out_path("tiles", "tiles_%s.png" % theme))
    spikes_tile().save(out_path("sprites", "spikes.png"))


if __name__ == "__main__":
    build()
    print("tiles done")
