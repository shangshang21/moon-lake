"""新手村的背景音乐：两首很轻的小曲，全部用代码合成。

- bgm_night「月见湖」：3/4 拍，66 拍每分钟，F 大调。毛毡钢琴弹旋律，左手分解和弦，底下一层很薄的长音垫子。
- bgm_day「晾衣绳」：同一套和声，84 拍每分钟，八音盒弹旋律（高一个八度），左手换成轻轻拨的低音。

曲子放一遍就停，游戏里隔半分钟到一分多钟再放下一遍（像星露谷那样留白），不是一直响。
和声：Fmaj7 – Am7 – B♭maj7 – Csus4/C – Dm7 – Am7 – Gm7 – C7，尾声 B♭maj7 – Fmaj7 – Gm7 – C – F。
"""
import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "tools/audio/old"      # 早先的合成版，游戏里已经换成 tune_lake.py 那两首
SR = 22050


def midi_hz(n):
    return 440.0 * 2 ** ((n - 69) / 12)


# ------------------------------------------------------------------ 乐器

def felt_piano(n, dur, vel):
    """毛毡钢琴：泛音少、起音软、高泛音衰减得快。"""
    f = midi_hz(n)
    ring = dur + 1.6
    out = [0.0] * int(ring * SR)
    for k in range(1, 7):
        fk = f * k * math.sqrt(1 + 0.0004 * k * k)
        if fk > SR / 2 - 500:
            break
        amp = vel / (k ** 1.6)
        dec = 1.9 / (k ** 0.6)
        w = 2 * math.pi * fk / SR
        for i in range(len(out)):
            t = i / SR
            a = min(1.0, t / 0.012) * math.exp(-t / dec)
            if t > dur:                                   # 松开琴键：再慢慢消失
                a *= math.exp(-(t - dur) / 0.35)
            out[i] += amp * a * math.sin(w * i)
    return out


def music_box(n, dur, vel):
    """八音盒：基音加一点点金属感的高泛音，敲一下就慢慢没了。"""
    f = midi_hz(n)
    ring = max(dur, 0.4) + 1.4
    out = [0.0] * int(ring * SR)
    parts = [(1.0, 1.0, 1.5), (2.0, 0.12, 0.6), (5.4, 0.07, 0.25)]
    for ratio, amp, dec in parts:
        w = 2 * math.pi * f * ratio / SR
        if f * ratio > SR / 2 - 500:
            continue
        for i in range(len(out)):
            t = i / SR
            out[i] += vel * amp * min(1.0, t / 0.003) * math.exp(-t / dec) * math.sin(w * i)
    return out


def pluck_bass(n, dur, vel):
    f = midi_hz(n)
    out = [0.0] * int((dur + 0.6) * SR)
    w = 2 * math.pi * f / SR
    for i in range(len(out)):
        t = i / SR
        a = min(1.0, t / 0.006) * math.exp(-t / 0.55)
        out[i] = vel * a * (math.sin(w * i) + 0.25 * math.sin(2 * w * i))
    return out


def pad(notes, dur, vel):
    """长音垫子：几个微微走音的正弦慢慢浮起来再慢慢沉下去。"""
    total = dur + 1.5
    out = [0.0] * int(total * SR)
    for n in notes:
        for det in (-0.06, 0.0, 0.07):
            w = 2 * math.pi * midi_hz(n + det) / SR
            for i in range(len(out)):
                t = i / SR
                a = min(1.0, t / 1.4) * (1.0 if t < dur else math.exp(-(t - dur) / 0.6))
                out[i] += vel * a * math.sin(w * i)
    return out


# ------------------------------------------------------------------ 混音和混响

def place(buf, sig, at):
    s = int(at * SR)
    need = s + len(sig)
    if need > len(buf):
        buf.extend([0.0] * (need - len(buf)))
    for i, v in enumerate(sig):
        buf[s + i] += v


def reverb(x, wet=0.28):
    """Schroeder 混响：四个梳状滤波并联，再串两个全通，房间小、尾巴软。"""
    combs = [(558, 0.80), (594, 0.79), (638, 0.78), (678, 0.77)]
    n = len(x) + SR * 2
    x = x + [0.0] * (SR * 2)
    acc = [0.0] * n
    for d, g in combs:
        buf = [0.0] * d
        lp = 0.0
        j = 0
        for i in range(n):
            y = buf[j]
            lp = y * 0.6 + lp * 0.4                     # 阻尼：高频走得快
            buf[j] = x[i] + lp * g
            acc[i] += y
            j = (j + 1) % d
    for d, g in [(278, 0.5), (111, 0.5)]:
        buf = [0.0] * d
        j = 0
        out = [0.0] * n
        for i in range(n):
            b = buf[j]
            y = -acc[i] + b
            buf[j] = acc[i] + b * g
            out[i] = y
            j = (j + 1) % d
        acc = out
    return [x[i] * (1 - wet) + acc[i] * wet * 0.25 for i in range(n)]


def write(name, samples, gain=0.7):
    # 尾巴淡出，去掉直流
    peak = max(1e-6, max(abs(s) for s in samples))
    k = gain / peak
    fade = int(1.5 * SR)
    for i in range(fade):
        samples[-1 - i] *= i / fade
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * k)) * 32000)) for s in samples))


# ------------------------------------------------------------------ 谱子

# 每两小节一个和弦（3/4 拍）。低音、和弦内音（左手分解用）。
CHORDS = [
    (41, [53, 57, 60, 64]),   # Fmaj7
    (45, [52, 57, 60, 64]),   # Am7
    (46, [53, 58, 62, 65]),   # B♭maj7
    (48, [53, 55, 60, 64]),   # Csus4 → C（第二小节换成 E）
    (38, [53, 57, 60, 62]),   # Dm7
    (45, [52, 57, 60, 64]),   # Am7
    (43, [53, 55, 58, 62]),   # Gm7
    (48, [52, 55, 58, 64]),   # C7
    (46, [53, 58, 62, 65]),   # 尾声 B♭maj7
    (41, [53, 57, 60, 64]),   # Fmaj7
    (43, [53, 55, 58, 62]),   # Gm7
    (41, [53, 57, 60, 67]),   # F(add9)
]

# 旋律：(小节, 拍, 音, 拍数)
MELODY = [
    (0, 0, 72, 2), (0, 2, 69, 1), (1, 0, 67, 3),
    (2, 0, 72, 2), (2, 2, 76, 1), (3, 0, 74, 3),
    (4, 0, 77, 2), (4, 2, 76, 1), (5, 0, 74, 2), (5, 2, 72, 1),
    (6, 0, 72, 3), (7, 0, 70, 1), (7, 1, 69, 1), (7, 2, 67, 1),
    (8, 0, 69, 2), (8, 2, 72, 1), (9, 0, 77, 3),
    (10, 0, 76, 2), (10, 2, 72, 1), (11, 0, 69, 3),
    (12, 0, 70, 2), (12, 2, 74, 1), (13, 0, 72, 2), (13, 2, 70, 1),
    (14, 0, 67, 1), (14, 1, 69, 1), (14, 2, 70, 1), (15, 0, 72, 3),
    (16, 0, 74, 2), (16, 2, 72, 1), (17, 0, 69, 3),
    (18, 0, 72, 3), (19, 0, 67, 3),
    (20, 0, 70, 2), (20, 2, 69, 1), (21, 0, 67, 3),
    (22, 0, 65, 3), (22, 1, 79, 2),
]
BARS = 24


def compose(bpm, lead, left, octave, use_pad, seed):
    rng = random.Random(seed)
    beat = 60.0 / bpm
    bar = 3 * beat
    buf = [0.0] * int((BARS * bar + 4) * SR)
    for b in range(BARS):
        root, tones = CHORDS[b // 2]
        if b == 7:
            tones = [52, 55, 60, 64]                      # sus4 解决到 C
        t0 = b * bar
        jitter = lambda: rng.uniform(-0.012, 0.012)
        if b == BARS - 1:
            place(buf, left(root, bar * 1.5, 0.30), t0)
            continue
        # 左手：第一拍低音，第二、三拍和弦内音往上走
        place(buf, left(root, beat * 2.6, 0.30 + rng.uniform(-0.03, 0.03)), t0 + jitter())
        up = tones[1:] if b % 2 == 0 else tones[:3]
        place(buf, left(up[0] + (12 if left is pluck_bass else 0), beat * 1.4, 0.16), t0 + beat + jitter())
        place(buf, left(up[-1] + (12 if left is pluck_bass else 0), beat * 1.4, 0.14), t0 + 2 * beat + jitter())
        if use_pad and b % 2 == 0:
            place(buf, pad(tones[1:], bar * 2, 0.022), t0)
    for (b, bt, n, ln) in MELODY:
        vel = 0.42 + rng.uniform(-0.05, 0.05)
        if bt == 0:
            vel += 0.05
        place(buf, lead(n + octave, ln * beat, vel), b * bar + bt * beat + rng.uniform(-0.01, 0.015))
    return buf


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    night = compose(66, felt_piano, felt_piano, 0, True, 7)
    write("bgm_night", reverb(night, 0.32), 0.62)
    print("night ok", len(night) / SR)
    day = compose(84, music_box, pluck_bass, 12, False, 9)
    write("bgm_day", reverb(day, 0.22), 0.55)
    print("day ok", len(day) / SR)


if __name__ == "__main__":
    main()
