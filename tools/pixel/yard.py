"""庭院：小屋、菜园、水井、晾衣绳，北边一条小路通往月见湖。

世界 1280×720，和月见湖同一套草地画法、同一套调色板、同一个光向。
输出：
  village/regions/yard/layout.json
  village/art/yard/ground.png
"""
import json
import math
import random
from pathlib import Path

from PIL import Image

import pal
from pal import c, CLEAR
from pxlib import Noise, bayer, chaikin, ellipse_points, fbm, shift

ROOT = Path(__file__).resolve().parents[2]
W, H = 1280, 720

COTTAGE = (330, 352)
PATH = [(520, -10), (522, 120), (516, 260), (524, 380), (470, 408), (380, 404), (334, 368)]
FENCE = (120, 150, 1160, 640)
GATE = (488, 552)
GARDEN = (720, 390, 1040, 556)
WELL = (650, 300)
MAILBOX = (574, 210)
WOODPILE = (186, 350)
BARREL = (476, 350)
CLOTHESLINE = (250, 520)
OAK = (1074, 268)
TREE_SMALL = (70, 700)
BUSHES = [(850, 180), (300, 180), (700, 620)]
ROCKS = [(600, 460, "small"), (420, 560, "big"), (980, 610, "small"), (200, 420, "small")]
FLOWER_BEDS = [(620, 380, 20, 3), (900, 300, 30, 1), (300, 600, 30, 3), (1100, 520, 26, 3), (560, 560, 20, 1),
               (160, 250, 24, 1), (230, 470, 20, 3), (430, 470, 18, 1)]


def main():
    rng = random.Random(7)
    n1, n2, n3 = Noise(41, 120), Noise(42, 44), Noise(43, 4)
    fine = Noise(44, 7)
    worn = Noise(51, 14)
    g_img = Image.new("RGBA", (W, H), CLEAR)
    g = g_img.load()
    path = chaikin(PATH, 3, closed=False)

    def path_dist(x, y):
        best = 999
        for i in range(len(path) - 1):
            (x0, y0), (x1, y1) = path[i], path[i + 1]
            vx, vy = x1 - x0, y1 - y0
            t = max(0, min(1, ((x - x0) * vx + (y - y0) * vy) / (vx * vx + vy * vy or 1)))
            best = min(best, math.hypot(x - x0 - vx * t, (y - y0 - vy * t) * 1.2))
        return best

    gx0, gy0, gx1, gy1 = GARDEN
    for y in range(H):
        for x in range(W):
            # 干净的草地：底色统一，只有很小的草簇在两三级之间变化，不做大片深浅斑
            v = fine.at(x, y) + (n3.at(x, y) - 0.5) * 0.2
            idx = 2 if v < 0.12 else (4 if v > 0.9 else 3)
            col = c("grass", idx)
            pd = path_dist(x, y)
            if pd < 22:
                wv = worn.at(x, y) + (bayer(x, y) - 0.5) * 0.2
                if pd < 12 + wv * 8:
                    col = c("dirt", 3 if wv > 0.5 else 2)
                elif pd < 18 + wv * 5:
                    col = c("grass", 2)
            # 菜园：翻过的土，一垄一垄，垄背亮、垄沟暗
            if gx0 - 5 <= x < gx1 + 5 and gy0 - 5 <= y < gy1 + 6:
                inner = gx0 <= x < gx1 and gy0 <= y < gy1
                if not inner:
                    # 木框：顶面亮一线，往下是木板侧面，最下一行压暗
                    on_south = y >= gy1
                    col = c("wood", 4)
                    if on_south:
                        col = c("wood", 3 if y < gy1 + 4 else 1)
                    elif y < gy0:
                        col = c("wood", 5 if y == gy0 - 5 else 4)
                    if (x - gx0) % 40 in (0, 1) and not on_south:
                        col = c("wood", 2)
                else:
                    # 每条菜垄（作物长的地方）是松软的深色土，垄与垄之间是踩实的浅色走道
                    d = (y - (gy0 + 18)) % 30
                    if 4 <= d <= 15:
                        # 走道：踩实的浅色土，两边各一道暗边
                        col = c("dirt", 3)
                        if d in (4, 15):
                            col = c("dirt", 2)
                        if (x * 13 + y * 7) % 23 == 0:
                            col = c("dirt", 4)
                    else:
                        # 菜垄：松软的深色土，垄背一线亮
                        col = c("dirt", 2 if d != 16 else 4)
                        if (x * 7 + y * 11) % 41 == 0:
                            col = c("dirt", 5)
            g[x, y] = col

    def put(x, y, col):
        if 0 <= x < W and 0 <= y < H:
            g[x, y] = col

    PORCH = (292, 352, 368, 376)
    BEDS = [(206, 352, 290, 364), (370, 352, 454, 364)]

    def free(x, y):
        if gx0 - 8 <= x < gx1 + 8 and gy0 - 8 <= y < gy1 + 10:
            return False
        if PORCH[0] - 4 <= x < PORCH[2] + 4 and PORCH[1] <= y < PORCH[3] + 4:
            return False
        return path_dist(x, y) > 16

    # 门口一片石板台：三块大石板，缝里一点苔
    for y in range(PORCH[1], PORCH[3]):
        for x in range(PORCH[0], PORCH[2]):
            slab = (x - PORCH[0]) // 26
            yy = y - PORCH[1]
            col = c("stone", 5 if yy < 2 else (4 if yy < 18 else 3))
            if (x - PORCH[0]) % 26 == 0:
                col = c("stone", 2)
            if yy >= PORCH[3] - PORCH[1] - 3:
                col = c("stone", 2)
            g[x, y] = col
    for k in range(6):
        g[PORCH[0] + 26 * (1 + k % 2), PORCH[1] + 4 + k * 3] = c("moss", 1)
    # 墙根两条花床：深色土 + 一排小花
    for (x0, y0, x1, y1) in BEDS:
        for y in range(y0, y1):
            for x in range(x0, x1):
                g[x, y] = c("dirt", 2 if y < y1 - 2 else 1)
        for x in range(x0 + 2, x1 - 2, 4):
            col = c("flower", 3) if (x // 4) % 3 == 0 else (c("ribbon", 2) if (x // 4) % 3 == 1 else c("flower", 1))
            g[x, y0 + 3] = c("leaf", 4)
            g[x + 1, y0 + 4] = c("leaf", 3)
            for dx, dy in ((0, 0), (1, 0), (0, 1)):
                g[x + dx, y0 + 6 + dy] = col
            g[x - 1, y0 + 8] = c("leaf", 3)

    blades = [["...x...", "..x.x..", ".x..x.x", "x...x.."], ["..x..x", ".x.x.x", "x..x..", "......"],
              ["x.....x", ".x.x.x.", "..xxx..", "......."], ["...x", "..x.", ".xx.", "x..."]]
    for _ in range(4200):
        x, y = rng.randrange(2, W - 9), rng.randrange(2, H - 6)
        if not free(x, y):
            continue
        t = blades[rng.randrange(len(blades))]
        hi = 5 if rng.random() < 0.8 else 6
        for j, row in enumerate(t):
            for i, ch in enumerate(row):
                if ch == "x":
                    put(x + i, y + j, c("grass", hi - (1 if j >= len(t) - 2 else 0)))
        put(x + len(t[0]) // 2, y + len(t), c("grass", 1))

    for cx, cy, r, petal in FLOWER_BEDS:
        for _ in range(int(r * 1.3)):
            a, d = rng.uniform(0, math.tau), rng.uniform(0, 1) ** 0.6 * r
            x, y = int(cx + math.cos(a) * d), int(cy + math.sin(a) * d * 0.55)
            if not free(x, y):
                continue
            put(x, y + 2, c("grass", 2))
            put(x - 1, y + 1, c("grass", 4))
            col = c("flower", petal if rng.random() < 0.75 else 2)
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                put(x + dx, y + dy, col)
            put(x, y, c("flower", 4))

    # 踏石
    for i in range(len(PATH) - 1):
        (x0, y0), (x1, y1) = PATH[i], PATH[i + 1]
        seg = math.hypot(x1 - x0, y1 - y0)
        for k in range(max(1, int(seg // 34))):
            t = (k + 0.5) / max(1, int(seg // 34))
            sx, sy = x0 + (x1 - x0) * t + rng.uniform(-3, 3), y0 + (y1 - y0) * t
            rx, ry = rng.uniform(12, 15), rng.uniform(6.5, 8)
            for x, y in ellipse_points(sx + 1, sy + 2, rx, ry):
                put(x, y, c("dirt", 1))
            for x, y in ellipse_points(sx, sy, rx, ry):
                if not (0 <= x < W and 0 <= y < H):
                    continue
                u, v = (x + 0.5 - sx) / rx, (y + 0.5 - sy) / ry
                light = -u * 0.6 - v * 0.8 + (bayer(x, y) - 0.5) * 0.25
                idx = 3 if light < -0.4 else (4 if light < 0.3 else 5)
                if u * u + v * v > 0.8 and v > 0.25:
                    idx = 2
                g[x, y] = c("stone", idx)

    # 小路两边：一颗颗小卵石沿着边
    for i in range(len(path) - 1):
        (x0, y0), (x1, y1) = path[i], path[i + 1]
        seg = math.hypot(x1 - x0, y1 - y0)
        nx, ny = -(y1 - y0) / (seg or 1), (x1 - x0) / (seg or 1)
        for k in range(int(seg // 11)):
            t = (k + 0.5) / max(1, int(seg // 11))
            for side in (-1, 1):
                px_ = x0 + (x1 - x0) * t + nx * side * (19 + rng.uniform(-1.5, 1.5))
                py_ = y0 + (y1 - y0) * t + ny * side * (16 + rng.uniform(-1.5, 1.5))
                if not (0 <= px_ < W - 3 and 0 <= py_ < H - 3) or not free(int(px_), int(py_)) and path_dist(int(px_), int(py_)) > 26:
                    continue
                if PORCH[0] - 4 <= px_ < PORCH[2] + 4 and PORCH[1] - 4 <= py_ < PORCH[3] + 4:
                    continue
                bx, by = int(px_), int(py_)
                for dx, dy, col in ((0, 0, c("stone", 4)), (1, 0, c("stone", 5)), (2, 0, c("stone", 3)),
                                    (0, 1, c("stone", 3)), (1, 1, c("stone", 3)), (2, 1, c("stone", 2))):
                    put(bx + dx, by + dy, col)

    # 接地阴影（平色，边缘一圈只压一格）
    def shadow(cx, cy, rx, ry, steps=-2):
        for x, y in ellipse_points(cx, cy, rx, ry):
            if 0 <= x < W and 0 <= y < H:
                e = ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2
                g[x, y] = shift(g[x, y], steps if e < 0.62 else -1)

    shadow(COTTAGE[0] + 20, COTTAGE[1] + 4, 150, 22)
    shadow(OAK[0] + 40, OAK[1] + 12, 96, 30)
    shadow(WELL[0] + 6, WELL[1] + 2, 36, 10)
    shadow(WOODPILE[0] + 4, WOODPILE[1] + 2, 30, 7)
    shadow(BARREL[0] + 3, BARREL[1] + 2, 15, 5)
    shadow(MAILBOX[0] + 3, MAILBOX[1] + 1, 8, 3)
    for bx, by in BUSHES:
        shadow(bx + 6, by + 2, 30, 8)

    pal.save(g_img, ROOT / "village/art/yard/ground.png", "yard ground")

    # 作物：菜园里一垄一垄，每垄一种
    crops = []
    kinds = [3, 1, 2, 3, 1, 2, 0]
    for r, y in enumerate(range(gy0 + 18, gy1 - 4, 30)):
        for x in range(gx0 + 16, gx1 - 10, 24):
            roll = rng.random()
            if roll < 0.2:
                continue                                 # 空位
            kind = kinds[r % len(kinds)]
            if roll > 0.9:
                kind = 0                                 # 补种的嫩芽
            crops.append([x + rng.randrange(-5, 6), y + rng.randrange(-2, 2), kind, 1 if rng.random() < 0.5 else 0])

    fx0, fy0, fx1, fy1 = FENCE
    layout = {
        "size": [W, H],
        "cottage": list(COTTAGE),
        "fence": list(FENCE),
        "gate": list(GATE),
        "garden": list(GARDEN),
        "crops": crops,
        "well": list(WELL),
        "mailbox": list(MAILBOX),
        "woodpile": list(WOODPILE),
        "barrel": list(BARREL),
        "clothesline": list(CLOTHESLINE),
        "oak": list(OAK),
        "tree_small": list(TREE_SMALL),
        "bushes": [list(b) for b in BUSHES],
        "rocks": [list(r) for r in ROCKS],
        "flower_beds": [[x, y, r] for x, y, r, _ in FLOWER_BEDS],
        "door": [COTTAGE[0], COTTAGE[1] + 6],
        "hedge_x": [118, 1162],
        "pots": [[288, 370], [372, 370]],
        "basket": [204, 532],
        "flowerbush": [[214, 362], [238, 362], [262, 362], [398, 362], [422, 362], [446, 362]],
        "entries": {"default": [330, 392, 0], "lake": [520, 40, 0], "cottage": [330, 392, 0]},
        "exits": [{"rect": [480, -20, 80, 36], "to": "moon_lake", "entry": "yard"}],
    }
    (ROOT / "village/regions/yard").mkdir(parents=True, exist_ok=True)
    (ROOT / "village/regions/yard/layout.json").write_text(json.dumps(layout, ensure_ascii=False, indent=1))
    print("yard ground + layout ok")


if __name__ == "__main__":
    main()
