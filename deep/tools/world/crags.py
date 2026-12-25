"""Lays a scanned cliff over a level's own rock. A level's scans.py (docs/LOOK.md) calls these; scan_models.py writes what comes out."""
import importlib.util
import sys

import numpy as np
from scipy import ndimage

import export
import names  # noqa: F401  before a level folder with a textures.py of its own comes first on the path
from solids import normals

LEVELS = export.HERE.parents[1] / "game/levels"
STEP = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def level(id):
    """The level as its layout.py carves it: only the rock is of use here."""
    sys.path.insert(0, str(LEVELS / id))
    spec = importlib.util.spec_from_file_location("layout", LEVELS / id / "layout.py")
    mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)
    L = mod.make()
    L._finish_rooms(); L._finish_halls()
    return L


def relief(s, part=(0, 1), flip=False):
    """A scanned face as u, v (0 to 1 along and up) and how far each point stands out. Its own lean goes, its ledges stay."""
    x, y, z = s.v.T
    if s.n[:, 2].mean() < 0:
        x, z = -x, -z
    u, v = (x - x.min()) / np.ptp(x), (y - y.min()) / np.ptp(y)
    keep = (u >= part[0]) & (u <= part[1])
    u = (u - part[0]) / (part[1] - part[0])
    if flip:
        u = 1 - u
    fit = np.stack([np.ones_like(u), u, u * u, v, v * v], 1)
    d = z - fit @ np.linalg.lstsq(fit, z, rcond=None)[0]
    return u, v, d - np.percentile(d, 30), keep


def cling(L, face, at, yaw, size, reach=6.0, out=1.0, foot=None, part=(0, 1), flip=False, deep=0.5, step=0.25):
    """A scan pressed onto the rock like clay, following every bend, open where there is a tunnel mouth.

    L      the level, from level(id)
    face   the scan, thinned: one(scan(asset, mat)).thin(tris)
    at     a point in the open air before the middle of the patch
    yaw    which way the wall looks, as kit pieces: 0 to -Z, 90 to -X, 180 to +Z, -90 to +X
    size   metres along the wall and up it; reach: how far behind `at` the wall may lie
    out    times the scan's own relief
    foot   floor height: up to 2.3 m above it nothing stands out more than a hand, so that no way gets narrower
    """
    at = np.array(at, float)
    a = np.radians(yaw); toward = np.array([-np.sin(a), 0, -np.cos(a)]); along = np.array([toward[2], 0, -toward[0]])
    u, v, d, keep = relief(face, part, flip)
    # The wall as a picture of depths: from the open air back to the first stone
    nu, nv, nd = (int(np.ceil(q / step)) + 1 for q in (*size, reach))
    U, V, D = np.meshgrid(np.linspace(-.5, .5, nu) * size[0], np.linspace(-.5, .5, nv) * size[1], np.arange(nd) * step, indexing="ij")
    p = at + U[..., None] * along + V[..., None] * np.array([0, 1, 0]) - D[..., None] * toward
    lo = p.reshape(-1, 3).min(0) - 1; shape = tuple(int(n) for n in np.ceil((p.reshape(-1, 3).max(0) + 1 - lo) / step).astype(int) + 1)
    grid, _ = L.sample(lo, shape, step)
    solid = ndimage.map_coordinates(grid, ((p - lo) / step).reshape(-1, 3).T, order=1).reshape(nu, nv, nd)
    first = np.argmax(solid > 0, 2)
    miss = ~(solid > 0).any(2)
    k = np.clip(first, 1, nd - 1); g0, g1 = np.take_along_axis(solid, k[..., None] - 1, 2)[..., 0], np.take_along_axis(solid, k[..., None], 2)[..., 0]
    hit = (k - 1 + np.clip(-g0 / np.maximum(g1 - g0, 1e-4), 0, 1)) * step
    # Under the floor and over the roof the wall goes on as it was at the edge
    inside = first == 0
    if inside.all():
        raise SystemExit("cling: `at` lies in the rock")
    near = ndimage.distance_transform_edt(inside & ~miss, return_distances=False, return_indices=True)
    hit, miss = hit[tuple(near)], miss[tuple(near)]
    # A step in the wall is an opening or a corner: the patch dives into the rock there
    rough = ndimage.maximum_filter(hit, 3) - ndimage.minimum_filter(hit, 3)
    gap = miss | (rough > 1.6)
    calm = ndimage.distance_transform_edt(~gap) * step
    # Smoothed, and up high over the knobs of the level's own rock, or they would come through everywhere
    flat = hit[tuple(ndimage.distance_transform_edt(gap, return_distances=False, return_indices=True))]
    low = ndimage.gaussian_filter(flat, 1.2); high = ndimage.gaussian_filter(ndimage.minimum_filter(flat, 5), 1.5)
    up = 1.0 if foot is None else STEP(foot + 2.0, foot + 3.5, at[1] + np.linspace(-.5, .5, nv) * size[1])
    hit = low + (high - low) * up
    q = np.stack([np.clip(u, 0, 1) * (nu - 1), np.clip(v, 0, 1) * (nv - 1)])
    hit, calm = (ndimage.map_coordinates(m, q, order=1) for m in (hit, calm))
    h = at[1] + (v - .5) * size[1]
    d = np.clip(d * out, -.25, 1.8) + .12
    if foot is not None:
        d = np.minimum(d, .10 + 1.7 * STEP(foot + 2.3, foot + 4.0, h))
    hide = np.minimum.reduce([STEP(0, .08, u), STEP(1, .92, u), STEP(0, .06, v), STEP(1, .92, v), STEP(.25, 1.0, calm)])
    d = d * hide - deep * (1 - hide)
    p = at + ((u - .5) * size[0])[:, None] * along + ((v - .5) * size[1])[:, None] * np.array([0, 1, 0]) + (d - hit)[:, None] * toward
    i = face.i[(keep & (calm > .3))[face.i].all(1)]
    n = normals(p, i)
    if (n @ (toward + [0, .2, 0])).mean() < 0:
        i = i[:, ::-1]; n = normals(p, i)
    used, inv = np.unique(i, return_inverse=True)
    print(f"  cling: {len(i)} triangles, stands out {np.percentile(d, 50):.2f} m mostly, {d.max():.2f} at most, {100 * gap.mean():.0f}% left open")
    return type(face)(face.mat, p[used], n[used], face.uv[used], inv.reshape(-1, 3))
