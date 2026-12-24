"""Makes this level's own sounds (all synthesised here, nothing borrowed). Run: python sounds.py [names]"""
import subprocess
import sys
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

SR = 44100
OUT = Path(__file__).parent / "audio"
rng = np.random.default_rng(11)


def t(s): return np.arange(int(SR * s)) / SR
def noise(s): return rng.normal(size=int(SR * s))
def band(x, lo, hi, o=2): return sosfilt(butter(o, (lo, hi), "bandpass", fs=SR, output="sos"), x)
def low(x, f, o=2): return sosfilt(butter(o, f, "lowpass", fs=SR, output="sos"), x)
def slow(s, rate, lo, hi):
    n = max(4, int(s * rate) + 3); k = rng.uniform(lo, hi, n); k[-1] = k[0]
    x = np.linspace(0, n - 1, int(SR * s)); i = np.minimum(x.astype(int), n - 2); f = x - i; f = f * f * (3 - 2 * f); return k[i] * (1 - f) + k[i + 1] * f
def room(x, s=2.2, wet=0.35, dark=3000):
    ir = low(noise(s), dark) * np.exp(-t(s) * 5.5 / s); y = fftconvolve(x, ir); y *= np.abs(x).max() / (np.abs(y).max() + 1e-9); return np.pad(x, (0, len(y) - len(x))) * (1 - wet) + y * wet
def seamless(x, s=1.5):
    n = int(SR * s); f = np.linspace(0, 1, n); y = x[:-n].copy(); y[:n] = y[:n] * np.sqrt(f) + x[-n:] * np.sqrt(1 - f); return y
def fade(x, a=0.01, b=0.05):
    x = x.copy(); n, m = int(SR * a), int(SR * b); x[:n] *= np.linspace(0, 1, n); x[-m:] *= np.linspace(1, 0, m); return x
def glide(points, s):
    f = np.interp(t(s), *zip(*points)); return 2 * np.pi * np.cumsum(f) / SR
def voice(points, s, rough=0.0, tilt=(1, .6, .45, .3, .2, .12, .07)):
    p = glide(points, s) + rough * low(noise(s), 90) * 6; return sum(a * np.sin(p * (k + 1)) for k, a in enumerate(tilt))
def put(x, y, at):
    i = int(at * SR); n = min(len(y), len(x) - i); x[i:i + n] += y[:n]
def save(name, x, peak=0.7, channels=1, q=4):
    x = np.asarray(x); x = x / np.abs(x).max() * peak; OUT.mkdir(exist_ok=True)
    p = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(channels), "-i", "-", "-c:a", "libvorbis", "-q:a", str(q), str(OUT / f"{name}.ogg")], stdin=subprocess.PIPE)
    p.communicate(x.astype(np.float32).tobytes()); print(name, round(len(x) / SR, 1), "s")


def wind():
    s = 22.0; g = slow(s, 0.35, 0.25, 1.0); save("wind", seamless(low(noise(s), 420) * g + 0.35 * band(noise(s), 500, 1500) * g ** 2 + 0.10 * band(noise(s), 2500, 7000) * slow(s, 1.1, 0.0, 1.0) ** 2, 2.5), 0.6)

def surf():
    s = 30.0; x = 0.12 * low(noise(s), 500)
    for at in (0.5, 7.4, 13.9, 21.6):    # draw, break, run up, hiss back
        q = t(7.0); env = np.interp(q, [0, 1.6, 2.1, 3.4, 7.0], [0, 0.25, 1, 0.45, 0]); put(x, (low(noise(7.0), 900) + 0.5 * band(noise(7.0), 900, 4200) * np.interp(q, [0, 2, 2.6, 5.5, 7], [0, 0.4, 1, 0.55, 0])) * env * rng.uniform(0.7, 1.0), at)
    save("surf", seamless(x, 1.5))

def gulls():
    def cry(f, n, gap):
        x = np.zeros(int(SR * (n * gap + 1.0)))
        for i in range(n):
            d = 0.42 - 0.02 * i; k = f * (1.0 - 0.02 * i); y = voice([(0, k * 0.72), (0.06, k * 1.18), (0.2, k), (d, k * 0.66)], d, 0.02) * np.interp(t(d), [0, 0.03, 0.2, d], [0, 1, 0.8, 0]) + 0.05 * band(noise(d), 1500, 5000) * np.sin(np.pi * t(d) / d); put(x, band(y, 700, 6000), i * gap)
        return room(x, 1.6, 0.25, 4000)
    save("gull_1", cry(1150, 5, 0.36), 0.6); save("gull_2", cry(980, 2, 0.7), 0.6); save("gull_3", cry(1300, 8, 0.24), 0.55)
    s = 8.0; x = np.zeros(int(SR * s))
    for _ in range(38): y = cry(rng.uniform(850, 1450), rng.integers(1, 5), rng.uniform(0.2, 0.4)) * rng.uniform(0.1, 0.7); put(x, y, rng.uniform(0, 4.6))
    put(x, band(noise(6), 200, 1800) * np.interp(t(6), [0, 0.5, 2.5, 6], [0, 1, 0.5, 0]) * (0.6 + 0.4 * np.sin(t(6) * 60)) * 0.5, 0); save("gulls_up", fade(x, 0.05, 1.0))

def larks():
    s = 40.0; x = np.zeros(int(SR * s))
    for start in (1.0, 16.0, 27.0):
        at = start; end = start + rng.uniform(8, 11)
        while at < end:
            d = rng.uniform(0.03, 0.1); f = rng.uniform(2600, 5200); f1 = f * rng.uniform(0.8, 1.25); n = rng.integers(1, 5); g = rng.uniform(0.25, 1.0) * np.sin(np.pi * (at - start) / (end - start)) ** 0.5
            for i in range(n): put(x, np.sin(glide([(0, f), (d, f1)], d)) * np.sin(np.pi * t(d) / d) * g, at); at += d * 1.25
            at += rng.uniform(0, 0.06)
    save("larks", room(x, 1.2, 0.3, 6000)[:int(s * SR)], 0.4)

def puffin():
    s = 1.3; x = voice([(0, 130), (0.3, 175), (0.8, 150), (1.3, 95)], s, 0.05, (1, .9, .7, .5, .4, .3, .2)) * np.interp(t(s), [0, 0.15, 0.7, 1.3], [0, 1, .8, 0]) * (0.6 + 0.4 * np.sin(t(s) * 2 * np.pi * 19)); save("puffin", fade(band(x, 120, 2500)), 0.5)

def sigh():
    s = 13.0; e = np.interp(t(s), [0, 1.2, 5, 10, 13], [0, 0.8, 1, 0.4, 0]); x = (band(noise(s), 70, 420) + 0.6 * band(noise(s), 400, 1600) * e + 0.5 * band(noise(s), 150, 172, 1) * 2) * e * slow(s, 1.0, 0.75, 1.0); p = glide([(0, 58), (4, 66), (13, 47)], s); save("sigh", room(x + 0.5 * np.sin(p) * e + 0.2 * np.sin(p * 2) * e, 3.0, 0.4), 0.75)
    a = 1.7; y = t(a); x = band(noise(a), 200, 2600) * np.interp(y, [0, 1.0, 1.4, 1.7], [0, 0.35, 0.5, 0]); b = 2.4; z = t(b); boom = (low(noise(b), 1500) * np.exp(-z * 3.4) + 0.8 * voice([(0, 210), (0.18, 95), (2.4, 38)], b, 0.06) * np.exp(-z * 2.6)); save("sneeze", room(np.concatenate([x * 0.6, np.zeros(int(0.12 * SR)), boom]), 3.0, 0.35), 0.9)

def turning():
    s = 19.0; e = np.interp(t(s), [0, 2.5, 12, 19], [0, 1, 0.8, 0]); x = low(noise(s), 70) * 3 * e + 0.5 * band(noise(s), 90, 380) * e * slow(s, 3, 0.2, 1.0)
    for f, g in ((36.7, 1.0), (55, .7), (73.4, .55), (110, .32), (146.8, .2)): x += g * np.sin(2 * np.pi * f * t(s) + 0.6 * np.sin(t(s) * 0.7 + f)) * e * np.interp(t(s), [0, 4, 9, 19], [0.2, 0.6, 1, 0.5])
    for _ in range(40): d = 0.25; put(x, band(noise(d), 200, 1800) * np.exp(-t(d) * 30) * rng.uniform(0.3, 1.2), rng.uniform(2, 15))
    save("turning", room(x, 3.5, 0.35, 2000), 0.85)

def small():
    s = 3.2; x = sum(a * np.sin(2 * np.pi * 523.25 * r * t(s)) * np.exp(-t(s) * d) for r, a, d in ((1, 1, 1.4), (2.0, .5, 2.2), (2.76, .35, 3.0), (5.4, .2, 5.0), (8.9, .1, 8.0))); save("chime", room(fade(x, 0.002, 0.3), 3.0, 0.4, 6000), 0.6)
    s = 6.0; f = slow(s, 1.5, 0.8, 1.2); p = 2 * np.pi * np.cumsum(118 * f) / SR; x = np.sign(np.sin(p)) * 0.25 + np.sin(p) * 0.6; x = band(x, 90, 1400) * slow(s, 5, 0.3, 1.0) + 0.6 * band(noise(s), 300, 2500) * slow(s, 7, 0.1, 1.0); save("kite", seamless(x, 0.8), 0.5)
    s = 0.9; save("flap", fade(low(noise(s), 1800) * sum(np.exp(-((t(s) - c) / 0.03) ** 2) * g for c, g in ((.05, 1), (.16, .8), (.29, .9), (.45, .5), (.62, .3)))), 0.6)
    s = 2.6; x = np.zeros(int(SR * s))
    for i in range(13): d = 0.09; put(x, (band(noise(d), 900, 4500) + np.sin(2 * np.pi * 1480 * t(d)) * 0.7 + np.sin(2 * np.pi * 2310 * t(d)) * 0.4) * np.exp(-t(d) * 60), 0.1 + 0.18 * i + rng.uniform(0, 0.02))
    x += voice([(0, 85), (1.3, 105), (2.6, 80)], s, 0.08) * 0.12 * np.sin(np.pi * t(s) / s); save("winch", room(x, 0.8, 0.2), 0.6)
    s = 3.4; e = np.interp(t(s), [0, .12, 2.6, 3.4], [0, 1, .95, 0]); save("horn", room(sum(voice([(0, f * .97), (.2, f), (3.4, f * .985)], s, .01) for f in (147, 185, 220)) * e, 3.5, .45, 2500), 0.7)
    s = 8.0; e = 0.75 + 0.25 * np.sin(2 * np.pi * 5.5 * t(s)); x = voice([(0, 46), (4, 48), (8, 46)], s, .15) * e + .7 * band(noise(s), 200, 1500) * e * slow(s, 6, .3, 1) + .25 * band(noise(s), 2500, 6000) * slow(s, 9, 0, 1) ** 3; save("drill", seamless(x, 1.0), 0.6)

def morning():
    """The level's one piece of music: played when she has turned, and when you first look down from the lip."""
    s = 62.0; L_, R_ = np.zeros(int(SR * s)), np.zeros(int(SR * s)); D = 146.83; n = lambda k: D * 2 ** (k / 12)
    def pad(k, at, d, g, pan):
        q = t(d); e = np.interp(q, [0, d * .35, d * .7, d], [0, 1, .8, 0]); x = sum(a * np.sin(2 * np.pi * n(k) * m * det * q + ph) for m, a in ((1, 1), (2, .35), (3, .14), (4, .05)) for det, ph in ((.9985, 0), (1.0015, 2.0))) * e * g; put(L_, x * (1 - pan), at); put(R_, x * pan, at)
    def pluck(k, at, g, pan):
        d = 4.5; q = t(d); x = sum(a * np.sin(2 * np.pi * n(k) * m * q) * np.exp(-q * (1.1 + m * .7)) for m, a in ((1, 1), (2, .42), (3, .2), (4, .12), (6, .05))) * np.minimum(q / .004, 1) * g; put(L_, x * (1 - pan), at); put(R_, x * pan, at)
    chords = [(0, 7, 16, 21), (-5, 7, 14, 19), (-3, 4, 12, 19), (-7, 5, 14, 21), (0, 7, 16, 23), (5, 9, 16, 24), (-3, 4, 14, 19), (-5, 7, 14, 23), (0, 7, 16, 26)]
    for i, c in enumerate(chords):
        for j, k in enumerate(c): pad(k, i * 6.4, 9.5, .16 if j else .24, .3 + .13 * j)
    tune = [(28, 6), (31, 7.6), (33, 8.4), (31, 11), (28, 14), (26, 15.6), (24, 17.2), (26, 20), (28, 25.6), (31, 27.2), (35, 28.8), (33, 31.5), (31, 34), (28, 36.4), (33, 38.4), (31, 41), (28, 43.4), (26, 45.8), (28, 51.5), (31, 53)]
    for k, at in tune: pluck(k, at, .30, .56)
    for i in range(110): at = 3 + i * .5; c = chords[min(int(at / 6.4), 8)]; pluck(c[(i * 3) % 4] + 12, at + rng.uniform(-.01, .01), .07 * np.interp(at, [3, 20, 45, 58], [.4, 1, 1, .2]), .35 + .3 * (i % 2))
    a, b = room(L_, 4.0, .4, 4500), room(R_, 4.0, .4, 4500); save("morning", np.stack([fade(a, .5, 4), fade(b, .5, 4)], 1), 0.6, 2, 5)


ALL = [wind, surf, gulls, larks, puffin, sigh, turning, small, morning]
for f in ALL:
    if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]: f()
