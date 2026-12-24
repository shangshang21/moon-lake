"""湖对岸：渔夫、他的屋子、船和门口的东西。原稿在 tools/art/sheets/f_*.webp（图像模型起稿），这里切开、还原到格子上。
用法：python tools/art/fisher.py [man|hut|things|boat|all]"""
import json, sys
import numpy as np
from pathlib import Path
from PIL import Image
from scipy import ndimage as nd
HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[1]; sys.path.insert(0, str(HERE)); import cut
OUT = ROOT / 'village/art/moon_lake'; SNOW = ROOT / 'village/art/snow/moon_lake'; ACT = ROOT / 'village/art/actors'; LAY = ROOT / 'village/regions/moon_lake/layout.json'
CW, CH, FX, FY = 64, 80, 32, 78


def rich(im, s=1.16, c=1.05):
    """原稿偏灰，往村子的颜色靠一点：饱和和反差各提一档"""
    a = np.asarray(im).astype(float).copy(); f = a[..., :3]; g = f @ np.array([.3, .59, .11]); f = g[..., None] + (f - g[..., None]) * s; f = (f - 110) * c + 110; a[..., :3] = f.clip(0, 255); return Image.fromarray(a.astype(np.uint8))


def ink(im, k=.42):
    """最外一圈描边压深，和两个主角一样醒目"""
    a = np.asarray(im).copy(); al = a[..., 3] > 0; e = al & nd.binary_dilation(np.pad(~al, 1, constant_values=True), np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]]))[1:-1, 1:-1]; a[e, :3] = (a[e, :3] * k).astype(np.uint8); return Image.fromarray(a)


def flat(R): return [b for r in R for b in r]


def head_x(im, h=18): a = np.asarray(im)[:h, :, 3] > 0; x = np.where(a.any(0))[0]; return (x[0] + x[-1] + 1) / 2


def rehead(im, donor, h):
    """走路时脸只用一张，五官不闪"""
    a = np.asarray(im).copy(); dx = round(head_x(im) - head_x(donor)); a[:h] = 0; big = Image.new('RGBA', (im.width + 12, im.height)); big.paste(Image.fromarray(a), (6, 0)); big.alpha_composite(donor.crop((0, 0, donor.width, h)), (max(0, 6 + dx), 0)); return big


def sink(im, row):
    """上半身往下沉一格"""
    o = Image.new('RGBA', im.size); o.paste(im.crop((0, row, im.width, im.height)), (0, row)); o.alpha_composite(im.crop((0, 0, im.width, row - 1)), (0, 1)); return o


def man():
    a, m, R = cut.pieces('f_man', gap=4); g = lambda r, c: ink(rich(cut.piece(a, m, R[r][c], 3.28, colors=30, tame=False), 1.12))
    S = Image.new('RGBA', (CW * 6, CH * 8))
    def put(im, r, c, fx=None):
        t = Image.new('RGBA', S.size); t.paste(im, (c * CW + FX - round(im.width / 2 if fx is None else fx), r * CH + FY - im.height)); S.alpha_composite(t)
    idle = [g(3, 0), g(3, 1), g(3, 2)]; side = g(2, 1); h = 25
    for c in range(4):
        f = rehead(g(0, c), idle[0], h); put(f, 0, c, head_x(f)); k = g(1, c); put(k, 1, c, head_x(k)); q = rehead(g(2, c), side, h); put(q, 2, c, head_x(q) - 1)
    for i, im in enumerate(idle):
        x = head_x(im) - (i == 2); put(im, 3, 2 * i, x); put(sink(im, im.height - 16), 3, 2 * i + 1, x)
    s = g(3, 3); x = head_x(s); put(s, 7, 0, x)
    # 第二帧：头低一格，右手连着线往外拽两格
    b = np.asarray(sink(s, 27)).copy(); H, W = b.shape[:2]; y0, y1, x0 = int(H * .50), int(H * .66), int(W * .62); hand = b[y0:y1, x0:].copy(); b[y0:y1, x0:] = np.roll(hand, -1, 0); put(Image.fromarray(b), 7, 1, x)
    S.save(ACT / 'fisher.png'); print('渔夫', S.size, '身高', idle[0].height); return S


def hut():
    P = 4.98; a, m, R = cut.pieces('f_hut'); big = max(flat(R), key=lambda b: (b[2] - b[0]) * (b[3] - b[1])); im = rich(cut.piece(a, m, big, P, colors=44, tame=False)); im.save(OUT / 'hut.png'); W, H = im.size
    # 窗：四块玻璃（深蓝灰，在右半边中间那个方框里），夜里换成暖黄，桌上一盏灯，中间亮四角暗
    A = np.asarray(im).astype(int); r, g, b = A[..., 0], A[..., 1], A[..., 2]; yy, xx = np.mgrid[0:H, 0:W]; q = (A[..., 3] > 0) & (r < 92) & (b >= r) & (g >= r - 4) & (xx > W * .60) & (xx < W * .84) & (yy > H * .52) & (yy < H * .80); q = nd.binary_opening(q, np.ones((3, 3))); q = nd.binary_closing(q, np.ones((2, 2))); l, k = nd.label(q); sz = nd.sum(q, l, range(1, k + 1)); keep = [i + 1 for i in np.argsort(sz)[::-1][:4]]; q = np.isin(l, keep)
    ys, xs = np.where(q); cx, cy = (xs.min() + xs.max()) / 2, ys.max() - 6; o = np.zeros((H, W, 4), np.uint8)
    for y, x in zip(ys, xs):
        d = np.hypot((x - cx) / 15, (y - cy) / 17); c = np.array([228, 158, 88]) if d < .55 else np.array([208, 120, 58]) if d < .95 else np.array([172, 88, 42]); o[y, x] = [*c, 255]
    for dx, dy in [(-7, 0), (-6, 0), (-7, -1), (-6, -1), (-7, -2), (-6, -2), (-6, -3)]:            # 窗台上一个瓶子的影子
        if q[min(H - 1, ys.max() + dy), int(cx + dx)]: o[ys.max() + dy, int(cx + dx)] = [120, 70, 44, 255]
    Image.fromarray(o).save(OUT / 'hut_glass.png')
    L = json.loads(LAY.read_text()); L['hut'] = {'size': [W, H], 'glass': [int(cx), int((ys.min() + ys.max()) / 2)], 'door': 57, 'pipe': [38, 3], 'pegs': [[83, 98], [92, 98], [101, 98]]}; LAY.write_text(json.dumps(L, ensure_ascii=False, indent=1)); print('屋子', W, H, L['hut'], '玻璃', len(xs))
    f = HERE / 'sheets/w_f_hut.webp'
    if f.exists():
        a, m, R = cut.pieces('w_f_hut'); w = max(flat(R), key=lambda b: (b[2] - b[0]) * (b[3] - b[1])); s = cut.piece(a, m, w, P, colors=44, tame=False); print('冬天', s.size)
        # 和夏天那张按底边和门对齐，尺寸不同就补到一样大
        c = Image.new('RGBA', (W, H)); c.alpha_composite(s.crop((max(0, (s.width - W) // 2), max(0, s.height - H), s.width, s.height)).crop((0, 0, W, H)) if s.height >= H else s.crop((max(0, (s.width - W) // 2), 0, s.width, s.height)).crop((0, 0, W, s.height)), (max(0, (W - s.width) // 2), max(0, H - s.height))); c.save(SNOW / 'hut.png')


def things():
    a, m, R = cut.pieces('f_things', gap=4, least=300); B = flat(R)
    def take(name, x, y, p, **k):
        b = min(B, key=lambda b: abs((b[0] + b[2]) / 2 - x) + abs((b[1] + b[3]) / 2 - y)); im = rich(cut.piece(a, m, b, p, colors=30, tame=False), .94, 1.0); im.save(OUT / f'{name}.png'); print(name, im.size, end='  '); return im
    take('net_rack', 300, 166, 4.3); take('net_rack_bare', 725, 166, 4.3); take('footbridge', 233, 464, 4.4); take('jetty', 672, 464, 4.6)
    take('bucket', 205, 714, 5.); take('crate_rope', 410, 717, 5.); take('stool', 614, 721, 5.2); take('chop_stump', 818, 710, 5.)
    for i, (x, y, p) in enumerate([(205, 895, 5.6), (409, 895, 5.6), (614, 894, 5.6), (818, 895, 5.4)]): take(f'fish_{i + 1}', x, y, p)
    print()


def boat():
    """六格：空船、划桨三帧、钓鱼、收网。每格 144×84，船身中点在 x=72，水线在 y=64"""
    P, BW, BH, WL = 3.28, 144, 84, 64; a, m, R = cut.pieces('f_boat', gap=12); B = sorted(flat(R), key=lambda b: (round((b[3] - 100) / 341), b[0])); S = Image.new('RGBA', (BW * 6, BH)); assert len(B) == 6, B
    for k, b in enumerate(B):
        im = ink(rich(cut.piece(a, m, b, P, colors=36, tame=False), 1.12), .55); top = (90, 431, 772)[k // 2]; x = k * BW + 17; y = 12 + round((b[1] - top) / P); A = np.asarray(im).copy(); w = WL - y
        A[w:, :, :3] = (A[w:, :, :3] * np.array([.62, .78, .95])).astype(np.uint8); A[w:, :, 3] = (A[w:, :, 3] * .6).astype(np.uint8); A[w + 9:, :, 3] = (A[w + 9:, :, 3] * .55).astype(np.uint8)      # 水线以下泡在水里
        t = Image.new('RGBA', S.size); t.paste(Image.fromarray(A), (x, y)); c = Image.new('L', S.size); c.paste(255, (k * BW, 0, k * BW + BW, BH)); S.alpha_composite(Image.composite(t, Image.new('RGBA', S.size), c))
    S.save(OUT / 'boat.png'); f = np.asarray(S.crop((0, 0, BW, BH))).astype(int); q = (f[..., 3] > 0) & (f[..., :3].min(-1) > 128) & (np.ptp(f[..., :3], 2) < 60); q[:, 40:] = False; q[34:] = False; ys, xs = np.where(q); g = np.zeros((BH, BW, 4), np.uint8); cx, cy = (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2
    for y in range(ys.min(), ys.max() + 1):
        for x in range(xs.min(), xs.max() + 1):
            if f[y, x, 3]: d = np.hypot((x - cx) / 3.2, (y - cy) / 5); g[y, x] = [*((255, 232, 160) if d < .5 else (248, 184, 92) if d < .9 else (206, 122, 56)), 255 if q[y, x] or d < .8 else 0]
    Image.fromarray(g).save(OUT / 'boat_glass.png'); print('船', S.size, '灯在', cx - 72, cy - WL)


def caps():
    import snow
    for n, d, k in [('bucket', 3, 1), ('crate_rope', 4, 1), ('stool', 3, 1), ('chop_stump', 4, 1), ('net_rack', 2, 1), ('net_rack_bare', 2, 1)]: snow.cap(n, OUT / f'{n}.png', SNOW / f'{n}.png', d, leaves=k)
    # 木板：中间常走，雪只剩两边和角上
    for n, axis in (('jetty', 0), ('footbridge', 1)):
        a = np.asarray(Image.open(OUT / f'{n}.png').convert('RGBA')).astype(int).copy(); h, w = a.shape[:2]; yy, xx = np.mgrid[0:h, 0:w]; N = snow.lake.noise(33, 8)[:h, :w]; mid = np.abs(xx - w / 2) / (w / 2) if axis else np.abs(yy - h * .46) / (h * .36); k = (a[..., 3] > 0) & (a[..., :3].sum(2) > 190) & (mid + (N - .5) * .8 > .74); a[k, :3] = snow.SNOW[0]; e = k & ~np.vstack([k[1:], k[:1] * False]); a[e, :3] = snow.SNOW[2]; Image.fromarray(a.astype(np.uint8)).save(SNOW / f'{n}.png')


if __name__ == '__main__':
    w = sys.argv[1] if len(sys.argv) > 1 else 'all'
    for k in ('man', 'hut', 'things', 'boat', 'caps'):
        if w in (k, 'all') and k in globals(): globals()[k]()
