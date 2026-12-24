"""新手村的声音：全部用代码合成（正弦、噪声、包络），不用任何外部素材。

输出 village/audio/*.wav，22050 Hz 单声道 16 位。
原则：轻、短、软，像木头、水、纸和布发出的声音；不要电子味的方波。
环境声循环无缝（首尾交叉淡化）。
"""
import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "village/audio"
SR = 22050


def write(name, samples, gain=0.9):
    OUT.mkdir(parents=True, exist_ok=True)
    peak = max(1e-6, max(abs(s) for s in samples))
    k = gain / peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * k)) * 32000)) for s in samples))


def env(t, a, d):
    """起音 a 秒，按指数衰减 d。"""
    return (t / a if t < a else math.exp(-(t - a) / d))


class Lowpass:
    def __init__(self, cutoff):
        self.a = 1 - math.exp(-2 * math.pi * cutoff / SR)
        self.y = 0.0

    def __call__(self, x):
        self.y += self.a * (x - self.y)
        return self.y


def noise_burst(dur, cutoff, a=0.003, d=0.05, seed=1, hp=0.0):
    rng = random.Random(seed)
    lp = Lowpass(cutoff)
    lp2 = Lowpass(hp) if hp else None
    out = []
    for i in range(int(dur * SR)):
        t = i / SR
        x = lp(rng.uniform(-1, 1))
        if lp2:
            x = x - lp2(x)
        out.append(x * env(t, a, d))
    return out


def tone(dur, f0, f1=None, a=0.005, d=0.1, harm=(1.0,)):
    out = []
    ph = 0.0
    for i in range(int(dur * SR)):
        t = i / SR
        f = f0 if f1 is None else f0 + (f1 - f0) * (t / dur)
        ph += 2 * math.pi * f / SR
        s = sum(h * math.sin(ph * (k + 1)) for k, h in enumerate(harm))
        out.append(s * env(t, a, d))
    return out


def mix(*tracks, offsets=None):
    offsets = offsets or [0] * len(tracks)
    n = max(len(t) + int(o * SR) for t, o in zip(tracks, offsets))
    out = [0.0] * n
    for t, o in zip(tracks, offsets):
        s = int(o * SR)
        for i, v in enumerate(t):
            out[s + i] += v
    return out


def loop_seamless(samples, fade=0.5):
    f = int(fade * SR)
    body = samples[:-f]
    tail = samples[-f:]
    for i in range(f):
        k = i / f
        body[i] = body[i] * k + tail[i] * (1 - k)
    return body


# ------------------------------------------------------------------ 烟花

def boom(seed, dur=2.6, low=62):
    """隔着湖的一声：先是胸口一闷，再是对岸山上弹回来的一下、两下。"""
    rng = random.Random(seed); a, b, c = Lowpass(420), Lowpass(170), Lowpass(1500)
    back = [(0.0, 1.0, .16), (.31 + rng.uniform(-.05, .05), .30, .24), (.74 + rng.uniform(-.08, .08), .17, .34)]
    out, ph = [], 0.0
    for i in range(int(dur * SR)):
        t = i / SR; x = rng.uniform(-1, 1); n = b(a(x))
        ph += 2 * math.pi * (low * (.55 + .45 * math.exp(-t / .09))) / SR
        g = sum(p * min(1.0, (t - s) / (.004 if s == 0 else .05)) * math.exp(-(t - s) / d) for s, p, d in back if t > s)
        out.append((n * 5.0 * g + .9 * math.sin(ph) * math.exp(-t / .20) * min(1, t / .004) + .16 * c(x) * math.exp(-t / .03)) * min(1.0, (dur - t) / .5))
    return out


def crackle(dur=2.0, seed=5):
    """金柳往下垂的时候那一阵噼里啪啦。"""
    rng = random.Random(seed); out = [0.0] * int(dur * SR)
    for _ in range(150):
        t = min(dur - .05, .15 + rng.expovariate(1 / .55)); s = int(t * SR); lp = Lowpass(rng.uniform(1800, 4200)); v = rng.uniform(.2, 1.0) * math.exp(-t / 1.1)
        for i in range(int(.022 * SR)):
            if s + i < len(out): out[s + i] += lp(rng.uniform(-1, 1)) * v * math.exp(-i / SR / .004)
    return out


def rise(seed, dur=.95):
    rng = random.Random(seed); lp, hp = Lowpass(2400), Lowpass(500); out, ph = [], 0.0
    for i in range(int(dur * SR)):
        t = i / SR; x = lp(rng.uniform(-1, 1)); x -= hp(x); ph += 2 * math.pi * (900 + 700 * (t / dur) + 30 * math.sin(t * 60)) / SR
        out.append((x * .8 + .10 * math.sin(ph)) * min(1, t / .03) * math.exp(-t / .42) * min(1, (dur - t) / .15))
    return out


def fireworks():
    for k, low in enumerate((62, 54, 72)): write(f"fw_boom_{k}", boom(300 + k, low=low), .8)
    write("fw_crackle", crackle(), .4)
    for k in range(2): write(f"fw_rise_{k}", rise(320 + k), .3)


# ------------------------------------------------------------------ 短音效

def sfx():
    # 种菜
    write("water_pour", mix(noise_burst(0.7, 2600, a=0.08, d=0.35, seed=2, hp=500),
                            noise_burst(0.3, 900, a=0.01, d=0.12, seed=3)), 0.5)
    write("seed_drop", mix(noise_burst(0.12, 1500, d=0.03, seed=4),
                           noise_burst(0.12, 1200, d=0.03, seed=5), offsets=[0, 0.06]), 0.45)
    write("harvest_pop", mix(tone(0.18, 520, 260, a=0.002, d=0.05, harm=(1, 0.3)),
                             noise_burst(0.15, 1800, d=0.04, seed=6)), 0.6)
    write("basket", tone(0.25, 880, None, a=0.002, d=0.08, harm=(1, 0.4, 0.15)), 0.35)
    # 钓鱼
    write("cast", noise_burst(0.45, 3500, a=0.15, d=0.12, seed=7, hp=900), 0.4)
    write("splash", mix(noise_burst(0.5, 2200, a=0.004, d=0.12, seed=8),
                        tone(0.3, 300, 160, a=0.003, d=0.08)), 0.6)
    write("bite", mix(tone(0.12, 660, None, d=0.04, harm=(1, 0.2)),
                      tone(0.16, 990, None, d=0.06, harm=(1, 0.2)), offsets=[0, 0.08]), 0.45)
    write("reel_hit", tone(0.1, 1320, None, a=0.001, d=0.03, harm=(1, 0.3)), 0.35)
    write("reel_miss", tone(0.2, 220, 170, a=0.004, d=0.08, harm=(1, 0.4)), 0.4)
    write("catch", mix(tone(0.5, 523, None, d=0.25, harm=(1, 0.3)), tone(0.5, 659, None, d=0.25, harm=(1, 0.3)),
                       tone(0.7, 784, None, d=0.35, harm=(1, 0.3)), offsets=[0, 0.09, 0.18]), 0.4)
    # 人和界面
    for k in range(3):
        write(f"step_grass_{k}", noise_burst(0.09, 1400 + k * 200, a=0.004, d=0.025, seed=20 + k), 0.18)
        # 踩雪：先轻轻一压，再是一串细碎的咯吱
        write(f"step_snow_{k}", mix(noise_burst(0.10, 900 + k * 90, a=0.012, d=0.035, seed=60 + k),
                                    noise_burst(0.11, 3600, a=0.02, d=0.03, seed=64 + k, hp=1300),
                                    noise_burst(0.05, 4200, a=0.004, d=0.014, seed=68 + k, hp=1800), offsets=[0, 0.02, 0.075]), 0.20)
        write(f"step_wood_{k}", mix(tone(0.08, 180 + k * 15, None, a=0.001, d=0.02, harm=(1, 0.5)),
                                    noise_burst(0.06, 2500, d=0.012, seed=30 + k)), 0.22)
    # 拨开草丛：几片叶子前后蹭过去，沙沙的
    for k in range(3):
        write(f"rustle_{k}", mix(noise_burst(0.16, 5200, a=0.03, d=0.05, seed=80 + k, hp=2200),
                                 noise_burst(0.14, 4200, a=0.02, d=0.045, seed=84 + k, hp=1700),
                                 noise_burst(0.10, 6000, a=0.015, d=0.03, seed=88 + k, hp=2600), offsets=[0, 0.06 + k * 0.015, 0.13]), 0.16)
    write("page", noise_burst(0.35, 5000, a=0.05, d=0.1, seed=40, hp=1500), 0.35)
    write("book_close", mix(noise_burst(0.12, 1200, d=0.03, seed=41), tone(0.1, 140, None, d=0.03)), 0.4)
    write("door", mix(tone(0.4, 90, 70, a=0.01, d=0.12, harm=(1, 0.6, 0.3)), noise_burst(0.3, 800, d=0.08, seed=42)), 0.45)
    write("sit", noise_burst(0.25, 700, a=0.02, d=0.08, seed=43), 0.35)
    write("select", tone(0.06, 1100, None, a=0.001, d=0.02), 0.2)


def lane():
    """村口：铜板、碗、吸溜面、猫、灶上的锅"""
    ring = lambda f, d: tone(0.5, f, None, a=0.0008, d=d, harm=(1.0, 0.0, 0.32, 0.0, 0.14))
    write("coin", mix(ring(2350, 0.05), ring(3120, 0.09), noise_burst(0.03, 6000, d=0.006, seed=91, hp=2500), offsets=[0, 0.055, 0.052]), 0.22)
    # 粗瓷碗搁在木桌上：先是木头闷的一下，再是碗沿一点点响
    write("bowl", mix(tone(0.12, 165, 130, a=0.001, d=0.03, harm=(1, 0.5)), tone(0.35, 1240, None, a=0.001, d=0.06, harm=(1, 0.0, 0.25)),
                      tone(0.3, 1310, None, a=0.001, d=0.05, harm=(1, 0.0, 0.2)), noise_burst(0.05, 2600, d=0.01, seed=92), offsets=[0, 0.004, 0.17, 0]), 0.42)
    for k in range(2):
        rng = random.Random(95 + k); n = int((0.42 + k * 0.12) * SR); lp = Lowpass(1500); hp = Lowpass(420); out = []
        for i in range(n):
            u = i / n; lp.a = 1 - math.exp(-2 * math.pi * (900 + 2600 * u) / SR)
            x = lp(rng.uniform(-1, 1)); x -= hp(x); flap = 0.55 + 0.45 * math.sin(2 * math.pi * (26 + 14 * u) * i / SR)
            out.append(x * flap * math.sin(math.pi * u) ** 0.7 * (0.5 + 0.5 * u))
        write(f"slurp_{k}", out, 0.22)
    rng = random.Random(97); lp = Lowpass(420); out = []
    for i in range(int(2.4 * SR)):                       # 呼噜：每秒二十几下的小鼓点，吸气呼气两种音色
        t = i / SR; breath = (t % 1.2) / 1.2; f = 25.0 if breath < 0.5 else 22.0; ph = (t * f) % 1.0
        out.append((lp(rng.uniform(-1, 1)) * 1.4 + 0.5 * math.sin(2 * math.pi * 74 * t)) * math.exp(-ph * 5.5) * (0.35 + 0.65 * abs(math.sin(math.pi * breath * 2))) * min(1, t / 0.2, (2.4 - t) / 0.4))
    write("purr", out, 0.4)
    # 灶上：油在锅里细细地响，隔一会儿铲子刮一下锅
    rng = random.Random(98); n = int(9.0 * SR); lp = Lowpass(5200); hp = Lowpass(1500); low = Lowpass(260); out = []; g = 0.6
    for i in range(n):
        if i % 700 == 0: g += (rng.uniform(0.35, 0.9) - g) * 0.3
        x = lp(rng.uniform(-1, 1)); x -= hp(x); pop = rng.uniform(0.5, 1) if rng.random() < 0.0016 else 0.0
        out.append(x * 0.5 * g + pop * 0.55 + low(rng.uniform(-1, 1)) * 0.9)
    for t0, f in [(1.3, 1750), (1.62, 1900), (5.1, 1680), (5.38, 1850), (5.7, 1780)]:
        scrape = mix(noise_burst(0.16, 4800, a=0.03, d=0.05, seed=int(t0 * 100), hp=2000), [v * 0.35 for v in tone(0.22, f, f * 1.03, a=0.004, d=0.07, harm=(1, 0, 0.4))])
        for i, v in enumerate(scrape): out[int(t0 * SR) + i] += v * 0.55
    write("amb_wok", loop_seamless(out), 0.3)


# ------------------------------------------------------------------ 环境声（循环）

def crickets(dur=8.0):
    rng = random.Random(50)
    out = [0.0] * int(dur * SR)
    for voice in range(4):
        f = rng.uniform(3800, 4800)
        start = rng.uniform(0, 1)
        t = start
        while t < dur - 0.3:
            for p in range(3):                 # 一声“唧唧唧”
                s = int((t + p * 0.045) * SR)
                for i in range(int(0.03 * SR)):
                    if s + i < len(out):
                        tt = i / SR
                        out[s + i] += math.sin(2 * math.pi * f * tt) * math.sin(math.pi * tt / 0.03) * 0.25
            t += rng.uniform(0.6, 1.4)
    return out


def water_lap(dur=8.0):
    rng = random.Random(51)
    lp = Lowpass(500)
    out = []
    for i in range(int(dur * SR)):
        t = i / SR
        swell = 0.5 + 0.5 * math.sin(2 * math.pi * t / 2.7) * math.sin(2 * math.pi * t / 4.1 + 1)
        out.append(lp(rng.uniform(-1, 1)) * (0.25 + 0.75 * swell))
    return out


def stream(dur=8.0):
    rng = random.Random(52)
    lp = Lowpass(2200)
    hp = Lowpass(300)
    out = []
    for i in range(int(dur * SR)):
        x = lp(rng.uniform(-1, 1))
        out.append((x - hp(x)) * 0.8)
    return out


def fire(dur=8.0):
    rng = random.Random(53)
    lp = Lowpass(600)
    out = [lp(rng.uniform(-1, 1)) * 0.5 for _ in range(int(dur * SR))]
    t = 0.0
    while t < dur - 0.1:                          # 噼啪
        s = int(t * SR)
        n = noise_burst(0.04, 4000, a=0.0005, d=0.008, seed=int(t * 1000))
        for i, v in enumerate(n):
            if s + i < len(out):
                out[s + i] += v * rng.uniform(0.4, 1.2)
        t += rng.expovariate(5.0)
    return out


def wind(dur=8.0):
    rng = random.Random(54)
    lp = Lowpass(350)
    out = []
    for i in range(int(dur * SR)):
        t = i / SR
        g = 0.5 + 0.5 * math.sin(2 * math.pi * t / 8.0)
        out.append(lp(rng.uniform(-1, 1)) * (0.3 + 0.7 * g))
    return out


def birds(dur=8.0):
    rng = random.Random(55)
    out = [0.0] * int(dur * SR)
    t = 0.5
    while t < dur - 0.6:
        f0 = rng.uniform(2200, 3200)
        for k in range(rng.randrange(2, 5)):
            s = int((t + k * 0.12) * SR)
            for i in range(int(0.08 * SR)):
                tt = i / SR
                f = f0 + 900 * math.sin(math.pi * tt / 0.08)
                if s + i < len(out):
                    out[s + i] += math.sin(2 * math.pi * f * tt) * math.sin(math.pi * tt / 0.08) * 0.3
        t += rng.uniform(1.2, 2.6)
    return out


def rain(dur=8.0, hard=1.0):
    """雨：底下一层沙沙声，上面一颗一颗的雨点，有远有近；大雨雨点密、声音沉。"""
    rng = random.Random(57)
    lp, hp = Lowpass(5200 - 1800 * hard), Lowpass(700)
    out = []
    for i in range(int(dur * SR)):
        x = lp(rng.uniform(-1, 1))
        out.append((x - hp(x)) * (0.16 + 0.16 * hard))
    for _ in range(int(dur * (70 + 130 * hard))):
        s = rng.randrange(0, len(out) - 900)
        f, g, d = rng.uniform(900, 3600), rng.random() ** 3 * 0.5, rng.uniform(0.002, 0.007)
        ph = rng.uniform(0, 6)
        for i in range(int(d * 6 * SR)):
            t = i / SR
            out[s + i] += (math.sin(2 * math.pi * f * (1 - t * 9) * t + ph) * 0.5 + rng.uniform(-1, 1) * 0.5) * g * math.exp(-t / d)
    return out


def muffled(samples, cutoff=520):
    """隔着屋顶和窗听见的雨：只剩下闷的那一层。"""
    a, b = Lowpass(cutoff), Lowpass(cutoff * 1.6)
    return [b(a(v)) for v in samples]


def drips(dur=8.0):
    """雨停以后屋檐还在滴：稀稀拉拉，一声一声。"""
    rng = random.Random(58)
    out = [0.0] * int(dur * SR)
    t = 0.3
    while t < dur - 0.4:
        f, g = rng.choice([880, 1040, 1240, 1480, 1660]), rng.uniform(0.25, 0.9)
        s = int(t * SR)
        for i in range(int(0.16 * SR)):
            tt = i / SR
            out[s + i] += math.sin(2 * math.pi * f * (1 + tt * 1.8) * tt) * math.exp(-tt / 0.028) * min(1.0, tt / 0.002) * g
        t += rng.choice([0.42, 0.42, 0.7, 1.1]) * rng.uniform(0.9, 1.15)
    return out


def thunder(dur=5.0, seed=59):
    """远处的雷：先闷闷一下，再滚过去，滚两三下才散。"""
    rng = random.Random(seed)
    a, b = Lowpass(150), Lowpass(90)
    rolls = [(rng.uniform(0.0, 2.2), rng.uniform(0.4, 1.0), rng.uniform(0.35, 0.9)) for _ in range(5)] + [(0.0, 1.0, 0.5)]
    out = []
    for i in range(int(dur * SR)):
        t = i / SR
        g = sum(p * min(1.0, (t - s) / 0.09) * math.exp(-(t - s) / d) for s, p, d in rolls if t > s)
        out.append(b(a(rng.uniform(-1, 1))) * g * min(1.0, (dur - t) / 0.8))
    return out


def weather():
    write("amb_rain", loop_seamless(rain(hard=0.25)), 0.30)
    write("amb_storm", loop_seamless(rain(hard=1.0)), 0.46)
    write("amb_rain_roof", loop_seamless(muffled(rain(hard=0.8))), 0.30)
    write("amb_drip", loop_seamless(drips()), 0.22)
    write("amb_wind", loop_seamless(wind()), 0.22)
    write("thunder_0", thunder(), 0.55)
    write("thunder_1", thunder(6.0, 61), 0.42)


def ambience():
    write("amb_night", loop_seamless(mix(crickets(), [v * 0.6 for v in water_lap()])), 0.35)
    write("amb_lake_day", loop_seamless(mix(water_lap(), [v * 0.5 for v in birds()])), 0.3)
    write("amb_stream", loop_seamless(stream()), 0.25)
    write("amb_yard_day", loop_seamless(mix(birds(), [v * 0.6 for v in wind()])), 0.25)
    write("amb_snow", loop_seamless(mix([v * 0.8 for v in wind()], [v * 0.22 for v in water_lap()])), 0.16)      # 雪夜：没有虫鸣，只剩风
    write("amb_fire", loop_seamless(fire()), 0.35)


if __name__ == "__main__":
    import sys
    if sys.argv[1:] == ["weather"]:
        weather()
        raise SystemExit
    if sys.argv[1:] == ["lane"]:
        lane()
        raise SystemExit
    sfx()
    lane()
    weather()
    ambience()
    print("audio ok", len(list(OUT.glob("*.wav"))))
