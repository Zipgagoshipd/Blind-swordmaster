"""임시 아트 생성 공용 도구.

모든 그림은 회색조로 그린다. 게임 안에서 소리 색으로 물들이기 때문이다.
값 255는 먹선(가장 밝게 드러나는 선), 낮은 값은 안쪽 면이다.
"""
import os
import random
import zlib

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")

INK = 255     # 윤곽선
BRIGHT = 210  # 칼날, 지팡이 같은 소품
MID = 150     # 안쪽 주름, 띠
DIM = 95      # 흐린 무늬
FILL = 30     # 안쪽 면


def out_path(*parts):
    path = os.path.join(ASSETS, *parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    return path


class Layered:
    """실루엣/세부/소품을 따로 그린 뒤 먹선 처리해서 합친다."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.sil = Image.new("L", (w, h), 0)
        self.det = Image.new("L", (w, h), 0)
        self.acc = Image.new("L", (w, h), 0)
        self.ds = ImageDraw.Draw(self.sil)
        self.dd = ImageDraw.Draw(self.det)
        self.da = ImageDraw.Draw(self.acc)

    # 실루엣 도형
    def poly(self, pts):
        self.ds.polygon([(round(x), round(y)) for x, y in pts], fill=255)

    def rect(self, x0, y0, x1, y1):
        self.ds.rectangle([round(x0), round(y0), round(x1), round(y1)], fill=255)

    def ellipse(self, x0, y0, x1, y1):
        self.ds.ellipse([round(x0), round(y0), round(x1), round(y1)], fill=255)

    def limb(self, p0, p1, width=2):
        self.ds.line([(round(p0[0]), round(p0[1])), (round(p1[0]), round(p1[1]))], fill=255, width=width)

    def limb_path(self, pts, width=2):
        self.ds.line([(round(x), round(y)) for x, y in pts], fill=255, width=width)

    # 안쪽 세부 선
    def detail(self, pts, value=MID, width=1):
        self.dd.line([(round(x), round(y)) for x, y in pts], fill=value, width=width)

    def detail_px(self, x, y, value=MID):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.det.putpixel((int(x), int(y)), value)

    # 실루엣 바깥에 그려지는 소품 선
    def prop(self, pts, value=BRIGHT, width=1):
        self.da.line([(round(x), round(y)) for x, y in pts], fill=value, width=width)

    def prop_px(self, x, y, value=BRIGHT):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.acc.putpixel((int(x), int(y)), value)

    def render(self, fill=FILL, ink=INK):
        """실루엣 가장자리는 먹선, 안쪽은 어두운 면, 그 위에 세부와 소품."""
        w, h = self.w, self.h
        sil = self.sil.load()
        det = self.det.load()
        acc = self.acc.load()
        out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        px = out.load()
        for y in range(h):
            for x in range(w):
                v = 0
                if sil[x, y]:
                    edge = False
                    for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                        if nx < 0 or ny < 0 or nx >= w or ny >= h or not sil[nx, ny]:
                            edge = True
                            break
                    v = ink if edge else max(fill, det[x, y])
                if acc[x, y]:
                    v = max(v, acc[x, y])
                if v:
                    px[x, y] = (v, v, v, 255)
        return out


def sheet(frames_by_row, fw, fh, cols):
    """행마다 프레임 목록을 받아 한 장의 시트로 붙인다."""
    rows = len(frames_by_row)
    img = Image.new("RGBA", (fw * cols, fh * rows), (0, 0, 0, 0))
    for r, frames in enumerate(frames_by_row):
        for c, fr in enumerate(frames):
            img.paste(fr, (c * fw, r * fh))
    return img


def preview(img, path, scale=4, bg=(12, 12, 18)):
    """확인용 확대본. 게임에는 쓰지 않는다."""
    big = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    base = Image.new("RGBA", big.size, bg + (255,))
    base.alpha_composite(big)
    base.save(path)


def rng_for(*keys):
    """같은 키면 항상 같은 난수열(파일을 다시 만들어도 모양이 같도록)."""
    return random.Random(zlib.crc32(repr(keys).encode("utf-8")))
