"""The Kettle's four records and its small sounds, all synthesised here: python records.py [names...]
Writes res://people/records/*.ogg and res://people/sounds/*.ogg. Needs numpy, scipy, numba and soundfile
(the environment of tools/world does, with `uv pip install soundfile`).
"""
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
from numba import njit
from scipy.signal import butter, sosfilt

SR = 44100
OUT = Path(__file__).resolve().parents[2] / "game" / "people"
R = np.random.default_rng(1953)
STEP = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name):
    n = STEP[name[0]] + name.count("#") - name[1:].count("b")
    return 12 * (int(name[-1]) + 1) + n


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def band(x, lo=None, hi=None, order=2):
    if lo:
        x = sosfilt(butter(order, lo, "hp", fs=SR, output="sos"), x)
    if hi:
        x = sosfilt(butter(order, hi, "lp", fs=SR, output="sos"), x)
    return x


def time(sec):
    return np.arange(int(sec * SR)) / SR


def shape(sec, a=0.01, r=0.05):
    t = time(sec)
    return np.minimum(1, t / a) * np.minimum(1, np.maximum(0, sec - t) / r)


@njit(cache=True)
def _string(noise, n, delay, damp, bright):
    buf = noise.copy(); out = np.zeros(n); i = 0; last = 0.0; m = len(buf)
    for k in range(n):
        x = buf[i]; out[k] = x
        y = bright * x + (1 - bright) * last
        last = x; buf[i] = y * damp
        i = (i + 1) % m
    return out


# ---- The band

def pluck(m, sec, vel=0.7, damp=0.996, bright=0.6, tone=4000):
    d = max(2, int(round(SR / hz(m))))
    return band(_string(band(R.uniform(-1, 1, d), hi=tone), int(sec * SR), d, damp, bright), 60) * vel * shape(sec, 0.002, 0.06)


def bass(m, sec, vel=0.8):
    t = time(sec); f = hz(m)
    x = sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * d) for k, a, d in ((1, 1, 2.6), (2, 0.5, 4.5), (3, 0.22, 7), (4, 0.1, 11)))
    click = band(R.normal(0, 1, len(t)) * np.exp(-t / 0.006), 500, 2500) * 0.25
    return (x + click) * shape(sec, 0.006, 0.08) * vel * 0.8


def reed(m, sec, vel=0.5, spread=9.0, attack=0.035):
    """Accordion: three reeds, one sharp, one flat, breathing with the bellows."""
    t = time(sec); out = np.zeros(len(t))
    for cents, a in ((0, 1), (spread, 0.7), (-spread * 0.9, 0.6)):
        f = hz(m) * 2 ** (cents / 1200); p = 2 * np.pi * f * t + R.uniform(0, 6)
        out += a * sum(np.sin(k * p) / k ** (0.95 if k % 2 else 1.35) for k in range(1, 15) if f * k < 9000)
    return band(out, 150, 4200) * shape(sec, attack, 0.05) * (1 + 0.06 * np.sin(2 * np.pi * 5.1 * t)) * vel * 0.3


def clarinet(m, sec, vel=0.6, glide=0.0):
    t = time(sec); f = hz(m) * 2 ** ((-glide * np.exp(-t / 0.035) + 0.09 * np.sin(2 * np.pi * 5.3 * t) * np.minimum(1, t / 0.35)) / 12)
    p = 2 * np.pi * np.cumsum(f) / SR
    x = sum(a * np.sin(k * p) for k, a in ((1, 1), (2, 0.06), (3, 0.42), (4, 0.05), (5, 0.24), (7, 0.12), (9, 0.05)) if hz(m) * k < 10000)
    breath = band(R.normal(0, 1, len(t)), 1500, 6000) * 0.012
    return (np.tanh(x * 0.8) + breath) * shape(sec, 0.022, 0.05) * vel * 0.55


def piano(m, sec, vel=0.6):
    t = time(sec); f0 = hz(m); out = np.zeros(len(t))
    for cents in (-2.5, 1.5, 4.0):   # an upright that was tuned once
        for k in range(1, 16):
            f = f0 * 2 ** (cents / 1200) * k * np.sqrt(1 + 0.0005 * k * k)
            if f < 9000:
                out += np.sin(2 * np.pi * f * t + R.uniform(0, 1)) / k ** (1.45 - 0.5 * vel) * np.exp(-t * (0.9 + 0.55 * k) * (f0 / 260) ** 0.5)
    knock = band(R.normal(0, 1, len(t)) * np.exp(-t / 0.012), 200, 1400) * 0.7
    return (out * 0.33 + knock * 0.3 * vel) * shape(sec, 0.0015, 0.09) * vel * 0.7


def bells(m, sec, vel=0.4):
    t = time(sec); f = hz(m)
    return sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * d) for k, a, d in ((1, 1, 3), (2.76, 0.4, 7), (5.4, 0.18, 14))) * shape(sec, 0.001, 0.05) * vel * 0.5


def brush(sec=0.12, vel=0.4, lo=2500, hi=9000):
    t = time(sec)
    return band(R.normal(0, 1, len(t)), lo, hi) * np.sin(np.pi * np.minimum(1, t / sec)) ** 1.5 * vel * 0.4


def tap(vel=0.5):
    t = time(0.16)
    return (np.sin(2 * np.pi * (62 * t + 40 * 0.02 * (1 - np.exp(-t / 0.02)))) * np.exp(-t / 0.05) + band(R.normal(0, 1, len(t)) * np.exp(-t / 0.008), 300, 2400) * 0.4) * vel


# ---- Paper

CHORDS = {"": (0, 4, 7), "7": (0, 4, 7, 10), "m": (0, 3, 7), "m7": (0, 3, 7, 10), "6": (0, 4, 7, 9)}


def chord(name, low=55):
    root = name[:2] if len(name) > 1 and name[1] in "#b" else name[:1]
    base = STEP[root[0]] + ("#" in root) - ("b" in root[1:])
    notes = [base + i for i in CHORDS[name[len(root):]]]
    return base, sorted(low + (n - low) % 12 for n in notes)


def low_note(pc, floor=33):
    return floor + (pc - floor) % 12


class Tape:
    """A loop: anything that rings past the end comes round to the start."""
    def __init__(self, beats, bpm, swing=0.0):
        self.beat = 60.0 / bpm; self.x = np.zeros(int(beats * self.beat * SR)); self.swing = swing

    def at(self, beat):
        whole = np.floor(beat); part = beat - whole
        if self.swing:   # the off-beat quaver leans back
            part = part * 2 * (0.5 + self.swing) if part <= 0.5 else (0.5 + self.swing) + (part - 0.5) * 2 * (0.5 - self.swing)
        return (whole + part) * self.beat

    def put(self, beat, sound, gain=1.0, human=0.006):
        i = int((self.at(beat) + abs(R.normal(0, human))) * SR); n = len(self.x)
        np.add.at(self.x, (i + np.arange(len(sound))) % n, sound * gain)

    def tune(self, text, start, voice, gain=1.0, shift=0, hold=0.95, **kw):
        b = start
        for word in text.replace("|", " ").split():
            name, _, length = word.partition(":"); length = float(length or 1)
            if name != "r":
                sec = (self.at(b + length) - self.at(b)) * hold + 0.04
                self.put(b, voice(midi(name) + shift, sec, **kw), gain * R.uniform(0.9, 1.05))
            b += length
        return b


def room(x, sec=0.5, wet=0.16):
    n = int(sec * SR); ir = R.normal(0, 1, n) * np.exp(-np.arange(n) / SR / (sec * 0.22)); ir = band(ir, 250, 4200); ir /= np.sqrt((ir ** 2).sum())
    size = len(x); y = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(np.resize(np.pad(ir, (0, max(0, size - n)))[:size], size)), size)
    return x + y * wet


def press(x, peak=0.8):
    """Level it like an old record: warm, no deep bass, no air."""
    x = band(np.concatenate([x[-SR:], x]), 55, 7500)[SR:]
    x = np.tanh(1.5 * x / np.percentile(np.abs(x), 99.5)); return x / np.abs(x).max() * peak


def surface(n, dust=5.0, hiss=0.0035):
    """Clicks and hiss."""
    x = band(R.normal(0, 1, n), 1200, 8000) * hiss
    for i in R.integers(0, n - 400, int(dust * n / SR)):
        x[i:i + 60] += R.normal(0, 1, 60) * np.exp(-np.arange(60) / 9) * R.exponential(0.05)
    return x


def waltz():
    """The Tinned Pea Waltz: accordion, bass, guitar, and bells the second time."""
    a = "G G D7 D7 D7 D7 G G G G7 C C G D7 G G".split(); b = "Em Em Am Am D7 D7 G G C C G E7 A7 D7 G G".split()
    ta = "B4 D5 G5 | G5:2 F#5 | A5 F#5 D5 | C5:3 | A4 C5 F#5 | F#5:2 E5 | G5 D5 B4 | D5:3 | B4 D5 G5 | F5 G5 B5 | G5:1.5 E5:.5 C5 | E5:3 | D5 G5 B5 | A5 F#5 D5 | G5:2 D5 | G5:3"
    tb = "E5 G5 B5 | B5:2 A5 | C6 A5 E5 | A5:3 | A5 F#5 D5 | F#5:2 A5 | B5 G5 D5 | G5:3 | E5 G5 C6 | C6 B5 A5 | B5 G5 D5 | B5:2 G#5 | A5 E5 C#5 | D5 F#5 A5 | G5 D5 B4 | G4:2 r"
    form = a + b + a + b; T = Tape(len(form) * 3, 174)
    for i, c in enumerate(form):
        root, notes = chord(c); fifth = (root + 7) % 12
        T.put(i * 3, bass(low_note(root if i % 2 == 0 else fifth), 0.42), 0.8)
        for k in (1, 2):
            for n in notes:
                T.put(i * 3 + k, reed(n, 0.2, attack=0.012), 0.22); T.put(i * 3 + k, pluck(n + 12, 0.22, damp=0.985), 0.16)
            T.put(i * 3 + k, brush(), 0.35)
    T.tune(ta, 0, reed, 0.8); T.tune(tb, 48, reed, 0.8)
    T.tune(ta, 96, reed, 0.62); T.tune(ta, 96, bells, 0.4, shift=12); T.tune(tb, 144, clarinet, 0.75); T.tune(tb, 144, reed, 0.35, shift=-12)
    return room(T.x)


def stomp():
    """Down the Shaft and Up Again: stride piano, clarinet, banjo, a foot on a crate."""
    a = ["C6", "A7", "D7", "G7", "C6", "A7", "D7/G7", "C6"]; b = ["E7", "E7", "A7", "A7", "D7", "D7", "G7", "G7"]
    ta = "G4:.5 C5:.5 E5:.5 G5:.5 A5 G5 | E5:.5 G5:.5 E5:.5 C#5:.5 A4:2 | A4:.5 D5:.5 F#5:.5 A5:.5 B5 A5 | F5:1.5 D5:.5 B4:2 | G4:.5 C5:.5 E5:.5 G5:.5 A5 G5 | G5:.5 A5:.5 G5:.5 E5:.5 C#5:2 | D5:.5 F#5:.5 A5 G5:.5 F5:.5 D5 | C5 E5:.5 C5:.5 r:2"
    tb = "B4:.5 E5:.5 G#5:.5 B5:.5 r:2 | G#5 E5 D5:2 | C#5:.5 E5:.5 A5:.5 C#6:.5 r:2 | A5 G5 E5:2 | D5:.5 F#5:.5 A5:.5 C6:.5 r:2 | A5 F#5 D5:2 | G5:.5 F5:.5 D5:.5 B4:.5 G4 G5 | r G5 A5 B5"
    solo = "C5:.5 E5:.5 G5:.5 E5:.5 C6:1 r | A5:.5 G5:.5 E5:.5 C#5:.5 E5:1 r | F#5:.5 E5:.5 D5:.5 F#5:.5 A5:1.5 C6:.5 | B5:.5 A5:.5 G5:.5 F5:.5 D5:2 | E5:.5 G5:.5 C6:.5 G5:.5 E5 C5 | C#5:.5 E5:.5 G5:.5 A5:.5 G5:2 | F#5:.5 A5:.5 C6 B5:.5 G5:.5 F5 | E5:.5 C5:.5 G4:.5 A4:.5 C5:2"
    form = a + a + b + a + a + a + b + a; T = Tape(len(form) * 4, 184, swing=0.13)
    for i, bar in enumerate(form):
        halves = bar.split("/") if "/" in bar else [bar, bar]
        for h, c in enumerate(halves):
            root, notes = chord(c, 52); at = i * 4 + h * 2
            r = low_note(root if h == 0 or "/" in bar else (root + 7) % 12)
            T.put(at, bass(r, 0.3), 0.75); T.put(at, piano(r + 12, 0.35), 0.5)
            for n in notes:
                T.put(at + 1, piano(n + 12, 0.2, 0.6), 0.34); T.put(at + 1, pluck(n + 12, 0.12, damp=0.97, bright=0.8, tone=6000), 0.3)
            T.put(at, tap(), 0.5); T.put(at + 1, brush(0.1), 0.8); T.put(at + 1.5, brush(0.05), 0.35)
    for k, (t, v, g) in enumerate(((ta, clarinet, 0.8), (ta, clarinet, 0.8), (tb, clarinet, 0.8), (ta, clarinet, 0.8), (solo, piano, 1.0), (solo, piano, 1.0), (tb, clarinet, 0.75), (ta, clarinet, 0.85))):
        T.tune(t, k * 32, v, g, **({"shift": 12} if v is piano else {"glide": 1.0}))
        if v is clarinet and k in (3, 7):
            T.tune(t, k * 32, reed, 0.3)
    return room(T.x)


def slow():
    """Last Lift Home: piano and a clarinet, late."""
    form = "Eb Cm Fm7 Bb7 Eb Cm Fm7 Bb7 Eb Eb7 Ab Abm Eb Bb7 Eb Eb".split() * 2; T = Tape(len(form) * 4, 74)
    tune = ("G4:1.5 Bb4:.5 Eb5:2 | D5:1.5 C5:.5 G4:2 | Ab4:1.5 C5:.5 Eb5:1.5 D5:.5 | D5 C5 Bb4:2 | G4:1.5 Bb4:.5 Eb5:2 | G5:1.5 F5:.5 Eb5:2 | C5 Eb5 F5 G5 | F5:3 r | "
            "G5:2 Eb5 Bb4 | Db5:2 C5 Bb4 | C5:1.5 Eb5:.5 Ab5:2 | B4:1.5 Eb5:.5 Ab5:2 | G5:1.5 F5:.5 Eb5 C5 | D5:1.5 Eb5:.5 F5:2 | Eb5:3 r | r:4")
    for i, c in enumerate(form):
        root, notes = chord(c, 51); r = low_note(root, 34)
        T.put(i * 4, piano(r, 2.6, 0.5), 0.6); T.put(i * 4, bass(r, 1.4), 0.4); T.put(i * 4 + 2, bass(low_note((root + 7) % 12, 34), 1.2), 0.32)
        for k, n in enumerate((notes + notes[::-1])[:6]):
            T.put(i * 4 + 0.67 * (k + 0.5) + 0.33, piano(n + (12 if k > 2 else 0), 1.6, 0.34), 0.42, human=0.02)
        for k in range(4):
            T.put(i * 4 + k, brush(0.5, 0.3, 1800, 6000), 0.35, human=0.02)
    T.tune(tune, 0, clarinet, 0.62, glide=0.6); T.tune(tune, 64, reed, 0.5); T.tune(tune, 64, clarinet, 0.3, shift=-12)
    return room(T.x, 0.9, 0.24)


def worn():
    """Halden Holiday, all that is left of it: thin, off centre, and stuck in one place."""
    a = "F Dm Gm C7 F Dm Gm C7 F F7 Bb Bbm F C7 F F".split(); T = Tape(len(a) * 4, 126, swing=0.09)
    tune = ("C5 F5:.5 G5:.5 A5 F5 | D5 F5 A5:2 | Bb5:.5 A5:.5 G5 D5 G5 | E5 G5 C5:2 | C5 F5:.5 G5:.5 A5 C6 | D6 C6 A5 F5 | G5:.5 A5:.5 Bb5 A5 G5 | C5:3 r | "
            "A5 A5:.5 G5:.5 F5 C5 | Eb5 F5 A5:2 | Bb5 D6:.5 C6:.5 Bb5 G5 | Bb5 Db6:.5 C6:.5 Bb5 F5 | A5 C6 A5 F5 | G5 E5 C5 E5 | F5:2 A5 C6 | F5:2 r:2")
    for i, c in enumerate(a):
        root, notes = chord(c, 53)
        for h in (0, 2):
            T.put(i * 4 + h, bass(low_note(root if h == 0 else (root + 7) % 12), 0.4), 0.7); T.put(i * 4 + h + 1, brush(), 0.5)
            for n in notes:
                T.put(i * 4 + h + 1, pluck(n + 12, 0.16, damp=0.975, bright=0.8, tone=6000), 0.4)
    T.tune(tune, 0, reed, 0.7); T.tune(tune, 0, clarinet, 0.4)
    bar = int(4 * T.beat * SR); x = T.x
    # The scratch: half of bar seven comes round four times before somebody thumps the case
    j = 6 * bar; turn = bar // 2
    x = np.concatenate([x[:j + turn], *[x[j:j + turn]] * 3, x[j + turn:]])
    n = len(x); turns = round(n / SR * 0.555); t = np.arange(n)
    x = np.interp(t + 0.0011 * SR * np.sin(2 * np.pi * turns * t / n) + 0.0004 * SR * np.sin(2 * np.pi * turns * 3 * t / n), t, x, period=n)
    x = press(np.tanh(2.2 * band(room(x), 420, 2900, 3) / np.abs(x).max() * 2), 0.6) + surface(n, 26, 0.012)
    for k in range(4):   # the needle jumping
        i = j + turn * (k + 1); x[i:i + 900] += np.exp(-np.arange(900) / 120) * np.sin(np.arange(900) * 0.05) * 0.4
    return x


# ---- Small sounds

def struck(freqs, decays, sec, amps=None, click=0.3, lo=300, hi=7000):
    t = time(sec); amps = amps or [1] * len(freqs)
    x = sum(a * np.sin(2 * np.pi * f * t + R.uniform(0, 1)) * np.exp(-t / d) for f, d, a in zip(freqs, decays, amps))
    return x + band(R.normal(0, 1, len(t)) * np.exp(-t / 0.003), lo, hi) * click * 3


def lay(sec, *parts):
    x = np.zeros(int(sec * SR))
    for at, s in parts:
        i = int(at * SR); s = s[:max(0, len(x) - i)]; x[i:i + len(s)] += s
    return x



def sounds():
    yield "hatch", lay(0.7, (0, band(R.normal(0, 1, int(0.3 * SR)), 500, 3500) * np.linspace(0.2, 0.6, int(0.3 * SR))), (0.3, struck([190, 420, 660, 1130], [0.12, 0.09, 0.07, 0.04], 0.4, click=0.9)))
    # Claws on pipe, a scuttle and a stop, a scuttle and a stop
    parts = []
    for burst in range(6):
        at = burst * 1.15 + R.uniform(0, 0.2)
        for k in range(R.integers(7, 14)):
            parts.append((at + k * R.uniform(0.045, 0.075), struck([R.uniform(700, 1100), R.uniform(1700, 2600), 3900], [0.05, 0.03, 0.015], 0.2, [0.5, 0.3, 0.2], 0.35) * R.uniform(0.2, 0.8)))
        n = int(0.55 * SR); parts.append((at + 0.1, band(R.normal(0, 1, n), 1800, 6000) * np.sin(np.pi * np.arange(n) / n) ** 2 * (0.4 + 0.6 * np.abs(np.sin(np.arange(n) * 0.0021))) * 0.5))
    yield "scratch", room(lay(8.2, *parts), 1.2, 0.35)
    n = int(9 * SR); t = np.arange(n) / SR
    groan = sum(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.03 * np.sin(2 * np.pi * 0.21 * t + k))) / SR) / (k + 1) for k, f in enumerate((58, 87.5, 131)))
    yield "pale", room((band(groan, 45, 600) * 0.5 + band(R.normal(0, 1, n), 120, 500) * 0.25) * np.sin(np.pi * t / 9) ** 2, 1.5, 0.5)
    # Three strokes of a soft pencil on painted wood
    strokes = []
    for at, sec in ((0.0, 0.16), (0.24, 0.12), (0.42, 0.3)):
        n = int(sec * SR); strokes.append((at, band(R.normal(0, 1, n), 1500, 7000) * (0.55 + 0.45 * np.abs(np.sin(np.arange(n) * 0.013))) * np.sin(np.pi * np.arange(n) / n) ** 0.6))
    yield "pencil", lay(0.8, *strokes)


def write(folder, name, x, peak, quality=0.35):
    (OUT / folder).mkdir(parents=True, exist_ok=True); x = x / max(np.abs(x).max(), 1e-9) * peak
    path = OUT / folder / f"{name}.ogg"
    with sf.SoundFile(path, "w", SR, 1, format="OGG", subtype="VORBIS", compression_level=1 - quality) as f:
        for i in range(0, len(x), 65536):   # libsndfile overflows its stack on long Vorbis blocks
            f.write(x[i:i + 65536].astype(np.float32))
    print(f"{folder}/{name}: {len(x) / SR:.1f} s, {path.stat().st_size // 1024} KB, rms {20 * np.log10(np.sqrt((x ** 2).mean())):.1f} dB")


if __name__ == "__main__":
    want = sys.argv[1:]
    for make in (worn, waltz, stomp, slow):
        if not want or make.__name__ in want:
            x = make()
            if make is not worn:
                x = press(x) + surface(len(x), 2.0, 0.0015)
            write("records", make.__name__, x, 0.8)
    if not want or "sounds" in want:
        for name, x in sounds():
            write("sounds", name, x * shape(len(x) / SR, 0.0005, min(0.05, len(x) / SR / 3)), 0.7)
