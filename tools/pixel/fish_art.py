"""钓鱼用的图：浮漂、水波圈、感叹号气泡、三种鱼、收线条、结果卡上的印章。

鱼：0 银鲫（白天常见）、1 溪鳟（傍晚）、2 月光鲤（只在夜里，鳞上带一点月白）。
"""
import math
from pathlib import Path

from PIL import Image

import pal
from pal import c, CLEAR
from pxlib import ellipse_points, outline

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "village/art/fish"


def new(w, h):
    return Image.new("RGBA", (w, h), CLEAR)


def save(img, name):
    pal.save(img, OUT / f"{name}.png", name)


def rect(px, x0, y0, x1, y1, col):
    for y in range(int(y0), int(y1)):
        for x in range(int(x0), int(x1)):
            px[x, y] = col


def bobber():
    """浮漂：8×11，上红下白，顶上一根小天线，手机上一眼能看见。"""
    img = new(8, 11)
    px = img.load()
    rect(px, 3, 0, 5, 3, c("ink", 1))
    for x, y in ellipse_points(4, 6.5, 3.6, 4):
        px[x, y] = c("ribbon", 2 if x < 4 else 1) if y < 6 else c("moon", 1 if x < 4 else 0)
    outline(img, c("ink", 1))
    save(img, "bobber")


def ripple():
    """水波圈：三帧，越来越大越来越淡。"""
    img = new(24 * 3, 10)
    px = img.load()
    for f, (rx, ry, col) in enumerate(((4, 1.6, c("water", 8)), (7, 2.6, c("water", 7)), (10, 3.6, c("water", 6)))):
        for k in range(40):
            a = k / 40 * math.tau
            x = int(round(f * 24 + 12 + math.cos(a) * rx))
            y = int(round(5 + math.sin(a) * ry))
            if f < 2 or k % 3:
                px[x, y] = col
    save(img, "ripple")


def alert():
    """咬钩提示：手账同款的纸面气泡，里面一个粗感叹号，底下一个小尖角。"""
    w, h = 16, 20
    img = new(w, h)
    px = img.load()
    rect(px, 1, 0, w - 1, 15, c("paper", 6))
    rect(px, 1, 13, w - 1, 15, c("paper", 4))
    for k in range(3):
        rect(px, 6 + k, 15 + k, 10 - k, 16 + k, c("paper", 4))
    rect(px, 6, 3, 10, 9, c("ribbon", 1))
    rect(px, 6, 3, 10, 4, c("ribbon", 2))
    rect(px, 6, 10, 10, 12, c("ribbon", 1))
    outline(img, c("ink", 1))
    save(img, "alert")


def fish():
    w, h = 28, 14
    img = new(w * 3, h)
    px = img.load()
    specs = [("stone", 5, "stone", 3, "moon", 0), ("dirt", 5, "dirt", 3, "ribbon", 2), ("water", 7, "water", 5, "moon", 1)]
    for k, (r1, i1, r2, i2, r3, i3) in enumerate(specs):
        o = k * w
        for x, y in ellipse_points(o + 12, 7, 10, 4.6):
            u = (y - 7) / 4.6
            px[x, y] = c(r1, i1) if u < -0.1 else c(r2, i2)
        for t in range(6):                        # 尾巴
            for d in range(-t // 2 - 1, t // 2 + 2):
                px[o + 22 + t, 7 + d] = c(r2, i2)
        for x in range(o + 6, o + 18, 3):          # 鳞线
            px[x, 6] = c(r3, i3)
        px[o + 5, 6] = c("ink", 0)                 # 眼睛
        px[o + 5, 5] = c("moon", 1)
        for x in range(o + 10, o + 15):            # 背鳍
            px[x, 2] = c(r2, i2)
    outline(img, c("ink", 1))
    save(img, "fish")


def moon_glint():
    """收线条上的小月牙光点。"""
    img = new(9, 11)
    px = img.load()
    for x, y in ellipse_points(4.5, 5.5, 4, 5):
        px[x, y] = c("moon", 1)
    for x, y in ellipse_points(6.5, 4.5, 3.4, 4.4):
        if 0 <= x < 9 and 0 <= y < 11 and px[x, y][3]:
            px[x, y] = CLEAR
    outline(img, c("ink", 1))
    save(img, "glint")


def fish_icons():
    """收集册用的小鱼，16×16。"""
    img = new(16 * 3, 16)
    px = img.load()
    specs = [("stone", 5, "stone", 3), ("dirt", 5, "dirt", 3), ("water", 7, "water", 5)]
    for k, (r1, i1, r2, i2) in enumerate(specs):
        o = k * 16
        for x, y in ellipse_points(o + 7, 8, 5.5, 3.2):
            px[x, y] = c(r1, i1) if y < 8 else c(r2, i2)
        for t in range(4):
            for d in range(-t // 2 - 1, t // 2 + 2):
                px[o + 12 + t, 8 + d] = c(r2, i2)
        px[o + 4, 7] = c("ink", 0)
    outline(img, c("ink", 1))
    save(img, "fish_icons")


def reel_bar():
    """收线条：一条纸面横条，中间一段月光色的“好时机”区域由游戏实时画。"""
    w, h = 120, 12
    img = new(w, h)
    px = img.load()
    rect(px, 0, 0, w, h, c("paper", 5))
    rect(px, 0, 0, w, 1, c("paper", 6))
    rect(px, 0, h - 1, w, h, c("paper", 3))
    rect(px, 2, 3, w - 2, h - 3, c("water", 2))
    outline(img, c("ink", 1))
    save(img, "reel_bar")


def main():
    bobber()
    ripple()
    alert()
    fish()
    reel_bar()
    fish_icons()
    moon_glint()
    print("fish art ok")


if __name__ == "__main__":
    main()
