"""Who the five are, as numbers: build and face for the shared base. `height` is set so that each stands as tall, in shoes
and without hair, as deep/docs/HEIGHTS_REGISTER.md says (TALL, metres)."""

TALL = dict(olwen=1.68, kit=1.91, lamb=1.62, dobbs=1.74, anselm=2.04, vance=1.70)

OLWEN = dict(gender=0, age=.72, muscle=.74, weight=.97, height=0.53271, race=dict(caucasian=1), morphs={
    'head/head-square': .45, 'head/head-fat-incr': .25, 'cheek/*-cheek-volume-incr': .55, 'chin/chin-width-incr': .5, 'chin/chin-prominent-incr': .3, 'nose/nose-scale-horiz-incr': .35, 'nose/nose-point-up': .35,
    'nose/nose-point-width-incr': .5, 'mouth/mouth-scale-horiz-incr': .3, 'mouth/mouth-laugh-lines-in': .5, 'neck/neck-double-incr': .5, 'eyes/*-eye-bag-incr': .35, 'eyes/*-eye-scale-incr': .4,
    'armslegs/*-lowerarm-muscle-incr': .9, 'armslegs/*-lowerarm-scale-horiz-incr': .35, 'armslegs/*-hand-scale-incr': .45, 'armslegs/*-hand-fingers-diameter-incr': .6})
KIT = dict(gender=.55, age=.47, muscle=.32, weight=.24, height=0.62427, race=dict(caucasian=.35, african=.30, asian=.35), morphs={
    'head/head-oval': .5, 'head/head-scale-vert-incr': .35, 'ears/*-ear-wing-incr': .75, 'ears/*-ear-scale-incr': .5, 'neck/neck-scale-vert-incr': .7, 'neck/neck-scale-horiz-decr': .3, 'eyes/*-eye-scale-incr': .75,
    'nose/nose-scale-vert-incr': .3, 'nose/nose-hump-incr': .35, 'mouth/mouth-scale-horiz-incr': .35, 'chin/chin-width-decr': .4, 'chin/chin-height-incr': .2, 'eyebrows/eyebrows-trans-up': .5,
    'armslegs/*-hand-fingers-length-incr': .5, 'torso/torso-scale-horiz-decr': .2})
LAMB = dict(gender=1, age=.66, muscle=.34, weight=.56, height=0.28223, race=dict(caucasian=1), morphs={
    'head/head-triangular': 0, 'head/head-invertedtriangular': .5, 'head/head-round': .35, 'nose/nose-scale-horiz-decr': .45, 'nose/nose-scale-depth-incr': .45, 'nose/nose-point-width-decr': .4, 'nose/nose-base-up': .2,
    'mouth/mouth-scale-horiz-decr': .45, 'mouth/mouth-upperlip-volume-decr': .5, 'mouth/mouth-lowerlip-volume-decr': .3, 'chin/chin-prominent-decr': .4, 'chin/chin-width-decr': .3, 'neck/neck-double-incr': .25,
    'eyebrows/eyebrows-angle-down': 0, 'eyebrows/eyebrows-angle-up': .7, 'forehead/forehead-scale-vert-incr': .6, 'eyes/*-eye-scale-incr': .3, 'eyes/*-eye-bag-incr': .4, 'ears/*-ear-wing-incr': .3})
DOBBS = dict(gender=1, age=.88, muscle=.36, weight=.30, height=0.39392, race=dict(african=.85, caucasian=.15), morphs={
    'head/head-rectangular': .45, 'head/head-scale-vert-incr': .2, 'ears/*-ear-scale-incr': .9, 'ears/*-ear-lobe-incr': .8, 'nose/nose-scale-vert-incr': .3, 'nose/nose-scale-depth-incr': .3, 'cheek/*-cheek-volume-decr': .35,
    'cheek/*-cheek-bones-incr': .5, 'eyes/*-eye-bag-incr': .7, 'eyes/*-eye-corner2-down': .5, 'eyes/*-eye-scale-incr': .35, 'mouth/mouth-laugh-lines-in': .6, 'eyebrows/eyebrows-angle-up': .3, 'chin/chin-height-incr': .2,
    'neck/neck-scale-horiz-decr': .3})
ANSELM = dict(gender=1, age=.57, muscle=.92, weight=.80, height=0.68689, race=dict(caucasian=1), morphs={
    'head/head-rectangular': .3, 'head/head-square': .4, 'nose/nose-scale-horiz-incr': .55, 'nose/nose-point-width-incr': .5, 'nose/nose-hump-incr': .25, 'forehead/forehead-nubian-decr': .2, 'eyes/*-eye-corner2-down': .5,
    'eyebrows/eyebrows-angle-up': .55, 'eyes/*-eye-scale-incr': .2, 'neck/neck-scale-horiz-incr': .4, 'armslegs/*-hand-scale-incr': .35, 'armslegs/*-hand-fingers-diameter-incr': .4, 'cheek/*-cheek-volume-incr': .3, 'stomach/stomach-tone-decr': .4})
VANCE = dict(gender=0, age=.62, muscle=.42, weight=.32, height=0.53809, race=dict(caucasian=1), morphs={'neck/neck-scale-vert-incr': .2, 'armslegs/*-hand-fingers-length-incr': .3})
CAST = dict(vance=VANCE, olwen=OLWEN, kit=KIT, lamb=LAMB, dobbs=DOBBS, anselm=ANSELM)
# the two divers: long in the limb, neither man nor woman; their heads are never seen
_LONG = {'neck/neck-scale-vert-incr': .3, 'armslegs/*-hand-scale-incr': .2}
MARLOW = dict(gender=.5, age=.5, muscle=.52, weight=.40, height=0.69312, race=dict(caucasian=.34, african=.33, asian=.33), morphs=_LONG)
MOSS = dict(gender=.5, age=.42, muscle=.50, weight=.44, height=0.56287, race=dict(caucasian=.34, african=.33, asian=.33), morphs=_LONG)
CAST.update(marlow=MARLOW, moss=MOSS)
TALL.update(marlow=1.98, moss=1.80)
