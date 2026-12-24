"""Shared set-up: reuse the creature modelling library, but write to models/people."""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '../creatures_b')]
import numpy as np  # noqa: E402
import sdf  # noqa: E402
import build  # noqa: E402

build.OUT = os.path.join(build.ROOT, 'deep/game/models/people')
TMP = build.TMP


def _eval(self, P, mat=False, band=0.04, cell=0.09):
    """Scene.eval, but forked for a few hundred points already: small meshes with many shapes gain most."""
    P = np.ascontiguousarray(P, sdf.F)
    ijk = np.floor(P / cell).astype(np.int64)
    ijk -= ijk.min(0)
    n = ijk.max(0) + 1
    key = (ijk[:, 0] * n[1] + ijk[:, 1]) * n[2] + ijk[:, 2]
    order = np.argsort(key, kind='stable')
    groups = np.split(order, np.flatnonzero(np.diff(key[order])) + 1)
    d = sdf.shared(len(P))
    M = sdf.shared((len(P), len(self.mats))) if mat else None
    self._index()

    def run(g):
        Q = P[g]
        r = self._block(Q, self.near(Q.min(0), Q.max(0), band), mat)
        if mat:
            d[g], M[g] = r
        else:
            d[g] = r
    if len(P) > 500:
        sdf.forked(groups, run, 6)
    else:
        for g in groups:
            run(g)
    return (d, M) if mat else d


sdf.Scene.eval = _eval


class Model(build.Model):
    """Creature model with a texture size per texture set and a final change of scale."""
    sizes = {}

    def bake(self, paint, size=2048, only=None, **kw):
        self.tex = {}
        for ts in np.unique(self.tset):
            if only is None or int(ts) in only:
                self._bake(paint, int(ts), self.sizes.get(int(ts), size), **kw)
        self.tex = {int(ts): {k: os.path.join(TMP, f'{self.name}{ts or ""}_{k}.jpg') for k in ('albedo', 'orm', 'normal', 'emit')}
                    for ts in np.unique(self.tset)}

    def rescale(self, k):
        """Shrink rig, meshes and motion together, so that work can be done at a handy size."""
        import bpy
        from mathutils import Matrix
        S = Matrix.Scale(k, 4)
        self.arm.data.transform(S)
        for o in self.meshes:
            nor = [c.vector.copy() for c in o.data.corner_normals]
            o.data.transform(S)
            o.data.normals_split_custom_set(nor)
        for a in bpy.data.actions:
            for fc in a.fcurves:
                if fc.data_path.endswith('location'):
                    for p in fc.keyframe_points:
                        p.co[1] *= k
                    fc.update()
