"""Player footsteps. step_<surface> is a walk, step_<surface>_run is heavier and tighter."""
import numpy as np

from dsp import *
from weapons import clunk, tick

RPG = "50-rpg-sound-effects/OGG_footstep0"
STONE = "fantozzis-footsteps-grasssand-stone/ogg_Fantozzi-Stone"
SAND = "fantozzis-footsteps-grasssand-stone/ogg_Fantozzi-Sand"
CONC = "metal-footsteps-on-concrete/metal_steps_"
FALL = "75-cc0-breaking-falling-hit-sfx/bfh1_rock_falling_0"
SIDE = ["L1", "R1", "L2", "R2", "L3", "R3"]


def boot(r, i, heavy):
    """Heel, then the ball of the foot; the run lands both almost together."""
    a = semis(src(RPG + str([3, 4, 5, 7, 8, 9][i % 6])), r.uniform(-2, 0) - heavy)
    b = semis(src(RPG + str([0, 1, 2, 6, 3, 5][i % 6])), r.uniform(-1, 2) - heavy)
    gap = r.uniform(.055, .075) if not heavy else r.uniform(.018, .03)
    kit = src(["50-rpg-sound-effects/OGG_cloth4", "50-rpg-sound-effects/OGG_handleSmallLeather", "50-rpg-sound-effects/OGG_cloth2"][i % 3])
    return mix((a, .9), (b, .55, gap), (thump(r, 100 + 20 * heavy, 52, .12, .09, .018), .35 + .35 * heavy), (kit, .10 + .12 * heavy, .02))


def rock(r, i, h):
    grit = scatter(r, [src(FALL + str(k)) for k in (4, 7, 8)], .22, 3 + 2 * h, (.05, .9), (1, 8), 2)
    return mix((boot(r, i, h), .7), (semis(src(STONE + SIDE[i % 6]), r.uniform(-2, 1) - h), .8), (grit, .28 + .15 * h), (crackle(r, .16, [160, 20], 1800, 8000), .10 + .06 * h, .02))


def concrete(r, i, h):
    return mix((boot(r, i, h), .75), (src(CONC + f"{1 + (i * 4 + h) % 25:02d}"), .6), (semis(src(STONE + SIDE[(i + 2) % 6]), -2 - h), .4))


def plate_step(r, i, h, base, ringing, amp):
    p = plate(r, base, 22)
    return norm(modes(.6, p, ringing * (base / p) ** .75, (base / p) ** .8, r, .01)) * amp


def metal(r, i, h):
    x = mix((boot(r, i, h), .8), (plate_step(r, i, h, r.uniform(118, 150), .34, .5 + .15 * h), 1), (src(CONC + f"{1 + (i * 3 + h) % 25:02d}"), .4),
            (semis(src(f"100-cc0-metal-and-wood-sfx/metal_sheet_0{1 + i % 6}"), -5), .14 + .14 * h, .01))
    return verb(x, "metal", .04)


def grating(r, i, h):
    rattle = sum(np.pad(tick(r, r.uniform(1500, 3600), .07, .05), (n_(d), n_(.2) - n_(d))) * r.uniform(.2, .8) for d in r.uniform(.004, .09, 5 + 3 * h))
    x = mix((boot(r, i, h), .65), (plate_step(r, i, h, r.uniform(310, 390), .42, .45 + .1 * h), 1), (norm(rattle), .3), (semis(src(f"33-metal-clang-sounds-cast-iron-pans/cast_iron_clangs_-_Marker__{[3, 5, 7, 9, 15, 17][i % 6]}", trim=-30), -4)[:n_(.4)], .10 + .06 * h, .006))
    return verb(x, "metal", .05)


def water(r, i, h):
    a = src("40-cc0-water-splash-slime-sfx/splash_{:02}".format([6, 10, 12, 9, 13, 15][i % 6]))
    b = src(f"100-cc0-sfx-2/sfx100v2_footstep_wet_0{1 + i % 3}")
    drops = scatter(r, [src("40-cc0-water-splash-slime-sfx/bubble_02"), src("40-cc0-water-splash-slime-sfx/bubble_01")], .4, 3, (.2, .9), (3, 9), 1.5)
    return mix((boot(r, i, h), .4), (semis(a, r.uniform(-3, 0) - h), .6 + .3 * h), (semis(b, -2 - h), .7), (drops, .25, .05))


def flesh(r, i, h):
    from creatures import wet
    m = src("25-cc0-mud-sfx/mud_{:02}".format([3, 4, 8, 12, 13, 17][i % 6]))
    return mix((lp(boot(r, i, h), 900), .8), (semis(m, r.uniform(-5, -3) - h), .7), (wet(r, i, -4 - h), .35, .04), (lp(wet(r, i + 3, -1), 3500), .14, .12))


NOTE = {"rock": "Grit and stone.", "concrete": "Hard, dry.", "metal": "Deck plate.", "grating": "Open grid, rattles.", "water": "Ankle deep.", "flesh": "Soft, wet, wrong."}
for _s, _f in (("rock", rock), ("concrete", concrete), ("metal", metal), ("grating", grating), ("water", water), ("flesh", flesh)):
    sfx(f"step_{_s}", 6, push=3, dist=12, vol=-12, note=NOTE[_s] + " Walk.")(lambda r, i, f=_f: f(r, i, 0))
    sfx(f"step_{_s}_run", 6, push=4, dist=18, vol=-7, note=NOTE[_s] + " Sprint, heavier.")(lambda r, i, f=_f: f(r, i, 1))
