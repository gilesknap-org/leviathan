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


# ---- the rest ----------------------------------------------------------

def squeal():
    s = 2.6; t = t_(s); x = np.zeros(len(t))
    for k in range(6):
        a = k * 0.4 + 0.05 * R.random(); d = 0.34; u = t_(d); f = 720 + 260 * np.sin(u * 9 + k) + 180 * u / d; ph = 2 * np.pi * np.cumsum(f * (1 + 0.02 * R.normal(size=len(u)))) / SR; put(x, (np.sin(ph) + 0.5 * np.sin(2.03 * ph) + 0.4 * np.sin(3.1 * ph)) * np.sin(np.pi * u / d) ** 0.6 * 0.3, a); put(x, lp(R.normal(size=len(u)), 300) * np.exp(-u * 18) * 2.2, a + 0.3)
    return room(x, 0.5, 2.2, 2500)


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


def piano():
    t = t_(2.2); f = 440.0; x = sum(np.sin(2 * np.pi * f * k * math.sqrt(1 + 0.0007 * k * k) * t * q) / k ** 1.2 * np.exp(-t * (1.4 + 0.7 * k)) for k in range(1, 9) for q in (1, 1.0035)); return room((x * 0.2 + lp(R.normal(size=len(t)), 900) * np.exp(-t * 90) * 0.4) * env(len(t), 0.002, 0.3), 0.12, 0.5)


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


ALL = dict(carousel=carousel, sun_squeal=squeal, bell=ding, firework=firework, haldie_hello=lambda: talk(HELLO), haldie_laugh=lambda: talk(LAUGH), piano=piano, shutter=shutter, slide=slide, needle=needle, applause=applause)

if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for name in sys.argv[1:] or ALL:
        x = np.asarray(ALL[name](), float); x = x / max(np.abs(x).max(), 1e-9) * 0.82
        # Written in pieces: libsndfile's Vorbis encoder overflows its stack on long blocks
        with sf.SoundFile(OUT / f"{name}.ogg", "w", SR, 1, format="OGG", subtype="VORBIS") as f:
            for i in range(0, len(x), 8192):
                f.write(x[i:i + 8192].astype(np.float32))
        print(f"{name:14s} {len(x) / SR:5.1f} s  rms {20 * math.log10(np.sqrt((x ** 2).mean()) + 1e-9):6.1f} dB")
