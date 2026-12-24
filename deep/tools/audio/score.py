"""A stage to place sounds on. Loops are circular: every tail, reverb and all, folds back to the start."""
import json

import numpy as np

from dsp import *

BOOK = HERE / "stereo.json"


def spectrum_eq(x, points):
    """Zero-phase EQ over the whole length, so a loop stays a loop. points: (Hz, dB)."""
    n = len(x)
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1)
    g = np.interp(np.log(f), np.log([p[0] for p in points]), [p[1] for p in points])
    return np.fft.irfft(np.fft.rfft(x, axis=0) * (10 ** (g / 20))[:, None], n, axis=0)


class Stage:
    def __init__(self, sec: float, loop: bool = True):
        self.n, self.loop = n_(sec), loop
        self.dry = np.zeros((self.n, 2))
        self.sends: dict[str, np.ndarray] = {}

    def _put(self, bus, x, at):
        i = n_(at)
        if self.loop:
            i %= self.n
            while len(x):
                m = min(len(x), self.n - i)
                bus[i:i + m] += x[:m]
                x, i = x[m:], 0
        else:
            i = max(0, i)
            m = min(len(x), self.n - i)
            if m > 0:
                bus[i:i + m] += x[:m]

    def add(self, x, at=0.0, gain=1.0, p=0.0, dry=1.0, **send):
        if x.ndim == 1:
            x = pan(x, p)
        elif np.any(p):
            x = x * np.array([min(1, 1 - p), min(1, 1 + p)])
        if dry:
            self._put(self.dry, x * gain * dry, at)
        for room, g in send.items():
            self._put(self.sends.setdefault(room, np.zeros((self.n, 2))), x * gain * g, at)
        return self

    def hit(self, x, at, level, p=0.0, **send):
        """Add one event at a stated loudness: its loudest 200 ms, in LUFS."""
        y = x if x.ndim == 2 else np.stack([x, x], 1)
        return self.add(x, at, db(level - loud(y)), p, **send)

    def lay(self, x, level, p=0.0, at=0.0, **send):
        """Add a continuous layer at a stated loudness in LUFS."""
        return self.add(x, at, db(level - lufs(x if x.ndim == 2 else np.stack([x, x], 1))), p, **send)

    def mix(self) -> np.ndarray:
        out = self.dry.copy()
        for room, bus in self.sends.items():
            ir = _pad_ir(room, self.n) if self.loop else dsp_ir(room)
            if self.loop:
                out += np.fft.irfft(np.fft.rfft(bus, axis=0) * np.fft.rfft(ir, axis=0), self.n, axis=0)
            else:
                out += signal.oaconvolve(bus, ir, axes=0)[:self.n]
        return out


def dsp_ir(room):
    import dsp
    return dsp._ir(room, True)


def _pad_ir(room, n):
    return wrap(dsp_ir(room), n)


def ring3(x, fn):
    """Apply a process with memory to a loop: run three laps, keep the middle one."""
    n = len(x)
    return fn(np.concatenate([x, x, x]))[n:2 * n]


def steps(pattern: str):
    """'9..5..7.' to (step, velocity)."""
    return [(i, int(c) / 9) for i, c in enumerate(pattern.replace(" ", "").replace("|", "")) if c not in ".-"]


def note_book(name, folder, loop, note, tempo="", bpm=0, beats=0):
    import fcntl
    with open(BOOK, "a+") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        _write(name, folder, loop, note, tempo, bpm, beats)


def _write(name, folder, loop, note, tempo, bpm, beats):
    d = json.loads(BOOK.read_text() or "{}")
    d[name] = {"folder": folder, "loop": loop, "note": note, "tempo": tempo, "bpm": bpm, "beats": beats}
    BOOK.write_text(json.dumps(dict(sorted(d.items())), indent=1) + "\n")
