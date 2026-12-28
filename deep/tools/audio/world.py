"""Doors, machines, rock, pickups, interface, and the thump."""
import numpy as np

from creatures import SPLAT, bubbles, leg, wet, wrapper
from dsp import *
from instruments import bowed_metal, glass, piano
from weapons import METAL, WS, air, breath_noise, clunk, crackle, tick

DOOR = "100-cc0-sfx/door_0"
ROCKS = [f"75-cc0-breaking-falling-hit-sfx/bfh1_rock_falling_0{k}" for k in range(1, 10)]


# ---------------------------------------------------------------- the thump

def heart(r, wall, i):
    """One beat of something vast. wall runs from 1 (heard through a hundred metres of rock) to 0 (beside it).

    The same two strokes every time: S1, the great valve, then S2 at 0.60 s. Rock hides S2, the wet valve and the rush of
    blood, and adds what a listener would call a pump: a loose pipe, a sigh of steam.
    """
    j = r.uniform(.98, 1.02)
    near = 1 - wall
    s = 4.2
    n = n_(s)
    t = np.arange(n) / SR

    def stroke(at, f0, f1, length, level):
        u = np.maximum(0, t - at)
        on = (t >= at) * np.minimum(1, u / .010)
        f = f1 + (f0 - f1) * np.exp(-u / .07)
        body = np.sin(TAU * np.cumsum(f * (t >= at)) / SR) * np.exp(-u / (length * .13)) * on
        skin = bp(r.normal(0, 1, n), 70, 340) * np.exp(-u / (length * .15)) * on
        body += .45 * np.sin(2 * TAU * np.cumsum(f * (t >= at)) / SR + .5) * np.exp(-u / (length * .2)) * on
        return level * (body + (1.0 + 1.0 * near) * skin)

    lub = stroke(.02, 74 * j, 41 * j, 1.0, 1.0)
    dub = stroke(.62, 100 * j, 55 * j, .62, .30 + .55 * near)
    x = sat(lub + dub, 2.2 + 1.0 * near)
    # what the wall lets through
    x = lp(x, 210 * (1100 / 210) ** near, 1 if near else 2)
    x = shelf(x, 75, -6, high=False)
    # blood: a rush after each stroke
    e = np.exp(-((t - .30) / .09) ** 2) * .5 + .7 * np.exp(-((t - 1.25) / .38) ** 2)
    rush = sweep(r.normal(0, .3, n), [(0, 160), (.08, 520), (.15, 210), (.3, 430), (1, 120)], 1.3, "band") * e
    valve = fit(np.r_[np.zeros(n_(.03)), semis(wet(r, i, -9), -5)], n) + .8 * fit(np.r_[np.zeros(n_(.63)), semis(wet(r, i + 2, -7), -5)], n)
    x = norm(x) + near ** 1.5 * (.13 * norm(lp(rush, 600)) + .4 * lp(valve, 1800)) + near * wall * .5 * norm(lp(rush, 450))
    # a recorded human heart at half speed; its two strokes fall 0.58 s apart, as these do
    real = rate(src("heartbeat-single-sound/heartbeat", .225, 1.1), .52)
    x = mix((x, 1), (norm(shelf(real, 90, -4, high=False)), .25 + .85 * near), sec=s)
    # pump: what innocent ears hear
    pipe = fit(np.r_[np.zeros(n_(.05)), clunk(r, 128, .9, .5, .05)], n) + .5 * fit(np.r_[np.zeros(n_(.65)), clunk(r, 171, .5, .3, .05)], n)
    sigh = lp(hp(white(s, r), 500), 2200) * np.interp(t, [0, .5, .75, 1.6, 4.2], [0, 0, 1, .15, 0]) ** 1.5
    x += wall ** 1.3 * (.42 * lp(norm(pipe), 1400) + .07 * norm(sigh))
    dust = scatter(r, [src(k) for k in ROCKS[3:9]], 1.6, 9, (.05, 1), (3, 9), 2) * (.05 + .03 * wall)
    x = mix((x, 1), (dust, 1, .25))
    room = verb(x, ["flesh", "cave"][wall > .3], .10 + .22 * wall) if wall > .3 else mix((x, 1), (verb(x, "flesh", .12, 0), 1), (verb(x, "cave", .09, 0), 1))
    return room[:n_(4.6)]


@sfx("thump_far", 3, push=2, dist=0, vol=-6, note="Level 1 and 2. Through rock: one dull stroke, a pipe that knocks, a sigh. Passes for Pump Four. Second stroke barely there.")
def thump_far(r, i):
    return heart(r, 1.0, i)


@sfx("thump_mid", 3, push=2, dist=0, vol=-3, note="Level 2 end and level 3. The second stroke can be made out, less iron, some movement of fluid.")
def thump_mid(r, i):
    return heart(r, .5, i)


@sfx("thump_near", 3, push=3, dist=0, vol=0, note="Level 4 and 5. Lub at 0.02 s, dub at 0.62 s, wet valves, the rush of blood.")
def thump_near(r, i):
    return heart(r, 0.0, i)


# ---------------------------------------------------------------- doors and machines

def servo(r, sec, lo=70, hi=120, grit=.5):
    """Geared motor under load."""
    n = n_(sec)
    f = curve([(0, lo * .5), (.12, hi), (.85, hi * .96), (1, lo * .4)], n) * (1 + drift(n, 6, r, -.02, .02))
    ph = np.cumsum(f) / SR
    x = np.sin(TAU * ph) + .5 * np.sin(TAU * 2 * ph + 1) + .5 * (2 * (ph * 3 % 1) - 1) + .3 * (2 * (ph * 7.02 % 1) - 1)
    g = bp(r.normal(0, .4, n), 400, 3500) * (.5 + .5 * np.sign(np.sin(TAU * ph))) * grit
    return norm(lp(x, 1800) + g) * curve([(0, 0), (.06, 1), (.93, 1), (1, 0)], n)


def drag(r, sec, s=-9, ks=(1, 2, 4, 5)):
    """Heavy steel moving on steel."""
    x = np.concatenate([src(WS + f"scrape{k}", trim=-24) for k in ks])
    x = semis(x, s)
    a = r.integers(0, max(1, len(x) - n_(sec) - 1))
    x = np.pad(x, (0, n_(sec)))[a:a + n_(sec)]
    return norm(x) * curve([(0, 0), (.08, 1), (.9, .8), (1, 0)], len(x))


def slam(r, base=95, sec=1.4, size=1.0):
    return norm(sat(mix((thump(r, base * 1.3, base * .42, .5, .4, .04), .8), (clunk(r, base * 1.7, sec, .5 * size, .4), .9), (src(METAL + "metal_slam_01"), .9),
                        (semis(src("100-cc0-sfx/metal_08"), -5), .7), (semis(src("100-cc0-sfx-2/sfx100v2_door_03"), -4), .5)), 1.8))


@sfx("door_open", 3, push=2, dist=30, note="1.5 s: bolt, hiss, plate slides, stops.")
def door_open(r, i):
    return verb(mix((src(METAL + "lock_open_01"), .5), (clunk(r, 260, .3, .16, .6), .8, .06), (air(r, .5, 900, 9000, .5), .3, .14), (servo(r, 1.05), .32, .25), (drag(r, 1.0, -7), .3, .27),
                    (clunk(r, 170, .4, .25, .4), .9, 1.27), (src("100-cc0-sfx/slam_02"), .6, 1.27)), "tunnel", .09)


@sfx("door_close", 3, push=2, dist=35, note="1.3 s: slides shut, seals, bolt.")
def door_close(r, i):
    return verb(mix((servo(r, .8, 60, 105), .32), (drag(r, .8, -8), .32), (slam(r, 120, .8, .6), .9, .78), (air(r, .35, 1200, 9000, .3), .22, .86), (src("50-rpg-sound-effects/OGG_metalLatch"), .4, 1.12), (clunk(r, 330, .2, .1), .5, 1.12)), "tunnel", .09)


@sfx("blast_door", 2, push=3, dist=80, note="6.5 s: three locks, a groan of load, long roll, the stop that shakes dust loose at 5.0 s.")
def blast_door(r, i):
    locks = [(slam(r, 150, .7, .4), .5, .05 + k * .42) for k in range(3)]
    groan = bend(src(DOOR + str(1 + i)), np.array([.32, .28, .36]))
    roll = lp(colour(3.5, r, -1.6), 420) * curve([(0, 0), (.1, 1), (.9, .9), (1, 0)], n_(3.5)) * (1 + .4 * np.sin(TAU * np.cumsum(curve([5, 9, 6], n_(3.5))) / SR))
    dust = scatter(r, [src(k) for k in ROCKS], 1.4, 14, (.02, 1), (-1, 6), 1.6)
    return verb(mix(*locks, (norm(groan)[:n_(4)], .45, 1.2), (servo(r, 3.6, 34, 52, .8), .45, 1.35), (norm(roll), .65, 1.45), (drag(r, 3.4, -14), .4, 1.5), (slam(r, 62, 1.8, 1.3), 1, 5.0), (dust, .2, 5.1), (air(r, 1.0, 700, 7000, 1.0), .25, 5.05)), "hall", .12)


@sfx("switch", 4, dist=12, vol=-6, note="Industrial toggle.")
def switch(r, i):
    return mix((src(f"100-cc0-sfx/switch_0{1 + i % 2}"), .5), (clunk(r, r.uniform(480, 620), .15, .08, .8), .8, .01), (tick(r, 2300), .4), (src("metal-interactions/metal_interactions_metal_button_press" + str(1 + i % 2))[:n_(.3)], .4))


def hum(r, sec, f=50.0, buzz=.4):
    """Transformer: mains and its harmonics, never quite steady."""
    n = n_(sec)
    ph = TAU * np.cumsum(f * np.ones(n)) / SR
    x = sum(np.sin(ph * k + k) * a * drift(n, .7, r, .6, 1) for k, a in ((1, .5), (2, 1), (3, .3), (4, .55), (6, .35), (8, .2), (12, .12)))
    return norm(x + buzz * bp(sat(x, 6), 700, 3500))


@sfx("power_up", 1, push=3, dist=0, note="6.5 s. Breaker 0.0, relays run away down the tunnel, transformers climb, lamp banks at 2.4, 3.0, 3.6, 4.2, turbines, and the grid locks at 5.0 with one deep chord on D.")
def power_up(r, i):
    s = 7.5
    n = n_(s)
    relays = [(mix((clunk(r, 420 + 40 * k, .1, .05, .9), .7), (tick(r, 2500), .4)), .5 * .93 ** k, .55 + k * .16 - .003 * k * k) for k in range(12)]
    f = curve([(0, 14), (.16, 26), (.62, 97), (.67, 100), (1, 100)], n)
    ph = TAU * np.cumsum(f) / SR
    rise = sum(np.sin(ph * k * .5 + k) / k ** .8 for k in range(1, 13)) * curve([(0, 0), (.1, .2), (.65, 1), (.9, .75), (1, 0)], n)
    turbine = sweep(r.normal(0, .3, n), [(0, 200), (.62, 2400), (.7, 2600), (1, 1500)], 2.5, "band") * curve([(0, 0), (.15, .1), (.64, 1), (.8, .5), (1, 0)], n)
    lamps = [(mix((clunk(r, 230, .5, .28, .6), 1), (src("sfx-circuit-breaker/switch_on")[:n_(.6)], .5), (hum(r, .7, 100, 1.2) * decay(.7, .8, .01), .25)), .62 + .05 * k, 2.4 + .6 * k) for k in range(4)]
    chord = sum(np.pad(piano(r, m, 2.6, .9), (0, 0)) * g for m, g in ((26, 1), (38, .8), (45, .55), (50, .3)))
    x = mix((slam(r, 110, 1.2), .95), (src("electricity-game-sound-pack/groundhit"), .3, .02), *relays, (norm(lp(rise, 1500)), .42), (norm(turbine), .2), *lamps,
            (slam(r, 70, 2, 1.4), 1.0, 5.0), (norm(chord), .55, 5.0), (hum(r, 2.4) * curve([(0, 1), (.4, .7), (1, 0)], n_(2.4)), .25, 5.0), (crackle(r, .8, [60, 4], 1500, 8000), .15, 5.0))
    return verb(sat(x, 1.5), "tunnel", .14)


@sfx("power_down", 1, push=2, dist=0, note="4 s: breakers fall, everything spins down, a last tick.")
def power_down(r, i):
    n = n_(3.6)
    ph = TAU * np.cumsum(curve([(0, 100), (.1, 92), (.7, 22), (1, 9)], n)) / SR
    fall = sum(np.sin(ph * k * .5 + k) / k ** .8 for k in range(1, 13)) * curve([(0, 1), (.5, .6), (1, 0)], n)
    wind = sweep(r.normal(0, .3, n), [2600, 900, 150], 2, "band") * curve([(0, .8), (1, 0)], n)
    return verb(mix((norm(lp(fall, 1500)), .6), (norm(wind), .25), *[(slam(r, 130, .7, .5), .6 * .8 ** k, .0 + k * .38) for k in range(4)], (src("machine-shutting-down/MachinePowerOff"), .25, .1), (tick(r, 2100), .2, 3.3), (tick(r, 1900), .12, 3.75)), "tunnel", .13)


@sfx("lift_loop", 1, loop=True, dist=45, vol=-4, note="6 s loop: winch, guide wheels, cage rattle.")
def lift_loop(r, i):
    s = 7
    n = n_(s)
    m = np.tile(src("100-cc0-sfx-2/sfx100v2_loop_machine_01", trim=None), 2)[:n]
    clack = np.zeros(n + SR)
    for k in range(int(s / .5)):
        for d, g in ((0, 1), (.11, .6)):
            c = mix((clunk(r, r.uniform(180, 210), .3, .13, .4), 1), (semis(src(METAL + f"metal_sheet_0{1 + k % 6}"), -6), .25))
            j = n_(.1 + k * .5 + d + r.normal(0, .006))
            clack[j:j + len(c)] += c * g * r.uniform(.6, 1)
    # whole cycles in 6 s, so the seam falls on the beat
    x = norm(m) * .5 + clack[:n] * .28 + norm(servo(r, s + 2, 44, 44, .8)[n_(1):n_(1) + n]) * .4 + norm(lp(colour(s, r, -1.4), 700)) * .3
    return seam(hp(x, 48), 6, .3)


@sfx("lift_stop", 2, push=2, dist=50, note="Brake squeal, cage settles.")
def lift_stop(r, i):
    squeal = bowed_metal(r, 74 + i, 1.1, .8, 8, .8) * curve([(0, .3), (.7, 1), (1, 0)], n_(1.1))
    return verb(mix((servo(r, .9, 20, 44, .8), .5), (lp(squeal, 5000), .22), (slam(r, 95, 1.2), .9, .85), (semis(src("80-cc0-rpg-sfx/chain_03"), -5), .3, .95), (clunk(r, 210, .4, .2), .4, 1.3), (air(r, .6, 900, 8000, .6), .2, 1.0)), "tunnel", .12)


@sfx("pipe_burst", 3, push=4, dist=50, note="Rivets go, then a jet of steam.")
def pipe_burst(r, i):
    jet = norm(bp(white(1.8, r), 700, 11000) * curve([(0, 1), (.2, .6), (1, 0)], n_(1.8)) * (1 + .3 * drift(n_(1.8), 30, r)))
    return mix((clunk(r, 300, .5, .3, 1), 1), (src(METAL + "metal_hit_03"), .7), (semis(src("25-cc0-bang-firework-sfx/shot_0{}".format(1 + i)), -3), .6), (jet, .6, .02), (src(METAL + "metal_falling_02"), .2, .3))


@sfx("steam", 1, loop=True, dist=25, vol=-10, note="5 s loop of leaking steam.")
def steam(r, i):
    s = 6
    n = n_(s)
    real = np.concatenate([src(f"steam-release-sounds/steam_hisses_-_Marker__{k}", .4, 1.6, None) for k in (1, 2, 3, 4, 5, 1)])[:n]
    x = bp(r.normal(0, .3, n), 900, 8500) * drift(n, 14, r, .6, 1) + .4 * bp(r.normal(0, .3, n), 250, 900) * drift(n, 5, r, .3, 1)
    return seam(norm(x) + .12 * lp(smear(real, s, r), 9000), 5, .8)


@sfx("drip", 6, dist=14, vol=-10, note="Single drops into standing water, each with its own cavity.")
def drip(r, i):
    f = np.exp(r.uniform(np.log(620), np.log(1900)))
    t = t_(.12)
    d = r.uniform(.010, .022)
    tail = np.sin(TAU * f * (t + 1.1 * t ** 2)) * np.exp(-t / d) * np.minimum(1, t / .001)
    second = np.sin(TAU * f * 1.32 * (t + 2 * t ** 2)) * np.exp(-t / (d * .7)) * np.minimum(1, t / .001)
    tip = hp(white(.012, r), 1500) * decay(.012, .007)
    return verb(mix((tip, .35), (tail, .8, .014), (second, .3 * r.random(), r.uniform(.04, .07)), (src("40-cc0-water-splash-slime-sfx/bubble_02"), .12, .01)), "cave", .16)


@sfx("metal_groan", 5, push=2, dist=60, vol=-4, note="Hull under load, 3 to 4 s. Good at random in level 1.")
def metal_groan(r, i):
    s = [3.2, 3.6, 3.0, 4.0, 3.4][i]
    n = n_(s)
    # a joint sticking and slipping: each slip strikes the plate, and the rate follows the load
    ph = np.cumsum(curve([(0, 9), (.25, 34 + 9 * i), (.5, 22), (.75, 58 - 6 * i), (1, 7)], n) * (1 + .35 * drift(n, 9, r))) / SR
    k = ph.astype(int)
    slips = np.diff(k, prepend=0) * r.uniform(.3, 1, n) * r.choice([-1, 1], n)
    hull = plate(r, [138, 116, 171, 97, 152][i], 22)
    creak = ring(slips + .002 * r.normal(0, 1, n), hull, r.uniform(.05, .35, 22), np.linspace(.6, 1.2, 22) * r.uniform(.4, 1, 22)) * curve([(0, 0), (.2, 1), (.45, .5), (.7, 1), (1, 0)], n)
    a = src([DOOR + "1", DOOR + "2", WS + "scrape3", WS + "quiet_scrape", "50-rpg-sound-effects/OGG_creak1"][i], trim=-30)[:n_(2.6)]
    a = hp(bend(a, np.array([.9, .7, .8, .6]) * r.uniform(.9, 1.15)), 140)
    let_go = clunk(r, [150, 128, 190, 110, 165][i], .9, .7, .4)
    return verb(mix((norm(creak), .9), (norm(lp(a, 8000)), .6, .15), (norm(let_go), .5, s * .72)), "hall", .25)


@sfx("distant_knock", 4, push=1, dist=0, vol=-6, note="Something hits a pipe a long way off, three times, not quite evenly.")
def distant_knock(r, i):
    times = [[0, .55, 1.02], [0, .42, 1.3], [0, .7], [0, .38, .74, 1.5]][i]
    x = mix(*[(mix((clunk(r, 165 + 12 * i, .8, .5, .3), .8), (thump(r, 120, 62, .3, .2, .02), .6), (semis(src("metal-impact-sounds/bong1"), -5), .35)), r.uniform(.6, 1), t + r.normal(0, .01)) for t in times])
    return lp(verb(x, "hall", .7, .35), 1300, 2)


@sfx("rockfall", 3, push=3, dist=70, note="Slab lets go, tumbles, gravel runs on. 3.5 s.")
def rockfall(r, i):
    clips = [src(k) for k in ROCKS] + [src("80-cc0-rpg-sfx/stones_0{}".format(k)) for k in (1, 2, 3)]
    big = scatter(r, [semis(c, -9) for c in clips[:6]], 1.8, 14, (.02, 1), (-5, 1), .7, .5)
    small = scatter(r, clips, 3.2, 60, (.05, 1), (-3, 6), 1.8, 1)
    return verb(mix((src("cave-in/cave_in_-_starninjas_0", 0, 3.4), .7), (big, .8), (small, .45, .1), (thump(r, 80, 36, .7, .5, .06), .7, .12), (semis(src("breaking-rock/rock_break_0"), -4), .7), (norm(lp(colour(2.4, r, -1.5), 300)) * decay(2.4, 2.2, .1), .35, .1)), "cave", .12)


@sfx("explosion", 4, push=6, dist=120, note="Barrel or gas. 3 s.")
def explosion(r, i):
    a = semis(src("chunky-explosion/Chunky_Explosion", 0, 4), [0, -2, 1.5, -1][i])
    b = semis(src("25-cc0-bang-firework-sfx/cannon_0{}".format([1, 2, 4, 3][i])), -5)
    blast = sat(sweep(white(1.2, r), [(0, 9000), (.1, 2400), (1, 180)], .7) * decay(1.2, .9, .001), 3)
    debris = scatter(r, [src(k) for k in ROCKS] + [src(METAL + "metal_falling_02"), src(METAL + "metal_hit_04")], 2, 24, (.1, 1), (-3, 4), 1.8)
    x = sat(mix((a, .9), (b, .8), (blast, .8), (thump(r, 120, 34, 1, .8, .07), .9)), 2.2)
    return verb(mix((x, 1), (debris, .3, .2)), "tunnel", .16)[:n_(3.6)]


@sfx("barrel_hiss", 2, push=2, dist=40, note="1.6 s warning before the explosion: pressure climbing through a split seam.")
def barrel_hiss(r, i):
    n = n_(1.6)
    j = norm(sweep(r.normal(0, .3, n), [1500, 2600, 5200], 1.1, "band") + .35 * hp(r.normal(0, .3, n), 5000)) * curve([(0, .4), (.1, .6), (.95, 1), (1, .9)], n)
    ph = np.cumsum(curve([14, 34], n)) / SR
    return fade(mix((j * (.75 + .25 * np.sign(np.sin(TAU * ph))), .8), (clunk(r, 260, .4, .25, .7), .7), (scatter(r, [clunk(r, 340, .15, .08)], 1.5, 9, (.2, 1), (-2, 5), .5, -.3), .35)), .001, .02)


# ---------------------------------------------------------------- pickups and interface

@sfx("pickup", 3, dist=10, vol=-6, note="Ammo or kit into a bag.")
def pickup(r, i):
    return mix((src("50-rpg-sound-effects/OGG_handleSmallLeather"), .6), (src("50-rpg-sound-effects/OGG_metalClick"), .5, .05), (src(METAL + f"tools_0{[3, 6, 7][i]}"), .3, .08), (src("50-rpg-sound-effects/OGG_cloth4"), .4, .02), (thump(r, 150, 90, .08, .06, .01), .4, .06))


@sfx("pickup_amber", 4, dist=12, vol=-6, note="Warm resin and a glassy fifth on D and A.")
def pickup_amber(r, i):
    m = [74, 74, 69, 74][i]
    x = mix((glass(r, m, 1.6, .5), .55), (glass(r, m + [7, 8, 10, 7][i], 1.6, .4), .45, .085), (glass(r, m - 12, 1.8, .4), .35, .0), (src("80-cc0-rpg-sfx/item_gem_0{}".format([1, 2, 4, 1][i])), .18),
            (src("50-rpg-sound-effects/OGG_handleSmallLeather"), .22, .02), (hp(bubbles(r, .3, 20, 500, 1200), 300), .15))
    return verb(x, "cave", .10)[:n_(1.9)]


@sfx("log_open", 2, dist=0, vol=-8, note="Recorder key, tape catches, faint hiss. 1 s, voice can start at 0.8 s.")
def log_open(r, i):
    hiss = bp(white(1.1, r), 1200, 9000) * env(1.1, (0, 0), (.25, 0), (.4, 1), (.8, 1), (1.1, 0))
    wow = sine([40, 92, 90], .7) * env(.7, (0, 0), (.2, 1), (.7, 0))
    return mix((src("50-rpg-sound-effects/OGG_metalClick"), .5), (clunk(r, 640, .12, .06), .7, .02), (src("mechanical-sounds/lightclunk2"), .5, .16), (norm(hiss), .10), (sat(wow, 2), .12, .2), (crackle(r, .6, 25, 1500, 6000), .06, .3))


@sfx("bench_upgrade", 2, push=2, dist=20, note="3 s: ratchet, two hammer blows, weld, a settled chord.")
def bench_upgrade(r, i):
    from weapons import arc
    rat = src(WS + f"ratchet{1 + i}", 1.0, 1.7)
    hit = lambda s: mix((src(METAL + "hammer_01"), .6), (clunk(r, 520 + s, .5, .3, .8), .8))
    weld = arc(r, .7, [(0, 0), (.05, 1), (.9, .9), (1, 0)])
    ch = mix(*[(piano(r, m, 2.2, .5), g, d) for m, g, d in ((50, .8, 0), (57, .6, .03), (62, .5, .06), (69, .4, .1))])
    return verb(mix((rat, .4), (hit(0), .8, .75), (hit(40), .9, 1.02), (weld, .4, 1.25), (air(r, .4, 1500, 9000, .35), .2, 1.95), (norm(ch), .6, 2.0)), "metal", .08)


def key(r, m, sec=.18, vel=.5):
    """Soft interface note: felted string and a click of relay."""
    return mix((piano(r, m, max(.4, sec * 2), vel, mute=.8)[:n_(sec * 2)], .8), (tick(r, 1500, .02, .01), .15))


@sfx("ui_move", 3, dist=0, vol=-14, note="Relay tick, 40 ms.")
def ui_move(r, i):
    return mix((tick(r, r.uniform(1350, 1450), .04, .018), .5), (thump(r, 330, 210, .04, .03, .006), .6))


@sfx("ui_accept", 1, dist=0, vol=-9, note="Felted D and A with a latch.")
def ui_accept(r, i):
    return verb(mix((key(r, 62), .9), (key(r, 69), .8, .055), (clunk(r, 700, .08, .04), .3)), "room", .2)


@sfx("ui_back", 1, dist=0, vol=-10, note="Falling: A to D, darker.")
def ui_back(r, i):
    return verb(lp(mix((key(r, 57), .9), (key(r, 50), .8, .06), (clunk(r, 500, .08, .04), .3)), 2500), "room", .2)


@sfx("checkpoint", 1, dist=0, vol=-6, note="2.5 s. Low open fifth and a breath; safe for now.")
def checkpoint(r, i):
    b = breath_noise(r, 1.8, [(0, 0), (.7, .8), (1.8, 0)], (420, 900, 2300, 3300), .4)
    return verb(mix((piano(r, 38, 3, .6), .8), (piano(r, 50, 3, .5), .6, .02), (piano(r, 57, 3, .5), .5, .05), (glass(r, 69, 2.5, .3), .3, .3), (b, .08, .2)), "hall", .18)[:n_(3.4)]


@sfx("secret", 1, dist=0, vol=-5, note="4.5 s. The motif's first phrase, D A Bb A F, on glass.")
def secret(r, i):
    line = [(74, 0), (81, .42), (82, .98), (81, 1.2), (77, 1.62)]
    x = [(glass(r, m, 3.2, .55), .6 - .05 * k, t + r.normal(0, .008)) for k, (m, t) in enumerate(line)]
    low = [(piano(r, m, 3.5, .35, mute=.3), .5, t) for m, t in ((50, 0), (57, .98), (53, 1.62), (46, 1.64))]
    return verb(mix(*x, *low), "cathedral", .22)[:n_(5)]


@sfx("objective", 1, dist=0, vol=-7, note="1.8 s. Two low prepared notes, D then F.")
def objective(r, i):
    return verb(mix((piano(r, 38, 2.4, .7, .5), .8), (piano(r, 50, 2.4, .5, .3), .5), (piano(r, 41, 2.2, .7, .5), .8, .28), (piano(r, 53, 2.2, .5, .2), .5, .28)), "tunnel", .15)[:n_(2.6)]


@sfx("thunder", 4, push=3, dist=0, vol=-2, note="6 to 8 s. 1 and 3 close with a crack, 2 and 4 far.")
def thunder(r, i):
    near = i % 2 == 0
    a = src("rain-long-thunder/rain-thunder", [21.4, 24.5, 22.8, 27][i], [29.5, 34, 31, 36][i], None)
    n = len(a)
    crack = norm(crackle(r, .9, [300, 60], 300, 6000, 1.5, .006) + sat(sweep(white(.9, r), [6000, 500], .7) * decay(.9, .6, .001) * (1 + drift(n_(.9), 25, r)), 2.5))
    roll = lp(colour(n / SR, r, -1.7), 260 if near else 140) * np.clip(drift(n, 2.2, r, -.2, 1.2), 0, 1.2) * decay(n / SR + .01, 9 if near else 11, .25)[:n]
    x = mix((lp(fade(a, .05, 2.5), 7000 if near else 900), .7), (norm(roll), .8), (crack, .55 if near else 0), (semis(src("explosion-somewhere-far/explosion_somewhere_far"), -3), .5, .1))
    return verb(x, "hall", .2)[:n_(9)]


@sfx("waterfall_loop", 1, loop=True, dist=45, vol=-4, note="9 s loop: a pool running over its lip and falling 15 m into another. Broad and low, with slaps in it; made without recordings.")
def waterfall_loop(r, i):
    n = n_(10.5)
    sheet = bp(r.normal(0, .3, n), 380, 5200) * (1 + .30 * drift(n, 6, r)) * (1 + .18 * drift(n, 1.1, r))
    foot = norm(lp(colour(10.5, r, -1.2), 420)) * (1 + .35 * drift(n, 2.4, r))
    hiss = hp(r.normal(0, .3, n), 5000) * (1 + .5 * drift(n, 11, r))
    x = .50 * norm(sheet) + .80 * foot + .07 * norm(hiss)
    # the sheet tears, and lumps of it land together
    for at in np.sort(r.uniform(0, 10.0, 60)):
        sec = r.uniform(.10, .30)
        y = bp(white(sec, r), r.uniform(140, 420), r.uniform(1100, 2600)) * decay(sec, sec * 1.1, .012)
        j = n_(at)
        m = min(len(y), n - j)
        x[j:j + m] += norm(y)[:m] * r.uniform(.08, .30)
    return seam(verb(x, "cave", .20, tail=False), 9.0, 1.2)


@sfx("ore_run", 1, loop=True, dist=26, vol=-6, note="6 s loop: loose ore running out of a chute on to a heap. Steady; the pouring itself sets how loud. Made without recordings.")
def ore_run(r, i):
    n = n_(7.5)
    # a hiss of small stuff, then stones by the hundred, then the few that are big enough to knock
    fines = bp(r.normal(0, .3, n), 1300, 6500) * (1 + .22 * drift(n, 9, r)) * (1 + .12 * drift(n, 1.3, r))
    stones = crackle(r, 7.5, [(0, 420), (1, 420)], 700, 4200, 2.2, .0030, 1.6)
    lumps = crackle(r, 7.5, [(0, 26), (1, 26)], 170, 620, 1.6, .012, 2.4)
    heap = lp(colour(7.5, r, -1.0), 300) * (1 + .3 * drift(n, 3, r))
    x = .30 * norm(fines) + .75 * norm(stones) + .50 * norm(lumps) + .22 * norm(heap)
    return seam(verb(lp(x, 7000), "cave", .10, tail=False), 6.0, 1.0)


@sfx("boat_engine", 1, loop=True, dist=60, vol=-8, note="8 s loop: the Nellie's diesel at a slow turn, two cylinders of which one is not well. Heard through the deck; made without recordings.")
def boat_engine(r, i):
    # 48 firings in 8 s: six a second, the second a little late, a little weaker, and every fourth of those weaker still
    beats, sec = 48, 8.0
    n = n_(10)
    x = np.zeros(n + SR)
    for k in range(int(10 / sec * beats)):
        q = seed(f"boat_engine/beat{k % beats}")
        odd = k % 2
        g = (1, .78)[odd] * (.72 if k % 8 == 3 else 1) * q.uniform(.92, 1.06)
        at = k * sec / beats + (0, .014)[odd]
        stroke = thump(q, 92, 43 + 3 * odd, .24, .20, .022)
        puff = lp(bp(white(.16, q), 70, 700), 520) * decay(.16, .12, .012)
        rap = norm(modes(.09, [310, 742, 1190, 1935], [.07, .05, .035, .02], [1, .5, .3, .18], q, .01))
        valve = tick(q, 1750 + 260 * odd)
        y = mix((stroke, .62), (norm(puff), .95, .018), (rap, .40), (valve, .12, .072))
        j = n_(at)
        m = min(len(y), len(x) - j)
        x[j:j + m] += y[:m] * g
    t = np.arange(n) / SR
    # shaft and screw: whole turns in the loop
    screw = norm(bp(r.normal(0, .3, n), 120, 620)) * (.6 + .4 * np.sin(TAU * 3 * t)) * .16
    hull = ring(x[:n], [58, 131, 204, 317], [.20, .14, .10, .07], [.6, .8, .7, .4])
    y = sat(norm(x[:n]) * .8 + .5 * norm(hull) + screw, 1.5)
    return seam(hp(lp(y, 3200), 30), sec, .25)
