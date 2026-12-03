"""풍경 그림 조각: 산, 대나무, 초가, 기와집, 돌담, 나무, 소나무, 탑, 석등, 구름.

먼 배경(gen_far.py)과 배경 소품(gen_backdrop.py)이 같이 쓴다. 모두 scene.Scene 에 그린다.
크기는 인자로 받으므로 같은 조각을 먼 배경에는 작게, 소품에는 크게 쓴다.
"""
import math

from scene import Mat

# 자주 쓰는 면 성질 (밝기는 바깥 윤곽 255 기준. render(level) 이 통째로 눌러 준다)
WOOD = Mat(34, rim=70, shade=22, inner=150)
STALK = Mat(40, rim=92, shade=26, inner=170)
LEAF = Mat(30, rim=60, shade=24, inner=150)
THATCH = Mat(40, rim=88, shade=26, inner=160)
PLASTER = Mat(52, rim=96, shade=36, inner=170)
TILE_ROOF = Mat(30, rim=78, shade=20, inner=165)
STONE = Mat(38, rim=86, shade=24, inner=160)
DARK = Mat(10, rim=26, shade=8, inner=140)
FAR = Mat(12, rim=30, shade=8, inner=160)


def periodic(width, terms, rng):
    """폭 width 로 되풀이되는 굽이 곡선. terms: (몇 번 굽이, 높이) 목록."""
    phases = [(k, a, rng.uniform(0, math.tau)) for k, a in terms]
    return lambda x: sum(a * math.sin(math.tau * k * x / width + p) for k, a, p in phases)


# ---------------------------------------------------------------- 산

def ridge(sc, rng, mat, base, terms, cun=0, cun_lum=120):
    """능선 하나: base 높이에서 굽이치는 산 실루엣. cun 개만큼 능선에서 비스듬히 내려 긋는 준법 잔선."""
    f = periodic(sc.w, terms, rng)
    lab = sc.part(mat)
    pts = [(x, base - f(x)) for x in range(0, sc.cw + 2, 2)]
    sc.poly(lab, pts + [(sc.cw + 2, sc.h + 2), (0, sc.h + 2)])
    for _ in range(cun):
        x0 = rng.uniform(0, sc.w)
        d = rng.choice((-1, 1))
        ln = rng.uniform(4, 10)

        def one(x, d=d, ln=ln):
            y = base - f(x) + 2
            sc.line([(x, y), (x + d * ln * 0.5, y + ln)], cun_lum, clip=lab)
        sc.wrap(one, x0)
    return f


# ---------------------------------------------------------------- 대나무

def bamboo(sc, rng, x, ground, top, width, lean, stalk=STALK, leaf=LEAF, leafy=1.0, node_lum=175,
           twig_lum=150, leaf_size=1.0):
    """대나무 한 그루: 아래는 곧고 위로 갈수록 살짝 휘는 줄기, 마디, 윗마디에서 뻗은 잔가지와 잎 다발."""
    lab = sc.part(stalk)
    span = max(1.0, ground - top)

    def cx(y):
        t = (ground - y) / span
        return x + lean * t * t

    pts = [(cx(y), y) for y in range(int(ground), int(top) - 1, -3)] + [(cx(top), top)]
    sc.stroke(lab, pts, width)
    nodes = []
    y = ground - rng.randint(5, 12)
    while y > top + 3:
        c = cx(y)
        sc.line([(c - width / 2.0, y), (c + width / 2.0 - 1, y)], node_lum, clip=lab)
        nodes.append((c, y))
        y -= rng.randint(11, 17) * (0.6 + 0.4 * width / 3.0)
    lv = sc.part(leaf)
    for c, y in nodes:
        if y > ground - span * 0.4 or rng.random() > 0.6 * leafy:
            continue
        d = rng.choice((-1, 1))
        tx = c + d * rng.uniform(4, 9) * leaf_size
        ty = y - rng.uniform(1, 5) * leaf_size
        sc.line([(c + d * width / 2.0, y), (tx, ty)], twig_lum)
        leaves(sc, rng, lv, tx, ty, d, rng.randint(3, 5), leaf_size)
    # 꼭대기 잎
    if rng.random() < leafy:
        leaves(sc, rng, lv, cx(top), top, rng.choice((-1, 1)), rng.randint(2, 4), leaf_size)
    return cx


def leaves(sc, rng, lab, x, y, d, n, size=1.0):
    """잔가지 끝에 늘어진 댓잎 다발: 바깥으로 뻗었다가 아래로 처진다."""
    for k in range(n):
        ang = math.radians(rng.uniform(-25, 75)) if d > 0 else math.radians(180 - rng.uniform(-25, 75))
        ln = rng.uniform(6.5, 10.5) * size
        wd = rng.uniform(1.8, 2.6) * size
        ca, sa = math.cos(ang), math.sin(ang)
        px, py = -sa, ca
        bx, by = x + ca * 0.5, y + sa * 0.5

        def at(t, s):
            return (bx + ca * ln * t + px * s, by + sa * ln * t + py * s)

        sc.poly(lab, [at(0, 0), at(0.3, wd / 2.0), at(1.0, 0), at(0.3, -wd / 2.0)])


# ---------------------------------------------------------------- 집

def thatched_house(sc, rng, x, ground, w, h, roof=THATCH, wall=PLASTER, wood=WOOD, stone=STONE, level_detail=1.0):
    """초가: 돌 기단, 흙벽에 나무 기둥, 창호문, 둥글게 부푼 짚 지붕과 새끼줄 그물."""
    base_h = max(2, round(h * 0.1))
    wall_h = round(h * 0.42)
    st = sc.part(stone)
    sc.rect(st, x, ground - base_h, x + w, ground)
    wl = sc.part(wall)
    sc.rect(wl, x + 2, ground - base_h - wall_h, x + w - 2, ground - base_h)
    wd = sc.part(wood)
    posts = max(2, round(w / 14))
    for k in range(posts + 1):
        px = x + 2 + (w - 5) * k / posts
        sc.rect(wd, px, ground - base_h - wall_h, px + 1, ground - base_h)
    # 창호문: 문살
    dx0 = x + w * 0.3
    dx1 = x + w * 0.5
    dy0 = ground - base_h - wall_h * 0.85
    dy1 = ground - base_h - 1
    sc.line([(dx0, dy0), (dx1, dy0), (dx1, dy1), (dx0, dy1), (dx0, dy0)], 150, clip=wl)
    for k in range(1, 3):
        xx = dx0 + (dx1 - dx0) * k / 3
        sc.line([(xx, dy0), (xx, dy1)], 110, clip=wl)
    sc.line([(dx0, (dy0 + dy1) / 2), (dx1, (dy0 + dy1) / 2)], 110, clip=wl)
    # 짚 지붕: 처마가 벽 밖으로 나오고 위가 둥글게 부푼다
    rf = sc.part(roof)
    eave = ground - base_h - wall_h + 1
    over = max(3, w * 0.12)
    rh = h - base_h - wall_h
    pts = []
    for k in range(25):
        t = k / 24.0
        xx = x - over + (w + over * 2) * t
        bulge = math.sin(math.pi * t) ** 0.6
        pts.append((xx, eave - rh * bulge))
    pts += [(x + w + over, eave + 1), (x - over, eave + 1)]
    sc.poly(rf, pts)
    # 새끼줄 그물: 지붕을 가로지르는 줄과 세로 줄
    for k in range(1, 4):
        t = k / 4.0
        yy = eave - rh * t * 0.85
        sc.line([(x - over + over * t * 2, yy + 1), (x + w + over - over * t * 2, yy + 1)], 120, clip=rf)
    for k in range(1, max(3, round(w / 8))):
        t = k / max(3, round(w / 8))
        xx = x - over + (w + over * 2) * t
        top = eave - rh * math.sin(math.pi * t) ** 0.6
        sc.line([(xx, top + 1), (xx + (t - 0.5) * 3, eave)], 100, clip=rf)
    # 처마 끝 짚 올
    for xx in range(int(x - over + 1), int(x + w + over), 3):
        sc.dot(xx, eave + 1, 120)


def tiled_house(sc, rng, x, ground, w, h, roof=TILE_ROOF, wall=PLASTER, wood=WOOD, stone=STONE):
    """기와집: 높은 기단, 굵은 기둥, 위로 휘어 올라간 처마 끝, 기와골."""
    base_h = max(3, round(h * 0.14))
    wall_h = round(h * 0.4)
    st = sc.part(stone)
    sc.rect(st, x - 1, ground - base_h, x + w + 1, ground)
    for k in range(1, 3):
        sc.line([(x, ground - base_h * k / 3.0), (x + w, ground - base_h * k / 3.0)], 120, clip=st)
    wl = sc.part(wall)
    sc.rect(wl, x + 2, ground - base_h - wall_h, x + w - 2, ground - base_h)
    wd = sc.part(wood)
    cols = max(2, round(w / 12))
    for k in range(cols + 1):
        px = x + 2 + (w - 6) * k / cols
        sc.rect(wd, px, ground - base_h - wall_h, px + 2, ground - base_h)
    sc.rect(wd, x + 2, ground - base_h - wall_h, x + w - 2, ground - base_h - wall_h + 2)
    for k in range(cols):
        x0 = x + 4 + (w - 6) * k / cols
        x1 = x + 2 + (w - 6) * (k + 1) / cols
        if x1 - x0 > 4:
            for yy in range(int(ground - base_h - wall_h + 5), int(ground - base_h - 2), 3):
                sc.line([(x0 + 1, yy), (x1 - 1, yy)], 95, clip=wl)
    # 지붕: 가운데는 낮게 휘고 양 끝 처마는 들린다
    rf = sc.part(roof)
    eave = ground - base_h - wall_h + 2
    over = max(4, w * 0.18)
    rh = h - base_h - wall_h
    bot_pts = []
    for k in range(31):
        t = k / 30.0
        xx = x - over + (w + over * 2) * t
        lift = (abs(t - 0.5) * 2) ** 3 * rh * 0.35
        bot_pts.append((xx, eave - lift))
    ridge_y = eave - rh
    sc.poly(rf, [(x + w * 0.15, ridge_y), (x + w * 0.85, ridge_y)] + list(reversed(bot_pts)))
    # 용마루
    sc.rect(sc.part(roof), x + w * 0.12, ridge_y - 2, x + w * 0.88, ridge_y)
    # 기와골
    n = max(4, round(w / 4))
    for k in range(1, n):
        t = k / n
        xx = x - over + (w + over * 2) * t
        lift = (abs(t - 0.5) * 2) ** 3 * rh * 0.35
        xt = x + w * 0.15 + w * 0.7 * t
        sc.line([(xt, ridge_y + 1), (xx, eave - lift - 1)], 120, clip=rf)


def stone_wall(sc, rng, x0, x1, ground, h, stone=STONE, cap=TILE_ROOF):
    """돌담: 둥근 막돌을 쌓고 위에 기와를 얹었다."""
    st = sc.part(Mat(stone.fill, stone.rim, stone.shade, stone.inner, group="wall"))
    sc.rect(st, x0, ground - h, x1, ground)
    y = ground
    row = 0
    while y > ground - h + 2:
        rh = rng.randint(3, 5)
        xx = x0 + (row % 2) * 3
        while xx < x1:
            sw = rng.randint(5, 9)
            sc.line([(xx, y - rh), (min(x1, xx + sw), y - rh)], 125, clip=st)
            sc.line([(xx, y), (xx, y - rh)], 110, clip=st)
            xx += sw
        y -= rh
        row += 1
    cp = sc.part(cap)
    sc.poly(cp, [(x0 - 2, ground - h + 1), (x0 + 1, ground - h - 3), (x1 - 1, ground - h - 3), (x1 + 2, ground - h + 1)])


# ---------------------------------------------------------------- 나무

def round_tree(sc, rng, x, ground, h, trunk=WOOD, leaf=LEAF, spread=1.0):
    """정자나무: 굵게 갈라지는 줄기와 둥근 잎덩이 여러 개."""
    tr = sc.part(trunk)
    top = ground - h * 0.55
    sc.poly(tr, [(x - h * 0.07, ground), (x + h * 0.07, ground), (x + h * 0.035, top), (x - h * 0.035, top)])
    for d in (-1, 1):
        sc.capsule(tr, (x, top + h * 0.08), (x + d * h * 0.22 * spread, top - h * 0.12), h * 0.03, h * 0.015)
    blobs = []
    for _ in range(9):
        bx = x + rng.uniform(-0.38, 0.38) * h * spread
        by = top - h * rng.uniform(0.1, 0.42)
        r = h * rng.uniform(0.12, 0.2)
        blobs.append((bx, by, r))
    blobs.sort(key=lambda b: -b[1])
    for bx, by, r in blobs:
        lb = sc.part(Mat(leaf.fill, leaf.rim, leaf.shade, 130, group="canopy"))
        sc.ellipse(lb, bx, by, r * 1.15, r * 0.85)
        for _ in range(3):
            a = rng.uniform(math.pi * 1.1, math.pi * 1.9)
            sc.line([(bx + math.cos(a) * r * 0.5, by + math.sin(a) * r * 0.4),
                     (bx + math.cos(a) * r * 0.8, by + math.sin(a) * r * 0.6)], 110, clip=lb)


def persimmon(sc, rng, x, ground, h, trunk=WOOD, leaf=LEAF):
    """감나무: 비틀린 줄기에서 갈라진 가지, 가지 끝마다 잎덩이, 주렁주렁 매달린 감."""
    tr = sc.part(trunk)
    pts = [(x, ground)]
    cx, cy = x, ground
    for k in range(4):
        cx += rng.uniform(-2.0, 2.0)
        cy -= h * 0.13
        pts.append((cx, cy))
    sc.stroke(tr, pts, max(2, h * 0.06))
    tips = []
    for k in range(7):
        sx, sy = pts[min(4, 2 + k // 3)]
        d = -1 if k % 2 == 0 else 1
        reach = rng.uniform(0.12, 0.3) * h
        ex = sx + d * reach
        ey = sy - rng.uniform(0.08, 0.3) * h
        mx = (sx + ex) / 2 + rng.uniform(-2, 2)
        my = min(sy, ey) - rng.uniform(1, 4)
        sc.stroke(tr, [(sx, sy), (mx, my), (ex, ey)], max(1, h * 0.022))
        tips.append((ex, ey))
    tips.append((pts[-1][0], pts[-1][1] - h * 0.06))
    for ex, ey in tips:
        lv = sc.part(Mat(leaf.fill, leaf.rim, leaf.shade, 120, group="persimmon"))
        for _ in range(9):
            sc.ellipse(lv, ex + rng.uniform(-7, 7), ey + rng.uniform(-6, 2), rng.uniform(2.4, 3.8), rng.uniform(1.6, 2.4))
    fruit = Mat(70, rim=140, shade=50, inner=200)
    for ex, ey in tips[:6]:
        for _ in range(2):
            fx, fy = ex + rng.uniform(-5, 5), ey + rng.uniform(1, 5)
            sc.line([(fx, fy - 2), (fx, fy - 1)], 120)
            sc.ellipse(sc.part(fruit), fx, fy + 1, 1.7, 1.5)


def pine(sc, rng, x, ground, h, trunk=WOOD, leaf=LEAF, lean=None):
    """소나무: 비스듬히 비틀린 줄기, 껍질 비늘, 층층이 납작한 솔잎 덩이. lean 은 기우는 쪽 (-1, 1)."""
    tr = sc.part(trunk)
    pts = [(x, ground)]
    cx, cy = x, ground
    lean = rng.choice((-1, 1)) if lean is None else lean
    for k in range(6):
        cx += lean * h * rng.uniform(0.02, 0.07) * (1 if k < 4 else -1)
        cy -= h * 0.15
        pts.append((cx, cy))
    width = max(2, h * 0.07)
    for k in range(len(pts) - 1):
        sc.capsule(tr, pts[k], pts[k + 1], width * (1 - k / 7.0) / 2 + 0.5, width * (1 - (k + 1) / 7.0) / 2 + 0.5)
    for k in range(2, len(pts) - 1, 1):
        px, py = pts[k]
        sc.line([(px - 1, py + 2), (px + 1, py)], 120, clip=tr)
    pads = []
    for k in range(3, len(pts)):
        px, py = pts[k]
        for d in ((-1, 1) if k < len(pts) - 1 else (0,)):
            bx = px + d * h * rng.uniform(0.15, 0.3)
            by = py - h * rng.uniform(0.0, 0.06)
            if d != 0:
                sc.stroke(tr, [(px, py), ((px + bx) / 2, py - 2), (bx, by)], max(1, width * 0.4))
            pads.append((bx, by))
    for bx, by in pads:
        lb = sc.part(Mat(leaf.fill, leaf.rim, leaf.shade, 140, group="pine"))
        rw = h * rng.uniform(0.13, 0.2)
        rh = h * rng.uniform(0.045, 0.07)
        sc.ellipse(lb, bx, by - rh * 0.4, rw, rh)
        for k in range(int(rw / 2)):
            xx = bx - rw + 2 + k * 4 + rng.uniform(-1, 1)
            sc.line([(xx, by - rh * 0.3), (xx + 1, by + rh * 0.5)], 105, clip=lb)


def stone_lantern(sc, rng, x, ground, h, stone=STONE):
    """석등: 받침, 기둥, 불 넣는 집(창), 지붕돌, 보주."""
    st = sc.part(stone)
    u = h / 40.0
    sc.rect(st, x - 6 * u, ground - 3 * u, x + 6 * u, ground)
    sc.rect(st, x - 4 * u, ground - 5 * u, x + 4 * u, ground - 3 * u)
    sc.rect(st, x - 1.6 * u, ground - 19 * u, x + 1.6 * u, ground - 5 * u)
    sc.rect(st, x - 5 * u, ground - 21 * u, x + 5 * u, ground - 19 * u)
    box = sc.part(stone)
    sc.rect(box, x - 3.6 * u, ground - 29 * u, x + 3.6 * u, ground - 21 * u)
    sc.line([(x - 1.6 * u, ground - 27 * u), (x + 1.6 * u, ground - 27 * u), (x + 1.6 * u, ground - 23 * u),
             (x - 1.6 * u, ground - 23 * u), (x - 1.6 * u, ground - 27 * u)], 170, clip=box)
    rf = sc.part(stone)
    sc.poly(rf, [(x - 8 * u, ground - 29 * u), (x + 8 * u, ground - 29 * u), (x + 5 * u, ground - 32 * u),
                 (x, ground - 35 * u), (x - 5 * u, ground - 32 * u)])
    sc.line([(x - 8 * u, ground - 29 * u), (x - 9 * u, ground - 30.5 * u)], 200)
    sc.line([(x + 8 * u, ground - 29 * u), (x + 9 * u, ground - 30.5 * u)], 200)
    sc.ellipse(sc.part(stone), x, ground - 37 * u, 1.6 * u, 2 * u)


def stone_pagoda(sc, rng, x, ground, h, tiers=3, stone=STONE):
    """석탑: 이중 기단 위에 몸돌과 지붕돌이 번갈아 쌓이고 처마 끝이 살짝 들린다."""
    u = h / 60.0
    st = sc.part(Mat(stone.fill, stone.rim, stone.shade, stone.inner, group="pagoda"))
    sc.rect(st, x - 13 * u, ground - 6 * u, x + 13 * u, ground)
    sc.line([(x - 13 * u, ground - 3 * u), (x + 13 * u, ground - 3 * u)], 120, clip=st)
    sc.rect(st, x - 10 * u, ground - 12 * u, x + 10 * u, ground - 6 * u)
    for xx in (x - 5 * u, x + 5 * u):
        sc.line([(xx, ground - 11 * u), (xx, ground - 7 * u)], 120, clip=st)
    y = ground - 12 * u
    body_w = 6.0 * u
    for k in range(tiers):
        bh = (9 - k * 1.5) * u
        body = sc.part(stone)
        sc.rect(body, x - body_w, y - bh, x + body_w, y)
        sc.line([(x - body_w + 1.5 * u, y - bh + 1), (x - body_w + 1.5 * u, y - 1)], 120, clip=body)
        sc.line([(x + body_w - 1.5 * u, y - bh + 1), (x + body_w - 1.5 * u, y - 1)], 120, clip=body)
        y -= bh
        rw = body_w + 6 * u
        roof = sc.part(stone)
        sc.poly(roof, [(x - rw, y), (x - rw - u, y - 2.4 * u), (x - body_w, y - 4 * u), (x + body_w, y - 4 * u),
                       (x + rw + u, y - 2.4 * u), (x + rw, y)])
        y -= 4 * u
        body_w *= 0.82
    sc.rect(sc.part(stone), x - 1 * u, y - 9 * u, x + 1 * u, y)
    for k in range(3):
        sc.ellipse(sc.part(stone), x, y - (2 + k * 3) * u, 2.2 * u - k * 0.4 * u, 1.1 * u)


def temple_hall(sc, rng, x, ground, w, h, roof=TILE_ROOF, wall=PLASTER, wood=WOOD, stone=STONE):
    """절 법당: 높은 돌 기단과 계단, 굵은 기둥, 두 겹 공포, 크게 휘어 오른 팔작지붕."""
    tiled_house(sc, rng, x, ground, w, h, roof, wall, wood, stone)
    st = sc.part(stone)
    cx = x + w / 2.0
    for k in range(3):
        sc.rect(st, cx - 6 + k, ground - k * 2 - 2, cx + 6 - k, ground - k * 2)


def cloud(sc, x, y, size, lum=130):
    """상서로운 구름: 말려 들어간 소용돌이 둘을 꼬리로 잇는다."""
    for k, (ox, r, turns) in enumerate(((0.0, 1.0, 1.4), (size * 1.3, 0.7, 1.2))):
        pts = []
        for i in range(28):
            t = i / 27.0
            a = math.tau * turns * t + (0 if k == 0 else math.pi)
            rr = size * r * (1 - t * 0.85)
            pts.append((x + ox + math.cos(a) * rr, y + math.sin(a) * rr * 0.6))
        sc.line(pts, lum)
    sc.line([(x - size, y + size * 0.6), (x + size * 2.6, y + size * 0.5), (x + size * 3.6, y + size * 0.2)], lum)


# ---------------------------------------------------------------- 살림살이

def onggi(sc, x, ground, w, h, mat=None):
    """옹기 항아리: 어깨가 넓고 밑이 좁은 몸, 뚜껑, 어깨에 두른 띠."""
    mat = mat or Mat(36, rim=84, shade=22, inner=160)
    jb = sc.part(mat)
    pts = []
    for k in range(17):
        t = k / 16.0
        y = ground - h * t
        bulge = math.sin(math.pi * (0.25 + t * 0.6)) * 0.5 + 0.3
        pts.append((x + w / 2.0 * bulge, y))
    pts += [(x - px + x, py) for px, py in reversed(pts)]
    sc.poly(jb, pts)
    sc.line([(x - w * 0.36, ground - h * 0.68), (x + w * 0.36, ground - h * 0.68)], 130, clip=jb)
    lid = sc.part(mat)
    sc.ellipse(lid, x, ground - h - 1, w * 0.34, 2.2)
    sc.rect(lid, x - 1, ground - h - 4, x + 1, ground - h - 2)


def brush_fence(sc, rng, x0, x1, ground, h, mat=None):
    """싸리 울타리: 가는 가지를 촘촘히 세우고 가로 띠 둘로 묶었다. 끝은 들쭉날쭉."""
    mat = mat or Mat(22, rim=50, shade=16, inner=140, group="fence")
    fb = sc.part(mat)
    x = x0
    while x < x1:
        top = ground - h + rng.uniform(-3, 2)
        sc.line([(x, ground), (x + rng.uniform(-1, 1), top)], 150)
        x += rng.choice((2, 2, 3))
    for yy in (ground - h * 0.3, ground - h * 0.72):
        sc.rect(fb, x0 - 1, yy - 1, x1 + 1, yy + 1)
    for xx in (x0, x1):
        sc.rect(sc.part(WOOD), xx - 1, ground - h - 2, xx + 1, ground)


def hanging_lantern(sc, x, top, cord, w, h):
    """청사초롱: 줄에 매달린 둥근 몸, 살대, 위아래 덮개, 늘어진 술."""
    sc.line([(x, top), (x, top + cord)], 150)
    y0 = top + cord
    cap = Mat(30, rim=70, shade=20, inner=170)
    sc.rect(sc.part(cap), x - w * 0.3, y0, x + w * 0.3, y0 + 2)
    body = sc.part(Mat(60, rim=110, shade=40, inner=180))
    sc.ellipse(body, x, y0 + 2 + h / 2.0, w / 2.0, h / 2.0)
    for k in (-1, 0, 1):
        xx = x + k * w * 0.22
        sc.line([(xx, y0 + 3), (xx + k * 1.5, y0 + 2 + h / 2.0), (xx, y0 + 1 + h)], 135, clip=body)
    sc.rect(sc.part(cap), x - w * 0.3, y0 + h + 1, x + w * 0.3, y0 + h + 3)
    for k in (-1, 0, 1):
        sc.line([(x + k, y0 + h + 4), (x + k * 2, y0 + h + 9)], 140)


def lattice_window(sc, x, y, w, h, wood=WOOD):
    """띠살 창: 굵은 틀 안에 세로살이 촘촘하고 가로살이 위아래로 몰려 있다."""
    fr = sc.part(wood)
    sc.rect(fr, x, y, x + w, y + h)
    paper = sc.part(Mat(46, rim=80, shade=34, inner=160))
    sc.rect(paper, x + 3, y + 3, x + w - 3, y + h - 3)
    for xx in range(int(x + 5), int(x + w - 3), 3):
        sc.line([(xx, y + 3), (xx, y + h - 4)], 140, clip=paper)
    for yy in (y + 6, y + 8, y + h - 9, y + h - 7):
        sc.line([(x + 3, yy), (x + w - 4, yy)], 140, clip=paper)


def rope_coil(sc, x, ground, r, mat=None):
    """사려 둔 밧줄: 납작한 고리를 겹쳐 쌓고 끝이 늘어졌다."""
    mat = mat or Mat(34, rim=80, shade=22, inner=170)
    for k in range(4):
        rr = r - k * 1.2
        cb = sc.part(mat)
        sc.ellipse(cb, x, ground - 2 - k * 3, rr, 3)
        for a in range(0, 360, 40):
            ang = math.radians(a)
            sc.line([(x + math.cos(ang) * rr * 0.7, ground - 2 - k * 3 + math.sin(ang) * 1.5),
                     (x + math.cos(ang) * rr * 0.7 + 1, ground - 3 - k * 3 + math.sin(ang) * 1.5)], 140, clip=cb)
    sc.line([(x + r - 1, ground - 3), (x + r + 4, ground - 1), (x + r + 9, ground)], 170)


def wooden_post(sc, x, top, ground, w, wood=WOOD):
    """굵은 나무 기둥: 결 무늬, 위에 얹힌 받침과 들보."""
    pb = sc.part(wood)
    sc.rect(pb, x - w / 2.0, top, x + w / 2.0, ground)
    for k in range(2):
        xx = x - w / 2.0 + 2 + k * (w - 4)
        sc.line([(xx, top + 2), (xx, ground - 2)], 110, clip=pb)
    return pb
