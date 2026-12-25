"""The far corners: one small thing each where the hills would otherwise be empty for more than about twenty-five metres
(tools: measure the gaps from level.json). Each answers "who put that there?"."""
import math

import land
import numpy as np
import sets
import solids
from buildings import dry_wall, standing
from camp import driftwood, float_, net


def windmill(L, x, z):
    """Dobbs's: a canteen fan on a pole, to charge one torch. It turns."""
    y = L.land.at(x, z); m = solids.Mesh()
    m.tube("wood", [(x, y - 0.5, z), (x + 0.02, y + 3.3, z)], [0.1, 0.085], 8, bump=0.012); m.rod("steel_dark", (x, y + 3.4, z), np.array([x, y + 3.4, z]) + solids.yaw_matrix(60) @ (0, 0, -0.42), 0.03, 8); m.box("steel_dark", (0.26, 0.26, 0.5), (x + 0.02, y + 3.4, z), 60, bevel=0.03)
    r = solids.yaw_matrix(60); t = r @ (0, 0, 0.95); m.box("paint_yellow", (0.02, 0.5, 0.62), (x + t[0], y + 3.4, z + t[2]), 60); m.rod("steel_galv", (x, y + 3.4, z), (x + t[0], y + 3.4, z + t[2]), 0.02, 6)
    
    for a in (0.4, 2.5, 4.6): px, pz = x + 2.0 * math.cos(a), z + 2.0 * math.sin(a); guy = solids.Mesh(); top, end = np.array([x + 0.05 * math.cos(a), y + 2.7, z + 0.05 * math.sin(a)]), np.array([px, land.floor(L, px, pz) - 0.3, pz]); guy.tube("rope", top + (end - top) * np.linspace(0, 1, 3)[:, None], 0.012, 5); turn = np.linspace(0, math.tau, 13); guy.tube("rope", np.stack([x + 0.016 + 0.093 * np.cos(turn), y + 2.63 + 0.003 * a + 0 * turn, z + 0.093 * np.sin(turn)], 1), 0.012, 5); L.mesh(guy, solid=False, name="GuyCords", far=120)
    L.mesh(m, name="Windmill", far=220); f = r @ (0, 0, -0.36)
    L.node("Spinner", (x + f[0], y + 3.4, z + f[2]), 60, name="WindmillFan", mesh="fan_blades", axis=(0, 0, 1), speed=5.0)
    s = L.spot(x, y, z, 60, seed=41, ground=True); L.piece("toolbox", x + 0.9, L.land.at(x + 0.9, z + 0.7) - 0.2, z + 0.7, 90); s.piece("cable_bundle", 0.7, -0.4); s.piece("crate_wood_small", -1.0, 0.3, 15); s.piece("mug", -0.6, -0.5)


def fold(L, x, z, r=4.2):
    """A round fold for sheep, with one way in and a hundred years of nettles."""
    a = np.linspace(0.5, math.tau - 0.05, 22); dry_wall(L, [(x + r * math.cos(t), z + r * math.sin(t)) for t in a], 1.05, seed=61, ruin=0.55)
    s = L.spot(x, L.land.at(x, z), z, -70, seed=42, ground=True); s.piece("crate_wood_small", -1.6, 1.6, 20); s.piece("helmet", -1.2, 0.9, 40); s.piece("bottle", -0.8, 1.7)


def telescope(L, x, z, yaw):
    """For visitors. Halden Deep expected some."""
    y = L.land.at(x, z); m = solids.Mesh(); r = solids.yaw_matrix(yaw)
    m.lathe("paint_teal", [(0, 0), (0.34, 0), (0.34, 0.06), (0.12, 0.12), (0.075, 0.3), (0.07, 1.15), (0.12, 1.22), (0.05, 1.24), (0.05, 1.33), (0, 1.33)], (x, y - 0.03, z), None, 20)
    at = np.array([x, y + 1.36, z]); d = r @ (0, 0.10, -1.0); d /= np.linalg.norm(d)
    m.rod("paint_cream", at - d * 0.42, at + d * 0.45, 0.085, 18); m.rod("brass", at + d * 0.40, at + d * 0.52, 0.105, 18); m.rod("rubber", at - d * 0.42, at - d * 0.50, 0.055, 14)
    q = r @ (0, 0, 0.12); m.box("paint_red", (0.20, 0.28, 0.12), (x + q[0], y + 0.98, z + q[2]), yaw, bevel=0.02)
    L.mesh(m, name="Telescope", far=120)


def scarecrow(L, x, z, yaw):
    """Issued with a helmet, like everybody."""
    y = L.land.at(x, z); m = solids.Mesh(); r = solids.yaw_matrix(yaw); arm = r @ (0.78, 0, 0)
    m.rod("wood", (x, y - 0.4, z), (x, y + 1.72, z), 0.035, 7); m.rod("wood", (x - arm[0], y + 1.38, z - arm[2]), (x + arm[0], y + 1.30, z + arm[2]), 0.028, 7)
    m.lathe("paint_orange", [(0.0, 0.62), (0.30, 0.62), (0.24, 1.05), (0.25, 1.36), (0.10, 1.48), (0, 1.48)], (x, y, z), solids.euler(0, yaw, 2), 14, grime=0.4, squash=0.6)
    for s in (-1, 1): m.tube("paint_orange", [(x + arm[0] * 0.2 * s, y + 1.36, z + arm[2] * 0.2 * s), (x + arm[0] * 0.75 * s, y + 1.33 - 0.03 * s, z + arm[2] * 0.75 * s)], [0.10, 0.085], 9, squash=0.8, grime=0.4)
    m.rock("fabric_white", 0.13, (x, y + 1.62, z), yaw, 5, rough=0.1, squash=(0.9, 1.15, 0.95)); L.mesh(m, name="Scarecrow", far=150)
    L.piece("helmet", x, y + 1.62, z, yaw, tilt=(6, 9), collide=False)


def ribs(L, x, z, yaw):
    """Five pale arches coming up through the turf. The settlers built a wall up to them, and stopped, and walked home."""
    m = solids.Mesh(); r = solids.yaw_matrix(yaw)
    for i, (h, w) in enumerate(((1.7, 1.9), (2.7, 2.5), (3.1, 2.8), (2.4, 2.5), (1.3, 1.9))):
        o = np.array([0, 0, (i - 2) * 2.3]); half = i in (1, 4); t = np.linspace(0, 0.62 if half else 1, 18)
        p = np.stack([-w * np.cos(t * math.pi), h * np.sin(t * math.pi) ** 0.8 - 0.5, o[2] + 0.35 * np.sin(t * math.pi)], 1) @ r.T
        y = np.array([L.land.at(x + a, z + b) for a, b in ((p[0][0], p[0][2]), (p[-1][0], p[-1][2]))]).min()
        m.tube("mat_bone", p + (x, y, z), [0.20, 0.17, 0.14, 0.17, 0.08 if half else 0.20], 11, bump=0.08, seed=20 + i, grime=0.35)
    L.mesh(m, name="stone_Ribs", far=260)


def dinghy(L, x, z, yaw):
    """Upside down on two logs, with somebody's bed roll in the dry."""
    y = L.land.at(x, z) + 0.42; m = solids.Mesh(); r = solids.yaw_matrix(yaw); u = np.linspace(-1, 1, 25); v = np.linspace(-1, 1, 13); U, V = np.meshgrid(u, v, indexing="ij")
    beam = 0.72 * np.clip(1 - np.where(U > 0, U, -U * 0.72) ** 2.6, 0.02, 1); q = np.stack([beam * np.sign(V) * np.abs(V) ** 0.75, 0.62 * (1 - np.abs(V) ** 2.4) * (0.78 + 0.22 * np.sqrt(beam / 0.72)), U * 1.9], -1).reshape(-1, 3)
    idx = []; k = len(v)
    for i in range(len(u) - 1):
        for j in range(k - 1): a = i * k + j; idx += [(a, a + 1, a + k), (a + 1, a + k + 1, a + k)]
    idx = np.array(idx); p = q @ r.T + (x, y, z); n = solids.normals(p, idx, p - (x, y - 0.6, z)); m.add("paint_teal", p, n, idx); m.add("wood_dark", p - n * 0.03, -n, idx[:, ::-1])
    m.tube("wood", np.stack([np.zeros(9), 0.62 + 0.02 * np.ones(9), np.linspace(-1.8, 1.75, 9)], 1) @ r.T + (x, y, z), 0.035, 6)
    for s in (-1.0, 1.0): c = r @ (0, 0, s); e = r @ (0.95, 0, 0); m.rod("wood", (x + c[0] - e[0], y - 0.12, z + c[2] - e[2]), (x + c[0] + e[0], y - 0.10, z + c[2] + e[2]), 0.12, 9)
    L.mesh(m, name="Dinghy", far=130)
    chocks = []
    for s in (-1.0, 1.0):
        for e in (-0.75, 0.75): p = r @ (e, 0, s) + (x, 0, z); f = land.floor(L, p[0], p[2]); chocks.append(("wood_dark", (p[0], min(f, y - 0.25) - 0.15, p[2]), (p[0], y - 0.16, p[2]), (0.24, 0.2)))
    L.bars("DinghyChocks", *chocks)
    s = L.spot(x, L.land.at(x, z), z, yaw, seed=44, ground=True); s.piece("boots", 1.2, 0.4, 60); s.piece("tin", 1.3, -0.3); s.piece("bottle", 1.5, 0.1); s.piece("book", 1.1, -0.8, 30)


def three_stones(L, x, z):
    """Three of the settlers' stones, out on their own. Anselm has knitted for the small one."""
    m = solids.Mesh(); g = L.land
    for i, (dx, dz, h) in enumerate(((0, 0, 2.3), (1.5, 0.7, 1.9), (2.5, 2.0, 1.1))): standing(m, x + dx, g.at(x + dx, z + dz), z + dz, h + 0.3, 0.7 if i < 2 else 0.5, 0.42, 40 + 25 * i, (3 - 3 * i, 2), 70 + i)
    L.mesh(m, name="stone_Three", far=200)
    k = solids.Mesh(); y = g.at(x + 2.5, z + 2.0) + 0.82; t = np.linspace(0, math.tau, 18)
    for i in range(2): k.tube(("paint_red", "paint_yellow")[i], np.stack([x + 2.5 + 0.27 * np.cos(t), y + 0.075 * i + 0.015 * np.sin(3 * t), z + 2.0 + 0.24 * np.sin(t)], 1), 0.055, 8)
    k.tube("paint_red", [(x + 2.62, y, z + 1.78), (x + 2.66, y - 0.22, z + 1.72), (x + 2.64, y - 0.48, z + 1.73)], [0.06, 0.055], 8, squash=0.5); L.mesh(k, solid=False, name="Scarf", far=60)


def build(L):
    g = L.land; S = lambda f, x, z, yaw, **k: L.set(f, x, g.at(x, z), z, yaw, ground=True, **k)
    windmill(L, -2, -62); ribs(L, -84, 28, 25); telescope(L, -82, -44, 95); dinghy(L, 6, 139, 35); three_stones(L, 27, -59); scarecrow(L, 8, 86, -120); fold(L, -76, -67)
    S(sets.survey_camp, -46, 113, 150, lamp=False); S(sets.tea_break, 19, -87, 40, lamp=False); S(sets.tea_break, -25, -12, 200, lamp=False); S(sets.half_done, -61, 17, -30, lamp=False)
    net(L, -20, 137, 0, 71, 0.9); driftwood(L, -22, 139, 2.6, 20, 72)
    from wild import cairn, nest
    cairn(L, -92, -22, 8, 1.1); cairn(L, -5, -92, 9, 0.7)
    m = solids.Mesh()
    for i, (x, z) in enumerate(((-91, -20.5), (-89.5, -23), (-7, -90.5))): nest(L, m, x, z, 40 + i)
    L.mesh(m, solid=False, name="NestsFar", far=60)
