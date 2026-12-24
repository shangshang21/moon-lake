"""她头顶冒出来的小气泡：爱心、音符（哼歌）、小花、亮晶晶。手账同款纸面，16×17 一格。"""
from pathlib import Path

from PIL import Image

import pal
from pal import c, CLEAR
from pxlib import outline

ROOT = Path(__file__).resolve().parents[2]

ICONS = {
    "heart": (["ribbon", 2], ["ribbon", 1], [
        ".AA.AA.",
        "AAAAAAA",
        "AAAAABA",
        ".AAAAB.",
        "..ABB..",
        "...B...",
    ]),
    "note": (["ink", 1], ["ink", 1], [
        "...AA..",
        "...A.A.",
        "...A..A",
        "...A...",
        ".AAA...",
        "AAAA...",
        ".AA....",
    ]),
    "flower": (["flower", 1], ["flower", 4], [
        "..A.A..",
        ".AAAAA.",
        "AAABAAA",
        ".AAAAA.",
        "..A.A..",
    ]),
    "sparkle": (["gold", 2], ["gold", 3], [
        "...A...",
        "...A...",
        ".A.B.A.",
        "AABBBAA",
        ".A.B.A.",
        "...A...",
        "...A...",
    ]),
}
ORDER = ["heart", "note", "flower", "sparkle"]
W, H = 16, 17


def main():
    img = Image.new("RGBA", (W * len(ORDER), H), CLEAR)
    px = img.load()
    for k, name in enumerate(ORDER):
        o = k * W
        for y in range(1, 12):                  # 纸面，四角缺一格
            for x in range(1, 15):
                if (x in (1, 14)) and (y in (1, 11)):
                    continue
                px[o + x, y] = c("paper", 6) if y < 10 else c("paper", 4)
        for d in range(3):                      # 小尖角
            for x in range(6 + d, 9 - d + 1):
                if x < 10 - d:
                    px[o + x, 12 + d] = c("paper", 4)
        a, b, rows = ICONS[name]
        oy = 2 + (8 - len(rows)) // 2
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch == "A":
                    px[o + 4 + x, oy + y] = c(*a)
                elif ch == "B":
                    px[o + 4 + x, oy + y] = c(*b)
    outline(img, c("ink", 1))
    pal.save(img, ROOT / "village/art/ui/emotes.png", "emotes")
    print("emotes ok")


if __name__ == "__main__":
    main()
