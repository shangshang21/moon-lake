"""Hand-rules tree sprites at native pixels: a round oak and a pine.

Oak canopy = a union of leaf clusters, each lit like a small sphere from the
top-left, quantised to the foliage ramp, with a darker seam where a cluster
tucks under its neighbour and a few bright leaf marks on the sunlit side.
Anchor = bottom centre of the trunk (written to data/sprites.json).
"""
import json
import math
import random
from pathlib import Path

from PIL import Image

import pal

ROOT = Path(__file__).resolve().parents[2]
LIGHT = (-0.55, -0.70, 0.45)
LEAF = [pal.c(38), pal.c(37), pal.c(36), pal.c(35), pal.c(34)]


def norm(v):
    l = math.sqrt(sum(a * a for a in v))
    return tuple(a / l for a in v)


LIGHT = norm(LIGHT)


def shade_sphere(dx, dy, r):
    nx, ny = dx / r, dy / r
    nz = math.sqrt(max(0.0, 1 - nx * nx - ny * ny))
    return nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]


def outline(img, dark, soft):
    w, h = img.size
    px = img.load()
    src = img.copy().load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3]:
                continue
            nb = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
            hits = [(nx, ny) for nx, ny in nb if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3]]
            if hits:
                # edges facing away from the light get the dark outline
                below_or_right = any(ny < y or nx < x for nx, ny in hits)
                px[x, y] = dark if below_or_right else soft


def oak(seed=7):
    rng = random.Random(seed)
    w, h = 48, 54
    img = Image.new("RGBA", (w, h))
    px = img.load()
    cx, top = 24, 3
    clusters = [(24, 13, 11), (14, 17, 9), (34, 17, 9), (10, 26, 8), (38, 26, 8),
                (19, 27, 10), (30, 28, 10), (24, 33, 9), (15, 34, 7), (33, 35, 7), (24, 20, 10)]
    # trunk first (the canopy overlaps its top)
    for y in range(34, h - 1):
        spread = 0 if y < h - 5 else (y - (h - 5))
        for x in range(cx - 4 - spread, cx + 4 + spread):
            t = (x - (cx - 4 - spread)) / (8 + 2 * spread)
            col = pal.BARK[3] if t < 0.3 else (pal.BARK[2] if t < 0.75 else pal.BARK[1])
            if rng.random() < 0.18 and 0.2 < t < 0.8:
                col = pal.BARK[1]
            px[x, y] = col
    for x in range(cx - 3, cx + 3):          # canopy shadow falling on the trunk
        px[x, 34] = pal.BARK[0]; px[x, 35] = pal.BARK[1]
    # canopy: nearest-front cluster owns each pixel (lower clusters are in front)
    owner = {}
    for i, (ccx, ccy, r) in enumerate(clusters):
        for y in range(ccy - r, ccy + r + 1):
            for x in range(ccx - r, ccx + r + 1):
                if (x - ccx) ** 2 + (y - ccy) ** 2 <= r * r and 0 <= x < w and 0 <= y < h:
                    if (x, y) not in owner or clusters[owner[(x, y)]][1] < ccy:
                        owner[(x, y)] = i
    for (x, y), i in owner.items():
        ccx, ccy, r = clusters[i]
        s = shade_sphere(x - ccx, y - ccy, r) + (rng.random() - 0.5) * 0.18
        tone = 0 if s < -0.05 else 1 if s < 0.28 else 2 if s < 0.60 else 3
        # seam: pixel just above a pixel owned by a cluster in front of it
        below = owner.get((x, y + 1))
        if below is not None and below != i and clusters[below][1] > ccy:
            tone = max(tone - 1, 0)
        px[x, y] = LEAF[tone]
    # bright leaf marks on the lit side
    for _ in range(38):
        x, y = rng.randrange(w), rng.randrange(h)
        if (x, y) in owner and px[x, y] in (LEAF[2], LEAF[3]):
            i = owner[(x, y)]
            if shade_sphere(x - clusters[i][0], y - clusters[i][1], clusters[i][2]) > 0.45:
                px[x, y] = LEAF[4]
                if (x + 1, y) in owner:
                    px[x + 1, y] = LEAF[3]
    outline(img, pal.OUTLINE, LEAF[0])
    return img, (cx, h - 1)


def pine(seed=11):
    rng = random.Random(seed)
    w, h = 34, 58
    img = Image.new("RGBA", (w, h))
    px = img.load()
    cx = 17
    for y in range(46, h - 1):
        for x in range(cx - 2, cx + 2):
            px[x, y] = pal.BARK[3] if x < cx - 1 else (pal.BARK[2] if x < cx + 1 else pal.BARK[1])
    px[cx - 3, h - 2] = pal.BARK[2]; px[cx + 2, h - 2] = pal.BARK[1]
    tiers = [(2, 16, 7), (10, 27, 10), (19, 38, 13), (28, 48, 16)]   # top, bottom, half width
    for top, bottom, half in tiers:
        for y in range(top, bottom + 1):
            t = (y - top) / (bottom - top)
            hw = max(1, int(half * t))
            zig = 1 if (y == bottom and True) else 0
            for x in range(cx - hw, cx + hw + 1):
                if y == bottom and (x - cx) % 3 == 0:
                    continue                    # jagged needle hem
                rel = (x - cx) / max(hw, 1)
                s = -rel * 0.8 + (1 - t) * 0.4 + (rng.random() - 0.5) * 0.25
                tone = 0 if s < -0.45 else 1 if s < 0.0 else 2 if s < 0.45 else 3
                if y >= bottom - 1:
                    tone = max(tone - 1, 0)     # the tier's underside sits in shade
                px[x, y] = LEAF[tone]
    for _ in range(18):
        x, y = rng.randrange(w), rng.randrange(h - 12)
        if px[x, y] == LEAF[3]:
            px[x, y] = LEAF[4]
    outline(img, pal.OUTLINE, LEAF[0])
    return img, (cx, h - 1)


def main():
    manifest_path = ROOT / "data/sprites.json"
    manifest = json.loads(manifest_path.read_text()) if manifest_path.exists() else {}
    for name, (img, anchor) in {"tree_oak": oak(), "tree_pine": pine()}.items():
        pal.check(img, name)
        img.save(ROOT / f"assets/{name}.png")
        manifest[name] = {"file": f"res://assets/{name}.png", "size": list(img.size), "anchor": list(anchor)}
        print(name, img.size, anchor)
    manifest_path.write_text(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
