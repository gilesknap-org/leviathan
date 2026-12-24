"""Creature voices. Each species has its own register, so that a player can tell them apart with eyes shut:

skitter  2-9 kHz dry ticks and stridulation      host    90-600 Hz human throat, wet rattle, behind a mask
spitter  bubbles and gas, 60-500 Hz              stalker silence, single hard clicks, thin breath, 1-5 kHz scream
warden   clear gliding tones on D, stone plates  foreman diesel, chain and a voice through a blown speaker
brood    under 150 Hz, many throats at once
"""
import numpy as np

from dsp import *
from weapons import breath_noise, clunk, tick

C1, C2 = "80-cc0-creature-sfx/", "80-cc0-creture-sfx-2/"
BEAST = "monster-or-beast-sounds/Monsters_or_Beasts_"
BONE = "fleshy-bone-breaksnap-sfx/Wet_Break_"
SPLAT = "8-wet-squish-slurp-impacts/impsplat_impactsplat0"
CRUNCH = "5-break-crunch-impacts/impcrunch_impactcrunch0"
MOAN = "ghost-monster-voice-moaning-growling/wav_qubodup-GhostMoan0"
SNARL = "monster-snarls/"
GROWL = "16-monster-growls/monster."
SLIME = "10-slimewater-monsterwater/slime."


def splat(k):
    return src(f"{SPLAT}{k}.mp3")


def wet(r, k=None, s=0.0):
    """A small moist sound."""
    sets = [SLIME + "2", SLIME + "3", SLIME + "5", SLIME + "7", SLIME + "8", C2 + "slime_01", C2 + "slime_04", C2 + "slime_05", C1 + "eat_01", C1 + "spit_02"]
    return semis(src(sets[(r.integers(len(sets)) if k is None else k) % len(sets)]), s + r.uniform(-1.5, 1.5))


def throat(r, sec, f0, vowel, rough=.3, breath=.25, sub=0.0, tight=.55, amp=((0, 0), (.08, 1), (.7, .8), (1, 0)), wide=1.0):
    """A voice: folds into moving formants. f0 and each formant may be curves."""
    n = n_(sec)
    f = curve(f0, n) * (1 + drift(n, 7, r, -.03, .03))
    g = glottis(f, r, rough, breath, sub, tight)
    x = formants(g, vowel, [90 * wide, 120 * wide, 190 * wide, 260 * wide][:len(vowel)], [1, .75, .45, .28][:len(vowel)])
    return norm(x * curve(amp, n))


def gurgle(r, x, rate_=18, depth=.8):
    """Air dragged through fluid: each bubble chops the sound."""
    n = len(x)
    m = np.clip(drift(n, rate_ * 2, r, -.3, 1.3), 0, 1)
    return x * (1 - depth + depth * m)


def wrapper(x, drive=1.5, cut=15000):
    return lp(sat(norm(x), drive), cut, 1)


# ---------------------------------------------------------------- skitter: dry, quick, many legs

BUGS = [C1 + "alien_03", BEAST + "Dieing_pixie", "insect-sounds/insect0", C1 + "alien_05", C2 + "attack_03", C2 + "bug_13", "insect-sounds/insect5", C2 + "misc_17"]


def bug(r, k, s=0.0, sec=.9):
    """Recorded squeals and rasps, lowered to dog size."""
    return fade(semis(src(BUGS[k % len(BUGS)]), s + r.uniform(-1, 1))[:n_(sec)], .002, .08)


LEG = [f"100-cc0-metal-and-wood-sfx/wood_cracking_0{k}" for k in (1, 2, 3, 4)]


def leg(r, bright=0.0):
    """One hooked foot on a hard floor: 12 ms."""
    x = fade(src(LEG[r.integers(4)])[:n_(.05)], .0003, .03)
    return norm(hp(semis(x, r.uniform(1, 7) + bright), 900))


def patter(r, sec, per_s, amp=None):
    """Eight legs: clustered ticks with an uneven gallop."""
    out = np.zeros(n_(sec) + SR)
    t = 0.0
    while t < sec:
        for k in range(r.integers(2, 5)):
            i = n_(t + k * r.uniform(.012, .028))
            c = leg(r) * r.uniform(.35, 1) * (1 if amp is None else np.interp(t / sec, np.linspace(0, 1, len(amp)), amp))
            out[i:i + len(c)] += c[:len(out) - i]
        t += r.normal(1, .2) / per_s
    return out[:n_(sec)]


def chitter(r, sec, rate_=(38, 55), centre=4200, amp=((0, 0), (.1, 1), (.8, .7), (1, 0))):
    """Stridulation: a rasp drawn across teeth, in bursts, on a resonant shell."""
    n = n_(sec)
    ph = np.cumsum(curve(rate_, n) * (1 + drift(n, 11, r, -.15, .15))) / SR
    teeth = np.exp(-((ph % 1) * 7)) * (.55 + .45 * np.repeat(r.random(int(ph[-1]) + 2), 1)[ph.astype(int)])
    x = r.normal(0, 1, n) * teeth
    y = sum(bp(x, f * .9, f * 1.12) * g for f, g in ((centre, 1), (centre * 1.63, .7), (centre * .57, .5), (centre * 2.4, .4)))
    return norm(y * curve(amp, n) * np.clip(drift(n, 9, r, .1, 1.4), 0, 1))


def shriek(r, sec, f0, amp=((0, 0), (.05, 1), (.6, .8), (1, 0))):
    """Small animal scream: a voice pushed past breaking, more tear than tone."""
    n = n_(sec)
    f = curve(f0, n) * (1 + drift(n, 16, r, -.06, .06)) * (1 + .09 * lp(r.normal(0, 6, n), 90, 1))
    g = glottis(f, r, 1.0, 1.1, curve([.2, .6, .4], n), .4)
    k = r.uniform(.9, 1.1)
    x = formants(g, [1500 * k, 2900 * k, 4300 * k, 6100], [420, 560, 760, 900], [.7, 1, .9, .6])
    x *= 1 + .7 * lp(r.normal(0, 5, n), 70, 1)
    return norm(sat(norm(x), 1.8) * curve(amp, n))


@sfx("skitter_idle", 5, dist=18, vol=-8, note="Ticks, a short rasp, wet mouthparts.")
def skitter_idle(r, i):
    s = r.uniform(.9, 1.4)
    return mix((patter(r, s, 5, [1, .3, .8, 0]), .5), (chitter(r, .45, (30, 44), 3600), .55, r.uniform(.1, .35)), (hp(wet(r, i, 5), 500), .35, r.uniform(.3, .6)),
               (semis(src(C1 + f"bug_0{1 + i % 4}"), -3), .3, .5))


@sfx("skitter_alert", 4, push=3, dist=35, note="Rising rasp and a squeal: it has seen you.")
def skitter_alert(r, i):
    return wrapper(mix((chitter(r, .7, (35, 90), 3900, ((0, 0), (.6, 1), (1, .2))), .8), (semis(src("insect-or-alien-scream-short/insectoralienshort_0"), r.uniform(-4, -2))[:n_(.8)], .5, .22), (bug(r, i, -3), .8, .25),
                       (shriek(r, .4, [700, 1300, 900]), .25, .28), (patter(r, .8, 11), .4)), 1.7)


@sfx("skitter_attack", 5, push=3, dist=30, note="Bite: snap at 0.12 s with a squealed hiss.")
def skitter_attack(r, i):
    v = seg("tiny-vicious-creature/tiny-vicious-creature_0", [6, 7, 8, 9, 10][i])
    return wrapper(mix((semis(fade(v[:n_(.5)], .002, .2), -4), .8), (shriek(r, .3, [1300, 1700, 800]), .2), (bug(r, i + 2, -4, .4), .45), (src(BONE + str([8, 3, 10, 5, 6][i]))[:n_(.3)], .5, .12),
                       (hp(wet(r, i, 2), 300), .4, .14), (chitter(r, .35, (70, 40), 4600), .4, .05)), 1.8)


@sfx("skitter_hurt", 5, push=3, dist=25, note="Yelp and cracked shell.")
def skitter_hurt(r, i):
    rat = src("squeaky-rat/qubodupSqueakyRat_qubodupSqueakyRat" + ["Pain", "Attack", "Death"][i % 3])
    return wrapper(mix((semis(rat, r.uniform(-8, -5)), .7), (shriek(r, .22, [1500, 900]), .25), (bug(r, i + 1, -2, .3), .6), (src(BONE + str([2, 4, 6, 9, 10][i]))[:n_(.25)], .5), (wet(r, i, 3), .3, .03)), 1.8)


@sfx("skitter_death", 4, push=3, dist=30, note="Squeal running down, legs curling, burst of fluid.")
def skitter_death(r, i):
    s = bend(src("insect-or-alien-scream/insectoralien"), np.array([.95, .85, .8, .7]) * r.uniform(.9, 1.1))
    return wrapper(mix((s, .35), (bug(r, [1, 0, 7, 2][i], -4, 1.1), .9), (bug(r, i + 4, -6, .8), .5, .25), (shriek(r, .6, [1300, 1000, 700], ((0, 0), (.04, 1), (1, 0))), .2), (splat([1, 6, 8, 2][i]), .55, .02), (src(CRUNCH + "123"[i % 3] + ".mp3"), .45),
                       (patter(r, .9, 9, [.2, 1, .7, .1]), .45, .45), (chitter(r, .6, (50, 12), 3200), .4, .6)), 1.8)


@sfx("skitter_footstep", 6, push=2, dist=14, vol=-12, note="One quick cluster of legs, 0.1 s; play per stride.")
def skitter_footstep(r, i):
    return mix(*[(leg(r), r.uniform(.4, 1), k * r.uniform(.016, .03)) for k in range(3 + i % 2)], (thump(r, 260, 140, .04, .03, .01), .25))


@sfx("skitter_leap", 4, push=3, dist=35, note="The tell. Legs lock with a crack, 0.35 s rising rasp, then a shriek as it flies.")
def skitter_leap(r, i):
    return wrapper(mix((src(BONE + str([5, 8, 10, 3][i]))[:n_(.2)], .6), (chitter(r, .4, (28, 120), 3500, ((0, .2), (.9, 1), (1, 0))), .8), (patter(r, .35, 18), .4),
                       (semis(seg("tiny-vicious-creature/tiny-vicious-creature_0", 9 + i), -2)[:n_(.6)], .85, .36), (shriek(r, .5, [900, 1900, 1100]), .2, .36), (bug(r, [0, 4, 1, 6][i], -2, .7), .7, .36),
                       (whoosh(r, .5, (400, 1500, 500), .4), .4, .36)), 1.8)


@sfx("skitter_swarm", 1, loop=True, dist=45, vol=-6, note="6 s loop: dozens of them behind a wall.")
def skitter_swarm(r, i):
    s = 7.5
    x = sum(patter(r, s, r.uniform(6, 11)) * r.uniform(.2, 1) for _ in range(9))
    y = sum(fit(np.concatenate([np.pad(chitter(r, r.uniform(.3, .9), tuple(r.uniform(28, 70, 2)), r.uniform(2800, 5200)), (0, n_(r.uniform(.1, .9)))) for _ in range(9)]), n_(s)) * r.uniform(.2, .8) for _ in range(6))
    squeaks = 2 * scatter(r, [bug(r, k, -4) for k in range(8)], s, 26, (0, .9), (-5, 2), 1.5, 0)
    return seam(lp(norm(x) * .7 + norm(y) * .3 + squeaks * .3, 9000, 1), 6, 1.2)


# ---------------------------------------------------------------- host: a dead man's throat, worked by something else

def rattle(r, sec, amp=((0, 0), (.2, 1), (.7, .7), (1, 0)), f=26):
    """Death rattle: single slack pulses through fluid."""
    n = n_(sec)
    g = glottis(curve([f, f * 1.35, f * .8], n) * (1 + drift(n, 9, r, -.25, .25)), r, 1.4, .5, .3, .3)
    x = formants(g, [430, 1050, 2300, 3300], [110, 170, 260, 350], [1, .8, .5, .3])
    return norm(gurgle(r, x, 16, .6) * curve(amp, n))


def mask(x):
    """Speaking inside a rubber respirator."""
    return norm(eq(eq(lp(x, 5200), 780, 5, 1.6), 2300, 4, 2) + .25 * verb(x, "flesh", 1, 0)[:len(x)])


def groan(r, sec, pitch, open_=1.0, rough=.45):
    """pitch: list of Hz along the groan."""
    v = [(350 * open_, 560 * open_, 420), (900, 1150, 850), 2350, 3200]
    return throat(r, sec, pitch, v, rough, .3, curve([0, .45, .2], n_(sec)), .6, ((0, 0), (.18, 1), (.65, .75), (1, 0)))


HOSTS = [GROWL + "8", SNARL + "monster-snarl-5", GROWL + "10", BEAST + "Beast_Growl_1", GROWL + "14"]


@sfx("host_idle", 5, dist=22, vol=-6, note="Slow breath through a mask, rattle, half a word that never forms.")
def host_idle(r, i):
    s = r.uniform(1.7, 2.3)
    breath = breath_noise(r, s, [(0, 0), (s * .35, .8), (s * .45, .1), (s * .6, .6), (s, 0)], (480, 1150, 2400, 3500), .7)
    return wrapper(mask(mix((groan(r, s, [r.uniform(88, 105), 118, 82], .9), .7), (breath, .4), (rattle(r, s * .8), .55, .2), (lp(semis(seg(HOSTS[i], 1), -4), 2500)[:n_(1.6)], .3, .3))), 1.4, 8000)


@sfx("host_alert", 4, push=3, dist=40, note="Breath catches, then a hoarse cry. It starts to run after this.")
def host_alert(r, i):
    gasp = breath_noise(r, .3, [(0, 0), (.25, 1), (.3, 0)], (700, 1500, 2700, 3800))
    v = [SNARL + "monster-snarl-attack", SNARL + "monster-snarl-attack", GROWL + "16", GROWL + "7"][i]
    y = seg(v, [6, 10, 0, 0][i])
    return wrapper(mix((gasp, .4), (mask(groan(r, 1.2, [130, 235, 210, 120], 1.35, .7)), .8, .28), (semis(y, -2), .75, .3), (rattle(r, .9, f=38), .35, .6)), 2.0, 10000)


@sfx("host_attack", 5, push=3, dist=30, note="0.7 s grunt and swing.")
def host_attack(r, i):
    y = seg(SNARL + "monster-snarl-attack", [2, 3, 4, 5, 8][i])
    return wrapper(mix((semis(y, r.uniform(-3, -1))[:n_(.8)], .85), (mask(groan(r, .6, [160, 250, 140], 1.4, .8)), .7), (whoosh(r, .35, (150, 700, 200), .5), .35, .18), (wet(r, i, -4), .25, .1)), 2.0, 10000)


@sfx("host_hurt", 5, push=3, dist=25, note="Winded bark.")
def host_hurt(r, i):
    y = src(GROWL + str([1, 2, 3, 4, 13][i]))
    return wrapper(mix((semis(y, -2)[:n_(.55)], .7), (mask(groan(r, .42, [220, 170, 110], 1.3, .7)), .75), (wet(r, i, -2), .35, .02)), 2.0, 9000)


@sfx("host_death", 4, push=2, dist=30, note="Falling groan, body down at 1.1 s, long rattle as the parasite lets go.")
def host_death(r, i):
    y = src([BEAST + "Dieing_Beast", GROWL + "11", GROWL + "10", GROWL + "15"][i])
    fall = mix((semis(src("50-rpg-sound-effects/OGG_dropLeather"), -5), .8), (thump(r, 90, 40, .3, .25, .03), .9), (src("50-rpg-sound-effects/OGG_handleSmallLeather2"), .2, .1))
    return wrapper(mix((mask(groan(r, 1.3, [210, 170, 95, 70], 1.2, .7)), .85), (semis(y, -3), .6), (fall, .8, 1.1), (rattle(r, 1.3, ((0, .3), (.3, 1), (1, 0)), 22), .5, 1.3), (wet(r, i, -3), .35, 1.5)), 1.7, 9000)


@sfx("host_footstep", 6, push=2, dist=16, vol=-9, note="Work boot, then a dragged sole.")
def host_footstep(r, i):
    drag = bp(white(.28, r), 500, 4500) * env(.28, (0, 0), (.05, 1), (.2, .5), (.28, 0)) * (1 + .7 * drift(n_(.28), 60, r))
    return mix((semis(src(f"50-rpg-sound-effects/OGG_footstep0{[0, 3, 4, 5, 7, 8][i]}"), -2), .9), (thump(r, 95, 48, .15, .13, .02), .6), (norm(drag), .22, .1), (hp(wet(r, i), 600), .1, .08))


# ---------------------------------------------------------------- spitter: a sack of gas and fluid

def bubbles(r, sec, per_s, lo=120, hi=700, power=1.2, amp=None):
    """Rising bubbles after Minnaert: each a short tone that climbs as it nears the surface."""
    out = np.zeros(n_(sec) + SR)
    t = 0.0
    while t < sec:
        f = np.exp(r.uniform(np.log(lo), np.log(hi)))
        d = 13 / f + .012
        m = n_(d * 3)
        u = np.arange(m) / SR
        b = np.sin(TAU * f * (u + r.uniform(.02, .11) * u ** 2 / d)) * np.exp(-u / d) * np.minimum(1, u / .001)
        a = r.random() ** power * (1 if amp is None else np.interp(t / sec, np.linspace(0, 1, len(amp)), amp))
        i = int(t * SR)
        out[i:i + m] += (b * a)[:len(out) - i]
        t += r.exponential(1 / per_s)
    return out[:n_(sec)]


@sfx("spitter_idle", 5, dist=22, vol=-6, note="Belly bubbling, a slow belch.")
def spitter_idle(r, i):
    s = r.uniform(1.8, 2.5)
    belch = [C1 + "burp_01", C1 + "burp_02", BEAST + "Yucky_Beast_4", C1 + "burble_01", BEAST + "Yucky_Beast_6"][i]
    return wrapper(mix((norm(bubbles(r, s, 22, 110, 600)), .7), (semis(src(belch), -5), .75, r.uniform(.2, .7)), (gurgle(r, groan(r, s * .8, [62, 78, 55], .8), 12), .4, .2), (wet(r, i, -5), .3, .9)), 1.5, 7000)


@sfx("spitter_alert", 4, push=3, dist=40, note="Swelling gurgle that breaks into a bellow.")
def spitter_alert(r, i):
    b = semis(src([BEAST + "Yucky_Beast_3", BEAST + "Yucky_Beast_5", "mutant-frog/mutant_frog-1", "mutant-frog/mutant_frog-2"][i]), -5)
    return wrapper(mix((norm(bubbles(r, .7, 45, 150, 900, amp=[.2, 1])), .6), (b, .9, .35), (gurgle(r, throat(r, 1.1, [70, 150, 120, 60], [(400, 800, 500), (900, 1250, 900), 2100], .7, .3, .4), 24, .7), .8, .35)), 2.0, 9000)


@sfx("spitter_attack", 4, push=3, dist=30, note="Close swipe: wet lunge and grunt.")
def spitter_attack(r, i):
    return wrapper(mix((semis(src(BEAST + f"Yucky_Beast{['', '_1', '_2', '_5'][i]}"), -3), .9), (gurgle(r, groan(r, .5, [110, 170, 80], 1.2, .8), 30), .6), (wet(r, i, -4), .6, .14), (whoosh(r, .35, (120, 500, 150), .5), .4, .08)), 2.0, 9000)


@sfx("spitter_hurt", 5, push=3, dist=25, note="Gulp and squelch.")
def spitter_hurt(r, i):
    y = src([C1 + "cough_01", C1 + "cough_02", "mutant-frog/mutant_frog-2", BEAST + "Yucky_Beast", BEAST + "Yucky_Beast_2"][i])
    return wrapper(mix((semis(y, -6)[:n_(.6)], .9), (wet(r, i, -3), .6), (norm(bubbles(r, .4, 50, 200, 900, amp=[1, .2])), .4, .05)), 2.0, 9000)


@sfx("spitter_death", 3, push=2, dist=35, note="Drowning bellow, collapse, draining.")
def spitter_death(r, i):
    d = src("water-splash-and-sand-footsteps/drowning_0", [.2, 2.5, 4.8][i], [2.0, 4.4, 6.8][i])
    return wrapper(mix((gurgle(r, throat(r, 1.6, [150, 120, 70, 45], [(700, 350), (1200, 850), 2200], .8, .3, .5), 20), .9), (semis(d, -5), .5), (splat([3, 5, 4][i]), .8, 1.1),
                       (thump(r, 80, 38, .35, .3, .04), .9, 1.12), (norm(bubbles(r, 1.6, 30, 100, 700, amp=[1, .5, 0])), .5, 1.3), (wet(r, i, -6), .4, 1.7)), 1.8, 8000)


@sfx("spitter_footstep", 6, push=2, dist=16, vol=-8, note="Heavy flat slap with suction.")
def spitter_footstep(r, i):
    return mix((thump(r, 85, 42, .2, .18, .025), .9), (semis(src("25-cc0-mud-sfx/mud_{:02}".format([3, 4, 5, 12, 17, 19][i])), -5), .8), (hp(wet(r, i, -2), 400), .2, .1))


@sfx("spitter_charge", 3, push=2, dist=45, note="The tell, 1.0 s: sac fills with rising bubbles and a retch. spitter_spit follows at once.")
def spitter_charge(r, i):
    n = n_(1.0)
    retch = semis(src([C1 + "cough_03", BEAST + "Yucky_Beast_6", C1 + "burble_02"][i]), -4)
    rise = formants(glottis(curve([48, 95], n), r, .8, .4, .4, .5), [(260, 620), (700, 1500), 2300], [80, 120, 220], [1, .8, .4])
    x = mix((norm(bubbles(r, 1.0, 70, 160, 1100, 1, [.1, .5, 1])), .8), (norm(gurgle(r, rise, 30, .7) * curve([.1, .5, 1], n)), .8), (retch, .5, .15), sec=1.0)
    return fade(wrapper(x, 1.8, 9000), .01, .03)


@sfx("spitter_spit", 4, push=4, dist=45, note="Release: pressure cough and flung fluid.")
def spitter_spit(r, i):
    return wrapper(mix((thump(r, 210, 60, .2, .18, .03, .5), .9), (src(C1 + f"spit_0{1 + i % 3}"), .8), (semis(splat([1, 6, 8, 7][i])[:n_(.5)], 1), .7, .02), (whoosh(r, .45, (900, 2200, 600), .2, 1.2), .4, .04),
                       (semis(src(BEAST + "Yucky_Beast_1"), -2)[:n_(.3)], .5)), 2.0)


@sfx("acid_splash", 4, push=3, dist=30, note="Splash, then fizz.")
def acid_splash(r, i):
    fizz = crackle(r, 1.1, [900, 300, 40], 2500, 12000, 1.5, .0008) + .5 * norm(hp(white(1.1, r), 4500) * drift(n_(1.1), 40, r, .2, 1))
    return wrapper(mix((src("40-cc0-water-splash-slime-sfx/splash_{:02}".format([2, 4, 9, 11][i])), .9), (wet(r, i, -2), .6), (thump(r, 160, 70, .12, .1, .02), .5), (fizz * decay(1.1, 1.1, .05), .3, .05)), 1.6)


@sfx("acid_sizzle", 1, loop=True, dist=14, vol=-10, note="4 s loop for pools.")
def acid_sizzle(r, i):
    s = 5
    x = crackle(r, s, 700, 2200, 12000, 1.6, .0009) * .8 + .22 * norm(hp(white(s, r), 5000) * drift(n_(s), 25, r, .2, 1)) + .5 * norm(bubbles(r, s, 30, 400, 1800, 2))
    return seam(lp(x, 11000), 4, .8)


@sfx("sac_burst", 3, push=5, dist=60, note="The spitter's sac explodes.")
def sac_burst(r, i):
    boom = semis(src(f"25-cc0-bang-firework-sfx/bang_0{[3, 7, 8][i]}"), -3)
    rain = scatter(r, [wet(r, k) for k in range(8)], 1.4, 22, (.1, 1), (-3, 5), 1.5)
    return wrapper(mix((thump(r, 150, 42, .4, .35, .05), .9), (boom, .7), (splat([1, 5, 2][i]), 1), (src(CRUNCH + "45"[i % 2] + ".mp3"), .5), (rain, .5), (acid_splash(r, i), .4, .05)), 2.4)


# ---------------------------------------------------------------- stalker: silence, then one click

def click(r, f=1450, hard=1.0):
    """A dry tongue in a skull-sized hollow: a hard edge, then the mouth's own resonances, never twice the same."""
    n = n_(.09)
    t = np.arange(n) / SR
    edge = r.normal(0, 1, n) * np.exp(-t / .0009)
    edge[:4] += [3, -4, 2, -1]
    v = r.normal(1, .035, 4)
    mouth = formants(edge, [f * .46 * v[0], f * v[1], f * 1.93 * v[2], f * 2.9 * v[3]], [75, 130, 260, 420], [.7, 1, .8, .5])
    slap = hp(r.normal(0, 1, n), 3500) * np.exp(-t / .0006)
    return norm(norm(mouth) + .5 * hard * norm(slap))


@sfx("stalker_click", 5, push=2, dist=60, note="Echolocation, the signature scare. A run of hard clicks that gathers and stops, with the room answering. Leave silence round it.")
def stalker_click(r, i):
    f = r.uniform(1250, 1550)
    out = np.zeros(n_(3.2))
    # knock, knock ... then a run that accelerates into a purr and breaks off
    first = [0, r.uniform(.26, .34)] if i % 2 == 0 else [0]
    t = (first[-1] + r.uniform(.42, .6))
    gap, times = r.uniform(.17, .2), list(first)
    end = r.integers(13, 20)
    for _ in range(end):
        times.append(t)
        t += gap
        gap = max(.021, gap * r.uniform(.76, .92))
    for k, u in enumerate(times):
        c = click(r, f * (1 + .16 * k / len(times) + r.normal(0, .01)), .8) * (1 if k < len(first) else np.interp(k, [len(first), len(times)], [.75, .5]))
        c = mix((c, 1), (fade(src(LEG[k % 4])[:n_(.03)], .0002, .02), .25))
        j = n_(u)
        out[j:j + len(c)] += c[:len(out) - j]
    x = out[:n_(times[-1] + .1)]
    fry = rattle(r, len(x) / SR, ((0, 0), (.45, .1), (.9, 1), (1, 0)), 21)      # a throat behind the clicks
    x = mix((x, 1), (hp(fry, 500), .16), (breath_noise(r, .5, [(0, 0), (.3, 1), (.5, 0)], (900, 2100, 3900, 5600), 1.2), .07, len(x) / SR - .02))
    return verb(x, "tunnel", .16) if i % 2 else verb(x, "cave", .10)


@sfx("stalker_idle", 4, dist=16, vol=-10, note="Barely there: long dry inhale, a joint clicking.")
def stalker_idle(r, i):
    s = r.uniform(1.6, 2.2)
    b = breath_noise(r, s, [(0, 0), (s * .75, 1), (s * .85, .15), (s, 0)], ((900, 1500), (2100, 2800), 3900, 5600), 1.1)
    return mix((b, .5), (click(r, 900, .5), .35, r.uniform(.2, .6)), (click(r, 1000, .5), .22, s * .8), (hp(wet(r, i, 3), 1500), .12, s * .5), (norm(rattle(r, .5, f=15)), .2, s * .55))


@sfx("stalker_alert", 3, push=3, dist=50, note="Click, then a rising hiss.")
def stalker_alert(r, i):
    h = breath_noise(r, 1.1, [(0, 0), (.1, .4), (.8, 1), (1.1, 0)], ((800, 1900), (2200, 3300), 4300, 6200), 1.4)
    p = semis(src("peacock-scream/peacockscream"), -9)
    return wrapper(mix((click(r, 1300), .8), (click(r, 1500), .7, .13), (h, .7, .25), (gurgle(r, fit(p, n_(1.3)), 40, .8), .35, .3)), 1.6)


@sfx("stalker_attack", 4, push=4, dist=40, note="Lunge: ripped shriek, 0.8 s.")
def stalker_attack(r, i):
    v = seg("vulture-imitation/vulture-1", i % 2)
    return wrapper(mix((shriek(r, .75, [500, 1050, 1250, 700]), .8), (semis(v, -6), .7), (semis(seg(SNARL + "monster-snarl-attack", 7 + i), 2)[:n_(.8)], .6), (whoosh(r, .4, (300, 1400, 300), .4), .5, .05)), 2.4)


@sfx("stalker_hurt", 4, push=3, dist=35, note="Sharp hiss and cough of clicks.")
def stalker_hurt(r, i):
    c = np.zeros(n_(.4))
    for k in range(5):
        q = click(r, 1700 - 120 * k) * (1 - k * .13)
        j = n_(.12 + k * .045)
        c[j:j + len(q)] += q
    return wrapper(mix((shriek(r, .4, [1250, 800, 520]), .8), (breath_noise(r, .5, [(0, 0), (.03, 1), (.5, 0)], (1100, 2500, 4100, 6000), 1.4), .5), (c, .5), (wet(r, i, 0), .3)), 2.0)


@sfx("stalker_death", 2, push=3, dist=45, note="Scream collapsing into clicks that slow and stop.")
def stalker_death(r, i):
    s = bend(src("horror-scream1/scream_horror1_0", 1.0, 4.0), np.array([1.5, 1.2, .8, .5]))
    c, t, g = np.zeros(n_(4)), 1.5, .05
    while t < 3.8:
        q = click(r, 1200 - 150 * (t - 1.5), .6) * (1.1 - (t - 1.5) * .35)
        j = n_(t)
        c[j:j + len(q)] += q[:len(c) - j]
        t += g
        g *= 1.22
    return wrapper(mix((fade(s, .01, 1), .9), (shriek(r, 1.5, [1300, 1000, 600, 260]), .35), (c, .7), (rattle(r, 1.5, f=18), .4, 1.3), (splat(4), .4, 1.2)), 1.9)


@sfx("stalker_footstep", 5, push=0, dist=9, vol=-20, note="Almost nothing: a pad and one claw. Keep it very quiet.")
def stalker_footstep(r, i):
    return mix((lp(thump(r, 130, 70, .1, .08, .015), 600), .7), (lp(white(.08, r), 1400) * decay(.08, .05, .006), .5), (leg(r), .28, .03))


@sfx("stalker_scream", 3, push=5, dist=90, note="1.9 s. The hunt begins.")
def stalker_scream(r, i):
    a = bend(src("horror-scream1/scream_horror1_0", 1.3, 4.4), np.array([.9, 1.5, 1.45, 1.1]) * [1, .93, 1.07][i])
    b = shriek(r, 1.8, [420, 1350, 1500, 1420, 700], ((0, 0), (.12, 1), (.75, .9), (1, 0)))
    c = semis(src("peacock-scream/peacockscream"), -5)
    low = throat(r, 1.8, [90, 170, 160, 80], [(600, 950, 600), 1400, 2600], 1.0, .5, .5)
    trem = 1 - .45 * (.5 + .5 * np.sin(TAU * np.cumsum(curve([24, 38, 30], n_(1.9))) / SR))
    x = mix((fade(a[:n_(1.9)], .06, .4), .7), (b, .8), (c, .45, .3), (low, .45))
    return verb(wrapper(x * fit(trem, len(x)), 2.6), "tunnel", .1)


# ---------------------------------------------------------------- warden: clear tones on D, and stone

D = 73.416


def song(r, notes, glide=.35, breath=.05, body=(1, .42, .22, .3, .1, .12, .05), loop=False):
    """Whale-like voice. notes: (seconds, semitones above D2, level); the pitch slides between them."""
    n = n_(sum(s for s, _, _ in notes))
    f, a = np.zeros(n), np.zeros(n)
    i = 0
    prev = notes[0][1]
    for s, p, v in notes:
        m = n_(s)
        g = min(1, glide / s)
        u = np.linspace(0, 1, m)
        e = np.clip(u / g, 0, 1)
        f[i:i + m] = prev + (p - prev) * (e * e * (3 - 2 * e))
        a[i:i + m] = v
        prev, i = p, i + m
    f, a = f[:n], a[:n]
    k = n_(.22) | 1
    a = np.convolve(np.pad(a, k, mode="constant"), signal.windows.hann(k) / signal.windows.hann(k).sum(), "same")[k:-k]
    vib = np.sin(TAU * np.cumsum(4.3 + drift(n, 1, r, -.8, .8)) / SR) * drift(n, .8, r, .02, .28)
    hz = D * 2 ** ((f + vib + drift(n, 2.5, r, -.12, .12)) / 12)
    ph = TAU * np.cumsum(hz) / SR
    x = np.zeros(n)
    for h, g in enumerate(body, 1):
        x += g * np.sin(h * ph + .35 * np.sin(ph * .5 + h) + r.uniform(0, 6)) * drift(n, 1.7, r, .55, 1) * a ** (1 + .22 * h)
    x += .3 * np.sin(2.003 * ph) * a ** 2 * drift(n, 3, r, 0, 1)
    air = lp(r.normal(0, 1, n), 2600) * a
    x += breath * formants(air, [np.clip(hz * 2, 60, 6000), np.clip(hz * 4, 60, 9000)], [40, 90], [3, 2])
    return norm(eq(x, 420, 3, .8))


def plates(r, sec, count=6, s=0):
    """Armour sliding on itself: stone on stone, low."""
    clips = [semis(src(f"stone-rock-or-wood-moved-sound/stone_rock_or_wood_moved"), 7), semis(src("moving-boulder/move_boulder_0"), 3), semis(src("80-cc0-rpg-sfx/item_stone_01"), -5), semis(src("75-cc0-breaking-falling-hit-sfx/bfh1_rock_falling_02"), -7)]
    return norm(scatter(r, clips, sec, count, (0, .8), (s - 2, s + 3), .5, 0))


@sfx("warden_idle", 4, dist=40, vol=-6, note="A single low call, plates settling.")
def warden_idle(r, i):
    a, b = [(0, 7), (7, 8), (12, 7), (5, 3)][i]
    return verb(mix((song(r, [(.9, a, .8), (1.4, b, 1), (.5, b - 2, .0)]), .8), (plates(r, 2, 4), .35, .2)), "cave", .12)


@sfx("warden_alert", 3, push=2, dist=60, note="Two rising tones and a stamp.")
def warden_alert(r, i):
    s = song(r, [(.35, 0, .9), (.9, 12 + [0, 1, 3][i], 1), (.3, 7, 0)], .25, .12, (1, .7, .5, .45, .3, .25, .2))
    return verb(mix((sat(s, 1.8), .9), (thump(r, 70, 34, .5, .45, .04), .9, .15), (plates(r, 1, 6), .6, .12)), "cave", .12)


@sfx("warden_attack", 4, push=3, dist=45, note="Bellow and swung stone.")
def warden_attack(r, i):
    s = sat(song(r, [(.2, 3, .9), (.45, 10 - i, 1), (.25, -2, 0)], .15, .2, (1, .8, .7, .5, .45, .3, .3)), 2.6)
    return wrapper(mix((s, .8), (semis(seg("big-scary-troll-sounds/troll-roars_0", i), -4)[:n_(.9)], .6), (whoosh(r, .5, (90, 380, 110), .5, 1.0), .6, .1), (plates(r, .8, 6), .5)), 1.6, 9000)


@sfx("warden_hurt", 4, push=2, dist=45, note="A plaintive falling tone; meant to be regretted later.")
def warden_hurt(r, i):
    s = song(r, [(.12, 14, .8), (.7, 8 - i % 2, 1), (.3, 3, 0)], .3, .15, (1, .6, .35, .3, .2))
    return verb(mix((sat(s, 1.5), .9), (src(CRUNCH + "1245"[i] + ".mp3"), .35), (plates(r, .5, 3, 2), .4)), "cave", .1)


@sfx("warden_death", 2, dist=70, note="5 s. The motif tried once, unfinished, then the weight comes down at 3.4 s.")
def warden_death(r, i):
    s = song(r, [(.5, 12, .9), (.7, 19, 1), (.35, 20, .9), (1.5, 15 - i * 2, .8), (.8, 7, 0)], .28, .1)
    down = mix((thump(r, 62, 30, .8, .7, .05), 1), (semis(src("moving-boulder/boulder_drop_0"), -2), .9), (plates(r, 1.2, 9), .7, .05), (semis(src("75-cc0-breaking-falling-hit-sfx/bfh1_rock_falling_01"), -5), .5, .1))
    return verb(mix((s, .75), (down, .9, 3.4)), "cave", .16)


@sfx("warden_footstep", 5, push=3, dist=40, vol=-3, note="Slow stone weight.")
def warden_footstep(r, i):
    x = mix((thump(r, 90, 38, .4, .3, .035), .6), (semis(src("moving-boulder/boulder_drop_0"), r.uniform(2, 5)), .8), (semis(src(f"75-cc0-breaking-falling-hit-sfx/bfh1_rock_falling_0{[1, 2, 3, 2, 1][i]}"), -5), .7, .02), (plates(r, .4, 2, 2), .5, .08))
    return shelf(sat(x, 1.8), 130, -5, high=False)


@sfx("warden_charge", 3, push=4, dist=80, note="Tell: 0.6 s of drawn breath and grinding, then a bellow and gallop to 2.6 s.")
def warden_charge(r, i):
    s = sat(song(r, [(.5, 0, .6), (.3, 12, 1), (1.3, 10, 1), (.4, 3, 0)], .3, .25, (1, .85, .8, .6, .5, .4, .35)), 3)
    roar = semis(seg("big-scary-troll-sounds/troll-roars_0", [1, 2, 4][i]), -6)
    steps = [(warden_footstep(r, k % 5), .8 + .04 * k, .75 + k * .3 - k * k * .012) for k in range(6)]
    inhale = lp(breath_noise(r, .6, [(0, 0), (.5, 1), (.6, 0)], (300, 750, 1600, 2600), .5), 3000)
    return wrapper(mix((inhale, .4), (plates(r, .7, 7), .6), (s, .7, .1), (roar, .8, .6), *steps), 2.0, 9000)


@sfx("warden_song", 3, dist=120, vol=-4, note="8 to 9 s, beautiful. 1 and 2 hold parts of the motif, 3 the whole first phrase (D A Bb A F).")
def warden_song(r, i):
    lines = [[(1.5, 12, .8), (2.6, 19, 1), (.7, 20, .9), (2.2, 19, .75), (1.0, 12, 0)],
             [(1.2, 19, .8), (.8, 20, 1), (1.4, 19, .9), (3.0, 15, .85), (1.0, 14, 0)],
             [(1.5, 12, .85), (2.2, 19, 1), (.75, 20, .95), (1.5, 19, .9), (2.6, 15, .85), (.9, 12, 0)]][i]
    a = song(r, lines, .42, .05)
    b = song(r, [(s, p - 12, v * .8) for s, p, v in lines], .6, .03)
    c = song(r, [(s, p + 12, v * .5) for s, p, v in lines], .5, .08, (1, .2, .1))
    return verb(mix((a, .8), (b, .5, .05), (c, .16, .12)), "cathedral", .34)


# ---------------------------------------------------------------- foreman: a man welded into a machine

def speaker(x, drive=5):
    """A loudhailer with a torn cone."""
    y = bp(x, 380, 3400, 3)
    y = sat(norm(y), drive, .25)
    return norm(bp(eq(y, 1500, 6, 1.5), 300, 5200))


def diesel(r, sec, hz=(22, 24), load=.5, loop=False):
    """Big slow engine: uneven firing through an exhaust and a rattling case."""
    n = n_(sec)
    ph = np.cumsum(curve(hz, n) * (1 + drift(n, 3, r, -.03, .03, loop))) / SR
    k = ph.astype(int)
    amp = r.uniform(.5, 1, k[-1] + 2)[k] * np.where(k % 4 == 0, 1.3, 1)
    fire = np.exp(-(ph % 1) * 9) * amp
    case = np.exp(-((ph * 2 + .3) % 1) * 14) * amp
    x = fire * (r.normal(0, .8, n) + .6)
    x = ring(x - x.mean(), [62, 104, 171, 290, 470, 760, 1250, 2100], [.05, .05, .04, .04, .03, .02, .015, .01], [.6, 1, 1, 1, .9, .8, .6, .5])
    tin = bp(r.normal(0, 1, n), 1200, 6500) * case
    real = np.tile(src("100-cc0-sfx-2/sfx100v2_loop_machine_04", trim=None), int(sec / 4) + 2)
    real = bend(real, curve(hz, 200) / 24)[:n]
    real = np.pad(real, (0, n - len(real)), "wrap")
    return hp(norm(sat(norm(x), 2 + 2 * load)) * .6 + .2 * norm(tin) + 1.1 * norm(real), 55)


def cutter(r, sec, pitch=0.0, spin=((0, 1), (1, 1)), load=.4):
    """The arm: a recorded circular saw held as long as needed, spun up and down, with teeth and grit."""
    n = n_(sec)
    speed = curve(list(spin), 200)
    held = smear(src("buzzsaw-sound-effect/saw", .08, .55, None), sec * 1.6 + 1, r, .16)
    disc = np.tile(src("30-cc0-sfx-loops/saw", trim=None), int(sec * 1.6) + 3)
    x = fit(bend(held, speed * 2 ** (pitch / 12)), n) + .5 * fit(bend(norm(disc), speed * 2 ** (pitch / 12)), n)
    hz = 210 * 2 ** (pitch / 12) * curve(list(spin), n) * (1 + .015 * drift(n, 6, r))
    whine = np.tanh(4 * np.sin(TAU * np.cumsum(hz) / SR)) * (1 + load * drift(n, 14, r))
    grit = bp(r.normal(0, 1, n), 1800, 9000) * (1 + load * np.sin(TAU * np.cumsum(hz / 3) / SR)) * np.clip(1 + load * 2 * drift(n, 11, r), 0, 3)
    return norm(hp(norm(x) + .25 * bp(whine, 400, 5000) + .22 * norm(grit), 160) * curve(list(spin), n) ** .7)


@sfx("foreman_idle", 3, dist=45, vol=-4, note="Engine note, valve, a muttered groan on the speaker.")
def foreman_idle(r, i):
    eng = diesel(r, 2.6) * env(2.6, (0, 0), (.3, 1), (2.2, 1), (2.6, 0))
    chain = src(f"chain-winch-sounds/winch_-_Marker__{[3, 5, 6][i]}", 0, 1.2)
    spin = cutter(r, 1.5, -5, [(0, .25), (.4, .8), (1, .2)], .2) * env(1.5, (0, 0), (.5, 1), (1.5, 0))
    return mix((eng, .7), (speaker(groan(r, 1.4, [80, 100, 70])), .3, .5), (spin, .3, .1 + .4 * i), (chain, .35, .9), (hp(src(f"steam-release-sounds/steam_hisses_-_Marker__{1 + i}")[:n_(.5)], 1500), .2, 1.8), (clunk(r, 190, .3, .18), .6, 1.75))


@sfx("foreman_alert", 2, push=4, dist=90, note="Shift horn and roar.")
def foreman_alert(r, i):
    n = n_(1.8)
    horn = sum(np.sign(np.sin(TAU * np.cumsum(f * curve([(0, .9), (.08, 1), (.85, 1), (1, .8)], n)) / SR)) for f in (146.8, 155.6, 233.1))
    horn = norm(formants(lp(horn, 4000), [420, 950, 1900], [120, 200, 350], [1, .8, .5]) * curve([(0, 0), (.05, 1), (.85, .9), (1, 0)], n))
    y = seg("big-scary-troll-sounds/troll-roars_0", 1 + i * 3)
    return verb(wrapper(mix((horn, .55), (speaker(semis(y, 1)), .75, .3), (cutter(r, 1.7, -2, [(0, .15), (.55, 1), (1, .9)]), .6, .2), (diesel(r, 1.8, (24, 46), 1), .6)), 2.2, 9000), "tunnel", .1)


@sfx("foreman_attack", 4, push=4, dist=60, note="Hydraulic swing with a shout.")
def foreman_attack(r, i):
    hyd = norm(sweep(white(.6, r) + .5 * sine([90, 260, 140], .6), [500, 1700, 700], 3, "band") * env(.6, (0, 0), (.1, 1), (.45, .8), (.6, 0)))
    y = seg("big-scary-troll-sounds/troll-roars_0", i)
    return wrapper(mix((hyd, .55), (cutter(r, .9, i - 1, [(0, .6), (.35, 1.1), (.6, .75), (1, .5)], .8) * env(.9, (0, 0), (.08, 1), (.6, 1), (.9, 0)), .8), (speaker(semis(y, 2))[:n_(.7)], .55, .05), (whoosh(r, .5, (110, 420, 120), .55, 1), .7, .15), (clunk(r, 170, .35, .2, .6), .8, .55)), 2.2, 10000)


@sfx("foreman_hurt", 3, push=4, dist=60, note="Plate buckles, feedback bark.")
def foreman_hurt(r, i):
    return wrapper(mix((src("100-cc0-metal-and-wood-sfx/metal_slam_01"), .8), (clunk(r, 230, .5, .3, .8), .8), (clunk(r, 610, .4, .3, 1), .35, .02), (cutter(r, .5, 3 - i, [(0, 1), (.3, .5), (1, .3)], .9) * decay(.5, .45), .5, .03), (speaker(semis(src(GROWL + str([2, 5, 9][i])), 0))[:n_(.6)], .55, .08), (semis(src(f"100-cc0-metal-and-wood-sfx/metal_sheet_0{[2, 4, 6][i]}"), -5), .6, .02)), 2.2, 10000)


@sfx("foreman_death", 1, push=2, dist=120, note="7 s: roar, engine races and dies, the suit falls at 4.0 s.")
def foreman_death(r, i):
    y = src("cc0-deep-monster-roar/monster_roar", 0, 4)
    eng = diesel(r, 4.2, [30, 62, 58, 20, 7], 1) * env(4.2, (0, .6), (1.2, 1), (3.2, .8), (4.2, 0))
    fall = mix((thump(r, 60, 30, .9, .8, .05), 1), (src("100-cc0-metal-and-wood-sfx/metal_slam_01"), .8), (semis(src("100-cc0-metal-and-wood-sfx/metal_falling_01"), -7), .7, .05), (semis(src("ship-sinking/ship_destroyed_0", 0, 3), 0), .4), (semis(src("75-cc0-breaking-falling-hit-sfx/bfh1_metal_falling_01"), -6), .6, .3))
    steam = lp(hp(white(2.6, r), 900), 9000) * env(2.6, (0, 0), (.1, 1), (2.6, 0), shape=2)
    return verb(wrapper(mix((eng, .6), (speaker(bend(y, np.array([1.6, 1.3, .8]))), .6, .1), (cutter(r, 3.9, -1, [(0, .9), (.2, 1.15), (.5, .8), (.6, 1), (1, .08)], .9), .5), (fall, 1, 4.0), (norm(steam), .3, 4.2)), 2.0, 10000), "tunnel", .12)


@sfx("foreman_step", 5, push=4, dist=70, note="Exosuit foot: hydraulic sigh, slam, loose plates.")
def foreman_step(r, i):
    sigh = norm(bp(white(.25, r), 700, 5000) * env(.25, (0, 0), (.2, 1), (.25, 0)))
    return wrapper(mix((sigh, .3), (thump(r, 92, 38, .45, .32, .035), .55, .2), (clunk(r, r.uniform(150, 190), .4, .22, .6), .9, .2), (src("100-cc0-metal-and-wood-sfx/metal_slam_01"), 1, .2), (semis(src(f"100-cc0-metal-and-wood-sfx/metal_sheet_0{1 + i}"), -6), .3, .24)), 1.9, 9000)


@sfx("foreman_footstep", 5, push=4, dist=70, note="Same as foreman_step, so either name works.")
def foreman_footstep(r, i):
    return foreman_step(r, i)


@sfx("foreman_saw", 1, loop=True, dist=60, vol=-3, note="3 s loop: cutter disc under load.")
def foreman_saw(r, i):
    s = 4.0
    n = n_(s)
    a = cutter(r, s, 0, [(0, 1), (.2, .93), (.45, 1.04), (.7, .9), (1, 1)], .8)
    real = norm(src("68-workshop-sounds/workshop_workshop_-_machine", 3, 3 + s, None))
    scr = np.concatenate([src(f"68-workshop-sounds/workshop_workshop_-_scrape{k}", .2, 1.8, None) for k in (1, 4, 5)])
    x = a + real * .4 + norm(semis(scr, -3)[:n]) * .3 * np.clip(1 + .8 * drift(n, 9, r), .15, 2) + norm(diesel(r, s, (31, 33), 1)) * .3
    return sat(seam(hp(x, 60), 3, .9), 1.6)


# ---------------------------------------------------------------- brood mother: a chamber full of throats

def choir_of(r, x, voices=5, spread=.12, detune=1.2):
    return norm(mix(*[(semis(x, r.normal(0, detune)), r.uniform(.5, 1), r.uniform(0, spread)) for _ in range(voices)]))


@sfx("brood_idle", 3, dist=70, vol=-4, note="Vast wet breath with small things moving in it.")
def brood_idle(r, i):
    b = semis(src(MOAN + str([4, 3, 2][i])), -4)
    s = min(5.0, len(b) / SR)
    air = lp(breath_noise(r, s, [(0, 0), (s * .4, 1), (s * .55, .2), (s * .75, .7), (s, 0)], (210, 520, 1200, 2300), .4), 2500)
    return wrapper(mix((fade(b[:n_(s)], .05, .5), .9), (air, .5), (norm(bubbles(r, s, 14, 70, 400)), .4), (chitter(r, 1.2, (20, 34), 2600), .12, 1), (patter(r, 2, 7, [0, 1, 0]), .1, 1.5)), 1.6, 8000)


@sfx("brood_alert", 2, push=3, dist=100, note="Rising many-throated call.")
def brood_alert(r, i):
    t = throat(r, 2.2, [45, 85, 130, 90], [(300, 650, 450), (800, 1200, 900), 2300], .8, .4, .5)
    return verb(wrapper(mix((choir_of(r, t, 6, .1, 2.5), .8), (semis(src(BEAST + "Beast_Growl_2"), -5), .7), (choir_of(r, shriek(r, 1.2, [500, 900, 700]), 4), .22, .8)), 2.2, 9000), "tunnel", .08)


@sfx("brood_attack", 4, push=4, dist=70, note="Snap and lash.")
def brood_attack(r, i):
    y = semis(seg("big-scary-troll-sounds/troll-roars_0", [0, 3, 5, 1][i]), -8)
    return wrapper(mix((y[:n_(1.1)], .9), (choir_of(r, seg(SNARL + "monster-snarl-attack", 5 + i), 3), .5), (whoosh(r, .5, (100, 450, 120), .4, 1), .6), (src(CRUNCH + "1235"[i] + ".mp3"), .6, .35), (wet(r, i, -6), .5, .37)), 2.3, 10000)


@sfx("brood_hurt", 4, push=4, dist=70, note="Deep bark, shell and fluid.")
def brood_hurt(r, i):
    y = semis(src(BEAST + ["Yucky_Beast_4", "Beast_Growl_5", "Beast_Growl_1", "Yucky_Beast_6"][i]), -4)
    return wrapper(mix((y[:n_(1)], .9), (choir_of(r, shriek(r, .5, [800, 500]), 4), .3), (splat([3, 4, 6, 2][i]), .6), (src(CRUNCH + "4215"[i] + ".mp3"), .5)), 2.2, 10000)


@sfx("brood_death", 1, push=2, dist=150, note="9 s: roar torn into many voices, sac failing, the bulk settles.")
def brood_death(r, i):
    y = src("cc0-deep-monster-roar/monster_roar")
    s = bend(src("horror-scream1/scream_horror1_0", .6, 7), np.array([.8, .7, .5, .35]))
    kids = scatter(r, [shriek(r, .5, [1200, 700]), semis(src("insect-or-alien-scream/insectoralien"), -4), chitter(r, .6)], 6, 26, (.1, 1), (-6, 2), 1, .6)
    drain = norm(bubbles(r, 5, 34, 60, 500, amp=[.3, 1, .6, 0]))
    return verb(wrapper(mix((semis(y, -3), 1), (fade(s[:n_(7)], .05, 2), .4), (kids, .35, .6), (splat(5), .8, 3.6), (splat(3), .8, 4.0), (thump(r, 55, 26, 1.2, 1.1, .06), 1, 4.2), (drain, .5, 3.8)), 2.0, 9000), "cave", .1)


@sfx("brood_footstep", 4, push=3, dist=60, note="A leg like a tree trunk on wet ground.")
def brood_footstep(r, i):
    return wrapper(mix((thump(r, 82, 36, .45, .33, .04), .7), (splat([3, 4, 7, 8][i])[:n_(.6)], .8), (semis(src(BONE + str(1 + i)), -9), .5, .01), (semis(leg(r), -9), .3)), 1.8, 7000)


@sfx("brood_roar", 2, push=4, dist=200, note="4 s. Use rarely.")
def brood_roar(r, i):
    y = src("cc0-deep-monster-roar/monster_roar", 0, 5)
    t = throat(r, 3.6, [38, 74, 92, 70, 40], [(420, 820, 760, 420), (950, 1350, 1000), 2500, 3600], 1.0, .5, .6, .5, ((0, 0), (.1, 1), (.7, .9), (1, 0)))
    g = semis(src(MOAN + "2"), [0, 2][i])
    x = mix((semis(y, [0, -2][i]), .9), (choir_of(r, t, 7, .09, 2.2), .9), (g, .5), (choir_of(r, shriek(r, 2.4, [400, 900, 1000, 500]), 4, .15, 2), .16, .5))
    return verb(wrapper(x, 2.8, 10000), "cave", .12)


@sfx("brood_birth", 3, push=2, dist=60, note="3 s: a sac stretches, tears at 1.6 s, and skitters spill out.")
def brood_birth(r, i):
    rip = semis(src("2-wooden-squish-splatter-sequences/extreme_splatter_crack1{}.mp3".format(1 + i % 2), 1 + i, 2.8 + i), -3)
    stretch = [(semis(src("80-cc0-rpg-sfx/item_wood_01" if k % 2 else "100-cc0-metal-and-wood-sfx/wood_squeak_01"), -14), .25, .2 + k * .4) for k in range(3)]
    return wrapper(mix((norm(bubbles(r, 1.7, 40, 80, 600, amp=[.2, 1])), .6), (gurgle(r, groan(r, 1.7, [40, 52, 66], .8), 14), .5), *stretch, (rip, .7, .9), (splat([5, 1, 2][i]), 1, 1.6), (splat([2, 6, 5][i]), .5, 1.95),
                       (patter(r, 1.2, 14, [.2, 1, .6]), .4, 1.8), (chitter(r, .7), .4, 2.1), (chitter(r, .5, centre=5000), .3, 2.5)), 1.8, 11000)


# ---------------------------------------------------------------- gore

@sfx("gib", 5, push=4, dist=30, note="Body comes apart.")
def gib(r, i):
    rain = scatter(r, [wet(r, k) for k in range(6)], .9, 10, (.15, 1), (-3, 4), 1.2)
    return wrapper(mix((splat([1, 2, 5, 6, 8][i]), 1), (src(CRUNCH + "12345"[i] + ".mp3"), .7), (thump(r, 130, 50, .25, .2, .03), .7), (rain, .5), (semis(src("break-pumpkin/pumpkin_break_01_0"), -3), .5)), 2.2)


@sfx("bone_crack", 5, push=3, dist=20, note="Dry snap with a little tissue.")
def bone_crack(r, i):
    return wrapper(mix((src(BONE + str([1, 3, 5, 8, 9][i])), .9), (semis(src(LEG[i % 4]), -3), .6), (thump(r, 240, 90, .06, .05, .01), .4)), 1.8)


@sfx("blood_splat", 5, push=2, dist=15, vol=-6, note="Fluid landing.")
def blood_splat(r, i):
    return wrapper(mix((src(f"squish-sounds-effects/squish_0{[2, 3, 4, 5, 6][i]}"), .8), (wet(r, i, -2), .6, .01), (scatter(r, [wet(r, 1), wet(r, 4)], .5, 4, (.2, 1), (2, 7), 1.5), .4)), 1.5)
