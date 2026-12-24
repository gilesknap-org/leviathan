"""Bakes this level's own models into props/*.res: feeder, node, valve, clot, blood cell. Run from deep/tools/world:
.tools/venv/bin/python ../../game/levels/l4_fever/props.py && ../run.sh headless --script res://levels/l4_fever/bake_props.gd"""
import json
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[2] / "tools/world")]
import export
import field
import solids
from membranes import RIB, SICK, VESSEL, MAT, sheet, bulb


def grid(material, P, colour, both=False, outward=None):
    m = solids.Mesh()
    n, k = P.shape[:2]; v = P.reshape(-1, 3)
    i = np.arange((n - 1) * k).reshape(n - 1, k)[:, :-1].ravel()
    idx = np.concatenate([np.stack([i, i + 1, i + k + 1], 1), np.stack([i, i + k + 1, i + k], 1)])
    nrm = solids.normals(v, idx)
    if outward is not None and ((v - np.asarray(outward)) * nrm).sum() < 0:
        idx, nrm = idx[:, ::-1], -nrm
    f = lambda a: np.broadcast_to(np.asarray(a, float), (n, k)).ravel()
    m.add(material, v, nrm, idx, *[f(c) for c in colour])
    return m


def sphere(seg, rows):
    t, a = np.linspace(0, math.pi, rows + 1), np.linspace(0, 2 * math.pi, seg + 1)
    return np.meshgrid(t, a, indexing="ij")


def feeder():
    m = solids.Mesh()
    T, A = sphere(20, 14)
    r = 1 + 0.10 * np.abs(np.sin(A * 4 + T)) - 0.12 * np.exp(-((T - math.pi) / 0.3) ** 2)
    P = np.stack([np.sin(T) * np.cos(A) * r, 1 - np.cos(T) * 1.15 * r, np.sin(T) * np.sin(A) * r], -1)
    m.merge(grid(MAT + "sicklamp", P, (0.1, 0.15, 0.5, 1.0), outward=(0, 1, 0)))
    for i in range(6):          # roots that grip the wall and climb the bulb
        a = i * math.pi / 3 + 0.2 * math.sin(i * 7)
        p = [(math.cos(a) * (2.0 + 0.3 * (i % 2)), -0.06, math.sin(a) * (2.0 + 0.3 * (i % 2))), (math.cos(a) * 1.35, 0.12, math.sin(a) * 1.35),
             (math.cos(a) * 1.08, 0.6, math.sin(a) * 1.08), (math.cos(a + .2) * 1.05, 1.3, math.sin(a + .2) * 1.05), (math.cos(a + .3) * 0.6, 1.95, math.sin(a + .3) * 0.6)]
        m.tube(SICK, solids.smooth_path(p, 0.2), [0.10, 0.22, 0.15, 0.09, 0.03], 7, cap=False, wear=0.2, grime=0.0, wet=0.5)
    return m


def node():
    m = solids.Mesh()
    T, A = sphere(26, 18)
    lump = np.array([field.cells(math.sin(t) * math.cos(a) * 2 + 5, math.cos(t) * 2, math.sin(t) * math.sin(a) * 2, 4)[0] for t, a in zip(T.ravel(), A.ravel())]).reshape(T.shape)
    r = 0.92 + 0.28 * (0.6 - np.minimum(lump, 1))
    P = np.stack([np.sin(T) * np.cos(A) * r, 1.15 - np.cos(T) * 1.1 * r, np.sin(T) * np.sin(A) * r], -1)
    m.merge(grid("x", P, (0.0, 0.0, 0.5, 0.0), outward=(0, 1.15, 0)))
    for i in range(7):
        a = i / 7
        t, s = np.meshgrid(np.linspace(0, 1, 14), np.linspace(-1, 1, 9), indexing="ij")
        wide = 0.72 * np.sin(np.clip(t * 0.86 + 0.14, 0, 1) * math.pi) ** 0.7 + 0.02
        rad = 1.05 + 0.42 * np.sin(t * math.pi * 0.72) - 0.95 * t ** 2.2
        ang = a * 2 * math.pi + s * wide / np.maximum(rad, 0.35) * 0.9
        rad = rad + 0.10 * np.abs(s) + 0.05 * (i % 2) + 0.05 * np.cos(s * 6) * t
        P = np.stack([np.sin(ang) * rad, 0.05 + 2.45 * np.sin(t * math.pi / 2 * 0.98), -np.cos(ang) * rad], -1)
        m.merge(grid("x", P, (1.0, t, (i * 0.37) % 1.0, a), outward=(0, 1, 0)))
    for i in range(11):
        a = i / 11 * 2 * math.pi; l = 2.4 + 0.9 * ((i * 5) % 3) / 2
        p = solids.smooth_path([(math.sin(a) * 0.8, 0.5, -math.cos(a) * 0.8), (math.sin(a) * 1.4, 0.16, -math.cos(a) * 1.4), (math.sin(a + .15) * l, 0.0, -math.cos(a + .15) * l)], 0.25)
        m.tube("x", p, [0.26, 0.17, 0.04], 7, cap=False, wear=0.0, grime=0.0, wet=0.3)
    return m


def valve():
    m = solids.Mesh()
    a, r = np.meshgrid(np.linspace(0, 2 * math.pi, 133), np.linspace(1.18, 0.02, 14), indexing="ij")
    for z in (-1, 1):
        P = np.stack([np.cos(a) * r, np.sin(a) * r, np.full(a.shape, 0.06 * z)], -1)
        m.merge(grid("x", P, ((1.18 - r) / 1.16, a * 11 / (2 * math.pi) % 1, (z + 1) / 2), outward=(0, 0, 0)))
    return m


def clot(seed=3):
    T, A = sphere(36, 16)
    n = np.array([field.noise(math.cos(a) * 1.3 + seed, seed, math.sin(a) * 1.3, 7) for a in A.ravel()]).reshape(A.shape)
    s = np.sin(T); rim = 1 + 0.16 * n
    y = -np.cos(T) * 0.55 - np.where(np.cos(T) < 0, 0.20 * (1 - s ** 2) ** 1.0 * 1.0, 0)      # a shallow dish on top
    f = np.array([field.cells(math.cos(a) * q * 3.2, 0.0, math.sin(a) * q * 3.2, 9)[0] for q, a in zip(s.ravel(), A.ravel())]).reshape(A.shape)
    P = np.stack([np.cos(A) * s ** 0.8 * rim * 2.5, y + 0.10 * (0.5 - np.minimum(f, 1)), np.sin(A) * s ** 0.8 * rim * 2.5], -1)
    m = grid(VESSEL, P, (0.25 + 0.4 * (f > 0.6), 0.12, 0.4, 0.75), outward=(0, 0, 0))
    g = np.random.default_rng(seed)
    for i in range(9):      # threads that hold it together
        a = g.uniform(0, 6.28); b = a + g.uniform(1.6, 2.8)
        q = np.linspace(0, 1, 9)[:, None]; e0, e1 = np.array([math.cos(a), 0, math.sin(a)]) * 2.35, np.array([math.cos(b), 0, math.sin(b)]) * 2.35
        m.tube(RIB, e0 + (e1 - e0) * q + np.array([0, 1, 0]) * (0.36 + 0.05 * np.sin(q * 9 + i)), 0.045, 5, cap=False, wear=0.1, grime=0.05, wet=0.5)
    return m


def cell():
    T, A = sphere(14, 8); s = np.sin(T)
    P = np.stack([np.cos(A) * s, -np.cos(T) * (0.16 + 0.20 * s ** 3), np.sin(A) * s], -1)
    return grid(VESSEL, P, (0.0, 0.3, 0.2, 1.0), outward=(0, 0, 0))


def infant():
    """A warden the size of a dog, curled up: pale plates over a soft body."""
    T, A = sphere(22, 14); s = np.sin(T)
    P = np.stack([np.cos(A) * s * 0.36, 0.24 - np.cos(T) * 0.25 * (1 - 0.1 * np.sin(A)), np.sin(A) * s * 0.5 + 0.05], -1)
    m = grid(VESSEL, P, (0.05, 0.2, 0.6, 0.6), outward=(0, 0.24, 0))
    for i in range(6):      # plates along the back, each over the next
        k = i / 5; a = np.linspace(-1.15, 1.15, 11); z = 0.42 - 0.80 * k; r = 0.40 * math.sin(math.pi * (0.22 + 0.62 * k)) ** 0.7 + 0.03
        rows = [np.stack([np.sin(a) * r * q, 0.22 + np.cos(a) * r * q * 0.80, np.full(11, z + dz)], 1) for q, dz in ((1.10, 0.09), (1.06, 0.0), (0.92, -0.10))]
        m.merge(grid(RIB, np.array(rows), (0.0, 0.0, 0.7, 0.8), outward=(0, 0.1, z)))
    T, A = sphere(14, 9); s = np.sin(T)
    m.merge(grid(RIB, np.stack([np.cos(A) * s * 0.19, 0.16 - np.cos(T) * 0.14, -0.50 + np.sin(A) * s * 0.23], -1), (0.0, 0.0, 0.8, 0.8), outward=(0, 0.16, -0.5)))
    for x in (-0.09, 0.09):
        bulb(m, (x, 0.20, -0.69), 0.032, MAT + "lamp", 8, 5, 1.0)
    for x in (-1, 1):
        for z in (-0.28, 0.02, 0.30):
            m.tube(VESSEL, solids.smooth_path([(x * 0.26, 0.16, z), (x * 0.42, 0.12, z - 0.06), (x * 0.40, 0.02, z - 0.20)], 0.06), [0.07, 0.05, 0.035], 7, wear=0.1, grime=0.0, wet=0.6)
    return m


def cilia(seed=5, name="cilia"):
    """A tuft of long hairs."""
    g = np.random.default_rng(seed); m = solids.Mesh(); mat = MAT + name
    for i in range(20):
        a, r = i * 2.4, 0.36 * math.sqrt((i + 0.5) / 20); h = g.uniform(0.30, 0.80); f = g.uniform(0, 6.28); w = g.uniform(0.007, 0.013); b = g.uniform(0.06, 0.26)
        t = np.linspace(0, 1, 5); x = math.cos(a) * r + math.cos(f) * b * t ** 2; z = math.sin(a) * r + math.sin(f) * b * t ** 2
        k = np.array([-math.sin(f), 0, math.cos(f)]); c = np.stack([x, h * t, z], 1); wide = (w * (1 - t) ** 0.6 + 0.003)[:, None]
        v = np.concatenate([c - k * wide, c + k * wide]); idx = np.concatenate([[[j, j + 1, j + 5], [j + 1, j + 6, j + 5]] for j in range(4)])
        m.add(mat, v, np.tile([math.cos(f), 0.6, math.sin(f)], (10, 1)) / 1.166, idx, np.tile(t, 2), g.uniform(), 0.1)
    return m


def villi(seed=6, name="cilia"):
    """A patch of short fat fingers."""
    g = np.random.default_rng(seed); m = solids.Mesh(); mat = MAT + name
    for i in range(11):
        a, r = i * 2.4, 0.30 * math.sqrt((i + 0.5) / 11); h = g.uniform(0.10, 0.26) * (1.3 - r * 2); w = g.uniform(0.035, 0.055)
        T, A = np.meshgrid(np.linspace(0, 1, 5), np.linspace(0, 2 * math.pi, 7), indexing="ij"); q = w * (0.75 + 0.5 * np.sin(T * 2.6)) * np.sqrt(np.clip(1 - T ** 5, 0, 1))
        P = np.stack([math.cos(a) * r + np.sin(A) * q + 0.05 * math.cos(a) * T, h * T, math.sin(a) * r - np.cos(A) * q + 0.05 * math.sin(a) * T], -1)
        m.merge(grid(mat, P, (T, g.uniform(), 0.7), outward=(math.cos(a) * r, h / 2, math.sin(a) * r)))
    return m


def cups(seed=7):
    """Little open cups, like barnacles made of skin."""
    g = np.random.default_rng(seed); m = solids.Mesh()
    for i in range(6):
        a, r = i * 2.4, 0.26 * math.sqrt((i + 0.3) / 6); s = g.uniform(0.07, 0.15)
        T, A = np.meshgrid(np.linspace(0, 1, 6), np.linspace(0, 2 * math.pi, 10), indexing="ij"); q = s * np.interp(T, [0, .3, .7, .85, 1], [1.25, .85, .8, .62, .12]); y = s * 1.3 * np.interp(T, [0, .3, .7, .85, 1], [0, .4, 1, 1.02, .55])
        P = np.stack([math.cos(a) * r + np.sin(A) * q, y, math.sin(a) * r - np.cos(A) * q], -1)
        m.merge(grid(RIB, P, (0.1 + 0.6 * (T > 0.9), 0.0, g.uniform(), 0.7), outward=(math.cos(a) * r, y.mean() * 0.4, math.sin(a) * r)))
    return m


if __name__ == "__main__":
    out = export.BUILD / "l4_fever/props.bin"
    blob = export.Blob(out)
    table = {f.__name__: blob.mesh(f()) for f in (feeder, node, valve, clot, cell, infant, cilia, villi, cups)}
    table.update({n + "_sick": blob.mesh(f(name="cilia_sick")) for n, f in (("cilia", cilia), ("villi", villi))})
    blob.f.close()
    (out.parent / "props.json").write_text(json.dumps(table))
    print({k: sum(s["i"][1] // 12 for s in v) for k, v in table.items()}, "triangles")
