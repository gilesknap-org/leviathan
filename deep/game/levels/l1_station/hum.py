"""Makes the breakers' buzz: mains hum through a loose cabinet door. A seamless two seconds. Run: python hum.py"""
import subprocess
from pathlib import Path

import numpy as np

SR = 44100
t = np.arange(SR * 2) / SR
rng = np.random.default_rng(4)
x = sum(a * np.sin(2 * np.pi * f * t + p) for f, a, p in ((50, 0.5, 0), (100, 1.0, 0.4), (200, 0.45, 1.1), (300, 0.3, 0.2), (400, 0.16, 2.0), (600, 0.1, 0.7), (1100, 0.03, 0.1)))
rattle = np.fft.irfft(np.fft.rfft(rng.normal(size=t.size)) * np.exp(-((np.fft.rfftfreq(t.size, 1 / SR) - 2300) / 900) ** 2), t.size)
x = x * (1 + 0.12 * np.sin(2 * np.pi * 0.5 * t) + 0.08 * np.sin(2 * np.pi * 3 * t)) + rattle / rattle.std() * 0.16 * np.maximum(0, np.sin(2 * np.pi * 100 * t)) ** 3
x = (x / np.abs(x).max() * 0.5 * 32767).astype("<i2")
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", str(Path(__file__).parent / "audio/breaker_hum.ogg")], input=x.tobytes(), check=True)
