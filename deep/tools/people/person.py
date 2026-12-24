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
import heads
from cast import CAST
from flesh import F, fbm, noise
from human import Human, export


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
    ex = {q.name: q for q in heads.olwen_extras(heads.olwen(1))}          # cloth and hair do not need the finest skin
    line = lambda C: (C[:, 2] < np.interp(C[:, 1], [-150, -112, -98, -86, -66, -44, -24, -4, 30], [-70, -58, -30, -4, 26, 50, 64, 76, 84]) + 14)
    m.head(4700, keep=line)
    m.piece(ex['lashes'], plain((34, 24, 19)), obj='head', shapes=True, uvw=.4, stack=1)
    m.piece(ex['brows'], brow_look((92, 64, 46), (120, 90, 66), .15), obj='head', shapes=True, uvw=1, stack=6)
    sc = lambda q: (*heads.paint_scarf(q), 0.0)
    m.piece(ex['scarf'], sc, weave, tris=1300, uvw=.8)
    m.piece(ex['knot'], lambda q: (*heads.paint_scarf(q, flat=q.uv * 1000), 0.0), lambda q: fbm(q.C.astype(F), .12, 3, .5, 7) * F(.00022), tris=560, uvw=.8).crevice = .12
    m.piece(ex['hair'], hair_look(X), hair_relief, uvw=.8, stack=14)
    m.piece(ex['wisps'], hair_look(X), None, uvw=1, stack=8)


def vance(m, alive=False):
    X = m.X
    ex = {q.name: q for q in heads.vance_extras(heads.vance(1, alive), alive)}
    m.head(7600, keep=lambda C: C[:, 2] < np.interp(C[:, 1], *flesh.LINE.T) + 16)
    m.piece(ex['lashes'], plain((24, 18, 16)), obj='head', shapes=True, uvw=.4, stack=1)
    m.piece(ex['brows'], brow_look((40, 30, 25), (72, 58, 50), .2), obj='head', shapes=True, uvw=1, stack=6)
    m.piece(ex['cap'], lambda q: (*hair.hair_color(q.C.astype(F), np.ones(len(q.C), F), *X.hairs), 0.0), lambda q: hair.hair_height(q.C.astype(F)) * F(.001), tris=1100, uvw=.55)
    m.piece(ex['hair'], hair_look(X), hair_relief, uvw=1, stack=20)
    m.piece(ex['wisps'], hair_look(X), None, uvw=1, stack=8)


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    who, opt = args[0], dict(a.split('=', 1) for a in args[1:] if '=' in a)
    alive = {'alive': True} if 'alive' in args else {}
    X = getattr(heads, who)(2, **alive)
    m = Human(who + ('_alive' if alive else ''), CAST[who], X)
    size = int(opt.get('size', 2048))
    m.sizes = {0: size, 1: size, 2: size if who == 'vance' else size // 2}
    globals()[who](m, **alive)
    m.make(args, None)
    m.armature()
    m.build_objects()
    export(m, {})
