"""Makes every sound of the quiet puzzles with numpy: the notes in five voices, and the small mechanical noises.
Run: python sounds.py [names...]     Own work, CC0. Output: game/puzzles/audio"""
import json
import sys
import zlib
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import butter, fftconvolve, sosfilt

SR = 44100
GAME = Path(__file__).resolve().parents[2] / "game"
OUT = GAME / "puzzles" / "audio"
NOTES = json.loads((GAME / "puzzles" / "phrases.json").read_text())["notes"]
FILES = {"D": "d", "F": "f", "F#": "fs", "G": "g", "A": "a", "Bb": "bb", "C": "c", "D2": "d2"}
rng = np.random.default_rng(1)


# ---- tools -----------------------------------------------------------------

def t_(sec): return np.arange(int(sec * SR)) / SR
def hz(midi): return 440.0 * 2 ** ((midi - 69) / 12)
def noise(n): return rng.standard_normal(int(n))
def band(x, lo, hi, order=2): return sosfilt(butter(order, [lo, min(hi, SR * .49)], "band", fs=SR, output="sos"), x)
def low(x, f, order=2): return sosfilt(butter(order, f, "low", fs=SR, output="sos"), x)
def high(x, f, order=2): return sosfilt(butter(order, f, "high", fs=SR, output="sos"), x)
def env(t, attack, decay): return np.clip(t / attack, 0, 1) ** 1.5 * np.exp(-np.maximum(t - attack, 0) / decay)
def pad(x, sec): return np.concatenate([x, np.zeros(max(int(sec * SR) - len(x), 0))])


def room(x, sec=1.4, wet=.25, dark=3500, pre=.012):
    """A plain dense tail, darker as it dies."""
    n = int(sec * SR); t = np.arange(n) / SR
    tail = low(noise(n), dark) * np.exp(-t * 6.2 / sec) + .6 * low(noise(n), dark * .3) * np.exp(-t * 4.5 / sec)
    tail[:int(pre * SR)] = 0; tail /= np.sqrt(np.sum(tail ** 2))
    return np.concatenate([x, np.zeros(n)]) + wet * fftconvolve(np.concatenate([x, np.zeros(n)]), tail)[:len(x) + n]


def put(track, x, at, gain=1.0):
    i = int(at * SR); n = min(len(x), len(track) - i)
    if n > 0: track[i:i + n] += x[:n] * gain
    return track


def ring(freqs, decays, gains, sec, attack=.0012):
    t = t_(sec); return sum(g * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * env(t, attack, d) for f, d, g in zip(freqs, decays, gains))


def knock(f, sec=.12, hard=.5, body=(1, 1.63, 2.41, 3.7), damp=.03):
    """Wood, iron or stone being touched: a few short modes and a click."""
    t = t_(sec); x = ring([f * b for b in body], [damp / (1 + .4 * i) for i in range(len(body))], [1 / (1 + i) for i in range(len(body))], sec, .0008)
    return x + hard * band(noise(len(t)), f * 1.5, f * 9) * np.exp(-t / .004)


def finish(x, peak=-3.0, fade=.03, trim=True):
    x = high(np.asarray(x, float), 28); n = int(fade * SR)
    if trim:
        loud = np.nonzero(np.abs(x) > np.abs(x).max() * .0012)[0]; x = x[:min(loud[-1] + n, len(x))]
    x[-n:] *= np.linspace(1, 0, n) ** 2
    return x / np.abs(x).max() * 10 ** (peak / 20)


def seamless(x, over=.5):
    n = int(over * SR); k = np.sqrt(np.linspace(0, 1, n)); y = x[n:].copy(); y[-n:] = y[-n:] * k[::-1] + x[:n] * k; return y


def save(name, x):
    with sf.SoundFile(OUT / f"{name}.ogg", "w", SR, 1, format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(x), 8192): f.write(x[i:i + 8192])


# ---- the voices ------------------------------------------------------------
# Every one sings the same seven notes. They must sit well over D and G drones and on top of each other.

def brass(f):
    """Dr Vance's tongue of brass, struck with a felted finger."""
    x = ring([f, f * 1.0015, f * 2.756, f * 4.0, f * 5.404, f * .5], [1.5, 1.15, .42, .5, .16, .7], [1, .5, .2, .11, .07, .12], 3.6, .003)
    t = t_(.03); x = put(x, band(noise(len(t)), 900, 4200) * np.exp(-t / .006), 0, .12)
    return room(x, 1.1, .16, 4200)


def wall(f):
    """What comes back out of the rock: no beginning, a long way in, with something like breath in it."""
    t = t_(3.6); a = np.clip(t / .16, 0, 1) ** 1.4 * np.exp(-np.maximum(t - .5, 0) / .85)
    drift = 1 + .0016 * np.sin(2 * np.pi * 4.3 * t + 1) * np.clip(t - .4, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * drift) / SR
    x = np.sin(ph) + .55 * np.sin(ph * .5 + .4) + .24 * np.sin(2 * ph + 1) + .1 * np.sin(3 * ph) + .3 * np.sin(ph * 1.0035)
    air = band(noise(len(t)), f * .92, f * 1.08, 1) * .5 + band(noise(len(t)), 300, 1100, 1) * .05
    return room(low((x + air) * a, 2200), 2.8, .85, 1900, .03)


def stone(f):
    """A standing stone, humming: two almost equal rings that beat, and grit under the palm."""
    t = t_(4.2); a = np.clip(t / .09, 0, 1) * np.exp(-t / 1.35)
    x = np.sin(2 * np.pi * f * t) + .8 * np.sin(2 * np.pi * (f + 1.7) * t) + .35 * np.sin(2 * np.pi * f * .5 * t) + .22 * np.sin(2 * np.pi * f * 2.09 * t) * np.exp(-t / .5) + .1 * np.sin(2 * np.pi * f * 3.4 * t) * np.exp(-t / .25)
    grit = band(noise(len(t)), 500, 2600) * np.exp(-t / .05) * .1
    return room(x * a + grit, 1.6, .3, 3000)


def choir(f, sec, people, vowel, breath):
    t = t_(sec); x = np.zeros(len(t))
    for i in range(people):
        rate, depth, off = rng.uniform(4.4, 5.6), rng.uniform(.0025, .0055), rng.uniform(-.004, .004)
        ph = 2 * np.pi * np.cumsum(f * (1 + off + depth * np.sin(2 * np.pi * rate * t + rng.uniform(0, 6)) * np.clip(t * 1.5 - .2, 0, 1))) / SR + rng.uniform(0, 6)
        for h in range(1, 13):
            g = sum(w * np.exp(-((f * h - c) / b) ** 2) for c, b, w in vowel) + .02 / h
            x += g * np.sin(h * ph + rng.uniform(0, 6))
    x /= np.abs(x).max(); air = band(noise(len(t)), f * 1.8, f * 4.5, 1); return x + breath * air / np.abs(air).max()


def garden(f):
    """A flower: small, near, almost a child's 'oo'."""
    t = t_(2.6); a = np.clip(t / .07, 0, 1) ** 1.3 * np.exp(-np.maximum(t - .35, 0) / .6)
    bell = ring([f * 2, f * 3.01, f * 4.2], [.5, .25, .12], [.2, .08, .05], 2.6, .004)
    return room(choir(f, 2.6, 3, ((420, 190, 1), (900, 260, .28), (2600, 500, .05)), .12) * a + bell, 1.9, .42, 3600, .02)


def her(f):
    """All of her at once: a choir with the ground under it."""
    t = t_(5.0); a = np.clip(t / .3, 0, 1) ** 1.5 * np.exp(-np.maximum(t - 1.1, 0) / 1.2)
    high_ = choir(f, 5.0, 7, ((520, 240, 1), (950, 320, .45), (2700, 600, .06)), .1)
    under = choir(f * .5, 5.0, 5, ((330, 180, 1), (700, 260, .3)), .06)
    x = .8 * high_ + .75 * under + .5 * np.sin(2 * np.pi * f * .25 * t)
    return room(x * a, 3.6, .8, 2600, .03)


VOICES = {"brass": brass, "wall": wall, "stone": stone, "garden": garden, "her": her}


# ---- small mechanical noises -------------------------------------------------

def tick(i): return room(knock([1250, 1420, 1130][i], .09, .5, damp=.012), .2, .08)
def settle(i): return room(knock([310, 270, 345][i], .2, .35, damp=.035) + .5 * pad(knock([1500, 1350, 1700][i], .05, .3, damp=.006), .2)[:int(.2 * SR)], .35, .12)
def grab(i): t = t_(.09); return knock([520, 610][i], .09, .2, damp=.012) + .25 * band(noise(len(t)), 700, 3500) * env(t, .01, .02)
def stuck(i): x = np.zeros(int(.3 * SR)); put(x, knock(170 + 15 * i, .2, .5, damp=.03), 0); put(x, knock(150, .2, .3, damp=.025), .07, .5); return room(x, .3, .1)


def servo(i):
    t = t_([.5, .38][i]); f = 240 + 190 * np.sin(np.pi * t / t[-1]) ** .7; ph = 2 * np.pi * np.cumsum(f) / SR
    x = (np.sin(ph) + .5 * np.sin(2 * ph) + .3 * np.sin(5.02 * ph)) * np.sin(np.pi * t / t[-1]) ** .5
    return .6 * x + .3 * band(noise(len(t)), 1500, 4500) * np.sin(np.pi * t / t[-1])


def radio(i):
    t = t_(.16); x = band(noise(len(t)), 900, 3400) * env(t, .003, .05); return x + .5 * pad(knock(900, .06, .5, damp=.008), .16)[:len(t)]


def lamp_swell(_):
    """The lamp says yes: the drone of D and A, opening like a hand."""
    t = t_(4.0); x = np.zeros(len(t))
    for m, g, d in ((50, .8, 0), (57, .6, .05), (62, 1, .1), (69, .7, .25), (74, .45, .45), (81, .2, .7)):
        a = np.clip((t - d) / .5, 0, 1) ** 1.6 * np.exp(-np.maximum(t - d - .5, 0) / 1.1)
        x += g * a * (np.sin(2 * np.pi * hz(m) * t) + .5 * np.sin(2 * np.pi * hz(m) * 1.003 * t) + .15 * np.sin(4 * np.pi * hz(m) * t))
    return room(x, 2.6, .5, 3000)


def paper(i):
    t = t_([.28, .34, .22][i]); a = np.abs(low(noise(len(t)), 40)); a /= a.max()
    return high(band(noise(len(t)), 1200, 9000), 900) * a ** 1.5 * np.sin(np.pi * t / t[-1]) ** .6


def peg(i): x = np.zeros(int(.25 * SR)); put(x, knock(820 + 90 * i, .1, .6, damp=.014), .02); put(x, knock(1300 + 70 * i, .06, .4, damp=.008), .055, .5); return room(x, .25, .1)


def pipe_turn(i):
    """A cast pipe going round a quarter in its flanges: grind, then home."""
    t = t_(.42); a = np.sin(np.pi * np.clip(t / .3, 0, 1)) ** .7
    grind = band(noise(len(t)), 260, 900) * a * (1 + .7 * np.sin(2 * np.pi * (34 + 5 * i) * t)) * .5
    x = grind + .1 * band(noise(len(t)), 2200, 5000) * a
    f = 205 + 17 * i; put(x, ring([f, f * 2.32, f * 3.9, f * 6.1], [.09, .07, .04, .02], [1, .6, .35, .2], .14), .27, 1.0)
    return room(x, .7, .2, 2600)


def steam_loop(_):
    x = noise(6 * SR); return seamless(band(x, 1700, 9000, 1) + .4 * band(x, 500, 1500, 1))


def steam_low_loop(_):
    """Steam going along inside iron."""
    n = 7 * SR; x = band(noise(n), 110, 420, 2) + .25 * band(noise(n), 600, 1500, 1); a = .8 + .2 * low(noise(n), 1.5) / .008
    return seamless(x * np.clip(a, .5, 1.3))


def boiler_loop(_):
    """Fire behind an iron door, and the draught."""
    n = 9 * SR; x = 1.4 * low(noise(n), 130) + .3 * band(noise(n), 200, 700, 1)
    for _ in range(46): put(x, band(noise(900), 900, 5200) * np.exp(-np.arange(900) / 130), rng.uniform(0, 8.9), rng.uniform(.05, .4))
    return seamless(x)


def boil_loop(_):
    n = 6 * SR; x = .12 * band(noise(n), 200, 900)
    for _ in range(170):
        k = t_(.07); f = rng.uniform(300, 900); put(x, np.sin(2 * np.pi * f * (k + 5 * k * k)) * env(k, .004, .016), rng.uniform(0, 5.9), rng.uniform(.1, .5))
    return seamless(x)


def whistle(_):
    """The tea urn has something to say. It finds D and A on the way up."""
    t = t_(4.2); up = np.clip(t / 1.1, 0, 1); f = 520 + (hz(74) - 520) * (1 - (1 - up) ** 3); f = f * (1 + .006 * np.sin(2 * np.pi * 6.1 * t))
    a = np.clip(t / .7, 0, 1) ** 2 * np.clip((4.0 - t) / 1.2, 0, 1)
    ph = 2 * np.pi * np.cumsum(f) / SR; x = np.sin(ph) + .35 * np.sin(ph * 1.4983) * up + .16 * np.sin(2 * ph)
    return room((x + .22 * band(noise(len(t)), 700, 5000, 1)) * a, 1.3, .3)


def ice(i):
    """Frost letting go of iron: small cracks and a slide."""
    x = np.zeros(int(1.5 * SR))
    for _ in range(26): put(x, knock(rng.uniform(1500, 5200), .05, .9, damp=.005), rng.uniform(0, 1) ** 1.5 * 1.1, rng.uniform(.1, 1))
    t = t_(.9); put(x, band(noise(len(t)), 700, 3800) * env(t, .2, .2), .15 + .2 * i, .3); return room(x, .9, .2)


def flap(i): x = np.zeros(int(.4 * SR)); put(x, knock(430 + 40 * i, .15, .6, damp=.02), 0); put(x, knock(690 + 40 * i, .15, .6, damp=.016), .06, .7); return room(x, .5, .15)
def clunk(i): f = [92, 104][i]; x = ring([f, f * 1.9, f * 3.3, f * 5.2], [.16, .1, .06, .04], [1, .7, .4, .25], .5); return room(x + pad(knock(f * 4, .1, .7, damp=.012), .5)[:len(x)], .9, .25)


def handbell(_): return room(ring([1174.7, 2354, 3525, 4720], [1.0, .5, .3, .2], [1, .4, .25, .12], 2.2), .8, .15)


# switchyard

def engine_start(i):
    """A battery motor taking the load: contactor, then the whine coming up."""
    t = t_(1.3); f = 46 + 70 * np.clip(t / 1.1, 0, 1) ** 1.3; ph = 2 * np.pi * np.cumsum(f) / SR
    x = (np.sin(ph) + .6 * np.sin(2 * ph) + .3 * np.sin(5 * ph) + .22 * np.sin(11 * ph)) * np.clip(t / .15, 0, 1) * np.clip((1.3 - t) / .5, 0, 1) * .6
    put(x, knock(310, .12, .8, damp=.018), 0, .8); return room(x, .8, .2)


def engine_loop(_):
    n = 6 * SR; t = np.arange(n) / SR; w = lambda f: np.round(f * 5.5) / 5.5
    x = sum(g * np.sin(2 * np.pi * w(f) * t + p) for f, g, p in ((58, 1, 0), (116, .6, 1), (174, .3, 2), (290, .2, 0), (638, .12, 1), (640.5, .1, 2)))
    x = x * (1 + .12 * np.sin(2 * np.pi * w(7) * t)) + .8 * band(noise(n), 60, 260) + .12 * band(noise(n), 900, 2600); return seamless(x)


def rail_joint(i):
    x = np.zeros(int(.5 * SR))
    for k, at in enumerate((0, .13 + .02 * i)): put(x, knock([205, 190, 220][i], .2, .7, damp=.03) + .4 * pad(knock(880, .06, .4, damp=.01), .2)[:int(.2 * SR)], at, 1 - .3 * k)
    return room(x, .9, .22)


def wagon_touch(i):
    x = ring([146 + 9 * i, 312, 521, 933, 1490], [.3, .22, .16, .1, .06], [1, .7, .5, .35, .2], .9)
    put(x, ring([139, 300, 505, 910], [.2, .14, .1, .06], [1, .6, .4, .3], .5), .085, .55); put(x, band(noise(6000), 400, 3000) * np.exp(-np.arange(6000) / 900), 0, .5); return room(x, 1.4, .3)


def points(i):
    t = t_(.3); x = pad(.5 * band(noise(len(t)), 500, 2600) * np.sin(np.pi * t / .3) ** .5, .7)
    put(x, ring([268 + 14 * i, 611, 1040, 1711], [.16, .12, .07, .05], [1, .6, .4, .3], .4), .2, 1.1); return room(x, 1.1, .25)


def gate_lift(_):
    """Chain over a wheel, and a counterweight that has waited a long time."""
    x = np.zeros(int(3.9 * SR))
    for k in range(34): put(x, knock(rng.uniform(640, 900), .07, .6, damp=.012), .05 + k * .1 + rng.uniform(-.01, .01), .3 + .2 * rng.random())
    n = int(3.5 * SR); put(x, band(noise(n), 90, 330) * np.sin(np.pi * np.arange(n) / n) ** .5, .1, .5); put(x, ring([88, 171, 296, 455], [.5, .3, .2, .1], [1, .6, .4, .2], 1.0), 3.35, 1.6)
    return room(x, 1.8, .3)


# railway: everything the size of a shoe

def toy_loop(_):
    n = 4 * SR; x = .15 * band(noise(n), 800, 4200)
    for k in range(32): put(x, knock(1900 if k % 2 else 1700, .04, .5, damp=.006), k * .125, .35 if k % 4 < 2 else .12)
    t = np.arange(n) / SR; return seamless(x + .1 * np.sin(2 * np.pi * 220 * t) * (1 + .4 * np.sin(2 * np.pi * 8 * t)), .25)


def toy_whistle(i):
    t = t_(.62); a = np.clip(t / .03, 0, 1) * np.clip((.62 - t) / .12, 0, 1); a[int(.2 * SR):int(.25 * SR)] *= .15
    f = [hz(81), hz(86), hz(79)][i]; return room((np.sin(2 * np.pi * f * t) + .7 * np.sin(2 * np.pi * f * 1.26 * t) + .12 * band(noise(len(t)), 1500, 6000)) * a, .5, .15)


def toy_click(i): x = np.zeros(int(.14 * SR)); put(x, knock(2100 + 160 * i, .05, .6, damp=.006), 0); put(x, knock(1500, .05, .4, damp=.007), .035, .7); return room(x, .2, .08)
def toy_bell(i): return room(ring([hz([86, 81, 74][i]), hz([86, 81, 74][i]) * 2.76, hz([86, 81, 74][i]) * 5.4], [.8, .3, .12], [1, .35, .15], 1.6), .5, .12)


def turntable(i):
    t = t_(.55); a = np.sin(np.pi * t / .55) ** .6; x = .4 * band(noise(len(t)), 700, 2400) * a
    for k in range(9): put(x, knock(1350, .04, .5, damp=.006), .03 + k * .055, .5)
    return room(x, .25, .08)


# lens

def shutter(i):
    """Brass leaves sliding over each other."""
    t = t_(.5); x = pad(high(band(noise(len(t)), 1800, 8000), 1500) * np.sin(np.pi * np.clip(t / .42, 0, 1)) ** .5 * .5, .7)
    for k in range(6): put(x, ring([2300 + 170 * k, 3900 + 90 * i], [.03, .02], [1, .5], .1), .05 + k * .058, .45)
    put(x, ring([640 + 20 * i, 1490, 2570], [.12, .08, .05], [1, .6, .4], .3), .4, .9); return room(x, .9, .25)


def prism(i):
    """Glass turned in a brass collar: a wet finger on a rim, not quite a note."""
    f = hz([86, 81, 88][i]); t = t_(1.4); a = np.clip(t / .2, 0, 1) ** 2 * np.exp(-np.maximum(t - .3, 0) / .35); return room((np.sin(2 * np.pi * f * t) + .3 * np.sin(2 * np.pi * f * 2.32 * t)) * a * (1 + .15 * np.sin(2 * np.pi * 11 * t)), 1.3, .4)


def far_horn(i):
    """A mark along the coast has been lit, and says so. Four of them make the drone the whole score stands on."""
    f = hz([38, 45, 50, 57][i]); t = t_(3.4); a = np.clip(t / .35, 0, 1) ** 1.5 * np.clip((3.2 - t) / 1.1, 0, 1)
    x = sum(np.sin(2 * np.pi * f * h * t * (1 + .0007 * h) + h) / h ** (.9 + .5 * (h > 5)) for h in range(1, 14)); return room(low(x * a, 900), 3.2, .9, 1200, .06)


# post_2, ring, locks

def stone_slide(i):
    n = int([.9, 1.1, .8][i] * SR); t = np.arange(n) / n; a = np.sin(np.pi * np.clip(t * 1.05, 0, 1)) ** .5
    x = band(noise(n), 90, 480) + .5 * band(noise(n), 700, 2600) * (.5 + .5 * np.abs(low(noise(n), 25)) / .02); x = x / np.abs(x).max() * a
    put(x, knock(118, .25, .5, damp=.05), t[-1] * n / SR - .28, .9); return room(x, 1.8, .4, 2200)


def water_loop(_):
    n = 8 * SR; x = band(noise(n), 300, 2400, 1) * (.7 + .3 * low(noise(n), 2) / .007)
    for _ in range(260): k = t_(.06); f = rng.uniform(420, 1500); put(x, np.sin(2 * np.pi * f * (k + 4 * k * k)) * env(k, .003, .012), rng.uniform(0, 7.9), rng.uniform(.05, .35))
    return seamless(x)


def sluice(i):
    x = np.zeros(int(1.3 * SR))
    for k in range(7): put(x, knock(420 + 25 * k, .08, .7, damp=.014), .04 + k * .085, .5)
    n = int(.9 * SR); put(x, band(noise(n), 200, 1800) * np.linspace(0, 1, n) ** 2 * np.linspace(1, .3, n), .3, .7); return room(x, 1.2, .3)


def boat_knock(i): return room(knock([235, 262][i], .2, .3, body=(1, 1.4, 2.2, 3.1), damp=.045), 1.0, .25)


# rhythm, duet

def nerve(i):
    """One spark along a thread: a plucked gut string with light in it. Four, for four threads: D F# A D would be too happy, so D G A C."""
    f = hz([62, 67, 69, 72][i]); n = int(.9 * SR); d = int(SR / f); buf = low(noise(d), 4000); out = np.zeros(n)
    for k in range(0, n, d):
        m = min(d, n - k); out[k:k + m] = buf[:m]; buf = .496 * (buf + np.roll(buf, 1))
    t = np.arange(n) / SR; return room(out / np.abs(out).max() + .3 * np.sin(2 * np.pi * f * 4 * t) * np.exp(-t / .03) + .5 * np.sin(2 * np.pi * f * .5 * t) * env(t, .01, .16), 1.6, .4, 2400, .02)


def nerve_calm(_):
    """A long breath let go."""
    t = t_(4.2); a = np.clip(t / 1.1, 0, 1) ** 1.6 * np.clip((4.0 - t) / 2.4, 0, 1); x = band(noise(len(t)), 180, 900, 1) * a
    for m in (50, 57, 62, 66): x = x + .5 * np.abs(x).max() * np.sin(2 * np.pi * hz(m) * t + m) * a ** 1.4 * (.35 if m == 66 else .6)
    return room(x, 3.0, .7, 1800)


def bloom(i):
    """A flower opening: silk, and three small bells that were inside it."""
    t = t_(1.0); x = pad(high(noise(len(t)), 3000) * np.sin(np.pi * t) ** 2 * .1, 2.4)
    for k, m in enumerate([(74, 78, 81), (69, 74, 78), (78, 81, 86)][i]): put(x, ring([hz(m), hz(m) * 2.01, hz(m) * 3.9], [.7, .35, .12], [1, .25, .1], 1.6, .006), .25 + k * .14, .6)
    return room(x, 2.2, .5, 4200)


SMALL = {tick: 3, settle: 3, grab: 2, stuck: 2, servo: 2, radio: 1, lamp_swell: 1, paper: 3, peg: 3, pipe_turn: 4, steam_loop: 1, steam_low_loop: 1,
         boiler_loop: 1, boil_loop: 1, whistle: 1, ice: 2, flap: 3, clunk: 2, handbell: 1,
         engine_start: 2, engine_loop: 1, rail_joint: 3, wagon_touch: 2, points: 2, gate_lift: 1, toy_loop: 1, toy_whistle: 3, toy_click: 3, toy_bell: 3, turntable: 2,
         shutter: 2, prism: 3, far_horn: 4, stone_slide: 3, water_loop: 1, sluice: 2, boat_knock: 2, nerve: 4, nerve_calm: 1, bloom: 3}
LEVELS = {"tick": -9, "grab": -12, "servo": -12, "radio": -10, "paper": -10, "steam_loop": -9, "steam_low_loop": -8, "boil_loop": -8, "lamp_swell": -4, "whistle": -6, "engine_loop": -8, "toy_loop": -14, "water_loop": -9, "prism": -9, "toy_click": -10, "nerve_calm": -6}


def main(only):
    global rng
    OUT.mkdir(exist_ok=True); made = 0
    for name, make in VOICES.items():
        if only and name not in only: continue
        for n, d in NOTES.items():
            rng = np.random.default_rng(zlib.crc32(f"{name}{n}".encode()))
            x = finish(make(hz(d["midi"])))
            x *= 10 ** (-19 / 20) / np.sqrt(np.mean(x[:int(1.2 * SR)] ** 2)); x *= min(1, .9 / np.abs(x).max()); save(f"{name}_{FILES[n]}", x); made += 1
    for make, count in SMALL.items():
        name = make.__name__
        if only and name not in only: continue
        for i in range(count):
            rng = np.random.default_rng(zlib.crc32(f"{name}{i}".encode()))
            x = make(i); loop = name.endswith("_loop")
            x = x / np.abs(x).max() * 10 ** (LEVELS.get(name, -5) / 20) if loop else finish(x, LEVELS.get(name, -5)); save(f"{name}_{i + 1}", x); made += 1
    print(made, "sounds", sum(f.stat().st_size for f in OUT.glob("*.ogg")) // 1024, "KB")


if __name__ == "__main__":
    main(sys.argv[1:])
