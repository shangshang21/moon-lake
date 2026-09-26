"""Foam sprites: hand-shaped clumps and streaks, 4 'breathing' frames each,
two tones (white crest, pale-cyan shade). Streaks come in four headings
(E, S, SE, SW) so they can follow the flow without rotating pixel art.
Each shape also has a 'thin' variant for foam that is dissolving.
Sheet: one row per (shape, heading, thin); 4 frames of 12x12 cells.
"""
import json
from pathlib import Path

from PIL import Image

import pal

ROOT = Path(__file__).resolve().parents[2]
CELL = 12
W, P = pal.c(8), pal.c(45)

SHAPES = {
    "clump_s": [
        ["..WW..", ".WWWP.", "..PP.."],
        [".WW...", "WWWWP.", ".PPP.."],
        ["..WWW.", ".WWPP.", "..P..."],
        ["......", ".WWW..", ".PWP..", "..P..."],
    ],
    "clump_m": [
        ["..WWW...", ".WWWWWP.", "WWWPPPP.", ".PP..P.."],
        ["...WW...", ".WWWWW..", "WWWWPPP.", ".PPP.P.."],
        ["..WW.W..", ".WWWWWP.", ".WWPPPP.", "..PP...."],
        ["........", "..WWWW..", ".WWWPPP.", "WPPP.P.."],
    ],
    "streak": [
        ["WWWWPP.P..", ".PPP......"],
        [".WWWWPP.P.", "..PPP....."],
        ["WWW.WPPP..", ".PP......."],
        ["WWWWWP.P..", "PP.PP....."],
    ],
}


def grid(rows):
    return [(x, y, ch) for y, row in enumerate(rows) for x, ch in enumerate(row) if ch != "."]


def heading(pixels, h):
    if h == "E":
        return pixels
    if h == "S":
        return [(y, x, ch) for x, y, ch in pixels]
    if h == "SE":
        return [(x, y + x, ch) for x, y, ch in pixels]
    if h == "SW":
        return [(x, y + (9 - x), ch) for x, y, ch in pixels]


def thin(pixels):
    # dissolving foam: crest goes pale, every third pixel drops out
    return [(x, y, "P") for i, (x, y, ch) in enumerate(pixels) if i % 3 != 1]


def cell_image(pixels):
    img = Image.new("RGBA", (CELL, CELL))
    if not pixels:
        return img
    xs = [p[0] for p in pixels]; ys = [p[1] for p in pixels]
    ox = (CELL - (max(xs) - min(xs) + 1)) // 2 - min(xs)
    oy = (CELL - (max(ys) - min(ys) + 1)) // 2 - min(ys)
    for x, y, ch in pixels:
        if 0 <= x + ox < CELL and 0 <= y + oy < CELL:
            img.putpixel((x + ox, y + oy), W if ch == "W" else P)
    return img


def main():
    rows = []
    for name, frames in SHAPES.items():
        headings = ["E", "S", "SE", "SW"] if name == "streak" else ["E"]
        for h in headings:
            for is_thin in (False, True):
                cells = []
                for f in frames:
                    px = heading(grid(f), h)
                    if is_thin:
                        px = thin(px)
                    cells.append(cell_image(px))
                rows.append((f"{name}_{h}{'_thin' if is_thin else ''}", cells))
    sheet = Image.new("RGBA", (CELL * 4, CELL * len(rows)))
    index = {}
    for r, (key, cells) in enumerate(rows):
        index[key] = r
        for f, cimg in enumerate(cells):
            sheet.alpha_composite(cimg, (f * CELL, r * CELL))
    pal.check(sheet, "foam")
    sheet.save(ROOT / "assets/foam.png")
    manifest_path = ROOT / "data/sprites.json"
    manifest = json.loads(manifest_path.read_text())
    manifest["foam"] = {"file": "res://assets/foam.png", "cell": CELL, "rows": index}
    manifest_path.write_text(json.dumps(manifest, indent=2))
    print("foam sheet", sheet.size, list(index))


if __name__ == "__main__":
    main()
