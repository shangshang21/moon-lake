"""Native-pixel props: dock, bench, lantern, rock, bush, reeds, lily pads,
cascade stones. Palette-locked; light from the top-left; anchors = foot.
Run: tools/.venv/bin/python tools/art/props.py
"""
import json
import math
import random
from pathlib import Path

from PIL import Image

import pal
from trees import outline, shade_sphere, LEAF

ROOT = Path(__file__).resolve().parents[2]
L = json.loads((ROOT / "data/layout.json").read_text())
O = pal.OUTLINE
Wd = pal.WOOD            # 0 dark .. 4 light


def new(w, h):
    img = Image.new("RGBA", (w, h))
    return img, img.load()


def rect(px, x0, y0, x1, y1, col):
    for y in range(y0, y1):
        for x in range(x0, x1):
            px[x, y] = col


def dock():
    """Deck seen from above with its front face; it touches the water with a
    cast shadow, pile ripples and weathered, uneven plank ends."""
    rng = random.Random(4)
    dx, dy, w, h = L["dock"]
    edge = Wd[0]                                     # dark wood, not near-black
    img, px = new(w + 4, h + 8)
    for top in range(0, h, 5):
        tone = rng.choice((1, 2, 2))
        ragged_l = 1 if rng.random() < 0.3 else 0   # plank ends are not ruler-straight
        ragged_r = 1 if rng.random() < 0.3 else 0
        for y in range(top, min(top + 5, h)):
            for x in range(ragged_l, w - ragged_r):
                c = Wd[tone]
                if y == top + 4:
                    c = Wd[0]
                elif y == top:
                    c = Wd[tone + 1]
                if x == ragged_l or x == w - 1 - ragged_r:
                    c = edge
                px[x, y] = c
        px[3, top + 2] = Wd[0]; px[w - 4, top + 2] = Wd[0]
        for _ in range(2):                           # weathering scuffs
            k = rng.randrange(4, w - 4)
            if rng.random() < 0.5:
                px[k, top + rng.randrange(1, 4)] = Wd[tone - 1] if tone > 0 else Wd[0]
    for py in range(18, h - 4, 34):
        for x0 in (0, w - 4):
            rect(px, x0, py, x0 + 4, py + 4, Wd[0])
            rect(px, x0 + 1, py, x0 + 3, py + 1, Wd[2])
    for y in range(h, h + 3):                        # front face
        for x in range(w):
            px[x, y] = edge if (x in (0, w - 1) or y == h + 2) else (Wd[1] if y == h else Wd[0])
    foam = pal.c(45)
    for y in range(h + 3, h + 7):                    # piles and the ripples round them
        for x0 in (1, w - 5):
            rect(px, x0, y, x0 + 3, y + 1, Wd[0])
        if y == h + 5:
            for x0 in (0, w - 6):
                px[x0, y] = foam; px[x0 + 4, y] = foam
    # Sill beam where the deck rests on the bank: a heavy dark timber that
    # visibly bears on the ground instead of the planks just starting.
    for y in range(0, 3):
        for x in range(-0 + 0, w):
            px[x, y] = edge if y == 2 or x in (0, w - 1) else (Wd[1] if y == 0 else Wd[0])
    return img, (0, 0)


def bench():
    img, px = new(30, 20)
    for x0 in (3, 25):                              # back posts
        rect(px, x0, 0, x0 + 3, 12, Wd[1])
        px[x0, 0] = Wd[2]; px[x0 + 1, 0] = Wd[3]
    for y0 in (2, 6):                               # back slats
        rect(px, 1, y0, 29, y0 + 3, Wd[2])
        rect(px, 1, y0, 29, y0 + 1, Wd[3])
        rect(px, 1, y0 + 2, 29, y0 + 3, Wd[1])
    rect(px, 0, 11, 30, 14, Wd[3])                  # seat, seen a little from above
    rect(px, 0, 11, 30, 12, Wd[4])
    rect(px, 0, 14, 30, 16, Wd[1])                  # seat front edge
    for x0 in (2, 25):
        rect(px, x0, 16, x0 + 3, 20, Wd[0])         # legs
        px[x0, 16] = Wd[1]
    outline(img, O, Wd[0])
    return img, (15, 19)


def lantern():
    img, px = new(9, 24)
    rect(px, 3, 9, 6, 23, Wd[1])                    # post
    rect(px, 3, 9, 4, 23, Wd[2])
    rect(px, 2, 22, 7, 24, Wd[0])                   # foot
    rect(px, 1, 1, 8, 2, pal.STONE[1])              # roof
    rect(px, 2, 0, 7, 1, pal.STONE[2])
    rect(px, 2, 2, 7, 8, pal.STONE[0])              # cage
    rect(px, 3, 3, 6, 7, pal.STONE[2])              # glass, unlit (the game overlays the flame)
    px[3, 3] = pal.STONE[4]
    rect(px, 2, 8, 7, 9, pal.STONE[1])
    outline(img, O, pal.STONE[0])
    return img, (4, 23)


def rock(seed=1, w=13, h=9):
    rng = random.Random(seed)
    img, px = new(w, h)
    cx, cy, rx, ry = w / 2, h / 2 + 0.5, w / 2 - 0.6, h / 2 - 0.4
    for y in range(h):
        for x in range(w):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            if dx * dx + dy * dy > 1:
                continue
            s = shade_sphere(dx, dy, 1.0) + (rng.random() - 0.5) * 0.15
            px[x, y] = pal.STONE[1 if s < 0.1 else 2 if s < 0.45 else 3 if s < 0.75 else 4]
    for x in range(w):                               # moss on the crown
        for y in range(h):
            if px[x, y][3] and y < 3 and rng.random() < 0.5:
                px[x, y] = LEAF[2] if rng.random() < 0.6 else LEAF[3]
                break
    outline(img, O, pal.STONE[0])
    return img, (w // 2 + 1, h)


def bush(seed=3):
    rng = random.Random(seed)
    w, h = 26, 18
    img, px = new(w, h)
    clusters = [(8, 9, 6), (17, 8, 6), (12, 6, 6), (5, 12, 4), (21, 12, 4), (13, 12, 6)]
    owner = {}
    for i, (cx, cy, r) in enumerate(clusters):
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                if 0 <= x < w and 0 <= y < h - 1 and (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                    if (x, y) not in owner or clusters[owner[(x, y)]][1] < cy:
                        owner[(x, y)] = i
    for (x, y), i in owner.items():
        cx, cy, r = clusters[i]
        s = shade_sphere(x - cx, y - cy, r) + (rng.random() - 0.5) * 0.2
        px[x, y] = LEAF[0 if s < -0.05 else 1 if s < 0.3 else 2 if s < 0.62 else 3]
    for _ in range(5):
        x, y = rng.randrange(3, w - 3), rng.randrange(3, h - 6)
        if (x, y) in owner:
            px[x, y] = pal.FLOWER[0]; px[x + 1, y] = pal.FLOWER[4]
    outline(img, O, LEAF[0])
    return img, (w // 2, h - 1)


def reeds(seed):
    rng = random.Random(seed)
    w, h = 13, 20
    img, px = new(w, h)
    blades = [pal.c(37), pal.c(36), pal.c(35), pal.c(34)]
    for _ in range(rng.randint(6, 8)):
        x0, tall, lean = rng.randint(4, 8), rng.randint(8, 17), rng.uniform(-3, 3)
        for s in range(tall):
            t = s / (tall - 1)
            x = min(max(int(round(x0 + lean * t * t)), 1), w - 2)
            px[x, h - 1 - s] = blades[min(3, int(t * 3.6))]
    for _ in range(rng.randint(1, 2)):
        x0, tall = rng.randint(5, 7), rng.randint(14, 19)
        for s in range(tall - 4):
            px[x0, h - 1 - s] = blades[1]
        top = h - tall
        rect(px, x0, top + 1, x0 + 2, top + 5, pal.WOOD[1])
        px[x0, top + 1] = pal.WOOD[2]
        px[x0, top] = blades[2]
    return img, (w // 2, h - 1)


def lily(flower):
    img, px = new(9, 5)
    for y in range(5):
        for x in range(9):
            d = ((x - 4) / 4.5) ** 2 + ((y - 2) / 2.6) ** 2
            if d > 1 or (x >= 4 and y <= 1 and x - 4 >= (1 - y) * 2):
                continue
            px[x, y] = LEAF[0] if d > 0.6 else LEAF[2]
    px[2, 1] = LEAF[3]; px[3, 1] = LEAF[3]
    if flower:
        px[3, 2] = pal.FLOWER[4]; px[4, 2] = pal.FLOWER[2]; px[3, 1] = pal.FLOWER[0]
    return img, (4, 4)


def main():
    manifest_path = ROOT / "data/sprites.json"
    manifest = json.loads(manifest_path.read_text()) if manifest_path.exists() else {}
    sprites = {"dock": dock(), "bench": bench(), "lantern": lantern(), "rock": rock(1), "rock_small": rock(5, 9, 7),
               "bush": bush(), "lily": lily(False), "lily_flower": lily(True)}
    for i in range(4):
        sprites[f"reeds_{i}"] = reeds(40 + i)
    for name, (img, anchor) in sprites.items():
        pal.check(img, name)
        img.save(ROOT / f"assets/{name}.png")
        manifest[name] = {"file": f"res://assets/{name}.png", "size": list(img.size), "anchor": list(anchor)}
    manifest_path.write_text(json.dumps(manifest, indent=2))
    print("props:", ", ".join(sprites))


if __name__ == "__main__":
    main()
