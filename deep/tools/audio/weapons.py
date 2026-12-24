"""Weapons, tools and the player."""
import numpy as np

from dsp import *

GUN = "gunshots/"
METAL = "100-cc0-metal-and-wood-sfx/"
SH = "workshop_workshop_-_"
WS = "68-workshop-sounds/" + SH


def shot(r, which: str, i: int, length: float) -> np.ndarray:
    """One round out of a multi-shot recording."""
    x = src(GUN + which, trim=None)
    on = onsets(x, .3, -12, .002)
    a = on[i % len(on)]
    return norm(fade(x[a:a + n_(length)], .0003, length * .4))


def air(r, sec, lo=1800, hi=9000, t60=.2, res=2600):
    """Compressed gas let go through a valve."""
    x = bp(white(sec, r), lo, hi) + .5 * sweep(white(sec, r), [res * 1.5, res * .7], 3, "band")
    return norm(x * decay(sec, t60, .002))


def clunk(r, base=420, sec=.16, t60=.09, bright=.4):
    """Heavy mechanism closing: short plate modes under a hit."""
    p = plate(r, base, 14)
    x = modes(sec, p, t60 * (base / p) ** .5, (base / p) ** .7, r, .01)
    return norm(norm(x) + .8 * thump(r, base * .5, base * .2, sec, .1) + bright * hp(white(sec, r), 2500) * decay(sec, .02))


def tick(r, f=3000, sec=.03, t60=.02):
    return norm(modes(sec, [f, f * 1.47, f * 2.13, f * 2.9], [t60, t60 * .8, t60 * .6, t60 * .5], [1, .7, .5, .3], r, .03)
                + .7 * hp(white(sec, r), 3000) * decay(sec, .006))


# ---- rivet gun

@sfx("rivet_fire", 5, push=4, dist=60, note="Pneumatic crack, bolt slap and exhaust. 0.45 s.")
def rivet_fire(r, i):
    crack = hp(shot(r, ["Unkown", "22_Magnum"][i % 2], i, .3), 240)
    tail = hp(src("gunshot-sounds/sounds_cz", [.26, 2.8, 4.02, 5.5, .26][i], [1.0, 3.6, 4.8, 6.3, 1.0][i], None), 200)
    body = sat(thump(r, r.uniform(250, 280), 85, .11, .09, .014), 2.6)
    bark = sat(bp(white(.2, r), 500, 5200) * decay(.2, .11, .0004), 3)
    slap = clunk(r, r.uniform(560, 640), .12, .07, .8)
    hiss = air(r, .32, 2200, 12000, .26)
    x = mix((crack, 1.25), (body, .55), (bark, .75), (slap, .4, .034), (src(METAL + f"metal_hit_0{1 + i % 5}"), .3, .03),
            (hiss, .3, .03), (tick(r, 4200), .25, .095), (tail * decay(len(tail) / SR + .001, .5)[:len(tail)], .3, .002))
    x = sat(x, 2.2)
    return verb(eq(x, 3000, 3, .8), "metal", .09)


@sfx("rivet_impact_rock", 5, push=3, dist=30, note="Crack, chips and grit.")
def rivet_impact_rock(r, i):
    hit = pick(r, "75-cc0-breaking-falling-hit-sfx/bfh1_rock_breaking_0{}", 2, 3)
    chips = [src(f"75-cc0-breaking-falling-hit-sfx/bfh1_rock_falling_0{k}") for k in (4, 5, 6, 7, 8)]
    x = mix((thump(r, 260, 90, .1, .08, .012, 1.0), .4), (shot(r, "22_Pistol", i, .06), .5), (semis(hit, r.uniform(-4, 1)), .9), (clunk(r, 1500, .06, .03), .3),
            (scatter(r, chips, .5, 7, (.12, 1), (-2, 6), 2), .5), (crackle(r, .35, [160, 10], 1500, 9000), .18, .01))
    return verb(sat(x, 1.6), "tunnel", .05)


@sfx("rivet_impact_metal", 5, push=3, dist=35, note="Bright strike, plate ring.")
def rivet_impact_metal(r, i):
    base = r.uniform(480, 900)
    p = plate(r, base, 26)
    ringing = norm(modes(.8, p, .5 * (base / p) ** .7, (base / p) ** .45, r, .006))
    hit = [src(METAL + "metal_hit_02"), src(METAL + "metal_hit_04"), src(METAL + "metal_hit_05"),
           src("75-cc0-breaking-falling-hit-sfx/bfh1_metal_hit_03"), src("80-cc0-rpg-sfx/metal_02")][i]
    pan_ = src("metal-impact-sounds/clink3")
    x = mix((thump(r, 400, 150, .06, .05, .008, 1.2), .4), (shot(r, "22_Pistol", i, .05), .4), (hit, .9), (ringing, .4), (semis(pan_, r.uniform(-3, 3)), .35),
            (crackle(r, .2, [120, 5], 4000, 12000), .12, .005))
    return verb(sat(x, 1.5), "metal", .06)


@sfx("rivet_impact_flesh", 5, push=3, dist=20, note="Wet punch with a small splat.")
def rivet_impact_flesh(r, i):
    wet = src("8-wet-squish-slurp-impacts/impsplat_impactsplat0{}".format([1, 2, 6, 7, 8][i]) + ".mp3", 0, .5)
    slap = pick(r, "25-cc0-mud-sfx/mud_{:02}", 4, 5, 6, 8, 12, 13)
    x = mix((thump(r, 190, 70, .12, .1, .014, .8), 1), (wet, .7, .004), (semis(slap, r.uniform(-4, 0)), .7),
            (semis(pick(r, "fleshy-bone-breaksnap-sfx/Wet_Break_{}", 2, 3, 6, 8), r.uniform(-2, 3))[:n_(.25)], .3))
    x = sat(x, 1.8)
    return fade(x * decay(len(x) / SR + .001, .55)[:len(x)], .0005, .06)


@sfx("rivet_reload", 2, push=2, dist=15, note="1.6 s: 0.08 release, 0.18 strip slides out, 0.62 fresh strip in, 0.86 seats, 1.05 pressurise, 1.38 bolt.")
def rivet_reload(r, i):
    j = lambda: r.uniform(-.008, .008)
    slide = lambda up, s: norm(sweep(white(s, r), [900, 2600] if up else [2400, 800], 2.5, "band") * env(s, (0, 0), (s * .3, 1), (s, 0)) * (1 + .6 * np.sign(sine(np.full(n_(s), 95.)))))
    rattle = scatter(r, [src("50-rpg-sound-effects/OGG_metalClick"), src(METAL + "tools_03"), src(METAL + "metal_spring_02")], .25, 6, (0, 1), (-1, 5), 1)
    x = mix((src("mechanical-sounds/lightclunk1"), .55, .06), (tick(r, 2600), .5, .08), (slide(False, .2), .28, .18 + j()),
            (src("50-rpg-sound-effects/OGG_metalLatch"), .35, .36 + j()), (rattle, .3, .44), (slide(True, .18), .3, .66 + j()),
            (clunk(r, 480, .18, .1), .9, .86), (src("mechanical-sounds/lightclunk2"), .7, .85),
            (norm(bp(white(.3, r), 2500, 10000) * env(.3, (0, 0), (.05, 1), (.2, .6), (.3, 0))), .16, 1.05),
            (norm(sweep(white(.3, r), [500, 1900], 5, "band") * env(.3, (0, 0), (.25, 1), (.3, 0))), .12, 1.05),
            (src("mechanical-sounds/squeakyclick1"), .3, 1.27), (clunk(r, 700, .12, .07, .8), .85, 1.38),
            (src(METAL + "lock_open_01")[:n_(.2)], .3, 1.37), (air(r, .12, 3000, 11000, .07), .2, 1.41), sec=1.6)
    return verb(x, "metal", .035, tail=False)


@sfx("rivet_empty", 3, dist=12, vol=-6, note="Dry valve click, no pressure.")
def rivet_empty(r, i):
    return mix((tick(r, r.uniform(2100, 2500)), .8), (clunk(r, 760, .08, .04), .55, .012), (air(r, .1, 3000, 9000, .06), .12, .02),
               (src("mechanical-sounds/squeakyclick1")[:n_(.12)], .3))


# ---- breacher

@sfx("breacher_fire", 4, push=7, dist=110, note="Two-shot mining gun. Longest and heaviest weapon sound, about 2 s with its tail.")
def breacher_fire(r, i):
    a = semis(shot(r, "Unkown", i, .7), r.uniform(-4, -3))
    b = semis(shot(r, "Black_Powder", i + 1, .5), r.uniform(-2, -1))
    big = semis(src("25-cc0-bang-firework-sfx/cannon_0{}".format([1, 2, 4, 5][i])), -4)
    crk = src("25-cc0-bang-firework-sfx/cannon_03")
    sub = sat(thump(r, 130, r.uniform(38, 42), .6, .45, .05), 2.2)
    blast = sat(sweep(white(.6, r), [(0, 12000), (.2, 3800), (1, 420)], .7) * decay(.6, .5, .0006), 3.2)
    x = mix((hp(a, 40), 1.0), (b, .8, .002), (big, .7, .004), (sub, .75), (blast, 1.0), (crk, .7), (clunk(r, 210, .3, .16), .45, .012),
            (src(METAL + "metal_slam_01"), .3, .05))
    x = sat(x, 2.2)
    grit = scatter(r, [src(f"75-cc0-breaking-falling-hit-sfx/bfh1_rock_falling_0{k}") for k in (4, 6, 7, 8)], 1.1, 12, (.2, 1), (-4, 2), 2)
    x = mix((x, 1), (grit, .1, .15))
    far = src("gunshot-sounds/sounds_mosin", [.4, 3.55, 5.95, 8.85][i], [2.4, 5.6, 7.9, 10.8][i], None)
    x = mix((verb(eq(x, 2600, 3, .7), "tunnel", .2), 1), (far * decay(len(far) / SR + .001, 1.6)[:len(far)], .3, .01), (verb(x, "hall", 1, 0), .07))
    return fade(x[:n_(2.6)], .0003, .8)


@sfx("breacher_reload", 2, push=2, dist=18, note="2.4 s: 0.10 breaks open, 0.35 shells out, 0.95 and 1.40 shells in, 1.95 snaps shut.")
def breacher_reload(r, i):
    drop = lambda: semis(src(WS + r.choice(["metal_drop", "metal_drop_2", "metal_drop_3"])), r.uniform(-9, -6))
    shell = lambda: mix((norm(sweep(white(.14, r), [700, 1500], 2, "band") * env(.14, (0, 0), (.1, 1), (.14, 0))), .3),
                        (clunk(r, r.uniform(330, 380), .14, .07, .3), .8, .11), (src("mechanical-sounds/lightclunk2"), .45, .1))
    x = mix((src("100-cc0-sfx/switch_01"), .6, .08), (clunk(r, 240, .25, .14), .9, .12), (src("chain-winch-sounds/winch_-_Marker__7", 0, .2), .15, .16),
            (drop(), .2, .42), (drop(), .16, .53), (air(r, .3, 900, 6000, .25), .14, .2), (shell(), .7, .85), (shell(), .75, 1.30),
            (src("mechanical-sounds/squeakyclick2")[:n_(.25)], .2, 1.72), (clunk(r, 200, .35, .17, .7), 1.1, 1.95), (src(METAL + "metal_slam_01"), .7, 1.94),
            (src(METAL + "metal_close_01")[:n_(.4)], .25, 1.96), sec=2.4)
    return verb(x, "metal", .04, tail=False)


@sfx("breacher_empty", 3, dist=12, vol=-5, note="Heavy hammer falls on nothing.")
def breacher_empty(r, i):
    return mix((clunk(r, r.uniform(300, 340), .16, .08), .9), (tick(r, 1700, .04), .5, .003), (src("mechanical-sounds/lightclunk1"), .5, .002), (tick(r, 2600), .2, .06))


# ---- arc lance

def arc(r, sec, energy, loop=False):
    """Discharge: an irregular mains growl tearing itself apart, with spits. energy is a curve from 0 to 1."""
    n = n_(sec)
    e = curve(energy, n)
    f = 98 * (1 + (drift(n, 9, r, -.03, .03, loop)))
    ph = np.cumsum(f) / SR
    if loop:
        ph *= round(ph[-1]) / ph[-1]
    saw = 2 * (ph % 1) - 1
    gate = np.clip(lp(np.abs(r.normal(0, 1, n)), 60, 1) * drift(n, 23, r, 0, 2.2, loop), 0, 1.6)
    buzz = sat(saw * (.5 + gate) + .6 * np.sign(np.sin(TAU * ph * 2 + 5 * drift(n, 14, r, loop=loop))) * gate, 2.5)
    buzz = hp(eq(eq(buzz, 1300, 9, 1.2), 3100, 8, 1.4), 220)
    fizz = bp(r.normal(0, .3, n), 3000, 14000) * (.25 + gate ** 2) * (1 - .7 * ((ph * 2) % 1))
    spit = crackle(r, sec, [90 * v + 4 for v in np.interp(np.linspace(0, 1, 40), np.linspace(0, 1, n), e)], 900, 12000, 2.2, .002)
    return (norm(lp(buzz, 9000)) * .5 + fizz * .45 + spit * .75) * e


@sfx("arc_start", 3, push=3, dist=40, note="0.5 s, flows into arc_loop.")
def arc_start(r, i):
    x = mix((arc(r, .5, [(0, .2), (.12, 1.2), (1, .85)]), 1), (shot(r, "22_Magnum", i, .1), .7), (thump(r, 220, 60, .15, .12), .35),
            (src("electricity-game-sound-pack/groundhit"), .4), sec=.5)
    return fade(sat(x, 1.6), .0005, .04)


@sfx("arc_loop", 1, loop=True, dist=40, vol=-2, note="3 s loop while the beam is on.")
def arc_loop(r, i):
    x = arc(r, 4, 1.0)
    crk = np.tile(src("electricity-game-sound-pack/crackleelectricityloop", trim=None), 20)[:n_(4)]
    return sat(seam(x + .3 * crk + .25 * hp(np.tile(src("electric-buzz/buzz_0", .1, 1.0), 6)[:n_(4)], 200), 3, .5), 1.4)


@sfx("arc_stop", 3, dist=35, vol=-2, note="Collapse and a few late sparks.")
def arc_stop(r, i):
    x = arc(r, .9, [(0, 1), (.08, .7), (.2, .12), (1, 0)])
    return mix((x, 1), (sine([190, 60], .3) * decay(.3, .2), .35), (crackle(r, .8, [50, 3], 1500, 9000), .4, .06), (air(r, .5, 1500, 7000, .4), .16, .04))


@sfx("arc_overheat", 2, push=3, dist=40, note="Breaker trips, venting steam, ticking metal. 2.2 s.")
def arc_overheat(r, i):
    steam = src(f"steam-release-sounds/steam_hisses_-_Marker__{2 + i}")
    hot = scatter(r, [tick(r, f, .05, .03) for f in (1900, 2500, 3300)], 1.6, 14, (.1, 1), (-3, 3), 1.5, .5)
    return mix((arc(r, .4, [(0, 1.2), (.4, 1), (1, 0)]), .9), (src("sfx-circuit-breaker/switch_off")[:n_(.5)], .8, .12), (clunk(r, 300, .3, .15), .8, .14),
               (lp(steam, 9000), .5, .2), (sweep(white(1.7, r), [3000, 500], 1.2, "band") * env(1.7, (0, 0), (.04, 1), (1.7, 0), shape=1.6), .6, .18), (hot, .35, .6))


# ---- spanner, flares, grapple

@sfx("spanner_swing", 4, dist=10, vol=-6, note="0.3 s; the strike should land at 0.16 s.")
def spanner_swing(r, i):
    return mix((whoosh(r, .3, (260, r.uniform(1200, 1500), 380), .5, 1.5), 1), (lp(whoosh(r, .3, (90, 260, 100), .5, 1.2, 0), 500), .7),
               (src("80-cc0-creture-sfx-2/attack_05"), .12, .1))


@sfx("spanner_hit_flesh", 4, push=4, dist=20, note="Thud, crunch and squelch.")
def spanner_hit_flesh(r, i):
    towel = src("100-cc0-sfx-2/sfx100v2_hit_0{}".format(1 + i % 2))
    return sat(mix((thump(r, 150, 52, .22, .2, .02, .6), 1), (towel, .7), (semis(src(f"fleshy-bone-breaksnap-sfx/Wet_Break_{[1, 4, 7, 9][i]}"), -3), .6, .003),
                   (semis(src(f"squish-sounds-effects/squish_0{[2, 3, 4, 6][i]}"), -4), .4, .02), (lp(clunk(r, 900, .1, .05), 3000), .12)), 1.8)


@sfx("spanner_hit_metal", 4, push=3, dist=40, note="Steel on steel; clangs.")
def spanner_hit_metal(r, i):
    base = r.uniform(330, 520)
    p = plate(r, base, 26)
    x = mix((thump(r, 300, 110, .1, .08, .01, 1), .8), (norm(modes(1.2, p, .75 * (base / p) ** .7, (base / p) ** .5, r, .006)), .5),
            (src(METAL + f"hammer_0{1 + i}"), .6), (src("75-cc0-breaking-falling-hit-sfx/bfh1_metal_hit_0{}".format([2, 3, 4, 6][i])), .7))
    return verb(sat(x, 1.5), "metal", .07)


@sfx("spanner_hit_rock", 4, push=3, dist=30, note="Dull chip.")
def spanner_hit_rock(r, i):
    x = mix((thump(r, 210, 80, .12, .1, .014, .8), .9), (semis(src("75-cc0-breaking-falling-hit-sfx/bfh1_rock_hit_01"), r.uniform(-4, 0)), .8),
            (src(METAL + f"hammer_0{1 + i}"), .3), (semis(src("breaking-rock/rock_break_0"), r.uniform(1, 5)), .5),
            (scatter(r, [src(f"75-cc0-breaking-falling-hit-sfx/bfh1_rock_falling_0{k}") for k in (4, 7, 8)], .4, 4, (.2, 1), (0, 5), 2), .35))
    return verb(sat(x, 1.5), "tunnel", .05)


def flare_fire(r, sec):
    """Burning magnesium: hiss that tears and spits."""
    n = n_(sec)
    a = bp(r.normal(0, .3, n), 1400, 9500) * drift(n, 26, r, .45, 1.1)
    b = bp(r.normal(0, .3, n), 180, 700) * drift(n, 12, r, .2, 1.4)
    return norm(a) * .55 + norm(b) * .5 + crackle(r, sec, 26, 900, 7000, 4) * .5


@sfx("flare_strike", 3, push=3, dist=30, note="Cap scrape, ignition at 0.18 s, settles into flare_loop.")
def flare_strike(r, i):
    scrape = norm(bp(white(.16, r), 2500, 9000) * env(.16, (0, 0), (.1, 1), (.16, .2)) * (1 + .5 * drift(n_(.16), 200, r)))
    burst = flare_fire(r, 1.5) * env(1.5, (0, 0), (.03, 1.5), (.25, .9), (1.0, .5), (1.5, 0))
    return mix((scrape, .5), (src("80-cc0-rpg-sfx/spell_fire_0{}".format([1, 2, 6][i])), .6, .15), (burst, .8, .18), (thump(r, 130, 50, .3, .25, .04), .6, .18))


@sfx("flare_loop", 1, loop=True, dist=18, vol=-10, note="4 s loop.")
def flare_loop(r, i):
    fire = src("fireplace-sound-loop/fire", 3, 8.5, None)
    return seam(flare_fire(r, 5) + .35 * norm(hp(fire, 300))[:n_(5)], 4, .8)


@sfx("grapple_fire", 3, push=4, dist=45, note="Gas launch, cable singing out.")
def grapple_fire(r, i):
    reel = norm(sweep(white(.6, r), [2600, 5200, 3600], 4, "band")) * (1 + np.sin(TAU * np.cumsum(curve([70, 130, 60], n_(.6))) / SR)) * env(.6, (0, 0), (.05, 1), (.6, 0))
    x = mix((sat(thump(r, 240, 70, .16, .14, .02, .8), 2.4), .6), (shot(r, "22_Pistol", i + 1, .12), .9), (air(r, .45, 900, 9000, .45), .8), (norm(reel), .22, .04),
            (src("chain-winch-sounds/winch_-_Marker__{}".format([3, 5, 7][i]), 0, .5), .14, .06), (clunk(r, 520, .12, .07), .4, .02))
    return verb(sat(x, 1.5), "tunnel", .07)


@sfx("grapple_hit", 3, push=3, dist=40, note="Claw bites and the cable snaps taut.")
def grapple_hit(r, i):
    twang = norm(modes(.7, [118, 238, 361, 489, 622, 760], [.6, .5, .4, .3, .22, .2], [1, .8, .6, .5, .35, .25], r, .01))
    twang = sweep(twang, [4000, 700], 1)
    x = mix((clunk(r, 380, .25, .13, .8), 1), (src(METAL + "metal_hit_0{}".format([1, 3, 4][i])), .7), (src(METAL + "tools_{:02}".format([2, 5, 9][i])), .4, .03),
            (twang, .4, .05), (src("80-cc0-rpg-sfx/chain_01"), .15, .08))
    return verb(eq(sat(x, 1.5), 8177, -20, 9), "tunnel", .08)


@sfx("grapple_reel", 1, loop=True, dist=30, vol=-6, note="1.6 s loop: motor and pawl. 20 clicks per second.")
def grapple_reel(r, i):
    n = n_(1.6)
    clicks = np.zeros(n + SR)
    for k in range(32):
        c = mix((tick(r, r.uniform(1900, 2300), .04, .02), .7), (clunk(r, 520, .06, .03), .6))
        a = int(k * n / 32 + 500 + r.normal(0, 25)) % n
        clicks[a:a + len(c)] += c * r.uniform(.6, 1)
    t = np.arange(n) / n
    whine = sum(np.sin(TAU * k * t + p) * g for k, g, p in ((144, .8, 0), (288, .5, 1), (433, .4, 2), (576, .25, .4), (866, .16, 3), (1010, .1, 1)))
    grind = seam(bp(colour(2.2, r, -1), 200, 3000), 1.6, .4)
    x = wrap(clicks, n) * .8 + lp(np.tile(sat(whine * (1 + .3 * np.sin(TAU * 32 * t)), 1.5), 2), 2500)[n:] * .3 + grind * .7
    return x


@sfx("injector", 2, dist=8, vol=-4, note="1.1 s: cap, needle at 0.25 s, spring and hiss, breath of relief not included.")
def injector(r, i):
    glug = sweep(white(.35, r), [600, 1500], 5, "band") * (1 + .8 * np.sin(TAU * np.cumsum(curve([22, 34], n_(.35))) / SR)) * env(.35, (0, 0), (.05, 1), (.35, 0))
    return mix((tick(r, 3400), .4), (src("100-cc0-sfx/switch_01"), .4, .0), (clunk(r, 900, .08, .04), .7, .24), (src("80-cc0-creature-sfx/spit_01")[:n_(.1)], .15, .25),
               (air(r, .5, 2500, 11000, .45), .45, .26), (norm(glug), .35, .32), (tick(r, 2300), .3, .82), (src("mechanical-sounds/lightclunk2"), .3, .84), sec=1.1)


@sfx("weapon_switch", 4, dist=8, vol=-8, note="Cloth, strap and catch. 0.45 s.")
def weapon_switch(r, i):
    return mix((src(f"50-rpg-sound-effects/OGG_cloth{[2, 4, 2, 4][i]}"), .6), (src("50-rpg-sound-effects/OGG_beltHandle{}".format(1 + i % 2)), .3, .04),
               (src("50-rpg-sound-effects/OGG_metalLatch"), .5, .2), (clunk(r, r.uniform(560, 760), .12, .06), .6, .21), (src(METAL + f"tools_0{[6, 7, 8, 9][i]}")[:n_(.2)], .2, .1), sec=.45)


# ---- player

@sfx("dash", 3, dist=10, vol=-6, note="Boots push off, air rushes past.")
def dash(r, i):
    return mix((whoosh(r, .42, (180, 900, 220), .3, 1.0, .45), 1), (src(f"50-rpg-sound-effects/OGG_cloth{[1, 3, 4][i]}"), .5), (thump(r, 120, 50, .14, .12, .02, .3), .6),
               (src("80-cc0-creature-sfx/breath"), .12, .05))


@sfx("jump", 3, dist=10, vol=-10, note="Boot scuff and kit.")
def jump(r, i):
    return mix((src("fantozzis-footsteps-grasssand-stone/ogg_Fantozzi-StoneL{}".format(1 + i)), .6), (src(f"50-rpg-sound-effects/OGG_cloth{[4, 2, 1][i]}"), .6, .02),
               (src("50-rpg-sound-effects/OGG_handleSmallLeather"), .35, .05), (whoosh(r, .22, (200, 600, 200), .4, .9), .25))


@sfx("land", 3, push=3, dist=15, vol=-5, note="Two boots, knees and kit.")
def land(r, i):
    b = [src(f"50-rpg-sound-effects/OGG_footstep0{k}") for k in (4, 5, 7, 8)]
    return sat(mix((thump(r, 110, 46, .22, .2, .02, .4), 1), (semis(b[i], -4), .9), (semis(b[(i + 1) % 4], -3), .8, .024),
                   (src("50-rpg-sound-effects/OGG_dropLeather"), .5, .03), (src("50-rpg-sound-effects/OGG_clothBelt"), .16, .06),
                   (src("fantozzis-footsteps-grasssand-stone/ogg_Fantozzi-StoneR{}".format(1 + i)), .4)), 1.5)


@sfx("hit_marker", 3, dist=0, vol=-12, note="Dry tick, 60 ms, not positional.")
def hit_marker(r, i):
    return mix((tick(r, r.uniform(1750, 1850), .05, .03), .8), (thump(r, 420, 190, .05, .05, .008), .7), (hp(white(.02, r), 4000) * decay(.02, .01), .3))


@sfx("crit_marker", 3, dist=0, vol=-9, note="Crunch with a bright edge, 180 ms.")
def crit_marker(r, i):
    b = src("fleshy-bone-breaksnap-sfx/Wet_Break_{}".format([5, 8, 10][i]))
    return mix((tick(r, 1800, .06, .04), .7), (thump(r, 330, 90, .12, .11, .012), .9), (fade(hp(b[np.argmax(np.abs(b)) - 300:][:n_(.15)], 700), .001, .08), .7),
               (modes(.18, [2430, 3660, 4890], [.12, .1, .08], [.5, .4, .25]), .3, .012))


def breath_noise(r, sec, shape, centres=(560, 1350, 2600, 3800), bright=1.0):
    """Air through a throat, with no voice and so no fixed gender."""
    x = r.normal(0, .3, n_(sec)) * env(sec, *shape)
    return norm(formants(x, centres, (180, 240, 360, 600), (1, .8 * bright, .55 * bright, .3 * bright)) + .1 * hp(x, 3000) * bright)


@sfx("player_hurt", 5, push=4, dist=0, vol=-2, note="Body blow and knocked-out breath. No voice, so no gender; layer a voice line if wanted.")
def player_hurt(r, i):
    gasp = breath_noise(r, .32, [(0, 0), (.02, 1), (.1, .5), (.32, 0)], (620 * r.uniform(.9, 1.1), 1300, 2500, 3700))
    x = mix((thump(r, 170, 55, .22, .19, .018, .5), 1), (src("100-cc0-sfx/hit_0{}".format([1, 2, 3, 4, 3][i])), .7), (semis(pick(r, "25-cc0-mud-sfx/mud_{:02}", 5, 6, 8, 12), -4), .45),
            (gasp, .4, .03), (src("50-rpg-sound-effects/OGG_cloth4"), .3, .02))
    return sat(x, 1.8)


@sfx("player_death", 2, push=2, dist=0, note="3.8 s: blow, collapse, last breath, two failing heartbeats.")
def player_death(r, i):
    beat = lambda g: mix((thump(r, 75, 42, .3, .3, .03), g), (thump(r, 90, 50, .25, .22, .02), g * .7, .26))
    out = breath_noise(r, 1.7, [(0, 0), (.1, .7), (.5, .8), (1.7, 0)], ((700, 420), (1300, 950), 2400, 3500), .6)
    x = mix((player_hurt(r, i), 1), (semis(src("50-rpg-sound-effects/OGG_dropLeather"), -5), .8, .55), (thump(r, 100, 40, .4, .3, .03), .9, .56),
            (semis(src("80-cc0-rpg-sfx/misc_02"), -2), .4, .62), (src("100-cc0-metal-and-wood-sfx/metal_falling_01"), .12, .8), (out, .3, 1.0),
            (beat(.75), 1, 1.5), (beat(.45), 1, 2.7), (lp(colour(3.6, r, -2), 160) * env(3.6, (0, 0), (1.4, 1), (3.6, 0)), .3, .2))
    return verb(x, "tunnel", .1)


@sfx("low_health", 1, loop=True, dist=0, vol=-8, note="1.8 s loop holding two quick heartbeats (67 bpm) heard from inside the chest.")
def low_health(r, i):
    n = n_(1.8)
    x = np.zeros(n + SR)
    for k, g in ((0, 1), (.9, .93)):
        for d, f, a in ((0, 62, 1), (.21, 78, .72)):
            b = mix((thump(r, f * 1.6, f * .68, .3, .26, .02), 1), (bp(white(.1, r), 90, 420) * decay(.1, .06, .004), .8), (thump(r, f * 3, f * 1.9, .12, .1, .02), .22))
            j = n_(k + d + .02)
            x[j:j + len(b)] += b * g * a
    return lp(sat(wrap(x, n), 1.4), 900) + .02 * seam(lp(colour(3, r, -1), 500), 1.8, .5)
