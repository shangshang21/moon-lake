"""界面素材：右上角的天色钟盘、数字、季节图标、E 键提示、手账的纸页九宫格。

界面也是像素画，和世界共用一套调色板、一种像素大小。
"""
from pathlib import Path

from PIL import Image

import pal
from pal import c, CLEAR
from pxlib import ellipse_points, outline, bayer

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "village/art/ui"

DIGITS = {
    "0": [".##.", "#..#", "#.##", "##.#", "#..#", ".##."],
    "1": [".#..", "##..", ".#..", ".#..", ".#..", "###."],
    "2": [".##.", "#..#", "..#.", ".#..", "#...", "####"],
    "3": ["###.", "...#", ".##.", "...#", "...#", "###."],
    "4": ["#..#", "#..#", "####", "...#", "...#", "...#"],
    "5": ["####", "#...", "###.", "...#", "#..#", ".##."],
    "6": [".##.", "#...", "###.", "#..#", "#..#", ".##."],
    "7": ["####", "...#", "..#.", ".#..", ".#..", ".#.."],
    "8": [".##.", "#..#", ".##.", "#..#", "#..#", ".##."],
    "9": [".##.", "#..#", "#..#", ".###", "...#", ".##."],
    ":": ["....", ".#..", "....", "....", ".#..", "...."],
}


def new(w, h):
    return Image.new("RGBA", (w, h), CLEAR)


def save(img, name):
    pal.save(img, OUT / f"{name}.png", name)


def digits():
    keys = "0123456789:"
    img = new(5 * len(keys), 6)
    px = img.load()
    for k, ch in enumerate(keys):
        for y, row in enumerate(DIGITS[ch]):
            for x, v in enumerate(row):
                if v == "#":
                    px[k * 5 + x, y] = c("paper", 0)
    save(img, "digits")


def dial():
    """天色钟盘的框：木框圆盘，里面留空，天空和日月由游戏里实时画。"""
    s = 34
    img = new(s, s)
    px = img.load()
    cx = cy = s / 2
    for x, y in ellipse_points(cx, cy, 16.5, 16.5):
        if 0 <= x < s and 0 <= y < s:
            d = ((x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2) ** 0.5
            if d > 13.5:
                u, v = (x + 0.5 - cx) / 16, (y + 0.5 - cy) / 16
                lit = -u * 0.6 - v * 0.8
                px[x, y] = c("wood", 5 if lit > 0.45 else (4 if lit > 0.0 else (3 if lit > -0.45 else 2)))
            elif d > 12.5:
                px[x, y] = c("wood", 1)
    outline(img, c("ink", 1))
    # 四颗铜钉
    for x, y in [(16, 1), (16, 31), (1, 16), (31, 16)]:
        px[x, y] = c("gold", 3)
    save(img, "dial_frame")


def tag(w, h, name):
    """小纸签：钟盘旁边写时间和日子。"""
    img = new(w, h)
    px = img.load()
    for y in range(h):
        for x in range(w):
            edge = x in (0, w - 1) or y in (0, h - 1)
            px[x, y] = c("paper", 2) if edge else c("paper", 5)
    for x in range(1, w - 1):
        px[x, 1] = c("paper", 6)
        px[x, h - 2] = c("paper", 4)
    px[0, 0] = px[w - 1, 0] = px[0, h - 1] = px[w - 1, h - 1] = CLEAR
    outline(img, c("ink", 1))
    save(img, name)


def season_icons():
    """春：樱花　夏：太阳　秋：枫叶　冬：雪花。每个 7×7。"""
    icons = {
        "spring": (["..#..", ".#o#.", "#ooo#", ".#o#.", "..#.."], ("flower", 2), ("gold", 2)),
    }
    img = new(7 * 4, 7)
    px = img.load()
    shapes = [
        ([".#.#.", "##.##", "..o..", "##.##", ".#.#."], "flower", 1, "gold", 2),
        (["#.#.#", ".###.", "##o##", ".###.", "#.#.#"], "gold", 2, "warm", 5),
        (["..#..", "#.#.#", "#####", ".###.", "..#.."], "warm", 2, "warm", 3),
        (["#.#.#", ".#.#.", "#.o.#", ".#.#.", "#.#.#"], "water", 7, "moon", 1),
    ]
    for k, (rows, r1, i1, r2, i2) in enumerate(shapes):
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch == "#":
                    px[k * 7 + 1 + x, 1 + y] = c(r1, i1)
                elif ch == "o":
                    px[k * 7 + 1 + x, 1 + y] = c(r2, i2)
    save(img, "seasons")


def key_e():
    """键帽：E 键的小提示，悬在可以互动的东西上方。"""
    w, h = 11, 12
    img = new(w, h)
    px = img.load()
    for y in range(h - 1):
        for x in range(w):
            if (x in (0, w - 1)) and (y in (0, h - 2)):
                continue
            px[x, y] = c("paper", 5)
    for x in range(1, w - 1):
        px[x, h - 2] = c("paper", 3)
        px[x, h - 1] = c("paper", 2)
    for y in range(1, h - 2):
        px[0, y] = c("paper", 4)
        px[w - 1, y] = c("paper", 3)
    E = ["####", "#...", "###.", "#...", "####"]
    for y, row in enumerate(E):
        for x, ch in enumerate(row):
            if ch == "#":
                px[4 + x, 3 + y] = c("ink", 1)
    outline(img, c("ink", 1))
    save(img, "key_e")


def paper_panel():
    """手账纸页九宫格：32×32，四角 10px 不拉伸，中间 12×12 平铺。
    纸面有极淡的纸纹，左上受光一线，右下压暗一线。"""
    s = 32
    img = new(s, s)
    px = img.load()
    import random as _r
    rng = _r.Random(12)
    for y in range(s):
        for x in range(s):
            if (x, y) in [(0, 0), (s - 1, 0), (0, s - 1), (s - 1, s - 1)]:
                continue
            if x == 0 or y == 0 or x == s - 1 or y == s - 1:
                px[x, y] = c("paper", 2)
                continue
            col = c("paper", 6)
            if x == s - 2 or y == s - 2:
                col = c("paper", 4)
            elif x == s - 3 or y == s - 3:
                col = c("paper", 5)
            elif rng.random() < 0.05:
                col = c("paper", 5)            # 纸纹
            px[x, y] = col
    save(img, "paper_panel")


def cloth_panel():
    """手账封皮：深蓝斜纹布，四周一圈奶油色缝线，四个角磨得发白。32×32，中间平铺。"""
    s = 32
    img = new(s, s)
    px = img.load()
    for y in range(s):
        for x in range(s):
            if (x in (0, s - 1)) and (y in (0, s - 1)):
                continue
            if x == 0 or y == 0 or x == s - 1 or y == s - 1:
                px[x, y] = c("ink", 1)
                continue
            col = c("cloth", 1)
            if (x + y) % 4 == 0:
                col = c("cloth", 2)               # 斜纹
            elif (x - y) % 4 == 2:
                col = c("cloth", 0)
            if x == 1 or y == 1:
                col = c("cloth", 2)
            if x == s - 2 or y == s - 2:
                col = c("cloth", 0)
            px[x, y] = col
    # 缝线：离边 4px，两格线一格空
    for k in range(4, s - 4):
        if k % 3 != 2:
            for (x, y) in ((k, 4), (k, s - 5), (4, k), (s - 5, k)):
                px[x, y] = c("cream", 2)
    # 磨白的角
    for (x, y) in [(1, 1), (2, 1), (1, 2), (s - 2, 1), (s - 3, 1), (s - 2, 2), (1, s - 2), (2, s - 2), (1, s - 3),
                   (s - 2, s - 2), (s - 3, s - 2), (s - 2, s - 3)]:
        px[x, y] = c("cloth", 2) if (x + y) % 2 else c("paper", 2)
    save(img, "cloth_panel")


def main():
    digits()
    dial()
    tag(30, 11, "tag_time")
    tag(30, 11, "tag_day")
    season_icons()
    key_e()
    paper_panel()
    cloth_panel()
    journal_assets()
    print("ui ok")


# ------------------------------------------------------------------ 手账
ICONS = {
    # 页签图标 9×9：背包、手账、鱼、锅、便笺
    "bag": ["...###...", "..#...#..", ".#######.", "#ooooooo#", "#ooo#ooo#", "#ooooooo#", "#ooooooo#", ".#######.", "........."],
    "book": [".#######.", ".#ooooo##", ".#o###o##", ".#ooooo##", ".#o###o##", ".#ooooo##", ".#ooooo##", ".########", "..#######"],
    "fish": [".........", "....##...", "..##oo#.#", ".#ooooo##", "#o#oooo#.", ".#ooooo##", "..##oo#.#", "....##...", "........."],
    "pot": [".........", "...###...", "..#ooo#..", "#########", "#ooooooo#", "#ooooooo#", ".#ooooo#.", "..#####..", "........."],
    "note": ["#######..", "#ooooo#..", "#o###o#..", "#ooooo#..", "#o###o#..", "#ooooo##.", "#oooo#o#.", "######...", "........."],
}
TAB_COLORS = [("ribbon", 1), ("gold", 1), ("lily", 2), ("water", 4), ("flower", 0)]


def tab_icons():
    img = new(9 * len(ICONS), 9)
    px = img.load()
    for k, rows in enumerate(ICONS.values()):
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch == "#":
                    px[k * 9 + x, y] = c("paper", 0)
                elif ch == "o":
                    px[k * 9 + x, y] = c("paper", 6)
    save(img, "tab_icons")


def tabs():
    """布页签：从封皮右边伸出来，5 种颜色。每个 20×22，左边 6px 压在封皮下面。"""
    w, h = 20, 22
    img = new(w * len(TAB_COLORS), h)
    px = img.load()
    for k, (ramp, i) in enumerate(TAB_COLORS):
        for y in range(h):
            for x in range(w):
                if x == w - 1 and y in (0, h - 1):
                    continue
                edge = y in (0, h - 1) or x == w - 1
                col = c("ink", 1) if edge else c(ramp, i + 1 if y == 1 else (i if y < h - 2 else max(0, i - 1)))
                if not edge and x == w - 2:
                    col = c(ramp, max(0, i - 1))
                px[k * w + x, y] = col
    save(img, "tabs")


def ribbon():
    w, h = 7, 40
    img = new(w, h)
    px = img.load()
    for y in range(h):
        for x in range(w):
            if y >= h - 4 and abs(x - 3) < (y - (h - 4)) + 1:
                continue                      # 燕尾剪口
            px[x, y] = c("ribbon", 2 if x < 2 else (1 if x < 5 else 0))
    save(img, "ribbon")


def slot():
    """收集格：纸上压出来的浅凹槽。"""
    s = 22
    img = new(s, s)
    px = img.load()
    for y in range(s):
        for x in range(s):
            if (x in (0, s - 1)) and (y in (0, s - 1)):
                continue
            col = c("paper", 4)
            if x == 0 or y == 0:
                col = c("paper", 3)
            elif x == s - 1 or y == s - 1:
                col = c("paper", 6)
            elif x == 1 or y == 1:
                col = c("paper", 3)
            px[x, y] = col
    save(img, "slot")


def stamps():
    """收集册里的小图：睡莲、萤火、月亮石、芦苇。每个 16×16。"""
    img = new(16 * 4, 16)
    px = img.load()
    from pxlib import ellipse_points as ep
    # 睡莲
    for x, y in ep(8, 10, 7, 4):
        px[x, y] = c("lily", 2 if y < 10 else 1)
    for (x, y) in [(6, 6), (8, 5), (10, 6), (7, 7), (9, 7), (8, 7)]:
        px[x, y] = c("flower", 3)
    px[8, 6] = c("flower", 4)
    # 萤火瓶
    o = 16
    for y in range(4, 15):
        for x in range(4, 12):
            edge = x in (4, 11) or y == 14
            px[o + x, y] = c("water", 7) if edge else c("water", 5)
    for x in range(5, 11):
        px[o + x, 3] = c("wood", 3)
        px[o + x, 2] = c("wood", 4)
    for (x, y) in [(7, 8), (9, 11), (6, 12), (9, 6)]:
        px[o + x, y] = c("warm", 6)
    # 月亮石
    o = 32
    for x, y in ep(8, 8, 6, 6):
        px[o + x, y] = c("moon", 1) if (x < 8 and y < 8) else c("stone", 6)
    for x, y in ep(10, 7, 4, 5):
        if px[o + x, y][3]:
            px[o + x, y] = c("stone", 5)
    # 芦苇
    o = 48
    for y in range(3, 15):
        px[o + 7, y] = c("grass", 4)
        px[o + 10, y + (1 if y < 14 else 0)] = c("grass", 3)
    for y in range(3, 8):
        px[o + 7, y] = c("reed", 1)
        px[o + 8, y] = c("reed", 2)
    for x in range(o, o + 64):
        pass
    outline(img, c("paper", 1))
    save(img, "stamps")


def slot_empty():
    """还没收集到的格子：虚线描边，像一个等着被填上的位置。"""
    s = 22
    img = new(s, s)
    px = img.load()
    for k in range(1, s - 1):
        if k % 3 != 0:
            for (x, y) in ((k, 0), (k, s - 1), (0, k), (s - 1, k)):
                px[x, y] = c("paper", 3)
    save(img, "slot_empty")


SILHOUETTES = [
    # 鱼、枫叶、贝壳、羽毛、蘑菇、星星、橡果、蝴蝶（16×16，只有形状）
    ["................", "................", "................", "......####......", "...#########..##", "..############.#", ".##############.", "..############.#", "...#########..##", "......####......", "................", "................", "................", "................", "................", "................"],
    ["................", ".......##.......", "......####......", "..##..####..##..", "..###.####.###..", "...##########...", ".##############.", "..############..", "...##########...", "....########....", "...###.##.###...", ".......##.......", ".......##.......", ".......##.......", "................", "................"],
    ["................", "................", ".......##.......", ".....######.....", "....########....", "...##########...", "..############..", "..############..", "..############..", "...##########...", "....########....", "......####......", ".....######.....", "................", "................", "................"],
    ["................", "...........##...", "..........####..", ".........#####..", "........#####...", ".......#####....", "......#####.....", ".....#####......", "....#####.......", "...#####........", "..####..........", "..##............", ".#..............", "#...............", "................", "................"],
    ["................", "................", ".....######.....", "...##########...", "..############..", ".##############.", ".##############.", "......####......", "......####......", "......####......", ".....######.....", "................", "................", "................", "................", "................"],
    ["................", ".......##.......", ".......##.......", "......####......", "......####......", "################", ".##############.", "...##########...", "....########....", "...####..####...", "..###......###..", "..##........##..", "................", "................", "................", "................"],
    ["................", ".......#........", "......##........", "....########....", "...##########...", "...##########...", "....########....", "....########....", "....########....", ".....######.....", "......####......", ".......##.......", "................", "................", "................", "................"],
    ["................", "................", ".####......####.", "######....######", "#######..#######", ".######..######.", "..#####..#####..", "...####..####...", "..#####..#####..", ".######..######.", ".#####....#####.", "..###......###..", "................", "................", "................", "................"],
]


def silhouettes():
    img = new(16 * len(SILHOUETTES), 16)
    px = img.load()
    for k, rows in enumerate(SILHOUETTES):
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch == "#":
                    px[k * 16 + x, y] = c("paper", 4)
    save(img, "silhouettes")


def journal_assets():
    tab_icons()
    tabs()
    ribbon()
    slot()
    slot_empty()
    silhouettes()
    stamps()


if __name__ == "__main__":
    main()
