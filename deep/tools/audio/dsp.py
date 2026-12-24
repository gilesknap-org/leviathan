"""Shared synthesis, processing and mastering. Everything is float64 at 44.1 kHz; stereo is (n, 2)."""
import functools
import os
import subprocess
import tempfile
import zlib
from pathlib import Path

import numba as nb
import numpy as np
import soundfile as sf
import soxr
from scipy import fft, signal
from scipy.ndimage import maximum_filter1d, uniform_filter1d

SR = 44100
TAU = 2 * np.pi
HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "game" / "audio"
SRC = Path(os.environ.get("AUDIO_SRC", HERE / "src"))


def seed(name: str) -> np.random.Generator:
    return np.random.default_rng(zlib.crc32(name.encode()))


def db(x: float) -> float:
    return 10 ** (x / 20)


def n_(sec: float) -> int:
    return int(round(sec * SR))


def t_(sec: float) -> np.ndarray:
    return np.arange(n_(sec)) / SR


# ---------------------------------------------------------------- sources

@functools.lru_cache(maxsize=256)
def _load(path: str) -> np.ndarray:
    hits = [p for p in SRC.glob(path + ".*") if p.suffix.lower() in (".ogg", ".wav", ".flac", ".mp3")]
    if not hits:
        raise FileNotFoundError(path)
    x, sr = sf.read(sorted(hits)[0], always_2d=True)
    x = x.mean(1)
    if sr != SR:
        x = soxr.resample(x, sr, SR, "VHQ")
    if "Monsters_or_Beasts" in path:      # these were recorded with a 15.7 kHz screen whine
        x = signal.sosfiltfilt(signal.butter(6, 12500, "low", fs=SR, output="sos"), x)
    return x - x.mean()


def src(path: str, a: float = 0, b: float | None = None, trim: float = -46) -> np.ndarray:
    """A recording, peak normalised. a and b cut in seconds; trim removes silence below that many dB."""
    x = _load(path)
    x = x[n_(a): None if b is None else n_(b)].copy()
    x /= np.abs(x).max() + 1e-12
    if trim is not None:
        loud = np.flatnonzero(np.abs(x) > db(trim))
        if len(loud):
            x = x[max(0, loud[0] - 40): loud[-1] + 200]
    if a or b:
        x = fade(x, .002, .01)
    return x


def onsets(x: np.ndarray, gap: float = .12, thresh: float = -20, pre: float = .004) -> list[int]:
    """Attack positions in a recording holding several events."""
    e = rms_env(x, .004)
    d = np.maximum(0, e - np.roll(rms_env(x, .05), n_(.02)))
    d /= d.max()
    out, last = [], -10**9
    for i in np.flatnonzero(d > db(thresh)):
        if i - last > n_(gap):
            out.append(max(0, i - n_(pre)))
        last = i
    return out


# ---------------------------------------------------------------- time and pitch

def rate(x: np.ndarray, r: float) -> np.ndarray:
    """Tape speed: r > 1 is faster and higher."""
    if abs(r - 1) < 1e-4:
        return x.copy()
    return soxr.resample(x, SR * r, SR, "VHQ")


def semis(x: np.ndarray, s: float) -> np.ndarray:
    return rate(x, 2 ** (s / 12))


def bend(x: np.ndarray, curve: np.ndarray) -> np.ndarray:
    """Time-varying tape speed. curve is resampled over the output, whose length follows from it."""
    top = max(1.0, float(np.max(curve)))
    y = lp(x, min(20000, 20000 / top)) if top > 1.05 else x
    c = np.interp(np.linspace(0, 1, 2000), np.linspace(0, 1, len(curve)), curve)
    n = int(len(x) / np.mean(c))
    pos = np.cumsum(np.interp(np.linspace(0, 1, n), np.linspace(0, 1, 2000), c))
    pos = pos[pos < len(x) - 3]
    i = pos.astype(int)
    f = pos - i
    p0, p1, p2, p3 = y[np.maximum(i - 1, 0)], y[i], y[i + 1], y[i + 2]
    return p1 + .5 * f * (p2 - p0 + f * (2 * p0 - 5 * p1 + 4 * p2 - p3 + f * (3 * (p1 - p2) + p3 - p0)))


def shift(x: np.ndarray, semi: float = 0, tempo: float = 1, formant: bool = False) -> np.ndarray:
    """Pitch and tempo independently (Rubber Band through ffmpeg)."""
    with tempfile.TemporaryDirectory() as d:
        sf.write(f"{d}/a.wav", x, SR, "FLOAT")
        fm = ":formant=preserved" if formant else ""
        subprocess.run(["ffmpeg", "-v", "error", "-i", f"{d}/a.wav", "-af",
                        f"rubberband=pitch={2 ** (semi / 12)}:tempo={tempo}{fm}:pitchq=quality",
                        "-c:a", "pcm_f32le", f"{d}/b.wav"], check=True)
        return sf.read(f"{d}/b.wav")[0]


def smear(x: np.ndarray, sec: float, r: np.random.Generator, win: float = .25) -> np.ndarray:
    """Extreme stretch with randomised phases: turns any sound into a texture of the same colour."""
    w = n_(win) // 2 * 2
    if len(x) < w + 2:
        x = np.pad(x, (0, w + 2 - len(x)))
    n = n_(sec)
    hop = w // 4
    out = np.zeros(n + 2 * w)
    env = signal.windows.hann(w, sym=False)
    count = (n + w) // hop + 1
    for k in range(count):
        p = int((len(x) - w - 1) * k / max(1, count - 1))
        m = np.abs(np.fft.rfft(x[p:p + w] * env))
        out[k * hop:k * hop + w] += (np.fft.irfft(m * np.exp(1j * r.uniform(0, TAU, len(m)))) * env)[:len(out) - k * hop]
    return norm(out[w // 2:w // 2 + n])


def grains(x: np.ndarray, sec: float, density, size: tuple, pitch: tuple, r: np.random.Generator,
           scan=None, amp=None, power: float = 1.5) -> np.ndarray:
    """Granular cloud. density in grains per second, a number or a curve over the length; pitch in semitones."""
    n = n_(sec)
    out = np.zeros(n + SR)
    dens = np.interp(np.linspace(0, 1, 400), np.linspace(0, 1, np.size(density)), np.atleast_1d(density).astype(float))
    t = 0.0
    while t < sec:
        u = t / sec
        d = max(.2, dens[min(399, int(u * 400))])
        s = r.uniform(*size)
        k = 2 ** (r.uniform(*pitch) / 12)
        need = int(s * SR * k) + 4
        if need < len(x):
            c = r.random() if scan is None else np.clip(np.interp(u, np.linspace(0, 1, len(scan)), scan) + r.normal(0, .03), 0, 1)
            a = int(c * (len(x) - need))
            g = np.interp(np.arange(int(s * SR)) * k, np.arange(need), x[a:a + need])
            g *= signal.windows.tukey(len(g), .5)
            v = r.random() ** power * (1 if amp is None else np.interp(u, np.linspace(0, 1, len(amp)), amp))
            i = int(t * SR)
            m = min(len(g), len(out) - i)
            out[i:i + m] += g[:m] * v
        t += r.exponential(1 / d)
    return out[:n]


# ---------------------------------------------------------------- filters

def _sos(kind, f, order):
    f = np.clip(np.asarray(f, float), 8, SR / 2 * .98)
    return signal.butter(order, f, kind, fs=SR, output="sos")


def lp(x, f, order=2):
    return signal.sosfilt(_sos("low", f, order), x, axis=0)


def hp(x, f, order=2):
    return signal.sosfilt(_sos("high", f, order), x, axis=0)


def bp(x, lo, hi, order=2):
    return hp(lp(x, hi, order), lo, order)


def eq(x, f, gain, q=1.0):
    """Peaking band."""
    a, w = 10 ** (gain / 40), TAU * f / SR
    al = np.sin(w) / (2 * q)
    b = [1 + al * a, -2 * np.cos(w), 1 - al * a]
    d = [1 + al / a, -2 * np.cos(w), 1 - al / a]
    return signal.lfilter(np.array(b) / d[0], np.array(d) / d[0], x, axis=0)


def shelf(x, f, gain, high=True):
    a, w = 10 ** (gain / 40), TAU * f / SR
    c, s = np.cos(w), np.sin(w) / 2 * np.sqrt(2)
    k = 2 * np.sqrt(a) * s
    g = 1 if high else -1
    b = [a * ((a + 1) + g * (a - 1) * c + k), -2 * g * a * ((a - 1) + g * (a + 1) * c), a * ((a + 1) + g * (a - 1) * c - k)]
    d = [(a + 1) - g * (a - 1) * c + k, 2 * g * ((a - 1) - g * (a + 1) * c), (a + 1) - g * (a - 1) * c - k]
    return signal.lfilter(np.array(b) / d[0], np.array(d) / d[0], x, axis=0)


@nb.njit(cache=True)
def _svf(x, f, q, mode):
    lo = band = 0.0
    y = np.empty_like(x)
    for i in range(len(x)):
        g = np.tan(np.pi * min(f[i], 20000.0) / 44100)
        k = 1 / q[i]
        a1 = 1 / (1 + g * (g + k))
        v3 = x[i] - lo
        v1 = a1 * band + g * a1 * v3
        v2 = lo + g * v1
        band, lo = 2 * v1 - band, 2 * v2 - lo
        y[i] = v2 if mode == 0 else (v1 * k if mode == 1 else x[i] - k * v1 - v2)
    return y


def curve(pts, n: int) -> np.ndarray:
    """Breakpoints [(position 0..1, value), ...], or plain values evenly spread, as n samples."""
    if np.isscalar(pts):
        return np.full(n, float(pts))
    p = list(pts)
    if not isinstance(p[0], tuple):
        p = [(i / max(1, len(p) - 1), v) for i, v in enumerate(p)]
    return np.interp(np.linspace(0, 1, n), [a for a, _ in p], [b for _, b in p])


def sweep(x, f, q=.8, mode="low"):
    """State variable filter; f and q may be curves."""
    return _svf(np.ascontiguousarray(x), curve(f, len(x)), curve(q, len(x)), {"low": 0, "band": 1, "high": 2}[mode])


# ---------------------------------------------------------------- generators

def white(sec, r):
    return r.normal(0, .3, n_(sec))


def colour(sec, r, slope=-1.0, lo=20):
    """Noise whose power falls as f**slope (-1 pink, -2 brown)."""
    n = max(16, n_(sec))
    m = fft.next_fast_len(n)
    f = np.fft.rfftfreq(m, 1 / SR)
    s = np.fft.rfft(r.normal(0, 1, m)) * np.maximum(f, lo) ** (slope / 2)
    s[f < 5] = 0
    return norm(np.fft.irfft(s, m)[:n]) * .8


def drift(n: int, hz: float, r, lo=-1.0, hi=1.0, loop=False) -> np.ndarray:
    """Slow random curve. With loop=True it joins up with itself."""
    k = max(4, int(n / SR * hz) + 3)
    p = r.uniform(0, 1, k)
    if loop:
        p = np.r_[p[-3:], p, p[:4]]
        x = np.linspace(3, 3 + k, n, endpoint=False)
    else:
        p = np.r_[p, p[-3:]]
        x = np.linspace(0, k - 1, n)
    from scipy.interpolate import CubicSpline
    return lo + (hi - lo) * np.clip(CubicSpline(np.arange(len(p)), p)(x), 0, 1)


def env(sec, *pts, shape=1.0):
    """Linear breakpoints in seconds, (time, level), then raised to shape."""
    t = t_(sec)
    return np.interp(t, [p[0] for p in pts], [p[1] for p in pts]) ** shape


def decay(sec, t60, attack=.0005):
    t = t_(sec)
    return 10 ** (-3 * t / t60) * np.minimum(1, t / attack)


def sine(f, sec=None, phase=0.0):
    f = curve(f, n_(sec)) if sec is not None else f
    return np.sin(TAU * np.cumsum(f) / SR + phase)


def modes(sec, freqs, t60s, amps, r=None, spread=0.0):
    """A struck resonant body: a sum of decaying partials."""
    t = t_(sec)
    out = np.zeros(len(t))
    for f, d, a in zip(freqs, t60s, amps):
        if r is not None:
            f *= 1 + r.normal(0, spread)
            a *= r.uniform(.6, 1.2)
        if f < 18000:
            out += a * np.sin(TAU * f * t + (0 if r is None else r.uniform(0, TAU))) * 10 ** (-3 * t / d)
    return out * np.minimum(1, t / .0004)


@nb.njit(cache=True)
def _bank(x, f, d, a):
    out = np.zeros(len(x))
    for k in range(len(f)):
        r = 10 ** (-3 / (d[k] * 44100))
        w = 2 * np.pi * f[k] / 44100
        c1, c2 = 2 * r * np.cos(w), -r * r
        g = a[k] * (1 - r) * 2
        y1 = y2 = 0.0
        for i in range(len(x)):
            y = g * x[i] + c1 * y1 + c2 * y2
            y2, y1 = y1, y
            out[i] += y
    return out


def ring(x, freqs, t60s, amps):
    """Drive a resonant body with any signal."""
    return _bank(np.ascontiguousarray(x, float), np.asarray(freqs, float), np.asarray(t60s, float), np.asarray(amps, float))


def plate(r, base, count=24, stiff=1.35):
    """Inharmonic partial ratios of a clamped plate of random proportions."""
    a, b = 1.0, r.uniform(.55, .85)
    f = sorted((m / a) ** 2 + (n / b) ** 2 for m in range(1, 9) for n in range(1, 9))
    f = np.array(f[:count]) / f[0]
    return base * f ** (stiff / 1.35) * (1 + r.normal(0, .012, count))


@nb.njit(cache=True)
def _bowed(freq, force, vel, noise, br, damp, scrape):
    """Digital waveguide bowed string with a hyperbolic friction curve."""
    n = len(freq)
    size = 8192
    neck, bridge = np.zeros(size), np.zeros(size)
    out = np.zeros(n)
    w = 0
    lpv = nlp = 0.0
    for i in range(n):
        period = 44100.0 / freq[i] - 1.2
        dn, db_ = period * (1 - br), period * br
        def_n = w - dn
        def_b = w - db_
        a = int(np.floor(def_n)); fa = def_n - a
        b = int(np.floor(def_b)); fb = def_b - b
        vn = neck[a % size] * (1 - fa) + neck[(a + 1) % size] * fa
        vb = bridge[b % size] * (1 - fb) + bridge[(b + 1) % size] * fb
        lpv += damp * (vb - lpv)
        ref_b = -.993 * lpv
        nlp += .7 * (vn - nlp)
        ref_n = -.996 * nlp
        dv = vel[i] * (1 + scrape * noise[i]) - (ref_b + ref_n)
        slope = 5.0 - 4.0 * force[i]
        fr = abs(dv * slope) + .75
        fr = min(1.0, fr ** -4)
        v = dv * fr
        neck[w % size] = ref_b + v
        bridge[w % size] = ref_n + v
        out[i] = lpv
        w += 1
    return out


def bowed(freq, r, force=.5, vel=.15, br=.13, damp=.55, scrape=.25, vib=.0):
    """freq is an array over time. vib is vibrato depth as a fraction of pitch."""
    n = len(freq)
    f = np.asarray(freq, float) * (1 + vib * np.sin(TAU * np.cumsum(5.1 + drift(n, 2, r, -.5, .5)) / SR)) * (1 + drift(n, 3, r, -.0012, .0012))
    noise = lp(r.normal(0, 1, n), 5000)
    return _bowed(f, curve(force, n), curve(vel, n), noise, br, damp, scrape)


@nb.njit(cache=True)
def _formants(x, f, bw, g):
    """Parallel resonators with moving centres; f, bw and g are (k, n)."""
    n = len(x)
    out = np.zeros(n)
    for k in range(f.shape[0]):
        y1 = y2 = 0.0
        for i in range(n):
            r = np.exp(-np.pi * bw[k, i] / 44100)
            c = 2 * r * np.cos(2 * np.pi * f[k, i] / 44100)
            y = (1 - r) * x[i] * g[k, i] * 2 + c * y1 - r * r * y2
            y2, y1 = y1, y
            out[i] += y
    return out


def formants(x, centres, widths, gains):
    n = len(x)
    return _formants(np.ascontiguousarray(x), np.stack([curve(c, n) for c in centres]),
                     np.stack([curve(c, n) for c in widths]), np.stack([curve(c, n) for c in gains]))


def glottis(f0, r, rough=.1, breath=.15, sub=0.0, tight=.55):
    """Vocal fold pulses with per-cycle jitter, shimmer and period doubling. f0 in Hz over time."""
    n = len(f0)
    return _glottis(np.asarray(f0, float), r.normal(0, 1, n), curve(rough, n), curve(breath, n), curve(sub, n), tight)


@nb.njit(cache=True)
def _glottis(f0, noise, rough, breath, sub, tight):
    n = len(f0)
    out = np.zeros(n)
    ph, amp, jit, odd, last = 0.0, 1.0, 1.0, False, 0.0
    for i in range(n):
        ph += f0[i] * jit / 44100
        if ph >= 1:
            ph -= 1
            odd = not odd
            jit = 1 + .12 * rough[i] * noise[i]
            amp = max(.05, 1 + .55 * rough[i] * noise[(i * 7) % n]) * (1 - sub[i] if odd else 1)
        if ph < tight:
            u = ph / tight
            g = u * u * (3 - 2 * u) if u < .72 else (1 - ((u - .72) / .28) ** 2) * .9375
        else:
            g = 0.0
        flow = g * amp + breath[i] * noise[i] * (.25 + g) * .35
        out[i] = flow - last
        last = flow
    return out


# ---------------------------------------------------------------- shaping

def norm(x, peak=1.0):
    return x * (peak / (np.abs(x).max() + 1e-12))


def fade(x, a=.002, b=.01):
    x = x.copy()
    i, o = min(n_(a), len(x)), min(n_(b), len(x))
    w = np.sin(np.linspace(0, np.pi / 2, i)) ** 2
    v = np.cos(np.linspace(0, np.pi / 2, o)) ** 2
    if x.ndim == 2:
        w, v = w[:, None], v[:, None]
    if i:
        x[:i] *= w
    if o:
        x[-o:] *= v
    return x


def sat(x, drive=2.0, bias=0.0):
    """Tape-like saturation, 4x oversampled, unity for small signals at drive 1."""
    y = signal.resample_poly(x, 4, 1, axis=0)
    y = np.tanh(y * drive + bias) - np.tanh(bias)
    y = signal.resample_poly(y, 1, 4, axis=0)[:len(x)]
    return y / np.tanh(drive)


def fold(x, drive=2.0):
    y = signal.resample_poly(x, 4, 1)
    return signal.resample_poly(np.sin(y * drive), 1, 4)[:len(x)]


def rms_env(x, win=.01):
    p = x ** 2 if x.ndim == 1 else (x ** 2).mean(1)
    return np.sqrt(np.maximum(uniform_filter1d(p, max(1, n_(win))), 0) + 1e-20)


def duck(x, by, depth=.8, win=.03):
    """Lower x while by is loud."""
    e = rms_env(by, win)
    g = 1 - depth * np.clip(e / (e.max() + 1e-12), 0, 1)
    g = np.pad(g, (0, max(0, len(x) - len(g))), constant_values=1)[:len(x)]
    return x * (g if x.ndim == 1 else g[:, None])


def comp(x, thresh=-20, ratio=3.0, attack=.005, release=.12, makeup=True):
    e = 20 * np.log10(rms_env(x, attack * 2) + 1e-9)
    g = -np.maximum(0, e - thresh) * (1 - 1 / ratio)
    g = -uniform_filter1d(maximum_filter1d(-g, n_(release) | 1, origin=n_(release) // 2), n_(attack) | 1)
    y = x * (db(1) ** g if x.ndim == 1 else (db(1) ** g)[:, None])
    return y / db(np.percentile(g, 10)) if makeup else y


def limit(x, ceiling=-3.0, look=.0015, release=.06):
    """Look-ahead limiter on 4x oversampled peaks."""
    c = db(ceiling)
    up = np.abs(signal.resample_poly(x, 4, 1, axis=0))
    if up.ndim == 2:
        up = up.max(1)
    pk = up[:len(x) * 4].reshape(-1, 4).max(1)
    need = np.maximum(1, pk / c)
    w = n_(look) | 1
    held = maximum_filter1d(need, 2 * w + 1)
    held = np.exp(_release(np.log(held), np.exp(-1 / (release * SR))))
    gain = 1 / uniform_filter1d(held, w)
    y = x * (gain if x.ndim == 1 else gain[:, None])
    top = np.abs(signal.resample_poly(y, 4, 1, axis=0)).max()
    return y * min(1, c / (top + 1e-12))


@nb.njit(cache=True)
def _release(x, k):
    y = np.empty_like(x)
    s = 0.0
    for i in range(len(x)):
        s = max(x[i], s * k)
        y[i] = s
    return y


def mix(*layers, sec=None):
    """Sum of (signal, gain, start seconds) or bare signals."""
    items = [(l if isinstance(l, tuple) else (l, 1.0)) for l in layers]
    items = [(i[0], i[1], i[2] if len(i) > 2 else 0.0) for i in items]
    n = n_(sec) if sec else max(len(x) + n_(t) for x, _, t in items)
    stereo = any(x.ndim == 2 for x, _, _ in items)
    out = np.zeros((n, 2) if stereo else n)
    for x, g, t in items:
        i = max(0, n_(t))
        if stereo and x.ndim == 1:
            x = np.stack([x, x], 1)
        m = min(len(x), n - i)
        if m > 0:
            out[i:i + m] += x[:m] * g
    return out


def pan(x, p):
    """Equal power; p from -1 to 1, a number or a curve."""
    a = (np.asarray(p) + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], 1) * np.sqrt(2)


def wrap(x, n):
    """Fold a tail back to the start, so the result loops without a seam."""
    out = np.zeros((n,) + x.shape[1:])
    for i in range(0, len(x), n):
        p = x[i:i + n]
        out[:len(p)] += p
    return out


def seam(x, sec, over=1.0):
    """Cut a loop of the given length from longer material with an equal power overlap."""
    n, o = n_(sec), n_(over)
    assert len(x) >= n + o, f"need {n + o}, have {len(x)}"
    y = x[:n + o].copy()
    a = np.sin(np.linspace(0, np.pi / 2, o))
    b = np.cos(np.linspace(0, np.pi / 2, o))
    if x.ndim == 2:
        a, b = a[:, None], b[:, None]
    y[:o] = y[:o] * a + y[n:n + o] * b
    return y[:n]


# ---------------------------------------------------------------- space

ROOMS = {
    # name: seconds at low/mid/high, predelay, size of the early field, brightness
    "tunnel": ((1.5, 1.1, .5), .008, .035, 6500),
    "metal": ((.9, 1.3, .9), .005, .022, 9000),
    "hall": ((4.0, 3.2, 1.4), .022, .07, 7000),
    "cave": ((3.6, 2.6, .8), .03, .11, 4500),
    "cathedral": ((8.0, 6.5, 2.4), .035, .12, 6000),
    "flesh": ((.5, .22, .06), .002, .012, 1800),
    "room": ((.35, .3, .2), .003, .014, 8000),
    "abyss": ((12.0, 7.0, 1.2), .05, .2, 2600),
}


@functools.lru_cache(maxsize=32)
def _ir(name: str, stereo: bool) -> np.ndarray:
    (lo, mid, hi), pre, size, top = ROOMS[name]
    r = seed("ir" + name)
    length = max(lo, mid) * 1.1
    chans = []
    for _ in range(2 if stereo else 1):
        t = t_(length)
        x = r.normal(0, 1, len(t))
        parts = [lp(x, 250) * 10 ** (-3 * t / lo), bp(x, 250, 2500) * 10 ** (-3 * t / mid),
                 hp(x, 2500) * 10 ** (-3 * t / hi) * .7]
        y = lp(sum(parts), top, 1)
        y *= np.minimum(1, t / (size * 1.5)) ** .7      # diffuse field builds up
        for _ in range(14):                              # discrete early reflections
            d = r.uniform(.1, 1) ** 1.3 * size
            i = n_(d)
            y[i:i + 60] += r.choice([-1, 1]) * r.uniform(1, 5) * np.exp(-d / size) * signal.windows.hann(60) * .5
        y = np.r_[np.zeros(n_(pre)), y]
        chans.append(y / np.sqrt((y ** 2).sum()))
    return np.stack(chans, 1) if stereo else chans[0]


def verb(x, room="tunnel", wet=.25, dry=1.0, tail=True, stereo=False):
    ir = _ir(room, stereo or x.ndim == 2)
    if ir.ndim == 2 and x.ndim == 1:
        x = np.stack([x, x], 1)
    y = signal.oaconvolve(x, ir, axes=0)
    out = wet * y
    out[:len(x)] += dry * x
    return out if tail else out[:len(x)]


def trim_tail(x, floor=-62, keep=.02):
    e = rms_env(x, .02)
    on = np.flatnonzero(e > e.max() * db(floor))
    end = min(len(x), on[-1] + n_(keep))
    return fade(x[:end], .0005, min(.12, end / SR * .25))


# ---------------------------------------------------------------- loudness and export


@functools.lru_cache(maxsize=1)
def _kfilters():
    import pyloudnorm
    m = pyloudnorm.Meter(SR)
    return [(f.b, f.a) for f in m._filters.values()]


def kweight(x):
    for b, a in _kfilters():
        x = signal.lfilter(b, a, x, axis=0)
    return x


def loud(x, win=.2):
    """Loudest K-weighted window in LUFS: how loud a short sound seems."""
    y = kweight(np.concatenate([x, np.zeros((n_(win),) + x.shape[1:])])) ** 2
    if y.ndim == 2:
        y = y.sum(1)
    return -0.691 + 10 * np.log10(uniform_filter1d(y, n_(win)).max() + 1e-12)


def lufs(x):
    """Integrated loudness, BS.1770 with gating. Loops are measured as heard, repeating."""
    y = np.concatenate([x, x[:SR]]) if len(x) > SR else x
    y = kweight(y) ** 2
    if y.ndim == 2:
        y = y.sum(1)
    c = np.r_[0, np.cumsum(y)]
    w = min(n_(.4), len(y))
    b = np.maximum(0, (c[w:] - c[:-w])[::n_(.1)]) / w
    l = -0.691 + 10 * np.log10(b + 1e-12)
    b = b[l > -70]
    if not len(b):
        return -99.0
    g = -0.691 + 10 * np.log10(b.mean()) - 10
    return -0.691 + 10 * np.log10(b[-0.691 + 10 * np.log10(b) > g].mean())


def write(path: Path, x: np.ndarray, q: float) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as d:
        sf.write(f"{d}/a.wav", x, SR, "FLOAT")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f"{d}/a.wav", "-c:a", "libvorbis", "-q:a", str(q),
                        "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(path)], check=True)


def save_sfx(name: str, variants: list[np.ndarray], peak=-3.0, push=2.0, loop=False, q=4.5) -> None:
    """Match loudness across variants, then hold peaks at the ceiling. push is limiting in dB beyond plain peaks."""
    xs = []
    for x in variants:
        x = hp(x, 22, 2) if not loop else x - x.mean()
        xs.append(norm(x if loop else trim_tail(x)))
    ls = [loud(x) + peak for x in xs]
    target = min(float(np.median(ls)) + (0 if loop else push), -9.5)     # nothing seems louder than the breacher
    for f in (GAME / "sfx").glob(f"{name}_[0-9]*.ogg"):
        f.unlink()
    out = []
    for i, x in enumerate(xs, 1):
        y = limit(x * db(peak) * db(target - (ls[i - 1])), peak) if not loop else x * db(peak)
        write(GAME / "sfx" / f"{name}_{i}.ogg", y, q)
        out.append(loud(y))
    print(f"{name:22s} x{len(xs)}  {np.mean([len(x) for x in xs]) / SR:5.2f}s  loud {min(out):6.1f} .. {max(out):5.1f}", flush=True)


def save_stereo(folder: str, name: str, x: np.ndarray, target: float, peak=-1.5, loop=True, q=4.2) -> None:
    x = x - x.mean(0)
    y = x * db(target - lufs(x))
    if np.abs(y).max() > db(peak):
        if loop:      # run the limiter over three laps so that its state joins up
            n = len(y)
            y = limit(np.concatenate([y, y, y]), peak)[n:2 * n]
        else:
            y = limit(y, peak)
    write(GAME / folder / f"{name}.ogg", y, q)
    print(f"{name:22s} {len(y) / SR:6.2f}s  {lufs(y):6.1f} LUFS  peak {20 * np.log10(np.abs(y).max()):5.1f}", flush=True)


# ---------------------------------------------------------------- registry

SFX: dict[str, dict] = {}


def sfx(name: str, n: int = 1, loop: bool = False, push: float = 2.0, dist: float = 25, vol: float = 0, note: str = "", peak: float = -3.0):
    """Register a sound. The function takes (rng, variant index) and returns mono samples.

    dist is the suggested audible distance in metres (0 means not positional), vol the suggested playback gain in dB.
    """
    def wrap_(fn):
        SFX[name] = dict(fn=fn, n=n, loop=loop, push=push, dist=dist, vol=vol, note=note, peak=peak, group=fn.__module__)
        return fn
    return wrap_


def build(name: str) -> None:
    d = SFX[name]
    xs = [np.asarray(d["fn"](seed(f"{name}/{i}"), i), float) for i in range(d["n"])]
    save_sfx(name, xs, d["peak"], d["push"], d["loop"])


def pick(r, base: str, *ids):
    """One recording from a numbered set: pick(r, 'dir/mud_{:02}', 1, 2, 3)."""
    return src(base.format(ids[r.integers(len(ids))]))


def whoosh(r, sec=.35, f=(300, 1800, 400), peak=.45, q=1.6, air=.3):
    """Something passing quickly: band noise with a moving centre."""
    a = sweep(white(sec, r), list(zip((0, peak, 1), f)), q, "band")
    b = sweep(white(sec, r), list(zip((0, peak, 1), [v * 3.1 for v in f])), .8, "band") * air
    e = np.interp(np.linspace(0, 1, n_(sec)), [0, peak, 1], [0, 1, 0]) ** 2.2
    return norm((a + b) * e * (1 + .25 * drift(n_(sec), 30, r)))


def thump(r, f0=140, f1=45, sec=.25, t60=.25, drop=.03, click=.0):
    """Falling sine: the body of an impact."""
    t = t_(sec)
    f = f1 + (f0 - f1) * np.exp(-t / drop)
    x = np.sin(TAU * np.cumsum(f) / SR) * 10 ** (-3 * t / t60) * np.minimum(1, t / .0008)
    return x + click * white(sec, r) * np.exp(-t / .002)


def crackle(r, sec, density, lo=800, hi=9000, power=3.0, body=.0015, tone=1.4):
    """Sparse random clicks, each through its own resonance."""
    n = n_(sec)
    out = np.zeros(n + 4000)
    dens = curve(density, 400)
    t = 0.0
    while t < sec:
        d = max(.5, dens[min(399, int(t / sec * 400))])
        f = np.exp(r.uniform(np.log(lo), np.log(hi)))
        m = int(SR * body * r.uniform(1, 6))
        g = r.normal(0, 1, m) * np.exp(-np.arange(m) / (m / 5)) + tone * np.sin(TAU * f * np.arange(m) / SR) * np.exp(-np.arange(m) / (m / 4))
        i = int(t * SR)
        out[i:i + m] += g * r.random() ** power
        t += r.exponential(1 / d)
    return norm(out[:n])


def scatter(r, clips, sec, count, spread=(0, 1), pitch=(-3, 3), power=1.0, shape=1.0):
    """Throw short recordings over a stretch of time; later ones are quieter for shape > 0."""
    out = np.zeros(n_(sec) + SR * 2)
    for _ in range(count):
        u = r.uniform(*spread)
        c = semis(clips[r.integers(len(clips))], r.uniform(*pitch))
        i = int(u * sec * SR)
        m = min(len(c), len(out) - i)
        out[i:i + m] += c[:m] * r.random() ** power * (1 - u) ** shape
    return out[:n_(sec)]


@functools.lru_cache(maxsize=64)
def _segments(path: str, gap: float, floor: float) -> tuple:
    x = src(path, trim=None)
    on = rms_env(x, .04) > db(floor)
    edges = np.flatnonzero(np.diff(np.r_[0, on.astype(int), 0]))
    out = []
    for a, b in zip(edges[::2], edges[1::2]):
        if out and a - out[-1][1] < n_(gap):
            out[-1][1] = b
        else:
            out.append([a, b])
    return tuple((max(0, a - 300), b + 300) for a, b in out if b - a > n_(.08))


def seg(path: str, k: int, gap: float = .08, floor: float = -30) -> np.ndarray:
    """The k-th utterance of a recording that holds several, separated by silence."""
    s = _segments(path, gap, floor)
    a, b = s[k % len(s)]
    return norm(fade(src(path, trim=None)[a:b], .004, .02))


def fit(x, n):
    return x[:n] if len(x) >= n else np.pad(x, (0, n - len(x)))
