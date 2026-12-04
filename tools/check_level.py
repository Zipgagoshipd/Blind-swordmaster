"""레벨 글자 지도 검사: 시작(P)에서 모든 장승(C)과 출구(X, 없으면 종 @ 아래 바닥)에 걸어서 닿는지,
한번 빠지면 출구로 못 돌아오는 칸이 없는지, 모든 요괴에게 닿는지 본다 (요괴를 다 잡아야 출구가 열린다).

실행: python3 tools/check_level.py levels/stage1.txt [levels/stage2.txt ...]
인자를 안 주면 levels/ 안의 모든 지도를 검사한다.

점프는 게임보다 조금 보수적으로 본다 (2단 점프 없이 위로 3칸, 옆으로 3~4칸).
떠 있는 창귀(h)와 매달린 왕거미(r)는 바로 밑 바닥에 닿으면 된다.
"""
import glob
import os
import sys
from collections import deque

SOLID = '#'
ONEWAY = '='
SPIKE = '^'
GROUND_ENEMIES = "bamdgfu"
AIR_ENEMIES = "hr"


class Level:
    def __init__(self, path):
        rows = []
        with open(path, encoding="utf-8") as f:
            for line in f:
                line = line.rstrip("\n")
                if line.startswith(";") or line == "":
                    continue
                rows.append(line)
        self.w = max(len(r) for r in rows)
        self.h = len(rows)
        self.g = [list(r.ljust(self.w, '.')) for r in rows]

    def solid(self, x, y):
        if x < 0 or x >= self.w or y < 0:
            return True
        if y >= self.h:
            return False
        return self.g[y][x] == SOLID

    def free(self, x, y):
        return not self.solid(x, y)

    def floor_at(self, x, y):
        if y + 1 >= self.h or x < 0 or x >= self.w:
            return False
        return self.g[y + 1][x] in (SOLID, ONEWAY)

    def spike(self, x, y):
        return 0 <= y < self.h and 0 <= x < self.w and self.g[y][x] == SPIKE

    def stand(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h and self.free(x, y) and self.free(x, y - 1) \
            and self.floor_at(x, y) and not self.spike(x, y)

    def find(self, ch):
        return [(x, y) for y in range(self.h) for x in range(self.w) if self.g[y][x] == ch]

    def fall(self, x, y):
        """(x, y) 에서 떨어져 처음 닿는 바닥 칸. 가시나 맵 밖이면 None."""
        while y < self.h:
            if self.solid(x, y):
                return None
            if self.floor_at(x, y) and self.free(x, y - 1):
                return None if self.spike(x, y) else (x, y)
            y += 1
        return None

    def neighbors(self, x, y):
        out = []
        # 걷기, 떨어지기
        for dx in (-1, 1):
            nx = x + dx
            if self.free(nx, y) and self.free(nx, y - 1):
                if self.stand(nx, y):
                    out.append((nx, y))
                else:
                    f = self.fall(nx, y)
                    if f:
                        out.append(f)
        # 발판 아래로 내려가기
        if y + 1 < self.h and self.g[y + 1][x] == ONEWAY:
            f = self.fall(x, y + 2)
            if f:
                out.append(f)
        # 점프
        for up in range(0, 4):
            if not all(self.free(x, y - 1 - k) for k in range(up + 1)):
                break
            ty = y - up
            reach = 4 if up <= 1 else 3
            for dx in range(-reach, reach + 1):
                if dx == 0 and up == 0:
                    continue
                tx = x + dx
                step = 1 if dx > 0 else -1
                clear = True
                for cx in (range(x + step, tx + step, step) if dx != 0 else []):
                    if not (self.free(cx, ty - 1) and self.free(cx, ty - 2 if up > 0 else ty - 1)):
                        clear = False
                        break
                if not clear:
                    continue
                if self.stand(tx, ty):
                    out.append((tx, ty))
                elif self.free(tx, ty) and self.free(tx, ty - 1):
                    f = self.fall(tx, ty)
                    if f:
                        out.append(f)
        return out

    def reach(self, start):
        seen = {start}
        q = deque([start])
        edges = {}
        while q:
            c = q.popleft()
            nb = self.neighbors(*c)
            edges[c] = nb
            for n in nb:
                if n not in seen:
                    seen.add(n)
                    q.append(n)
        return seen, edges

    def goals(self):
        out = [("장승", c) for c in sorted(self.find('C'), key=lambda c: c[0])]
        exits = self.find('X')
        if exits:
            out.append(("출구", exits[0]))
        for bx, by in self.find('@'):
            f = self.fall(bx, by + 1)
            if f:
                out.append(("종 아래", f))
        return out

    def check(self):
        starts = self.find('P')
        if len(starts) != 1:
            print("  시작(P)이 %d개" % len(starts))
            return False
        seen, edges = self.reach(starts[0])
        goals = self.goals()
        if not goals:
            print("  출구(X)도 종(@)도 없음")
            return False
        ok = True
        for name, cell in goals:
            if cell not in seen:
                print("  못 닿음:", name, cell)
                ok = False
        # 끝에서 거꾸로 따라가 되돌아갈 수 없는 칸을 찾는다
        rev = {}
        for a, nb in edges.items():
            for b in nb:
                rev.setdefault(b, []).append(a)
        end = goals[-1][1]
        back = {end}
        q = deque([end])
        while q:
            c = q.popleft()
            for a in rev.get(c, []):
                if a not in back:
                    back.add(a)
                    q.append(a)
        stuck = sorted(c for c in seen if c not in back)
        if stuck:
            print("  빠지면 못 나오는 칸 %d개:" % len(stuck), stuck[:12])
            ok = False
        enemies = 0
        for (x, y), ch in self.enemies():
            enemies += 1
            spot = (x, y) if ch.lower() in GROUND_ENEMIES else self.fall(x, y + 1)
            if spot not in seen:
                print("  못 닿는 요괴:", ch, (x, y))
                ok = False
        print("  %d x %d, 닿는 칸 %d, 요괴 %d, %s" % (self.w, self.h, len(seen), enemies, "통과" if ok else "실패"))
        return ok

    def enemies(self):
        return [((x, y), self.g[y][x]) for y in range(self.h) for x in range(self.w)
                if self.g[y][x].lower() in GROUND_ENEMIES + AIR_ENEMIES]


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    paths = sys.argv[1:] or sorted(glob.glob(os.path.join(root, "levels", "*.txt")))
    all_ok = True
    for p in paths:
        print(os.path.basename(p))
        all_ok = Level(p).check() and all_ok
    sys.exit(0 if all_ok else 1)


if __name__ == "__main__":
    main()
