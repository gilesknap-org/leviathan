"""Makes this level's own sounds (all synthesised here, nothing borrowed). Run: python sounds.py"""
import subprocess
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

SR = 44100
OUT = Path(__file__).parent / "audio"
rng = np.random.default_rng(7)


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


def main():
    # Air through stone: broad breath with two hollow resonances that wander
    s = 14.0
    x = band(noise(s), 90, 500) * slow(s, 0.7, 0.6, 1.0) + band(noise(s), 200, 232, 1) * slow(s, 0.9, 0.3, 1.4) + band(noise(s), 300, 330, 1) * slow(s, 0.6, 0.0, 0.8) + 0.12 * band(noise(s), 1500, 4500) * slow(s, 1.2, 0.2, 1.0)
    save("wind", seamless(x))
    # Water lifting along the shore, and leaving it
    for name, up in (("tide_rise", True), ("tide_fall", False)):
        s = 9.0; k = np.sin(np.pi * t(s) / s) ** 1.5
        x = band(noise(s), 180, 900) * k * slow(s, 2.5, 0.4, 1.0) + 0.4 * band(noise(s), 1200, 5000) * k ** 2 * slow(s, 5, 0.1, 1.0)
        for _ in range(26 if up else 60):
            at = rng.uniform(1, s - 1); f0 = rng.uniform(280, 800); d = rng.uniform(0.03, 0.09); q = t(d)
            blip = np.sin(2 * np.pi * (f0 * q + f0 * 4 * q * q)) * np.exp(-q * 40) * rng.uniform(0.2, 0.9)
            i = int(at * SR); x[i:i + len(q)] += blip * k[i] * 0.6
        save(name, room(fade(x), 2.6, 0.35), 0.5)
    # The lapping of the pools
    s = 13.0; x = band(noise(s), 250, 1300) * slow(s, 2.2, 0.0, 1.0) ** 2
    for _ in range(40):
        at = rng.uniform(0, s - 0.3); f0 = rng.uniform(400, 1100); q = t(0.07)
        i = int(at * SR); x[i:i + len(q)] += np.sin(2 * np.pi * (f0 * q + f0 * 5 * q * q)) * np.exp(-q * 50) * rng.uniform(0.1, 0.5)
    save("lap", seamless(room(x, 1.6, 0.3)[:int(s * SR)]), 0.4)
    # The fall of light: glassy, very high, hardly there
    s = 16.0; x = np.zeros(int(SR * s))
    for f in (1174.7, 1318.5, 1760.0, 1975.5, 2349.3, 2637.0, 3520.0):
        for d in (-1.1, 0.7):
            x += np.sin(2 * np.pi * (f + d) * t(s) + rng.uniform(0, 6)) * slow(s, 0.8, 0.0, 1.0) ** 3 / (f / 1000)
    save("fall", seamless(x, 3.0), 0.3)
    # Vance's fork: A 440, two prongs a hair apart, a clink at the start
    s = 7.0; q = t(s)
    fork = (np.sin(2 * np.pi * 440 * q) + 0.55 * np.sin(2 * np.pi * 440.6 * q)) * np.exp(-q * 0.62) + 0.25 * np.sin(2 * np.pi * 2756 * q) * np.exp(-q * 5) + 0.3 * band(noise(s), 2500, 9000) * np.exp(-q * 160)
    save("fork", room(fade(fork, 0.001), 3.0, 0.3), 0.6)
    # The answer, a fifth below: breath, throat, distance
    for name, s in (("answer", 7.5), ("hum", 15.0)):
        q = t(s); f = 440 * 2 / 3 * (1 + 0.004 * np.sin(2 * np.pi * 0.31 * q) + 0.002 * np.sin(2 * np.pi * 4.6 * q)); ph = 2 * np.pi * np.cumsum(f) / SR
        x = np.sin(ph) + 0.35 * np.sin(2 * ph + 1) + 0.16 * np.sin(3 * ph) + 0.5 * np.sin(ph / 2) + 0.25 * np.sin(ph / 4)
        x = low(x, 900) * slow(s, 1.0, 0.7, 1.0) + 0.6 * band(noise(s), 240, 420) * slow(s, 1.0, 0.1, 0.35)
        if name == "answer":
            save(name, room(x * np.clip(q / 1.8, 0, 1) ** 1.5 * np.clip((s - q) / 3.0, 0, 1), 4.0, 0.5, 1400), 0.65)
        else:
            save(name, seamless(x, 2.0), 0.4)
    # Flesh parting: wet, slow, heavy
    s = 4.2; q = t(s); x = band(noise(s), 60, 420) * slow(s, 9, 0.1, 1.0) ** 2 + np.sin(2 * np.pi * (46 * q - 2.5 * q * q)) * 0.9
    for _ in range(90):
        at = rng.uniform(0.1, s - 0.4); f0 = rng.uniform(90, 520); p = t(rng.uniform(0.02, 0.09)); i = int(at * SR)
        x[i:i + len(p)] += np.sin(2 * np.pi * (f0 * p - f0 * 2.5 * p * p)) * np.exp(-p * 45) * rng.uniform(0.4, 1.6)
    save("part", room(fade(x * np.sin(np.pi * q / s) ** 0.5), 1.8, 0.3), 0.8)
    # The lid: stone moving under the sea, then one long low note
    s = 13.0; q = t(s); k = np.clip(q / 3, 0, 1) * np.clip((s - q) / 5, 0, 1)
    x = np.sin(2 * np.pi * np.cumsum(np.interp(q, [0, 4, 9, s], [24, 33, 41, 36.7])) / SR) * 1.5 + 0.7 * np.sin(2 * np.pi * np.cumsum(np.interp(q, [0, 4, 9, s], [48, 66, 82, 73.4])) / SR)
    x += low(noise(s), 90) * 4 * slow(s, 3, 0.2, 1.0) + 0.25 * band(noise(s), 300, 1400) * slow(s, 7, 0, 1) ** 3
    save("lid", room(x * k, 4.5, 0.45, 900), 0.9)
    # Everything with legs, coming through the stone
    s = 12.0; x = low(noise(s), 70) * 3 * slow(s, 2, 0.5, 1.0)
    for _ in range(900):
        i = int(rng.uniform(0, s - 0.1) * SR); p = t(0.03); x[i:i + len(p)] += band(noise(0.03), 300, 2600, 1) * np.exp(-p * 150) * rng.uniform(0.2, 1.6)
    save("stampede", seamless(x), 0.6)
    # She breathes out. A long hush drawn in first, then all the air in the place at once
    s = 13.0; q = t(s); drawn = np.exp(-((q - 1.7) / .75) ** 2) * .22; out = np.clip((q - 3.2) / 3.0, 0, 1) ** 1.6 * np.clip((s - q) / 2.5, 0, 1)
    x = band(noise(s), 500, 2600) * drawn + band(noise(s), 45, 700) * out * slow(s, 3, .7, 1.0) * 1.2 + .30 * band(noise(s), 900, 5000) * out ** 2 * slow(s, 5, .4, 1.0)
    f = 46 + 26 * np.clip((q - 3.2) / 4, 0, 1); ph = 2 * np.pi * np.cumsum(f) / SR; x += (np.sin(ph) + .5 * np.sin(2.01 * ph) + .3 * np.sin(3.02 * ph)) * out * slow(s, 2, .5, 1.0) * .28
    save("breath_out", room(fade(x, .2, 1.0), 3.0, .3)[:int(s * SR)], 0.85)


main()
