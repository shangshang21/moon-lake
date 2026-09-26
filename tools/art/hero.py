"""The hero at native pixels: 16x24 chibi, 4 directions x 4 walk frames + a
seated pose. Built from shapes (head, hair, jacket, legs) with top-left light
so every frame shares the same construction and palette.
Sheet layout: rows = down, up, left (right = mirrored left), seated; 4 columns.
"""
import json
from pathlib import Path

from PIL import Image

import pal
from trees import outline

ROOT = Path(__file__).resolve().parents[2]
FW, FH = 16, 24
O = pal.OUTLINE
HAIR = [pal.c(17), pal.c(18), pal.c(19)]
SKIN = [pal.c(21), pal.c(22)]
JACKET = [pal.c(38), pal.c(37), pal.c(36)]  # a shade deeper than the grass so he never vanishes in it
SHIRT = pal.c(9)
PANTS = [pal.c(13), pal.c(12)]
BOOT = [pal.c(17), pal.c(18)]
EYE = pal.c(16)
BLUSH = pal.c(58)


def frame(direction, step, seated=False):
    img = Image.new("RGBA", (FW, FH))
    px = img.load()

    def put(x, y, c):
        if 0 <= x < FW and 0 <= y < FH:
            px[x, y] = c

    bob = 1 if step in (1, 3) and not seated else 0
    top = 1 + bob + (3 if seated else 0)
    cx = 8
    # --- legs and boots ---
    if seated:
        for x in range(4, 12):
            put(x, 19, PANTS[1]); put(x, 20, PANTS[1] if x % 7 else PANTS[0])
        for x0 in (4, 9):
            put(x0, 21, PANTS[0]); put(x0 + 1, 21, PANTS[0]); put(x0 + 2, 21, PANTS[0])
            for x in range(x0, x0 + 3):
                put(x, 22, BOOT[1]); put(x, 23, BOOT[0])
    elif direction in ("down", "up"):
        lift_l = {1: -1, 3: 1}.get(step, 0)
        lift_r = -lift_l
        for x0, lift in ((5, lift_l), (9, lift_r)):
            for y in range(18 + bob, 22 + min(lift, 0)):
                put(x0, y, PANTS[0]); put(x0 + 1, y, PANTS[1])
            put(x0, 22 + min(lift, 0), BOOT[1]); put(x0 + 1, 22 + min(lift, 0), BOOT[1])
            put(x0, 23 + min(lift, 0), BOOT[0]); put(x0 + 1, 23 + min(lift, 0), BOOT[0])
    else:  # side view, facing left
        stride = {0: 0, 1: 2, 2: 0, 3: -2}[step]
        for leg, off in ((0, stride), (1, -stride)):
            x0 = 7 + off // 2
            shade = PANTS[1] if leg == 0 else PANTS[0]
            for y in range(18 + bob, 22):
                put(x0 + (off > 0 and y > 20) * -1 + (off < 0 and y > 20), y, shade)
                put(x0 + 1 + (off > 0 and y > 20) * -1 + (off < 0 and y > 20), y, shade)
            bx = x0 + (-1 if off > 0 else 1 if off < 0 else 0)
            for x in range(bx - 1, bx + 2):
                put(x, 22, BOOT[1]); put(x, 23, BOOT[0])
    # --- torso ---
    body_top, body_bot = 12 + top - 1, 18 + bob
    half = 4 if direction != "left" else 3
    for y in range(body_top, body_bot + (1 if seated else 0)):
        for x in range(cx - half, cx + half):
            t = (x - (cx - half)) / (2 * half)
            put(x, y, JACKET[2] if t < 0.3 else JACKET[1] if t < 0.75 else JACKET[0])
    if direction == "down" or seated:
        for y in range(body_top, body_top + 4):
            put(cx - 1, y, SHIRT); put(cx, y, SHIRT)
        put(cx - 1, body_top + 4, JACKET[0]); put(cx, body_top + 4, JACKET[0])
    # arms
    swing = {1: 1, 3: -1}.get(step, 0) if not seated else 0
    if direction in ("down", "up"):
        for side, s in ((cx - half - 1, swing), (cx + half, -swing)):
            for y in range(body_top + 1, body_top + 5 + s):
                put(side, y, JACKET[1] if side < cx else JACKET[0])
            put(side, body_top + 5 + s, SKIN[1] if seated is False else SKIN[1])
    else:
        ax = cx - 1 + swing
        for y in range(body_top + 1, body_top + 5):
            put(ax, y, JACKET[0])
        put(ax, body_top + 5, SKIN[0])
    if seated:
        for x in (4, 5, 10, 11):
            put(x, 18, SKIN[1])                # hands resting on the knees
    # --- head ---
    hx, hy, r = cx - 0.5, top + 5.5, 5.8
    for y in range(top, top + 12):
        for x in range(1, 15):
            if ((x + 0.5 - (hx + 0.5)) / 1.05) ** 2 + (y + 0.5 - hy) ** 2 <= r * r:
                put(x, y, SKIN[1])
    # hair cap
    for y in range(top, top + 12):
        for x in range(1, 15):
            if px[x, y][3] == 0:
                continue
            dy = y - top
            if direction == "up":
                hair = dy < 11
            elif direction == "down":
                hair = dy < 4 or (dy < 7 and (x < 4 or x > 11)) or (dy == 4 and x in (5, 6, 9, 10))
            else:
                hair = dy < 4 or (x > 9 and dy < 9) or (dy < 6 and x > 7)
            if hair:
                shade = HAIR[2] if (x < 7 and dy < 3) else HAIR[1] if dy < 6 else HAIR[0]
                put(x, y, shade)
    # face
    if direction == "down" or seated:
        ey = top + 7
        put(5, ey, EYE); put(5, ey - 1, EYE); put(10, ey, EYE); put(10, ey - 1, EYE)
        put(4, ey + 1, BLUSH); put(11, ey + 1, BLUSH)
        put(7, ey + 2, SKIN[0]); put(8, ey + 2, SKIN[0])
        for x in range(3, 13):
            if px[x, top + 10][3]:
                put(x, top + 10, SKIN[0])        # chin shadow
    elif direction == "left":
        ey = top + 7
        put(4, ey, EYE); put(4, ey - 1, EYE); put(3, ey + 1, BLUSH)
        put(2, ey + 1, SKIN[1])
    # ahoge: a single hair tuft on top
    put(8, top - 1, HAIR[1]); put(9, top - 2, HAIR[1])
    outline(img, O, O)
    if direction == "right":
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    return img


def main():
    sheet = Image.new("RGBA", (FW * 4, FH * 4))
    for row, d in enumerate(("down", "up", "left")):
        for step in range(4):
            sheet.alpha_composite(frame(d, step), (step * FW, row * FH))
    sheet.alpha_composite(frame("down", 0, seated=True), (0, 3 * FH))
    pal.check(sheet, "hero")
    sheet.save(ROOT / "assets/hero.png")
    manifest_path = ROOT / "data/sprites.json"
    manifest = json.loads(manifest_path.read_text())
    manifest["hero"] = {"file": "res://assets/hero.png", "frame": [FW, FH], "anchor": [8, 23],
                        "rows": {"down": 0, "up": 1, "left": 2, "seated": 3}}
    manifest_path.write_text(json.dumps(manifest, indent=2))
    print("hero sheet", sheet.size)


if __name__ == "__main__":
    main()
