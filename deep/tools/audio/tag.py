"""Ask an audio-text model (LAION CLAP, needs torch and transformers) what each sound resembles.

tag.py [name glob ...]   Scores every file against its own description and against all the others plus some
descriptions of failure ("8-bit video game beep"). A machine opinion only, but it catches sounds that miss badly.
"""
import fnmatch
import sys

import numpy as np
import soundfile as sf
import soxr
import torch
from transformers import ClapModel, ClapProcessor

import dsp
from prompts import FAIL, WANT

M = "laion/larger_clap_general"
torch.set_num_threads(4)
model, proc = ClapModel.from_pretrained(M).eval(), ClapProcessor.from_pretrained(M)


def unit(o):
    o = o if torch.is_tensor(o) else o.pooler_output
    return torch.nn.functional.normalize(o, dim=-1).numpy()


texts = sorted(set(WANT.values())) + FAIL
with torch.no_grad():
    T = unit(model.get_text_features(**proc(text=texts, return_tensors="pt", padding=True)))
pats = sys.argv[1:] or ["*"]
files = [p for d in ("sfx", "music") for p in sorted((dsp.GAME / d).glob("*.ogg"))]
for p in files:
    key = p.stem if p.parent.name == "music" else p.stem.rsplit("_", 1)[0]
    if key not in WANT or not any(fnmatch.fnmatch(p.stem, a) for a in pats):
        continue
    x, sr = sf.read(p, always_2d=True, dtype="float32")
    if "step" in key:      # steps only make sense as walking
        fam = sorted(p.parent.glob(key + "_[0-9].ogg"))
        x = np.concatenate([np.resize(np.pad(sf.read(f, always_2d=True, dtype="float32")[0], ((0, sr), (0, 0)))[:sr // 2], (sr // 2, 1)) for f in fam * 2])
    x = np.pad(x.mean(1), (0, sr) if len(x) < 5 * sr else 0)[:sr * 10]   # a gap, or short sounds repeat into a drum pattern
    x = soxr.resample(x, sr, 48000)
    with torch.no_grad():
        e = unit(model.get_audio_features(**proc(audio=[x / (np.abs(x).max() + 1e-9) * .7], sampling_rate=48000, return_tensors="pt")))[0]
    s = T @ e
    o = np.argsort(-s)
    k = texts.index(WANT[key])
    print(f"{p.stem:22s} own {s[k]:.2f} rank {int(np.where(o == k)[0][0]) + 1:3d}/{len(texts)} | " + "; ".join(f"{texts[i][:38]} {s[i]:.2f}" for i in o[:3]), flush=True)
