"""Makes this level's own sounds (all synthesised here, nothing borrowed). Run: python sounds.py, then run.sh import"""
import subprocess
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

SR = 44100
OUT = Path(__file__).parent / "audio"
rng = np.random.default_rng(5)


def t(sec): return np.arange(int(SR * sec)) / SR
def noise(sec): return rng.normal(size=int(SR * sec))
def band(x, lo, hi, order=2): return sosfilt(butter(order, (lo, hi), "bandpass", fs=SR, output="sos"), x)
def low(x, f, order=2): return sosfilt(butter(order, f, "lowpass", fs=SR, output="sos"), x)
def shape(x, *pts):
    """Envelope from (second, level) pairs."""
    return x * np.interp(np.arange(len(x)) / SR, *zip(*pts))
def room(x, sec=3.5, wet=0.4, dark=2200):
    ir = low(noise(sec), dark) * np.exp(-t(sec) * 5.5 / sec); y = fftconvolve(np.pad(x, (0, len(ir))), ir)[:len(x) + len(ir)]; y *= np.abs(x).max() / (np.abs(y).max() + 1e-9)
    return np.pad(x, (0, len(ir))) * (1 - wet) + y * wet
def slow(sec, rate, lo, hi):
    n = max(4, int(sec * rate) + 3); k = rng.uniform(lo, hi, n); k[-1] = k[0]; return np.interp(np.linspace(0, n - 1, int(SR * sec)), np.arange(n), k)
def seamless(x, sec=2.0):
    n = int(SR * sec); f = np.linspace(0, 1, n); y = x[:-n].copy(); y[:n] = y[:n] * np.sqrt(f) + x[-n:] * np.sqrt(1 - f); return y
def save(name, x, peak=0.7):
    x = x - x.mean(); x = x / np.abs(x).max() * peak; e = min(len(x), int(SR * 0.05))
    if name != "flood": x[-e:] *= np.linspace(1, 0, e)
    OUT.mkdir(exist_ok=True); p = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", str(OUT / f"{name}.ogg")], stdin=subprocess.PIPE); p.communicate(x.astype(np.float32).tobytes()); print(name, round(len(x) / SR, 2))


def strike():
    """Heavy iron with a body behind it: a bell that has been buried."""
    s = t(6.0); x = np.zeros_like(s)
    for f, a, d in ((73.4, 1.0, 2.6), (110.2, 0.55, 2.0), (174.9, 0.5, 1.5), (220.8, 0.42, 1.3), (311.0, 0.26, 0.9), (466.0, 0.2, 0.6), (740.0, 0.16, 0.4), (1175.0, 0.12, 0.22), (1890.0, 0.08, 0.12)):
        x += a * np.sin(2 * np.pi * f * (1 + 0.004 * np.exp(-s * 9)) * s + rng.uniform(0, 6)) * np.exp(-s / d)
    hit = band(noise(0.08), 300, 5200) * np.exp(-t(0.08) * 60); x[:len(hit)] += hit * 0.5; x += 0.9 * np.sin(2 * np.pi * 46 * s) * np.exp(-s * 5); save("strike", room(x * np.minimum(1, s * 900), 4.5, 0.38, 1500), 0.75)


def answer():
    """The beat that had been missing, and under it, a voice."""
    s = t(11.0); x = np.zeros_like(s)
    for at, g in ((0.0, 1.0), (0.62, 0.7)):
        q = np.clip(s - at, 0, None); on = s >= at; x += on * g * (np.sin(2 * np.pi * (34 * q + 26 * (1 - np.exp(-q * 9)) / 9)) * np.exp(-q * 3.0) * 1.5 + low(noise(11.0), 140) * np.exp(-q * 5) * 2.0)
    for k, (f, a) in enumerate(((73.42, 1.0), (110.0, 0.7), (146.8, 0.6), (185.0, 0.42), (220.0, 0.34), (293.7, 0.2))):
        v = np.sin(2 * np.pi * np.cumsum(f * (1 + 0.004 * slow(11.0, 3, -1, 1))) / SR + k); x += shape(v * a * 0.26, (0, 0), (1.0 + 0.35 * k, 0), (3.5 + 0.3 * k, 1), (8, 0.8), (11, 0))
    save("answer", room(x, 5, 0.35, 1800), 0.9)


def inhale():
    n = noise(8.0); lo, mid, hi = band(n, 60, 260), band(n, 260, 900), band(n, 900, 3000); x = shape(lo, (0, 0), (2, 0.8), (6.5, 1), (8, 0)) * 1.6 + shape(mid, (0, 0), (4, 0.7), (6.8, 1), (8, 0)) + shape(hi, (0, 0), (5, 0.3), (7, 0.6), (8, 0)) * 0.5; save("inhale", room(x, 3, 0.4), 0.7)


def blow():
    n = noise(9.0); s = t(9.0); x = band(n, 70, 700) * 1.4 + band(n, 700, 5000) * 0.8 + 0.7 * np.sin(2 * np.pi * np.cumsum(92 + 14 * np.sin(s * 1.3)) / SR) * low(noise(9.0), 30) * 4; save("blow", room(shape(x, (0, 0), (0.18, 1), (1.6, 0.85), (5, 0.35), (9, 0)), 4, 0.3), 0.85)


def flood():
    n = noise(14.0); x = low(n, 160) * 2.4 * slow(14.0, 1.2, 0.5, 1) + band(n, 160, 900) * slow(14.0, 2.0, 0.4, 1) + band(n, 900, 5000) * 0.35 * slow(14.0, 3, 0.2, 1); save("flood", seamless(x), 0.6)


def leaf():
    n = noise(1.5); s = t(1.5); x = shape(band(n, 150, 700), (0, 0), (0.05, 1), (0.35, 0.25), (1.5, 0)) + shape(band(n, 700, 2600), (0, 0), (0.12, 0.35), (0.3, 0.05), (1.5, 0)) + 0.7 * np.sin(2 * np.pi * (70 * s + 25 * s * s)) * np.exp(-s * 6); save("leaf", room(x, 1.4, 0.3), 0.6)


def rise():
    """Something the size of a hill coming up through the sea."""
    n = noise(16.0); s = t(16.0); x = shape(low(n, 90), (0, 0), (5, 1), (10, 0.8), (16, 0)) * 3 + shape(band(n, 200, 1800), (0, 0), (3, 0.1), (7, 0.9), (16, 0)) * 0.7 + shape(np.sin(2 * np.pi * np.cumsum(31 + 6 * np.sin(s * 0.5)) / SR), (0, 0), (4, 1), (16, 0)); save("rise", room(x, 4, 0.3), 0.8)


def goodbye():
    """THANK YOU, as she says it: the notes of EngineVoice.PHRASES.thank_you, very low and slow, by something with no words."""
    import re
    steps = [int(v) for v in re.search(r"thank_you = \[([0-9, ]+)\]", (Path(__file__).parent / "engine_voice.gd").read_text()).group(1).split(",")]; hz = [73.42 * 2 ** (n / 12) for n in (0, 3, 5, 7, 10)]
    parts, at = [], 0.0
    for k, n in enumerate(steps):
        d = 4.6 if k == len(steps) - 1 else 2.3; parts.append((at, hz[n] * 0.97, hz[n], d)); at += d * 0.86
    x = np.zeros(int(SR * (at + 1.5)))
    for at, f0, f1, d in parts:
        s = t(d); f = np.interp(s, (0, d * 0.35, d), (f0 * 0.97, f1, f1 * 0.985)); ph = 2 * np.pi * np.cumsum(f * (1 + 0.006 * np.sin(2 * np.pi * 4.3 * s) * np.minimum(1, s))) / SR
        v = sum(a * np.sin(ph * k) for k, a in ((1, 1), (2, 0.55), (3, 0.3), (4, 0.14), (5, 0.10), (7, 0.04))); v = shape(v + 0.06 * band(noise(d), 200, 1400), (0, 0), (0.5, 1), (d - 1.0, 0.8), (d, 0)); i = int(at * SR); x[i:i + len(v)] += v
    save("goodbye", room(x, 6, 0.5, 1300), 0.7)


def lug():
    """One struck iron, at D. The game bends it to the other four."""
    s = t(4.5); x = np.zeros_like(s)
    for f, a, d in ((146.83, 1.0, 1.7), (293.9, 0.5, 1.2), (404.0, 0.22, 0.6), (587.6, 0.16, 0.5), (792.0, 0.10, 0.25), (1320.0, 0.06, 0.12)):
        x += a * np.sin(2 * np.pi * f * s + rng.uniform(0, 6)) * np.exp(-s / d)
    hit = band(noise(0.05), 500, 4500) * np.exp(-t(0.05) * 90); x[:len(hit)] += hit * 0.35; save("lug", room(x * np.minimum(1, s * 700), 3.5, 0.32, 1900), 0.62)


def hers():
    """The same D, an octave down, from something that has no mouth: breath, a hum, and room."""
    s = t(3.6); f = 73.42 * (1 + 0.012 * np.exp(-s * 3) * -1 + 0.004 * np.sin(2 * np.pi * 4.1 * s) * np.clip(s - 0.4, 0, 1)); ph = 2 * np.pi * np.cumsum(f) / SR
    v = sum(a * np.sin(ph * k + k) for k, a in ((1, 0.8), (2, 1.0), (3, 0.42), (4, 0.30), (5, 0.10), (6, 0.08))) + 0.05 * band(noise(3.6), 250, 1500); save("hers", room(shape(v, (0, 0), (0.28, 1), (1.0, 0.75), (2.4, 0.15), (3.6, 0)), 5, 0.5, 1500), 0.66)


for f in (lug, hers, strike, answer, inhale, blow, flood, leaf, rise, goodbye):
    f()
