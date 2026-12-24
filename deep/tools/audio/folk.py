"""Instruments for the lighter half: reeds, plucked strings, brass, pipes, music box, brushes. midi notes in, mono arrays out."""
import numba as nb
import numpy as np

from dsp import *
from instruments import hz


@nb.njit(cache=True)
def _pluck(x, period, damp, loss, n):
    """A string: a delay line with a two-point average, tuned by an all-pass."""
    wait = period - damp          # the average itself costs damp samples
    size = int(wait - .2)
    frac = wait - size
    c = (1 - frac) / (1 + frac)
    line = np.zeros(size)
    out = np.zeros(n)
    prev = ap = 0.0
    j = 0
    for i in range(n):
        v = line[j]
        y = v + (x[i] if i < len(x) else 0.0)
        s = loss * ((1 - damp) * y + damp * prev)
        prev = y
        a = c * s + ap
        ap = s - c * a
        line[j] = a
        j = j + 1 if j + 1 < size else 0
        out[i] = y
    return out


def alive(n, r, count, depth=.22, hz_=5.0):
    """Slow separate wandering for each partial: what keeps a held note from being an oscillator."""
    k = max(4, int(n / SR * hz_) + 4)
    g = r.normal(0, 1, (count, k))
    g = (g[:, :-1] + g[:, 1:]) / 1.41
    x = np.linspace(0, k - 2.001, n)
    i = x.astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    return lambda h: np.clip(1 + depth * (g[h % count][i] * (1 - f) + g[h % count][i + 1] * f), .15, 2)


def jitter(n, r, cents):
    """Fast small unsteadiness of pitch, as a ratio."""
    return 2 ** (cents * (drift(n, 28, r) + .6 * drift(n, 9, r)) / 1200)


BODIES = {"ukulele": [(250, 6, 5), (420, 5, 4), (900, 3, 3)], "guitar": [(105, 5, 5), (210, 5, 5), (420, 3, 4)], "mandolin": [(290, 6, 4), (560, 5, 4), (1700, 4, 2)],
          "bass": [(70, 4, 4), (130, 4, 4), (600, 2, 3)], "harp": [(180, 3, 3), (360, 3, 3), (720, 2, 2)]}
STRING = {"ukulele": (.50, 1.3, .22, 3800), "guitar": (.42, 2.6, .18, 5200), "mandolin": (.22, 1.4, .12, 9000), "bass": (.50, 1.5, .30, 1700), "harp": (.38, 3.4, .42, 5200)}


def pluck(r, m, sec=2.0, vel=.6, kind="guitar"):
    """Plucked string with a wooden body. kind: ukulele, guitar, mandolin, bass (pizzicato) or harp."""
    damp, t60, where, top = STRING[kind]
    t60 *= 2 ** (-(m - 57) / 26)
    out = 0
    for c in ((-5, 6) if kind == "mandolin" else (0,)):          # paired courses, a hair apart
        f = float(hz(m)) * 2 ** ((c + r.normal(0, 2.5)) / 1200)
        p = SR / f
        k = int(p)
        burst = lp(r.normal(0, 1, k), top * (.35 + .75 * vel), 1)
        burst = burst - np.roll(burst, max(1, int(k * where * r.uniform(.9, 1.1))))     # where the finger is
        x = np.r_[burst * signal.windows.tukey(k, .2), np.zeros(4)]
        y = _pluck(x, p, damp * .5 * (1.25 - .5 * vel), 10 ** (-3 / (t60 * f)), n_(sec))
        d = n_(r.uniform(.003, .011)) if c > 0 else 0
        out = out + np.r_[np.zeros(d), y][:n_(sec)]
    out = out - lp(out, 30, 1)
    for f, g, q in BODIES[kind]:
        out = eq(out, f, g, q * .6)
    touch = bp(white(.012, r), 900, 5200) * decay(.012, .006)          # nail or fingertip
    out = norm(out)
    out[:len(touch)] += touch * (.10 if kind in ("mandolin", "guitar") else .05)
    return fade(out, .0006, min(.25, sec * .3)) * vel


def reed(r, m, sec, vel=.6, kind="concertina", swell=(.12, .8), wander=1.0):
    """Free reeds: two that do not quite agree, through a small box, on a bellows that breathes."""
    n = n_(sec)
    t = np.arange(n) / SR
    f = float(hz(m))
    beat = {"concertina": 5, "harmonium": 3, "musette": 13}[kind]
    a, b = swell
    e = curve([(0, 0), (min(.5, a / max(sec, .2)), 1), (max(.55, b), .92), (1, 0)], n) ** 1.1
    air = 1 + .10 * wander * drift(n, 2.3, r)
    out = np.zeros(n)
    octs = [(1, 1, -beat), (1, .8 if kind == 'musette' else .38, beat)] + ([(2, .35, 2)] if kind == "harmonium" else [(2, .16, 3)])
    live = alive(n, r, 28)
    pulse = 0
    for o, g, c in octs:
        ph = np.cumsum(f * o * jitter(n, r, 5) * 2 ** ((c + r.normal(0, 1.5) - 7 * (1 - e) + 3 * wander * drift(n, 1.5, r)) / 1200)) / SR + r.random()
        for k in range(1, 28):
            if f * o * k > 12000:
                break
            # a reed's tongue shuts the slot for part of each swing
            w = (abs(np.sin(np.pi * k * .29)) + .25) / k ** .55 * np.exp(-k * f * o / 6000) * (.6 if k == 1 else 1)
            out += g * w * r.uniform(.55, 1.3) * np.sin(TAU * k * ph + r.uniform(0, 6)) * e ** (1 + .16 * k) * live(k)
        pulse = pulse + g * (ph % 1 < .3)
    for q, d, bw in (((520, 4, 1.2), (1250, 5, 1.2), (2800, 3, 1)) if kind != "harmonium" else ((330, 4, 1), (800, 4, 1), (2100, -3, 1))):
        out = eq(out, q, d, bw)
    out = norm(out * air)
    hiss = bp(r.normal(0, .3, n) * (.3 + pulse), 900, 6500) * e * air          # air through the slot, once a cycle
    out += .045 * norm(hiss)
    thud = mix((tickle(r, 1500), .05), (thump(r, 210, 130, .05, .035, .01), .10))      # button and pallet
    out[:len(thud)] += thud[:n]
    return hp(out, f * .6, 1) * vel


def tickle(r, f):
    x = bp(white(.02, r), f * .6, f * 2.5) * decay(.02, .012)
    return norm(x)


def brass(r, m, sec, vel=.6, kind="horn", slide=0.0, vib=.0, attack=None):
    """Lips and a bell: the louder, the brighter, and the top arrives last. kind: horn, cornet, tuba, trombone."""
    n = n_(sec)
    top, att, body = {"horn": (1500, .07, (430, 700)), "cornet": (3300, .028, (950, 1700)), "tuba": (600, .035, (180, 330)), "trombone": (2100, .035, (520, 1100))}[kind]
    att = attack or att
    f0 = float(hz(m))
    e = curve([(0, 0), (min(.4, att / sec), 1), (min(.6, att * 3.5 / sec + .02), .82), (.82, .78), (1, 0)], n)
    e = lp(np.r_[np.zeros(400), e], 60, 1)[400:] if n > 2000 else e
    f = f0 * 2 ** ((slide * np.exp(-np.arange(n) / SR / .11) - .25 * np.exp(-np.arange(n) / SR / .018) + .05 * drift(n, 3, r)) / 12)
    if vib:
        f = f * (1 + vib * np.sin(TAU * np.cumsum(5.2 * (1 + .06 * drift(n, 2, r))) / SR) * curve([(0, 0), (.35, 0), (.6, 1), (1, .8)], n))
    ph = np.cumsum(f * jitter(n, r, 4)) / SR
    out = np.zeros(n)
    live = alive(n, r, 40, .16)
    bright = top * (.45 + 1.1 * vel)
    for k in range(1, 40):
        if f0 * k > 10000:
            break
        w = np.exp(-(f0 * k / bright) ** .9) * (1 if k > 1 or kind != "tuba" else .8)
        out += w * np.sin(TAU * k * ph + .15 * k * k % 6) * e ** (1 + .45 * (k - 1) * min(1, f0 / 260)) * live(k)
    out = eq(eq(out, body[0], 4, .9), body[1], 3, .9)
    burr = bp(r.normal(0, .3, n), f0 * 1.5, f0 * 9) * np.exp(-np.arange(n) / SR / .03)
    air = bp(r.normal(0, .3, n), 500, 3500) * e
    return norm(norm(out) + .06 * burr + .006 * air) * vel


def pipe(r, m, sec, vel=.6, kind="flute", slide=0.0, vib=None):
    """Blown pipes. kind: flute, whistle (tin, with a chiff), clarinet, organ (stopped fairground pipe), lips (someone whistling)."""
    n = n_(sec)
    f0 = float(hz(m))
    spec = {"flute": [1, .42, .22, .07, .03], "whistle": [1, .55, .28, .12, .05], "clarinet": [1, .06, .75, .10, .50, .12, .34, .10, .16, .06, .09], "organ": [1, .7, .6, .45, .25, .28, .12, .16, .06, .08],
            "lips": [1, .02]}[kind]
    v = {"flute": .0045, "whistle": .003, "clarinet": .0012, "organ": 0, "lips": .007}[kind] if vib is None else vib
    att = {"flute": .06, "whistle": .025, "clarinet": .035, "organ": .018, "lips": .05}[kind]
    e = curve([(0, 0), (min(.4, att / sec), 1), (.8, .88), (1, 0)], n)
    breath = 1 + (.0 if kind == "organ" else .10) * drift(n, 3, r)
    wob = np.sin(TAU * np.cumsum(np.full(n, 5.0 + r.uniform(-.4, .4)) * (1 + .05 * drift(n, 2, r))) / SR) * curve([(0, 0), (.25, .1), (.6, 1), (1, .8)], n)
    f = f0 * (1 + v * wob) * 2 ** ((slide * np.exp(-np.arange(n) / SR / .06) + .04 * drift(n, 2, r)) / 12)
    ph = np.cumsum(f * jitter(n, r, 1 if kind == 'organ' else 4)) / SR
    live = alive(n, r, 12, .10 if kind == 'organ' else .24)
    out = sum(a * np.sin(TAU * (k + 1) * ph + k) * e ** (1 + .25 * k) * live(k) for k, a in enumerate(spec) if f0 * (k + 1) < 14000)
    out = out * (1 + (.10 if kind in ("flute", "whistle") else .02) * wob) * breath
    noise = r.normal(0, .3, n)
    hiss = ring(noise, [f0, f0 * 2, f0 * 3], [.05, .04, .03], [1, .6, .5]) + .10 * bp(noise, 1500, 7000)
    chiff = np.exp(-np.arange(n) / SR / .022) * {"organ": .5, "whistle": .35, "flute": .2, "lips": .1, "clarinet": .08}[kind]
    out = norm(out) + norm(hiss) * ({"flute": .075, "whistle": .035, "clarinet": .012, "organ": .012, "lips": .09}[kind] * e + chiff * .30)
    return fade(out, .002, min(.05, sec * .2)) * vel


def box(r, m, sec=3.0, vel=.6, wear=0.0):
    """Music-box tooth: a steel tongue, the pin letting go, and the case. wear bends it out of tune (semitones)."""
    t = t_(sec)
    f = float(hz(m + r.normal(0, .04) + wear * r.uniform(-1, 1)))
    d = 2.6 * 2 ** (-(m - 72) / 20)
    x = sum(a * np.sin(TAU * f * q * t + r.uniform(0, 1)) * 10 ** (-3 * t / (d * k)) for q, a, k in ((1, 1, 1), (2.0, .05, .5), (6.27, .22, .16), (17.55, .05, .05)) if f * q < 17000)
    pin = bp(white(.014, r), 2200, 8000) * decay(.014, .008)
    x[:len(pin)] += pin * .10
    case = ring(np.r_[1, np.zeros(n_(.2))], [410, 980, 1630], [.05, .04, .03], [1, .6, .4])
    x[:len(case)] += norm(case) * .06
    return fade(x * np.minimum(1, t / .0008), 0, sec * .3) * vel


def bars(r, m, sec=1.6, vel=.6, kind="marimba"):
    """Struck bars. kind: marimba, xylophone, bells (glockenspiel), kalimba."""
    t = t_(sec)
    f = float(hz(m)) * 2 ** (r.normal(0, 2) / 1200)
    modes_ = {"marimba": ((1, 1, .9), (3.93, .22, .22), (9.6, .06, .07)), "xylophone": ((1, 1, .38), (3.0, .38, .16), (6.1, .16, .07), (10.2, .05, .04)),
              "bells": ((1, 1, 2.6), (2.76, .35, 1.4), (5.4, .16, .6), (8.93, .06, .25)), "kalimba": ((1, 1, 1.4), (5.4, .10, .15), (2.0, .08, .7), (14.7, .03, .04))}[kind]
    k = 2 ** (-(m - 60) / 22)
    x = sum(a * (.4 + .8 * vel if q > 1.5 else 1) * np.sin(TAU * f * q * t) * 10 ** (-3 * t / (d * k)) for q, a, d in modes_ if f * q < 17000)
    hit = {"marimba": (300, 1400, .10), "xylophone": (900, 5000, .16), "bells": (2500, 9000, .05), "kalimba": (700, 3500, .10)}[kind]
    knock = bp(white(.012, r), hit[0], hit[1]) * decay(.012, .007)
    x[:len(knock)] += norm(knock) * hit[2]
    return fade(x * np.minimum(1, t / .0009), 0, sec * .3) * vel


# ---- small percussion

def brush(r, vel=.6, sec=.28, tap=.0):
    """Wire brush on a snare head: a swish, or with tap a pat."""
    e = curve([(0, .1), (.35, 1), (1, 0)], n_(sec)) ** 1.4
    x = bp(white(sec, r), 1100, 7800) * e + .4 * bp(white(sec, r), 350, 1200) * e
    if tap:
        y = ring(white(.02, r), [185, 330, 520], [.09, .07, .05], [1, .6, .4])
        x = mix((norm(x), .5), (norm(bp(white(.09, r), 900, 8500) * decay(.09, .06)), tap), (norm(y), tap * .35))
    return norm(x) * vel


def side_drum(r, vel=.7):
    """A band's marching snare, wires on."""
    x = mix((norm(ring(white(.012, r), [205, 340, 498, 640], [.12, .09, .07, .05], [1, .7, .5, .3])), .55), (norm(bp(white(.2, r), 1700, 9500) * decay(.2, .13)), .7), (tickle(r, 2500), .3))
    return norm(x) * vel


def cymbal(r, vel=.6, sec=1.4, choke=False):
    f = np.sort(r.uniform(320, 9500, 44))
    x = ring(white(.03, r) * decay(.03, .02), f, .9 * (900 / (f + 500)) ** .35 * (1 if not choke else .15), (f / 3000) ** .3)
    x = np.r_[x, np.zeros(max(0, n_(sec) - len(x)))]
    y = modes(sec, f, sec * (1.1 if not choke else .12) * (1200 / (f + 700)) ** .3, (f / 3000) ** .35, r, .002) + .9 * hp(white(sec, r), 3500) * decay(sec, sec * (.6 if not choke else .08))
    return norm(hp(y, 420)) * vel


def woodblock(r, f=900, vel=.6):
    return norm(modes(.12, [f, f * 2.41, f * 3.9], [.05, .03, .02], [1, .4, .2], r, .01)) * vel


def claps(r, vel=.6):
    x = np.zeros(n_(.25))
    for d in np.sort(r.uniform(0, .03, 5)):
        y = bp(white(.05, r), 750, 4200) * decay(.05, .03)
        i = n_(d)
        x[i:i + len(y)] += y * r.uniform(.5, 1)
    return norm(x) * vel


def tambourine(r, vel=.6):
    f = r.uniform(4200, 11000, 14)
    x = sum(np.r_[np.zeros(n_(d)), modes(.22 - d, f[k:k + 3], [.12] * 3, [1, .8, .6], r, .01)][:n_(.2)] for k, d in enumerate(np.sort(r.uniform(0, .025, 9))))
    return norm(x + .4 * hp(white(.2, r), 5000) * decay(.2, .08)) * vel


def old_speaker(x, r, wow=.0035, dirt=1.6, lo=260, hi=3900):
    """Through a tired cone horn at the end of a pier. Stereo in, stereo out, circular."""
    n = len(x)
    t = np.arange(n) / SR
    d = wow * SR * (np.sin(TAU * round(.55 * n / SR) / (n / SR) * t) / (TAU * .55) + .25 * np.sin(TAU * round(4.1 * n / SR) / (n / SR) * t) / (TAU * 4.1))
    out = np.stack([np.interp((np.arange(n) + d) % n, np.arange(n + 1), np.r_[c, c[:1]]) for c in x.T], 1)
    out = sat(out / (np.abs(out).max() + 1e-9) * 2.2, dirt)
    from score import spectrum_eq
    return spectrum_eq(out, [(20, -60), (lo * .6, -18), (lo, -3), (700, 0), (1500, 3), (hi * .8, 0), (hi, -5), (hi * 1.8, -24), (20000, -50)])
