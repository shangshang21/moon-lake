"""Endesga 64 palette (Endesga) and the named ramps every sprite uses.

Rule of the house: every pixel of every asset is one of these 64 colours.
`check()` enforces it so no stray anti-aliased colour sneaks in.
Light always comes from the top-left.
"""
from pathlib import Path
import numpy as np

HEX = [l.strip() for l in (Path(__file__).resolve().parents[2] / "art/endesga-64.hex").read_text().split() if l.strip()]
RGB = [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in HEX]


def c(i):
    return RGB[i] + (255,)


OUTLINE = c(16)                                   # near-black plum, never pure black
GRASS = [c(38), c(37), c(36), c(35), c(34), c(33)]  # deepest shadow .. highlight
WOOD = [c(17), c(18), c(19), c(20), c(21)]          # dark .. light
BARK = [c(16), c(17), c(18), c(19)]
STONE = [c(14), c(12), c(11), c(10), c(9)]
DIRT = [c(19), c(20), c(21), c(22)]
WATER = [c(39), c(40), c(41), c(42), c(43), c(45)]
FLOWER = [c(8), c(32), c(58), c(47), c(46)]
WARM = [c(29), c(30), c(31), c(32), c(8)]


def check(img, name):
    arr = np.asarray(img.convert("RGBA"))
    opaque = arr[..., 3] > 0
    if (arr[..., 3][opaque] != 255).any():
        raise SystemExit(f"{name}: semi-transparent pixels")
    allowed = {tuple(p) for p in RGB}
    bad = {tuple(p) for p in arr[opaque][:, :3]} - allowed
    if bad:
        raise SystemExit(f"{name}: {len(bad)} colours outside the palette, e.g. {list(bad)[:3]}")
