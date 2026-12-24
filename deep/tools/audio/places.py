"""The Kettle, Halden Heights, Topside and the Garden: cups, creaks, bells, gulls, and things that sing when touched."""
import numpy as np

from bright import PHRASES, voice_of_her
from creatures import bubbles, song, wet
from dsp import *
from folk import box, brass, cymbal, old_speaker, pipe, pluck, side_drum, tickle, woodblock
from folk import bars as struck
from instruments import bowed, breath_pad, glass, hz
from steps import FALL, SAND, boot
from weapons import METAL, WS, breath_noise, clunk, crackle, tick

ONE, TWO, RPG = "100-cc0-sfx/", "100-cc0-sfx-2/sfx100v2_", "50-rpg-sound-effects/OGG_"
SLIME = "40-cc0-water-splash-slime-sfx/"
SQUEAK = [METAL + "wood_squeak_01", METAL + "wood_squeak_02", RPG + "creak1", RPG + "creak2", RPG + "creak3"]


def creak(r, k, s=0.0, sec=None):
    x = src(SQUEAK[k % 5], trim=-34)
    x = bend(x, np.array([1, r.uniform(.8, 1.15), r.uniform(.85, 1.1)]) * 2 ** (s / 12))
    return norm(x[:n_(sec)] if sec else x)


def tone_bell(r, f, sec, vel=1.0, hum_=.35, hard=1.0):
    """A cast bell: hum, prime, tierce, quint, nominal and the clapper."""
    p = f * np.array([.5, 1, 1.19, 1.5, 2, 2.51, 2.66, 3.01, 4.1, 5.43, 6.8])
    a = np.array([hum_, .7, .55, .3, 1, .4, .3, .35, .3, .2, .12]) * np.r_[np.ones(5), np.full(6, hard)]
    x = modes(sec, p, sec * 1.3 * (f / p) ** .8, a, r, .002)
    c = norm(bp(white(.012, r), 1500, 7000) * decay(.012, .006))
    x = norm(x)
    x[:len(c)] += c * .12 * hard
    return fade(x, .0003, sec * .3) * vel


# ---------------------------------------------------------------- the Kettle

@sfx("cup", 6, dist=14, vol=-10, note="Mug put down, lifted, stirred, chinked. Tea.")
def cup(r, i):
    a = semis(src(ONE + f"dishes_0{1 + i % 4}"), r.uniform(-4, -1))
    ring_ = norm(modes(.35, [f := r.uniform(1300, 1900), f * 1.62, f * 2.7], [.16, .10, .05], [1, .5, .3], r, .01))
    x = mix((a, .7), (ring_, .22, .004), (thump(r, 240, 150, .08, .05, .012), .4))
    if i >= 4:                                                     # a spoon, going round
        x = mix(*[(norm(modes(.12, [f * r.uniform(.98, 1.02), f * 2.7], [.06, .03], [1, .4])), r.uniform(.4, .9), .17 * k + r.uniform(0, .03)) for k in range(5)], (a, .5, 1.0))
    return verb(x, "room", .10)


@sfx("cup_drink", 3, dist=10, vol=-9, note="A slurp, a swallow, a contented breath. For Olwen's meals.")
def cup_drink(r, i):
    n = n_(.45)
    slurp = bp(r.normal(0, .3, n), 900, 5000) * (.5 + .5 * drift(n, 45, r)) * curve([(0, .1), (.8, 1), (1, 0)], n)
    x = mix((norm(slurp), .7), (norm(bubbles(r, .35, 16, 500, 1500, 1.5)), .4, .08), (thump(r, 260, 120, .09, .07, .02), .7, .62), (breath_noise(r, .8, [(0, 0), (.15, 1), (1, 0)]), .35, .95))
    return verb(x, "room", .08)


@sfx("stove", 1, loop=True, dist=12, vol=-10, note="8 s loop: coal fire behind an iron door, with the kettle just off the boil on top.")
def stove(r, i):
    fire = src("fireplace-sound-loop/fire", 3, 13, None)
    boil = np.tile(src("30-cc0-sfx-loops/water_boiling", trim=None), 4)[:n_(9.5)]
    x = norm(lp(fire, 1600)) * .7
    n = len(x)
    y = mix((x, 1), (norm(hp(np.resize(boil, n), 500)) * (.5 + .5 * drift(n, .8, r, 0, 1)), .35), (norm(hp(fire, 2500)), .3), (norm(ring(r.normal(0, .02, n) + (r.random(n) < 1.2 / SR) * 1.0, [430, 1020, 1710], [.12, .08, .05], [1, .6, .3])), .12), sec=n / SR)
    return seam(y, 8.0, 1.5)


@sfx("kettle_whistle", 2, dist=35, vol=-8, note="Comes to the boil, whistles, is taken off the heat and dies away. 4.5 s.")
def kettle_whistle(r, i):
    n = n_(4.5)
    p = curve([(0, 0), (.45, .7), (.6, 1), (.8, 1), (1, .1)], n)
    f = (2300 + 200 * i) * 2 ** ((p - 1) * .8) * (1 + .006 * np.sin(TAU * 26 * np.arange(n) / SR) * p + .006 * drift(n, 12, r))
    air = r.normal(0, .3, n)
    tone = np.sin(TAU * np.cumsum(f) / SR) + .30 * np.sin(TAU * np.cumsum(f * 1.335) / SR)
    x = norm(sweep(air, np.clip(f, 200, 9000), 9, "band")) * .8 * p + tone * p ** 4 * .55 + norm(hp(air, 1500)) * .22 * p
    return verb(mix((x * curve([(0, 0), (.1, .4), (.8, 1), (1, 0)], n), 1), (norm(bubbles(r, 2.2, 22, 180, 600, 1.3)), .07)), "room", .15)


@sfx("ladle", 4, dist=14, vol=-9, note="Ladle in a deep pot: a scrape round the bottom and a tap on the rim.")
def ladle(r, i):
    n = n_(.7)
    go = norm(bp(r.normal(0, .3, n), 500, 2600) * curve([(0, 0), (.3, 1), (.7, .6), (1, 0)], n))
    pot = semis(src(ONE + f"pot_0{1 + i % 2}"), -5 + i)
    x = mix((norm(ring(go, [310, 720, 1240], [.05, .04, .03], [1, .7, .4])), .6), (semis(src(SLIME + f"bubble_0{1 + i % 3}"), -6), .4, .15), (pot, .8, .85), (pot, .5, 1.02 + .02 * i))
    return verb(x, "room", .12)


@sfx("soup", 1, loop=True, dist=10, vol=-12, note="6 s loop: thick soup, slow bubbles.")
def soup(r, i):
    return seam(mix((norm(bubbles(r, 7.2, 5, 110, 380, 1.4)), 1), (norm(bubbles(r, 7.2, 12, 260, 800, 2)), .3), (norm(lp(colour(7.2, r, -1), 700)), .06), sec=7.2), 6.0, 1.0)


@sfx("dart_throw", 3, dist=8, vol=-14, note="A flick of air.")
def dart_throw(r, i):
    return whoosh(r, .20, (900, 3800, 1700), .35, 1.8, .5)


@sfx("dart_hit", 4, dist=18, vol=-6, note="Into cork, with a small buzz of the shaft.")
def dart_hit(r, i):
    n = n_(.16)
    buzz = np.sin(TAU * np.cumsum(np.linspace(95, 70, n) * (1 + .02 * i)) / SR) ** 5 * decay(.16, .12)
    return verb(mix((thump(r, 330, 170, .08, .05, .008, .4), 1), (semis(src(METAL + f"wood_hit_0{1 + i}"), 3), .55), (buzz, .18, .01), (tick(r, 2600, .02, .008), .3)), "room", .1)


@sfx("dart_miss", 2, dist=18, vol=-6, note="Hits the wire, or the wall, and falls on the floor.")
def dart_miss(r, i):
    fall = [(norm(modes(.1, [f := r.uniform(2600, 3600), f * 1.7], [.05, .03], [1, .5], r, .01)), .5 * .7 ** k, .42 + t) for k, t in enumerate((0, .11, .18, .22))]
    return verb(mix((tickle(r, 3200), .9), (norm(modes(.3, [1900 + 200 * i, 3100, 5200], [.2, .14, .08], [1, .6, .4], r, .01)), .5), *fall), "room", .1)


@sfx("domino", 5, dist=12, vol=-9, note="Set down on a table; the last two are a shuffle.")
def domino(r, i):
    one = lambda: mix((woodblock(r, r.uniform(1350, 1900), 1), .8), (thump(r, 300, 200, .04, .03, .006), .5), (tickle(r, 3000), .25))
    if i < 3:
        return verb(mix((one(), 1), (one(), .35, .035 + .01 * i)), "room", .1)
    return verb(scatter(r, [one() for _ in range(6)], 1.0, 22, (.02, .95), (-2, 3), .6, 1), "room", .1)


@sfx("desk_bell", 2, dist=30, vol=-9, note="Mr Lamb's counter bell. One prim ting.")
def desk_bell(r, i):
    f = 2350 + 25 * i
    x = norm(modes(2.2, [f, f * 1.004, f * 2.72, f * 4.9], [1.9, 1.7, .7, .3], [1, .6, .3, .12]))
    return verb(mix((x, .8), (clunk(r, 700, .06, .03, .5), .35)), "room", .12)


@sfx("radio_hiss", 1, loop=True, dist=12, vol=-14, note="9 s loop: Mr Dobbs's set. Static, a drifting carrier, somebody's dots and dashes under the noise.")
def radio_hiss(r, i):
    n = n_(10.5)
    x = bp(r.normal(0, .3, n), 350, 3000) * (1 + .5 * drift(n, 1.5, r) + .3 * drift(n, 14, r))
    f = 900 + 500 * drift(n, .35, r)
    car = np.sin(TAU * np.cumsum(f) / SR) * np.clip(drift(n, .5, r, -.6, 1), 0, 1)
    key_ = np.zeros(n)
    at = 2.0
    for d in "-.. --- -... -... ...":                              # DOBBS
        w = {".": .07, "-": .2, " ": .14}[d]
        if d != " ":
            key_[n_(at):n_(at + w)] = 1
        at += w + .07
    morse = np.sin(TAU * 720 * np.arange(n) / SR) * lp(key_, 60)
    y = norm(x) + .10 * car + .16 * morse + .25 * norm(crackle(r, 10.5, 9, 900, 6000, 4))[:n]
    return seam(eq(bp(y, 300, 3400), 1400, 5, 1), 9.0, 1.2)


@sfx("cat_flap", 2, dist=15, vol=-9, note="Tully's door: up, through, and three swings.")
def cat_flap(r, i):
    slap = lambda v: mix((semis(src(METAL + "metal_sheet_02"), 5)[:n_(.12)], .4 * v), (woodblock(r, 520, 1), .5 * v), (thump(r, 220, 130, .07, .05, .01), .5 * v))
    return verb(mix((creak(r, i, 7, .25), .5), (slap(1), 1, .34), (slap(1), .5, .55), (slap(1), .28, .70), (slap(1), .13, .81)), "room", .12)


@sfx("jukebox_button", 3, dist=12, vol=-6, note="A fat button, a coin's worth of relays, and the arm coming over.")
def jukebox_button(r, i):
    return verb(mix((clunk(r, 330, .1, .05, .5), .9), (tick(r, 1900, .03, .015), .5, .06), (src(ONE + f"switch_0{1 + i % 2}"), .5, .30), (norm(bp(white(.5, r), 120, 700) * env(.5, (0, 0), (.1, 1), (.4, 1), (.5, 0))), .12, .35), (clunk(r, 240, .1, .06), .5, .86), (norm(crackle(r, .7, 40, 900, 7000, 4)), .10, .9)), "room", .1)


@sfx("pipe_scratch", 3, dist=30, vol=-6, note="Something with too many feet runs along a pipe overhead and stops. The first visit, once. 3 s.")
def pipe_scratch(r, i):
    n = n_(3.0)
    x = np.zeros(n)
    at = .1
    while at < 2.2:
        if not 1.1 < at < 1.45:
            k = n_(at)
            c = bp(white(.03, r), 1400, 6500) * decay(.03, r.uniform(.008, .02)) * r.uniform(.3, 1)
            x[k:k + len(c)] += c
        at += r.uniform(.022, .065)
    pipe_ = ring(x, [142, 287, 455, 742, 1180, 1930], [.35, .3, .24, .16, .1, .07], [1, .9, .8, .7, .5, .4])
    return verb(mix((norm(pipe_), .9), (norm(x), .3)), "tunnel", .2)


# ---------------------------------------------------------------- Halden Heights

@sfx("turnstile", 3, dist=20, vol=-6, note="Ratchet round, bar home.")
def turnstile(r, i):
    clicks = [(clunk(r, r.uniform(700, 900), .06, .03, .8), .5 + .07 * k, .055 * k + .002 * k * k) for k in range(6)]
    return verb(mix(*clicks, (clunk(r, 210, .3, .16, .4), 1, .46), (src(METAL + "metal_hit_02"), .3, .47)), "metal", .06)


@sfx("token", 4, dist=18, vol=-4, note="A big brass token: dropped in the slot, rolling down, landing in the box.")
def token(r, i):
    ting = lambda v: norm(modes(.8, [f := r.uniform(2500, 2900), f * 1.51, f * 2.33, f * 3.2], [.6, .4, .25, .15], [1, .7, .5, .3], r, .01)) * v
    roll = scatter(r, [ting(1)[:n_(.05)]], .45, 12, (0, 1), (-1, 1), 1, .8)
    return verb(mix((ting(.8), .8), (roll, .4, .12), (clunk(r, 260, .15, .08), .7, .62), (semis(src("80-cc0-rpg-sfx/item_coins_0" + str(1 + i)), -3), .5, .62)), "room", .1)


@sfx("arcade_wake", 5, dist=22, vol=-9, note="A cabinet lights up as you pass: relay, tube, and four bright bars. Five little tunes, all in D.")
def arcade_wake(r, i):
    notes = [(74, 78, 81, 86), (86, 81, 83, 78), (74, 81, 78, 81), (69, 74, 76, 78), (81, 86, 85, 86)][i]
    tune = [(struck(r, m + 12, .8, .7, "bells"), .55, .22 + .11 * k) for k, m in enumerate(notes)]
    n = n_(1.4)
    tube = np.sign(np.sin(TAU * 100 * np.arange(n) / SR)) * curve([(0, 0), (.1, 1), (.16, .1), (.22, 1), (1, .0)], n)
    x = mix((src(ONE + "switch_01"), .7), (norm(bp(tube, 300, 5000)), .10, .02), *tune)
    y = bp(x, 180, 6500)
    return verb(sat(norm(y), 1.5), "room", .14)


@sfx("tin_duck", 5, dist=30, vol=-5, note="Shooting gallery: rivet into painted tin, and over it goes.")
def tin_duck(r, i):
    f = r.uniform(820, 1080)
    x = norm(modes(.7, f * np.array([1, 1.47, 2.09, 2.9, 3.8, 5.1]), [.45, .35, .28, .2, .12, .08], [1, .8, .7, .5, .4, .3], r, .01))
    return verb(mix((x, .8), (tickle(r, 3000), .5), (clunk(r, 300, .1, .05), .6, .16), (creak(r, 0, 9, .12), .25, .07)), "room", .14)


@sfx("golf_putt", 4, dist=18, vol=-6, note="Spanner meets golf ball.")
def golf_putt(r, i):
    f = 1500 + 120 * i
    return verb(mix((norm(modes(.12, [f, f * 2.2, f * 3.7], [.03, .02, .012], [1, .6, .3], r, .01)), .8), (norm(modes(.3, [2300, 3900, 5400], [.2, .14, .08], [1, .5, .3], r, .02)), .22), (thump(r, 420, 260, .04, .03, .006), .5)), "room", .06)


@sfx("golf_hole", 3, dist=22, vol=-4, note="Round the rim and into the cup; rattles; a little flag of applause from a tin speaker.")
def golf_hole(r, i):
    knock = lambda v: (thump(r, 520, 380, .06, .05, .008), v)
    rim = norm(bp(r.normal(0, .3, n_(.5)), 500, 1800) * (.5 + .5 * np.sin(TAU * np.cumsum(np.linspace(7, 15, n_(.5))) / SR)))
    n = n_(1.5)
    hands = np.zeros(n)
    for t in r.uniform(0, 1.2, 46):
        c = bp(white(.02, r), 800, 3500) * decay(.02, .01) * r.uniform(.3, 1)
        hands[n_(t):n_(t) + len(c)] += c[: n - n_(t)]
    hands = bp(norm(hands * curve([(0, .2), (.2, 1), (1, 0)], n)), 500, 3000)
    return verb(mix((rim, .25), (knock(1)[0], .9, .5), (knock(1)[0], .6, .62), (knock(1)[0], .4, .70), (knock(1)[0], .25, .755), (norm(hands), .28, .85)), "room", .12)


@sfx("windmill", 1, loop=True, dist=20, vol=-8, note="6 s loop: four canvas sails and a wooden axle that wants oil.")
def windmill(r, i):
    n = n_(7.2)
    x = np.zeros(n)
    for k in range(5):
        for (y, g, d) in ((whoosh(r, .8, (150, 500, 160), .5, 1.2, .2), .28, 0), (creak(r, k % 2, -4, .9), .8, .35), (clunk(r, 160, .15, .07, .2), .4, 1.2)):
            j = n_(k * 1.5 + d + .05)
            m = min(len(y), n - j)
            if m > 0:
                x[j:j + m] += y[:m] * g
    return seam(x, 6.0, 1.0)


@sfx("swan_boat", 4, dist=25, vol=-7, note="Fibreglass swan on a chain: a creak, a slap of water, a hollow knock.")
def swan_boat(r, i):
    return verb(mix((creak(r, i, -6), .5), (semis(src(f"water-waves/wave_0{1 + i % 4}_cc0-11505__transitking__wavesound", 0, 1.6), -2), .7, .15), (norm(ring(white(.03, r), [140, 235, 390], [.25, .2, .12], [1, .8, .5])), .6, .5), (semis(src(f"80-cc0-rpg-sfx/chain_0{1 + i % 3}"), -6), .25, .3)), "tunnel", .12)


@sfx("big_wheel", 1, loop=True, dist=70, vol=-4, note="9 s loop: the wheel turning: motor, a click for each spoke, long iron complaints. In time with the thump.")
def big_wheel(r, i):
    n = n_(10.5)
    t = np.arange(n) / SR
    m = norm(np.tile(src(TWO + "loop_machine_04", trim=None), 6)[:n])
    x = .45 * lp(m, 900) + .10 * np.sin(TAU * 98 * t) + .06 * np.sin(TAU * 196 * t)
    for k in range(14):
        y = clunk(r, 330 + 20 * (k % 3), .2, .1, .5)
        j = n_(.1 + k * .75)
        m2 = min(len(y), n - j)
        x[j:j + m2] += .5 * y[:m2]
    for k, at in enumerate((.6, 3.4, 5.8, 8.1)):
        y = lp(creak(r, k, -9 - k), 2500)
        j = n_(at)
        m2 = min(len(y), n - j)
        x[j:j + m2] += .4 * y[:m2]
    return seam(x, 9.0, 1.2)


@sfx("striker", 3, dist=25, vol=-3, note="Test your strength: the mallet, and the puck running up its wire. Ring striker_bell at 0.55 s if it gets there.")
def striker(r, i):
    n = n_(.5)
    zip_ = bp(r.normal(0, .3, n), 900, 4000) * np.linspace(1, .4, n) * (.6 + .4 * np.sign(np.sin(TAU * np.cumsum(np.linspace(75, 45, n)) / SR)))
    return verb(mix((thump(r, 150, 62, .3, .2, .02, .5), 1), (semis(src(METAL + "wood_slam_0" + str(1 + i)), -3), .7), (norm(zip_), .22, .05)), "hall", .08)


@sfx("striker_bell", 2, dist=80, vol=-4, note="DING. The best sound in the Heights.")
def striker_bell(r, i):
    return verb(tone_bell(r, 1180 + 12 * i, 3.0, 1, .1, 1.3), "hall", .15)


@sfx("ship_bell", 2, dist=70, vol=-5, note="The brass bell on the front, or anything else that asks to be rung.")
def ship_bell(r, i):
    return verb(mix((tone_bell(r, 620, 3.6, 1), 1), (tone_bell(r, 620, 3.6, 1), .6, .34) if i else (tone_bell(r, 620, 1, 1), 0)), "hall", .12)


@sfx("telescope", 2, dist=12, vol=-7, note="Coin drops, the shutter opens; two minutes of ticking not included.")
def telescope(r, i):
    return verb(mix((token(r, i)[:n_(.9)], .6), (clunk(r, 520, .1, .05), .9, .95), (norm(sum(np.pad(tick(r, 2400, .02, .01), (n_(.09 * k), n_(.8 - .09 * k))) for k in range(6))), .25, 1.05)), "room", .06)


@sfx("deckchair", 4, dist=16, vol=-8, note="Canvas and beech: a creak, sometimes a clack. Funny until one of them stands up.")
def deckchair(r, i):
    return verb(mix((creak(r, i, 1), .7), (src(RPG + f"cloth{1 + i}"), .35, .05), *([(woodblock(r, 640, 1), .5, .5)] if i % 2 else [])), "room", .08)


@sfx("bandstand_creak", 4, dist=30, vol=-7, note="Old painted boards and wrought iron easing. Loosely musical: each is a slow fall onto D or A.")
def bandstand_creak(r, i):
    b = bowed(np.full(n_(1.6), 1.0) * float(hz([50, 57, 45, 62][i])) * 2 ** (curve([(0, 3), (.7, .3), (1, 0)], n_(1.6)) / 12), r, .9, .05, .1, .5, .9)
    return verb(mix((creak(r, i + 1, -5), .8), (norm(hp(b, 90)) * curve([(0, 0), (.4, 1), (1, 0)], n_(1.6)), .3), (semis(src(METAL + f"metal_sheet_0{1 + i}"), -4), .10, .9)), "hall", .14)


@sfx("cable_car", 1, loop=True, dist=60, vol=-5, note="6 s loop: wheels on the cable, cabin swinging, tower rollers.")
def cable_car(r, i):
    n = n_(7.2)
    x = .5 * norm(bp(np.tile(src(TWO + "loop_machine_02", trim=None), 8)[:n], 90, 1500)) + .25 * norm(bp(r.normal(0, .3, n), 300, 2200) * (.7 + .3 * drift(n, 2, r)))
    for k in range(5):
        for y, g, d in ((creak(r, k, -7), .35, .2), (clunk(r, 230, .2, .1), .5, 1.0), (clunk(r, 250, .2, .1), .35, 1.09)):
            j = n_(k * 1.5 + d)
            m = min(len(y), n - j)
            if m > 0:
                x[j:j + m] += g * y[:m]
    return seam(x, 6.0, 1.0)


def tannoy(x, r, room="hall", wet=.25):
    y = old_speaker(np.stack([x, x], 1), r, .002, 1.8, 330, 3400)[:, 0]
    return verb(norm(y), room, wet)


@sfx("tannoy", 3, push=3, dist=120, vol=-4, note="Bing, bong, bing: the holiday camp has something to tell you. The third is flat and slow.")
def tannoy_(r, i):
    notes = [(78, 74, 69), (69, 74, 78), (78, 74, 69)][i]
    x = mix(*[(struck(r, m - 12 - (i == 2) * (.5 + .4 * k), 1.8, .7, "bells"), .8, k * (.42 if i < 2 else .7)) for k, m in enumerate(notes)], (tickle(r, 1200), .2))
    x = np.r_[np.zeros(n_(.12)), x]
    return tannoy(x + .012 * np.sign(np.sin(TAU * 50 * np.arange(len(x)) / SR)), r)


JINGLE = [(74, .5), (74, .5), (78, .5), (81, .5), (83, 1), (81, 1), (78, .5), (79, .5), (81, .5), (78, .5), (74, 2)]


def jingle(r, droop):
    """Happy Haldie's tune on glockenspiel, cornet and tuba. droop: how many semitones the tape loses along the way, and how much time."""
    beat = .375
    n = n_(4.2)
    x = np.zeros(n)

    def put(y, at, g):
        j = n_(at)
        m = min(len(y), n - j)
        x[j:j + m] += y[:m] * g
    q = 0
    for m, d in JINGLE:
        put(struck(r, m + 12, 1.2, .7, "bells"), q * beat, .5)
        put(brass(r, m, d * beat * .85, .6, "cornet"), q * beat, .55)
        q += d
    for k in range(8):
        put(brass(r, 38 if k % 2 == 0 else 45, .22, .7, "tuba"), k * beat, .55)
        put(side_drum(r, 1), (k + .5) * beat, .16)
    put(cymbal(r, 1, .8), 6 * beat, .2)
    return bend(x, 2 ** (np.array(droop) / 12))


@sfx("haldie_jingle", 1, push=3, dist=150, vol=-3, note="Happy Haldie's own tune, 3 s, brass and bells through the float's speaker.")
def haldie_jingle(r, i):
    return tannoy(jingle(r, [0, 0]), r, "hall", .14)


@sfx("haldie_jingle_slow", 2, push=3, dist=150, vol=-3, note="The same, running down: 1 sags, 2 sags and nearly stops. For the parade.")
def haldie_jingle_slow(r, i):
    return tannoy(jingle(r, [[-3, -4, -5, -4, -7], [-5, -6, -9, -8, -17]][i]), r, "hall", .16)


@sfx("haldie_roll", 1, loop=True, dist=90, vol=-4, note="4.5 s loop: the float under way. Milk-float motor, six small wheels, a crank and a squeak that keeps time.")
def haldie_roll(r, i):
    n = n_(5.6)
    x = .5 * norm(lp(np.tile(src(TWO + "loop_machine_01", trim=None), 8)[:n], 900, 4)) + .3 * norm(bp(r.normal(0, .3, n), 90, 600) * (.6 + .4 * drift(n, 9, r)))
    for k in range(7):
        for y, g, d in ((creak(r, 0, 5, .3), .35, .1), (clunk(r, 140, .2, .12), .55, .5), (tone_bell(r, 1900, .3, 1), .05, .52)):
            j = n_(k * .75 + d)
            m = min(len(y), n - j)
            if m > 0:
                x[j:j + m] += g * y[:m]
    return seam(sat(norm(x), 1.6), 4.5, .8)


@sfx("haldie_hatch", 3, dist=60, vol=-3, note="A hatch in the float bangs open with a spring and a party blower.")
def haldie_hatch(r, i):
    n = n_(.7)
    f = curve([(0, 300), (.2, 520), (.8, 540), (1, 330)], n) * (1 + .03 * drift(n, 14, r))
    blow = bp(np.sign(np.sin(TAU * np.cumsum(f) / SR)) * (1 + .5 * r.normal(0, .3, n)), 400, 4200) * curve([(0, 0), (.08, 1), (.8, .8), (1, 0)], n)
    return verb(mix((clunk(r, 200, .3, .2, .7), 1), (src(METAL + "metal_spring_0" + str(1 + i % 2)), .5, .03), (norm(blow), .35, .12), (src(METAL + "metal_hit_0" + str(1 + i)), .4)), "hall", .1)


@sfx("haldie_drill", 1, loop=True, dist=80, vol=-2, note="3 s loop: the four-metre nose spinning up. A drill, but painted.")
def haldie_drill(r, i):
    n = n_(4.0)
    a = norm(shift(src(WS + "drill_long", .8, 4.8, None), -10))[:n]
    a = np.pad(a, (0, n - len(a)), "wrap")
    f = 98 * (1 + .02 * drift(n, 3, r))
    y = bp(np.tanh(3 * np.sin(TAU * np.cumsum(f) / SR)), 90, 2400) * (.75 + .25 * np.sin(TAU * 12 * np.arange(n) / SR))
    return sat(seam(norm(a) * .7 + .5 * norm(y) + .2 * norm(bp(r.normal(0, .3, n), 800, 6000)), 3.0, .8), 1.7)


@sfx("haldie_hurt", 3, push=3, dist=70, vol=-3, note="Dented fibreglass, a spring, and the voice box saying ho in the wrong gear.")
def haldie_hurt(r, i):
    n = n_(.5)
    ho = formants(glottis(curve([(0, 190), (.3, 150 - 20 * i), (1, 80)], n), r, .1, .1, .2, .5), (480, 860, 2300), (90, 110, 200), (1, .7, .25)) * curve([(0, 0), (.1, 1), (.7, .8), (1, 0)], n)
    return verb(mix((norm(ring(white(.04, r), [150, 260, 410, 700], [.3, .22, .16, .1], [1, .8, .6, .4])), .9), (src(ONE + f"spring_0{1 + i}"), .5, .04), (bp(sat(norm(ho), 3), 300, 3200), .6, .08)), "hall", .1)


@sfx("haldie_death", 1, push=2, dist=200, vol=-1, note="8 s: the jingle collapses, springs, a fall of fairground, the bow tie spins, one last ting.")
def haldie_death(r, i):
    fall = mix((src(METAL + "metal_slam_01"), .8), (semis(src(METAL + "metal_falling_01"), -4), .7, .1), (semis(src(METAL + "metal_falling_02"), -2), .5, .5), (src(METAL + "wood_falling_03"), .5, .25), (thump(r, 90, 34, .9, .7, .05), .9), (cymbal(r, 1, 2.2), .3, .2))
    n = n_(1.6)
    spin = norm(sum(np.pad(tickle(r, 1400), (j, n - j - n_(.02)))[:n] for j in (np.cumsum(np.linspace(.03, .16, 15)) * SR).astype(int) if j < n - n_(.03)))
    x = mix((tannoy(jingle(r, [0, -2, -6, -13, -26]), r, "hall", .1)[:n_(5)], .6), *[(src(ONE + f"spring_0{k}"), .35, 1.4 + .4 * k) for k in (2, 5, 8)], (fall, 1, 3.6), (spin, .4, 5.2), (tone_bell(r, 1180, 1.8, 1, .1), .3, 6.9))
    return verb(x, "hall", .14)


# ---------------------------------------------------------------- Topside

@sfx("sea", 1, loop=True, dist=150, vol=-6, note="27 s loop, one of her breaths: four waves break, run up and hiss back. Several round the shore, started at different places, make a coast.")
def sea(r, i):
    n = n_(30)
    x = .10 * norm(lp(r.normal(0, .3, n), 420))
    for k, at in enumerate((.3, 7.0, 13.6, 20.8, 27.3)):
        sec = 7.5
        m = n_(sec)
        t = np.arange(m) / SR
        body = lp(r.normal(0, .3, m), 700) * np.interp(t, [0, 1.8, 2.2, 3.6, 7.5], [0, .3, 1, .35, 0])
        foam = bp(r.normal(0, .3, m), 900, 6500) * np.interp(t, [0, 1.9, 2.4, 4.8, 7.5], [0, .1, 1, .5, 0]) * (1 + .4 * drift(m, 20, r))
        rec = semis(src(f"beach-ocean-waves/wave_0{1 + k % 4}_cc0-18363__jasinski__alkaibeach"), -3)
        y = mix((norm(body), .9), (norm(foam), .30), (norm(rec), .55, 1.5), (norm(bubbles(r, 2.5, 60, 900, 3500, 2)), .06, 3.6), sec=sec)
        j = n_(at)
        q = min(m, n - j)
        x[j:j + q] += y[:q] * [1, .75, .9, .7, 1][k]
    return seam(x, 27.0, 2.2)


def gull_cry(r, f, sec, top=1.3):
    """One 'kyow': breaks up, holds, falls, with a rasp in it."""
    n = n_(sec)
    p = f * curve([(0, .72), (.12, top), (.4, 1.12), (.7, 1), (1, .62)], n) * 2 ** (.25 * drift(n, 30, r) / 12)
    ph = np.cumsum(p) / SR
    x = sum(a * np.sin(TAU * k * ph) for k, a in ((1, .7), (2, 1), (3, .8), (4, .45), (5, .3), (6, .15)))
    rasp = 1 + .45 * np.sin(TAU * np.cumsum(p / 6 * (1 + .1 * drift(n, 20, r))) / SR) * curve([(0, 1), (.3, .2), (1, .9)], n)
    y = x * rasp + .35 * bp(r.normal(0, .5, n), 1500, 5000)
    return norm(eq(bp(y, 700, 6500), 2100, 5, 1.2)) * curve([(0, 0), (.07, 1), (.6, .75), (1, 0)], n)


@sfx("gull", 6, dist=140, vol=-7, note="Herring gulls: one call, two calls, the long laugh, a mew.")
def gull(r, i):
    f = [820, 760, 880, 700, 930, 800][i]
    if i in (0, 3):
        x = gull_cry(r, f, .62)
    elif i in (1, 4):
        x = mix((gull_cry(r, f, .5), .8), (gull_cry(r, f * 1.05, .6), 1, .62))
    elif i == 2:
        x = mix((gull_cry(r, f * .85, .7), .7), *[(gull_cry(r, f * (1.12 - .012 * k), .26 - .006 * k, 1.2), 1 - .05 * k, .85 + .27 * k) for k in range(8)])
    else:
        x = gull_cry(r, f * .8, 1.0, 1.1) * .8
    return verb(x, "cave", .05)


@sfx("puffin", 3, dist=20, vol=-6, note="A door in a very small haunted house. Low, rising, disappointed.")
def puffin(r, i):
    n = n_(1.2 + .2 * i)
    g = glottis(curve([(0, 120), (.3, 165 + 12 * i), (.65, 150), (1, 92)], n), r, .15, .15, .2, .5)
    x = formants(g, (430, 900, 1900), (90, 130, 260), (1, .7, .25)) * (.65 + .35 * np.sin(TAU * 17 * np.arange(n) / SR)) * curve([(0, 0), (.12, 1), (.7, .8), (1, 0)], n)
    return norm(hp(x, 110))


@sfx("lark", 3, dist=120, vol=-12, note="8 s of skylark, climbing. Overlap at random over the meadow.")
def lark(r, i):
    n = n_(8.0)
    x = np.zeros(n + SR)
    at = 0.0
    while at < 7.6:
        f0, f1, d = r.uniform(2700, 5200), r.uniform(.8, 1.25), r.uniform(.03, .10)
        g = r.uniform(.3, 1)
        for _ in range(r.integers(1, 6)):
            m = n_(d)
            t = np.arange(m) / m
            f = f0 * (1 + (f1 - 1) * t) * (1 + .03 * np.sin(TAU * r.uniform(1, 3) * t))
            j = n_(at)
            x[j:j + m] += (np.sin(TAU * np.cumsum(f) / SR) + .08 * np.sin(2 * TAU * np.cumsum(f) / SR)) * np.sin(np.pi * t) ** .8 * g
            at += d * 1.2
        at += r.uniform(0, .07)
    x = x[:n] * curve([(0, 0), (.15, .6), (.7, 1), (1, 0)], n)
    return lp(verb(x, "cave", .10), 8500)


@sfx("grass_wind", 1, loop=True, dist=25, vol=-12, note="12 s loop: wind going through long grass in passes. Dry, no whistle.")
def grass_wind(r, i):
    n = n_(14)
    g = drift(n, .35, r, .12, 1) ** 1.6
    blades = bp(r.normal(0, .3, n), 2200, 9000) * (1 + .7 * drift(n, 26, r)) * g ** 1.3
    body = bp(colour(14, r, -.8)[:n], 350, 2000) * g
    return seam(norm(blades) * .55 + norm(body) * .6 + .20 * norm(crackle(r, 14, 90, 2500, 9000, 3, .0012, .4))[:n] * g, 12.0, 1.8)


@sfx("campfire", 1, loop=True, dist=18, vol=-8, note="12 s loop: driftwood, pops and a soft roar.")
def campfire(r, i):
    a = src("fireplace-sound-loop/fire", 14, 28, None)
    n = len(a)
    pops = norm(crackle(r, n / SR, 3, 700, 6000, 3, .003, .8))[:n]
    return seam(norm(a) * .8 + .35 * np.pad(pops, (0, n - len(pops))) + .18 * norm(lp(r.normal(0, .3, n), 300)), 12.0, 1.5)


@sfx("frying", 1, loop=True, dist=10, vol=-12, note="6 s loop: breakfast. Something good in a pan.")
def frying(r, i):
    n = n_(7.2)
    x = bp(r.normal(0, .3, n), 2200, 11000) * (.7 + .3 * drift(n, 9, r)) + .9 * crackle(r, 7.2, 260, 1800, 9000, 3, .0012, .5)[:n] * .5
    y = norm(x) + .18 * norm(bubbles(r, 7.2, 30, 500, 1600, 2))[:n]
    return seam(ring(y, [900, 1700], [.01, .008], [.2, .1]) * .4 + y, 6.0, 1.0)


@sfx("lens_turn", 3, dist=40, vol=-4, note="The lighthouse: geared brass and a ton of glass swinging round. 2 s.")
def lens_turn(r, i):
    n = n_(1.7)
    hum_ = norm(lp(r.normal(0, .3, n), 260)) * curve([(0, 0), (.2, 1), (.8, .9), (1, 0)], n)
    teeth = [(clunk(r, r.uniform(480, 540), .07, .035, .7), .35, .08 + .085 * k + .003 * (k - 9) ** 2 / 10) for k in range(18)]
    return verb(mix((hum_, .5), *teeth, (glass(r, [86, 81, 78][i], 2.0, .5), .2, 1.55), (clunk(r, 180, .3, .18), .8, 1.65)), "metal", .08)


@sfx("sunbeam", 4, dist=150, vol=-4, note="A mark along the coast lights: rising bells, D, F sharp, A, D in order of variant.")
def sunbeam(r, i):
    m = [74, 78, 81, 86][i]
    pad = norm(breath_pad(r, m - 12, 3.2, .6, "oo", "ah", 4, .5).mean(1))
    return verb(mix((glass(r, m, 4, .7), .8), (struck(r, m + 12, 3, .6, "bells"), .35, .02), (struck(r, m + 19, 2, .5, "bells"), .15, .16), (pad, .25)), "cathedral", .2)


def _grass(r, i, h):
    sw = bp(white(.16, r), 1800, 8000) * curve([(0, 0), (.25, 1), (1, 0)], n_(.16))
    return mix((lp(boot(r, i, h), 1500), .75), (norm(sw), .30 + .1 * h, .01), (semis(src(SAND + ["L1", "R1", "L2", "R2", "L3", "R3"][i]), -3), .30), (norm(crackle(r, .14, 160, 1800, 7000, 3)), .12))


def _sand(r, i, h):
    snow = src(SAND + ["L1", "R1", "L2", "R2", "L3", "R3"][i])
    return mix((semis(snow, -2 - 2 * h), 1), (lp(boot(r, i, h), 700), .6), (norm(bp(white(.2, r), 900, 5000) * curve([(0, 0), (.3, 1), (1, 0)], n_(.2))), .16 + .1 * h, .05))


for _s, _f, _t in (("grass", _grass, "Turf: a soft heel and a swish."), ("sand", _sand, "Dry sand, gives way.")):
    sfx(f"step_{_s}", 6, push=3, dist=12, vol=-12, note=_t + " Walk.")(lambda r, i, f=_f: f(r, i, 0))
    sfx(f"step_{_s}_run", 6, push=4, dist=18, vol=-7, note=_t + " Sprint, heavier.")(lambda r, i, f=_f: f(r, i, 1))


# ---------------------------------------------------------------- the Garden

GARDEN = [62, 64, 67, 69, 72, 74, 76, 79, 81, 84]


@sfx("garden_note", 10, dist=30, vol=-8, note="Touching things. The variant is the pitch: D4 E4 G4 A4 C5 D5 E5 G5 A5 C6, chosen so that any of them fits any bar of garden_calm. Play the file at pitch 1.0 for a tune.")
def garden_note(r, i):
    m = GARDEN[i]
    x = mix((struck(r, m, 2.4, .6, "kalimba"), .7), (glass(r, m + 12, 3, .5), .28), (norm(breath_pad(r, m, 1.8, .6, "oo", "ah", 3, .5).mean(1)), .11, .03))
    return verb(x, "hall", .14)


@sfx("garden_mote", 6, dist=10, vol=-16, note="A drifting mote brushes past: a spark of glass in a breath of air. Any of them at once.")
def garden_mote(r, i):
    m = [86, 88, 91, 93, 98, 81][i]
    n = n_(.5)
    air = bp(r.normal(0, .3, n), 3500, 10000) * curve([(0, 0), (.3, 1), (1, 0)], n)
    return verb(mix((glass(r, m, 1.6, .5), .6, .1), (glass(r, m + 7, 1.2, .4), .2, .19), (norm(air), .10)), "hall", .25)


@sfx("garden_fold", 5, dist=18, vol=-8, note="A shy thing shuts: petals closing in a quick soft run, and a small 'oh'.")
def garden_fold(r, i):
    notes = sorted(GARDEN[(i + k) % 5 + 3] for k in range(4))[::-1]
    leaf = [(lp(wet(r, i + k, 5), 3800)[:n_(.09)], .22, .045 * k) for k in range(5)]
    oh = pipe(r, notes[0] - 12, .32, .5, "lips", slide=4)
    return verb(mix(*leaf, *[(struck(r, m, .7, .4, "marimba"), .5, .05 + .055 * k) for k, m in enumerate(notes)], (oh, .22, .28)), "hall", .12)


@sfx("garden_open", 5, dist=18, vol=-9, note="And opens again when you have been still for a while: the same run, upward, slower.")
def garden_open(r, i):
    notes = sorted(GARDEN[(i + k) % 5 + 3] for k in range(4))
    leaf = [(lp(wet(r, i + k, 3), 3000)[:n_(.12)], .16, .13 * k) for k in range(5)]
    return verb(mix(*leaf, *[(struck(r, m, 1.2, .4, "kalimba"), .5, .08 + .14 * k) for k, m in enumerate(notes)], (glass(r, notes[-1] + 12, 2, .4), .2, .62)), "hall", .14)


@sfx("lantern_snail", 4, dist=16, vol=-11, note="A wet slide and a lamp that hums to itself.")
def lantern_snail(r, i):
    n = n_(1.8)
    f = float(hz([69, 74, 67, 72][i]))
    lamp = np.sin(TAU * f * np.arange(n) / SR + 1.2 * np.sin(TAU * f * 2 * np.arange(n) / SR)) * curve([(0, 0), (.4, 1), (.7, .8), (1, 0)], n) * (.8 + .2 * np.sin(TAU * 5 * np.arange(n) / SR))
    slide = lp(smear(wet(r, i, -3), 1.4, r, .08), 2600) * curve([(0, 0), (.3, 1), (1, 0)], n_(1.4))
    return verb(mix((lp(lamp, 2500) * (.75 + .25 * drift(n, 9, r)), .22), (slide, .7, .1), (norm(breath_pad(r, [69, 74, 67, 72][i], 1.7, .5, 'mm', 'oo', 3, .8).mean(1)), .28), (norm(bubbles(r, 1.2, 7, 300, 900, 1.6)), .3, .3)), "hall", .12)


@sfx("ribbon_fish", 5, dist=25, vol=-11, note="A shoal goes by in the air: silk and a quick ripple of notes.")
def ribbon_fish(r, i):
    silk = whoosh(r, .9, (500, 2400, 900), .45, 1.2, .5)
    up = sorted(r.choice(GARDEN[4:], 5, replace=False))
    if i % 2:
        up = up[::-1]
    return verb(mix((silk, .5), *[(pipe(r, m + 12, .22, .4, "flute"), .32, .18 + .075 * k) for k, m in enumerate(up)]), "hall", .22)


@sfx("strider_step", 5, push=3, dist=90, vol=-3, note="A foot like a tree set down with great care: soft, huge, then the moss breathes out. The knee sings a little.")
def strider_step(r, i):
    n = n_(1.1)
    sigh = lp(bp(r.normal(0, .3, n), 180, 1600), 1200) * curve([(0, 0), (.25, 1), (1, 0)], n)
    knee = lp(song(r, [(.5, 12 + [0, 5, 7, 3, 10][i], .8), (.7, 10 + [0, 5, 7, 3, 10][i], .6), (.2, 10, 0)], .3, .1), 1800)
    return verb(mix((thump(r, 95, 47, .5, .4, .04), 1), (norm(ring(white(.06, r), [88, 131, 196, 262], [.4, .35, .25, .2], [1, .8, .6, .4])), .7), (norm(sigh), .28, .10), (wet(r, i, -8), .16, .03), (knee, .20, .2)), "cave", .15)


@sfx("strider_call", 3, push=2, dist=200, vol=-3, note="It tells the others where it is. Two long notes, high up, kind. 6 s and a long tail.")
def strider_call(r, i):
    a, b = [(24, 31), (31, 28), (26, 36)][i]
    x = song(r, [(1.8, a, .9), (3.0, b, 1), (.6, b - .5, .4), (.4, b, 0)], .7, .07)
    y = song(r, [(2.0, a - 12, .7), (3.0, b - 12, .8), (.8, b - 12, 0)], .8, .05)
    return verb(mix((x, .8), (y, .35, .1), (norm(breath_pad(r, 38 + b, 3.6, .5, "oo", "ah", 5, .7).mean(1)), .2, 1.6)), "cathedral", .30)


@sfx("garden_heal", 3, push=2, dist=60, vol=-4, note="A torn place closes: threads drawing in, a chord finding its third, light. 5 s.")
def garden_heal(r, i):
    ch = [(50, 57, 62, 66, 69), (43, 55, 62, 67, 71), (50, 62, 66, 69, 74)][i]
    knit = [(lp(wet(r, k, 1), 3000)[:n_(.12)], .18, .12 + .11 * k) for k in range(9)]
    swell_ = [(norm(breath_pad(r, m, 4.6, .6, "mm", "ah", 4, .5).mean(1)), .34 - .03 * k, .3 + .18 * k) for k, m in enumerate(ch)]
    lights = [(glass(r, m + 24, 3.2, .5), .24, 1.2 + .16 * k) for k, m in enumerate(ch)]
    return verb(mix(*knit, *swell_, *lights), "cathedral", .16)


@sfx("membrane", 2, dist=30, vol=-5, note="Thin as paper, and it lets you through: a stretch, a sigh, a slow slide shut. The way to the heart. 3 s.")
def membrane(r, i):
    n = n_(2.4)
    stretch = lp(smear(wet(r, i, -6), 1.6, r, .12), 2200) * curve([(0, 0), (.7, 1), (1, .2)], n_(1.6))
    skin = ring(r.normal(0, .1, n) * curve([(0, 0), (.5, 1), (1, 0)], n), [92, 147, 220, 330], [.3, .25, .2, .12], [1, .8, .5, .3])
    return verb(mix((stretch, .6), (norm(skin), .5), (breath_noise(r, 1.4, [(0, 0), (.3, 1), (1, 0)]), .22, 1.0), (lp(wet(r, i + 4, -7), 1500), .6, 1.35)), "cave", .18)


def _phrase(word):
    def make(r, i):
        a, b, c = PHRASES[word]
        x = mix(*[(voice_of_her(r, m, s), 1, t) for m, s, t in ((a, .85, 0), (b, .85, .75), (c, 2.0, 1.5))])
        return verb(x, "cathedral", .18)
    return make


for _w, _k, _n in (("hello", "HELLO: D A B flat.", 1), ("here", "HERE: B flat A F.", 1), ("please", "PLEASE: F G D.", 1), ("go", "GO: D C A.", 1), ("thanks", "THANK YOU: A F sharp D. The only one that ends in the major.", 1)):
    sfx(f"phrase_{_w}", _n, push=2, dist=60, vol=-5, note=_k + " One of the five phrases in her voice, 0.75 s a note. Play at pitch 1.0.")(_phrase(_w))
