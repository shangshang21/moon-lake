"""湖边的两首曲子，旋律和 bgm.py 里最早那版是同一条，换了和声，改用真乐器的录音弹。曲子原创。
  tune_night《月见湖》  三拍，72 拍，爵士钢琴。头一遍只有一双手，第二遍低音提琴和鼓刷进来，钢琴绕着旋律弹
  tune_day  《晾衣绳》  三拍，96 拍，吉他拨和弦，钢琴先唱，长笛接过去
先写成谱子 tune_night.json、tune_day.json。乐器来源见 tools/audio/README.md。
用法：python tools/audio/tune_lake.py（只写出谱子）"""
import json
import random
from pathlib import Path
HERE = Path(__file__).parent
S = .5
# 主旋律：(小节, 拍, 音, 拍数)，前十六小节是一整段，后八小节是收尾
A = [(0, 0, 72, 2), (0, 2, 69, 1), (1, 0, 67, 3), (2, 0, 72, 2), (2, 2, 76, 1), (3, 0, 74, 3), (4, 0, 77, 2), (4, 2, 76, 1), (5, 0, 74, 2), (5, 2, 72, 1),
     (6, 0, 72, 3), (7, 0, 70, 1), (7, 1, 69, 1), (7, 2, 67, 1), (8, 0, 69, 2), (8, 2, 72, 1), (9, 0, 77, 3), (10, 0, 76, 2), (10, 2, 72, 1), (11, 0, 69, 3),
     (12, 0, 70, 2), (12, 2, 74, 1), (13, 0, 72, 2), (13, 2, 70, 1), (14, 0, 67, 1), (14, 1, 69, 1), (14, 2, 70, 1), (15, 0, 72, 3)]
END = [(0, 0, 74, 2), (0, 2, 72, 1), (1, 0, 69, 3), (2, 0, 72, 3), (3, 0, 67, 3), (4, 0, 70, 2), (4, 2, 69, 1), (5, 0, 67, 3), (6, 0, 65, 3)]
# 第二遍：不照着唱了，在同一套和声上走
WALK = [(0, S, 69, .4), (0, 1, 72, .4), (0, 1 + S, 76, .4), (0, 2, 79, .9), (1, 0, 76, 1.3), (1, 1 + S, 74, .4), (1, 2, 72, .9),
        (2, 0, 71, .4), (2, S, 72, .4), (2, 1, 76, 1.3), (2, 2 + S, 79, .4), (3, 0, 78, .9), (3, 1, 75, .4), (3, 1 + S, 74, .4), (3, 2, 72, .9),
        (4, 0, 74, 1.8), (4, 2, 77, .4), (4, 2 + S, 81, .4), (5, 0, 84, 1.3), (5, 1 + S, 81, .4), (5, 2, 77, .9),
        (6, 0, 79, 1.4), (6, 1 + S, 77, .4), (6, 2, 74, .4), (6, 2 + S, 70, .4), (7, 0, 76, .9), (7, 1, 73, .4), (7, 1 + S, 72, .4), (7, 2, 70, .9),
        (8, 0, 69, 1.8), (8, 2, 72, .4), (8, 2 + S, 76, .4), (9, 0, 77, 1.9), (9, 2, 81, .9),
        (10, 0, 79, .9), (10, 1, 76, .4), (10, 1 + S, 72, .4), (10, 2, 76, .9), (11, 0, 75, .9), (11, 1, 72, .4), (11, 1 + S, 69, .4), (11, 2, 66, .9),
        (12, 0, 70, 1.4), (12, 1 + S, 74, .4), (12, 2, 77, .4), (12, 2 + S, 81, .4), (13, 0, 82, 1.4), (13, 1 + S, 81, .4), (13, 2, 77, .9),
        (14, 0, 76, .4), (14, S, 74, .4), (14, 1, 81, 1.9), (15, 1, 79, .4), (15, 1 + S, 77, .4), (15, 2, 76, .9)]
V = {'F': [52, 55, 57, 60], 'Am': [55, 60, 64], 'D7': [54, 60, 63], 'Bb': [50, 53, 57, 60], 'Cs': [53, 58, 62], 'C7': [52, 58, 61], 'Dm': [53, 57, 60, 64], 'Gm': [53, 57, 58, 62],
     'C13': [52, 57, 58, 62], 'Bbm': [49, 53, 57, 60], 'F6': [57, 62, 67], 'Ds': [55, 60, 62]}
ROOT = {'F': 41, 'Am': 45, 'D7': 38, 'Bb': 34, 'Cs': 36, 'C7': 36, 'Dm': 38, 'Gm': 43, 'C13': 36, 'Bbm': 34, 'F6': 41, 'Ds': 38}
MAIN = ['F', 'F', 'Am', 'D7', 'Bb', 'Bb', 'Cs', 'C7', 'Dm', 'Dm', 'Am', 'D7', 'Gm', 'Gm', 'C13', 'C7']
TAIL = ['Bb', 'Bbm', 'Am', 'Ds', 'Gm', 'C13', 'F6', 'F6']


def at(b0, ns, r, base=.52, up=0):
    """落在第一拍的重一点，句子往上走时推一点。"""
    out, last = [], None
    for b, x, n, d in ns:
        v = base + (.07 if x == 0 else 0) + (.04 if last and n > last else 0) - (.05 if d < .5 else 0) + r.uniform(-.025, .025)
        out.append([(b0 + b) * 3 + x, n + up, d * .97, round(v, 3)]); last = n
    return out


def save(name, title, bpm, swing, room, parts):
    (HERE / f'{name}.json').write_text(json.dumps(dict(title=title, bpm=bpm, swing=swing, room=room, parts=parts), ensure_ascii=False))
    print(name, {k: len(p['notes']) for k, p in parts.items()}, '秒', round(max(n[0] + n[2] for p in parts.values() for n in p['notes']) * 60 / bpm))


def night():
    r = random.Random(12); form = MAIN + MAIN + TAIL; keys, ped, bass, kit = [], [], [], []
    for b, c in enumerate(form):
        t = b * 3; solo = b < 12
        if b == len(form) - 1: break
        if solo: keys += [[t, ROOT[c], 2.7, round(.40 + r.uniform(-.02, .02), 3)]]
        if b == len(form) - 2:
            keys += [[t, ROOT[c] - 12, 5, .40], [t + 1, [57, 62, 67], 4.5, .30], [t + 2, 72, 3.5, .30], [t + 3, 79, 3, .28]]; ped += [[t + .05, t + 6]]; bass += [[t, 41, 5, .56]]; continue
        # 和弦多半落在第二拍；第二遍偶尔抢半拍，偶尔干脆不弹
        k = [(1, 1.8)] if b % 4 != 3 else [(1, .8), (2, .8)]
        if b >= 16 and b % 4 == 1: k = [(1 + S, 1.2)]
        if b >= 16 and b % 8 == 5: k = []
        keys += [[t + x, V[c], d, round(.31 + r.uniform(-.02, .02), 3)] for x, d in k]
        ped += [[t + .06, t + 2.85]]
        if not solo:
            nx = ROOT[form[b + 1]]; bass += [[t, ROOT[c], 1.9 if b % 2 else 2.7, round(.60 + r.uniform(-.03, .03), 3)]]
            if b % 2: bass += [[t + 2, nx + (2 if nx < ROOT[c] else -1) if nx != ROOT[c] else nx + 7 if nx < 40 else nx - 5, .8, .50]]
        if b >= 16:
            kit += [[t, 60, 1.9, .34], [t + 2, 60, .95, .30], [t + 1, 44, .1, .30]] + ([[t + 2, 38, .2, .22]] if b % 2 else [])
    tune = at(0, A, r, .54) + at(16, WALK, r, .52) + at(32, END, r, .50)
    save('tune_night', '月见湖 / The lake at night', 72, .62, 1.9, dict(
        tune=dict(instrument='piano', role='melody', db=0, pan=.05, reverb=.34, pedal=ped, notes=tune), keys=dict(instrument='piano', role='chord', db=-7, reverb=.28, roll=.022, pedal=ped, notes=keys),
        bass=dict(instrument='upright-bass', role='bass', db=-13, reverb=.06, notes=bass), kit=dict(instrument='brush-kit', role='drums', db=-17, reverb=.14, notes=kit)))


def day():
    r = random.Random(5); form = MAIN + MAIN + TAIL; gt, bass, kit = [], [], []
    for b, c in enumerate(form):
        t = b * 3; v = V[c] if len(V[c]) > 3 else V[c] + [V[c][0] + 12]; root = ROOT[c] if ROOT[c] >= 40 else ROOT[c] + 12
        if b == len(form) - 2: gt += [[t + i * .12, n, 5 - i * .12, .42] for i, n in enumerate([41, 53, 57, 60, 67])]; bass += [[t, 41, 4, .55]]; break
        order = [v[1], v[2], v[3], v[2], v[1]] if b % 2 == 0 else [v[2], v[3], v[1], v[3], v[2]]
        gt += [[t, root, 2.6, round(.46 + r.uniform(-.03, .03), 3)]] + [[t + (i + 1) * S, n, 1.1, round(.33 + .05 * (i % 2) + r.uniform(-.03, .03), 3)] for i, n in enumerate(order) if not (b % 8 == 7 and i > 2)]
        if b >= 8: bass += [[t, ROOT[c], 1.8, round(.56 + r.uniform(-.03, .03), 3)]] + ([[t + 2, ROOT[c] + 7 if ROOT[c] < 40 else ROOT[c] - 5, .8, .46]] if b % 2 else [])
        if b >= 16: kit += [[t, 60, .95, .30], [t + 1, 60, .95, .34], [t + 2, 60, .95, .34], [t + 1, 44, .1, .28], [t + 2, 44, .1, .30]]
    tune = at(0, A, r, .50, 12) + at(32, END, r, .46, 12)
    flute = at(16, [(b, x, n, d + (.1 if d < .5 else 0)) for b, x, n, d in WALK], r, .56)
    save('tune_day', '晾衣绳 / The clothesline', 96, .5, 1.4, dict(
        tune=dict(instrument='piano', role='melody', db=0, pan=.08, reverb=.26, notes=tune), flute=dict(instrument='flute', role='lead', db=0, pan=-.08, reverb=.34, notes=flute),
        guitar=dict(instrument='guitar', role='chord', db=-5, pan=-.14, reverb=.20, notes=gt), bass=dict(instrument='upright-bass', role='bass', db=-13, reverb=.05, notes=bass),
        kit=dict(instrument='brush-kit', role='drums', db=-18, reverb=.10, notes=kit)))


night(); day()
