"""Every sound the Heights make for themselves, synthesised: fairground organ, dance band, gulls, bells. `python sounds.py` writes audio/*.ogg.
"I Do Like to Be Beside the Seaside" is by John A. Glover-Kind, 1907 (died 1918); the arrangement is ours. Everything else is original."""
import math
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

SR = 44100
OUT = Path(__file__).resolve().parent / "audio"
R = np.random.default_rng(1907)


def t_(s):
    return np.arange(int(s * SR)) / SR


def hz(n):
    """Semitones from middle C."""
    return 261.63 * 2 ** (n / 12)


def env(n, a=0.005, r=0.05):
    e = np.ones(n); i, j = min(int(a * SR), n), min(int(r * SR), n); e[:i] *= np.linspace(0, 1, i); e[n - j:] *= np.linspace(1, 0, j); return e


def lp(x, f):
    """One-pole low pass through the FFT, good enough for wood and air."""
    X = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR); return np.fft.irfft(X / np.sqrt(1 + (q / f) ** 4), len(x))


def hp(x, f):
    X = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR); return np.fft.irfft(X * (q / f) ** 2 / (1 + (q / f) ** 2), len(x))


def bp(x, f, w):
    X = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR); return np.fft.irfft(X * np.exp(-((q - f) / w) ** 2), len(x))


def room(x, wet=0.2, long=0.7, dark=3500):
    n = int(long * SR); ir = R.normal(size=n) * np.exp(-np.arange(n) / SR * 6.5 / long); ir = lp(ir, dark); ir /= np.sqrt((ir ** 2).sum()); y = np.zeros(len(x) + n); m = len(y); size = 2 ** math.ceil(math.log2(m)); y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:m]; y[:len(x)] *= 1; out = y * wet; out[:len(x)] += x; return out


def put(buf, x, at, gain=1.0):
    i = int(at * SR); n = min(len(x), len(buf) - i)
    if n > 0:
        buf[i:i + n] += x[:n] * gain


# ---- voices ------------------------------------------------------------

def organ(n, s, chiff=0.03):
    """Fairground pipe: odd-ish harmonics, a puff at the start, a little tremulant."""
    t = t_(s); f = hz(n); v = 1 + 0.004 * np.sin(2 * np.pi * 6.1 * t); ph = 2 * np.pi * np.cumsum(f * v) / SR
    x = sum(a * np.sin(k * ph + k) for k, a in ((1, 1), (2, 0.55), (3, 0.38), (4, 0.2), (6, 0.12), (8, 0.07)) if f * k < 15000); return (x + chiff * bp(R.normal(size=len(t)), min(f * 3, 9000), 600) * np.exp(-t * 40) * 6) * env(len(t), 0.012, 0.03) * 0.3


def clarinet(n, s, v=5.4):
    t = t_(s); f = hz(n); ph = 2 * np.pi * np.cumsum(f * (1 + 0.006 * np.sin(2 * np.pi * v * t) * np.clip(t * 4, 0, 1))) / SR; x = sum(np.sin(k * ph) / k ** 1.25 for k in (1, 3, 5, 7, 9) if f * k < 12000) + 0.12 * np.sin(2 * ph); return x * env(len(t), 0.03, 0.06) * 0.35


def tuba(n, s):
    t = t_(s); f = hz(n); return sum(np.sin(2 * np.pi * f * k * t) * a for k, a in ((1, 1), (2, 0.6), (3, 0.35), (4, 0.18), (5, 0.08))) * env(len(t), 0.02, 0.09) * np.exp(-t * 2.2) * 0.5


def banjo(n, s=0.5):
    t = t_(s); f = hz(n); return sum(np.sin(2 * np.pi * f * k * t) * np.exp(-t * (7 + 3 * k)) / k ** 0.8 for k in range(1, 9) if f * k < 14000) * env(len(t), 0.002, 0.03) * 0.3


def bell(f, s=2.0, parts=((1, 1, 1.6), (2.0, 0.6, 2.4), (2.76, 0.5, 3.5), (5.4, 0.3, 6), (8.9, 0.15, 10))):
    t = t_(s); return sum(np.sin(2 * np.pi * f * k * t) * a * np.exp(-t * d) for k, a, d in parts if f * k < 18000) * env(len(t), 0.001, 0.1) * 0.4


def glock(n, s=0.9):
    return bell(hz(n), s, ((1, 1, 4), (2.76, 0.35, 8), (5.4, 0.15, 14)))


def snare(s=0.12):
    t = t_(s); return (hp(R.normal(size=len(t)), 1500) * np.exp(-t * 34) + np.sin(2 * np.pi * 190 * t) * np.exp(-t * 40)) * 0.25


def drum(s=0.35):
    t = t_(s); return np.sin(2 * np.pi * (58 * t + 14 * (1 - np.exp(-t * 28)))) * np.exp(-t * 11) * 0.8


def cymbal(s=0.5):
    t = t_(s); return hp(R.normal(size=len(t)), 5200) * np.exp(-t * 9) * 0.14


# ---- tunes: (semitone from middle C or None, beats) -------------------------------------------------

# Chorus of the seaside song, in G, 6/8 felt in two; our own reading of the melody. 1 beat = a quaver
SEASIDE = [(7, 2), (7, 1), (9, 2), (7, 1), (4, 3), (0, 3), (2, 2), (4, 1), (5, 2), (4, 1), (2, 6), (7, 2), (7, 1), (9, 2), (7, 1), (5, 3), (2, 3), (4, 2), (5, 1), (7, 2), (5, 1), (4, 6),
    (7, 2), (7, 1), (9, 2), (7, 1), (12, 3), (9, 3), (11, 2), (12, 1), (14, 2), (12, 1), (9, 6), (12, 2), (11, 1), (9, 2), (7, 1), (4, 3), (7, 3), (9, 2), (7, 1), (4, 2), (2, 1), (0, 6)]
# Haldie's jingle: ours. Eight bars of cheerful bullying in 2/4; 1 beat = a quaver
JINGLE = [(12, 1), (12, 1), (7, 1), (7, 1), (9, 1), (11, 1), (12, 2), (14, 1), (14, 1), (11, 1), (7, 1), (12, 3), (None, 1), (16, 1), (16, 1), (12, 1), (12, 1), (14, 1), (16, 1), (17, 2), (16, 1), (14, 1), (12, 1), (11, 1), (12, 2), (12, 2)]
JCH = [0, 0, 7, 0, 0, 5, 7, 0]
# The promenade: ours. A slow foxtrot that nobody is dancing to
PROM = [(4, 3), (5, 1), (7, 4), (9, 3), (7, 1), (4, 4), (2, 3), (4, 1), (5, 4), (7, 3), (5, 1), (2, 4), (4, 3), (5, 1), (7, 4), (12, 3), (11, 1), (9, 4), (7, 2), (5, 2), (4, 2), (2, 2), (0, 6), (None, 2)]
PCH = [(0, "M"), (9, "m"), (2, "m"), (7, "M"), (0, "M"), (5, "M"), (7, "M"), (0, "M")]


def tune(notes, beat, voice, up=0, gap=0.92):
    long = sum(b for _, b in notes) * beat; buf = np.zeros(int((long + 1.0) * SR)); at = 0
    for n, b in notes:
        if n is not None:
            put(buf, voice(n + up, b * beat * gap), at)
        at += b * beat
    return buf, long


def loop(buf, long):
    """Fold the tail on to the start, so it goes round without a seam."""
    n = int(long * SR); out = buf[:n].copy(); tail = buf[n:2 * n]; out[:len(tail)] += tail; return out


def carousel():
    beat = 0.19; m, long = tune(SEASIDE, beat, lambda n, s: organ(n, s) + 0.5 * organ(n + 12, s), 5); bars = int(long / beat / 6)
    for b in range(bars):
        root = [0, 0, 7, 7, 0, 7, 7, 0, 0, 5, 7, 5, 0, 0, 7, 0][b % 16] + 5
        for k in range(2):
            at = (b * 6 + k * 3) * beat; put(m, organ(root - 24 + (7 if k else 0), beat * 1.6), at, 0.9); put(m, drum(), at, 0.5)
            for q in (1, 2):
                [put(m, organ(root - 12 + i, beat * 0.6), at + q * beat, 0.28) for i in (0, 4, 7)]; put(m, snare(), at + q * beat, 0.35)
        put(m, glock(root + 12), b * 6 * beat, 0.25)
    return loop(room(m, 0.14, 0.5), long)


def wheel_organ():
    beat = 0.27; m, long = tune(SEASIDE, beat, lambda n, s: organ(n, s), 0)
    for b in range(int(long / beat / 6)):
        root = [0, 0, 7, 7, 0, 7, 7, 0, 0, 5, 7, 5, 0, 0, 7, 0][b % 16]
        put(m, organ(root - 24, beat * 2.6), b * 6 * beat, 0.8); [put(m, organ(root - 12 + i, beat * 1.8), (b * 6 + 3) * beat, 0.3) for i in (0, 4, 7)]
    return loop(room(m, 0.22, 0.9), long)


def jingle():
    beat = 0.17; m, long = tune(JINGLE * 2, beat, lambda n, s: organ(n, s) + 0.35 * glock(n + 12, s))
    for b in range(16):
        r = JCH[b % 8]; at = b * 4 * beat
        put(m, tuba(r - 24, beat * 1.8), at); put(m, tuba(r - 17, beat * 1.8), at + 2 * beat); put(m, drum(), at); put(m, drum(), at + 2 * beat, 0.7)
        for q in (1, 3):
            [put(m, banjo(r + i), at + q * beat, 0.5) for i in (0, 4, 7)]; put(m, snare(), at + q * beat, 0.9)
        put(m, cymbal(), at, 0.6)
        if b % 4 == 3:
            [put(m, snare(0.09), at + (2 + k / 2) * beat, 0.5) for k in range(4)]
    return loop(room(m, 0.12, 0.45), long)


def promenade():
    beat = 0.33; m, long = tune(PROM, beat, clarinet, 0); n2 = np.zeros(int((2 * long + 1.5) * SR)); put(n2, m, 0); h, _ = tune(PROM, beat, lambda n, s: clarinet(n, s, 4.8), 0); put(n2, m, long); put(n2, h, long, 0.0)
    v, _ = tune([(None if n is None else n + (4 if n % 12 in (0, 5, 7) else 3), b) for n, b in PROM], beat, lambda n, s: clarinet(n, s, 6.0)); put(n2, v, long, 0.5)
    for b in range(16):
        r, q = PCH[b % 8]; at = b * 8 * beat * (long / beat / 64); third = 4 if q == "M" else 3
        for k in range(4):
            c = at + k * 2 * beat
            if k % 2 == 0:
                put(n2, tuba(r - 24 + (7 if k else 0) - (12 if r > 6 else 0), beat * 1.7), c, 0.8)
            else:
                [put(n2, banjo(r + i, 0.35), c, 0.42) for i in (0, third, 7)]
            put(n2, hp(R.normal(size=int(0.09 * SR)), 5000) * np.linspace(1, 0, int(0.09 * SR)) ** 2 * 0.05, c)
    x = loop(room(n2, 0.3, 1.3), 2 * long); x = hp(lp(x, 3200), 380); x = np.tanh(x * 1.7) * 0.6                  # through a horn on a pole
    return x + 0.004 * hp(R.normal(size=len(x)), 2500)


# ---- the rest ----------------------------------------------------------

def squeal():
    s = 2.6; t = t_(s); x = np.zeros(len(t))
    for k in range(6):
        a = k * 0.4 + 0.05 * R.random(); d = 0.34; u = t_(d); f = 720 + 260 * np.sin(u * 9 + k) + 180 * u / d; ph = 2 * np.pi * np.cumsum(f * (1 + 0.02 * R.normal(size=len(u)))) / SR; put(x, (np.sin(ph) + 0.5 * np.sin(2.03 * ph) + 0.4 * np.sin(3.1 * ph)) * np.sin(np.pi * u / d) ** 0.6 * 0.3, a); put(x, lp(R.normal(size=len(u)), 300) * np.exp(-u * 18) * 2.2, a + 0.3)
    return room(x, 0.5, 2.2, 2500)


def coin():
    x = np.zeros(int(0.9 * SR)); [put(x, bell(f, 0.8, ((1, 1, 9), (2.3, 0.6, 14), (3.9, 0.4, 20))), a, g) for f, a, g in ((2350, 0, 1), (3150, 0.07, 0.9))]; return x


def tap():
    t = t_(0.12); return (np.sin(2 * np.pi * 1450 * t) * np.exp(-t * 90) + np.sin(2 * np.pi * 620 * t) * np.exp(-t * 60) + hp(R.normal(size=len(t)), 3000) * np.exp(-t * 300) * 0.5) * 0.6


def cup():
    x = np.zeros(int(1.0 * SR)); [put(x, tap() * g, a) for a, g in ((0, 0.6), (0.09, 0.45), (0.16, 0.3), (0.21, 0.2))]; put(x, glock(19), 0.3, 0.8); put(x, glock(24), 0.42, 0.9); return room(x, 0.15, 0.3)


def cabinet():
    x = np.zeros(int(0.7 * SR))
    for k, n in enumerate((12, 19, 24, 16, 28)):
        u = t_(0.09); put(x, np.sign(np.sin(2 * np.pi * hz(n) * u)) * env(len(u), 0.002, 0.03) * 0.2, k * 0.075)
    return lp(x, 6000)


def tannoy():
    x = np.zeros(int(2.4 * SR)); [put(x, bell(hz(n), 1.6, ((1, 1, 3), (2, 0.3, 5), (3, 0.15, 7))), k * 0.36, 0.8) for k, n in enumerate((7, 11, 14, 19))]; return np.tanh(hp(lp(room(x, 0.35, 1.2), 3500), 400) * 1.6) * 0.7


def ding():
    return room(bell(1180, 2.2, ((1, 1, 2.2), (2.01, 0.7, 3), (2.95, 0.55, 4), (4.3, 0.3, 7), (6.2, 0.2, 10))), 0.12, 0.5)


def firework():
    x = np.zeros(int(3.0 * SR)); u = t_(0.7); f = 900 + 1700 * (u / 0.7) ** 1.4; put(x, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.linspace(0.1, 0.4, len(u)) * 0.35, 0); u = t_(1.0); put(x, lp(R.normal(size=len(u)), 700) * np.exp(-u * 6) * 5, 0.72)
    for _ in range(70):
        v = t_(0.03); put(x, hp(R.normal(size=len(v)), 2500) * np.exp(-v * 160) * R.uniform(0.1, 0.5), 0.95 + R.exponential(0.45))
    return room(x, 0.35, 1.4)


def talk(notes, rough=0.2, speed=1.0, down=1.0):
    """Haldie's voice box: a buzzer through a moving formant. Not words; you only think so."""
    out = np.zeros(int((sum(d for *_, d in notes) / speed + 0.6) * SR)); at = 0
    for n, f1, f2, d in notes:
        d /= speed; u = t_(d); f = hz(n) * down * (1 + 0.03 * np.sin(2 * np.pi * 7 * u)); ph = np.cumsum(f) / SR; x = 2 * (ph % 1) - 1; k = 0.5 - 0.5 * np.cos(np.pi * u / d); y = bp(x, f1, 170) * (1 - k) + bp(x, f1 * 1.25, 170) * k + 0.8 * (bp(x, f2, 240) * (1 - k) + bp(x, f2 * 0.8, 240) * k) + 0.25 * bp(x, 2600, 350); y += rough * bp(R.normal(size=len(u)), 1800, 700) * 0.4; put(out, y * env(len(u), 0.02, 0.05), at); at += d * 0.96
    return np.tanh(room(out, 0.2, 0.6) * 2.4) * 0.6


HELLO = [(-5, 500, 1700, 0.22), (-1, 420, 900, 0.5), (4, 650, 1500, 0.18), (2, 700, 1200, 0.2), (7, 350, 2100, 0.6)]
LAUGH = [(7 - i, 650 - 20 * i, 1300, 0.15) for i in range(9)]


def down():
    x = talk(HELLO, 0.3, 0.8, 0.8); n = len(x); i = np.cumsum(np.linspace(1.0, 0.12, n * 3)); i = i[i < n - 1]; return np.interp(i, np.arange(n), x)


def dizzy():
    x = np.zeros(int(2.2 * SR)); [put(x, glock(R.integers(20, 34), 0.5), k * 0.13 + 0.03 * R.random(), 0.4 + 0.2 * math.sin(k)) for k in range(14)]; u = t_(0.7); put(x, np.sin(2 * np.pi * np.cumsum(260 + 160 * np.exp(-u * 4) * np.cos(2 * np.pi * 9 * u)) / SR) * np.exp(-u * 4) * 0.5, 0); return x


def gulls():
    x = np.zeros(int(14 * SR))
    for at, k, top in ((0.6, 5, 1550), (4.4, 3, 1900), (6.9, 7, 1400), (11.2, 4, 1750)):
        for i in range(k):
            d = 0.34 - 0.02 * i if i else 0.6; u = t_(d); f = top * (0.75 + 0.35 * np.sin(np.pi * (u / d) ** 0.6)) * (1 - 0.015 * i); ph = 2 * np.pi * np.cumsum(f) / SR; put(x, (np.sin(ph) + 0.55 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph)) * (1 + 0.5 * np.sin(2 * np.pi * 62 * u)) * np.sin(np.pi * u / d) ** 0.7 * 0.22, at + (0 if not i else 0.7 + (i - 1) * 0.36), 1 - 0.08 * i)
    x = room(x, 0.4, 1.8)[:14 * SR]; swell = lp(R.normal(size=len(x)), 700) * (0.5 + 0.5 * np.sin(2 * np.pi * t_(14)[:len(x)] / 7)) * 0.16; x = lp(hp(x + swell, 300), 5200)
    for a in np.arange(0.35, 14, 0.7695):                                    # the scratch comes round, 78 to the minute
        v = t_(0.012); put(x, hp(R.normal(size=len(v)), 1800) * np.exp(-v * 380) * 0.35, a)
    n = int(0.05 * SR); x[:n] *= np.linspace(0, 1, n); x[-n:] *= np.linspace(1, 0, n); return x


def piano():
    t = t_(2.2); f = 440.0; x = sum(np.sin(2 * np.pi * f * k * math.sqrt(1 + 0.0007 * k * k) * t * q) / k ** 1.2 * np.exp(-t * (1.4 + 0.7 * k)) for k in range(1, 9) for q in (1, 1.0035)); return room((x * 0.2 + lp(R.normal(size=len(t)), 900) * np.exp(-t * 90) * 0.4) * env(len(t), 0.002, 0.3), 0.12, 0.5)


def duck():
    x = np.zeros(int(0.5 * SR)); put(x, bell(880, 0.45, ((1, 1, 14), (2.7, 0.7, 22), (4.9, 0.5, 30))), 0); u = t_(0.13); f = 420 - 900 * u; put(x, bp(np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)), 1100, 500) * env(len(u), 0.005, 0.05) * 0.8, 0.04); return x


def shutter():
    x = np.zeros(int(0.5 * SR)); [put(x, hp(R.normal(size=int(0.02 * SR)), 1200) * np.exp(-t_(0.02) * 200), a, g) for a, g in ((0, 0.8), (0.05, 0.6))]; u = t_(0.4); put(x, np.sin(2 * np.pi * np.cumsum(3000 + 9000 * u) / SR) * 0.05 * np.exp(-u * 6), 0.08); return x


def slide():
    t = t_(3.2); return bp(R.normal(size=len(t)), 900, 500) * np.sin(np.pi * t / 3.2) ** 0.5 * (1 + 0.4 * np.sin(2 * np.pi * (2 + 3 * t) * t)) * 0.9


def needle():
    t = t_(1.6); x = bp(R.normal(size=len(t)), 2200, 900) * np.exp(-((t - 0.25) / 0.12) ** 2) * 1.6; ph = 2 * np.pi * np.cumsum(1500 * np.exp(-t * 3)) / SR; return x + np.sin(ph) * 0.25 * np.exp(-t * 3)


def applause():
    """Eleven people, on a record."""
    x = np.zeros(int(3.4 * SR))
    for p in range(11):
        at, f = R.uniform(0, 0.4), R.uniform(900, 1900); gap = R.uniform(0.16, 0.24)
        while at < 2.9:
            v = t_(0.03); put(x, bp(R.normal(size=len(v)), f, 500) * np.exp(-v * 130), at, R.uniform(0.5, 1) * (1 - at / 3.6)); at += gap * R.uniform(0.85, 1.15)
    return room(x, 0.25, 0.8)


ALL = dict(carousel=carousel, wheel_organ=wheel_organ, jingle=jingle, promenade=promenade, sun_squeal=squeal, coin=coin, golf_tap=tap, golf_cup=cup, cabinet=cabinet, tannoy=tannoy, bell=ding, firework=firework, haldie_hello=lambda: talk(HELLO),
    haldie_laugh=lambda: talk(LAUGH), haldie_down=down, haldie_dizzy=dizzy, gulls=gulls, piano=piano, duck=duck, shutter=shutter, slide=slide, needle=needle, applause=applause)

if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for name in sys.argv[1:] or ALL:
        x = np.asarray(ALL[name](), float); x = x / max(np.abs(x).max(), 1e-9) * 0.82
        # Written in pieces: libsndfile's Vorbis encoder overflows its stack on long blocks
        with sf.SoundFile(OUT / f"{name}.ogg", "w", SR, 1, format="OGG", subtype="VORBIS") as f:
            for i in range(0, len(x), 8192):
                f.write(x[i:i + 8192].astype(np.float32))
        print(f"{name:14s} {len(x) / SR:5.1f} s  rms {20 * math.log10(np.sqrt((x ** 2).mean()) + 1e-9):6.1f} dB")
