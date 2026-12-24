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


TILT = [(18, -40), (26, -15), (36, -8), (55, -4), (85, -1), (130, 0), (180, 0), (320, -1.5), (700, 0), (2600, 1.5), (7000, 2), (12000, 1), (20000, -6)]


def master(name, x, target, note, tempo="", bpm=0, beats=0, loop=True, eq_=TILT, glue=1.25):
    x = spectrum_eq(x, eq_)
    x = x / (np.sqrt((x ** 2).mean()) + 1e-9) * .1
    x = sat(np.concatenate([x[-SR:], x, x[:SR]]) if loop else x, glue)
    x = x[SR:-SR] if loop else x
    mid, side = x.mean(1), (x[:, 0] - x[:, 1]) / 2          # low end to the centre
    side = np.fft.irfft(np.fft.rfft(side) * np.clip((np.fft.rfftfreq(len(side), 1 / SR) - 70) / 90, 0, 1), len(side))
    save_stereo("music", name, np.stack([mid + side, mid - side], 1), target, -1.5, loop, 4.3)
    note_book(name, "music", loop, note, tempo, bpm, beats)


BRIGHT = [(18, -40), (26, -15), (36, -7), (55, -3), (90, 0), (180, 0), (700, .5), (2600, 4), (7000, 6), (12000, 5), (20000, -4)]      # for the two big scenes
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


def braam(b, st, m, cycle, beat, beats, level, up=(0, 12, 19)):
    """Low strings driven until they growl: the size behind the drums."""
    sec = beats * b.beat
    for side in (-1, 1):
        x = sum(bow(b.r, m + o, sec, .8, .002, 1.0, swell=(.08, .5), players=2) * g for o, g in zip(up, (1, .7, .4)))
        x = sat(norm(x), 3.5) * curve([(0, 1), (.15, 1), (1, .15)], len(x))
        st.hit(lp(hp(x, 45), 5200, 1), b.t(cycle, beat), level - 3, side * .7, hall=.22)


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
        braam(b, C, root[c] - (12 if root[c] >= 38 else 0), c, 0, 8, -24)
        if c in (3, 7):
            C.hit(swell(r, 3.0), c * 9 + 6.0, -25, .0, hall=.3)
            C.hit(scrape(r, 1.4, 1, -8), c * 9 + 7.4, -28, -.4, hall=.4)
    stems("station", A.mix(), B.mix(), duck_by(C.mix(), kd, .12), {
        "calm": "Dark tunnel, bowed steel, single prepared-piano notes. The motif's first three notes and no more.",
        "tense": "A muted low string ticks 3-3-2; tremolo gathers over it.",
        "combat": "Heavy halftime groove with sixteenth hands: kick, sheet steel, growling bass, bow stabs."}, "80 bpm, 4/4, 3 bars per thump, 24 bars", 80, 4)


# ================================================================ workings

@piece("workings")
def workings():
    """106.67 bpm, 4/4: four bars to a thump. D with a lowered second: everything leans on E flat."""
    b = Band("workings", 16)
    r = b.r
    root = [38, 38, 39, 38, 34, 36, 38, 39]
    A, B, C = b.layer("a"), b.layer("b"), b.layer("c")
    for c in range(8):
        b.strings(A, root[c] - 12 if root[c] > 37 else root[c], 11.5, c * 9 - 1.0, -30, .5, .002, .6, swell=(.35, .6), hall=.35)
        A.hit(sub(root[c] - 12, 9.4, .7, 2.6, 3.2), c * 9 + .2, -36)
        A.hit(bowed_metal(r, [50, 45, 51, 57, 46, 48, 50, 51][c], 8, .7, rough=.8), b.t(c, 2), -30 - 2 * (c % 2), [.6, -.7, .4, -.4, .7, -.6, .5, 0][c], dry=.6, cathedral=.5)
        if c % 2:
            A.hit(breath_pad(r, root[c] + 12, 9, .5, "mm", "oh"), c * 9 + 1, -34, dry=.6, cave=.5)
    # a stamping mill somewhere: never on the first beat, that belongs to the thump
    mill = lambda r, v: lp(mix((pan_hit(r, r.integers(20, 26), -12, 1, 1.2), .6), (boom(r, 1, 48, .8), .6)), 1100)
    b.pattern(A, "." * 24 + "5.....3." + "." * 24 + "4.......", mill, -30, .5, cave=.9, dry=.4)
    b.pattern(A, "......2..2......" * 4, lambda r, v: lp(shaker(r, 1, .16, (900, 4000)), 3500), -40, -.6, cave=.8)
    say = lambda r, m, s: piano(r, m, 6, .6, .7)
    for c, notes in ((1, [(62, 2), (69, 3), (70, 1), (69, 3)]), (3, [(70, 2), (69, 4)]), (5, [(62, 2), (69, 3), (70, 1), (69, 2)]), (7, [(63, 3), (62, 3)])):
        line(b, A, notes, say, c, 5, -23, 1.2, -.2, cave=.35, dry=1)
    for c, q, m in ((0, 9, 38), (2, 5, 39), (4, 7, 34), (4, 11, 46), (6, 4, 38), (6, 13, 50)):
        A.hit(piano(r, m, 7, .6, .9), b.t(c, q), -26, .4, cave=.4)

    for c in range(8):
        m = root[c]
        b.pattern(B, "7.5.6.5.7.5.65.5" * 4, lambda r, v, m=m: chug(r, m, .17, .35 + .4 * v, .9), -26, -.35, [c], tunnel=.12)
        b.pattern(B, "..5...6...5..6.." * 4, lambda r, v, m=m: chug(r, m + 12 + (r.random() < .25), .15, .35 + .4 * v, .9), -28, .4, [c], tunnel=.15)
        b.strings(B, m + 24, 9.6, c * 9 + .1, -32, .5, 0, .8, swell=(.65, .9), trem=6, hall=.3)
        b.strings(B, m + 25, 9.6, c * 9 + .3, -34, .5, 0, .8, swell=(.75, .92), trem=6, width=.9, hall=.3)
        if c % 2:
            B.hit(scrape(r, 1.6, 1, -9), c * 9 + 7.2, -31, .6, cave=.5)
            B.hit(swell(r, 2.4, (150, 1500)), c * 9 + 6.6, -30, 0, cave=.3)
    b.pattern(B, "...6....6....6.." "..6....6....6..." ".6....6....6...." "6....6....6....6", lambda r, v: pan_hit(r, 12 + int(v * 3), -5, 1, .5), -30, .55, tunnel=.35)
    b.pattern(B, "4.2.3.2.4.2.3.22", lambda r, v: src("68-workshop-sounds/workshop_workshop_-_ratchet1", (a := r.uniform(.2, 3.5)), a + .06), -36, -.5)

    kicks = "9..7..9...8..7.." * 3 + "9..7..9...8.7788"
    kd = [c * 9 + i * .25 * b.beat for c in range(8) for i, _ in steps(kicks)]
    b.pattern(C, kicks, lambda r, v: kick(r), -20)
    b.pattern(C, "....9.......9..5" * 3 + "....9.......9.68", lambda r, v: mix((snare(r), 1), (anvil(r, 1, -5), .5)), -19.5, .05, tunnel=.2)
    b.pattern(C, "6.75.7.66.75.7.7", lambda r, v: pan_hit(r, [3, 5, 8, 9][r.integers(4)], 2, 1, .22), -26, .45, tunnel=.2)
    b.pattern(C, "7353735373537353", lambda r, v: shaker(r, 1, .05 + .03 * v), -30, -.4, swing=.06)
    b.pattern(C, "." * 48 + "..7.8.7.88.7.899", lambda r, v: tom(r, r.choice([74, 88, 110])), -21, -.2, [1, 3, 5, 7], tunnel=.15)
    b.pattern(C, "8......6........", lambda r, v: pan_hit(r, 22, -14, 1, 1.4), -24, 0, tunnel=.3)
    riff = "9.79.7.9..9.7.98"
    tune = [0, 0, 0, 1, 0, 0, 0, 3, 0, 0, 0, 0, 1, 0, 0, -2]
    for c in range(8):
        m = root[c] - 12
        for bar in range(4):
            for i, v in steps(riff):
                C.hit(growl_bass(r, m + tune[i] + (12 if bar == 3 and i in (3, 9) else 0), .15, .9, (500, 1300 + 500 * (bar % 2), 350), 4), b.t(c, bar * 4 + i * .25), -24.5 + 12 * np.log10(v))
        braam(b, C, m if m > 25 else m + 12, c, 0, 7, -24)
        for q in (2.5, 6.5, 7, 10.5, 14.5, 15):
            for o in (24, 25 if c % 2 else 31):
                C.hit(chug(r, root[c] + o, .22, .95), b.t(c, q), -26, .5 if o == 24 else -.5, tunnel=.2)
        if c in (3, 7):
            C.hit(swell(r, 3.4), c * 9 + 5.6, -25, 0, hall=.3)
    stems("workings", A.mix(), B.mix(), duck_by(C.mix(), kd, .14), {
        "calm": "A stamping mill far down the bore, bolts in the piano, everything leaning on E flat. The motif gets four notes.",
        "tense": "Bows chug in eighths; struck iron counts in fives against them.",
        "combat": "Driving machine groove: iron pans, anvil backbeat, growling sixteenths."}, "106.67 bpm, 4/4, 4 bars per thump, 32 bars", 106.667, 4)


# ================================================================ cisterns

@piece("cisterns")
def cisterns():
    """80 bpm in triplets (12/8): three bars to a thump. The motif's whole first phrase, on glass and in a warden's voice."""
    b = Band("cisterns", 12)
    r = b.r
    T = 1 / 3
    chords = [(38, (57, 62, 64, 69)), (34, (57, 62, 65, 69)), (43, (58, 62, 65, 70)), (41, (57, 60, 65, 69)), (38, (57, 62, 66, 69)), (39, (58, 62, 67, 69)), (36, (55, 62, 64, 67)), (33, (57, 62, 64, 67))]
    A, B, C = b.layer("a"), b.layer("b"), b.layer("c")
    for c, (m, ch) in enumerate(chords):
        b.strings(A, m, 11, c * 9 - .8, -32, .45, .003, .5, swell=(.4, .6), hall=.4)
        A.hit(sub(m - 12 if m > 36 else m, 9.2, .6, 2.8, 3.2), c * 9 + .2, -37)
        for k, n in enumerate(ch):
            A.hit(breath_pad(r, n, 10.5, .5, ["oo", "oh"][k % 2], ["oh", "ah"][k % 2], 4, .6), c * 9 - .5 + .4 * k, -33 - (k == 3) * 2, 0, dry=.5, cathedral=.6)
        order = [0, 2, 1, 3, 2, 1]
        for q in range(36):                                   # water light: glass triplets that come and go
            if r.random() < .16 + .34 * np.sin(np.pi * q / 36) ** 2:
                A.hit(glass(r, ch[order[q % 6]] + 12 * (r.random() < .75), 4, .4), b.t(c, q * T), -34 + r.uniform(-5, 1), r.uniform(-.85, .85), dry=.5, cathedral=.6)
    first = MOTIF[:5]
    line(b, A, [(m + 12, d) for m, d in first], lambda r, m, s: glass(r, m, 6, .6), 1, 0.5, -24, 1, .1, dry=.8, cathedral=.5)
    line(b, A, [(m + 12, d) for m, d in first], lambda r, m, s: glass(r, m, 6, .6), 5, 0.5, -25, 1, -.2, dry=.8, cathedral=.5)
    A.hit(song(r, [(1.5, 12, .85), (2.2, 19, 1), (.8, 20, .95), (1.6, 19, .9), (2.8, 15, .85), (.8, 12, 0)], .5, .06), b.t(3, 0), -27, .5, dry=.35, cathedral=.9)
    for c, q, m in ((0, 5, 50), (2, 7, 55), (4, 4, 50), (6, 6, 48), (7, 8, 45)):
        A.hit(piano(r, m, 8, .45, .2), b.t(c, q), -27, -.3, cathedral=.35)

    drop = lambda r, v: (lambda f, t: np.sin(TAU * f * (t + 1.2 * t ** 2)) * np.exp(-t / .03) * np.minimum(1, t / .001))(r.choice([587, 880, 698, 1175]) * r.uniform(.98, 1.02), t_(.2))
    b.pattern(B, "5..4.3..5.2." * 3, drop, -31, .4, step=T, cathedral=.35)
    for c, (m, ch) in enumerate(chords):
        b.pattern(B, "7..5.57..5.5" * 3, lambda r, v, m=m: tom(r, 62 if v < .7 else 55, 1), -26, 0, [c], step=T, cave=.25)
        b.pattern(B, "6.56.5" * 6, lambda r, v, m=m: piano(r, m + 12, .9, .3 + .3 * v, .4, .8), -28, -.4, [c], step=T, cave=.2)
        b.strings(B, m + 24, 9.6, c * 9 + .1, -30, .5, .002, .7, swell=(.6, .85), trem=6, hall=.4)
        b.strings(B, ch[3] + 13, 9.6, c * 9 + .4, -35, .4, .006, 1, swell=(.7, .9), width=.9, cathedral=.4)
        if c % 2:
            B.hit(reverse(glass(r, ch[1] + 12, 3, .7)), c * 9 + 6, -28, .5, cathedral=.4)

    kicks = "9.....8..7.." "9.....8..7.." "9..7..8.7.78"
    kd = [c * 9 + i * T * b.beat for c in range(8) for i, _ in steps(kicks)]
    b.pattern(C, kicks, lambda r, v: kick(r), -20.5, step=T)
    b.pattern(C, "9.57.69.58.6" "9.57.69.58.6" "9.57.69.5899", lambda r, v: tom(r, [70, 82, 98, 122][min(3, int((1 - v) * 7))]), -20, -.25, step=T, cave=.18)
    b.pattern(C, "...9.....9.." "...9.....9.." "...9.....9.7", lambda r, v: mix((snare(r), .8), (src("40-cc0-water-splash-slime-sfx/splash_{:02}".format(r.integers(1, 9)))[:n_(.35)], .6)), -21, .1, step=T, cave=.25)
    b.pattern(C, "736736736736", lambda r, v: shaker(r, 1, .06 + .04 * v), -30, .5, step=T)
    b.pattern(C, "9" + "." * 35, lambda r, v: boom(r, 1, 38), -21, 0, [0, 2, 4, 6], step=T, hall=.25)
    for c, (m, ch) in enumerate(chords):
        lo = m - 12 if m > 37 else m
        for k in range(3):
            for i, o in ((0, 0), (2, 0), (3, 12), (5, 0), (6, 0), (8, 7), (9, 0), (11, 10)):
                C.hit(growl_bass(r, lo + o, .22, .8, (380, 1000 + 250 * k, 260)), b.t(c, k * 4 + i * T), -25 + r.uniform(-1.5, .5))
            for i in range(12):
                C.hit(chug(r, ch[[0, 1, 2, 1][i % 4]] + 12, .16, .45 + .4 * (i % 3 == 0)), b.t(c, k * 4 + i * T), -29 + 3 * (i % 3 == 0), .55 * (-1) ** i, hall=.18)
        braam(b, C, lo, c, 0, 6, -25)
        if c in (3, 7):
            C.hit(swell(r, 3), c * 9 + 6, -25, 0, hall=.4)
    stems("cisterns", A.mix(), B.mix(), duck_by(C.mix(), kd, .12), {
        "calm": "Glass triplets like light off water, breath, a long way down. Motif's first phrase twice on glass, once in a warden's voice.",
        "tense": "Tuned drops and soft skin drums in triplets under a tremolo.",
        "combat": "Tribal 12/8: running toms, splashed backbeat, bowed triplets."}, "80 bpm, 12/8, 3 bars per thump, 24 bars", 80, 4)


# ================================================================ fever

@piece("fever")
def fever():
    """93.33 bpm, 7/4: two bars to a thump. A diminished sickness; the bar is a beat short, like a missed breath."""
    b = Band("fever", 14)
    r = b.r
    root = [38, 41, 38, 32, 38, 35, 39, 33]
    A, B, C = b.layer("a"), b.layer("b"), b.layer("c")
    for c in range(8):
        m = root[c]
        b.strings(A, m, 11, c * 9 - .8, -31, .5, .004, .5, slide=1, swell=(.4, .6), hall=.3)
        b.strings(A, m + 6, 9, c * 9 + 2.2, -34, .4, .006, .5, slide=-1, swell=(.5, .7), hall=.4)
        A.hit(sub(m - 12 if m > 34 else m, 9.2, .6, 2.4, 3.2), c * 9 + .2, -36)
        for k, n in enumerate((m + 12, m + 15, m + 18, m + 21)[: 3 + c % 2]):          # a choir that cannot hold its pitch
            x = breath_pad(r, n, 5.2, .5, "mm", "ah", 4, .9)
            wob = 2 ** (.35 * np.sin(np.linspace(0, TAU * .7, 200) + k) / 12)
            y = np.stack([bend(x[:, 0], wob), bend(x[:, 1], wob)], 1)
            A.hit(y, b.t(c, (0.6, 7.6)[k % 2]), -32, 0, dry=.7, cave=.5)
        for q, sh, v in ((1.5, (420, 1000, 2400, 3500), -33), (5, (300, 720, 1900, 3000), -31), (8.5, (420, 1000, 2400, 3500), -33), (12, (300, 720, 1900, 3000), -31)):
            s = 2.1
            A.hit(breath_noise(r, s, [(0, 0), (s * .5, 1), (s, 0)], sh, .5), b.t(c, q) - .6, v, r.uniform(-.4, .4), cave=.4)
        if c % 2 == 0:
            A.hit(bowed_metal(r, m + 24, 7, .7, rough=1), b.t(c, 5), -32, .6, dry=.5, cave=.7)
    say = lambda r, m, s: bend(piano(r, m, 6, .5, .5), np.array([1.0, .985, 1.01, .99]))
    for c, notes in ((1, [(62, 2), (69, 3), (70, 1), (68, 4)]), (3, [(69, 2), (68, 4)]), (5, [(62, 2), (69, 3), (70, 1), (69, 1), (66, 3)]), (7, [(70, 3), (69, 3)])):
        line(b, A, notes, say, c, 3, -23, 1, .2, cave=.4)

    for c in range(8):
        m = root[c]
        b.pattern(B, "8.5.6.5.7.5.6." * 4, lambda r, v, m=m: chug(r, m, .18, .35 + .4 * v, .9), -25.5, -.3, [c], cave=.12)
        b.pattern(B, "..4..5..4..5.." * 4, lambda r, v, m=m: piano(r, m + 18, .7, .3 + .4 * v, .8, .8), -28, .4, [c], cave=.2)
        for k, o in enumerate((24, 30, 33)):
            b.strings(B, m + o, 9.6, c * 9 + .1 * k, -32, .5, .008, .8, swell=(.55, .9), trem=7, width=.4 + .2 * k, cave=.3)
        if c % 2:
            B.hit(swell(r, 2.6, (120, 1800), 2), c * 9 + 6.4, -29, 0, cave=.3)
    b.pattern(B, "5.....4......." * 4, lambda r, v: lp(boom(r, 1, 50, .6), 300), -27, 0, cave=.2)
    b.pattern(B, "...3...2..3..2" * 4, lambda r, v: semis(src("10-slimewater-monsterwater/slime.{}".format(r.integers(2, 10))), -7), -33, .5, cave=.4)

    kicks = "9..7..9..7.8.." + "9..7..9..7.887"
    kd = [c * 9 + (k * 28 + i) * .25 * b.beat for c in range(8) for k in range(2) for i, _ in steps(kicks)]
    b.pattern(C, kicks, lambda r, v: kick(r), -20)
    b.pattern(C, "....9.....9..." + "....9.....9.79", lambda r, v: mix((snare(r), 1), (src("40-wet-towel-clubpoundhitattack-sounds/wet_towel_on_body_wet_towel_on_body-{:02}".format(r.integers(1, 30)))[:n_(.3)], .8)), -20, .05, cave=.15)
    b.pattern(C, "75375375375375", lambda r, v: shaker(r, 1, .05 + .04 * v, (2500, 8000)), -30, .45)
    b.pattern(C, "7..5.6..7.5.6.", lambda r, v: tom(r, [68, 80, 104][r.integers(3)]), -22.5, -.3, cave=.15)
    for c in range(8):
        lo = root[c] - 12 if root[c] > 37 else root[c]
        for h in range(4):
            for i, o in ((0, 0), (1, 0), (3, 1), (4, 0), (6, 6), (7, 5), (9, 0), (10, 0), (12, 3), (13, 1)):
                C.hit(growl_bass(r, lo + o, .15, .9, (450, 1500 if h % 2 else 1000, 300), 4), b.t(c, h * 3.5 + i * .25), -24.5 + r.uniform(-1.5, .5))
            for i, o in ((2, 24), (5, 25), (9, 30), (12, 24)):
                C.hit(chug(r, root[c] + o, .2, .95, 1.2), b.t(c, h * 3.5 + i * .25), -26, .6 * (-1) ** i, cave=.2)
        braam(b, C, lo, c, 0, 6, -24, (0, 6, 12))
        if c in (3, 7):
            C.hit(swell(r, 3), c * 9 + 6, -25, 0, cave=.4)
    stems("fever", A.mix(), B.mix(), duck_by(C.mix(), kd, .14), {
        "calm": "Breath in, breath out, a choir that slides off its notes. The motif comes back wrong.",
        "tense": "Seven beats to the bar, low bows and a wet click.",
        "combat": "Limping seven that never rests, wet backbeat, tritone bass."}, "93.33 bpm, 7/4, 2 bars per thump, 16 bars", 93.333, 7)


# ================================================================ engine

@piece("engine")
def engine():
    """120 bpm, 6/4: three bars to a thump. The motif is finished now, and it drives everything."""
    b = Band("engine", 18)
    r = b.r
    ch = [(38, (62, 65, 69)), (34, (62, 65, 70)), (41, (60, 65, 69)), (36, (60, 64, 67)), (43, (62, 67, 70)), (34, (62, 65, 70)), (33, (61, 64, 69)), (38, (62, 66, 69))]
    A, B, C = b.layer("a"), b.layer("b"), b.layer("c")
    u = 1.5                                    # motif beats are written at 80
    for c, (m, tri) in enumerate(ch):
        b.strings(A, m, 11, c * 9 - .8, -29, .6, .004, .7, swell=(.35, .6), hall=.35)
        A.hit(sub(m - 12 if m > 36 else m, 9.2, .7, 2.0, 3.0), c * 9 + .2, -35)
        for k, n in enumerate(tri):
            b.strings(A, n - 12, 10.5, c * 9 - .5 + .2 * k, -33, .5, .005, .7, swell=(.4, .65), width=.4 + .2 * k, hall=.45)
            A.hit(breath_pad(r, n, 10, .5, "oh", "ah", 4, .5), c * 9 - .3, -35, 0, dry=.5, cathedral=.6)
    for c0, up, lv in ((0, 0, -25), (4, -12, -24)):
        line(b, A, [(n + up, d) for n, d in MOTIF], lambda r, m, s: bow(r, m, s * 1.12, .65, .006, .8, swell=(.18, .8), players=4), c0, 0, lv, u, .15 if up else -.2, hall=.4, cathedral=.15)
    line(b, A, [(74, 4), (72, 2), (69, 6)], lambda r, m, s: piano(r, m, 6, .5, .1), 3, 0, -26, u, .3, cathedral=.35)
    line(b, A, [(69, 4), (66, 2), (62, 6)], lambda r, m, s: piano(r, m, 6, .5, .1), 7, 0, -26, u, .3, cathedral=.35)

    cell = [0, 7, 8, 7, 0, 7, 10, 7, 0, 7, 8, 7]                 # the motif's opening turned into a motor
    for c, (m, tri) in enumerate(ch):
        base = m + 12 if m < 40 else m
        for q in range(36):
            o = cell[q % 12]
            o = o - 1 if (c in (2, 3) and o == 8) else o
            B.hit(chug(r, base + o, .24, .45 + .35 * (q % 6 == 0) + .1 * (q % 3 == 0)), b.t(c, q * .5), -26.5 + 3 * (q % 6 == 0), -.4 if q % 2 else .4, hall=.14)
        b.strings(B, tri[2] + 12, 9.6, c * 9 + .1, -32, .5, .004, .8, swell=(.6, .88), trem=4, hall=.35)
        b.strings(B, tri[0] + 12, 9.6, c * 9 + .2, -33, .5, .004, .8, swell=(.6, .88), trem=4, width=.9, hall=.35)
        if c % 2:
            B.hit(swell(r, 2.6, (150, 2500)), c * 9 + 6.4, -29, 0, hall=.3)
    b.pattern(B, "7.....5.....6.....5.4...", lambda r, v: lp(boom(r, 1, 46, .8), 500), -25, 0, hall=.2)
    b.pattern(B, "..3.4...3.4...3.4...3.4.", lambda r, v: shaker(r, 1, .06), -35, .5)

    kicks = "9.....8...7.9.....8.7..." + "9.....8...7.9.....8.7..." + "9.....8...7.9..7..8.7788"
    kd = [c * 9 + i * .25 * b.beat for c in range(8) for i, _ in steps(kicks)]
    b.pattern(C, kicks, lambda r, v: kick(r), -20)
    b.pattern(C, "......9...........9....." * 2 + "......9...........9..7.9", lambda r, v: mix((snare(r), 1), (tom(r, 120), .6)), -19.5, .05, hall=.15)
    b.pattern(C, "7.5.6.5.7.5.6.5.7.5.6.55", lambda r, v: tom(r, [66, 78, 98][r.integers(3)]), -23, -.3, hall=.14)
    b.pattern(C, "835383538353835383538353", lambda r, v: shaker(r, 1, .05 + .03 * v), -30, .45)
    b.pattern(C, "9" + "." * 71, lambda r, v: mix((boom(r, 1, 40), 1), (pan_hit(r, 22, -14, 1, 1.4), .5)), -20, 0, hall=.3)
    for c, (m, tri) in enumerate(ch):
        lo = m - 12 if m > 36 else m
        for q in range(36):
            if q % 6 in (0, 1, 3, 4, 5):
                C.hit(growl_bass(r, lo + (12 if q % 12 == 10 else 0), .2, .9, (420, 1200, 300)), b.t(c, q * .5), -25 + 2 * (q % 3 == 0))
        braam(b, C, lo, c, 0, 11, -24)
        for k, n in enumerate(tri):                                   # brass, near enough: strings driven hard
            x = sat(norm(bow(r, n, 8.4, .9, .005, 1.1, swell=(.06, .8), players=4)), 2.5)
            C.hit(lp(x, 4200, 1), b.t(c, 0), -29, -.6 + .6 * k, hall=.3)
        if c in (3, 7):
            C.hit(swell(r, 3), c * 9 + 6, -24, 0, hall=.4)
    for c0 in (0, 4):
        line(b, C, MOTIF, lambda r, m, s: sat(norm(bow(r, m, s * 1.1, .95, .007, 1.2, swell=(.08, .85), players=5)), 2.0), c0, 0, -23, u, 0, hall=.35)
    stems("engine", A.mix(), B.mix(), duck_by(C.mix(), kd, .12), {
        "calm": "The whole motif in low strings over real chords: grief with a purpose.",
        "tense": "The motif's first notes become a motor in the bows.",
        "combat": "Full drums, driven strings, and the motif on top."}, "120 bpm, 6/4, 3 bars per thump, 24 bars", 120, 6)


# ================================================================ bosses

@piece("boss_foreman")
def boss_foreman():
    """133.33 bpm, 5/4: four bars to a thump."""
    b = Band("boss_foreman", 20)
    r = b.r
    root = [38, 38, 39, 38, 41, 39, 34, 33]
    S = Stage(LOOP)
    kicks = "9..7..9...8..7..9..." + "9..7..9...8..7..9.7." + "9..7..9...8..7..9..." + "9..7..9.7.8.78.89.99"
    kd = [c * 9 + i * .25 * b.beat for c in range(8) for i, _ in steps(kicks)]
    b.pattern(S, kicks, lambda r, v: kick(r), -20)
    b.pattern(S, "....9.......9......." * 3 + "....9.......9...7.89", lambda r, v: mix((snare(r), 1), (anvil(r, 1, -7), .7)), -19, .05, tunnel=.2)
    b.pattern(S, "9.7..79.7..79.7.7.9.", lambda r, v: pan_hit(r, [3, 5, 9, 11][r.integers(4)], -1, 1, .25), -25, .5, tunnel=.2)
    b.pattern(S, "8.......7...........", lambda r, v: pan_hit(r, 22, -14, 1, 1.4), -22, -.1, tunnel=.35)
    b.pattern(S, "73537353735373537353", lambda r, v: shaker(r, 1, .05 + .03 * v), -30, -.45)
    b.pattern(S, "." * 60 + "..7.8.7.88.7.8.78899", lambda r, v: tom(r, r.choice([70, 84, 104])), -21, -.2, [1, 3, 4, 5, 6, 7], tunnel=.15)
    riff = [(0, 0), (1, 0), (3, 1), (4, 0), (6, 0), (7, 6), (8, 5), (10, 0), (11, 0), (13, 3), (14, 1), (16, 0), (17, 0), (18, -2), (19, -1)]
    for c in range(8):
        lo = root[c] - 12 if root[c] > 36 else root[c]
        hot = c in (2, 3, 6, 7)
        for bar in range(4):
            for i, o in riff:
                S.hit(growl_bass(r, lo + o, .14, .9, (600, 1700 if hot else 1100, 380), 5), b.t(c, bar * 5 + i * .25), -23.5 + r.uniform(-1.5, .5))
            for i, o in ((2, 24), (5, 25), (9, 24), (12, 30), (15, 25)):
                S.hit(chug(r, root[c] + o, .2, .95, 1.2), b.t(c, bar * 5 + i * .25), -26 + hot, .6 * (-1) ** i, tunnel=.2)
        braam(b, S, lo, c, 0, 9, -22, (0, 1, 12) if c % 2 else (0, 7, 12))
        b.strings(S, root[c] + 36, 9.4, c * 9 + .1, -30, .6, .003, 1.1, swell=(.5, .9), trem=5, hall=.3)
        b.strings(S, root[c] + 37, 9.4, c * 9 + .1, -31 if hot else -34, .6, .003, 1.1, swell=(.5, .9), trem=5, hall=.3)
        if hot:                                              # the shift horn
            for q in (0, 10):
                h = sat(norm(sum(bow(r, n, 2.4, .9, .002, 1.2, slide=-2, swell=(.05, .8), players=3) for n in (50, 51, 57))), 4)
                S.hit(lp(h, 3800), b.t(c, q), -24, 0, tunnel=.4)
        S.hit(scrape(r, .9, 1, -6), b.t(c, 18), -28, .5, tunnel=.3)
        if c in (3, 7):
            S.hit(swell(r, 3), c * 9 + 6, -24, 0, hall=.3)
    master("boss_foreman", duck_by(S.mix(), kd, .10), -17.5, "The Foreman. Five beats, anvils, a shift horn in the second half of each phrase.", "133.33 bpm, 5/4, 4 bars per thump, 32 bars", 133.333, 5)


@piece("boss_brood")
def boss_brood():
    """160 bpm felt in two: six bars to a thump. The motif, inverted and dragged down, against a choir with no breath."""
    b = Band("boss_brood", 24)
    r = b.r
    root = [38, 38, 34, 33, 38, 41, 39, 33]
    S = Stage(LOOP)
    kicks = ("9.....8.....7.7." + "9.....8...8.....") * 2 + "9.....8.....7.7." + "9.8.9.8.7.8.7787"
    kd = [c * 9 + i * .25 * b.beat for c in range(8) for i, _ in steps(kicks)]
    b.pattern(S, kicks, lambda r, v: kick(r), -20)
    b.pattern(S, "........9......." * 5 + "........9...7.89", lambda r, v: mix((snare(r), 1), (boom(r, 1, 60, .6), .7)), -19, .05, hall=.18)
    b.pattern(S, "8.6.7.8.6.7.8.7." * 5 + "8.6.7.8.7.8.7898", lambda r, v: tom(r, [62, 74, 92][r.integers(3)]), -22, -.3, cave=.15)
    b.pattern(S, "7.4.5.4.7.4.5.45", lambda r, v: shaker(r, 1, .06 + .03 * v), -30, .45)
    b.pattern(S, "9" + "." * 95, lambda r, v: mix((boom(r, 1, 36), 1), (pan_hit(r, 22, -16, 1, 1.6), .5)), -19, 0, hall=.35)
    b.pattern(S, "....3.......4..." * 3, lambda r, v: semis(src("insect-or-alien-scream-short/insectoralienshort_0"), -9), -33, .6, cave=.5)
    for c in range(8):
        m = root[c]
        lo = m - 12 if m > 36 else m
        for q in range(24):
            for s_, o in ((0, 0), (.5, 0), (.75, 12 if q % 4 == 3 else 1)):
                S.hit(growl_bass(r, lo + o, .15, .9, (420, 1300, 300), 4), b.t(c, q + s_), -25 + 2 * (s_ == 0) + r.uniform(-1, 0))
        braam(b, S, lo, c, 0, 15, -22, (0, 6, 12) if c in (2, 6) else (0, 7, 12))
        for k, o in enumerate((24, 25, 30, 36)):
            x = breath_pad(r, m + o, 9.4, .7, "ah", "ee" if c % 2 else "oh", 5, .3)
            S.hit(sat(norm(x), 2), c * 9 + .05, -29, 0, dry=.7, cathedral=.4)
        for q in range(48):
            S.hit(chug(r, m + 24 + [0, 1, 0, 3, 0, 1, 6, 5][q % 8], .13, .5 + .4 * (q % 4 == 0), 1.1), b.t(c, q * .5), -29 + 2.5 * (q % 4 == 0), .55 * (-1) ** q, hall=.14)
        if c in (3, 7):
            S.hit(swell(r, 3.4), c * 9 + 5.6, -23, 0, hall=.4)
    dark = [(38, 2), (45, 3), (46, 1), (45, 2), (41, 4), (39, 2), (44, 4), (42, 2), (38, 4)]
    for c0 in (0, 4):
        line(b, S, dark, lambda r, m, s: sat(norm(bow(r, m, s * 1.1, 1, .005, 1.1, swell=(.07, .85), players=4)), 3), c0, 0, -22, 2, 0, hall=.3)
    master("boss_brood", duck_by(S.mix(), kd, .10), -17.5, "The Brood Mother. Running drums, a choir that never breathes in, the motif bent into a tritone.", "160 bpm felt in two, 4/4, 6 bars per thump, 48 bars", 160, 4)


# ================================================================ set pieces

@piece("title")
def title():
    """90 s loop at 80 bpm. A lamp in the rain. The tune stops where level one stops, then once goes one note further."""
    b = Band("title", 12, 90.0, human=.012)
    r = b.r
    S = Stage(90.0)
    root = [38, 34, 43, 45, 38, 41, 34, 33, 43, 38]
    pads = [(57, 62), (57, 65), (58, 62), (57, 61), (57, 62), (60, 65), (62, 65), (57, 64), (58, 62), (57, 62)]
    for c in range(10):
        b.strings(S, root[c], 12, c * 9 - 1.4, -31, .5, .003, .5, swell=(.4, .6), hall=.45)
        S.hit(sub(root[c] - 12 if root[c] > 37 else root[c], 9.4, .6, 3, 3.4), c * 9 + .1, -37)
        for k, n in enumerate(pads[c]):
            S.hit(breath_pad(r, n, 11, .5, "oo", "oh", 5, .7), c * 9 - .8 + k, -33, 0, dry=.5, cathedral=.6)
        if c % 3 == 1:
            S.hit(bowed_metal(r, 62 if c == 4 else 57, 8, .7), c * 9 + 2, -34, r.uniform(-.7, .7), dry=.4, cathedral=.8)
    say = lambda r, m, s: piano(r, m, 8, .5, .12, .1)
    for c, notes in ((1, [(62, 2), (69, 3), (70, 1), (69, 4)]), (4, [(62, 2), (69, 3), (70, 1)]), (6, [(62, 2), (69, 3), (70, 1), (69, 2), (65, 4)])):
        line(b, S, notes, say, c, 1, -22, 1, .1, hall=.35, cathedral=.2)
    for c, q, m in ((0, 5, 50), (2, 7, 55), (3, 4, 57), (3, 7, 45), (5, 3, 53), (5, 8, 60), (8, 4, 55), (8, 7, 50), (9, 5, 38)):
        S.hit(piano(r, m, 8, .42, .15, .1), b.t(c, q), -26, r.uniform(-.4, .3), hall=.4)
    S.hit(song(r, [(2.2, 12, .7), (3, 19, .9), (2.6, 20, .7), (1, 19, 0)], .9, .06), 8 * 9 + 3, -35, -.6, dry=.15, cathedral=1)
    master("title", S.mix(), -21, "Main menu. Piano, breath, low strings; something answers once, very far off.", "80 bpm, 10 thumps", 80, 4)


@piece("reveal")
def reveal():
    """90 s, once through. The Eye opens. Ten thumps: nothing, breath, one voice, many, the whole tune, and quiet."""
    b = Band("reveal", 12, 96.0, False, human=.012)
    r = b.r
    S = Stage(96.0, False)
    # 0-18 s: almost nothing. 18-36: the song. 36-54: the harmony arrives. 54-76: full bloom in D major. 76-96: held, let go.
    S.hit(sub(26, 24, .7, 9, 6), 0, -34)
    b.strings(S, 38, 26, .5, -34, .4, .002, .3, swell=(.6, .8), hall=.6)
    for t0, f, l in ((3, (300, 720, 1900, 3000), -34), (12, (360, 860, 2100, 3200), -32), (21, (420, 1000, 2300, 3300), -32)):
        S.hit(breath_noise(r, 6.5, [(0, 0), (3.4, 1), (6.5, 0)], f, .5), t0, l, 0, dry=.4, abyss=.5)
    S.hit(glass(r, 74, 7, .5), 9.0, -31, .4, dry=.5, cathedral=.8)
    S.hit(glass(r, 81, 7, .5), 10.5, -32, -.4, dry=.5, cathedral=.8)
    # one voice sings the whole of it
    sem = [(1.5, 12), (2.25, 19), (.75, 20), (1.5, 19), (3, 15), (1.5, 17), (3, 24), (1.5, 22), (3.0, 19)]
    S.hit(song(r, [(s, p, .75 + .2 * (p > 18)) for s, p in sem] + [(1, 19, 0)], .5, .05), 18.0, -24, .15, dry=.45, cathedral=.8)
    prog = [(18, 9.0, 38, (57, 62)), (27, 9.0, 43, (58, 62)), (36, 4.5, 34, (58, 62, 65, 69)), (40.5, 4.5, 41, (57, 60, 65, 69)), (45, 4.5, 43, (58, 62, 67, 70)), (49.5, 4.5, 45, (57, 62, 64, 69)),
            (54, 4.5, 38, (62, 66, 69, 74)), (58.5, 4.5, 43, (62, 67, 71, 74)), (63, 4.5, 40, (64, 67, 71, 76)), (67.5, 4.5, 45, (64, 69, 73, 76)), (72, 14, 38, (62, 66, 69, 74, 78))]
    for t0, d, m, ch in prog:
        g = np.interp(t0, [18, 36, 54, 72], [-33, -29, -25, -26])
        long = d * 1.35 + 1.2
        b.strings(S, m, long, t0 - .7, g, .6 + .2 * (t0 > 50), .004, .7, swell=(.25, .7), hall=.45)
        b.strings(S, m - 12 if m > 38 else m, long, t0 - .7, g - 2, .7, .002, .6, swell=(.25, .7), hall=.3)
        for k, n in enumerate(ch):
            S.hit(breath_pad(r, n, long + .5, .6, "oo" if t0 < 54 else "oh", "oh" if t0 < 54 else "ah", 6, .55 if t0 < 54 else .35), t0 - .8 + .06 * k, g - 3, 0, dry=.5, cathedral=.6)
            if t0 >= 36:
                b.strings(S, n, long, t0 - .5 + .05 * k, g - 5, .6, .006, .9, swell=(.3, .7), width=.3 + .15 * k, hall=.45)
            if t0 >= 54:
                b.strings(S, n + 12, long, t0 - .3, g - 9, .5, .006, 1.1, swell=(.35, .7), width=.8, cathedral=.4)
    # the tune again, everyone; the F has become F sharp
    full = [(62, 2), (69, 3), (71, 1), (69, 2), (66, 4), (67, 2), (74, 4), (73, 2), (69, 4)]
    line(b, S, full, lambda r, m, s: bow(r, m, s * 1.15, .8, .008, 1.0, swell=(.15, .8), players=6), 6, 0, -21.5, 1, -.15, hall=.45, cathedral=.15)
    line(b, S, full, lambda r, m, s: bow(r, m + 12, s * 1.15, .7, .008, 1.1, swell=(.15, .8), players=6), 6, 0, -25, 1, .2, hall=.5, cathedral=.25)
    line(b, S, full, lambda r, m, s: glass(r, m + 12, 6, .6), 6, 0, -29, 1, .3, dry=.5, cathedral=.7)
    S.hit(song(r, [(s, {20: 21, 15: 16, 22: 23}.get(p, p), .9) for s, p in sem] + [(1, 19, 0)], .45, .05), 54.0, -26, -.35, dry=.35, cathedral=.8)
    for t0, l in ((36, -28), (45, -26), (54, -20), (63, -23), (72, -22)):
        S.hit(boom(r, 1, 36, 2.4), t0, l, 0, hall=.5)
    S.hit(swell(r, 6, (150, 3000)), 48, -30, 0, cathedral=.5)
    for k, q in enumerate(np.arange(0, 18, .75)):               # light on water
        S.hit(glass(r, [74, 78, 81, 86, 81, 78][k % 6] + 0, 4, .4), 54 + q + r.normal(0, .02), -33, r.uniform(-.8, .8), dry=.4, cathedral=.7)
    line(b, S, [(74, 3), (69, 3), (66, 4)], lambda r, m, s: glass(r, m, 7, .5), 8, 9, -29, 1, 0, dry=.5, cathedral=.8)
    x = S.mix()
    x *= curve([(0, 0), (.02, 1), (.86, 1), (1, 0)], len(x))[:, None] ** 1.2
    x = x[:n_(94)]
    master("reveal", fade(x, .5, 4), -20.5, "The Eye. 18 s of almost nothing, a voice sings the whole motif at 18 s, harmony from 36 s, full bloom in D major at 54 s (put the title card there), fades from 80 s.", "80 bpm, starts on a thump", 80, 4, False, BRIGHT)


@piece("ending")
def ending():
    """About two minutes. Silence and a piano; she breathes; carried out; the sea; one last look."""
    b = Band("ending", 12, 124.0, False, human=.014)
    r = b.r
    S = Stage(124.0, False)
    p1 = lambda r, m, s: piano(r, m, 7, .45, .05, .15)
    # 0-27 s: alone. The tune in single notes, with the holes left in.
    for t0, m, l in ((2.0, 62, -23), (5.0, 69, -23), (9.8, 70, -23), (11.2, 69, -24), (14.0, 65, -24), (19.0, 55, -26), (19.05, 62, -25), (23.0, 57, -26), (23.05, 61, -25)):
        S.hit(p1(r, m, 0), t0, l, r.uniform(-.2, .2), hall=.4)
    S.hit(lp(colour(30, r, -1.6), 260) * curve([(0, 0), (.3, 1), (.8, 1), (1, 0)], n_(30)), 0, -42, 0, cave=.6)      # the hull, the water: not quite silence
    S.hit(sub(38, 27, .4, 10, 6), 1, -44)
    # 27-54 s: she takes it up
    prog = [(27, 9, 38, (57, 62)), (36, 9, 34, (58, 62, 65)), (45, 4.5, 43, (58, 62, 67)), (49.5, 4.5, 45, (57, 61, 64, 69)),
            (54, 4.5, 38, (62, 66, 69)), (58.5, 4.5, 43, (62, 67, 71)), (63, 4.5, 47, (62, 66, 71)), (67.5, 4.5, 45, (61, 64, 69)), (72, 4.5, 43, (59, 62, 67, 71)), (76.5, 4.5, 38, (57, 62, 66, 69)),
            (81, 4.5, 40, (59, 64, 67, 71)), (85.5, 4.5, 45, (57, 62, 64, 69)), (90, 9, 38, (62, 66, 69, 74)), (99, 6, 43, (62, 67, 71)), (105, 14, 38, (57, 62, 66))]
    for t0, d, m, ch in prog:
        g = np.interp(t0, [27, 45, 54, 72, 90, 99, 105], [-34, -30, -26, -24, -26, -30, -33])
        long = d * 1.35 + 1
        b.strings(S, m, long, t0 - .6, g, .65, .004, .7, swell=(.25, .7), hall=.45)
        if m > 38:
            b.strings(S, m - 12, long, t0 - .6, g - 3, .6, .002, .6, swell=(.25, .7), hall=.3)
        for k, n in enumerate(ch):
            b.strings(S, n, long, t0 - .5 + .06 * k, g - 4, .6, .006, .9, swell=(.3, .7), width=.3 + .15 * k, hall=.45)
            S.hit(breath_pad(r, n, long + .4, .6, "oo" if t0 < 72 else "oh", "ah" if 54 <= t0 < 99 else "oo", 6, .5), t0 - .7, g - 4, 0, dry=.5, cathedral=.6)
    for t0, l in ((27, -33), (36, -32), (45, -31)):
        S.hit(breath_noise(r, 5.5, [(0, 0), (2.8, 1), (5.5, 0)], (330, 800, 2000, 3100), .5), t0 + 1, l, 0, dry=.5, cave=.5)
    major = [(62, 2), (69, 3), (71, 1), (69, 2), (66, 4), (67, 2), (74, 4), (73, 2), (69, 4)]
    line(b, S, major, lambda r, m, s: bow(r, m, s * 1.15, .7, .007, .9, swell=(.15, .8), players=5), 6, 0, -23.5, 1, -.15, hall=.45)
    line(b, S, major, lambda r, m, s: piano(r, m + 12, 6, .5, 0, .1), 6, 0, -27, 1, .25, hall=.4)
    # 72: out into the air, a fourth higher, and the wardens under it
    high = [(67, 2), (74, 3), (76, 1), (74, 2), (71, 4), (69, 2), (76, 4), (74, 2), (74, 6)]
    line(b, S, high, lambda r, m, s: bow(r, m, s * 1.15, .85, .008, 1.0, swell=(.14, .82), players=6), 8, 0, -21, 1, -.1, hall=.45, cathedral=.15)
    line(b, S, high, lambda r, m, s: bow(r, m + 12, s * 1.15, .7, .008, 1.1, swell=(.14, .82), players=6), 8, 0, -25, 1, .25, hall=.5)
    S.hit(song(r, [(3, 17, .8), (3, 24, .95), (3, 21, .85), (4.5, 19, .9), (4.5, 26, .9), (1, 24, 0)], .6, .05), 72, -28, .4, dry=.35, cathedral=.8)
    for t0, l in ((54, -26), (63, -26), (72, -20), (81, -23), (90, -22)):
        S.hit(boom(r, 1, 38, 2.2), t0, l, 0, hall=.45)
    S.hit(swell(r, 5, (150, 3500)), 67, -28, 0, cathedral=.5)
    # 99 on: she looks back, and dives
    S.hit(song(r, [(1.5, 12, .8), (2.25, 19, .95), (.75, 21, .9), (1.5, 19, .85), (4, 16, .8), (1.5, 14, 0)], .6, .05), 99, -26, -.5, dry=.3, cathedral=.95)
    for t0, m, l in ((109.5, 62, -25), (111.1, 69, -25), (113.4, 66, -26), (116.0, 74, -28)):
        S.hit(p1(r, m, 0), t0, l, .1, hall=.4, cathedral=.2)
    x = S.mix()[:n_(122)]
    master("ending", fade(x, .02, 5), -21, "0 s alone at the piano, 27 s she breathes and the strings enter, 54 s the tune in D major, 72 s out into the air, 99 s she looks back and dives, last note at 116 s.", "80 bpm, starts on a thump", 80, 4, False, BRIGHT)


@piece("death_sting")
def death_sting():
    b = Band("death_sting", 12, 9.0, False)
    r = b.r
    S = Stage(8.5, False)
    S.hit(boom(r, 1, 36, 2.6), .02, -18, 0, hall=.5)
    S.hit(pan_hit(r, 22, -16, 1, 1.6), .02, -23, 0, cathedral=.5)
    braam(b, S, 26, 0, 0, 7, -20, (0, 12, 13))
    for k, m in enumerate((62, 69, 70)):
        S.hit(piano(r, m - 12, 6, .7, .8), 1.1 + k * .55 + .08 * k * k, -23, -.3 + .3 * k, hall=.5)
    S.hit(breath_pad(r, 57, 5, .6, "ah", "mm", 5, .8), .8, -28, 0, dry=.5, cathedral=.6)
    b.strings(S, 39, 6, .6, -28, .6, .004, .7, slide=4, swell=(.2, .6), hall=.5)
    master("death_sting", fade(S.mix(), .001, 2.5), -19, "You died. The three notes, too low.", "", 0, 0, False)


@piece("victory_sting")
def victory_sting():
    b = Band("victory_sting", 12, 10.0, False)
    r = b.r
    S = Stage(10.0, False)
    S.hit(boom(r, 1, 40, 2.2), .02, -20, 0, hall=.4)
    for m, l in ((38, -24), (50, -26), (57, -27), (62, -27), (66, -28)):
        b.strings(S, m, 6.5, .05, l, .75, .005, .9, swell=(.08, .6), hall=.45)
        if m > 50:
            S.hit(breath_pad(r, m, 6.5, .6, "oh", "ah", 5, .4), .1, -29, 0, dry=.5, cathedral=.6)
    line(b, S, [(67, 1), (74, 2), (73, 1), (69, 1), (74, 4)], lambda r, m, s: mix((norm(bow(r, m, s * 1.2, .8, .007, 1, swell=(.12, .8), players=5)), .8), (norm(glass(r, m + 12, 4, .5)), .35)), 0, .4, -21.5, .75, 0, hall=.45)
    master("victory_sting", fade(S.mix(), .001, 2.5), -19, "After a boss or a level. The tune's last turn, home to D.", "", 0, 0, False)


if __name__ == "__main__":
    import multiprocessing as mp

    import bright                     # registers the lighter half
    PIECES = bright.PIECES
    args = sys.argv[1:]
    jobs = 4
    if args[:1] == ["-j"]:
        jobs, args = int(args[1]), args[2:]
    with mp.get_context("fork").Pool(jobs) as pool:
        for n, j in [(n, pool.apply_async(PIECES[n])) for n in args or PIECES]:
            try:
                j.get()
            except Exception as e:
                print("FAILED", n, repr(e))
                raise
