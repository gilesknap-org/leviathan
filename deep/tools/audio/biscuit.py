"""Biscuit, a baby warden the size of a spaniel. Her mother sings; Biscuit squeaks, hiccups and is delighted.

One voice throughout: a small soft throat around 500 Hz that breaks upward, with a wet nose. Toy-like at the front, warden at the back:
under each squeak is a scrap of the big creature's gliding tone, two octaves up.
"""
import numpy as np

from creatures import song, wet
from dsp import *

C1, C2 = "80-cc0-creature-sfx/", "80-cc0-creture-sfx-2/"
CUTE = [C1 + "cute_05", C1 + "cute_09", C1 + "cute_08", C2 + "misc_17", "tiny-creatures-sounds/battlecry1", "tiny-creatures-sounds/battlecry2"]


def squeak(r, sec, f0, amp=((0, 0), (.12, 1), (.6, .8), (1, 0)), mouth=((0, .2), (.4, 1), (1, .3)), breath=.18, crack=0.0):
    """A little throat. f0: Hz points along the call; mouth 0 to 1 opens the vowel from 'm' to 'a'; crack makes the voice break."""
    n = n_(sec)
    f = curve(f0 if isinstance(f0[0], tuple) else list(f0), n) * 2 ** (drift(n, 7, r, -.35, .35) / 12)
    if crack:
        jump = drift(n, 11, r) > 1 - 1.3 * crack
        f = f * np.where(jump, 1.5, 1)
        f = lp(np.r_[np.full(300, f[0]), f], 70, 1)[300:]
    f = f * 2 ** (.5 * drift(n, 38, r) / 12)                    # not a steady hand
    g = glottis(f, r, .22, breath, .12, .55) * (1 + .35 * drift(n, 55, r))
    o = curve(list(mouth), n)
    out = 0
    for (a, b), bw, w in (((520, 1150), .22, 1), ((1500, 2100), .14, .8), ((3300, 3900), .12, .45)):
        c = a + (b - a) * o
        x = np.zeros(n)                                         # moving formants by crossfading three still ones
        for k in range(3):
            fk = a + (b - a) * k / 2
            x += bp(g, fk * (1 - bw), fk * (1 + bw), 1) * np.clip(1 - np.abs((c - a) / (b - a) * 2 - k), 0, 1)
        out = out + norm(x) * w
    air = bp(r.normal(0, .3, n), 1200, 7000)
    return norm(norm(out) + breath * .35 * norm(air)) * curve(list(amp), n)


def toy(r, k, s=0.0):
    """A recorded small creature, tuned into Biscuit's range."""
    return norm(semis(src(CUTE[k % len(CUTE)], trim=-34), s + r.uniform(-1, 1)))


def pup(r, k, sec=None, s=0.0):
    """The most animal of the recordings, for the calls that matter. Stretched to sec."""
    x = src([C2 + "misc_17", "tiny-creatures-sounds/battlecry2", "tiny-creatures-sounds/battlecry1", "tiny-creatures-sounds/laugh"][k % 4], trim=-34)
    x = shift(x, s + r.uniform(-.7, .7), max(.5, min(2.0, len(x) / SR / sec)) if sec else 1)
    return norm(x)


def mum(r, notes):
    """The warden inside: a gliding tone, high and small."""
    return norm(lp(song(r, notes, .12, .1), 4500))


def sniff(r, sec=.13, out=False):
    x = bp(r.normal(0, .3, n_(sec)), 700, 5200)
    x = norm(ring(x, [900, 1900, 3100] if not out else [600, 1300, 2300], [.006, .005, .004], [1, .8, .6])) + .35 * norm(x)
    return norm(x * curve([(0, 0), (.6, 1), (1, 0)] if not out else [(0, 0), (.15, 1), (1, 0)], len(x)))


def small(x):
    return verb(hp(x, 190), "room", .06)


@sfx("biscuit_idle", 5, dist=18, vol=-9, note="Talking to itself: a mumble, a query, a hiccup, a hum, a sigh.")
def biscuit_idle(r, i):
    if i == 0:
        x = mix(*[(squeak(r, .16, (430 * u, 520 * u, 460 * u), mouth=[(0, 0), (.5, .4), (1, 0)]), .4, .19 * k) for k, u in enumerate((1, 1.12, .95, 1.2))], (toy(r, 2, 1), .8, .02), (toy(r, 1, 3), .8, .40))
    elif i == 1:
        x = mix((squeak(r, .42, (480, 460, 560, 860)), .6), (pup(r, 0, .4, 0), .8), (mum(r, [(.35, 34, .7), (.1, 41, 0)]), .25))
    elif i == 2:
        x = mix((squeak(r, .10, (900, 520), amp=[(0, 0), (.1, 1), (1, 0)]), 1), (sniff(r, .1), .3, .16), (squeak(r, .22, (420, 390), breath=.4), .4, .42))
    elif i == 3:
        x = mix((mum(r, [(.35, 36, .8), (.3, 43, .9), (.5, 41, .8), (.1, 41, 0)]), .7), (squeak(r, 1.1, (520, 780, 700, 690), mouth=[(0, 0), (1, .1)], breath=.3), .6))
    else:
        x = mix((sniff(r, .3), .4), (squeak(r, .7, (640, 560, 380), breath=.7, amp=[(0, 0), (.1, 1), (1, 0)]), .8, .26))
    return small(x)


@sfx("biscuit_happy", 5, dist=25, vol=-6, note="Yips and a trill. Praise, play, being stroked awake, running about.")
def biscuit_happy(r, i):
    yips = [(620, 1150, 880), (700, 1300, 900), (560, 980, 1250), (800, 1400, 1000), (640, 1200, 700)][i]
    xs = [(squeak(r, r.uniform(.11, .17), [f * r.uniform(.94, 1.08) for f in yips], amp=[(0, 0), (.08, 1), (.6, .8), (1, 0)], crack=.2), 1, k * r.uniform(.17, .21)) for k in range(2 + i % 3)]
    end = xs[-1][2] + .2
    n = n_(.42)
    trill = squeak(r, .42, [(0, 760), (.5, 1050), (1, 900)]) * (.35 + .65 * np.abs(np.sin(np.pi * 17 * np.arange(n) / SR)))
    return small(mix(*xs, (pup(r, 1 + i, None, 2), .85, .02), (trill, .8, end)))


@sfx("biscuit_call", 4, push=3, dist=60, vol=-4, note="Over here! Two rising notes. For pointing at a secret, or being left behind.")
def biscuit_call(r, i):
    a = 520 * [1, 1.08, .94, 1.15][i]
    x = mix((squeak(r, .22, (a, a * 1.1, a * 1.06), crack=.1), .85), (squeak(r, .5, (a * 1.2, a * 1.95, a * 1.8, a * 1.65), mouth=[(0, .4), (.3, 1), (1, .8)], crack=.12), .6, .27), (pup(r, i, .5, 1), .9, .25), (mum(r, [(.2, 37, .8), (.5, 44, 1), (.1, 44, 0)]), .3))
    return verb(small(x), "cave", .05)


@sfx("biscuit_cry", 4, push=2, dist=80, vol=-3, note="Trapped or lost: a thin wail that falls and catches. This is what is heard from the saddle.")
def biscuit_cry(r, i):
    a = 760 * [1, 1.1, .92, 1.04][i]
    x = mix((squeak(r, .95, [(0, a * .8), (.12, a * 1.25), (.5, a * 1.1), (1, a * .7)], amp=[(0, 0), (.1, 1), (.6, .8), (1, 0)], mouth=[(0, .3), (.2, 1), (1, .5)], breath=.3, crack=.18), .65), (pup(r, [0, 1, 0, 1][i], .95, -1), .9),
            (sniff(r, .09), .3, 1.02), (sniff(r, .09), .3, 1.16), (squeak(r, .45, [(0, a * .8), (.3, a * .95), (1, a * .55)], breath=.45), .55, 1.32), (mum(r, [(.4, 42, .8), (.7, 38, .8), (.1, 36, 0)]), .3))
    return verb(small(x), "cave", .07)


@sfx("biscuit_hurt", 3, dist=30, vol=-5, note="Startled yelp, then indignation. Never real pain: it cannot be harmed.")
def biscuit_hurt(r, i):
    return small(mix((squeak(r, .17, (900, 1500, 760), amp=[(0, 0), (.04, 1), (1, 0)], crack=.3), .5), (squeak(r, .3, (480, 560, 430), mouth=[(0, 0), (.4, .5), (1, 0)], breath=.3), .55, .26), (pup(r, i + 1, .3, 4), 1)))


@sfx("biscuit_curl", 3, dist=20, vol=-6, note="Danger: a gulp, and the soft plates click shut into a ball.")
def biscuit_curl(r, i):
    plates_ = [(norm(modes(.09, [f := r.uniform(520, 900), f * 2.3, f * 3.9], [.05, .03, .02], [1, .5, .3], r, .01)), r.uniform(.4, .9), .16 + .055 * k + r.uniform(0, .015)) for k in range(7)]
    return small(mix((squeak(r, .13, (700, 1050), mouth=[(0, .6), (1, 0)]), .7), *plates_, (squeak(r, .28, (420, 400), mouth=[(0, 0), (1, 0)], breath=.4), .3, .66)))


@sfx("biscuit_uncurl", 3, dist=20, vol=-6, note="Safe again: plates open, a shake that rattles, a sneeze of a squeak.")
def biscuit_uncurl(r, i):
    rattle = [(norm(modes(.06, [f := r.uniform(600, 1100), f * 2.4], [.035, .02], [1, .5], r, .01)), r.uniform(.3, .7), .05 + .042 * k) for k in range(13)]
    return small(mix(*rattle, (squeak(r, .2, (560, 900, 760)), .8, .68)))


@sfx("biscuit_brave", 3, push=3, dist=40, vol=-4, note="The mightiest roar it has. Sends one skitter away. It breaks in the middle.")
def biscuit_brave(r, i):
    n = n_(.7)
    growl = squeak(r, .7, [(0, 230), (.35, 330), (.55, 620), (.7, 420), (1, 260)], amp=[(0, 0), (.08, 1), (.75, 1), (1, 0)], mouth=[(0, .3), (.3, 1), (1, .7)], breath=.35, crack=.25) * (.55 + .45 * np.sin(TAU * 31 * np.arange(n) / SR))
    return verb(small(mix((sat(growl, 2), 1), (semis(toy(r, 4 + i % 2), -5), .5, .02), (squeak(r, .09, (900, 700)), .45, .78))), "cave", .06)


@sfx("biscuit_stroke", 4, dist=12, vol=-7, note="Being stroked: a purr with a melting squeak on top. 1.8 s.")
def biscuit_stroke(r, i):
    n = n_(1.8)
    t = np.arange(n) / SR
    rate_ = 24 * (1 + .05 * drift(n, 2, r))
    purr = formants((np.cumsum(rate_) / SR % 1 < .25) * r.normal(.6, .5, n), (300, 700, 1500), (120, 180, 300), (1, .6, .3))
    purr = hp(norm(purr), 140) * curve([(0, 0), (.2, 1), (.5, .6), (.6, 1), (1, 0)], n)
    x = squeak(r, .8, [(0, 640), (.3, 880 + 60 * i), (1, 620)], mouth=[(0, 0), (.4, .3), (1, 0)], breath=.4)
    return small(mix((purr, .8), (x, .5, .25 + .15 * (i % 2)), (sniff(r, .22, True), .2, 1.45)))


@sfx("biscuit_sniff", 4, dist=12, vol=-9, note="Three or four quick sniffs, sometimes a snort.")
def biscuit_sniff(r, i):
    at, xs = 0, []
    for k in range(3 + i % 2):
        xs.append((sniff(r, r.uniform(.07, .12)), r.uniform(.6, 1), at))
        at += r.uniform(.13, .19)
    if i % 2:
        xs.append((sniff(r, .16, True), .9, at + .08))
    return small(mix(*xs, (squeak(r, .1, (520, 640), mouth=[(0, 0), (1, .2)]), .25, at + .02)))


@sfx("biscuit_steal", 3, dist=20, vol=-6, note="Got the wrench. A smothered giggle, much too pleased.")
def biscuit_steal(r, i):
    return small(mix(*[(squeak(r, .075, (760 * u, 980 * u, 800 * u), mouth=[(0, 0), (.5, .4), (1, 0)], breath=.3), .9 - .08 * k, k * .105 + r.uniform(0, .01)) for k, u in enumerate((1, 1.1, 1.04, 1.18, 1.08, .96)[: 4 + i])], (pup(r, 3, .5, 2 + i), .9, .03)))


@sfx("biscuit_sleep", 3, dist=10, vol=-12, note="One slow snore with a whistle in the nose. Repeat every 3 to 4 s.")
def biscuit_sleep(r, i):
    n = n_(1.1)
    x = norm(formants((np.cumsum(np.full(n, 27.0) * (1 + .1 * drift(n, 3, r))) / SR % 1 < .3) * r.normal(.6, .4, n), (330, 800, 1700), (110, 170, 300), (1, .6, .25))) * curve([(0, 0), (.6, 1), (1, 0)], n)
    return small(mix((x, .7), (squeak(r, .9, [(0, 980), (.5, 860 + 40 * i), (1, 700)], mouth=[(0, 0), (1, 0)], breath=.8), .28, 1.35)))


@sfx("biscuit_footstep", 6, dist=14, vol=-14, note="Oversized soft feet: a pat and two claws.")
def biscuit_footstep(r, i):
    pad = mix((thump(r, 210, 120, .07, .05, .012), .8), (lp(wet(r, i, 3), 2600)[:n_(.08)], .22), (bp(white(.05, r), 300, 2400) * decay(.05, .025), .4))
    claws = [(norm(modes(.03, [f := r.uniform(2100, 3300), f * 1.9], [.012, .008], [1, .4], r, .02)), .13, .012 + .011 * k) for k in range(2)]
    return mix((norm(pad), .9), *claws)
