"""像素画小工具：噪声、Bayer 抖动、色阶明暗偏移、描边。只依赖 Pillow。"""
import math
import random

from pal import RAMPS, rgb

BAYER4 = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

# 颜色 -> (色阶名, 序号)，用来做"同色阶变暗/变亮"
_LOOKUP = {}
for _name, _ramp in RAMPS.items():
    for _i, _h in enumerate(_ramp):
        _LOOKUP.setdefault(rgb(_h), (_name, _i))


def bayer(x, y):
    return (BAYER4[(x % 4) + (y % 4) * 4] + 0.5) / 16.0


def shift(color, steps):
    """把一个色板颜色沿它自己的色阶挪 steps 格（负数变暗）。"""
    if color[3] == 0:
        return color
    name, i = _LOOKUP[color[:3]]
    ramp = RAMPS[name]
    j = max(0, min(len(ramp) - 1, i + steps))
    return rgb(ramp[j]) + (255,)


class Noise:
    """可复现的值噪声，双线性插值，多八度叠加。"""

    def __init__(self, seed, cell):
        self.rng = random.Random(seed)
        self.cell = cell
        self.grid = {}

    def _v(self, gx, gy):
        key = (gx, gy)
        if key not in self.grid:
            self.grid[key] = self.rng.random()
        return self.grid[key]

    def at(self, x, y):
        fx, fy = x / self.cell, y / self.cell
        gx, gy = math.floor(fx), math.floor(fy)
        tx, ty = fx - gx, fy - gy
        tx = tx * tx * (3 - 2 * tx)
        ty = ty * ty * (3 - 2 * ty)
        a = self._v(gx, gy) + (self._v(gx + 1, gy) - self._v(gx, gy)) * tx
        b = self._v(gx, gy + 1) + (self._v(gx + 1, gy + 1) - self._v(gx, gy + 1)) * tx
        return a + (b - a) * ty


def fbm(noises, x, y, weights):
    total = sum(weights)
    return sum(n.at(x, y) * w for n, w in zip(noises, weights)) / total


def outline(img, color, diagonal=False):
    """给不透明区域外面描 1px 边（不覆盖已有像素）。"""
    w, h = img.size
    px = img.load()
    src = [[px[x, y][3] > 0 for x in range(w)] for y in range(h)]
    dirs = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    if diagonal:
        dirs += [(1, 1), (-1, 1), (1, -1), (-1, -1)]
    for y in range(h):
        for x in range(w):
            if src[y][x]:
                continue
            for dx, dy in dirs:
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[ny][nx]:
                    px[x, y] = color
                    break


def ellipse_points(cx, cy, rx, ry):
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
                yield x, y


def chaikin(points, rounds=3, closed=True):
    pts = list(points)
    for _ in range(rounds):
        out = []
        n = len(pts)
        rng = range(n) if closed else range(n - 1)
        for i in rng:
            (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % n]
            out.append((x0 * 0.75 + x1 * 0.25, y0 * 0.75 + y1 * 0.25))
            out.append((x0 * 0.25 + x1 * 0.75, y0 * 0.25 + y1 * 0.75))
        if not closed:
            out = [pts[0]] + out + [pts[-1]]
        pts = out
    return pts
