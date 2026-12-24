"""Joint layout shared by the glove sculpt, the armature and the animator.

Hand space (right hand): wrist at the origin, +Y to the fingers, +Z out of the back of the hand, thumb at -X.
"""
import math
import numpy as np
from mathutils import Matrix, Vector

V = Vector
UPPER, FORE = .300, .275
SHOULDER = {'r': V((.205, -.045, -.285)), 'l': V((-.205, -.045, -.285))}
FINGERS = ('index', 'middle', 'ring', 'pinky')
# name: (mcp position, splay deg, lengths, radii at joints)
FDEF = {
    'index': ((-.0365, .094, .000), 5.5, (.045, .0275, .0205), (.0136, .0124, .0116, .0108)),
    'middle': ((-.0120, .099, .0030), 1.2, (.0490, .0310, .0215), (.0138, .0126, .0117, .0109)),
    'ring': ((.0125, .094, .0015), -3.0, (.0455, .0290, .0210), (.0134, .0122, .0114, .0106)),
    'pinky': ((.0350, .083, -.0030), -9.0, (.0370, .0225, .0190), (.0124, .0112, .0105, .0098)),
}
REST_FLEX = (8, 14, 9)
THUMB = [V((-.028, .022, -.012)), V((-.0590, .0530, -.0230)), V((-.0790, .0820, -.0300)), V((-.0890, .1050, -.0325))]
THUMB_R = (.0200, .0168, .0142, .0122)
THUMB_DORSAL = V((-.62, -.10, .72))


def frame(p, d, dorsal):
    y = d.normalized()
    z = (dorsal - y * dorsal.dot(y)).normalized()
    x = y.cross(z)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = p
    return m


def finger_joints(f):
    """Joint positions and bone frames of a finger in the rest pose, right hand."""
    p, splay, ln, _ = FDEF[f]
    p = V(p)
    m = Matrix.Translation(p) @ Matrix.Rotation(math.radians(splay), 4, 'Z')
    out = []
    for i in range(3):
        m = m @ Matrix.Rotation(math.radians(-REST_FLEX[i]), 4, 'X')
        out.append(m.copy())
        m = m @ Matrix.Translation((0, ln[i], 0))
    return out, m.translation.copy()


def chains():
    """{finger: (frames[3], tip, radii[4])} for the right hand."""
    c = {f: (*finger_joints(f), FDEF[f][3]) for f in FINGERS}
    fr = [frame(THUMB[i], THUMB[i + 1] - THUMB[i], THUMB_DORSAL) for i in range(3)]
    c['thumb'] = (fr, THUMB[3].copy(), THUMB_R)
    return c


def mirror(m):
    """Mirror a bone frame in x, keeping it right handed with the same Y and Z meaning."""
    y = m.col[1].to_3d()
    z = m.col[2].to_3d()
    s = V((-1, 1, 1))
    y, z = y * s, z * s
    r = Matrix((y.cross(z), y, z)).transposed().to_4x4()
    r.translation = m.translation * s
    return r


def rest():
    """{bone: (parent, world matrix, length)} for both arms, model space."""
    b = {'root': (None, Matrix(), .1)}
    ch = chains()
    for s in 'rl':
        sh = SHOULDER[s]
        def T(y):
            return Matrix.Translation(sh + V((0, y, 0)))
        b[f'shoulder_{s}'] = ('root', T(-.05), .05)
        b[f'upper_arm_{s}'] = (f'shoulder_{s}', T(0), UPPER)
        b[f'forearm_{s}'] = (f'upper_arm_{s}', T(UPPER), FORE)
        hm = T(UPPER + FORE)
        b[f'hand_{s}'] = (f'forearm_{s}', hm, .09)
        for f, (fr, tip, _) in ch.items():
            for i in range(3):
                m = fr[i] if s == 'r' else mirror(fr[i])
                end = fr[i + 1].translation if i < 2 else tip
                b[f'{f}_{i + 1}_{s}'] = (f'hand_{s}' if i == 0 else f'{f}_{i}_{s}', hm @ m,
                                         (end - fr[i].translation).length)
    return b
