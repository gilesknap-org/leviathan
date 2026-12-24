"""Makes this level's own sound: a waltz on somebody's gramophone, heard through a steel door. Written and synthesised here. Run: python sounds.py"""
import subprocess
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

SR = 44100
OUT = Path(__file__).parent / "audio"
rng = np.random.default_rng(9)
BEAT = 60 / 104
# One row a bar: chord root and shape, then (note, beats). Notes are semitones above D4; None rests
TUNE = [
    ("D", [(7, 1), (4, 1), (7, 1)]), ("D", [(9, 2), (7, 1)]), ("G", [(5, 1), (9, 1), (12, 1)]), ("G", [(11, 2), (9, 1)]),
    ("A", [(7, 1), (4, 1), (2, 1)]), ("A", [(1, 2), (2, 1)]), ("D", [(4, 1), (2, 1), (4, 1)]), ("D", [(7, 3)]),
    ("D", [(7, 1), (4, 1), (7, 1)]), ("B", [(9, 1.5), (11, 0.5), (12, 1)]), ("G", [(14, 2), (12, 1)]), ("G", [(9, 1), (12, 1), (9, 1)]),
    ("A", [(7, 1.5), (9, 0.5), (7, 1)]), ("A", [(4, 1), (2, 1), (1, 1)]), ("D", [(2, 3)]), ("D", [(None, 1), (2, 1), (4, 1)]),
]
CHORDS = {"D": (-24, (-12, -8, -5)), "G": (-19, (-12, -7, -3)), "A": (-29, (-11, -8, -5)), "B": (-27, (-12, -8, -3))}


def reed(note, sec, bright=6):
    """An accordion's pair of reeds, a hair apart."""
    f = 293.66 * 2 ** (note / 12); q = np.arange(int(SR * sec)) / SR
    x = sum(np.sin(2 * np.pi * f * d * k * q + k) / k ** 1.3 for d in (0.9975, 1.0025) for k in range(1, bright))
    a = np.minimum(q / 0.045, 1) * np.minimum((sec - q) / 0.07, 1); return x * np.clip(a, 0, 1)


def low(x, f, order=2): return sosfilt(butter(order, f, "lowpass", fs=SR, output="sos"), x)


def main():
    total = int(len(TUNE) * 3 * BEAT * SR); x = np.zeros(total + SR)
    def put(at, y, gain):
        i = int(at * SR); x[i:i + len(y)] += y * gain
    for bar, (chord, notes) in enumerate(TUNE):
        at = bar * 3 * BEAT; root, triad = CHORDS[chord]
        put(at, reed(root, BEAT * 0.9, 4), 0.55)
        for beat in (1, 2):
            for n in triad:
                put(at + beat * BEAT + 0.012, reed(n, BEAT * 0.42, 5), 0.16)
        for n, beats in notes:
            if n is not None:
                put(at + rng.uniform(0, 0.018), reed(n, beats * BEAT * 0.96), 0.5)
            at += beats * BEAT
    x[:SR] += x[total:]; x = x[:total]
    # The record is not quite round: one slow wobble a turn
    q = np.arange(total); turns = round(total / SR * 1.3); x = np.interp(q + 14 * np.sin(2 * np.pi * turns * q / total), q, x)
    ir = low(rng.normal(size=int(SR * 1.1)), 1400) * np.exp(-np.arange(int(SR * 1.1)) / SR * 6)
    y = fftconvolve(np.concatenate([x, x]), ir)[total:2 * total]; x = x / np.abs(x).max() + 0.5 * y / np.abs(y).max()
    dust = np.zeros(total); dust[rng.integers(0, total, 420)] = rng.uniform(-1, 1, 420); x = x + 0.5 * dust
    # Through steel: twice round so the filter has no seam
    x = low(np.concatenate([x, x]), 620, 2)[total:]
    OUT.mkdir(exist_ok=True); x = x / np.abs(x).max() * 0.6
    p = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", str(OUT / "waltz_far.ogg")], stdin=subprocess.PIPE)
    p.communicate(x.astype(np.float32).tobytes()); print("waltz_far", round(total / SR, 1), "s")


main()
