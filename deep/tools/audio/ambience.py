"""Beds for whole places: 72 s, stereo, circular. ambience.py [names]"""
import sys

import numpy as np

from creatures import bubbles, chitter, patter, song, wet
from dsp import *
from score import Stage, note_book, ring3, spectrum_eq
from world import METAL, ROCKS, distant_knock, drip, hum, metal_groan
from weapons import breath_noise, clunk, crackle, tick

LEN = 72.0
AMB = {}


def amb(note):
    def w(fn):
        AMB[fn.__name__] = (fn, note)
        return fn
    return w


def bed(r, make, over=3.0):
    """Two independent channels of the same texture, joined end to end."""
    return np.stack([seam(make(r)[:n_(LEN + over)], LEN, over) for _ in range(2)], 1)


def noise(r, slope=-1.0):
    return colour(LEN + 3.1, r, slope)


def slow(r, hz, lo, hi):
    return drift(n_(LEN), hz, r, lo, hi, loop=True)


def wide(x, k=.7):
    m = x.mean(1, keepdims=True)
    return m + (x - m) * k


def recording(path, a, over=3.0):
    """72 s of a stereo field recording from second a; mono ones get a second stretch as the other side."""
    f = next(p for p in SRC.glob(path + ".*"))
    x, sr = sf.read(f, always_2d=True)
    if sr != SR:
        x = soxr.resample(x, sr, SR, "VHQ")
    x = x[n_(a):n_(a + LEN + over)]
    return seam(x / np.abs(x).max(), LEN, over)


def far(r, s, make, count, level, rooms, sides=.9, cut=None):
    """Scatter single events through the bed, evenly enough never to clump. level sets the loudest, in LUFS."""
    slot = LEN / count
    for k in range(count):
        x = make(r, k)
        if cut:
            x = lp(x, cut)
        s.add(x, (k + r.uniform(.1, .9)) * slot, db(level + 5 - loud(x) - r.uniform(0, 9)), r.uniform(-sides, sides), **rooms)


@amb("Rain on rock and steel, gusts, surf below, thunder a long way off. Outside in level 1.")
def amb_storm(r):
    s = Stage(LEN)
    s.lay(wide(recording("storm-arwen-2022/storm_arwen_2022", 40), .9), -24)
    gust = slow(r, .16, .25, 1)[:, None]
    s.lay(bed(r, lambda r: bp(noise(r, -1.2), 160, 900)) * gust, -29)
    s.lay(bed(r, lambda r: bp(noise(r, -.4), 1800, 9500)) * (.6 + .4 * slow(r, .2, 0, 1)[:, None]), -29)
    s.lay(np.stack([seam(crackle(r, LEN + 1, 420, 1200, 8000, 4, .0010, 0), LEN, 1) for _ in range(2)], 1), -31, room=.2)
    whistle = [ring3(sweep(r.normal(0, .3, n_(LEN)), 420 + 260 * slow(r, .2, 0, 1), 9, "band"), lambda x: x) * slow(r, .15, -.6, 1).clip(0) for _ in range(2)]
    s.lay(np.stack(whistle, 1), -42, hall=.5)
    far(r, s, lambda r, k: lp(src(["beach-ocean-waves/wave_0{}_cc0-18363__jasinski__alkaibeach".format(1 + k % 4)][0]), 1800), 10, -34, {"cave": .5})
    far(r, s, lambda r, k: semis(src(METAL + f"metal_sheet_0{1 + k % 6}"), -5), 9, -42, {"hall": .8}, cut=2500)
    from world import thunder
    for t in (19, 55):
        x = lp(thunder(r, 1), 420)
        s.add(x, t, db(-29 - loud(x)), r.uniform(-.5, .5), hall=.4)
    return s


@amb("Dead mains hum, tired ventilation, cooling metal, one failing lamp, drips. Level 1 inside.")
def amb_station(r):
    s = Stage(LEN)
    s.lay(bed(r, lambda r: lp(noise(r, -1.7), 320)) * slow(r, .1, .7, 1)[:, None], -33)
    vent = bed(r, lambda r: bp(noise(r, -.9), 240, 1700))
    s.lay(vent * (.7 + .3 * slow(r, .4, 0, 1))[:, None], -33)
    h = np.zeros(n_(LEN))
    t = np.arange(n_(LEN)) / SR
    for k, a in ((1, .5), (2, 1), (3, .25), (4, .4), (6, .22), (8, .1)):
        h += a * np.sin(TAU * 50 * k * t + k) * slow(r, .12, .5, 1)
    s.lay(np.stack([h, np.roll(h, 331)], 1), -40)
    far(r, s, drip, 19, -36, {"tunnel": .5, "hall": .25})
    far(r, s, lambda r, k: semis(src(METAL + "tools_{:02}".format(1 + k % 12)), -4), 11, -46, {"tunnel": .9})
    far(r, s, lambda r, k: metal_groan(r, k % 5), 5, -35, {"hall": .7}, cut=1500)
    far(r, s, lambda r, k: distant_knock(r, k), 2, -38, {"hall": .6})
    far(r, s, lambda r, k: hp(hum(r, r.uniform(.15, .5), 100, 2), 300) * 1.0, 8, -46, {"tunnel": .7}, sides=.4)
    return s


@amb("Wide dark rock, air moving, grit falling, machinery that never quite stops far below. Level 2.")
def amb_mine(r):
    s = Stage(LEN)
    s.lay(recording("underwater-or-space-engine-rumble/deep_rumble", 4), -36)
    s.lay(bed(r, lambda r: lp(noise(r, -1.8), 260)) * slow(r, .08, .6, 1)[:, None], -34)
    s.lay(bed(r, lambda r: bp(noise(r, -1.1), 200, 1300)) * slow(r, .11, .3, 1)[:, None], -33)
    n = n_(LEN)
    beat = np.zeros(n + SR * 3)         # a jaw crusher somewhere: 48 strokes, an even number to the loop
    for k in range(48):
        c = lp(clunk(r, 92, .8, .4, .1), 420) * r.uniform(.7, 1)
        j = int(k * n / 48)
        beat[j:j + len(c)] += c
    s.lay(wrap(beat, n), -41, .35, cave=.8)
    far(r, s, lambda r, k: scatter(r, [src(q) for q in ROCKS], 1.6, 9, (0, 1), (-3, 5), 1.8), 11, -37, {"cave": .7})
    far(r, s, lambda r, k: bend(src(f"50-rpg-sound-effects/OGG_creak{1 + k % 3}"), np.array([.55, .4])), 6, -42, {"cave": .8}, cut=2200)
    far(r, s, drip, 8, -39, {"cave": .6})
    far(r, s, lambda r, k: metal_groan(r, k % 5), 2, -37, {"hall": .8}, cut=900)
    return s


@amb("Wind climbing a deep bore: the shaft sings a slow uncertain fifth, cables tick, drops fall a long way.")
def amb_shaft(r):
    s = Stage(LEN)
    s.lay(bed(r, lambda r: lp(noise(r, -1.7), 300)), -36)
    for f, g, p in ((73.4, 1, -.3), (110, .8, .4), (146.8, .45, .1), (220.5, .3, -.5), (331, .16, .6)):
        x = np.tile(r.normal(0, .3, n_(LEN)), 2)
        y = sweep(x, np.tile(f * (1 + slow(r, .15, -.025, .025)), 2), 22, "band")[n_(LEN):]
        s.lay(norm(y) * slow(r, .13, -.2, 1).clip(0), -37 + 20 * np.log10(g), p, cave=.5)
    s.lay(bed(r, lambda r: bp(noise(r, -.9), 350, 2600)) * slow(r, .14, .15, 1)[:, None] ** 1.6, -32)
    far(r, s, lambda r, k: semis(src(f"80-cc0-rpg-sfx/chain_0{1 + k % 3}"), -7), 7, -43, {"cave": .9}, cut=3000)
    far(r, s, drip, 14, -36, {"cathedral": .5}, sides=.6)
    far(r, s, lambda r, k: metal_groan(r, k % 5), 3, -38, {"cathedral": .6}, cut=1200)
    return s


@amb("Still luminous water in a vast room. The air draws in and out once every eighteen seconds. Level 3.")
def amb_cistern(r):
    s = Stage(LEN)
    n = n_(LEN)
    tide = .5 - .5 * np.cos(TAU * np.arange(n) / SR / 18)
    s.lay(bed(r, lambda r: lp(noise(r, -1.6), 240)), -37)
    s.lay(bed(r, lambda r: bp(noise(r, -1.0), 260, 1500)) * (.2 + .8 * tide[:, None] ** 1.5), -34, cave=.4)
    lap = np.concatenate([src(f"water-waves/wave_0{k}_cc0-11505__transitking__wavesound") for k in (1, 2, 3, 4)])
    s.lay(np.stack([seam(grains(lap, LEN + 2, 5, (.5, 1.3), (-6, 0), r), LEN, 2) for _ in range(2)], 1) * (.4 + .6 * np.roll(tide, n_(3))[:, None]), -33, cathedral=.25)
    s.lay(np.stack([seam(bubbles(r, LEN + 1, 1.6, 300, 1100, 2.5), LEN, 1) for _ in range(2)], 1), -41, cathedral=.6)
    far(r, s, drip, 26, -34, {"cathedral": .5})
    for m, p in ((62, -.6), (69, .5), (74, .1), (76, -.2)):       # the light hums
        f = 440 * 2 ** ((m - 69) / 12)
        f = round(f * LEN) / LEN
        t = np.arange(n) / SR
        x = (np.sin(TAU * f * t) + .5 * np.sin(TAU * round(f * 1.0035 * LEN) / LEN * t)) * slow(r, .09, -.5, 1).clip(0)
        s.lay(x, -46, p, cathedral=.8)
    s.lay(song(r, [(2.2, 19, .7), (2.6, 24, .8), (2.4, 19, 0)], .9, .05), -45, -.7, 47, dry=.2, cathedral=1)
    return s


@amb("Inside. Wet walls sliding, slow lungs, fluid finding its way down. No heartbeat: the thump is that. Level 4.")
def amb_body(r):
    s = Stage(LEN)
    n = n_(LEN)
    s.lay(bed(r, lambda r: lp(noise(r, -1.9), 200)), -37)
    cyc = (np.arange(n) / SR / 9 + .35) % 1       # one breath to each thump
    inn, out = np.exp(-((cyc - .22) / .11) ** 2), np.exp(-((cyc - .62) / .14) ** 2)
    a = np.stack([ring3(formants(r.normal(0, .3, n), (300, 720, 1700), (110, 170, 300), (1, .7, .3)), lambda x: x) for _ in range(2)], 1)
    b = np.stack([formants(r.normal(0, .3, n), (210, 520, 1300), (90, 150, 280), (1, .7, .22)) for _ in range(2)], 1)
    s.lay(norm(a) * inn[:, None], -35, cave=.3)
    s.lay(norm(b) * out[:, None], -32, cave=.3)
    clips = [lp(wet(r, k, -8), 2200) for k in range(10)]
    s.lay(np.stack([seam(sum(grains(c, LEN + 2, .8, (.2, .5), (-5, 0), r) for c in clips), LEN, 2) for _ in range(2)], 1), -36, flesh=.6, cave=.12)
    s.lay(np.stack([seam(lp(bubbles(r, LEN + 1, 5, 70, 420, 2), 900), LEN, 1) for _ in range(2)], 1), -38, flesh=.8)
    flow = np.stack([ring3(sweep(noise(r, -1)[:n], 260 + 160 * slow(r, .3, -1, 1), 1.4, "band"), lambda x: x) for _ in range(2)], 1)
    s.lay(np.stack([np.roll(flow[:, 0], 0), flow[:, 1]], 1) * slow(r, .1, .3, 1)[:, None] * _edge(n)[:, None], -38)
    far(r, s, lambda r, k: bend(src(f"ghost-monster-voice-moaning-growling/wav_qubodup-GhostMoan0{1 + k % 4}"), np.array([.6, .5])), 4, -36, {"cave": .8}, cut=500)
    return s


def _edge(n, sec=1.5):
    """Dips to nothing at the loop point, for textures that cannot be wrapped."""
    e = np.ones(n)
    m = n_(sec)
    w = np.sin(np.linspace(0, np.pi / 2, m)) ** 2
    e[:m], e[-m:] = w, w[::-1]
    return e


@amb("The heart chamber: blood going by like a river behind the wall, a held low D in the bone, the rig's current. Level 5.")
def amb_heart(r):
    s = Stage(LEN)
    n = n_(LEN)
    cyc = (np.arange(n) / SR / 9) % 1
    surge = .45 + .55 * np.exp(-((cyc - .16) / .1) ** 2) + .3 * np.exp(-((cyc - .4) / .15) ** 2)
    s.lay(bed(r, lambda r: lp(noise(r, -1.8), 220)), -37)
    river = bed(r, lambda r: bp(noise(r, -1.2), 120, 900))
    s.lay(river * surge[:, None], -31, cave=.3)
    s.lay(np.stack([seam(lp(bubbles(r, LEN + 1, 14, 60, 380, 2), 800), LEN, 1) for _ in range(2)], 1) * surge[:, None], -37, cave=.4)
    t = np.arange(n) / SR
    for m, g, p in ((38, 1, 0), (45, .6, -.4), (50, .4, .4), (57, .15, .2)):
        f = round(440 * 2 ** ((m - 69) / 12) * LEN) / LEN
        x = (np.sin(TAU * f * t) + .4 * np.sin(TAU * 2 * f * t + 1) + .15 * np.sin(TAU * 3 * f * t)) * slow(r, .1, .15, 1)
        s.lay(x, -38 + 20 * np.log10(g), p, abyss=.3)
    s.lay(np.stack([seam(crackle(r, LEN + 1, 5, 1800, 8000, 4), LEN, 1) for _ in range(2)], 1), -46, cave=.7)
    far(r, s, lambda r, k: metal_groan(r, k % 5), 4, -38, {"cathedral": .6}, cut=1100)
    far(r, s, lambda r, k: lp(chitter(r, r.uniform(.4, .9), (25, 45), 2600), 4000), 5, -46, {"cathedral": .9})
    return s


# ---- the lighter places. places and folk are imported late: they need the music module.

@amb("The Kettle: stove, soup, a clock that is slightly wrong, washing-up, a chair. People are quiet.")
def amb_kettle(r):
    from folk import woodblock
    from places import cup, domino, ladle, soup, stove
    s = Stage(LEN)
    s.lay(bed(r, lambda r: lp(noise(r, -1.6), 340)), -38)
    s.lay(np.tile(stove(r, 0), 10)[:n_(LEN)] * 1.0, -33, .45, room=.4)
    s.lay(np.tile(soup(r, 0), 12)[:n_(LEN)], -40, .3, room=.4)
    s.lay(bed(r, lambda r: bp(noise(r, -1.0), 200, 1200)) * slow(r, .1, .5, 1)[:, None], -40)
    for k in range(80):                                               # tick, tock, and every ninth one a shade late
        x = woodblock(r, 1150 if k % 2 else 930, 1)
        s.add(x, k * .9 + (.05 if k % 9 == 8 else 0), db(-50 - loud(x)), -.6, room=.6, dry=.7)
    far(r, s, lambda r, k: cup(r, k % 6), 9, -38, {"room": .7}, sides=.7, cut=6000)
    far(r, s, lambda r, k: ladle(r, k % 4), 4, -39, {"room": .7}, sides=.4, cut=5000)
    far(r, s, lambda r, k: domino(r, k % 5), 4, -43, {"room": .8}, cut=5000)
    far(r, s, lambda r, k: semis(src(f"50-rpg-sound-effects/OGG_creak{1 + k % 3}"), -2), 5, -44, {"room": .7}, cut=3000)
    return s


@amb("Halden Heights: a big painted cavern pretending to be the seaside. Recorded waves on a tired tannoy, bunting, bulbs, boards easing, a rope that knocks.")
def amb_heights(r):
    from folk import old_speaker
    from places import bandstand_creak, gull, sea
    s = Stage(LEN)
    s.lay(bed(r, lambda r: lp(noise(r, -1.7), 300)), -36)
    s.lay(bed(r, lambda r: bp(noise(r, -1.1), 220, 1500)) * slow(r, .1, .4, 1)[:, None], -36, cave=.3)
    tape = np.tile(sea(r, 0)[:n_(24)] * _edge(n_(24), .4), 3)         # the "sea" is a 24 s tape, and you can hear the join
    cry = np.zeros(n_(24))
    for t, k in ((4.0, 1), (15.5, 4)):
        g = gull(r, k)[:n_(2.4)]
        cry[n_(t):n_(t) + len(g)] += g * .5
    x = tape + np.tile(cry, 3)[:len(tape)]
    s.lay(old_speaker(np.stack([x, np.roll(x, n_(.031))], 1), r, .002, 1.4, 350, 3300), -33, hall=.35, cave=.2)
    h = np.zeros(n_(LEN))
    t = np.arange(n_(LEN)) / SR
    for k, a in ((2, 1), (4, .5), (6, .35), (10, .15)):
        h += a * np.sin(TAU * 50 * k * t + k) * slow(r, .1, .6, 1)
    s.lay(np.stack([h, np.roll(h, 411)], 1), -46)
    flap = np.stack([seam(sum(np.pad(q := bp(white(.12, r), 250, 2600) * decay(.12, .06, .01) * r.uniform(.2, 1), (j := n_(u), max(0, n_(LEN + 1) - j - len(q))))[:n_(LEN + 1)] for u in np.sort(r.uniform(0, LEN + .8, 150))), LEN, 1) for _ in range(2)], 1)
    s.lay(flap * slow(r, .2, .05, 1)[:, None], -42, hall=.4)
    far(r, s, lambda r, k: bandstand_creak(r, k % 4), 9, -37, {"hall": .7}, cut=3000)
    far(r, s, lambda r, k: mix((clunk(r, 380, .12, .06), 1), (clunk(r, 380, .12, .06), .5, .4)), 6, -43, {"cave": .8}, cut=2500)
    far(r, s, drip, 7, -41, {"cave": .7})
    return s


@amb("The Arcade: a dozen cabinets asleep. Transformers, one looping its attract tune in the far corner, a relay, a penny settling.")
def amb_arcade(r):
    from places import arcade_wake, token
    s = Stage(LEN)
    s.lay(bed(r, lambda r: lp(noise(r, -1.6), 400)), -37)
    t = np.arange(n_(LEN)) / SR
    for f, p, l in ((100, -.7, -38), (150, .5, -42), (200, .1, -42), (300, -.3, -46), (400, .8, -47)):
        x = (np.sin(TAU * f * t) + .4 * np.sin(TAU * 2 * f * t + 1) + (.2 if f < 160 else .02) * np.sin(TAU * 5 * f * t)) * slow(r, .1, .5, 1)
        s.lay(x, l, p, room=.3)
    s.lay(np.tile(src("electric-buzz/buzz_0", trim=None), 400)[:n_(LEN)] * slow(r, .8, 0, 1) ** 4 * _edge(n_(LEN), .5), -47, .6, room=.4)
    for k in range(6):
        x = lp(arcade_wake(r, 2), 1500)
        s.add(x, 5 + 12 * k, db(-45 - loud(x)), -.8, hall=.7, dry=.4)
    far(r, s, lambda r, k: arcade_wake(r, k % 5), 4, -45, {"hall": .7}, cut=2000)
    far(r, s, lambda r, k: token(r, k % 4), 3, -45, {"hall": .7}, cut=3500)
    far(r, s, lambda r, k: clunk(r, 420, .08, .04), 11, -46, {"room": .8})
    return s


@amb("Topside at sunrise: sea all round, wind in long grass, larks, gulls over the water. No level-one storm left in it.")
def amb_topside(r):
    from places import grass_wind, gull, lark, sea
    s = Stage(LEN)
    n = n_(LEN)
    for p, off in ((-.7, 0), (.7, 13)):                                 # 72 s is not a multiple of her 27 s breath, so the join is crossfaded
        x = np.tile(sea(r, 0), 4)[n_(off):n_(off) + n_(LEN + 4)]
        s.lay(lp(seam(x, LEN, 3.5), 3500), -33, p, hall=.15)
    s.lay(bed(r, lambda r: bp(noise(r, -1.2), 160, 1000)) * slow(r, .13, .25, 1)[:, None] ** 1.3, -35)
    for p in (-.8, .8):
        g = np.tile(grass_wind(r, 0), 7)[:n_(LEN + 2.5)]
        s.lay(seam(g, LEN, 2), -37, p)
    far(r, s, lambda r, k: lark(r, k % 3), 6, -42, {"cave": .3}, sides=.8)
    far(r, s, lambda r, k: gull(r, k % 6), 11, -38, {"cave": .5, "hall": .2}, cut=4500)
    return s


@amb("The Garden: air that hums in tune, leaves of something like silk, small glass sounds, grazing wardens a long way off. Holds only D, A, E and G, so it sits under garden_calm.")
def amb_garden(r):
    from places import garden_mote, lantern_snail, ribbon_fish
    s = Stage(LEN)
    n = n_(LEN)
    t = np.arange(n) / SR
    s.lay(bed(r, lambda r: lp(noise(r, -1.7), 320)), -39)
    s.lay(bed(r, lambda r: bp(noise(r, -.9), 400, 3200)) * slow(r, .12, .2, 1)[:, None] ** 1.5, -39, hall=.3)
    for m, p, l in ((50, 0, -40), (57, -.5, -41), (62, .5, -42), (69, -.2, -44), (74, .7, -46), (76, -.7, -48)):
        f = round(440 * 2 ** ((m - 69) / 12) * LEN) / LEN
        f2 = round(f * 1.004 * LEN) / LEN
        x = (np.sin(TAU * f * t) + .6 * np.sin(TAU * f2 * t) + .15 * np.sin(TAU * 3 * f * t)) * slow(r, .09, -.3, 1).clip(0)
        s.lay(x, l, p, dry=.6, cathedral=.6)
    s.lay(np.stack([seam(bubbles(r, LEN + 1, 2, 300, 1000, 2), LEN, 1) for _ in range(2)], 1), -45, hall=.6)
    far(r, s, lambda r, k: garden_mote(r, k % 6), 26, -41, {"cathedral": .4})
    far(r, s, lambda r, k: lantern_snail(r, k % 4), 7, -42, {"hall": .4})
    far(r, s, lambda r, k: ribbon_fish(r, k % 5), 5, -42, {"cathedral": .5})
    s.lay(song(r, [(2.4, 24, .7), (3.0, 31, .8), (2.4, 28, 0)], .9, .05), -46, -.7, 20, dry=.2, cathedral=1)
    s.lay(song(r, [(2.0, 31, .6), (3.2, 26, .7), (2.0, 24, 0)], .9, .05), -47, .7, 55, dry=.2, cathedral=1)
    return s


if __name__ == "__main__":
    for name, (fn, note) in AMB.items():
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue
        x = fn(seed(name)).mix()
        x = spectrum_eq(x, [(18, -40), (28, -12), (45, -3), (90, 0), (3000, 0), (12000, -2), (20000, -8)])
        save_stereo("sfx", name + "_1", x, -30, -6, True, 3.2)
        note_book(name, "sfx", True, note)
