"""Build one of the cast: run.sh blender person.py <id> [geo|tex] [size=2048] [bust] [noanim]
geo keeps the mesh and rebakes, tex keeps the mesh and textures."""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy
import common  # noqa: F401
from common import TMP
from build import log
import flesh
import hair
import dress
import diver
import outfits
import props
import standins
import worn
import heads
import paint
from cast import CAST, TALL
from flesh import F, fbm, noise, sstep
from human import Human, export
from wear import Fit


def hair_look(X, root=.8):
    return lambda q: (*hair.hair_color(hair.strand_space(q.uv * F(1000), q.st), q.st[:, 0], *X.hairs, root=root), 0.0)


def hair_relief(q):
    """Strands, metres."""
    return hair.hair_height(hair.strand_space(q.uv * F(1000), q.st)) * F(.001)


def plain(rgb, rough=.5):
    return lambda q: (np.tile(flesh.lin(rgb), (len(q.C), 1)), np.full(len(q.C), rough, F), 0.0)


def brow_look(dark, light, grey):
    return lambda q: (*hair.hair_color(hair.strand_space(q.uv * F(1000), q.st), q.st[:, 0] * 0 + 1, dark, light, grey), 0.0)


def weave(q):
    """A plain cotton weave with a little creasing, metres."""
    u = q.uv * 1000
    return (np.sin(u[:, 0] * 7) * np.sin(u[:, 1] * 7) * .02 + fbm(q.C.astype(F), .12, 3, .5, 7) * .22) * F(.001)


def olwen(m):
    X = m.X
    d = None if BUST else dress.olwen(Fit(m))                    # first: it adds the ladle's bone
    ex = {q.name: q for q in heads.olwen_extras(heads.olwen(1))}          # cloth and hair do not need the finest skin
    line = lambda C: (C[:, 2] < np.interp(C[:, 1], [-150, -112, -98, -86, -66, -44, -24, -4, 30], [-70, -58, -30, -4, 26, 50, 64, 76, 84]) + 14) & ~((np.hypot(C[:, 0], .8 * (C[:, 1] + 55)) > 60) & (C[:, 2] < -128))      # and no shoulders under the collar
    m.head(4400, keep=line)
    m.piece(ex['lashes'], plain((34, 24, 19)), obj='head', shapes=True, uvw=.4, stack=1)
    m.piece(ex['brows'], brow_look((92, 64, 46), (120, 90, 66), .15), obj='head', shapes=True, uvw=1, stack=6)
    sc = lambda q: (*heads.paint_scarf(q), 0.0)
    m.piece(ex['scarf'], sc, weave, tris=1400, uvw=.8, obj='headgear')
    m.piece(ex['knot'], lambda q: (*heads.paint_scarf(q, flat=q.uv * 1000), 0.0), lambda q: fbm(q.C.astype(F), .12, 3, .5, 7) * F(.00022), tris=560, uvw=.8, obj='headgear').crevice = .12
    m.tress(ex['tress'])
    if BUST:
        return
    m.arms(2100, X.look, dirt=.15)
    blue, worn = (52, 70, 98), (112, 128, 148)

    def seams(q):                                                # stitched edges of the front opening
        x = np.abs(q.P[:, 0])
        on = (q.P[:, 1] > .05) & (q.P[:, 2] > .95)
        return on * (sstep(.017, .015, x) * F(.0011) - np.exp(-((x - .0125) / .0008) ** 2) * F(.0005))
    denim = paint.cloth(blue, worn, wear=.9, dirt=.35, low=.5)
    m.cloth('suit', d['suit'], denim, paint.twill(seam=seams), 2700, uvw=.8)
    m.cloth('cuffs', d['cuffs'], paint.cloth((70, 88, 114), worn, wear=.8, dirt=.2), paint.twill(crumple=.0009), 420, uvw=.8)
    m.cloth('collar', d['collar'], denim, paint.twill(), 520, uvw=.9)
    m.cloth('apron', d['apron'], paint.cloth((176, 162, 134), (206, 196, 170), wear=.6, dirt=.32, low=.6, soil=(104, 84, 60), extra=paint.stains), paint.canvas(), 1000, uvw=1.0)
    m.cloth('ties', d['ties'], paint.cloth((168, 154, 126), (200, 190, 164), dirt=.2), paint.canvas(), None, uvw=.6)
    m.cloth('boots', d['boots'], paint.leather((74, 45, 27), (142, 104, 72)), paint.grain, 480, uvw=.8)
    m.cloth('soles', d['soles'], paint.plain((40, 35, 31), .85, vary=.3), None, 260, uvw=.4)
    m.cloth('laces', d['laces'], paint.plain((112, 88, 60), .9), None, 240, uvw=.4)
    m.cloth('buttons', d['buttons'], paint.plain((88, 70, 48), .35), None, 200, uvw=.6)
    m.cloth('ladle', d['ladle'], paint.steel, None, 340, uvw=.8)


def vance(m, alive=False):
    X = m.X
    ex = {q.name: q for q in heads.vance_extras(heads.vance(1, alive), alive)}
    m.head(7600, keep=lambda C: C[:, 2] < np.interp(C[:, 1], *flesh.LINE.T) + 16)
    m.piece(ex['lashes'], plain((24, 18, 16)), obj='head', shapes=True, uvw=.4, stack=1)
    m.piece(ex['brows'], brow_look((40, 30, 25), (72, 58, 50), .2), obj='head', shapes=True, uvw=1, stack=6)
    m.piece(ex['cap'], lambda q: (*hair.hair_color(q.C.astype(F), np.ones(len(q.C), F), X.hairs[0], [.35 * a + .65 * b for a, b in zip(X.hairs[0], X.hairs[1])], .12, root=.8), 0.0), lambda q: hair.hair_height(q.C.astype(F)) * F(.001), tris=1100, uvw=.55)
    m.piece(ex['bun'], lambda q: (*hair.hair_color(q.C.astype(F), np.ones(len(q.C), F), *X.hairs), 0.0), lambda q: hair.hair_height(q.C.astype(F)) * F(.001), uvw=.55)
    m.tress(ex['tress'])


def strands_of(X):
    return lambda q: (*hair.hair_color(q.C.astype(F), np.ones(len(q.C), F), X.hairs[0], [.35 * a + .65 * b for a, b in zip(X.hairs[0], X.hairs[1])], X.hairs[2] * .4, root=.8), 0.0)


def stand_in(m, face=4200, cap=900):
    """A plain head from standins.py: face, hair, beard, glasses and hat, each an object of its own."""
    X, who = m.X, m.name
    small = getattr(standins, who)(1)
    ex = {q.name: q for q in getattr(standins, who + '_extras')(small)}
    ridge = lambda q: hair.hair_height(q.C.astype(F)) * F(.001)
    brow = X.look['brow']
    top = (lambda C: standins.hat_line(C) < 12) if 'hat' in ex else (lambda C: C[:, 2] < np.interp(C[:, 1], *flesh.LINE.T) + 18)
    m.head(face, keep=lambda C: top(C) & ~((np.hypot(C[:, 0], .8 * (C[:, 1] + 55)) > 62) & (C[:, 2] < -128)))        # the neck, and no shoulders: a collar hides its end
    m.piece(ex['lashes'], plain((30, 24, 20) if who != 'anselm' else (70, 46, 32)), obj='head', shapes=True, uvw=.4, stack=1)
    m.piece(ex['brows'], brow_look([.75 * c for c in brow], [min(1.25 * c + 8, 255) for c in brow], .1), obj='head', shapes=True, uvw=1, stack=6)
    if who == 'dobbs':
        m.piece(ex['cap'], standins.paint_crop(X), standins.curls, tris=cap, uvw=.7)
    elif 'cap' in ex:
        m.piece(ex['cap'], strands_of(X), ridge, tris=cap, uvw=.55)
    m.tress(ex['tress'])
    if 'beardmass' in ex:
        m.piece(ex['beardmass'], strands_of(X), ridge, tris=900, uvw=.6, obj='beard', shapes=True)
    if 'beard' in ex:
        m.tress(ex['beard'], obj='beard', shapes=True)
    if 'glasses' in ex:
        m.piece(ex['glasses'], standins.paint_glasses, obj='glasses', uvw=1.2)
    if 'hat' in ex:
        m.piece(ex['hat'], standins.paint_hat, standins.knit_hat, tris=1300, uvw=1, obj='headgear')


def dressed(m, start, *things, **skin):
    """Clothes from outfits.py, what is carried from props.py, and the arms that show: from `start`, 0 shoulder, 1 elbow, 2 wrist."""
    fit = Fit(m)
    d = getattr(outfits, m.name)(fit)
    for f in things:
        d.update(f(m))
    for q in d.values():                                            # a prop may have brought a bone
        for k in ('W', 'hW'):
            if k in q:
                q[k] = np.pad(q[k], ((0, 0), (0, len(m.names) - q[k].shape[1])))
    stand_in(m)
    m.arms(2000, m.X.look, start=start, **skin)
    getattr(worn, m.name)(m, d)
    worn.props(m, d)


def dobbs(m):
    dressed(m, 1.52)


def kit(m):
    dressed(m, 1.15, props.pencil, ink=.5)


def lamb(m):
    dressed(m, 1.55, props.clipboard, props.stamp)


def anselm(m):
    dressed(m, 1.22, props.knitting, dirt=.15)


def suited(m):
    """The divers: a suit from diver.py, no face, and a bone in the lens of the helmet lamp."""
    d = getattr(diver, m.name)(Fit(m))
    at, f = m.diver['lamp']
    m.add_bone('lamp', 'head', at, at + f * .05)
    for q in d.values():
        for k in ('W', 'hW'):
            if k in q:
                q[k] = np.pad(q[k], ((0, 0), (0, len(m.names) - q[k].shape[1])))
    diver.dress_up(m, d, m.name == 'moss')


marlow = moss = suited


INFO = dict(olwen=dict(ladle_bone='ladle', habit_clip='work'), dobbs=dict(habit_clip='habit'), kit=dict(habit_clip='habit'), lamb=dict(habit_clip='habit', hidden=['lamb_stamp']), anselm=dict(habit_clip='habit'))

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    BUST = 'bust' in args
    who, opt = args[0], dict(a.split('=', 1) for a in args[1:] if '=' in a)
    alive = {'alive': True} if 'alive' in args else {}
    X = getattr(heads, who, None) and getattr(heads, who)(2, **alive) or getattr(standins, who, standins.kit)(2)
    m = Human(who + ('_alive' if alive else ''), CAST[who], X)
    size = int(opt.get('size', 2048))
    m.sizes = {0: size, 1: size, 2: size // 2 if who not in ('marlow', 'moss') else 256, 3: 2048}
    globals()[who](m, **alive)
    assert abs(m.stature - TALL[who]) < .003, (who, m.stature)
    m.make(args, None)
    m.armature()
    m.build_objects()
    clips = {}
    if 'noanim' not in args and not BUST:
        import people_anim
        import cast_anim
        import diver_anim
        act = getattr(people_anim, who, None) or getattr(cast_anim, who, None) or getattr(diver_anim, who, None)
        clips = act(m, opt['only'].split(',') if 'only' in opt else None) if act else {}
    r = lambda p: [round(float(p[0]), 3), round(float(p[2]), 3), round(float(-p[1]), 3)]                     # as Godot sees it
    if who in ('marlow', 'moss'):
        export(m, dict(diver.about(m, r), **clips))
        sys.exit()
    export(m, dict(height=round(m.stature, 2), radius=.28, head_bone='head', head_objects=[f'{who}_{x}' for x in ('head', 'hair', 'beard', 'glasses', 'headgear') if x in m.objs], jaw_shape='mouth_open', eye_bones=['eye_r', 'eye_l'], eye_height=round(float(m.eye['r'][0][2]), 3), hand_bones=['prop_r', 'prop_l'],
                   mouth=r(m.to_head((0, 30, -69))), skin_material=f'{m.name}_2', hair_material=f'{m.name}_4',
                   notes='Set the blend shape mouth_open (0-1) from the voice in the mixer_applied signal of the AnimationPlayer, every frame; clips never open the mouth. prop_r and prop_l lie in the grip, x from palm to back, y toward the thumb.', **INFO.get(who, {}), **clips))
