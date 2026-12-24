"""月见湖的摆设：栈桥、灯柱、长椅、橡树、灌木、石头、芦苇、睡莲。

所有图都按 1 像素 = 1 个游戏像素画（世界按 2 倍细节，人物约 28×56），
光从左上来，暗部偏冷、亮部偏暖，描边用同色阶最暗的颜色，不用纯黑。
"""
import math
import random
from pathlib import Path

from PIL import Image

import pal
from pal import c, CLEAR
from pxlib import bayer, ellipse_points, outline, shift

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "village/art/moon_lake"


def new(w, h):
    return Image.new("RGBA", (w, h), CLEAR)


def save(img, name):
    pal.save(img, OUT / f"{name}.png", name)


def ramp_index(ramp, p):
    h = "%02x%02x%02x" % p[:3]
    r = pal.RAMPS[ramp]
    return r.index(h) if h in r else None


def foliage(img, blobs, ramp="leaf", seed=1, light=(-0.55, -0.75), rim=True, base=0, leaf=3):
    """一团团球形叶簇，按法线算明暗，再按小格子抖亮度做出叶片颗粒。后画的压在前面。"""
    rng = random.Random(seed)
    px = img.load()
    w, h = img.size
    lx, ly = light
    ln = math.hypot(lx, ly, 0.6)
    for (cx, cy, r) in blobs:
        ph = rng.uniform(0, 6)
        for y in range(int(cy - r) - 2, int(cy + r) + 3):
            for x in range(int(cx - r) - 2, int(cx + r) + 3):
                if not (0 <= x < w and 0 <= y < h):
                    continue
                dx, dy = (x + 0.5 - cx) / r, (y + 0.5 - cy) / r
                d2 = dx * dx + dy * dy
                ang = math.atan2(dy, dx)
                edge = 1.0 + 0.10 * math.sin(ang * 9 + ph) + 0.06 * math.sin(ang * 17 + ph * 2)
                if d2 > edge * edge:
                    continue
                dz = math.sqrt(max(0.0, 1 - min(1.0, d2)))
                lit = (dx * lx + dy * ly + dz * 0.6) / ln
                grain = random.Random((x // leaf) * 7919 + (y // leaf) * 104729 + seed).uniform(-0.18, 0.18)
                lit += grain + (bayer(x, y) - 0.5) * 0.12
                idx = 1 if lit < -0.15 else (2 if lit < 0.18 else (3 if lit < 0.48 else (4 if lit < 0.72 else 5)))
                px[x, y] = c(ramp, max(0, min(6, idx + base)))
    for _ in range(int(w * h * 0.03)):
        x, y = rng.randrange(1, w - 2), rng.randrange(1, h - 2)
        p = px[x, y]
        if p[3] == 0:
            continue
        i = ramp_index(ramp, p)
        if i is None:
            continue
        if i >= 3 and px[x + 1, y + 1][3]:
            px[x, y] = shift(p, 1)
            px[x + 1, y + 1] = shift(p, -1)
        elif i <= 1 and rng.random() < 0.4:
            px[x, y] = c(ramp, 0)
    if rim:
        src = img.copy().load()
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                if src[x, y][3] and (not src[x, y - 1][3] or not src[x - 1, y][3]) and rng.random() < 0.7:
                    i = ramp_index(ramp, src[x, y])
                    if i is not None and i >= 2:
                        px[x, y] = c(ramp, min(6, i + 2))


def oak():
    W, H = 280, 300
    img = new(W, H)
    px = img.load()
    rng = random.Random(4)
    tx = 120
    for y in range(150, H):
        t = (y - 150) / (H - 150)
        half = 13 + int(t * 6) + (int((y - (H - 18)) ** 1.5 * 0.5) if y > H - 18 else 0)
        for x in range(tx - half, tx + half + 1):
            u = (x - tx) / half
            idx = 3 if u < -0.45 else (2 if u < 0.25 else (1 if u < 0.75 else 0))
            if (x * 7 + y // 3) % 11 == 0:
                idx = max(0, idx - 1)
            if rng.random() < 0.05:
                idx = min(3, idx + 1)
            px[x, y] = c("bark", idx)
    for k in range(70):
        x, y = tx + 10 + k, 196 - int(k * 0.55)
        for d in range(3):
            px[x, y + d] = c("bark", 2 if d == 0 else 1)
    blobs = [(80, 150, 60), (176, 140, 58), (128, 90, 66), (214, 86, 50), (46, 96, 46), (148, 186, 42),
             (234, 150, 38), (96, 44, 46), (178, 40, 42), (26, 160, 30), (128, 140, 50)]
    canopy = new(W, H)
    foliage(canopy, blobs, seed=9, leaf=4)
    img.alpha_composite(canopy)
    outline(img, c("leaf", 0))
    save(img, "oak")


def tree_small():
    """东岸的小一号的树：树冠偏右上，和西岸的大橡树一左一右框住湖。"""
    W, H = 190, 210
    img = new(W, H)
    px = img.load()
    rng = random.Random(14)
    tx = 86
    for y in range(110, H):
        half = 9 + (y - 110) // 30 + (int((y - (H - 12)) * 0.8) if y > H - 12 else 0)
        for x in range(tx - half, tx + half + 1):
            u = (x - tx) / half
            idx = 3 if u < -0.45 else (2 if u < 0.25 else (1 if u < 0.75 else 0))
            if (x * 5 + y // 3) % 9 == 0:
                idx = max(0, idx - 1)
            px[x, y] = c("bark", idx)
    canopy = new(W, H)
    foliage(canopy, [(60, 100, 42), (120, 92, 44), (92, 58, 48), (146, 54, 34), (36, 64, 30), (100, 126, 34),
                     (64, 28, 28), (124, 24, 26)], seed=17, leaf=4)
    img.alpha_composite(canopy)
    outline(img, c("leaf", 0))
    save(img, "tree_small")


def rock(name, w, h, seed):
    img = new(w, h)
    px = img.load()
    rng = random.Random(seed)
    cx, cy, rx, ry = w / 2, h * 0.6, w / 2 - 1, h * 0.56
    for x, y in ellipse_points(cx, cy, rx, ry):
        if not (0 <= x < w and 0 <= y < h):
            continue
        u, v = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
        if v < -0.25 and abs(u) > 0.78 + v * 0.3:
            continue
        facet = -u * 0.55 - v * 0.85
        if v > 0.1 and u > 0.2:
            facet -= 0.35
        facet += (bayer(x, y) - 0.5) * 0.25
        idx = 2 if facet < -0.5 else (3 if facet < -0.05 else (4 if facet < 0.45 else 5))
        px[x, y] = c("stone", idx)
    for _ in range(w):
        x = rng.randrange(int(cx - rx * 0.7), int(cx + rx * 0.3))
        y = int(cy - ry * 0.8) + rng.randrange(0, max(2, h // 5))
        if 0 <= y < h and px[x, y][3]:
            px[x, y] = c("moss", rng.randrange(0, 3))
    outline(img, c("stone", 1))
    save(img, name)


def reeds(name, seed):
    w, h = 28, 52
    img = new(w, h)
    px = img.load()
    rng = random.Random(seed)
    for k in range(rng.randrange(10, 15)):
        x = rng.randrange(3, w - 5)
        top = rng.randrange(1, 24)
        lean = rng.choice([-4, -3, -2, 0, 2, 3, 4])
        col = c("grass", rng.choice([3, 4, 4, 5]))
        for y in range(top, h):
            t = (y - top) / max(1, h - top)
            xx = x + int(round(lean * (1 - t) ** 2))
            if 0 <= xx < w:
                px[xx, y] = col if y > top + 2 else shift(col, 1)
                if y > h - 14 and xx + 1 < w and k % 3 == 0:
                    px[xx + 1, y] = shift(col, -1)
        if rng.random() < 0.4:
            hx = x + lean
            if 1 <= hx < w - 2:
                for y in range(top + 2, top + 11):
                    px[hx, y] = c("reed", 2 if y < top + 6 else 1)
                    px[hx + 1, y] = c("reed", 1)
                    px[hx + 2, y] = c("reed", 0)
                px[hx + 1, top] = c("grass", 4)
                px[hx + 1, top + 1] = c("grass", 4)
    for x in range(0, w):
        if rng.random() < 0.8:
            for k in range(rng.randrange(1, 4)):
                px[x, h - 1 - k] = c("grass", 2 + (k == 0))
    save(img, name)


def tallgrass(name, seed):
    """前景的高草：比芦苇矮、更密、更暗，几朵小白花，夜里给萤火虫落脚。"""
    w, h = 34, 30
    img = new(w, h)
    px = img.load()
    rng = random.Random(seed)
    for k in range(22):
        x = rng.randrange(2, w - 2)
        top = rng.randrange(2, 18)
        lean = rng.choice([-3, -2, -1, 1, 2, 3])
        col = c("grass", rng.choice([2, 3, 3, 4]))
        for y in range(top, h):
            t = (y - top) / max(1, h - top)
            xx = x + int(round(lean * (1 - t) ** 2))
            if 0 <= xx < w:
                px[xx, y] = col if y > top + 1 else shift(col, 1)
    for _ in range(3):
        x, y = rng.randrange(4, w - 4), rng.randrange(4, 14)
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            px[x + dx, y + dy] = c("flower", 3)
        px[x, y] = c("flower", 4)
    save(img, name)


def lily(name, flower):
    w, h = 22, 13
    img = new(w, h)
    px = img.load()
    for x, y in ellipse_points(11, 7, 10.4, 5.6):
        if 0 <= x < w and 0 <= y < h:
            u, v = (x - 11) / 10.4, (y - 7) / 5.6
            idx = 3 if (u < 0.1 and v < 0) else 2
            if u * u + v * v > 0.7 and v > 0:
                idx = 1
            px[x, y] = c("lily", idx)
    for k in range(5):
        for d in range(k // 2 + 1):
            px[12 + k, 7 - d] = CLEAR
            px[12 + k, 7 + d] = CLEAR
    for k in range(4):
        px[10 - k, 6 - k // 2] = c("lily", 3)
    outline(img, c("lily", 0))
    if flower:
        cx, cy = 7, 4
        for dx, dy in [(0, -3), (-2, -2), (2, -2), (-3, 0), (3, 0), (-2, 1), (2, 1), (0, 1)]:
            px[cx + dx, cy + dy] = c("flower", 3)
            px[cx + dx, cy + dy + 1] = c("flower", 2)
        for dx, dy in ((0, -1), (-1, 0), (1, 0)):
            px[cx + dx, cy + dy] = c("moon", 1)
        px[cx, cy] = c("flower", 4)
    save(img, name)


def pier():
    """栈桥：桥面横铺木板，两侧是有厚度的边梁，立柱高出桥面、往下扎进水里。"""
    pw, ph = 60, 196
    W, H = pw + 20, ph + 26
    img = new(W, H)
    px = img.load()
    ox, oy = 10, 14
    for y in range(oy + 8, oy + ph - 10):          # 桥下影子落在东侧水上
        for x in range(ox + pw + 2, ox + pw + 8):
            px[x, y] = c("water", 1)
    for y in range(ph):
        plank = y // 8
        yy = y % 8
        prng = random.Random(plank * 31 + 5)
        tone = prng.choice([3, 3, 4])
        grains = [(prng.randrange(4, pw - 14), prng.randrange(1, 6), prng.randrange(6, 16)) for _ in range(3)]
        for x in range(pw):
            if yy == 7:
                col = c("wood", 1)
            else:
                idx = tone + (1 if yy == 0 else 0) - (1 if yy == 6 else 0)
                for gx, gy, gl in grains:
                    if yy == gy and gx <= x < gx + gl:
                        idx = tone - 1
                col = c("wood", max(0, min(6, idx)))
            px[ox + x, oy + y] = col
        if yy == 2:
            for nx in (7, pw - 8):
                px[ox + nx, oy + y] = c("stone", 5)
                px[ox + nx + 1, oy + y + 1] = c("wood", 1)
    for y in range(ph):                              # 两侧边梁的厚度
        px[ox, oy + y] = c("wood", 5)
        px[ox + 1, oy + y] = c("wood", 4)
        px[ox - 1, oy + y] = c("wood", 2)
        px[ox - 2, oy + y] = c("wood", 1)
        px[ox + pw - 1, oy + y] = c("wood", 3)
        px[ox + pw, oy + y] = c("wood", 1)
        px[ox + pw + 1, oy + y] = c("wood", 0)
    for x in range(-2, pw + 2):                     # 北端横梁
        px[ox + x, oy] = c("wood", 5)
        px[ox + x, oy - 1] = c("wood", 4)
    for py in (0, 64, 128, ph - 16):                # 立柱：高出桥面，桩子扎进水里
        for sx in (ox - 7, ox + pw):
            top = oy + py - 12
            for y in range(top, top + 22):
                for x in range(sx, sx + 7):
                    u = (x - sx) / 6
                    idx = 4 if u < 0.3 else (3 if u < 0.65 else 1)
                    if y < top + 3:
                        idx = 5 if u < 0.6 else 3
                    if 0 <= y < H and 0 <= x < W:
                        px[x, y] = c("wood", idx)
            for y in range(top + 22, top + 30):
                for x in range(sx + 1, sx + 6):
                    if 0 <= y < H and 0 <= x < W:
                        px[x, y] = c("wood", 1 if y < top + 26 else 0)
    outline(img, c("ink", 1))
    save(img, "pier")


def lantern():
    w, h = 30, 80
    img = new(w, h)
    px = img.load()
    for y in range(6, h):
        for x, idx in ((3, 5), (4, 4), (5, 3), (6, 3), (7, 2), (8, 1)):
            px[x, y] = c("wood", idx)
    for y in range(6, 12):
        for x in range(3, 26):
            px[x, y] = c("wood", 4 if y == 6 else (3 if y < 10 else 1))
    for k in range(10):
        px[9 + k, 21 - k] = c("wood", 3)
        px[9 + k, 22 - k] = c("wood", 1)
    for x in range(3, 9):
        px[x, 5] = c("wood", 5)
    for y in range(12, 17):
        px[21, y] = c("ink", 1)
    for y in range(17, 41):
        for x in range(14, 29):
            frame = x in (14, 28) or y in (19, 39)
            rib = x == 21 or y == 29
            px[x, y] = c("wood", 1) if frame else (c("warm", 1) if rib else c("warm", 2))
    for x in range(13, 30):
        px[x, 17] = c("wood", 3)
        px[x, 18] = c("wood", 1)
        px[x, 40] = c("wood", 2)
    for y in range(41, 45):
        px[21, y] = c("warm", 1)
    for x in range(0, 12):
        px[x, h - 1] = c("wood", 1)
    outline(img, c("ink", 1))
    save(img, "lantern")
    g = new(13, 19)                                   # 夜里发光的纸面
    gp = g.load()
    for y in range(19):
        for x in range(13):
            rib = x == 6 or y == 9
            d = abs(x - 6) / 7 + abs(y - 9) / 10
            gp[x, y] = c("warm", 4) if rib else c("warm", 6 if d < 0.55 else 5)
    save(g, "lantern_glass")


def bench():
    """从背后看的长椅：三条靠背横板、两根立柱、座面边、腿。"""
    w, h = 100, 46
    img = new(w, h)
    px = img.load()
    for i, y0 in enumerate((6, 15, 24)):
        for y in range(y0, y0 + 7):
            for x in range(6, w - 6):
                idx = 5 if y == y0 else (4 if y < y0 + 3 else (3 if y < y0 + 6 else 1))
                if (x * 3 + i * 17) % 29 < 6 and y == y0 + 3:
                    idx = 3
                px[x, y] = c("wood", idx)
    for sx in (8, w - 15):
        for y in range(0, h):
            for x, idx in ((sx, 5), (sx + 1, 4), (sx + 2, 4), (sx + 3, 3), (sx + 4, 2), (sx + 5, 1), (sx + 6, 1)):
                px[x, y] = c("wood", idx)
        for x in range(sx, sx + 7):
            px[x, 0] = c("wood", 6)
    for x in range(3, w - 3):
        px[x, 33] = c("wood", 4)
        px[x, 34] = c("wood", 3)
        px[x, 35] = c("wood", 1)
    for lx in (12, w - 18):
        for y in range(36, h):
            for x in range(lx, lx + 5):
                px[x, y] = c("wood", 3 if x < lx + 2 else 1)
    outline(img, c("wood", 0))
    save(img, "bench")


def main():
    pier()
    lantern()
    bench()
    oak()
    tree_small()
    b = new(64, 44)
    foliage(b, [(18, 26, 17), (40, 22, 19), (30, 13, 13), (52, 28, 12)], seed=3, leaf=3)
    outline(b, c("leaf", 0))
    save(b, "bush")
    f = new(250, 160)
    foliage(f, [(60, 100, 52), (120, 88, 58), (186, 100, 52), (90, 48, 40), (156, 50, 38), (214, 70, 30),
                (34, 74, 28), (124, 124, 30)], seed=5, base=-1, rim=False, leaf=5)
    outline(f, c("leaf", 0))
    save(f, "bush_fg")
    rock("rock_big", 40, 26, 1)
    rock("rock_small", 24, 16, 2)
    for i in range(3):
        reeds(f"reeds_{i}", 30 + i)
    tallgrass("tallgrass", 77)
    lily("lily", False)
    lily("lily_flower", True)
    print("props ok")


if __name__ == "__main__":
    main()
