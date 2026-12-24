"""月见湖：布局、水陆遮罩、深度场和地面图，一次生成。

世界 1280×720 像素，镜头 640×360 跟着人走；坐上长椅后镜头推到“招牌构图”：
栈桥在左、月光在中、两个人在右，湖面占上半屏，前景是花丛和香蒲。

输出：
  village/regions/moon_lake/layout.json   摆放、碰撞、交互点（游戏和画图脚本共用）
  village/art/moon_lake/ground.png        地面（草地、小路、踏石、岸、接地阴影、花丛）
  village/art/moon_lake/field.png         水场：A=有水，R=离岸距离×3，G=流速，B=流向（溪）或水草浓度（湖）

构图参照 art/concept/A-月见湖之夜-方向稿.png。
"""
import json
import math
import random
from collections import deque
from pathlib import Path

from PIL import Image, ImageDraw

import pal
from pal import c, CLEAR
from pxlib import Noise, bayer, chaikin, ellipse_points, fbm, shift

ROOT = Path(__file__).resolve().parents[2]
W, H = 1280, 720

LAKE = [(150, -12), (1150, -12), (1130, 80), (1070, 170), (1018, 240), (996, 300), (990, 356),
        (966, 404), (908, 436), (826, 458), (726, 470), (640, 474), (560, 472), (480, 466),
        (420, 456), (372, 440), (334, 414), (296, 390), (256, 380), (214, 384), (170, 376),
        (128, 344), (104, 292), (112, 230), (130, 160), (140, 80)]
STREAM = [(1300, 244), (1200, 262), (1120, 280), (1060, 298), (1010, 318), (980, 334)]
STREAM_HALF = 12
CASCADE = (1004, 326)

PIER = {"x": 470, "y": 300, "w": 60, "h": 196}      # 栈桥桥面（含伸到岸上的一截）
BENCH = (704, 528)                                   # 长椅脚底中点
LANTERNS = [(450, 506), (550, 506)]
OAK = (230, 420)                                     # 大橡树树根（西岸）
PATH = [(520, 740), (486, 690), (516, 630), (492, 570), (500, 508)]
SEATED_VIEW = (790, 440)                             # 坐下后镜头中心
ROCKS = [(1000, 420, "big"), (1112, 470, "small"), (1080, 300, "big"), (1150, 322, "small"),
         (960, 372, "small"), (176, 404, "small"), (612, 590, "small"), (860, 560, "big"),
         (330, 520, "small"), (1180, 520, "big")]
REEDS = [(124, 352), (148, 368), (176, 384), (300, 398), (322, 412), (346, 428), (366, 440),
         (404, 452), (432, 460), (452, 464), (548, 470), (566, 471), (590, 472), (760, 468),
         (800, 462), (842, 456), (872, 448), (904, 438), (930, 424), (952, 408), (972, 388),
         (986, 360), (992, 330), (1002, 290), (1030, 250), (110, 300), (118, 250)]
LILIES = [(220, 340, 0), (246, 330, 1), (270, 348, 0), (196, 322, 0), (300, 366, 0), (330, 382, 1),
          (360, 406, 0), (604, 440, 0), (626, 432, 1), (840, 420, 0), (866, 410, 1), (890, 400, 0),
          (910, 380, 0), (930, 350, 1), (950, 330, 0), (780, 436, 0), (400, 420, 0), (700, 300, 0),
          (560, 380, 0), (420, 230, 1), (860, 260, 0)]
FLOWER_BEDS = [(352, 560, 34, 3), (590, 632, 30, 1), (862, 610, 40, 3), (1040, 520, 36, 1),
               (180, 600, 40, 3), (760, 680, 30, 3), (1180, 620, 34, 1), (400, 676, 26, 1),
               (640, 540, 18, 3), (940, 520, 20, 3), (560, 590, 16, 3), (800, 590, 22, 1), (470, 600, 14, 3)]
BUSHES_FG = [(70, 742, "left"), (1210, 742, "right"), (352, 668, "left"), (1110, 724, "right")]
TALLGRASS = [(430, 606), (452, 612), (594, 600), (812, 596), (842, 604), (878, 592), (560, 612), (744, 610), (660, 604)]
BUSHES = [(330, 470), (900, 500), (160, 470), (1200, 380)]


def lake_mask():
    m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(m)
    pts = chaikin(LAKE, 3)
    rng = random.Random(3)
    wob = [(x + rng.uniform(-2.0, 2.0), y + rng.uniform(-1.5, 1.5)) for x, y in pts]
    d.polygon(wob, fill=255)
    s = chaikin(STREAM, 2, closed=False)
    for i in range(len(s) - 1):
        d.line([s[i], s[i + 1]], fill=255, width=STREAM_HALF * 2)
    for p in s:
        d.ellipse([p[0] - STREAM_HALF, p[1] - STREAM_HALF, p[0] + STREAM_HALF, p[1] + STREAM_HALF], fill=255)
    return [[m.getpixel((x, y)) > 127 for x in range(W)] for y in range(H)], s


def distance(water):
    dist = [[0 if not water[y][x] else 10 ** 6 for x in range(W)] for y in range(H)]
    q = deque((x, y) for y in range(H) for x in range(W) if not water[y][x])
    while q:
        x, y = q.popleft()
        d1 = dist[y][x] + 1
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < W and 0 <= ny < H and dist[ny][nx] > d1:
                dist[ny][nx] = d1
                q.append((nx, ny))
    return dist


def stream_flow(s, x, y):
    best = None
    for i in range(len(s) - 1):
        (x0, y0), (x1, y1) = s[i], s[i + 1]
        vx, vy = x1 - x0, y1 - y0
        L2 = vx * vx + vy * vy
        t = max(0, min(1, ((x - x0) * vx + (y - y0) * vy) / L2))
        d = math.hypot(x - x0 - vx * t, y - y0 - vy * t)
        if best is None or d < best[0]:
            best = (d, math.atan2(vy, vx), i / (len(s) - 1))
    return best


def main():
    water, stream_pts = lake_mask()
    rng = random.Random(20261202)

    # 北岸（陆地在上、水在下）：往下切出 7px 土坎，镜头从南边看得见这一面。
    bank = {}
    orig = [row[:] for row in water]
    for x in range(W):
        for y in range(1, H - 8):
            if not orig[y - 1][x] and orig[y][x]:
                for k in range(7):
                    if orig[y + k][x]:
                        water[y + k][x] = False
                        bank[(x, y + k)] = k
    dist = distance(water)

    n1, n2, n3 = Noise(11, 120), Noise(12, 44), Noise(13, 4)
    worn = Noise(21, 14)
    ground = Image.new("RGBA", (W, H), CLEAR)
    g = ground.load()
    path = chaikin(PATH, 3, closed=False)

    def path_dist(x, y):
        best = 999
        for i in range(len(path) - 1):
            (x0, y0), (x1, y1) = path[i], path[i + 1]
            vx, vy = x1 - x0, y1 - y0
            t = max(0, min(1, ((x - x0) * vx + (y - y0) * vy) / (vx * vx + vy * vy)))
            best = min(best, math.hypot(x - x0 - vx * t, (y - y0 - vy * t) * 1.3))
        return best

    near_cache = {}

    def shore_dist(x, y):
        """陆地到最近水面的距离（只算 6 以内）。"""
        key = (x, y)
        if key in near_cache:
            return near_cache[key]
        best = 9
        for dy in range(-6, 7):
            yy = y + dy
            if not (0 <= yy < H):
                continue
            row = water[yy]
            for dx in range(-6, 7):
                xx = x + dx
                if 0 <= xx < W and row[xx]:
                    best = min(best, max(abs(dx), abs(dy)))
        near_cache[key] = best
        return best

    for y in range(H):
        for x in range(W):
            if water[y][x]:
                continue
            if (x, y) in bank:
                k = bank[(x, y)]
                lip = [c("grass", 1), c("dirt", 4), c("dirt", 3), c("dirt", 3), c("dirt", 2), c("dirt", 1), c("dirt", 0)][k]
                if 2 <= k <= 4 and (rng.random() < 0.12):
                    lip = c("stone", 3 + rng.randrange(2))
                g[x, y] = lip
                continue
            v = fbm((n1, n2), x, y, (4, 1)) + (bayer(x, y) - 0.5) * 0.06
            idx = 2 if v < 0.26 else (3 if v < 0.74 else 4)
            col = c("grass", idx)
            pd = path_dist(x, y)
            if pd < 22:
                wv = worn.at(x, y) + (bayer(x, y) - 0.5) * 0.2
                if pd < 12 + wv * 8:
                    col = c("dirt", 3 if wv > 0.5 else 2)
                elif pd < 18 + wv * 5:
                    col = c("grass", 2)
            sd = shore_dist(x, y)
            if sd <= 1:
                col = c("dirt", 2)
            elif sd <= 3:
                col = c("grass", 1)
            elif sd <= 5 and bayer(x, y) < 0.5:
                col = c("grass", 2)
            g[x, y] = col

    def put(x, y, col):
        if 0 <= x < W and 0 <= y < H and not water[y][x]:
            g[x, y] = col

    # 草丛：叶片向上，亮面朝左上，根部一个暗像素。
    blades = [
        ["...x...", "..x.x..", ".x..x.x", "x...x.."],
        ["..x..x", ".x.x.x", "x..x..", "......"],
        ["x.....x", ".x.x.x.", "..xxx..", "......."],
        ["...x", "..x.", ".xx.", "x..."],
        [".x...", ".x.x.", "x..x.", "..x.."],
    ]
    placed = 0
    while placed < 4200:
        x, y = rng.randrange(2, W - 9), rng.randrange(2, H - 6)
        if water[y][x] or shore_dist(x, y) < 6 or path_dist(x, y) < 16:
            continue
        t = blades[rng.randrange(len(blades))]
        base = fbm((n1, n2), x, y, (4, 1))
        hi = 4 if base < 0.26 else (5 if base < 0.74 else 6)
        for j, row in enumerate(t):
            for i, ch in enumerate(row):
                if ch == "x":
                    put(x + i, y + j, c("grass", hi - (1 if j >= len(t) - 2 else 0)))
        put(x + len(t[0]) // 2, y + len(t), c("grass", 1))
        placed += 1

    # 蕨叶、三叶草
    fern = ["x.....x.....x", ".x....x....x.", "..x...x...x..", "...x..x..x...", "....x.x.x....", ".....xxx.....", "......x......"]
    clover = [".xx.xx.", "xxxxxxx", ".xxxxx.", "..xxx..", "...x..."]
    placed = 0
    while placed < 70:
        x, y = rng.randrange(6, W - 16), rng.randrange(480, H - 8)
        if water[y][x] or path_dist(x, y) < 22 or shore_dist(x, y) < 8:
            continue
        pat = fern if rng.random() < 0.55 else clover
        hi = 4 if pat is fern else 3
        for j, row in enumerate(pat):
            for i, ch in enumerate(row):
                if ch == "x":
                    put(x + i, y + j, c("grass", hi + (1 if (i + j) % 4 == 0 and pat is fern else 0)))
        put(x + len(pat[0]) // 2, y + len(pat), c("grass", 1))
        placed += 1
    for _ in range(160):                    # 橡树下的落叶
        x, y = OAK[0] + rng.randrange(-70, 110), OAK[1] + rng.randrange(-16, 30)
        put(x, y, c("dirt", rng.choice([3, 4, 5])))
        put(x + 1, y, c("dirt", rng.choice([2, 3])))

    # 花丛：一片片的小野花，白、浅紫、奶黄，每朵 3×3，叶子垫在下面。
    for cx, cy, r, petal in FLOWER_BEDS:
        for _ in range(int(r * 1.3)):
            a, d = rng.uniform(0, math.tau), rng.uniform(0, 1) ** 0.6 * r
            x, y = int(cx + math.cos(a) * d), int(cy + math.sin(a) * d * 0.55)
            if water[min(H - 1, y)][min(W - 1, x)] or path_dist(x, y) < 14:
                continue
            put(x, y + 2, c("grass", 2))
            put(x - 1, y + 1, c("grass", 4))
            put(x + 1, y + 1, c("grass", 3))
            col = c("flower", petal if rng.random() < 0.75 else 2)
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                put(x + dx, y + dy, col)
            put(x, y, c("flower", 4))

    # 踏石：顶面亮、右下暗、底边描边。
    stones = []
    for i in range(len(PATH) - 1):
        (x0, y0), (x1, y1) = PATH[i], PATH[i + 1]
        for t in (0.25, 0.75):
            stones.append((x0 + (x1 - x0) * t + rng.uniform(-4, 4), y0 + (y1 - y0) * t))
    for sx, sy in stones:
        rx, ry = rng.uniform(13, 17), rng.uniform(7, 9)
        for x, y in ellipse_points(sx + 1, sy + 2, rx, ry):
            put(x, y, c("dirt", 1))
        for x, y in ellipse_points(sx, sy, rx, ry):
            if not (0 <= x < W and 0 <= y < H):
                continue
            u, v = (x + 0.5 - sx) / rx, (y + 0.5 - sy) / ry
            light = -u * 0.6 - v * 0.8 + (bayer(x, y) - 0.5) * 0.25
            idx = 3 if light < -0.4 else (4 if light < 0.3 else 5)
            if u * u + v * v > 0.78 and v > 0.25:
                idx = 2
            if u * u + v * v > 0.86:
                idx = min(idx, 3)
            g[x, y] = c("stone", idx)
        for _ in range(3):                  # 石缝里的小苔
            x, y = int(sx + rng.uniform(-rx * 0.6, rx * 0.6)), int(sy + rng.uniform(-ry * 0.5, ry * 0.4))
            put(x, y, c("moss", 1))

    # 接地阴影：光从左上来，影子落在右下。
    def shadow(cx, cy, rx, ry, steps=-1):
        for x, y in ellipse_points(cx, cy, rx, ry):
            if 0 <= x < W and 0 <= y < H and not water[y][x]:
                edge = ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2
                g[x, y] = shift(g[x, y], steps if edge < 0.62 else max(-1, steps + 1))

    shadow(OAK[0] + 40, OAK[1] + 12, 96, 30, -2)
    shadow(1046 + 26, 566 + 8, 64, 20, -2)
    shadow(BENCH[0] + 6, BENCH[1] + 2, 50, 10, -2)
    for lx, ly in LANTERNS:
        shadow(lx + 4, ly + 2, 10, 4, -2)
    for bx, by in BUSHES:
        shadow(bx + 6, by + 2, 30, 8, -2)
    for rx_, ry_, kind in ROCKS:
        if not water[min(H - 1, ry_)][min(W - 1, rx_)]:
            shadow(rx_ + 4, ry_ + 2, 18 if kind == "big" else 11, 5, -2)

    pal.save(ground, ROOT / "village/art/moon_lake/ground.png", "ground")

    # 水场
    weeds = Noise(31, 26)
    field = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    f = field.load()
    for y in range(H):
        for x in range(W):
            if not water[y][x]:
                continue
            depth = min(255, dist[y][x] * 3)
            speed, ang = 0, 0
            sf = stream_flow(stream_pts, x, y)
            in_stream = sf[0] <= STREAM_HALF + 1 and x > 978 and y < 360
            if in_stream:
                speed = 200 if sf[2] < 0.7 else 120
                if math.hypot(x - CASCADE[0], (y - CASCADE[1]) * 1.2) < 16:
                    speed = 255
                ang = int(((sf[1] + math.tau) % math.tau) / math.tau * 255)
                depth = min(depth, 40)
            else:
                # 水草：浅水区成片的暗影，湖心没有。
                d = dist[y][x]
                wv = weeds.at(x, y)
                if 8 < d < 70 and wv > 0.62:
                    ang = int(min(255, (wv - 0.62) * 900))
            f[x, y] = (depth, speed, ang, 255)
    field.save(ROOT / "village/art/moon_lake/field.png")

    layout = {
        "size": [W, H],
        "pier": PIER,
        "pier_walk": [PIER["x"] + 6, PIER["y"] + 10, PIER["w"] - 12, PIER["h"] + 4],
        "bench": list(BENCH),
        "lanterns": [list(p) for p in LANTERNS],
        "oak": list(OAK),
        "tree_small": [1046, 566],
        "rocks": [[x, y, k] for x, y, k in ROCKS],
        "reeds": [list(p) for p in REEDS],
        "lilies": [list(p) for p in LILIES],
        "bushes": [list(p) for p in BUSHES],
        "bushes_fg": [[x, y, s] for x, y, s in BUSHES_FG],
        "tallgrass": [list(p) for p in TALLGRASS],
        "cascade": list(CASCADE),
        "mouth": list(stream_pts[-1]),
        "moon_column_x": 772,
        "shore_y": 474,
        "seated_view": list(SEATED_VIEW),
        "flower_beds": [[x, y, r] for x, y, r, _ in FLOWER_BEDS],
        "entry": [506, 690],
        "entries": {"default": [506, 690, 1], "yard": [506, 690, 1]},
        "exits": [{"rect": [420, 708, 180, 20], "to": "yard", "entry": "lake"}],
        "seat": {"hero": [690, 514], "partner": [717, 514], "stand": [704, 552]},
    }
    (ROOT / "village/regions/moon_lake/layout.json").write_text(json.dumps(layout, ensure_ascii=False, indent=1))
    print("ground + field + layout ok")


if __name__ == "__main__":
    main()
