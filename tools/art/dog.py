"""小狗：把一张十六个动作的图切成一排 56×44 的格子，再从里面变出摇尾巴、喘气的中间帧。
用法：python3 tools/art/dog.py   （原图 tools/art/sheets/dog.webp）"""
import sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent))
import cut
import numpy as np
from PIL import Image
W, H, FX, FY = 56, 44, 28, 42
OUT = pathlib.Path(__file__).parents[2] / 'village/art/actors/dog.png'


def cell(im, up=0):
    c = Image.new('RGBA', (W, H))
    c.paste(im, (FX - im.width // 2, FY - im.height - up))
    return c


def wag(c, x0=33, y1=20, dx=-2):
    """尾巴那一角整块挪两格：来回换着放，就是在摇"""
    a = np.asarray(c).copy(); y, x = np.where(a[..., 3] > 0); L, T = x.min(), y.min()
    s = np.zeros((H, W), bool); s[T:T + y1, L + x0:] = True; s &= a[..., 3] > 0
    t = np.where(s[..., None], a, 0); a[s] = 0; t = np.roll(t, dx, 1); a[t[..., 3] > 0] = t[t[..., 3] > 0]
    return Image.fromarray(a)


def breathe(c, k=.45):
    """吸一口气：身子中间多出一排，整个鼓起来一格"""
    a = np.asarray(c); y = np.where(a[..., 3].any(1))[0]; m = int(y.min() + (y.max() - y.min()) * k); o = a.copy()
    o[:m] = a[1:m + 1]
    return Image.fromarray(o)


a, m, R = cut.pieces('dog')
f = [cell(cut.piece(a, m, b, 5.09, colors=20, tame=False), up=int(k == 3)) for k, b in enumerate(b for r in R for b in r)]
f += [wag(f[1]), wag(f[6]), breathe(f[9]), breathe(f[12]), breathe(f[8]), wag(f[10], 28, 13), f[13].transpose(0), f[14].transpose(0)]
o = Image.new('RGBA', (W * len(f), H))
for k, c in enumerate(f):
    o.paste(c, (k * W, 0))
o.save(OUT); print(OUT.name, len(f), '格')
