"""种菜用的图：三种作物各四个生长阶段、浇过水的湿土、目标格的框、快捷栏图标。

作物：0 胡萝卜、1 卷心菜、2 南瓜。阶段：0 刚播下的小土包、1 嫩芽、2 长叶、3 成熟。
每格 20×24，脚底在第 22 行。
"""
import math
import random
from pathlib import Path

from PIL import Image

import pal
from pal import c, CLEAR
from pxlib import ellipse_points, outline

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "village/art/farm"
CW, CH = 20, 24


def new(w, h):
    return Image.new("RGBA", (w, h), CLEAR)


def save(img, name):
    pal.save(img, OUT / f"{name}.png", name)


def rect(px, x0, y0, x1, y1, col):
    for y in range(int(y0), int(y1)):
        for x in range(int(x0), int(x1)):
            px[x, y] = col


def mound(px, ox, oy):
    for x, y in ellipse_points(ox + 10, oy + 20, 5, 2.4):
        px[x, y] = c("dirt", 4 if y < oy + 20 else 3)


def sprout(px, ox, oy, h=5):
    for k in range(h):
        px[ox + 10, oy + 20 - k] = c("leaf", 3)
    for (dx, dy, i) in ((-2, -h, 4), (-1, -h + 1, 4), (1, -h, 5), (2, -h + 1, 4)):
        px[ox + 10 + dx, oy + 20 + dy] = c("leaf", i)


def leaves_fan(px, ox, oy, n, length, ramp="leaf"):
    for k in range(n):
        ang = math.pi * (0.25 + 0.5 * k / max(1, n - 1))
        for t in range(length):
            x = ox + 10 + int(round(math.cos(ang) * t * 0.9))
            y = oy + 20 - int(round(math.sin(ang) * t))
            px[x, y] = c(ramp, 3 if t < length - 2 else 5)
            if t > 2:
                px[x + 1, y] = c(ramp, 4)


def crop_sheet():
    img = new(CW * 4, CH * 3)
    px = img.load()
    for row in range(3):
        oy = row * CH
        # 阶段 0：小土包
        mound(px, 0, oy)
        # 阶段 1：嫩芽
        mound(px, CW, oy)
        sprout(px, CW, oy)
        # 阶段 2：长叶
        mound(px, CW * 2, oy)
        if row == 0:
            leaves_fan(px, CW * 2, oy, 4, 8)
        elif row == 1:
            for x, y in ellipse_points(CW * 2 + 10, oy + 17, 5, 3.5):
                px[x, y] = c("lily", 3 if x < CW * 2 + 10 else 2)
        else:
            leaves_fan(px, CW * 2, oy, 3, 7)
            for x, y in ellipse_points(CW * 2 + 13, oy + 19, 3, 2):
                px[x, y] = c("warm", 3)
        # 阶段 3：成熟
        ox = CW * 3
        if row == 0:                      # 胡萝卜：浓密的缨子，橙色的头露出土
            leaves_fan(px, ox, oy - 3, 6, 12)
            for x, y in ellipse_points(ox + 10, oy + 19, 3.5, 2.5):
                px[x, y] = c("warm", 4 if x < ox + 10 else 3)
            mound(px, ox, oy + 1)
        elif row == 1:                    # 卷心菜：一层层包起来的叶
            for x, y in ellipse_points(ox + 10, oy + 16, 8.5, 6.5):
                u = (x - ox - 10) / 8.5
                px[x, y] = c("lily", 3 if u < -0.2 else 2)
            for x, y in ellipse_points(ox + 10, oy + 15, 5, 4):
                px[x, y] = c("grass", 5 if x < ox + 10 else 4)
            for x, y in ellipse_points(ox + 9, oy + 14, 2, 1.5):
                px[x, y] = c("grass", 6)
        else:                             # 南瓜：圆滚滚，三道瓣，一根蒂
            for x, y in ellipse_points(ox + 10, oy + 16, 8.5, 6):
                u = (x - ox - 10) / 8.5
                idx = 4 if u < -0.35 else (3 if u < 0.45 else 2)
                if abs(x - ox - 10) in (3, 4) and abs(y - oy - 16) < 4:
                    idx = max(1, idx - 1)
                px[x, y] = c("warm", idx)
            rect(px, ox + 9, oy + 7, ox + 11, oy + 11, c("leaf", 2))
            for k in range(5):
                px[ox + 12 + k, oy + 10 - k // 2] = c("leaf", 4)
    outline(img, c("ink", 1))
    save(img, "crops")


def wet_soil():
    """浇过水的土：一块深色的湿印子（只在土上画，形状不规则）。"""
    w, h = 22, 14
    img = new(w, h)
    px = img.load()
    rng = random.Random(3)
    for x, y in ellipse_points(11, 7, 10.5, 6.2):
        if rng.random() < 0.94:
            px[x, y] = c("dirt", 1)
    save(img, "wet")


def cursor():
    """目标格的框：四个角的小折线，暖白色。"""
    w, h = 24, 20
    img = new(w, h)
    px = img.load()
    for (x0, y0, sx, sy) in ((0, 0, 1, 1), (w - 1, 0, -1, 1), (0, h - 1, 1, -1), (w - 1, h - 1, -1, -1)):
        for k in range(4):
            px[x0 + sx * k, y0] = c("paper", 6)
            px[x0, y0 + sy * k] = c("paper", 6)
    save(img, "cursor")


def icons():
    """快捷栏和篮子里的图标，每个 16×16：水壶、三种种子袋、三种收获。"""
    img = new(16 * 7, 16)
    px = img.load()
    # 水壶
    rect(px, 3, 6, 11, 14, c("water", 5))
    rect(px, 3, 6, 11, 7, c("water", 6))
    rect(px, 3, 13, 11, 14, c("water", 3))
    for k in range(5):
        px[11 + k, 9 - k // 2] = c("water", 5)
    px[15, 6] = c("water", 7)
    for x, y in ellipse_points(7, 5, 3.5, 2.5):
        if y < 5:
            px[x, y] = c("stone", 4)
    # 种子袋：麻布袋，袋口扎绳，正面画着对应的作物
    for k, mark in enumerate((("warm", 4), ("lily", 3), ("warm", 3))):
        o = 16 * (k + 1)
        for y in range(5, 15):
            half = 4 if y < 7 else 5
            for x in range(o + 8 - half, o + 8 + half):
                px[x, y] = c("paper", 4 if x < o + 8 else 3)
        rect(px, o + 5, 3, o + 11, 5, c("paper", 4))
        rect(px, o + 5, 5, o + 11, 6, c("reed", 1))
        for x, y in ellipse_points(o + 8, 10, 2.2, 2.2):
            px[x, y] = c(*mark)
    # 收获：胡萝卜、卷心菜、南瓜
    o = 16 * 4
    for t in range(9):
        w = max(1, 3 - t // 3)
        for x in range(o + 7 - w // 2, o + 7 + w // 2 + 1):
            px[x + t // 3, 4 + t] = c("warm", 4 if x < o + 7 else 3)
    for k in range(4):
        px[o + 5 + k, 3 - k // 2] = c("leaf", 4)
    o = 16 * 5
    for x, y in ellipse_points(o + 8, 9, 6, 5):
        px[x, y] = c("lily", 3 if x < o + 8 else 2)
    for x, y in ellipse_points(o + 8, 8, 3.5, 3):
        px[x, y] = c("grass", 5)
    o = 16 * 6
    for x, y in ellipse_points(o + 8, 10, 6.5, 4.5):
        px[x, y] = c("warm", 4 if x < o + 6 else 3)
    rect(px, o + 7, 3, o + 9, 6, c("leaf", 2))
    outline(img, c("ink", 1))
    save(img, "icons")


def main():
    crop_sheet()
    wet_soil()
    cursor()
    icons()
    print("farm art ok")


if __name__ == "__main__":
    main()
