"""Instruments for the score and the tonal effects. midi notes in, mono arrays out."""
import numpy as np

from dsp import *


def hz(m):
    return 440 * 2 ** ((np.asarray(m, float) - 69) / 12)


def piano(r, m, sec=6.0, vel=.7, prep=0.0, mute=0.0):
    """Struck strings: stiff partials, detuned pairs, two-stage decay, hammer felt and case knock.
    prep adds a bolt between the strings (clangorous side modes and a rattle); mute damps like felt on the string."""
    f0 = hz(m) * 2 ** (r.normal(0, 1.5) / 1200)
    t = t_(sec)
    stiff = .00025 * 2 ** ((m - 48) / 14)
    out = np.zeros(len(t))
    bright = .55 + .9 * vel - .5 * mute
    strike = r.uniform(.11, .135)
    for k in range(1, 40):
        f = f0 * k * np.sqrt(1 + stiff * k * k)
        if f > 11000:
            break
        a = abs(np.sin(np.pi * k * strike)) / k ** (1.9 - bright) * np.exp(-f / (2200 + 5200 * vel))
        d = 11 * 2 ** (-(m - 40) / 17) / (1 + .22 * k) * (1 - .82 * mute)
        for c, w in ((-.35, .5), (.4, .5)):
            p = r.uniform(0, .6)
            out += w * a * np.sin(TAU * f * 2 ** (c * r.uniform(.6, 1.4) / 1200) * t + p) * (.72 * 10 ** (-3 * t / max(.08, d * .45)) + .28 * 10 ** (-3 * t / max(.12, d * 1.6)))
    if prep:
        for q in (1.42, 2.73, 3.36, 4.61, 5.87, 7.4):
            q *= r.uniform(.97, 1.03)
            out += prep * r.uniform(.1, .32) * np.sin(TAU * f0 * q * t + r.uniform(0, 6)) * 10 ** (-3 * t / r.uniform(.25, 1.3))
        buzz = np.maximum(0, np.abs(norm(out)) - .35) * r.normal(0, 1, len(t)) * np.exp(-t / .25)
        out += prep * .5 * bp(buzz, 900, 6000)
    knock = lp(white(.09, r), 900 + 2500 * vel) * decay(.09, .05, .001)
    out[:len(knock)] += knock * .28 * vel
    return fade(out * np.minimum(1, t / .0012), 0, min(1.0, sec * .3)) * vel


def glass(r, m, sec=5.0, vel=.6):
    """Rubbed and struck glass: the motif's bright voice."""
    f = hz(m)
    t = t_(sec)
    x = np.zeros(len(t))
    for q, a, d in ((1, 1, 3.6), (2.0, .16, 2.4), (2.756, .22, 1.5), (5.404, .09, .7), (8.93, .04, .35)):
        for c, w in ((-1.4, .8), (1.1, .25)):
            x += w * a * np.sin(TAU * f * q * 2 ** (c / 1200) * t + r.uniform(0, 1)) * 10 ** (-3 * t / d)
    tap = hp(white(.02, r), 2500) * decay(.02, .008)
    x[:len(tap)] += tap * .06
    return fade(x * np.minimum(1, t / .003), 0, sec * .3) * vel


def bow(r, m, sec, vel=.5, vib=.004, bright=1.0, slide=0.0, swell=(.25, .75), players=3):
    """A small section of bowed strings from the waveguide, through a wooden body. slide in semitones falls to 0 at the start."""
    n = n_(sec)
    out = np.zeros(n)
    for _ in range(players):
        f = np.full(n, hz(m) * 2 ** (r.normal(0, 5) / 1200))
        if slide:
            f *= 2 ** (slide / 12 * np.exp(-np.arange(n) / SR / .18))
        a, b = swell
        e = curve([(0, .02), (min(.9, a * r.uniform(.8, 1.2)), 1), (max(.91 * b, b * r.uniform(.95, 1.03)), .9), (1, 0)], n)
        x = bowed(f, r, .35 + .35 * vel, .05 + .16 * vel * (.35 + .65 * e), r.uniform(.10, .15), .35 + .3 * bright, .25, vib * r.uniform(.5, 1.3))
        x -= lp(x, 15, 1)
        out += x * e ** 1.2 * r.uniform(.8, 1)
    body = out + .5 * bp(out, 230, 320) + .5 * bp(out, 420, 520) + .3 * bp(out, 1100, 1500)
    return lp(norm(body), 2200 + 5200 * bright * vel, 1) * vel


def bowed_metal(r, m, sec, vel=.5, sizes=14, rough=.5):
    """A long bow on a sheet of steel: friction feeding inharmonic modes that wander in and out."""
    n = n_(sec)
    f0 = hz(m)
    p = f0 * np.array([1, 1.003, 2.02, 2.76, 3.01, 4.07, 5.4, 6.2, 7.9, 8.93, 10.2, 11.6, 13.3, 15.1])[:sizes]
    e = curve([(0, 0), (.35, 1), (.7, .8), (1, 0)], n)
    saw = r.normal(0, 1, n) * (1 + rough * np.sign(np.sin(TAU * np.cumsum(f0 * (1 + drift(n, 4, r, -.004, .004))) / SR)))
    out = np.zeros(n)
    for k, f in enumerate(p):
        if f < 9000:
            x = ring(saw * e * drift(n, .9 + .2 * k, r, 0, 1) ** 1.5, [f], [2.4 / (1 + .25 * k)], [1])
            out += norm(x) * (k + 1) ** -.75 * r.uniform(.6, 1)
    return norm(out) * curve([(0, 1), (.85, 1), (1, 0)], n) * vel


VOWELS = {"oo": (320, 760, 2300, 3200), "oh": (430, 850, 2400, 3300), "ah": (650, 1080, 2550, 3400), "mm": (260, 1050, 2100, 3000), "ee": (300, 2100, 2800, 3500)}


def breath_pad(r, m, sec, vel=.5, vowel="oo", to=None, voices=5, air=.5):
    """Voices that are mostly air, each a little out of tune and time."""
    n = n_(sec)
    out = np.zeros((n, 2))
    a, b = VOWELS[vowel], VOWELS[to or vowel]
    for v in range(voices):
        f = hz(m) * 2 ** ((r.normal(0, 9) + 18 * drift(n, .7, r, -1, 1) + 12 * np.sin(TAU * r.uniform(4.2, 5.4) * np.arange(n) / SR + r.uniform(0, 6)) * drift(n, .5, r, 0, 1)) / 1200)
        g = glottis(np.full(n, 1.0) * f, r, .12, .5 * air, 0, .62)
        k = r.uniform(.95, 1.06)
        x = formants(g, [(p * k, q * k) for p, q in zip(a, b)], [90, 110, 200, 300], [1, .7, .22, .1])
        x += air * .35 * formants(r.normal(0, .3, n), [(p * k, q * k) for p, q in zip(a, b)], [140, 200, 320, 500], [1, .8, .5, .4])
        e = curve([(0, 0), (r.uniform(.2, .38), 1), (r.uniform(.62, .8), .9), (1, 0)], n)
        out += pan(norm(hp(x, float(hz(m)) * .75, 3)) * e * drift(n, .8, r, .6, 1), r.uniform(-.8, .8))
    return norm(out) * vel


def sub(m, sec, vel=.7, attack=.05, release=.3, drive=1.4):
    t = t_(sec)
    x = np.sin(TAU * hz(m) * t) + .25 * np.sin(TAU * 2 * hz(m) * t + .4) + .08 * np.sin(TAU * 3 * hz(m) * t)
    return fade(sat(x * .8, drive), attack, release) * vel


def growl_bass(r, m, sec, vel=.7, cut=(300, 1100, 260), drive=3.0):
    """Two detuned saws and an FM pair through a moving filter: the machine under the combat music."""
    n = n_(sec)
    t = np.arange(n) / SR
    f = hz(m)
    saws = sum(2 * ((f * 2 ** (c / 1200) * t + r.random()) % 1) - 1 for c in (-7, 6))
    fm = np.sin(TAU * f * t + 2.2 * np.sin(TAU * f * 1.5 * t) * np.exp(-t / .12))
    x = sweep(lp(saws * .5 + fm * .7, 9000), cut, 1.6)
    return fade(sat(norm(x), drive) + .5 * np.sin(TAU * f * t), .004, min(.06, sec * .3)) * vel * .7


# ---- percussion

def boom(r, vel=1.0, low=42, sec=1.4):
    """Large skin drum in a tunnel."""
    x = mix((thump(r, low * 2.6, low, sec, sec * .8, .03), 1), (ring(white(.05, r) * decay(.05, .03), [low * 3.1, low * 4.7, low * 6.3], [.3, .22, .16], [1, .8, .5]), 1.0),
            (lp(white(.08, r), 1800) * decay(.08, .04), .5), sec=sec)
    return norm(sat(x, 1.8)) * vel


def kick(r, vel=1.0):
    x = mix((thump(r, 170, 46, .34, .3, .018, .3), 1), (hp(src("100-cc0-sfx/slam_02")[:n_(.1)], 400), .25))
    return norm(sat(x, 2.2)) * vel


def tom(r, f=95, vel=1.0):
    x = mix((thump(r, f * 1.7, f, .5, .4, .03), 1), (ring(white(.03, r), [f * 1.6, f * 2.3, f * 3.1], [.2, .16, .1], [1, .7, .5]), .8), (bp(white(.05, r), 500, 4000) * decay(.05, .03), .35))
    return norm(sat(x, 1.8)) * vel


def pan_hit(r, k, s=0.0, vel=1.0, sec=1.2):
    """Struck cast iron, a recording."""
    x = semis(src(f"33-metal-clang-sounds-cast-iron-pans/cast_iron_clangs_-_Marker__{k}", trim=-30), s)[:n_(sec)]
    return fade(x, .0005, min(.4, sec * .5)) * vel


def anvil(r, vel=1.0, s=0.0):
    x = src(f"100-cc0-metal-and-wood-sfx/hammer_0{r.integers(1, 5)}")
    p = plate(r, 410 * 2 ** (s / 12), 22)
    return norm(mix((semis(x, s - 3), .8), (norm(modes(1.0, p, .7 * (410 / p) ** .6, (410 / p) ** .5, r, .004)), .45))) * vel


def snare(r, vel=1.0):
    """Sheet steel and a burst of steam."""
    x = mix((semis(src(f"100-cc0-metal-and-wood-sfx/metal_sheet_0{r.integers(1, 7)}"), r.uniform(-4, -2)), .7), (bp(white(.25, r), 900, 8500) * decay(.25, .17), .6), (thump(r, 260, 150, .1, .09, .015), .7))
    return norm(sat(x, 2)) * vel


def shaker(r, vel=1.0, sec=.09, f=(3500, 9000)):
    e = env(sec, (0, 0), (sec * .3, 1), (sec, 0), shape=1.5)
    return norm(bp(white(sec, r), *f) * e) * vel


def scrape(r, sec=.5, vel=1.0, s=-5):
    k = r.integers(1, 6)
    x = semis(src(f"68-workshop-sounds/workshop_workshop_-_scrape{k}", trim=-24), s)
    a = r.integers(0, max(1, len(x) - n_(sec)))
    return fade(norm(x[a:a + n_(sec)]), .02, sec * .4) * vel
