"""庭院里的东西：小屋外观、篱笆、水井、邮箱、柴堆、木桶、晾衣绳、菜园作物。

和月见湖同一套调色板、同一个光向（左上），世界 2 倍细节。
小屋：石头地基、奶油色灰泥墙配深色木框、湖蓝色的瓦顶长着一点苔藓、右边石砌烟囱，
两扇窗和阁楼小圆窗在夜里透出暖光，门边挂一盏小灯。
"""
import math
import random
from pathlib import Path

from PIL import Image

import pal
from pal import c, CLEAR
from pxlib import bayer, ellipse_points, outline, shift

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "village/art/yard"


def new(w, h):
    return Image.new("RGBA", (w, h), CLEAR)


def save(img, name):
    pal.save(img, OUT / f"{name}.png", name)


def rect(px, x0, y0, x1, y1, col):
    for y in range(y0, y1):
        for x in range(x0, x1):
            px[x, y] = col


# ------------------------------------------------------------------ 小屋

W, H = 268, 262
ROOF_TOP, EAVE, WALL_BOTTOM, GROUND = 16, 150, 230, 261
WIN_L = (40, 172, 78, 208)
WIN_R = (190, 172, 228, 208)
DOOR = (114, 164, 154, 230)
ATTIC = (122, 70, 146, 94)
LAMP = (160, 176, 168, 192)


def cottage():
    img = new(W, H)
    px = img.load()
    rng = random.Random(3)

    # 屋顶：梯形，瓦片一行行错开；上面亮、下面暗，左边比右边亮一点
    for y in range(ROOF_TOP, EAVE):
        t = (y - ROOF_TOP) / (EAVE - ROOF_TOP)
        x0 = int(44 - t * 44)
        x1 = int(W - 44 + t * 44)
        row = (y - ROOF_TOP) // 8
        yy = (y - ROOF_TOP) % 8
        for x in range(x0, x1):
            tile = (x + (6 if row % 2 else 0)) % 12
            tile_cx = x - tile + 6
            u = (tile_cx - x0) / max(1, x1 - x0)
            base = 5 if t < 0.25 else (4 if t < 0.7 else 3)
            if u > 0.78:
                base -= 1
            elif u < 0.12:
                base += 1
            idx = base
            if yy == 7:
                idx = base - 2                     # 每行瓦片下沿的影子
            elif yy == 0:
                idx = base + 1 if base < 7 else base
            elif tile == 0:
                idx = base - 1                     # 瓦片之间的竖缝
            px[x, y] = c("water", max(1, min(7, idx)))
        # 屋顶两侧的封檐板
        for x in (x0, x0 + 1):
            px[x, y] = c("wood", 4)
        for x in (x1 - 2, x1 - 1):
            px[x, y] = c("wood", 2)
    # 屋脊
    rect(px, 42, ROOF_TOP - 4, W - 42, ROOF_TOP, c("water", 2))
    rect(px, 42, ROOF_TOP - 4, W - 42, ROOF_TOP - 3, c("water", 5))
    # 烟囱：立在屋顶右侧，压住屋顶，底部一条暗线
    for y in range(0, 52):
        for x in range(196, 222):
            course = (y // 6) % 2
            brick_x = (x - 196 + (4 if course else 0)) % 9
            idx = 4 if x < 203 else (3 if x < 214 else 2)
            if y % 6 == 5 or brick_x == 8:
                idx = 1
            px[x, y] = c("stone", idx)
    rect(px, 192, 0, 226, 4, c("stone", 5))
    rect(px, 192, 4, 226, 6, c("stone", 2))
    rect(px, 196, 50, 222, 53, c("water", 1))
    # 苔藓：屋顶左下几片
    for _ in range(90):
        x = rng.randrange(20, 120)
        y = rng.randrange(EAVE - 50, EAVE - 6)
        t = (y - ROOF_TOP) / (EAVE - ROOF_TOP)
        if int(44 - t * 44) + 2 < x < int(W - 44 + t * 44) - 2 and rng.random() < 0.5:
            px[x, y] = c("moss", rng.randrange(0, 3))
    # 檐口：一条深色的檐边 + 投在墙上的影子
    rect(px, 0, EAVE, W, EAVE + 3, c("wood", 1))
    rect(px, 0, EAVE, W, EAVE + 1, c("wood", 3))

    # 阁楼小窗（屋顶上的老虎窗）
    ax0, ay0, ax1, ay1 = ATTIC
    rect(px, ax0 - 6, ay0 - 8, ax1 + 6, ay1 + 4, c("cream", 3))
    for k in range(10):                            # 老虎窗的小屋顶
        rect(px, ax0 - 8 + k, ay0 - 10 - k // 2, ax1 + 8 - k, ay0 - 9 - k // 2, c("water", 4 if k < 5 else 5))
    for x, y in ellipse_points((ax0 + ax1) / 2, (ay0 + ay1) / 2, 11, 11):
        px[x, y] = c("wood", 2)
    for x, y in ellipse_points((ax0 + ax1) / 2, (ay0 + ay1) / 2, 9, 9):
        px[x, y] = c("water", 2)
    rect(px, (ax0 + ax1) // 2, ay0 + 3, (ax0 + ax1) // 2 + 1, ay1 - 3, c("wood", 2))
    rect(px, ax0 + 3, (ay0 + ay1) // 2, ax1 - 3, (ay0 + ay1) // 2 + 1, c("wood", 2))

    # 墙：奶油色灰泥，上沿压一道檐影，深色木框分格
    for y in range(EAVE + 3, WALL_BOTTOM):
        for x in range(12, W - 12):
            idx = 4
            if y < EAVE + 10:
                idx = 2 if y < EAVE + 6 else 3       # 屋檐投下的影子
            elif (x * 7 + y * 3) % 23 == 0:
                idx = 3                              # 灰泥的小斑点
            px[x, y] = c("cream", idx)
    for x0 in (12, 98, 170, W - 20):
        rect(px, x0, EAVE + 3, x0 + 8, WALL_BOTTOM, c("wood", 2))
        rect(px, x0, EAVE + 3, x0 + 2, WALL_BOTTOM, c("wood", 3))
    rect(px, 12, WALL_BOTTOM - 6, W - 12, WALL_BOTTOM, c("wood", 2))
    rect(px, 12, WALL_BOTTOM - 6, W - 12, WALL_BOTTOM - 5, c("wood", 4))
    for (x0, y0, x1, y1) in ((20, EAVE + 14, 98, EAVE + 16), (178, EAVE + 14, W - 20, EAVE + 16)):
        rect(px, x0, y0, x1, y1, c("wood", 2))
    # 斜撑
    for k in range(24):
        for d in range(3):
            px[22 + k + d, WALL_BOTTOM - 8 - k] = c("wood", 2)
            px[W - 24 - k - d, WALL_BOTTOM - 8 - k] = c("wood", 2)

    # 窗：木框、十字窗棂、玻璃里有一道斜高光；窗下花箱
    for (x0, y0, x1, y1) in (WIN_L, WIN_R):
        rect(px, x0 - 3, y0 - 3, x1 + 3, y1 + 3, c("wood", 3))
        rect(px, x0 - 3, y0 - 3, x1 + 3, y0 - 2, c("wood", 5))
        rect(px, x0, y0, x1, y1, c("water", 2))
        for k in range(10):
            if x0 + 4 + k < x1 and y0 + 3 + k < y1:
                px[x0 + 4 + k, y0 + 12 - k] = c("water", 4)
        rect(px, (x0 + x1) // 2 - 1, y0, (x0 + x1) // 2 + 1, y1, c("wood", 2))
        rect(px, x0, (y0 + y1) // 2 - 1, x1, (y0 + y1) // 2 + 1, c("wood", 2))
        # 花箱和花
        rect(px, x0 - 4, y1 + 3, x1 + 4, y1 + 10, c("wood", 2))
        rect(px, x0 - 4, y1 + 3, x1 + 4, y1 + 4, c("wood", 4))
        for k in range(x0 - 3, x1 + 3, 3):
            px[k, y1 + 2] = c("leaf", 4)
            px[k + 1, y1 + 1] = c("leaf", 3)
            col = c("flower", 3) if (k // 3) % 3 else c("ribbon", 2)
            px[k, y1] = col
            px[k + 1, y1 + 2] = c("leaf", 2)

    # 门：拱顶、竖木板、铜门把、石门框
    dx0, dy0, dx1, dy1 = DOOR
    cxd = (dx0 + dx1) / 2
    for y in range(dy0 - 6, dy1):
        for x in range(dx0 - 4, dx1 + 4):
            r = math.hypot(x + 0.5 - cxd, max(0, dy0 + 8 - y) * 1.1)
            if y < dy0 + 8 and r > 24:
                continue
            px[x, y] = c("stone", 4 if x < cxd else 3)
    for y in range(dy0 - 2, dy1):
        for x in range(dx0, dx1):
            r = math.hypot(x + 0.5 - cxd, max(0, dy0 + 8 - y) * 1.1)
            if y < dy0 + 8 and r > 20:
                continue
            plank = (x - dx0) // 7
            idx = 3 if (x - dx0) % 7 else 1
            if plank % 2:
                idx = max(1, idx - 0) if (x - dx0) % 7 else 1
            px[x, y] = c("wood", idx + (1 if x < cxd - 8 else 0))
    rect(px, dx0, dy0 + 22, dx1, dy0 + 24, c("wood", 1))
    rect(px, dx0, dy1 - 18, dx1, dy1 - 16, c("wood", 1))
    rect(px, dx1 - 9, dy0 + 34, dx1 - 6, dy0 + 37, c("gold", 2))
    px[dx1 - 9, dy0 + 34] = c("gold", 3)

    # 门边的小壁灯（灯罩亮面在夜里另由发光层覆盖）
    lx0, ly0, lx1, ly1 = LAMP
    rect(px, lx0 + 3, ly0 - 6, lx0 + 5, ly0, c("ink", 1))
    rect(px, lx0 - 1, ly0, lx1 + 1, ly1, c("ink", 1))
    rect(px, lx0, ly0 + 1, lx1, ly1 - 1, c("warm", 2))
    rect(px, lx0 - 2, ly0 - 1, lx1 + 2, ly0 + 1, c("wood", 1))

    # 石头地基和门前台阶
    for y in range(WALL_BOTTOM, GROUND - 6):
        for x in range(8, W - 8):
            course = (y - WALL_BOTTOM) // 7
            sx = (x + course * 11) % 19
            idx = 4 if (y - WALL_BOTTOM) % 7 < 2 else 3
            if sx == 0 or (y - WALL_BOTTOM) % 7 == 6:
                idx = 1
            if x > W - 40:
                idx = max(1, idx - 1)
            px[x, y] = c("stone", idx)
    for y in range(GROUND - 12, GROUND):
        for x in range(int(cxd) - 30, int(cxd) + 30):
            idx = 5 if y < GROUND - 9 else (4 if y < GROUND - 3 else 2)
            px[x, y] = c("stone", idx)
    outline(img, c("ink", 1))
    save(img, "cottage")

    # 夜里发光的窗（不受夜色压暗）：和小屋同样大小的一张图，只画窗玻璃
    g = new(W, H)
    gp = g.load()
    for (x0, y0, x1, y1) in (WIN_L, WIN_R):
        for y in range(y0, y1):
            for x in range(x0, x1):
                mull = abs(x - (x0 + x1) // 2) <= 0 or abs(y - (y0 + y1) // 2) <= 0
                if mull:
                    continue
                d = abs(x - (x0 + x1) / 2) / ((x1 - x0) / 2) + abs(y - (y0 + y1) / 2) / ((y1 - y0) / 2)
                gp[x, y] = c("warm", 6 if d < 0.7 else (5 if d < 1.3 else 4))
        # 窗帘的影子：两侧各一条
        for y in range(y0, y1):
            gp[x0, y] = c("warm", 3)
            gp[x0 + 1, y] = c("warm", 3)
            gp[x1 - 1, y] = c("warm", 3)
            gp[x1 - 2, y] = c("warm", 3)
    acx, acy = (ATTIC[0] + ATTIC[2]) / 2, (ATTIC[1] + ATTIC[3]) / 2
    for x, y in ellipse_points(acx, acy, 9, 9):
        if x != int(acx) and y != int(acy):
            gp[x, y] = c("warm", 5)
    rect(gp, LAMP[0], LAMP[1] + 1, LAMP[2], LAMP[3] - 1, c("warm", 6))
    save(g, "cottage_glass")


# ------------------------------------------------------------------ 其它摆设

def fence():
    """篱笆：横向一段 32px（两根柱子之间两道横杆），竖向一段只有柱子和一道侧面横杆。"""
    w, h = 32, 30
    img = new(w, h)
    px = img.load()
    for y0 in (8, 17):
        rect(px, 0, y0, w, y0 + 3, c("wood", 3))
        rect(px, 0, y0, w, y0 + 1, c("wood", 5))
        rect(px, 0, y0 + 3, w, y0 + 4, c("wood", 1))
    for x0 in (0,):
        rect(px, x0, 2, x0 + 6, h, c("wood", 3))
        rect(px, x0, 2, x0 + 2, h, c("wood", 4))
        rect(px, x0 + 5, 2, x0 + 6, h, c("wood", 1))
        rect(px, x0, 0, x0 + 6, 3, c("wood", 5))
    outline(img, c("wood", 0))
    save(img, "fence_h")
    v = new(10, 34)
    vp = v.load()
    rect(vp, 2, 4, 8, 34, c("wood", 3))
    rect(vp, 2, 4, 4, 34, c("wood", 4))
    rect(vp, 7, 4, 8, 34, c("wood", 1))
    rect(vp, 2, 2, 8, 5, c("wood", 5))
    outline(v, c("wood", 0))
    save(v, "fence_post")
    # 竖着的一段：两道横杆从上往下，镜头里看是两条贴在一起的竖线，底下一根柱子
    seg = new(10, 32)
    sp = seg.load()
    for y in range(32):
        sp[3, y] = c("wood", 4)
        sp[4, y] = c("wood", 3)
        sp[5, y] = c("wood", 2)
        sp[6, y] = c("wood", 1)
    outline(seg, c("wood", 0))
    save(seg, "fence_v")


def well():
    w, h = 64, 76
    img = new(w, h)
    px = img.load()
    # 石头井圈
    for y in range(42, 74):
        for x in range(6, 58):
            u = (x - 32) / 26
            course = (y - 42) // 6
            sx = (x + course * 7) % 12
            idx = 4 if u < -0.3 else (3 if u < 0.4 else 2)
            if sx == 0 or (y - 42) % 6 == 5:
                idx = 1
            px[x, y] = c("stone", idx)
    for x, y in ellipse_points(32, 44, 26, 8):
        px[x, y] = c("stone", 5)
    for x, y in ellipse_points(32, 44, 21, 5.5):
        px[x, y] = c("water", 1)
    for x, y in ellipse_points(30, 44, 10, 2):
        px[x, y] = c("water", 3)
    # 木架和小屋顶
    for x0 in (8, 52):
        rect(px, x0, 12, x0 + 5, 46, c("wood", 3))
        rect(px, x0, 12, x0 + 2, 46, c("wood", 4))
    rect(px, 8, 18, 57, 21, c("wood", 2))
    for k in range(14):
        rect(px, 2 + k, 12 - k * 0 - (k // 2), 62 - k, 13 - (k // 2), c("wood", 4 if k % 3 else 2))
    for y in range(2, 13):
        for x in range(2 + (12 - y), 62 - (12 - y)):
            px[x, y] = c("wood", 3 if (x + y) % 6 else 2)
    # 吊桶
    rect(px, 31, 21, 32, 32, c("ink", 1))
    rect(px, 27, 32, 37, 40, c("wood", 3))
    rect(px, 27, 34, 37, 35, c("stone", 4))
    outline(img, c("ink", 1))
    save(img, "well")


def mailbox():
    w, h = 22, 44
    img = new(w, h)
    px = img.load()
    rect(px, 9, 16, 13, h, c("wood", 3))
    rect(px, 9, 16, 10, h, c("wood", 4))
    for y in range(2, 18):
        for x in range(2, 20):
            r = math.hypot(x + 0.5 - 11, max(0, 8 - y) * 1.4)
            if y < 8 and r > 9:
                continue
            px[x, y] = c("ribbon", 2 if x < 9 else 1)
    rect(px, 4, 10, 18, 11, c("ribbon", 0))
    rect(px, 18, 4, 20, 12, c("gold", 2))      # 小旗
    rect(px, 20, 4, 21, 6, c("gold", 3))
    outline(img, c("ink", 1))
    save(img, "mailbox")


def woodpile():
    w, h = 56, 40
    img = new(w, h)
    px = img.load()
    logs = [(8, 32), (20, 32), (32, 32), (44, 32), (14, 22), (26, 22), (38, 22), (20, 12), (32, 12)]
    for cx, cy in logs:
        for x, y in ellipse_points(cx, cy, 6.5, 6.5):
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
            if d > 5.4:
                px[x, y] = c("bark", 2)
            else:
                ring = int(d) % 2
                px[x, y] = c("dirt", 5 if ring == 0 else 4) if d > 1 else c("dirt", 3)
        px[cx - 2, cy - 3] = c("dirt", 6)
    outline(img, c("bark", 0))
    save(img, "woodpile")


def barrel():
    w, h = 26, 32
    img = new(w, h)
    px = img.load()
    for y in range(4, h):
        bulge = 1 if 10 < y < 24 else 0
        for x in range(2 - bulge, 24 + bulge):
            u = (x - 2) / 22
            idx = 4 if u < 0.3 else (3 if u < 0.7 else 2)
            if (x - 2) % 5 == 0:
                idx -= 1
            px[x, y] = c("wood", idx)
    for y0 in (8, 24):
        rect(px, 1, y0, 25, y0 + 2, c("stone", 2))
    for x, y in ellipse_points(13, 5, 11, 3.5):
        px[x, y] = c("wood", 5 if x < 13 else 4)
    outline(img, c("ink", 1))
    save(img, "barrel")


def clothesline():
    """晾衣绳：两根杆子，一条绳，晾着他的苔绿外套和她的奶油色开衫。"""
    w, h = 150, 72
    img = new(w, h)
    px = img.load()
    for x0 in (4, w - 10):
        rect(px, x0, 6, x0 + 5, h, c("wood", 3))
        rect(px, x0, 6, x0 + 2, h, c("wood", 4))
        rect(px, x0 - 3, 6, x0 + 8, 9, c("wood", 4))
    for x in range(8, w - 8):
        sag = int(6 * math.sin(math.pi * (x - 8) / (w - 16)))
        px[x, 9 + sag] = c("cream", 1)

    def garment(x0, ramp, hi):
        top = 9 + int(6 * math.sin(math.pi * (x0 + 14 - 8) / (w - 16)))
        for y in range(top + 1, top + 30):
            half = 13 if y < top + 10 else 10
            for x in range(x0 + 14 - half, x0 + 14 + half):
                if y < top + 10 and abs(x - x0 - 14) > 10 and y > top + 8:
                    continue
                u = (x - x0) / 28
                idx = hi if u < 0.35 else (hi - 1 if u < 0.75 else hi - 2)
                px[x, y] = c(ramp, idx)
        rect(px, x0 + 8, top, x0 + 10, top + 3, c("wood", 4))   # 夹子
        rect(px, x0 + 18, top, x0 + 20, top + 3, c("wood", 4))

    garment(26, "jacket", 4)
    garment(84, "cream", 5)
    outline(img, c("ink", 1))
    save(img, "clothesline")


def crops():
    """菜园作物：嫩芽、胡萝卜缨、卷心菜、南瓜，每种 18×18。"""
    img = new(18 * 4, 18)
    px = img.load()
    # 嫩芽
    for (x, y, col) in [(8, 12, 3), (9, 12, 3), (7, 10, 4), (6, 9, 5), (10, 10, 4), (11, 9, 5), (8, 11, 3), (9, 11, 3)]:
        px[x, y] = c("leaf", col)
    # 胡萝卜缨
    o = 18
    for k in range(5):
        for t in range(9):
            x = o + 9 + int((k - 2) * t * 0.5)
            y = 15 - t
            if 0 <= x < o + 18:
                px[x, y] = c("leaf", 3 + (t > 5) + (k == 2))
    rect(px, o + 7, 15, o + 11, 17, c("warm", 3))
    # 卷心菜
    o = 36
    for x, y in ellipse_points(o + 9, 11, 7.5, 5.5):
        u = (x - o - 9) / 7.5
        px[x, y] = c("lily", 3 if u < -0.2 else 2)
    for x, y in ellipse_points(o + 9, 10, 4, 3):
        px[x, y] = c("grass", 5)
    # 南瓜
    o = 54
    for x, y in ellipse_points(o + 9, 11, 8, 5.5):
        u = (x - o - 9) / 8
        idx = 4 if u < -0.3 else (3 if u < 0.4 else 2)
        if abs(x - o - 9) in (3,):
            idx -= 1
        px[x, y] = c("warm", idx)
    rect(px, o + 8, 4, o + 10, 7, c("leaf", 3))
    outline(img, c("ink", 1))
    save(img, "crops")


def basket():
    """洗衣篮：藤编的，里面叠着一件衣服。"""
    w, h = 30, 20
    img = new(w, h)
    px = img.load()
    for y in range(6, h):
        for x in range(2, w - 2):
            col = c("reed", 2 if (x + y) % 3 else 1)
            if y == 6:
                col = c("reed", 2)
            px[x, y] = col
    rect(px, 5, 3, w - 5, 7, c("cream", 4))
    rect(px, 5, 3, w - 5, 4, c("cream", 5))
    outline(img, c("ink", 1))
    save(img, "basket")


def pot():
    w, h = 20, 26
    img = new(w, h)
    px = img.load()
    rect(px, 4, 14, 16, 26, c("warm", 2))
    rect(px, 3, 14, 17, 17, c("warm", 3))
    for (cx, cy, r) in ((10, 9, 6), (6, 7, 4), (14, 7, 4)):
        for x, y in ellipse_points(cx, cy, r, r * 0.8):
            px[x, y] = c("leaf", 4 if x < cx else 3)
    for (x, y) in ((8, 4), (12, 5), (10, 8)):
        px[x, y] = c("flower", 3)
    outline(img, c("ink", 1))
    save(img, "pot")


def flowerbush():
    """墙根的矮花丛：一小团叶子，几朵花。"""
    w, h = 26, 18
    img = new(w, h)
    px = img.load()
    rng = random.Random(9)
    for (cx, cy, r) in ((7, 11, 6), (18, 11, 6), (13, 7, 6)):
        for x, y in ellipse_points(cx, cy, r, r * 0.85):
            u = (x - cx) / r
            px[x, y] = c("leaf", 4 if u < -0.2 else 3)
    for _ in range(5):
        x, y = rng.randrange(4, w - 4), rng.randrange(3, 12)
        col = rng.choice([c("flower", 3), c("ribbon", 2), c("flower", 1)])
        px[x, y] = col
        px[x + 1, y] = col
    outline(img, c("leaf", 0))
    save(img, "flowerbush")


def main():
    cottage()
    fence()
    well()
    mailbox()
    woodpile()
    barrel()
    clothesline()
    crops()
    basket()
    pot()
    flowerbush()
    print("yard props ok")


if __name__ == "__main__":
    main()
