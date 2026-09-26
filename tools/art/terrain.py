"""Bake the Moon Lake height field and a physically simulated flow field.

1. Height: signed distance to the shoreline sketch, times a slope that is
   steep by the dock/bench and gentle at the far beaches; the stream bed is
   carved on top with its own stepped surface (run, cascade, run).
2. Flow: a 2D incompressible fluid (semi-Lagrangian advection + Jacobi
   pressure projection) is run to a steady state with the stream as the
   inflow and the lake's off-screen south edge as the outflow. The time
   average of the last steps is the flow map the water shader advects along.

Output: data/terrain.bin, float32 RGBA per pixel, row-major 640x360:
    R height, G stream surface (-1 = none), B/A flow in px per second.
Run: tools/.venv/bin/python tools/art/terrain.py
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
L = json.loads((ROOT / "data/layout.json").read_text())
W, H = L["size"]
STEEP, GENTLE = 0.05, 0.009
LEVEL = 0.5
STREAM_SURFACE = [0.60, 0.575, 0.46, 0.30]
STREAM_STEP = (0.46, 0.52)
STREAM_HALF = (4.0, 6.5)
STREAM_SPEED = 22.0          # px per second at the inflow


def heights():
    m = Image.new("L", (W, H + 40), 0)
    ImageDraw.Draw(m).polygon([tuple(p) for p in L["lake"]], fill=255)
    mask = np.asarray(m)[:H] > 0
    inside = ndimage.distance_transform_edt(mask)
    outside = ndimage.distance_transform_edt(~mask)
    sdf = np.where(mask, inside - 0.5, 0.5 - outside)
    ys, xs = np.mgrid[0:H, 0:W]
    rng = np.random.default_rng(3)
    noise = ndimage.gaussian_filter(rng.standard_normal((H, W)), 9) * 9
    def smooth(a, b, x):
        t = np.clip((x - a) / (b - a), 0, 1)
        return t * t * (3 - 2 * t)
    gentle = np.clip(smooth(168, 115, xs) + smooth(356, 440, xs) + noise * 0.35, 0, 1)
    slope = STEEP + (GENTLE - STEEP) * gentle
    h = np.clip(LEVEL - sdf * slope + noise * 0.012, -0.5, 1.0)
    return h


def stream_surface_at(t):
    a, b = STREAM_STEP
    s = STREAM_SURFACE
    if t < a:
        return s[0] + (s[1] - s[0]) * t / a
    if t < b:
        return s[1] + (s[2] - s[1]) * (t - a) / (b - a)
    return s[2] + (s[3] - s[2]) * (t - b) / (1 - b)


def carve_stream(h):
    pts = np.array(L["stream"], float)
    seg = np.diff(pts, axis=0)
    lens = np.hypot(seg[:, 0], seg[:, 1])
    cum = np.concatenate([[0], np.cumsum(lens)])
    total = cum[-1]
    ys, xs = np.mgrid[0:H, 0:W]
    P = np.stack([xs + 0.5, ys + 0.5], -1)
    best = np.full((H, W), np.inf)
    best_t = np.zeros((H, W))
    best_dir = np.zeros((H, W, 2))
    for i in range(len(seg)):
        a, d = pts[i], seg[i]
        k = np.clip(((P - a) @ d) / (d @ d), 0, 1)
        closest = a + k[..., None] * d
        dist = np.hypot(*(P - closest).transpose(2, 0, 1))
        upd = dist < best
        best = np.where(upd, dist, best)
        best_t = np.where(upd, (cum[i] + k * lens[i]) / total, best_t)
        best_dir[upd] = d / lens[i]
    half = STREAM_HALF[0] + (STREAM_HALF[1] - STREAM_HALF[0]) * best_t
    near = best < half + 10
    surf = np.vectorize(stream_surface_at)(best_t)
    bed = np.where(best < half, surf - 0.10 * (1 - (best / half) ** 2), surf + (best - half) * STEEP)
    h = np.where(near, np.minimum(h, bed), h)
    stream = np.where(near, surf, -1.0)
    channel = best < half + 1
    return h, stream, channel, best_dir, best_t


def pressure_solver(water):
    """Factorise the Poisson matrix once: Neumann walls, p = 0 past the
    bottom edge (the lake drains off-screen). Returns solve(div) -> p."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.linalg import splu
    idx = -np.ones((H, W), int)
    cells = np.argwhere(water)
    idx[water] = np.arange(len(cells))
    rows, cols, vals = [], [], []
    diag = np.zeros(len(cells))
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        ny, nx = cells[:, 0] + dy, cells[:, 1] + dx
        inside = (ny >= 0) & (ny < H) & (nx >= 0) & (nx < W)
        drain = (ny >= H)                       # open south edge
        nb = np.full(len(cells), -1)
        nb[inside] = idx[ny[inside], nx[inside]]
        link = nb >= 0
        diag += link | drain
        rows.append(np.arange(len(cells))[link]); cols.append(nb[link]); vals.append(-np.ones(link.sum()))
    rows.append(np.arange(len(cells))); cols.append(np.arange(len(cells))); vals.append(diag)
    A = coo_matrix((np.concatenate(vals), (np.concatenate(rows), np.concatenate(cols))), shape=(len(cells),) * 2).tocsc()
    lu = splu(A)
    def solve(div):
        p = np.zeros((H, W))
        p[water] = lu.solve(-div[water])
        return p
    return solve


def simulate(water, inflow, inflow_dir, steps=420, avg_from=260):
    """Stable-fluids solver on the water cells; land is solid, exact projection."""
    solid = ~water
    solve = pressure_solver(water)
    u = np.zeros((H, W)); v = np.zeros((H, W))
    acc_u = np.zeros((H, W)); acc_v = np.zeros((H, W))
    ys, xs = np.mgrid[0:H, 0:W].astype(float)
    count = 0
    for step in range(steps):
        u[inflow] = inflow_dir[inflow, 0]; v[inflow] = inflow_dir[inflow, 1]
        bx, by = xs - u, ys - v
        u = ndimage.map_coordinates(u, [by, bx], order=1, mode="nearest")
        v = ndimage.map_coordinates(v, [by, bx], order=1, mode="nearest")
        u[solid] = 0; v[solid] = 0
        u[inflow] = inflow_dir[inflow, 0]; v[inflow] = inflow_dir[inflow, 1]
        # face-free divergence with walls reflecting (solid neighbours carry 0)
        ue = np.where(np.roll(solid, -1, 1), 0, np.roll(u, -1, 1)); uw = np.where(np.roll(solid, 1, 1), 0, np.roll(u, 1, 1))
        vs = np.where(np.roll(solid, -1, 0), 0, np.roll(v, -1, 0)); vn = np.where(np.roll(solid, 1, 0), 0, np.roll(v, 1, 0))
        vs[-1, :] = v[-1, :]                    # open bottom: fluid keeps leaving
        div = 0.5 * (ue - uw + vs - vn)
        div[solid] = 0
        p = solve(div)
        pe = np.where(np.roll(solid, -1, 1), p, np.roll(p, -1, 1)); pw = np.where(np.roll(solid, 1, 1), p, np.roll(p, 1, 1))
        ps = np.where(np.roll(solid, -1, 0), p, np.roll(p, -1, 0)); pn = np.where(np.roll(solid, 1, 0), p, np.roll(p, 1, 0))
        ps[-1, :] = 0
        u -= 0.5 * (pe - pw); v -= 0.5 * (ps - pn)
        u[solid] = 0; v[solid] = 0
        if step >= avg_from:
            acc_u += u; acc_v += v; count += 1
    return acc_u / count, acc_v / count


def main():
    h = heights()
    h, stream, channel, sdir, st = carve_stream(h)
    water = np.maximum(LEVEL, stream) > h + 0.005
    # inflow: the first few pixels of the channel at the east edge
    inflow = channel & (st < 0.06) & water
    speed_cells = 0.6
    inflow_dir = sdir * speed_cells
    u, v = simulate(water, inflow, inflow_dir)
    # The semi-Lagrangian solver loses speed down a long narrow channel
    # (numerical dissipation). Mass conservation says a channel of steady
    # width keeps its speed, so calibrate the whole field so the channel's
    # median speed matches the inflow; the lake's fan-out scales with it.
    sp_cells = np.hypot(u, v)
    channel_mid = channel & water & (st > 0.1) & (st < 0.9)
    scale = STREAM_SPEED / max(float(np.median(sp_cells[channel_mid])), 1e-6)
    fx, fy = u * scale, v * scale
    cap = STREAM_SPEED * 1.6                     # the forced inflow cells overshoot
    sp = np.hypot(fx, fy)
    k = np.where(sp > cap, cap / np.maximum(sp, 1e-6), 1.0)
    fx, fy = fx * k, fy * k
    fx[~water] = 0; fy[~water] = 0
    out = np.stack([h, stream, fx, fy], -1).astype(np.float32)
    (ROOT / "data/terrain.bin").write_bytes(out.tobytes())
    # debug view: flow speed as brightness, direction as hue-ish channels
    sp = np.hypot(fx, fy)
    vis = np.zeros((H, W, 3), np.uint8)
    vis[..., 0] = np.clip(128 + fx * 6, 0, 255)
    vis[..., 1] = np.clip(128 + fy * 6, 0, 255)
    vis[..., 2] = np.clip(sp * 12, 0, 255)
    vis[~water] = (30, 40, 30)
    Image.fromarray(vis).resize((W * 2, H * 2), Image.NEAREST).save(ROOT / "tools/art/flow_debug.png")
    print("terrain.bin", out.shape, "max flow", float(sp.max()), "mean lake flow", float(sp[water & (stream < LEVEL)].mean()))


if __name__ == "__main__":
    main()
