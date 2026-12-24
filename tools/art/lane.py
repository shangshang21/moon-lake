"""村口：小馆子、老板娘、猫、桌椅，和门前那条路。原稿在 tools/art/sheets/e_*.webp。
用法：python tools/art/lane.py [shop|cook|cat|things|caps|ground|all]"""
import json, math, random, sys
import numpy as np
from pathlib import Path
from PIL import Image
from scipy import ndimage as nd
HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[1]; sys.path.insert(0, str(HERE)); import cut, lake
from fisher import rich, ink, flat, head_x, rehead, sink, CW, CH, FX, FY
OUT = ROOT / 'village/art/lane'; SNOW = ROOT / 'village/art/snow/lane'; ACT = ROOT / 'village/art/actors'; LAY = ROOT / 'village/regions/lane/layout.json'
for d in (OUT, SNOW, LAY.parent): d.mkdir(parents=True, exist_ok=True)
W, H = 1280, 720
# 路：北边从小院下来，和东西向的大路汇在馆子门口。大路往东通到湖边，往西出村
ROAD = [(-30, 536), (120, 532), (290, 506), (460, 494), (660, 512), (880, 510), (1080, 520), (1190, 508), (1310, 486)]
LANE = [(300, -10), (306, 110), (296, 230), (326, 350), (372, 440), (420, 498)]
PATHS = [LANE]; TRACKS = [[(x, y - 11) for x, y in ROAD], [(x, y + 11) for x, y in ROAD], [(596, 396), (604, 440), (640, 470)], [(700, 408), (704, 470)]]      # 下雪以后先踩出来的几道
SHOP = (660, 384); YARD = (556, 1024, 392, 512)               # 门前那块踩硬了的空地


def seg_dist(pts, k=1.25):
    yy, xx = np.mgrid[0:H, 0:W]; d = np.full((H, W), 1e9); P = np.array(lake.L.chaikin(pts, 3, closed=False), float)
    for (x0, y0), (x1, y1) in zip(P, P[1:]):
        vx, vy = x1 - x0, y1 - y0; t = np.clip(((xx - x0) * vx + (yy - y0) * vy) / (vx * vx + vy * vy + 1e-9), 0, 1); d = np.minimum(d, np.hypot(xx - x0 - vx * t, (yy - y0 - vy * t) * k))
    return d


TREES = [('tree_small', 40, 142), ('tree_blossom', 118, 104), ('tree_small', 196, 146), ('tree_small', 408, 122), ('tree_blossom', 474, 150), ('tree_small', 548, 112), ('tree_small', 628, 140), ('tree_small', 716, 108), ('tree_blossom', 798, 142), ('tree_small', 880, 116), ('tree_small', 966, 148), ('tree_small', 1048, 112), ('tree_blossom', 1130, 146), ('tree_small', 1216, 118), ('oak', 1150, 356), ('tree_small', 92, 336), ('tree_blossom', 1004, 250), ('oak', 236, 706), ('tree_small', 742, 730), ('tree_blossom', 1010, 716), ('tree_small', 1232, 690)]


def ground():
    rng = random.Random(1226); T = lake.tiles(); yy, xx = np.mgrid[0:H, 0:W]; tile = lambda n: T[n][yy % 156, xx % 156]; n1, n2, n3 = lake.noise(23, 150), lake.noise(24, 26), lake.noise(25, 9, 1)
    G = lake.tint(tile('grass'), (.93, .97, .92)); S = lake.tint(tile('shade'), (1.03, 1.03, 1.0)); sh = (n1 - .5) * 1.5 + (n2 - .5) * .45 + (n3 - .5) * .25 - .36
    for x, y, q in [(1170, 362, 130), (236, 700, 150), (620, 250, 190), (1010, 716, 90), (92, 340, 70), (60, 690, 120), (1230, 690, 120)]: sh = np.maximum(sh, .55 - np.hypot(xx - x, (yy - y) * 1.8) / q * .75 + (n2 - .5) * .6 + (n3 - .5) * .3)
    sh = np.where(yy > 660, np.maximum(sh, (yy - 700) / 60 + (n2 - .5) * 1.2), sh); out = np.where((sh > 0)[..., None], S, G).astype(float)
    road = seg_dist(ROAD, 1.0); lane = seg_dist(LANE); x0, x1, y0, y1 = YARD; r = 34
    qx, qy = np.maximum(np.maximum(x0 + r - xx, xx - x1 + r), 0), np.maximum(np.maximum(y0 + r - yy, yy - y1 + r), 0); yard = np.hypot(qx, qy * 1.2) - r
    w = (n2 - .5) * 15 + (n3 - .5) * 8 + (n1 - .5) * 18; dirt = (road + w < 30) | (lane + (n2 - .5) * 13 + (n3 - .5) * 8 + (n1 - .5) * 26 < 9) | (yard + w * .8 < 2)
    D = lake.tint(tile('dirt'), (.98, .99, .96)); out[dirt] = D[dirt]
    # 车辙：两道压得更实的，颜色深一点，边上翻起一线亮土；中间留一条没人踩的草
    for off in (-10, 11):
        c = np.abs(road_y(xx, yy) - off + (n2 - .5) * 5); q = dirt & (c < 3.1 + (n3 - .5) * 2) & (road < 26) ; out[q] = out[q] * np.array([.80, .78, .80]); q2 = dirt & (c >= 3.1) & (c < 4.4) & (n3 > .52) & (road < 26); out[q2] = out[q2] * 1.10
    dn = lambda a, k=1: np.vstack([a[:1].repeat(k, 0), a[:-k]]); e = dirt & (dn(~dirt) | dn(~dirt, 2)); out[e] = out[e] * .66
    GR = [(22, 74, 62), (35, 105, 68), (58, 132, 62), (98, 160, 58), (148, 190, 72)]
    for y, x in zip(*np.where(dirt & nd.binary_dilation(~dirt, np.ones((3, 3))))):
        if rng.random() < .42:
            k = rng.randrange(2, 5); c = GR[rng.choice([1, 2, 2, 3])]
            for j in range(k):
                X = x + (j == k - 1 and rng.random() < .5)
                if 0 <= y - j + 1 < H and X < W: out[y - j + 1, X] = c
    mid = dirt & (road < 26) & (np.abs(road_y(xx, yy)) < 5) & ((xx < 520) | (xx > 1040))
    for y, x in zip(*np.where(mid)):                                    # 路中间零星几撮草
        if rng.random() < .035 * (n1[y, x] > .5):
            for j in range(rng.randrange(2, 5)): out[max(0, y - j), x] = GR[rng.choice([1, 2, 3])]
    lake.stones(out, LANE, rng)
    for q in [(596, 392), (602, 430), (592, 484)], [(640, 402), (700, 410), (770, 404)], [(620, 428), (690, 434), (772, 426)]: lake.stones(out, q, rng, 23)          # 门前踏石

    def shadow(cx, cy, rx, ry, k=.66): q = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 + (n3 - .5) * .35 < 1; out[q] = out[q] * np.array([k * .92, k * .98, k * 1.12])
    shadow(SHOP[0] + 3, SHOP[1] + 2, 122, 9, .62); shadow(CANOPY[0], CANOPY[1] - 8, 72, 24, .80)
    for n, x, y in TREES: shadow(x + (22 if n == 'oak' else 6), y - 1, 126 if n == 'oak' else 44, 28 if n == 'oak' else 12)
    Image.fromarray(np.dstack([out.clip(0, 255), np.full((H, W), 255)]).astype(np.uint8)).save(OUT / 'ground.png'); print('地面好了'); return dirt


CANOPY = (900, 428)


def road_y(xx, yy):
    P = np.array(lake.L.chaikin(ROAD, 3, closed=False), float); return yy - np.interp(xx, P[:, 0], P[:, 1])


def layout(dirt):
    rng = random.Random(9); size = {p.stem: Image.open(p).width for p in lake.OUT.glob('*.png')}; dp = nd.distance_transform_edt(~dirt); Q = []
    keep = [(660, 360, 130, 60), (900, 400, 90, 60), (480, 392, 50, 26), (362, 540, 40, 20), (60, 500, 70, 60)]

    def add(n, x, y, force=False):
        x, y = int(x), int(y); q = size[n]
        if not force:
            if not (12 < x < W - 12 and 176 < y < H + 4): return
            if dp[min(H - 1, y), x] < max(9, q * .55) or any(abs(x - a) < b + q * .5 and abs(y - c) < d for a, c, b, d in keep) or any(math.hypot(x - a, (y - b) * 1.7) < q * .62 + w * .62 for _, a, b, w in Q): return
        Q.append((n, x, y, q))
    for n, x, y in TREES + [('hydrangea', 538, 372), ('hydrangea', 1066, 402), ('log', 520, 610), ('mush_brown', 580, 618), ('stump', 860, 640), ('bush_wide', 430, 236), ('fern_0', 1080, 372), ('fern_1', 180, 660), ('hydrangea', 214, 300), ('bush_wide', 1200, 440), ('picnic', 646, 632)]: add(n, x, y, True)
    pal = ['daisy', 'primrose', 'buttercup', 'lupin', 'forget', 'fern_0', 'tallgrass']
    for cx, cy, q in [(180, 420, 50), (120, 260, 46), (440, 330, 40), (470, 590, 60), (900, 590, 70), (1120, 600, 60), (340, 640, 50), (1100, 250, 50), (700, 680, 60), (80, 600, 40), (860, 250, 60)]:
        ks = rng.sample(pal, 3)
        for _ in range(9): t, d = rng.uniform(0, 6.28), rng.random() ** .6 * (q + 26); add(rng.choice(ks), cx + math.cos(t) * d * 1.3, cy + math.sin(t) * d * .8)
    for _ in range(800): add(rng.choice(['tuft_0', 'tuft_1', 'tuft_2', 'clover', 'tiny_white', 'tiny_yellow', 'tuft_0', 'tuft_2']), rng.randrange(W), rng.randrange(180, H))
    L = json.loads(LAY.read_text()) if LAY.exists() else {}
    L.update(size=[W, H], shop=list(SHOP), canopy=list(CANOPY), oak=[1150, 356], tree_small=[742, 730], flora=[[n, x, y, rng.random() < .5] for n, x, y, _ in Q],
             rocks=[[470, 214, 'rock_mid'], [148, 566, 'rock_round'], [1010, 588, 'stone_1'], [1236, 580, 'rock_big'], [346, 296, 'stone_0'], [764, 574, 'stone_2'], [250, 556, 'stone_3']],
             entries={'default': [420, 500, 2], 'yard': [302, 38, 0], 'lake': [1234, 498, 3]},
             exits=[{'rect': [262, -20, 80, 36], 'to': 'yard', 'entry': 'lane'}, {'rect': [1262, 440, 40, 120], 'to': 'moon_lake', 'entry': 'lane'}])
    LAY.write_text(json.dumps(L, ensure_ascii=False, indent=1)); print('花草', len(Q))


# ---------------------------------------------------------------- 切图
def biggest(n): a, m, R = cut.pieces(n); return a, m, max(flat(R), key=lambda b: (b[2] - b[0]) * (b[3] - b[1]))


def dark_hole(A):
    """窗口里那一整块平的深棕：最大的一块暗区，取它的外框"""
    c = A[..., :3].astype(int); l = c @ np.array([.3, .59, .11]); H_, W_ = l.shape; yy, xx = np.mgrid[0:H_, 0:W_]
    q = (A[..., 3] > 0) & (l < 62) & (c[..., 0] >= c[..., 2] - 6) & (yy > H_ * .45) & (xx > W_ * .33); q = nd.binary_opening(q, np.ones((5, 5))); lb, k = nd.label(q); z = nd.sum(q, lb, range(1, k + 1)); q = lb == 1 + int(np.argmax(z)); q = nd.binary_closing(q, np.ones((5, 5))); return nd.binary_fill_holes(q)


WIDE = 224


TALL, SEAM = 9, 137


def taller(im):
    """窗口太矮，里头的人只露得出一个头：在门帘下沿和门把手之间接上几排，门和窗一起高出九格"""
    a = np.asarray(im); m = np.stack([a[SEAM + (i % 3 if (i // 3) % 2 == 0 else 2 - i % 3)] for i in range(TALL)]); return Image.fromarray(np.concatenate([a[:SEAM], m, a[SEAM:]]))


def shop():
    a, m, b = biggest('e_shop'); P = (b[2] - b[0]) / WIDE; im = rich(cut.piece(a, m, b, P, colors=56, tame=True), 1.06, 1.02); im = taller(im); A = np.asarray(im).copy(); W_, H_ = im.size; q = dark_hole(A); ys, xs = np.where(q); x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
    room_ = kitchen(x1 - x0, y1 - y0); day, lit = A.copy(), np.zeros_like(A)
    for y, x in zip(ys, xs):
        c = room_[y - y0, x - x0]; day[y, x, :3] = (c * np.array([.62, .56, .60])).clip(0, 255); d = math.hypot((x - (x0 + x1) / 2) / (x1 - x0), (y - y0 - 6) / (y1 - y0) * .6); lit[y, x] = [*(c * np.array([1.10, .92, .68]) * (1.12 - .38 * d)).clip(0, 255).astype(int), 255]
    Image.fromarray(day).save(OUT / 'shop.png'); Image.fromarray(lit).save(OUT / 'shop_glass.png'); shutters(q, x0, y0, x1, y1, (W_, H_)); print('屋子', W_, H_, '窗口', (x0, y0, x1, y1)); k = W_ / 1173; at = lambda x, y: [round((x - 40) * k), round((y - 150) * k)]; return dict(size=[W_, H_], hatch=[x0, y0, x1, y1], door=at(301, 0)[0], hook=[at(494, 0)[0], at(0, 712)[1]], pipe=[at(987, 0)[0], at(0, 168)[1]])


def kitchen(w, h):
    """窗口里头：一面木板墙，两层搁板，碗、坛子、挂着的锅铲"""
    r = random.Random(4); o = np.zeros((h, w, 3)); P = lambda *c: np.array(c, float)
    for x in range(w): o[:, x] = P(132, 88, 58) * (.94 + .10 * ((x // 9) % 3) / 2) * (.72 if x % 9 == 0 else 1)
    for y in range(h): o[y] *= .80 + .20 * min(1, y / 10)
    def rect(x, y, a, b, c): o[max(0, y):max(0, y + b), max(0, x):max(0, x + a)] = P(*c)
    s1 = int(h * .38); rect(4, s1, w - 8, 2, (176, 122, 76)); rect(4, s1 + 2, w - 8, 1, (70, 42, 36))
    x = 8
    while x < w * .38:                                                    # 摞着的碗
        k = r.randrange(2, 5)
        for i in range(k): rect(x + (i == k - 1), s1 - 3 * (i + 1), 9 - 2 * (i == k - 1), 2, (226, 218, 200)); rect(x + 1, s1 - 3 * i - 1, 7, 1, (120, 138, 168))
        x += 12
    for i, (c, d) in enumerate([((150, 70, 50), (196, 104, 70)), ((84, 104, 84), (128, 150, 112))]):      # 坛子
        X = int(w * .50) + i * 13; rect(X, s1 - 9, 9, 9, c); rect(X + 1, s1 - 8, 2, 6, d); rect(X + 2, s1 - 11, 5, 2, (222, 196, 140))
    X = w - 14
    for i in range(3): rect(X - i * 7, 2, 1, 7, (60, 44, 44)); rect(X - i * 7 - 2, 9, 5, 5 if i % 2 else 3, (92, 84, 92)); rect(X - i * 7 - 1, 9, 1, 2, (150, 142, 150))      # 挂着的勺子锅铲
    return o


def shutters(q, x0, y0, x1, y1, size):
    o = np.zeros((size[1], size[0], 4), np.uint8); w = 11
    for y in range(y0 - 1, y1 + 1):
        for x in range(x0 - 1, x1 + 1):
            u = (x - x0) % w; c = np.array([146, 80, 46]) * (.93 + .07 * (((x - x0) // w) % 3)); c = c * (.45 if u == 0 else 1.16 if u == 1 else 1) * (.92 if (x * 7 + y // 5 * 3) % 11 < 2 else 1) * (.70 if y < y0 + 2 else 1)
            if (y - y0) in (6, 7, 8, y1 - y0 - 9, y1 - y0 - 8, y1 - y0 - 7): v = (y - y0 - 6) if y - y0 < 12 else y - (y1 - 9); c = np.array([168, 98, 56]) * (1.12 if v == 0 else .9 if v == 1 else .5)
            o[y, x] = [*c.clip(0, 255).astype(int), 255]
    Image.fromarray(o).save(OUT / 'shop_shut.png')


def cook():
    a, m, R = cut.pieces('e_cook', gap=4); box = R[3][0]; P = (box[3] - box[1]) / 62; g = lambda r, c: ink(rich(cut.piece(a, m, R[r][c], P, colors=30, tame=False), .90, 1.0), .6); S = Image.new('RGBA', (CW * 6, CH * 8))
    def put(im, r, c, fx=None): t = Image.new('RGBA', S.size); t.paste(im, (c * CW + FX - round(im.width / 2 if fx is None else fx), r * CH + FY - im.height)); S.alpha_composite(t)
    idle = [g(3, 0), g(3, 1), g(3, 2)]; side = g(2, 1); h = 28
    for c in range(4): f = rehead(g(0, c), idle[0], h); put(f, 0, c, head_x(f)); k = g(1, c); put(k, 1, c, head_x(k)); q = rehead(g(2, c), side, h); put(q, 2, c, head_x(q) - 1)
    for i, im in enumerate(idle): x = head_x(im) - (i == 2); put(im, 3, 2 * i, x); put(sink(im, im.height - 16), 3, 2 * i + 1, x)
    s = np.asarray(g(3, 3)).copy(); y0, y1, x0, x1 = int(s.shape[0] * .33), int(s.shape[0] * .46), int(s.shape[1] * .3), int(s.shape[1] * .7); q = s[y0:y1, x0:x1]; k = (q[..., 3] > 0) & (q[..., :3].astype(int).sum(2) < 260); q[k, :3] = [236, 214, 180]
    s = Image.fromarray(s); put(s, 7, 0, head_x(s)); S.save(ACT / 'cook.png'); print('老板娘', idle[0].size, [len(r) for r in R])


def cat():
    a, m, R = cut.pieces('e_cat', gap=5, least=200); print('猫', [len(r) for r in R]); w, h = 48, 36; box = R[0][0]; P = (box[2] - box[0]) / 29; S = Image.new('RGBA', (w * 8, h * 2))
    for r in range(4):
        for c in range(4):
            k = r * 4 + c; im = ink(rich(cut.piece(a, m, R[r][c], P, colors=16, tame=False), 1.08), .6); S.alpha_composite(im, (k % 8 * w + (w - im.width) // 2, k // 8 * h + 33 - im.height))
    S.save(ACT / 'cat.png')


THINGS = dict(canopy=(0, 0, 142), chalkboard=(0, 1, 35), table_out=(1, 0, 70), bench_low=(1, 1, 62), stool_round=(1, 2, 22), jar=(1, 3, 23), steamers=(2, 0, 25), crate_empty=(2, 1, 36), crate_full=(2, 2, 36), tub=(2, 3, 33), bowl=(2, 4, 16), bowl_empty=(2, 5, 18), red_lantern=(3, 0, 18), signpost=(3, 1, 38), bicycle=(3, 2, 62), barrier=(3, 3, 62))


def poles(im):
    """棚子的杆子接长，人才站得进去"""
    a = np.asarray(im); h = a.shape[0]; k = round(h * .56); m = a[k:h - 6]; n = 56; mid = np.concatenate([m] * (n // len(m) + 1))[:n]; return Image.fromarray(np.concatenate([a[:k], mid, a[k:]]))


def things():
    a, m, R = cut.pieces('e_things', gap=5, least=150); print('摆设', [len(r) for r in R])
    for n, (r, c, w) in THINGS.items():
        b = R[r][c]; im = rich(cut.piece(a, m, b, (b[2] - b[0]) / w, colors=32, tame=False), 1.0, 1.0); im = poles(im) if n == 'canopy' else im; im.save((lake.OUT if n == 'jar' else OUT) / f'{n}.png'); print(n, im.size, end='  ')
    im = np.asarray(Image.open(OUT / 'red_lantern.png')).copy(); c = im[..., :3].astype(int); pap = (im[..., 3] > 0) & (c[..., 0] > 120) & (c[..., 0] > c[..., 2] * 1.6); ys, xs = np.where(pap); cx, cy = xs.mean(), ys.mean(); g = np.zeros_like(im)
    for y, x in zip(ys, xs): d = math.hypot((x - cx) / 9, (y - cy) / 9); g[y, x] = [*(np.array([255, 214, 130]) * (1 - min(1, d)) + np.array([240, 104, 56]) * min(1, d)).clip(0, 255).astype(int), 255]
    Image.fromarray(g).save(OUT / 'red_lantern_glass.png'); sill_pot(); print()


def sill_pot():
    """窗台上的小花盆，用原来的花剪一小朵"""
    o = np.zeros((14, 12, 4), np.uint8); f = np.asarray(Image.open(lake.OUT / 'primrose.png').convert('RGBA'))
    h, w = f.shape[:2]; t = f[max(0, h // 2 - 9):h // 2 + 1, w // 2 - 6:w // 2 + 6]; o[:t.shape[0], :t.shape[1]] = t
    for y in range(8, 14):
        for x in range(2, 10):
            if y > 11 and x in (2, 9): continue
            e = x in (2, 9) or y == 13; o[y, x] = [92, 46, 40, 255] if e else ([214, 132, 88, 255] if y == 8 else [184, 98, 66, 255])
    Image.fromarray(o).save(OUT / 'sill_pot.png')


def info(d):
    L = json.loads(LAY.read_text()); L['shop_info'] = {**L.get('shop_info', {}), **d}; LAY.write_text(json.dumps(L, ensure_ascii=False, indent=1))


def winter():
    import snow
    like = OUT / 'shop.png'; a, m, b = biggest('w_e_shop'); P = (b[2] - b[0]) / WIDE; im = taller(rich(cut.piece(a, m, b, P, colors=56, tame=False), 1.04, 1.)); o = np.asarray(snow.paste_like(im, like)).copy(); s = np.asarray(Image.open(like)); x0, y0, x1, y1 = json.loads(LAY.read_text())['shop_info']['hatch']; o[y0:y1, x0:x1] = s[y0:y1, x0:x1]; Image.fromarray(o).save(SNOW / 'shop.png'); print('冬天', im.size)


def caps():
    import snow
    for n, d, k in [('canopy', 7, 1), ('chalkboard', 3, 1), ('table_out', 3, 1), ('bench_low', 2, 1), ('stool_round', 2, 1), ('crate_empty', 2, 1), ('crate_full', 3, 1), ('tub', 2, 1), ('bicycle', 2, 1), ('signpost', 4, 1), ('barrier', 3, 1)]: snow.cap(n, OUT / f'{n}.png', SNOW / f'{n}.png', d, leaves=k)
    snow.cap('jar', lake.OUT / 'jar.png', ROOT / 'village/art/snow/moon_lake/jar.png', 3)


if __name__ == '__main__':
    w = sys.argv[1] if len(sys.argv) > 1 else 'all'
    if w in ('ground', 'all'): layout(ground())
    if w in ('shop', 'all'): info(shop())
    if w in ('things', 'all'): info(dict(board=[8, 5, 21, 22]))
    for k in ('cook', 'cat', 'things', 'caps', 'winter'):
        if w in (k, 'all'): globals()[k]()
