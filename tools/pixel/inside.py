"""小屋里面：一个暖和的房间。

世界 640×360（正好一屏），镜头不动。后墙是灰泥配木框，下半截护墙板；
后墙正中是石头壁炉，两边两扇窗看得见外面的夜空；壁炉前一块椭圆地毯，
地毯上一张背对镜头的双人沙发——两个人可以坐在炉火前。左下是床，右边是厨房和小餐桌，
左上角书桌上摊着手账。

输出：village/art/inside/*.png 和 village/regions/cottage/layout.json
"""
import json
import math
import random
from pathlib import Path

from PIL import Image

import pal
from pal import c, CLEAR
from pxlib import bayer, ellipse_points, outline, shift

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "village/art/inside"
W, H = 640, 360
L, R = 40, 600            # 房间左右内墙
WALL_TOP, WALL_BOTTOM = 22, 116   # 后墙
FLOOR_BOTTOM = 330        # 地板到这里，下面是南墙
DOOR = (296, 344)         # 门洞左右


def new(w, h):
    return Image.new("RGBA", (w, h), CLEAR)


def save(img, name):
    pal.save(img, OUT / f"{name}.png", name)


def rect(px, x0, y0, x1, y1, col):
    for y in range(int(y0), int(y1)):
        for x in range(int(x0), int(x1)):
            px[x, y] = col


WIN_A = (128, 40, 176, 92)
WIN_B = (464, 40, 512, 92)


def room():
    img = Image.new("RGBA", (W, H), c("ink", 0))
    px = img.load()
    rng = random.Random(2)
    # 后墙：上面灰泥，下面护墙板，顶上一根大梁
    for y in range(WALL_TOP, WALL_BOTTOM):
        for x in range(L, R):
            if y < WALL_TOP + 8:
                col = c("wood", 2 if y < WALL_TOP + 6 else 1)
                if y == WALL_TOP:
                    col = c("wood", 3)
            elif y < WALL_BOTTOM - 34:
                col = c("cream", 4)
                if (x * 7 + y * 5) % 29 == 0:
                    col = c("cream", 3)
                if y < WALL_TOP + 14:
                    col = c("cream", 3)                  # 梁下的影子
            else:
                k = (x - L) % 40
                col = c("wood", 3)
                if k in (0, 1):
                    col = c("wood", 1)
                elif k == 2:
                    col = c("wood", 4)
                if y == WALL_BOTTOM - 34:
                    col = c("wood", 5)
                elif y == WALL_BOTTOM - 33:
                    col = c("wood", 2)
            px[x, y] = col
    for x0 in (L, 220, 420, R - 8):                     # 立柱
        rect(px, x0, WALL_TOP + 8, x0 + 8, WALL_BOTTOM - 34, c("wood", 2))
        rect(px, x0, WALL_TOP + 8, x0 + 2, WALL_BOTTOM - 34, c("wood", 3))
    # 窗：窗框、窗棂；玻璃里画夜空由发光层负责，这里填暗色
    for (x0, y0, x1, y1) in (WIN_A, WIN_B):
        rect(px, x0 - 4, y0 - 4, x1 + 4, y1 + 6, c("wood", 3))
        rect(px, x0 - 4, y0 - 4, x1 + 4, y0 - 3, c("wood", 5))
        for y in range(y0, y1):                             # 白天的天空：上浅下深，远处一排树
            rect(px, x0, y, x1, y + 1, c("water", 7 if y < y0 + 18 else 6))
        for x in range(x0, x1):
            top = y1 - 9 - int(4 * abs(math.sin(x * 0.4)))
            rect(px, x, top, x + 1, y1, c("leaf", 3))
        rect(px, (x0 + x1) // 2 - 1, y0, (x0 + x1) // 2 + 1, y1, c("wood", 2))
        rect(px, x0, (y0 + y1) // 2 - 1, x1, (y0 + y1) // 2 + 1, c("wood", 2))
        rect(px, x0 - 6, y1 + 4, x1 + 6, y1 + 8, c("wood", 4))   # 窗台
        rect(px, x0 - 6, y1 + 7, x1 + 6, y1 + 8, c("wood", 1))
        # 窗帘：两边束起来的布
        for side in (-1, 1):
            cx = x0 - 6 if side < 0 else x1 + 1
            for y in range(y0 - 6, y1 + 2):
                w = 5 if abs(y - (y0 + y1) // 2 - 6) > 4 else 3
                for x in range(cx, cx + w):
                    u = (x - cx) / w
                    px[x, y] = c("ribbon", 2 if u < 0.5 else 1)
        rect(px, x0 - 10, y0 - 8, x1 + 10, y0 - 6, c("wood", 1))          # 窗帘杆
    # 两侧墙的顶面（从上往下看是一条深色木）
    for (x0, x1) in ((L - 12, L), (R, R + 12)):
        for y in range(WALL_TOP, FLOOR_BOTTOM + 20):
            for x in range(x0, x1):
                inner = x == (x1 - 1 if x0 < L else x0)
                px[x, y] = c("wood", 1 if not inner else 2)
    # 地板：横铺木板，每块 9px，接缝错开，靠墙一圈压暗
    for y in range(WALL_BOTTOM, FLOOR_BOTTOM):
        row = (y - WALL_BOTTOM) // 9
        yy = (y - WALL_BOTTOM) % 9
        r2 = random.Random(row * 17)
        joints = {r2.randrange(L, R) for _ in range(3)}
        tone = r2.choice([3, 3, 4])
        for x in range(L, R):
            col = c("wood", tone)
            if yy == 8:
                col = c("wood", 1)
            elif yy == 0:
                col = c("wood", tone + 1)
            elif x in joints:
                col = c("wood", 1)
            elif (x * 3 + row * 11) % 37 < 2:
                col = c("wood", tone - 1)
            if y < WALL_BOTTOM + 6 or x < L + 4 or x > R - 5:
                col = shift(col, -1)                       # 墙根的阴影
            px[x, y] = col
    # 地毯：壁炉前一块椭圆编织毯，三圈颜色
    for x, y in ellipse_points(320, 212, 104, 44):
        d = ((x + 0.5 - 320) / 104) ** 2 + ((y + 0.5 - 212) / 44) ** 2
        ring = 0 if d > 0.82 else (1 if d > 0.58 else (2 if d > 0.3 else 3))
        cols = [c("ribbon", 1), c("cream", 3), c("ribbon", 2), c("cream", 4)]
        col = cols[ring]
        if (x + y) % 4 == 0 and ring in (1, 3):
            col = shift(col, -1)                       # 编织纹
        px[x, y] = col
    for x, y in ellipse_points(320, 213, 105, 45):
        if px[x, y][:3] not in {c("ribbon", 1)[:3], c("cream", 3)[:3], c("ribbon", 2)[:3], c("cream", 4)[:3], c("cream", 2)[:3], c("ribbon", 0)[:3]}:
            pass
    # 床边小地毯
    rect(px, 84, 300, 156, 322, c("cloth", 2))
    rect(px, 86, 302, 154, 320, c("cloth", 1))
    for x in range(88, 152, 4):
        px[x, 311] = c("cream", 3)
    # 南墙：门洞两侧的墙顶，门口一块门垫
    for y in range(FLOOR_BOTTOM, FLOOR_BOTTOM + 20):
        for x in range(L - 12, R + 12):
            if DOOR[0] <= x < DOOR[1]:
                continue
            col = c("wood", 2) if y < FLOOR_BOTTOM + 4 else c("cream", 3)
            if y == FLOOR_BOTTOM:
                col = c("wood", 4)
            if y > FLOOR_BOTTOM + 15:
                col = c("stone", 2)
            px[x, y] = col
    rect(px, DOOR[0], FLOOR_BOTTOM, DOOR[1], FLOOR_BOTTOM + 20, c("wood", 3))
    rect(px, DOOR[0] + 6, FLOOR_BOTTOM - 14, DOOR[1] - 6, FLOOR_BOTTOM + 2, c("moss", 1))
    for x in range(DOOR[0] + 8, DOOR[1] - 8, 3):
        px[x, FLOOR_BOTTOM - 7] = c("moss", 2)
    save(img, "room")

    # 窗外的夜空（发光层，不受室内光照影响）：深蓝、星点、一弯月亮在 A 窗
    g = new(W, H)
    gp = g.load()
    for i, (x0, y0, x1, y1) in enumerate((WIN_A, WIN_B)):
        for y in range(y0, y1):
            for x in range(x0, x1):
                t = (y - y0) / (y1 - y0)
                gp[x, y] = c("water", 1 if t < 0.5 else 2)
        for k in range(7):
            sx, sy = x0 + 3 + rng.randrange(x1 - x0 - 6), y0 + 3 + rng.randrange(y1 - y0 - 12)
            gp[sx, sy] = c("water", 7)
        # 远处的树梢剪影
        for x in range(x0, x1):
            top = y1 - 8 - int(4 * abs(math.sin(x * 0.4 + i)))
            for y in range(top, y1):
                gp[x, y] = c("leaf", 0)
        rect(gp, (x0 + x1) // 2 - 1, y0, (x0 + x1) // 2 + 1, y1, c("wood", 2))
        rect(gp, x0, (y0 + y1) // 2 - 1, x1, (y0 + y1) // 2 + 1, c("wood", 2))
    for x, y in ellipse_points(140, 54, 6, 6):
        gp[x, y] = c("moon", 1)
    for x, y in ellipse_points(143, 52, 5, 5):
        gp[x, y] = c("water", 1)
    save(g, "windows_night")


# ------------------------------------------------------------------ 家具

def fireplace():
    w, h = 108, 104
    img = new(w, h)
    px = img.load()
    for y in range(10, h):
        for x in range(4, w - 4):
            course = (y - 10) // 9
            sx = (x + course * 9) % 17
            idx = 4 if x < 30 else (3 if x < 80 else 2)
            if sx == 0 or (y - 10) % 9 == 8:
                idx = 1
            px[x, y] = c("stone", idx)
    # 炉膛：拱形黑洞
    for y in range(48, h - 8):
        for x in range(26, w - 26):
            r = math.hypot(x + 0.5 - w / 2, max(0, 62 - y) * 1.2)
            if y < 62 and r > 28:
                continue
            px[x, y] = c("ink", 0) if y < h - 14 else c("stone", 1)
    # 炉台和壁炉架
    rect(px, 0, 34, w, 44, c("wood", 3))
    rect(px, 0, 34, w, 36, c("wood", 5))
    rect(px, 0, 42, w, 44, c("wood", 1))
    rect(px, 10, h - 8, w - 10, h, c("stone", 5))
    rect(px, 10, h - 3, w - 10, h, c("stone", 2))
    # 架子上：两根蜡烛、一个小相框、一盆绿萝垂下来
    for cx in (16, 24):
        rect(px, cx, 22, cx + 3, 34, c("cream", 5))
        px[cx + 1, 21] = c("warm", 5)
        px[cx + 1, 20] = c("warm", 6)
    rect(px, 46, 18, 62, 34, c("wood", 2))
    rect(px, 48, 20, 60, 32, c("water", 5))
    px[51, 26] = c("ribbon", 2)
    px[56, 26] = c("ribbon", 2)
    for x, y in ellipse_points(88, 30, 7, 5):
        px[x, y] = c("leaf", 4 if y < 29 else 3)
    rect(px, 84, 30, 92, 35, c("warm", 2))
    for k in range(14):
        px[94 + (k % 2), 36 + k] = c("leaf", 3 if k % 3 else 4)
    # 柴架
    rect(px, 36, h - 18, w - 36, h - 15, c("ink", 1))
    for lx in (38, 52, 62):
        rect(px, lx, h - 24, lx + 10, h - 18, c("bark", 2))
        rect(px, lx, h - 24, lx + 10, h - 23, c("dirt", 4))
    outline(img, c("ink", 1))
    save(img, "fireplace")
    # 火：三帧，不受夜色影响
    fire = new(44 * 3, 34)
    fp = fire.load()
    for f in range(3):
        rng = random.Random(f + 11)
        for x in range(4, 40):
            hgt = 10 + int(14 * math.sin((x - 4) / 36 * math.pi)) + rng.randrange(-3, 4)
            for y in range(34 - hgt, 34):
                t = (34 - y) / max(1, hgt)
                col = c("warm", 6) if t < 0.35 else (c("warm", 5) if t < 0.6 else (c("warm", 4) if t < 0.85 else c("warm", 3)))
                if abs(x - 22) > 12 and t > 0.5:
                    col = c("warm", 3)
                fp[f * 44 + x, y] = col
        for _ in range(4):
            sx, sy = rng.randrange(10, 34), rng.randrange(0, 10)
            fp[f * 44 + sx, sy] = c("warm", 5)
    save(fire, "fire")


def sofa():
    """从背后看的双人沙发：靠背、两边扶手、两个靠垫的顶。"""
    w, h = 112, 50
    img = new(w, h)
    px = img.load()
    for y in range(8, h - 6):
        for x in range(4, w - 4):
            u = (x - 4) / (w - 8)
            idx = 3 if y < 12 else 2
            if y == 8:
                idx = 4
            if abs(x - w / 2) < 1:
                idx = 1                                  # 两块靠背之间的缝
            if x < 16 or x > w - 17:
                idx = 3 if x < 16 else 1                 # 扶手
            px[x, y] = c("jacket", idx)
    for x in range(4, 16):
        for y in range(4, 10):
            px[x, y] = c("jacket", 3)
    for x in range(w - 16, w - 4):
        for y in range(4, 10):
            px[x, y] = c("jacket", 2)
    rect(px, 4, h - 8, w - 4, h - 6, c("jacket", 1))
    for lx in (10, w - 14):
        rect(px, lx, h - 6, lx + 4, h, c("wood", 2))
    outline(img, c("ink", 1))
    save(img, "sofa")


def bed():
    """双人床：床头靠北，拼布被子，两个枕头。"""
    w, h = 104, 96
    img = new(w, h)
    px = img.load()
    rect(px, 4, 0, w - 4, 16, c("wood", 3))
    rect(px, 4, 0, w - 4, 2, c("wood", 5))
    for x0 in (4, w - 10):
        rect(px, x0, 0, x0 + 6, 20, c("wood", 2))
        rect(px, x0, 0, x0 + 6, 2, c("wood", 4))
    rect(px, 6, 16, w - 6, h - 6, c("cream", 5))
    for x0 in (12, 54):                               # 枕头
        rect(px, x0, 20, x0 + 38, 34, c("cream", 5))
        rect(px, x0, 32, x0 + 38, 34, c("cream", 3))
        rect(px, x0, 20, x0 + 38, 21, c("moon", 1))
    # 拼布被子：方格，三种颜色交替
    colors = [c("cloth", 2), c("ribbon", 2), c("cream", 4), c("jacket", 3), c("flower", 1)]
    for y in range(38, h - 8):
        for x in range(6, w - 6):
            cell = ((x - 6) // 12 + (y - 38) // 12 * 3) % len(colors)
            col = colors[cell]
            if (x - 6) % 12 == 0 or (y - 38) % 12 == 0:
                col = c("cream", 2)
            if y < 42:
                col = c("cream", 5) if y < 40 else c("cream", 3)    # 翻过来的被头
            px[x, y] = col
    rect(px, 6, h - 8, w - 6, h - 6, c("cloth", 1))
    rect(px, 4, h - 6, w - 4, h, c("wood", 2))
    outline(img, c("ink", 1))
    save(img, "bed")


def table_set():
    w, h = 96, 60
    img = new(w, h)
    px = img.load()
    # 两把椅子在桌子两侧（侧面看椅背）
    for x0 in (2, w - 16):
        rect(px, x0, 10, x0 + 14, 40, c("wood", 3))
        rect(px, x0 + 2, 12, x0 + 12, 30, c("wood", 4))
        rect(px, x0, 40, x0 + 3, 56, c("wood", 2))
        rect(px, x0 + 11, 40, x0 + 14, 56, c("wood", 2))
    for x, y in ellipse_points(48, 28, 30, 14):
        px[x, y] = c("wood", 4 if y < 24 else 3)
    for x, y in ellipse_points(48, 27, 26, 11):
        px[x, y] = c("cream", 5)                       # 桌布
    rect(px, 44, 40, 52, 56, c("wood", 2))
    rect(px, 36, 54, 60, 57, c("wood", 2))
    # 桌上：一只花瓶插着小白花、两只杯子
    rect(px, 45, 16, 51, 26, c("water", 5))
    for (x, y) in ((44, 13), (48, 11), (51, 14), (47, 14)):
        px[x, y] = c("flower", 3)
    for k in range(4):
        px[46 + k % 2, 15 + k] = c("leaf", 3)
    for cx in (32, 62):
        rect(px, cx, 24, cx + 6, 30, c("moon", 1))
        rect(px, cx + 1, 25, cx + 5, 26, c("dirt", 3))
    outline(img, c("ink", 1))
    save(img, "table")


def kitchen():
    w, h = 116, 76
    img = new(w, h)
    px = img.load()
    rect(px, 0, 26, w, h, c("wood", 3))
    rect(px, 0, 26, w, 32, c("stone", 5))              # 台面
    rect(px, 0, 26, w, 27, c("stone", 6))
    for x0 in range(4, w - 4, 28):                     # 柜门
        rect(px, x0, 38, x0 + 24, h - 4, c("wood", 4))
        rect(px, x0 + 2, 40, x0 + 22, h - 6, c("wood", 3))
        rect(px, x0 + 18, 50, x0 + 20, 56, c("gold", 2))
    # 炉子和水壶
    rect(px, 70, 16, 112, 32, c("ink", 1))
    rect(px, 72, 18, 110, 30, c("stone", 1))
    for cx in (80, 100):
        for x, y in ellipse_points(cx, 24, 5, 3):
            px[x, y] = c("stone", 3)
    for x, y in ellipse_points(100, 14, 7, 6):
        px[x, y] = c("water", 5 if x < 100 else 4)
    rect(px, 106, 10, 110, 12, c("water", 4))
    # 墙上挂的锅和一排罐子
    for x0, col in ((10, c("warm", 2)), (24, c("water", 5)), (38, c("gold", 2))):
        rect(px, x0, 8, x0 + 10, 22, col)
        rect(px, x0, 6, x0 + 10, 8, c("wood", 4))
    for x, y in ellipse_points(58, 12, 7, 6):
        px[x, y] = c("stone", 2)
    rect(px, 57, 0, 59, 6, c("ink", 1))
    outline(img, c("ink", 1))
    save(img, "kitchen")


def bookshelf():
    w, h = 56, 92
    img = new(w, h)
    px = img.load()
    rect(px, 0, 0, w, h, c("wood", 2))
    rect(px, 0, 0, w, 3, c("wood", 4))
    rng = random.Random(5)
    for row, y0 in enumerate((4, 25, 46, 67)):
        rect(px, 4, y0 + 18, w - 4, y0 + 20, c("wood", 4))
        x = 5
        while x < w - 8:
            bw = rng.randrange(3, 6)
            bh = rng.randrange(12, 18)
            col = rng.choice([c("ribbon", 1), c("cloth", 2), c("jacket", 3), c("gold", 1), c("cream", 4), c("water", 4)])
            rect(px, x, y0 + 18 - bh, x + bw, y0 + 18, col)
            rect(px, x, y0 + 18 - bh, x + 1, y0 + 18, shift(col, 1))
            x += bw + (1 if rng.random() < 0.7 else 4)
    outline(img, c("ink", 1))
    save(img, "bookshelf")


def desk():
    """书桌：摊开的手账、一盏台灯、一支笔。"""
    w, h = 64, 52
    img = new(w, h)
    px = img.load()
    rect(px, 0, 18, w, 26, c("wood", 4))
    rect(px, 0, 18, w, 19, c("wood", 5))
    rect(px, 2, 26, 6, h, c("wood", 2))
    rect(px, w - 6, 26, w - 2, h, c("wood", 2))
    rect(px, 2, 26, w - 2, 36, c("wood", 3))
    rect(px, w // 2 - 4, 30, w // 2 + 4, 32, c("gold", 2))
    # 摊开的手账：深蓝封皮 + 两页
    rect(px, 14, 10, 44, 20, c("cloth", 1))
    rect(px, 16, 11, 29, 19, c("paper", 6))
    rect(px, 30, 11, 43, 19, c("paper", 5))
    for y in (13, 15, 17):
        rect(px, 18, y, 27, y + 1, c("paper", 3))
        rect(px, 32, y, 41, y + 1, c("paper", 3))
    rect(px, 29, 11, 30, 19, c("paper", 2))
    # 台灯
    rect(px, 52, 4, 54, 18, c("gold", 1))
    rect(px, 46, 0, 60, 6, c("jacket", 3))
    rect(px, 47, 6, 59, 7, c("warm", 5))
    rect(px, 48, 16, 58, 18, c("gold", 2))
    outline(img, c("ink", 1))
    save(img, "desk")


def dog():
    """趴在壁炉边睡觉的小狗：奶油色，卷成一团，尾巴绕到前面。"""
    w, h = 34, 20
    img = new(w, h)
    px = img.load()
    for x, y in ellipse_points(17, 12, 14, 7):
        u = (x - 17) / 14
        px[x, y] = c("cream", 4 if u < -0.2 else (3 if u < 0.5 else 2))
    for x, y in ellipse_points(8, 9, 6, 5):        # 头
        px[x, y] = c("cream", 5 if x < 7 else 4)
    for x, y in ((4, 6), (5, 5), (11, 5), (12, 6)):   # 耳朵
        px[x, y] = c("dirt", 3)
    px[6, 9] = c("ink", 0)                          # 闭着的眼睛
    px[7, 9] = c("ink", 0)
    px[3, 11] = c("ink", 1)                         # 鼻子
    for k in range(8):                              # 尾巴
        px[26 - k, 17 - (k // 4)] = c("cream", 5)
    outline(img, c("dirt", 1))
    save(img, "dog")
    # 狗窝垫子
    m = new(46, 20)
    mp = m.load()
    for x, y in ellipse_points(23, 10, 22, 9):
        d = ((x - 23) / 22) ** 2 + ((y - 10) / 9) ** 2
        mp[x, y] = c("ribbon", 1) if d > 0.6 else c("ribbon", 2)
    outline(m, c("ink", 1))
    save(m, "dog_bed")


def plant():
    w, h = 26, 40
    img = new(w, h)
    px = img.load()
    rect(px, 6, 26, 20, 40, c("warm", 2))
    rect(px, 5, 26, 21, 29, c("warm", 3))
    for k, (cx, cy, r) in enumerate([(13, 16, 8), (7, 12, 6), (19, 12, 6), (13, 6, 5)]):
        for x, y in ellipse_points(cx, cy, r, r * 0.8):
            if 0 <= x < w and 0 <= y < h:
                px[x, y] = c("leaf", 4 if (x < cx and y < cy) else 3)
    outline(img, c("ink", 1))
    save(img, "plant")


def lamp():
    w, h = 18, 64
    img = new(w, h)
    px = img.load()
    rect(px, 8, 18, 10, h - 4, c("gold", 1))
    rect(px, 3, h - 4, 15, h, c("gold", 2))
    for y in range(2, 18):
        half = 4 + (y - 2) // 3
        rect(px, 9 - half, y, 9 + half, y + 1, c("cream", 4 if y < 10 else 3))
    outline(img, c("ink", 1))
    save(img, "floor_lamp")
    g = new(w, h)
    gp = g.load()
    for y in range(3, 17):
        half = 3 + (y - 2) // 3
        for x in range(9 - half, 9 + half):
            gp[x, y] = c("warm", 6 if y < 11 else 5)
    save(g, "floor_lamp_glass")


def moonbeam():
    """窗户投到地板上的月光：一个往右下斜的平行四边形，中间一道十字窗格暗线。
    红通道 255 = 一级亮，128 = 二级（靠边一圈）。不过色板检查，因为它只当遮罩用。"""
    w, h = 74, 40
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        shear = int(y * 0.55)
        for x in range(shear, shear + 48):
            if x >= w:
                continue
            u = x - shear
            edge = u < 2 or u > 45 or y < 2 or y > h - 3
            mull = abs(u - 24) <= 1 or abs(y - h // 2) <= 1
            if mull:
                continue
            px[x, y] = (128 if edge else 255, 0, 0, 255)
    OUT.mkdir(parents=True, exist_ok=True)
    img.save(OUT / "moonbeam.png")


def wall_things():
    """墙上两个人的东西：一张小合照、一束倒挂的干花、一排挂钩和两条围巾。"""
    # 合照：木框里画着两个人的背影和一轮月亮
    w, h = 30, 24
    img = new(w, h)
    px = img.load()
    rect(px, 0, 0, w, h, c("wood", 3))
    rect(px, 0, 0, w, 1, c("wood", 5))
    rect(px, 3, 3, w - 3, h - 3, c("water", 3))
    rect(px, 3, 14, w - 3, h - 3, c("grass", 3))
    for x, y in ellipse_points(22, 7, 2.5, 2.5):
        px[x, y] = c("moon", 1)
    for cx, hair in ((12, "hairm"), (17, "hairf")):
        for x, y in ellipse_points(cx, 13, 2.6, 2.6):
            px[x, y] = c(hair, 2)
        rect(px, cx - 2, 15, cx + 3, h - 3, c("jacket", 3) if hair == "hairm" else c("cream", 4))
    outline(img, c("ink", 1))
    save(img, "wall_photo")
    # 干花：一束倒挂，绳子系在钉子上
    w, h = 18, 30
    img = new(w, h)
    px = img.load()
    rect(px, 8, 0, 10, 4, c("ink", 1))
    rect(px, 6, 4, 12, 7, c("reed", 1))
    rng = random.Random(4)
    for k in range(7):
        x0 = 9 + rng.randrange(-4, 5)
        for y in range(7, 18 + rng.randrange(0, 6)):
            px[x0 + (y - 7) * (x0 - 9) // 12, y] = c("moss", 1)
        ty = 18 + rng.randrange(0, 8)
        col = rng.choice([c("ribbon", 2), c("flower", 1), c("gold", 2), c("flower", 2)])
        for dx, dy in ((0, 0), (1, 0), (0, 1), (-1, 1)):
            px[min(w - 1, max(0, x0 + dx)), min(h - 1, ty + dy)] = col
    outline(img, c("ink", 1))
    save(img, "dried_flowers")
    # 挂钩和围巾：一条苔绿、一条玫瑰色，垂下来
    w, h = 58, 34
    img = new(w, h)
    px = img.load()
    rect(px, 0, 2, w, 6, c("wood", 3))
    rect(px, 0, 2, w, 3, c("wood", 5))
    for hx in (10, 28, 46):
        rect(px, hx, 6, hx + 2, 10, c("gold", 2))
    for hx, ramp, hi in ((10, "jacket", 4), (28, "ribbon", 2)):
        for y in range(9, h):
            for x in range(hx - 3, hx + 5):
                u = (x - hx + 3) / 8
                px[x, y] = c(ramp, hi if u < 0.4 else max(0, hi - 1))
        for x in range(hx - 3, hx + 5, 2):
            px[x, h - 1] = c(ramp, max(0, hi - 2))      # 流苏
    outline(img, c("ink", 1))
    save(img, "scarf_hooks")


def main():
    room()
    fireplace()
    sofa()
    bed()
    table_set()
    kitchen()
    bookshelf()
    desk()
    dog()
    plant()
    lamp()
    moonbeam()
    wall_things()
    layout = {
        "size": [W, H],
        "fireplace": [320, 130],
        "fire": [298, 86],
        "sofa": [320, 236],
        "bed": [118, 300],
        "table": [512, 262],
        "kitchen": [540, 130],
        "bookshelf": [214, 122],
        "desk": [80, 136],
        "dog_bed": [420, 160],
        "dog": [420, 156],
        "wall": {"wall_photo": [400, 70], "dried_flowers": [446, 66], "scarf_hooks": [84, 86]},
        "plants": [[58, 330], [584, 330], [380, 128]],
        "floor_lamp": [256, 176],
        "windows": [list(WIN_A), list(WIN_B)],
        "door": [320, 336],
        "seat": {"hero": [306, 226], "partner": [333, 226], "stand": [320, 258]},
        "bed_spot": [118, 312],
        "desk_spot": [80, 152],
        "entries": {"default": [320, 316, 1], "yard": [320, 316, 1]},
        "exits": [{"rect": [296, 340, 48, 30], "to": "yard", "entry": "cottage"}],
    }
    (ROOT / "village/regions/cottage").mkdir(parents=True, exist_ok=True)
    (ROOT / "village/regions/cottage/layout.json").write_text(json.dumps(layout, ensure_ascii=False, indent=1))
    print("inside ok")


if __name__ == "__main__":
    main()
