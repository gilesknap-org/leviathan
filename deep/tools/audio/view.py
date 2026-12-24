"""Contact sheet of waveforms and spectrograms: view.py out.png file [file ...]"""
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import soundfile as sf
from pathlib import Path
from scipy import signal

files = sys.argv[2:]
cols = min(4, len(files))
rows = -(-len(files) // cols)
fig, ax = plt.subplots(rows * 2, cols, figsize=(5.2 * cols, 3.3 * rows), squeeze=False,
                       gridspec_kw={"height_ratios": [1, 2.4] * rows})
for a in ax.flat:
    a.set_visible(False)
for i, f in enumerate(files):
    x, sr = sf.read(f, always_2d=True)
    m = x.mean(1)
    r, c = i // cols * 2, i % cols
    w, s = ax[r][c], ax[r + 1][c]
    w.set_visible(True), s.set_visible(True)
    k = max(1, len(m) // 1500)
    e = m[:len(m) // k * k].reshape(-1, k)
    w.fill_between(np.arange(len(e)) * k / sr, e.min(1), e.max(1), lw=0.3)
    w.set_ylim(-1, 1), w.set_xlim(0, len(m) / sr), w.set_title(f"{Path(f).stem} {len(m) / sr:.2f}s", fontsize=8)
    n = min(2048, max(64, len(m) // 8))
    fr, t, p = signal.stft(np.pad(m, n), sr, nperseg=n, noverlap=n - max(1, min(n // 4, len(m) // 300 + 1) if len(m) < n * 40 else n // 4))
    p = 20 * np.log10(np.abs(p) + 1e-7)
    s.pcolormesh(t - n / sr, np.maximum(fr, 15), p, vmin=p.max() - 80, vmax=p.max(), cmap="magma", shading="auto", rasterized=True)
    s.set_yscale("log"), s.set_ylim(30, sr / 2), s.set_xlim(0, len(m) / sr)
    for a in (w, s):
        a.tick_params(labelsize=6)
fig.tight_layout(pad=.4)
fig.savefig(sys.argv[1], dpi=70)
