"""Objective checks on the encoded files: check.py [glob ...]   Prints one row per file, flags anything out of range."""
import json
import sys

import numpy as np
import soundfile as sf
from scipy import signal
from scipy.ndimage import median_filter

import dsp

# meant to hold a note
TONAL = {"ui_accept", "ui_back", "secret", "pickup_amber", "objective", "checkpoint", "bench_upgrade", "power_up", "low_health"}
BANDS = ((20, 120), (120, 500), (500, 2000), (2000, 6000), (6000, 20000))


def whistle(m: np.ndarray) -> tuple[float, float]:
    """The narrow line that stands furthest above its neighbourhood for most of the file (dB, Hz), 900 Hz and up."""
    n = min(8192, len(m) // 4 * 2)
    if n < 1024:
        return 0, 0
    f, _, p = signal.stft(m, dsp.SR, nperseg=n, noverlap=n // 2)
    p = 10 * np.log10(np.abs(p) ** 2 + 1e-14)
    loud = p.max(0) > p.max() - 40
    p = np.percentile(p[:, loud], 40, axis=1)
    over = p - median_filter(p, max(9, int(500 / f[1]) | 1))
    over[(f < 900) | (f > 15000) | (p < p.max() - 45)] = 0
    k = over.argmax()
    return over[k], f[k]


def seam_step(x: np.ndarray) -> float:
    """Jump across the loop point against the usual sample-to-sample movement; about 1 means inaudible."""
    m = x.mean(1)
    j = np.r_[m[-3:], m[:3]]
    usual = np.percentile(np.abs(np.diff(m)), 99) + 1e-9
    return np.abs(np.diff(j)).max() / usual


def seam_level(x: np.ndarray) -> float:
    """Level change across the loop point in dB, compared with the largest seen elsewhere at the same scale."""
    m = x.mean(1)
    w = dsp.n_(.25)
    a, b = np.sqrt((m[-w:] ** 2).mean()), np.sqrt((m[:w] ** 2).mean())
    return 20 * np.log10((b + 1e-9) / (a + 1e-9))


def look(path) -> dict:
    x, sr = sf.read(path, always_2d=True)
    m = x.mean(1)
    s = np.abs(np.fft.rfft(m)) ** 2
    f = np.fft.rfftfreq(len(m), 1 / sr)
    tot = s[(f > 20)].sum() + 1e-20
    e = dsp.rms_env(m, .05)
    quiet = e < db_max(e) * dsp.db(-60)
    w = whistle(m)
    long = path.parent.name == "music" or path.stem.startswith("amb_")
    d = {"sr": sr, "ch": x.shape[1], "sec": len(m) / sr, "peak": 20 * np.log10(np.abs(x).max() + 1e-9),
         "lufs": dsp.lufs(x) if long else dsp.loud(x), "dc": x.mean(0).max(), "clip": int((np.abs(x) > .999).sum()),
         "cen": (s * f).sum() / tot, "bands": [round(100 * s[(f >= a) & (f < b)].sum() / tot) for a, b in BANDS],
         "whistle": w, "silent": quiet.mean(), "step": seam_step(x), "level": seam_level(x)}
    if x.shape[1] == 2:
        d["corr"] = np.corrcoef(x[:, 0], x[:, 1])[0, 1]
    return d


def db_max(e):
    return e.max()


if __name__ == "__main__":
    man = json.loads((dsp.GAME / "sfx" / "manifest.json").read_text()) if (dsp.GAME / "sfx" / "manifest.json").exists() else {}
    pats = sys.argv[1:] or ["sfx/*.ogg", "music/*.ogg"]
    files = sorted({p for a in pats for p in dsp.GAME.glob(a)})
    print(f"{'file':26s} {'sec':>6s} {'peak':>5s} {'loud':>6s} {'cen':>5s}  sub low mid pre air  {'whistle':>11s} silent  seam    flags")
    bad = 0
    for p in files:
        d = look(p)
        key = p.stem if p.parent.name == "music" else p.stem.rsplit("_", 1)[0]
        import build
        if not dsp.SFX:
            build.load()
        loop = man.get(key, {}).get("loop", dsp.SFX.get(key, {}).get("loop", False))
        fl = []
        fl += ["RATE"] * int(d["sr"] != 44100) + ["CLIP"] * int(d["clip"] > 0) + ["DC"] * int(abs(d["dc"]) > .003) + ["PEAK"] * int(d["peak"] > -.8)
        fl += ["WHISTLE"] * int(d["whistle"][0] > 26) + ["SILENT"] * int(d["silent"] > .5) + ["SUB"] * int(d["bands"][0] > 85)
        if key in TONAL:
            fl = [f for f in fl if f != "WHISTLE"]
        if loop:
            fl += ["SEAM"] * int(d["step"] > 2.5) + ["STEP"] * int(abs(d["level"]) > 9)
        bad += bool(fl)
        s = f"{d['step']:4.1f} {d['level']:+5.1f}" if loop else " " * 10
        print(f"{p.stem:26s} {d['sec']:6.2f} {d['peak']:5.1f} {d['lufs']:6.1f} {d['cen']:5.0f}  " + " ".join(f"{b:3d}" for b in d["bands"])
              + f"  {d['whistle'][0]:4.0f}@{d['whistle'][1]:5.0f}  {d['silent'] * 100:3.0f}%  {s}  {' '.join(fl)}" + (f" corr {d['corr']:.2f}" if 'corr' in d else ""))
    print(f"{len(files)} files, {sum(p.stat().st_size for p in files) / 1e6:.1f} MB, {bad} flagged")
