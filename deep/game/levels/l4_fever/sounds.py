"""Makes this level's own sounds, all synthesised here. Run with deep/tools/world/.tools/venv/bin/python."""
import subprocess
from pathlib import Path

import numpy as np
from numpy import exp, pi, sin
from scipy.signal import butter, fftconvolve, sosfilt

SR = 44100
OUT = Path(__file__).resolve().parent / "audio"
rng = np.random.default_rng(44)


def t(sec): return np.arange(int(SR * sec)) / SR
def noise(sec): return rng.normal(size=int(SR * sec))
def band(x, lo, hi, order=2): return sosfilt(butter(order, (lo, hi), "bandpass", fs=SR, output="sos"), x)
def low(x, f, order=2): return sosfilt(butter(order, f, "lowpass", fs=SR, output="sos"), x)
def slow(sec, rate, lo, hi):
    """Smooth random control signal."""
    n = max(4, int(sec * rate) + 3)
    k = rng.uniform(lo, hi, n); k[-1] = k[0]
    return np.interp(np.linspace(0, n - 1, int(SR * sec)), np.arange(n), k)
def room(x, sec=2.2, wet=0.4, dark=2600):
    ir = low(noise(sec), dark) * np.exp(-t(sec) * 5.5 / sec)
    y = fftconvolve(np.pad(x, (0, len(ir))), ir)[:len(x) + len(ir)]
    y *= np.abs(x).max() / (np.abs(y).max() + 1e-9)
    return np.pad(x, (0, len(ir))) * (1 - wet) + y * wet
def seamless(x, sec=1.5):
    n = int(SR * sec); f = np.linspace(0, 1, n)
    y = x[:-n].copy(); y[:n] = y[:n] * np.sqrt(f) + x[-n:] * np.sqrt(1 - f)
    return y
def fade(x, a=0.01, b=0.05):
    x = x.copy(); n, m = int(SR * a), int(SR * b); x[:n] *= np.linspace(0, 1, n); x[-m:] *= np.linspace(1, 0, m); return x
def save(name, x, peak=0.7):
    x = x / np.abs(x).max() * peak
    p = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", str(OUT / f"{name}.ogg")], stdin=subprocess.PIPE)
    p.communicate(x.astype(np.float32).tobytes()); print(name, round(len(x) / SR, 1), "s")


def put(x, y, at, gain=1.0):
    i = int(at * SR); y = y[:max(0, len(x) - i)]; x[i:i + len(y)] += y * gain


def squelch(d, f=300, wet=1.0):
    q = t(d); w = np.cumsum(f * (1 + 0.8 * sin(2 * pi * slow(d, 14, 2, 9) * q)) / SR)
    return (0.6 * sin(2 * pi * w) + wet * band(noise(d), f, f * 5)) * slow(d, 26, 0, 1) ** 2 * sin(pi * q / d) ** 0.7


def main():
    s = 14.0      # wind in a wet throat: broad air with two moving formants
    x = band(noise(s), 70, 420) * slow(s, 0.8, 0.6, 1) + 0.7 * band(noise(s), 420, 640, 1) * slow(s, 0.9, 0.1, 1) + 0.35 * band(noise(s), 1500, 3600) * slow(s, 1.3, 0.1, 1)
    save("wind", seamless(x))
    for name, up in (("breath_in", True), ("breath_out", False)):
        s = 6.0; q = t(s) / s; env = (sin(pi * q ** (1.5 if up else 0.6))) ** 1.4
        x = band(noise(s), 160, 900) * env + 0.5 * band(noise(s), 700, 2400) * env ** 2
        f = 46 + (14 if up else -10) * q; x += 1.6 * sin(2 * pi * np.cumsum(f) / SR) * env * slow(s, 5, .5, 1) + 0.5 * sin(2 * pi * np.cumsum(f * 2.02) / SR) * env * slow(s, 7, 0, 1)
        save(name, room(fade(x, .1, .4), 3.2, 0.4, 1600), 0.8)
    s = 12.0; x = 0.8 * band(noise(s), 60, 260) * slow(s, 2, .4, 1) + 0.25 * band(noise(s), 300, 1300) * slow(s, 5, 0, 1) ** 2      # blood running
    for _ in range(46):
        put(x, squelch(rng.uniform(.08, .3), rng.uniform(140, 420), .3), rng.uniform(0, s - .4), rng.uniform(.05, .3))
    save("blood", seamless(x))
    s = 1.8; x = squelch(s, 120, .8) + 0.8 * low(noise(s), 160) * sin(pi * t(s) / s); save("valve", room(fade(x, .05, .3), 1.4, .3), .75)
    s = 2.4; x = np.zeros(int(SR * s))
    for i in range(9):
        put(x, squelch(rng.uniform(.2, .5), rng.uniform(160, 500)), i * .2 + rng.uniform(0, .1), 1 - i * .07)
    save("node_open", room(fade(x, .01, .3), 2.0, .35), .8)
    # The cure: a held chord of soft voices that opens upwards, over a long falling sigh
    s = 7.0; q = t(s); x = np.zeros(len(q))
    for i, f in enumerate((110, 164.8, 220, 277.2, 329.6, 440, 554.4)):
        env = np.clip((q - i * .28) / 1.4, 0, 1) * exp(-np.clip(q - 3.2, 0, None) * .8)
        vib = 1 + .004 * sin(2 * pi * (4.6 + .2 * i) * q + i); ph = 2 * pi * np.cumsum(f * vib) / SR
        x += env * (sin(ph) + .35 * sin(2 * ph + 1) + .12 * sin(3 * ph)) / (1 + i * .35)
    x += 1.2 * band(noise(s), 200, 1500) * exp(-q * .9) * np.clip(q / .3, 0, 1); save("cure", room(fade(x, .02, .6), 3.4, .45, 3400), .8)
    # The rig: turning steel, a diesel pulse, teeth
    s = 9.0; q = t(s); beat = 0.5 + 0.5 * np.sign(sin(2 * pi * 11.0 * q)) * .6
    x = low(noise(s), 190) * 2.2 * (0.6 + .4 * beat) + sum(sin(2 * pi * f * q + p) * a for f, p, a in ((44, 0, .9), (88, 1, .6), (132.5, 2, .4), (221, 1, .15))) * slow(s, 6, .7, 1)
    x += 0.5 * band(noise(s), 900, 4200) * slow(s, 16, 0, 1) ** 3 + .25 * band(noise(s), 2400, 2700, 1) * slow(s, 3, 0, 1); save("rig", seamless(np.tanh(x * .8)))
    s = 5.0; q = t(s); x = low(noise(s), 90) * 3 * exp(-q * .8) + band(noise(s), 200, 1800) * exp(-q * 1.8) * slow(s, 20, .2, 1)      # the wound closing
    for i in range(14):
        put(x, squelch(rng.uniform(.15, .5), rng.uniform(90, 260)), rng.uniform(0, 3), rng.uniform(.4, 1))
    save("wound", room(fade(x, .02, .6), 2.4, .3, 1500), .9)
    # A small one, somewhere: two rising notes of the wardens' song, half the size
    s = 2.6; q = t(s); f = np.interp(q, [0, .5, .9, 1.5, 2.6], [392, 415, 523, 587, 560]) * (1 + .01 * sin(2 * pi * 6 * q))
    ph = 2 * pi * np.cumsum(f) / SR; x = (sin(ph) + .4 * sin(2.01 * ph) + .15 * band(noise(s), 800, 3000)) * np.interp(q, [0, .2, .7, .85, 1.3, 2.6], [0, 1, .5, .9, .8, 0]); save("infant", room(x, 2.2, .45), .5)

    # The fork: a struck bar, nearly pure, dying slowly, and her answer an octave down
    s = 6.5; q = t(s); x = sin(2 * pi * 220 * q) * exp(-q * .55) + .45 * sin(2 * pi * 220.7 * q) * exp(-q * .5) + .22 * sin(2 * pi * 1378 * q) * exp(-q * 5) + .5 * band(noise(s), 1500, 6000) * exp(-q * 70)
    x += .55 * sin(2 * pi * 110 * q + .3 * sin(2 * pi * 4.4 * q)) * np.interp(q, [0, 1.4, 2.6, 5, 6.5], [0, 0, 1, .7, 0]); save("fork", room(fade(x, .002, .8), 3.4, .35, 4200), .7)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True); main()
