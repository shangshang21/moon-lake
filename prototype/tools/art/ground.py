"""Bake the ground layer (grass, path, baked contact shadows) at native pixels.

Everything is palette-locked. Shadows of static props are painted INTO the
ground so trees, bench and lanterns sit in the grass rather than on it.
Run: tools/.venv/bin/python tools/art/ground.py
"""
import json
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image

import pal

ROOT = Path(__file__).resolve().parents[2]
L = json.loads((ROOT / "data/layout.json").read_text())
W, H = L["size"]
rng = random.Random(2609)


def value_noise(w, h, cell, seed):
    r = np.random.default_rng(seed)
    gw, gh = w // cell + 2, h // cell + 2
    g = r.random((gh, gw))
    ys, xs = np.mgrid[0:h, 0:w]
    fx, fy = xs / cell, ys / cell
    x0, y0 = fx.astype(int), fy.astype(int)
    tx, ty = fx - x0, fy - y0
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    a, b = g[y0, x0], g[y0, x0 + 1]
    c, d = g[y0 + 1, x0], g[y0 + 1, x0 + 1]
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def main():
    img = np.zeros((H, W, 4), np.uint8)
    # --- grass: one base tone, very soft large patches, then dense blades ---
    n = 0.65 * value_noise(W, H, 64, 1) + 0.35 * value_noise(W, H, 23, 2)
    ys, xs = np.mgrid[0:H, 0:W]
    t = n + (BAYER[ys % 4, xs % 4] - 0.5) * 0.10
    # One clean base tone; only a faint, rare lighter patch. Variety comes
    # from blades and tufts, not from dirty-looking colour blotches.
    tone = np.full((H, W), 3)
    ramp = np.array(pal.GRASS, np.uint8)
    img[:] = ramp[tone]

    def put(x, y, col):
        if 0 <= x < W and 0 <= y < H:
            img[y, x] = col

    # Blade strokes: short 2-3 px strokes, darker ones leaning, lighter ones
    # upright, so every patch of lawn has texture like real painted grass.
    # Blades: short strokes one step darker (the shaded side of a blade)
    # with a lit tip above some of them; sparse enough to read as texture.
    for _ in range(W * H // 16):
        x, y = rng.randrange(W), rng.randrange(2, H)
        base = tone[y, x]
        put(x, y, pal.GRASS[base - 1])
        if rng.random() < 0.35:
            put(x, y - 1, pal.GRASS[min(base + 1, 5)])

    # --- path: noisy-edged dirt strip along the centre line ---
    pts = L["path"]["points"]
    half = L["path"]["width"] / 2
    edge_noise = value_noise(W, H, 6, 3)
    dist = np.full((H, W), 1e9)
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        vx, vy = bx - ax, by - ay
        ll = vx * vx + vy * vy
        k = np.clip(((xs - ax) * vx + (ys - ay) * vy) / ll, 0, 1)
        d = np.hypot(xs - (ax + k * vx), ys - (ay + k * vy))
        dist = np.minimum(dist, d)
    wob = half + (edge_noise - 0.5) * 5
    path = dist < wob
    dirt_n = value_noise(W, H, 9, 4) + (BAYER[ys % 4, xs % 4] - 0.5) * 0.25
    dirt = np.array([pal.DIRT[i] for i in range(4)], np.uint8)
    dtone = np.where(dirt_n < 0.20, 1, 2)
    img[path] = dirt[dtone][path]
    rim = path & (dist > wob - 1.6)
    img[rim] = pal.DIRT[0]                      # darker lip where dirt dips under grass
    # grass blades lapping over the path edge
    for y in range(H):
        for x in range(W):
            if path[y, x] and not path[y - 1 if y else 0, x] and rng.random() < 0.5:
                put(x, y, pal.GRASS[3])
                if rng.random() < 0.5:
                    put(x, y + 1, pal.GRASS[2])
    # pebbles
    for _ in range(90):
        x, y = rng.randrange(W), rng.randrange(H)
        if path[y, x] and dist[y, x] < wob[y, x] - 3:
            put(x, y, pal.STONE[3]); put(x + 1, y, pal.STONE[2]); put(x, y + 1, pal.DIRT[0])

    # --- baked contact shadows (opaque darkest-grass ellipses, dithered rim) ---
    def shadow(cx, cy, rx, ry):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if not (0 <= x < W and 0 <= y < H):
                    continue
                d = ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2
                if d > 1:
                    continue
                if d > 0.62 and (x + y) % 2:
                    continue
                img[y, x] = pal.DIRT[0] if path[y, x] else pal.GRASS[1]

    for kind, x, y, flip in L["trees"]:
        rx = 17 if kind == "oak" else 11
        shadow(x + 3, y - 1, rx, rx * 0.38)
    for x, y in L["bushes"]:
        shadow(x + 2, y - 1, 9, 3.2)
    for x, y in L["rocks"]:
        shadow(x + 1, y, 6, 2.2)
    bx, by = L["bench"]
    shadow(bx + 1, by - 1, 16, 3.5)
    for x, y in L["lanterns"]:
        shadow(x + 2, y, 3, 1.5)

    # --- the dock's landing: a trodden dirt apron wider than the deck, and
    #     footing stones along the bank so the deck bears on something ---
    ddx, ddy, ddw, ddh = L["dock"]
    cx = ddx + ddw / 2
    for y in range(ddy - 16, ddy + 14):
        k = min(max((y - (ddy - 16)) / 14.0, 0.0), 1.0)
        k = k * k * (3 - 2 * k)
        for x in range(ddx - 12, ddx + ddw + 12):
            if not (0 <= x < W and 0 <= y < H):
                continue
            hw = half + (ddw / 2 + 5 - half) * k + (edge_noise[y, x] - 0.5) * 4
            if abs(x + 0.5 - cx) < hw:
                img[y, x] = dirt[dtone][y, x]
                if abs(x + 0.5 - cx) > hw - 1.2:
                    img[y, x] = pal.DIRT[0]
                path[y, x] = True
    # footing stones either side of the deck, where the bank takes its weight
    for sx, sy in ((ddx - 5, ddy + 6), (ddx - 3, ddy + 10), (ddx + ddw + 1, ddy + 7), (ddx + ddw, ddy + 11)):
        for dx, dy, c in ((0, 0, pal.STONE[3]), (1, 0, pal.STONE[3]), (2, 0, pal.STONE[2]),
                          (0, 1, pal.STONE[2]), (1, 1, pal.STONE[2]), (2, 1, pal.STONE[1]), (3, 1, pal.OUTLINE),
                          (0, 2, pal.OUTLINE), (1, 2, pal.OUTLINE), (2, 2, pal.OUTLINE), (-1, 1, pal.OUTLINE)):
            put(sx + dx, sy + dy, c)
    for lx, ly in L["lanterns"]:
        for dx in range(-3, 4):
            put(lx + dx, ly, pal.STONE[2] if abs(dx) < 3 else pal.STONE[1])
            put(lx + dx, ly + 1, pal.STONE[1] if abs(dx) < 3 else pal.OUTLINE)
        put(lx - 3, ly - 1, pal.STONE[3]); put(lx + 3, ly - 1, pal.STONE[2])

    # --- tufts: little bright blade clusters with a dark root pixel ---
    tries = 0
    placed = []
    while len(placed) < 420 and tries < 20000:
        tries += 1
        x, y = rng.randrange(2, W - 2), rng.randrange(2, H - 2)
        if path[y, x] or any((x - px) ** 2 + (y - py) ** 2 < 49 for px, py in placed[-60:]):
            continue
        placed.append((x, y))
        light = pal.GRASS[5] if tone[y, x] >= 3 else pal.GRASS[4]
        shape = rng.choice([[(0, 0), (-1, -1), (1, -1)], [(0, 0), (0, -1), (-1, -1), (2, -1), (1, 0)], [(0, 0), (1, -1), (-1, -2), (-1, -1)]])
        for dx, dy in shape:
            put(x + dx, y + dy, light)
        put(x, y + 1, pal.GRASS[tone[y, x] - 2])
    # flowers: tiny and rare, each with a shadow pixel
    for _ in range(26):
        x, y = rng.randrange(W), rng.randrange(H // 2)
        if path[y, x]:
            continue
        put(x, y, rng.choice(pal.FLOWER)); put(x, y + 1, pal.GRASS[1])

    out = Image.fromarray(img)
    pal.check(out, "ground")
    out.save(ROOT / "assets/ground.png")
    print("ground.png", out.size)


if __name__ == "__main__":
    main()
