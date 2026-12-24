"""The score. music.py [theme or piece ...]

One clock: nine seconds between thumps, and every theme divides it into whole bars.
One key: D. One motif, ten notes:  D A Bb A F | G D' C A ... D
Level one only ever hears its first three notes. The cisterns reach the fifth. The reveal finishes it.
"""
import sys

import numpy as np

from creatures import song
from dsp import *
from instruments import *
from score import Stage, note_book, spectrum_eq, steps
from weapons import breath_noise, tick

THUMP = 9.0
LOOP = 72.0
MOTIF = [(62, 2), (69, 3), (70, 1), (69, 2), (65, 4), (67, 2), (74, 4), (72, 2), (69, 4)]      # (note, beats at 80 bpm)
PIECES = {}


def piece(*names):
    def w(fn):
        for n in names:
            PIECES[n] = fn
        return fn
    return w


class Band:
    """Parts placed on a grid, with human timing."""

    def __init__(self, name, beats, sec=LOOP, loop=True, human=.006):
        """beats: beats per nine seconds."""
        self.r = seed(name)
        self.beat = THUMP / beats
        self.beats, self.sec, self.loop, self.human = beats, sec, loop, human
        self.layers = {}

    def layer(self, name) -> Stage:
        return self.layers.setdefault(name, Stage(self.sec, self.loop))

    def t(self, cycle, beat=0.0):
        """Seconds at a beat within a nine-second cycle, slightly late or early."""
        return max(0, cycle * THUMP + beat * self.beat + self.r.normal(0, self.human) * (1 if self.human else 0))

    def pattern(self, st, text, make, level=-24, p=0.0, cycles=range(8), step=.25, swing=0.0, vary=.10, drop=0.0, **send):
        """A drum line. text covers a whole nine-second cycle, or repeats to fill it. make(r, velocity) gives a hit; level is LUFS at full velocity."""
        s = steps(text)
        size = len(text.replace(" ", "").replace("|", ""))
        total = int(round(self.beats / step))
        assert total % size == 0, (text, size, total)
        for c in cycles:
            for k in range(total // size):
                for i, v in s:
                    if drop and self.r.random() < drop:
                        continue
                    q = i + k * size
                    v2 = np.clip(v * (1 + self.r.normal(0, vary)), .1, 1.1)
                    st.hit(make(self.r, v2), self.t(c, (q + (swing if q % 2 else 0)) * step), level + 20 * np.log10(v2), p + self.r.normal(0, .03), **send)

    def strings(self, st, m, sec, at, level, vel=.5, vib=.003, bright=.7, slide=0.0, swell=(.3, .75), trem=0, width=.6, **send):
        """Two desks, left and right, never quite together."""
        for side in (-1, 1):
            x = bow(self.r, m, sec, vel, vib, bright, slide, swell, 3)
            if trem:
                ph = np.arange(len(x)) / SR / self.beat * trem + self.r.random() * .2
                x = x * (.45 + .55 * np.abs(np.sin(np.pi * ph)) ** .7)
            st.hit(x, at + (self.r.uniform(.01, .05) if side > 0 else 0), level - 3, side * width, **send)


def duck_by(x, hits, depth=.45, sec=.28):
    """Make room for the kick. hits: seconds."""
    n = len(x)
    g = np.ones(n)
    m = n_(sec)
    shape = 1 - depth * np.cos(np.linspace(0, np.pi / 2, m)) ** 1.5
    for h in hits:
        i = n_(h) % n
        idx = (i + np.arange(m)) % n
        g[idx] = np.minimum(g[idx], shape)
    return x * g[:, None]


def level(x, l):
    return x * db(l - lufs(x))


TILT = [(18, -40), (26, -14), (36, -6), (55, -2), (90, 0), (180, 0), (320, -1.5), (700, 0), (2600, 1.5), (7000, 2), (12000, 1), (20000, -6)]


def master(name, x, target, note, tempo="", bpm=0, beats=0, loop=True, eq_=TILT, glue=1.25):
    x = spectrum_eq(x, eq_)
    x = x / (np.sqrt((x ** 2).mean()) + 1e-9) * .1
    x = sat(np.concatenate([x[-SR:], x, x[:SR]]) if loop else x, glue)
    x = x[SR:-SR] if loop else x
    mid, side = x.mean(1), (x[:, 0] - x[:, 1]) / 2          # low end to the centre
    side = np.fft.irfft(np.fft.rfft(side) * np.clip((np.fft.rfftfreq(len(side), 1 / SR) - 70) / 90, 0, 1), len(side))
    save_stereo("music", name, np.stack([mid + side, mid - side], 1), target, -1.5, loop, 4.3)
    note_book(name, "music", loop, note, tempo, bpm, beats)


STEM = {"calm": -22.5, "tense": -20.5, "combat": -18}


def stems(theme, A, B, C, about, tempo, bpm, beats):
    """A, B and C are the three depths of the same arrangement. The outer stems keep the inner ones inside them, so a crossfade feels like
    players joining, not a change of record."""
    A, B, C = level(A, -23), level(B, -23), level(C, -20)
    for s, x in (("calm", A), ("tense", A * .62 + B), ("combat", A * .30 + B * .55 + C)):
        master(f"{theme}_{s}", x, STEM[s], f"{about[s]}", tempo, bpm, beats)


def line(b, st, notes, make, cycle=0, beat=0.0, level=-25, unit=1.0, p=0.0, **send):
    """Play (note, beats) one after another; make(r, midi, seconds)."""
    q = beat
    for k, (m, d) in enumerate(notes):
        if m is not None:
            st.hit(make(b.r, m, d * unit * b.beat), b.t(cycle, q), level + b.r.uniform(-1, .5), p, **send)
        q += d * unit


def swell(r, sec, f=(200, 3500), q=1.0):
    """Air rushing toward a downbeat."""
    n = n_(sec)
    return norm(sweep(r.normal(0, .3, n), [f[0], f[0] * 2, f[1]], q, "band") * np.linspace(0, 1, n) ** 3)


def reverse(x):
    return x[::-1].copy()


def chug(r, m, sec, vel, bright=1.1):
    """Short hard bow stroke, three players."""
    return bow(r, m, sec, vel, 0, bright, swell=(.06, .4), players=3)


# ================================================================ station

@piece("station")
def station():
    """80 bpm, 4/4: three bars to a thump."""
    b = Band("station", 12)
    r = b.r
    root = [38, 38, 34, 33, 38, 31, 39, 33]
    fifth = [45, 45, 41, 40, 46, 38, 46, 39]
    A, B, C = b.layer("a"), b.layer("b"), b.layer("c")
    # long bows overlap the nine-second line, so the ground never falls away
    for c in range(8):
        b.strings(A, root[c], 11.5, c * 9 - 1.2 + r.uniform(0, .8), -31, .5, .002, .5, swell=(.35, .6), hall=.35)
        if c % 2 == 0:
            b.strings(A, fifth[c], 14, c * 9 + 2.5, -34, .4, .002, .4, swell=(.45, .6), hall=.5)
        A.hit(sub(root[c] - (12 if root[c] > 36 else 0), 9.4, .7, 2.6, 3.2), c * 9 + .2, -35)
        if c != 4:
            A.hit(bowed_metal(r, [50, 57, 53, 45, 0, 50, 51, 57][c], 7.5, .7), b.t(c, 1.5), -31 - 2 * (c % 2), [-.7, .6, .5, -.5, 0, .7, -.4, .3][c], dry=.6, cathedral=.6)
        if c in (2, 3, 6, 7):
            A.hit(breath_pad(r, fifth[c] + 12, 9.5, .6, "oo", "oh"), c * 9 + .6, -34, dry=.6, cathedral=.5)
    # three notes of a tune, and then not the fourth
    say = lambda r, m, s: piano(r, m, 7, .55, .35)
    for c, notes in ((1, [(62, 2), (69, 3), (70, 1)]), (4, [(62, 2), (69, 3)]), (6, [(69, 2.5), (70, 1)])):
        line(b, A, notes, say, c, 4, -22, 1, .18, hall=.4, cathedral=.15)
    for c, q, m in ((0, 7, 38), (2, 6, 46), (3, 9, 45), (5, 3, 43), (5, 8.5, 43), (7, 5, 45), (7, 9, 46)):
        A.hit(piano(r, m, 8, .5, .7), b.t(c, q), -26, r.uniform(-.6, .1), hall=.45)
    for c, q, k in ((1, 10, 4), (3, 4, 17), (4, 9, 9), (6, 9.5, 14)):
        A.hit(reverse(pan_hit(r, k, -9, 1, 1.6)), b.t(c, q) - .4, -36, r.choice([-.7, .7]), cathedral=.8)

    # tense: a clock that is a little too interested
    for c in range(8):
        m = root[c] if root[c] > 34 else root[c] + 12
        b.pattern(B, "9..5..7..5..6..5" + "8..5..7..5..6..." + "9..5..7..5..6.55", lambda r, v, m=m: piano(r, m, 1.1, .3 + .4 * v, .5, .75), -25, -.15, [c], hall=.10)
        b.pattern(B, "..4..3...3..2..." * 3, lambda r, v, m=m: piano(r, m + 12, .9, .3 + .3 * v, .7, .85), -27, .35, [c], hall=.15)
        b.strings(B, root[c] + 24, 9.6, c * 9 + .1, -30, .5, 0, .8, swell=(.6, .85), trem=8, hall=.3)
        b.strings(B, root[c] + (25 if c in (3, 6, 7) else 31), 9.6, c * 9 + .2, -32, .5, 0, .7, swell=(.7, .9), trem=8, width=.9, hall=.35)
        if c % 2:
            b.strings(B, root[c] + 12, 2.8, c * 9 + 6.2, -28, .7, .003, .9, slide=-5, swell=(.7, .92), hall=.4)
            B.hit(reverse(piano(r, root[(c + 1) % 8] + 12, 3, .8, .4)), c * 9 + 6, -27, -.2, hall=.3)
    b.pattern(B, "..3...2...3...4.", lambda r, v: tick(r, r.choice([1500, 1900]), .05, .03), -33, .45, tunnel=.5)
    b.pattern(B, ".......3" * 2 + "...4...." + "......3." * 3, lambda r, v: pan_hit(r, r.integers(8, 20), -2, 1, .7), -31, -.55, tunnel=.6)

    # combat: slow halftime, busy hands
    kicks = "9..5....8.7....." + "9..5....8.7...6." + "9..5....8.7..77."
    kd = [c * 9 + i * .25 * b.beat for c in range(8) for i, _ in steps(kicks)]
    b.pattern(C, kicks, lambda r, v: kick(r), -20)
    b.pattern(C, "....9.......9..." * 2 + "....9.......9.55", lambda r, v: snare(r), -20, .05, tunnel=.18)
    b.pattern(C, "....7.......7...", lambda r, v: anvil(r, 1, -3), -25, -.3, tunnel=.35)
    b.pattern(C, "5274527462745276", lambda r, v: shaker(r, 1, .07 + .03 * v), -29, .4, swing=.12)
    b.pattern(C, "..3..3....3..3..", lambda r, v: pan_hit(r, r.integers(1, 8), 0, 1, .3), -28, -.5, tunnel=.2)
    b.pattern(C, "." * 32 + "..5.6.7.5.6.7.89", lambda r, v: tom(r, r.choice([78, 92, 116])), -21, -.25, [1, 3, 5, 7], tunnel=.15)
    b.pattern(C, "9" + "." * 47, lambda r, v: boom(r), -22, 0, [0, 2, 4, 6], hall=.2)
    riff = [(0, 0), (1, 0), (3, 0), (4, 12), (6, 0), (7, 1), (8, 0), (10, 3), (11, 0), (12, 0), (14, 1), (15, 0)]
    for c in range(8):
        m = root[c] - (12 if root[c] >= 38 else 0)
        for bar in range(3):
            for i, o in riff:
                o += 2 * (bar == 2 and i > 11)
                C.hit(growl_bass(r, m + o, .16 if i not in (4, 12) else .3, .8, (400, 1100 + 700 * (bar == 2), 300)), b.t(c, bar * 4 + i * .25), -25 + r.uniform(-1.5, .5))
        for bar, i, m2 in ((0, 2.5, 24), (0, 3.5, 25), (1, 2.5, 24), (2, 1.5, 24), (2, 2.5, 27), (2, 3.5, 25)):
            for v in (0, 7):
                C.hit(chug(r, root[c] + m2 + v, .32, .9), b.t(c, bar * 4 + i), -25, .5 - .14 * v, hall=.16)
        if c in (3, 7):
            C.hit(swell(r, 3.0), c * 9 + 6.0, -25, .0, hall=.3)
            C.hit(scrape(r, 1.4, 1, -8), c * 9 + 7.4, -28, -.4, hall=.4)
    stems("station", A.mix(), B.mix(), duck_by(C.mix(), kd, .12), {
        "calm": "Dark tunnel, bowed steel, single prepared-piano notes. The motif's first three notes and no more.",
        "tense": "A muted low string ticks 3-3-2; tremolo gathers over it.",
        "combat": "Heavy halftime groove with sixteenth hands: kick, sheet steel, growling bass, bow stabs."}, "80 bpm, 4/4, 3 bars per thump, 24 bars", 80, 4)


if __name__ == "__main__":
    for name in sys.argv[1:] or PIECES:
        PIECES[name]()
