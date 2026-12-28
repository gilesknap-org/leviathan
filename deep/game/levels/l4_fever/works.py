"""What Halden left in her: pipes, signs, the relay room, the lamps and steel of the bore."""
import math

import numpy as np

import body
import names
import solids
from membranes import MAT, SICK, VESSEL, Walls, strand
from tissue import ring_at

SIZE = dict(f_=(1.2, 0.75), sign_days=(0.9, 0.9), poster_down=(0.8, 1.12), poster_sleep=(0.8, 1.12), poster_amber=(0.8, 1.12))


def sign(m, name, x, y, z, yaw, posts=0.0, scale=1.0, roll=0.0, bolts=0.45):
    """A plate whose face looks along -Z of yaw. y: its middle. posts: legs of that length below the middle; without, two bolts go back that far."""
    w, h = next(v for k, v in SIZE.items() if name.startswith(k)); w *= scale; h *= scale
    k = solids.Mesh()
    k.box("steel_dark", (w + 0.06, h + 0.06, 0.03), (0, 0, 0.02)); k.quad((MAT if name.startswith("f_") else "") + name, w, h, (0, 0, -0.004))
    for s in (-1, 1):
        if posts:
            k.beam("steel_dark", (s * w * 0.4, -posts, 0.06), (s * w * 0.4, h * 0.45, 0.06), (0.085, 0.085), grime=0.4)
        else:
            k.rod("steel", (s * w * 0.4, h * 0.36, -0.03), (s * w * 0.4, h * 0.36, bolts), 0.03, 6)      # long bolts, into her
    m.merge(k, (x, y, z), solids.yaw_matrix(yaw) @ solids.euler(z=roll))


def wall_sign(m, W, name, frm, to, height=1.7, scale=1.0, roll=0.0):
    """Bolted to the living wall found from `frm` towards `to`."""
    o = np.array([frm[0], frm[1] + height, frm[2]], float); d = np.array([to[0] - frm[0], 0, to[2] - frm[2]], float); d /= np.linalg.norm(d)
    hit = W.ray(o, d, 14)
    if hit:
        # Clear of the folds: as far out as the proudest corner
        side = np.array([-d[2], 0, d[0]]); starts = [o + (side * s + (0, h, 0)) * scale for s in np.linspace(-0.6, 0.6, 9) for h in np.linspace(-0.38, 0.38, 5)]
        reach = min(np.linalg.norm(q[0] - a) for a in [o, *starts] if (q := W.ray(a, d, 14)))
        far = max(np.linalg.norm(q[0] - a) for a in starts if (q := W.ray(a, d, 14)) and np.linalg.norm(q[0] - a) < reach + 1)
        p = o + d * (reach - 0.12)
        sign(m, name, *p, math.degrees(math.atan2(d[0], d[2])), scale=scale, roll=roll, bolts=max(0.45, far - reach + 0.2))
        return p


def pipe(m, points, r=0.4, material="paint_mustard", every=3.2, seed=1):
    p = solids.fillet(points, r * 2.2, 6); m.tube(material, p, r, 16, cap=True, grime=0.45, wear=0.25)
    for a, b in zip(points, points[1:]):
        a, b = np.array(a, float), np.array(b, float); l = np.linalg.norm(b - a); u = (b - a) / max(l, 1e-6)
        for i in range(1, int(l / every) + 1):
            if i * every < l - r * 2.4:
                m.lathe("steel_dark", [(r, -0.06), (r + 0.09, -0.06), (r + 0.09, 0.06), (r, 0.06)], a + u * i * every, solids.look_basis(u), 16, grime=0.3)


def wound(m, at, d, r, seed=1):
    """Swollen lips where a pipe goes through her skin, and the amber that wept out."""
    B = solids.look_basis(d); a = np.linspace(0, 2 * math.pi, 25); g = np.random.default_rng(seed)
    for k, (rad, thick, mat) in enumerate(((r * 1.25, 0.24, VESSEL), (r * 1.75, 0.30, SICK), (r * 2.4, 0.22, VESSEL))):
        w = rad * (1 + 0.10 * np.sin(a * 5 + seed + k)); p = np.stack([np.cos(a) * w, np.full(25, 0.05 - 0.14 * k) + 0.05 * np.sin(a * 7 + seed), np.sin(a) * w], 1)
        m.tube(mat, p[:-1] @ B.T + np.asarray(at, float), thick * r / 0.4, 8, closed=True, cap=False, wear=0.25, grime=0.12, wet=0.5)


def hall(L, W):
    """Line 4 crosses the nave without asking, in at the south wall and out beside the gate."""
    m, flesh = solids.Mesh(), solids.Mesh(); runs = []
    for i, dx in enumerate((0.0, 1.05)):
        a, b = (13.5 + dx, 6.6, 25), (3.7 + dx * 0.9, 5.3, -20)
        s, e = W.ray(a, (0.18, 0.02, 1), 20), W.ray(b, (0.03, 0, -1), 24)
        s, e = s[0] if s else np.array([14.5, 6.6, 30]), e[0] if e else np.array([4, 5.2, -29])
        pts = [tuple(s + (0, 0, 1.2)), a, (7.6 + dx, 6.1, 9.0), (6.4 + dx, 5.5, -9.0), b, tuple(e - (0, 0, 1.4))]
        pipe(m, pts, 0.42, "paint_mustard" if i else "paint_teal"); runs.append(np.array(pts))
        wound(flesh, s + (0, 0, -0.1), (-0.15, 0, -1), 0.45, 3 + i); wound(flesh, e + (0, 0, 0.1), (0, 0, 1), 0.45, 7 + i)
    legs = ((13.0, 6.5, 22.5), (7.9, 6.1, 9.6), (6.9, 5.6, -8.4), (4.3, 5.35, -19.2))
    for i, (x, y, z) in enumerate(legs):
        under = min(np.interp(-z, -q[:, 2], q[:, 1]) for q in runs) - 0.42; y = under + 0.49        # the saddle carries the pipes
        m.box("steel_dark", (2.3, 0.16, 0.3), (x + 0.5, y - 0.56, z), grime=0.4)
        for s in (-0.45, 1.45):
            m.beam("steel_dark", (x + s, -0.6, z), (x + s, y - 0.6, z), (0.16, 0.16), grime=0.5)
            L.colliders.append(((x + s - 0.1, -0.5, z - 0.1), (x + s + 0.1, y - 0.6, z + 0.1)))
            wound(flesh, (x + s, 0.02, z), (0, 1, 0), 0.22, i * 3 + int(s))
        m.beam("steel", (x - 0.45, 0.4, z), (x + 1.45, y - 1.2, z), (0.07, 0.07), grime=0.5)
    sign(m, "f_line", 7.9 + 0.5, 3.4, 9.42, 0)
    sign(m, "f_touch", 4.9, 2.6, -18.98, 180)
    for a, b, h, z, leg in ((7.45, 9.35, 3.67, 9.49, 9.6), (3.85, 5.75, 2.87, -19.05, -19.2)):          # the plates hang on a bar from leg to leg
        m.beam("steel_dark", (a - 0.08, h, z), (b + 0.08, h, z), (0.06, 0.06), grime=0.4)
        for x in (a, b):
            m.beam("steel_dark", (x, h, z), (x, h, leg), (0.05, 0.05), grime=0.4)
    p = wall_sign(m, W, "f_noise", (12, 0, 6), (30, 0, 12), 1.8, 1.1, 4)
    wall_sign(m, W, "f_warm", (-20, 0, 3), (-34, 0, 9), 1.9, 1.1, -5)
    wall_sign(m, W, "f_face", (4.5, 0, -22), (7.5, 0, -40), 1.9, 1.15)
    L.mesh(m, solid=True, name="LineFour"); L.mesh(flesh, solid=False, name="LineWounds", far=70)


def relay(L, W):
    L.room("Relay Four", 32, 16, 40, 24, h=4, wall={"wall_panel@teal": 3, "wall_cable@teal": 1, "wall_pipe@teal": 1}, floor="floor_plate", ceil={"ceil_light": 1, "ceil_panel": 1, "ceil_pipe": 1})
    L.door(32, 22, "z", leaf="door_leaf", name="RelayDoor", automatic=True); L.door(38, 16, "x", leaf="door_leaf", name="RelayDock", automatic=True)
    names.over(L, "RELAY FOUR", 32, 22, "e", up=3.27, h=0.4, aside=-0.45)
    for n, x, y, z, yaw in (("monitor_bank", 35.75, 0, 16.55, 180), ("console", 34.2, 0, 16.7, 180), ("radio_transmitter", 39.4, 0, 18.0, 90), ("pump_spare_dismantled", 38.4, 0, 22.9, 0), ("locker", 33.0, 0, 16.6, 180), ("shelf", 39.5, 0, 19.9, 90),
            ("desk", 35.2, 0, 23.3, 0), ("chair", 35.4, 0, 22.4, 150), ("papers", 34.55, 0.004, 22.2, 10), ("mug", 34.5, 0.785, 23.4, 0), ("crate_steel", 33.0, 0, 19.65, 4), ("gas_bottles", 39.3, 0, 21.4, 0), ("clock", 36.0, 2.9, 16.2, 180),
            ("late_letter", 35.68, 0.785, 23.04, 172), ("late_magazine", 32.23, 1.6, 20.0, -90)):      # home knew, a little
        L.piece(n, x, y, z, yaw)
    m = solids.Mesh()
    sign(m, "f_bleed", 37.8, 1.9, 23.64, 0); sign(m, "poster_down", 32.365, 2.64, 18.4, -90); sign(m, "sign_days", 34.0, 2.1, 16.24, 180, scale=0.8); sign(m, "poster_amber", 39.639, 2.0, 22.02, 90)
    L.mesh(m, solid=False, name="RelaySigns", far=30)
    L.light("desk", 35.8, 0.78, 23.4, 20); L.light("screen", 35.75, 1.4, 17.2); L.light("emergency", 32.3, 3.1, 23.4, -90)
    # She is growing back in through the corner
    L.piece("growth_medium", 33.2, 0, 23.0, 40)
    L.light("caged", 27.0, 3.4, 22.0); L.light("caged", 38.0, 3.4, 12.6)


def canal(L, W):
    """The pipes come back to the blood they were laid for."""
    m, flesh, cords = solids.Mesh(), solids.Mesh(), solids.Mesh()
    p = solids.smooth_path(np.array(body.CANAL["pipes"], float), 6.0)
    for dx, r, mat in ((-2.0, 0.34, "paint_mustard"), (-1.1, 0.26, "paint_teal")):
        q = []
        for i, a in enumerate(p[1:-1]):
            f = p[min(i + 2, len(p) - 1)] - p[i]; f /= np.linalg.norm(f); s = np.array([-f[2], 0, f[0]])
            q.append(tuple(a + s * -dx + (0, 2.75, 0)))
        pipe(m, q, r, mat, 2.6); wound(flesh, q[0], np.array(q[1]) - q[0], r, 5); wound(flesh, q[-1], np.array(q[-2]) - q[-1], r, 6)
        for a in q[1:-1:1]:
            hit = W.ray(a, (0, 1, 0), 8)
            if hit:
                cords.rod("steel_dark", np.array(a) + (0, r - 0.02, 0), hit[0] + (0, 0.3, 0), 0.03, 6, grime=0.4)
    # The bay: a pump on a grating, and what it filled
    for n, x, y, z, yaw in (("pump_spare_dismantled", 53.6, -5.2, -99.6, 180), ("crate_steel", 49.0, -5.2, -99.4, 12), ("crate_stack", 48.0, -5.2, -98.4, 80), ("barrel", 50.6, -5.2, -99.8, 0), ("barrel", 55.8, -5.2, -98.0, 40), ("bench", 50.4, -5.2, -97.0, 0)):
        hit = W.ray((x, y + 1, z), (0, -1, 0), 4); L.piece(n, x, hit[0][1] if hit else y, z, yaw)
    sign(m, "f_line", 52.0, -2.6, -101.2, 180, scale=1.2)
    L.light("caged", 52, -0.6, -98.6)
    for x in (47.6, 50, 52.4, 54.8, 56.6):
        hit = W.ray((x, -4.2, -96.2), (0, -1, 0), 4); m.beam("paint_yellow", (x, (hit[0][1] if hit else -5.2) - 0.25, -96.2), (x, -4.2, -96.2), (0.05, 0.05), grime=0.4)
    L.mesh(m, solid=True, name="CanalLine"); L.mesh(cords, solid=False, name="CanalCords"); L.mesh(flesh, solid=False, name="CanalWounds", far=60)
    k = solids.Mesh(); wall_sign(k, W, "f_warm", (47, -2.8, 7), (47, -2.8, -8), 1.8); L.mesh(k, solid=False, name="DockSign", far=40)


def girder(m, material, path, out, f):
    """An H of rolled steel along a bent path: `out` points away from the middle of the tunnel, f along it."""
    d, w, t, b = 0.125, 0.12, 0.02, 0.011                    # half depth, half width, flange, half web
    poly = [(-d, -w), (-d, w), (t - d, w), (t - d, b), (d - t, b), (d - t, w), (d, w), (d, -w), (d - t, -w), (d - t, -b), (t - d, -b), (t - d, -w)]
    path, out = np.asarray(path, float), np.asarray(out, float); l = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]); n = len(path)
    for (r0, w0), (r1, w1) in zip(poly, poly[1:] + poly[:1]):
        e = np.hypot(r1 - r0, w1 - w0); nr, nw = -(w1 - w0) / e, (r1 - r0) / e                   # outward: the outline runs clockwise
        v = np.concatenate([path + out * r0 + f * w0, path + out * r1 + f * w1]); k = np.tile(out * nr + f * nw, (2, 1)); i = np.arange(n - 1)
        idx = np.concatenate([np.stack([i, i + 1, i + n], 1), np.stack([i + 1, i + n + 1, i + n], 1)])
        if np.cross(v[idx[0, 1]] - v[idx[0, 0]], v[idx[0, 2]] - v[idx[0, 0]]) @ k[0] < 0:
            idx = idx[:, ::-1]
        m.add(material, v, k, idx, wear=0.5 if e < 0.05 else 0.15, grime=0.5, uv=np.stack([np.repeat([0.0, e], n), np.tile(l, 2)], 1))


def bore(L, W):
    """Steel sets, lamps on a cable, rail. Neater near the start than at the end."""
    m = solids.Mesh(); p = solids.smooth_path(np.array(body.BORE, float), 1.0)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]); g = np.random.default_rng(9)
    at = lambda s: np.array([np.interp(s, d, p[:, k]) for k in range(3)])
    def frame(s):
        f = at(s + 0.6) - at(s - 0.6); f /= np.linalg.norm(f); return at(s), f, np.array([-f[2], 0, f[0]])
    lamps, cords = [], solids.Mesh()
    for i, s in enumerate(np.arange(20, d[-1] - 8, 8.0)):
        c, f, side = frame(s)
        if i in (6, 13, 17, 21):
            continue                                     # torn out
        a = np.radians(np.linspace(-34, 214, 43)); bend = g.uniform(-0.25, 0.25) * (1 + i * 0.08)
        out = [side * math.cos(q) + np.array([0, 1, 0]) * math.sin(q) for q in a]
        ring = [c + (0, 2.9, 0) + o * 4.55 + f * bend * math.sin(q * 1.5) for o, q in zip(out, a)]
        # Three bent lengths of rolled steel, bolted together above the shoulders
        for j, k in ((0, 14), (14, 28), (28, 42)):
            girder(m, "rust" if g.random() < 0.3 + i * 0.02 else "steel_dark", ring[j:k + 1], out[j:k + 1], f)
        for k in (14, 28):
            B = np.stack([f, out[k], np.cross(f, out[k])], 1)
            for r in (-0.137, 0.137):
                m.box("steel_dark", (0.2, 0.022, 0.62), ring[k] + out[k] * r, B, grime=0.5)
            for x in (-0.06, 0.06):
                for z in (-0.22, -0.08, 0.08, 0.22):
                    m.cyl("rust", 0.019, 0.02, ring[k] + B @ np.array([x, -0.157, z]), B, seg=6, bevel=0)
        for u in (ring[0], ring[-1]):                        # and a foot for each end, on the rock
            hit = W.ray(u + (0, 0.5, 0), (0, -1, 0), 3)
            if hit:
                m.beam("steel_dark", u + (0, 0.1, 0), hit[0] - (0, 0.2, 0), (0.20, 0.26), up=f, grime=0.5); m.box("steel_dark", (0.5, 0.06, 0.5), hit[0] + (0, 0.02, 0), solids.look_basis((0, 1, 0)), grime=0.5)
        lamps.append((c + (0, 6.0, 0) + side * 1.8, i))
    for (a, i), (b, _) in zip(lamps, lamps[1:]):
        if np.linalg.norm(b - a) < 12:
            t = np.linspace(0, 1, 10)[:, None]; cords.tube("rubber", a + (b - a) * t - np.array([0, 1, 0]) * 0.7 * 4 * t * (1 - t) + (0, 0.96, 0), 0.03, 5)
    for a, i in lamps:
        if i % 2 == 0:
            L.light("caged", *(a + (0, 0.9, 0)), energy=5.5, reach=15, style="flicker" if i % 6 == 4 else "steady")
        m.rod("steel_dark", a + (0, 1.12, 0), a + (0, 0.9, 0), 0.02, 6)          # a hook on the set, for the cable and its lamp
    # The feed pipes along the right-hand wall, broken where the steam comes out
    for k, r in ((3.7, 0.24), (3.3, 0.15)):
        for s0, s1 in ((14, 62), (64, 84), (86, 104), (107, 150), (152, d[-1] - 46)):
            q = []
            for s in np.arange(s0, s1, 5.0):
                c, f, side = frame(s); q.append(tuple(c + side * k + (0, 1.1 + (0.5 if k < 3.5 else 0), 0)))
                hit = W.ray(np.array(q[-1]), side, 6)          # a bracket to the wall at every bend
                if hit:
                    m.beam("steel_dark", np.array(q[-1]) - (0, r + 0.02, 0) - side * (r + 0.05), hit[0] - (0, r + 0.02, 0) + side * 0.4, (0.06, 0.07), grime=0.5)
            pipe(m, q, r, "paint_mustard" if k > 3.5 else "steel", 2.5)
            for e, out in ((q[0], np.array(q[0]) - q[1]), (q[-1], np.array(q[-1]) - q[-2])):          # an open end, not a cut bar
                out = out / np.linalg.norm(out); B = solids.look_basis(out); m.cyl("black", r * 0.86, 0.012, np.array(e) - out * 0.004, B, seg=16, bevel=0)
                m.lathe("steel_dark", [(r * 0.86, -0.07), (r + 0.07, -0.07), (r + 0.07, 0.03), (r * 0.86, 0.03)], e, B, 16, grime=0.3)
    for s, name, h in ((13, "f_face", 0), (18, "f_rig", 1), (70, "f_noise", 0), (112, "f_face", 1), (150, "f_rig", 0)):
        c, f, side = frame(s); x = c - side * 3.3 * (1 if h else 0.96); yaw = math.degrees(math.atan2(f[0], f[2])) + 24
        sign(m, name, x[0], x[1] + 1.75, x[2], yaw, posts=2.2, roll=0 if s < 100 else 9)
    L.mesh(m, solid=False, name="BoreSteel"); L.mesh(cords, solid=False, name="BoreCords")
    for i, s in enumerate(np.arange(8, d[-1] - 10, 4.0)):
        c, f, side = frame(s)
        if 118 < s < 128 or 170 < s < 176:
            continue
        on = [W.ray(c + f * k + (0, 1.2, 0), (0, -1, 0), 4) for k in (-1.8, 0, 1.8)]; y = [h[0][1] if h else c[1] for h in on]          # it lies along the slope, on all its length
        turned = i % 4 in (1, 2)                              # two lengths, each laid either way round: four before one comes again
        L.piece(("rail_straight", "rail_straight_b")[i % 2], c[0], (y[0] + y[2]) / 4 + y[1] / 2 + 0.02, c[2], math.degrees(math.atan2(f[0], f[2])) + 180 * turned, tilt=(math.degrees(math.atan2(y[0] - y[2], 3.6)) * (-1 if turned else 1), 0.0), collide=False)
    for s, n, off, yaw in ((16, "cable_reel", 2.6, 30), (24, "crate_steel", -2.8, 10), (25.4, "crate_steel", -2.9, 50), (40, "gas_bottles", -3.0, 0), (52, "barrel_explosive", -2.4, 0), (66, "crate_stack", 2.4, 70), (80, "barrel_explosive", 2.2, 0), (95, "minecart_tipped", -1.4, 40),
            (110, "crate_wood_broken", 2.4, 20), (124, "barrel_explosive", -2.2, 0), (138, "cable_reel", -2.8, 70), (156, "crate_steel", 2.6, 35), (172, "barrel_explosive", 1.8, 0), (184, "minecart_tipped", 1.6, -30)):
        c, f, side = frame(s); q = c + side * off; hit = W.ray(q + (0, 1.2, 0), (0, -1, 0), 4); q = hit[0] if hit else q
        if n == "barrel_explosive":
            L.node("ExplosiveBarrel", (q[0], q[1] - (0.04 if s in (52, 172) else 0), q[2]), yaw, name=f"BoreBarrel{s}")
        else:
            L.piece(n, q[0], q[1], q[2], yaw)


def court(L, W):
    """One small sign on the way out of the wardens' place. Everything before it is hers."""
    m = solids.Mesh(); wall_sign(m, W, "f_touch", (0, 9.5, 41), (3, 9.5, 41), 1.75, 0.9, -7); L.mesh(m, solid=False, name="FirstSign", far=40)


def build(L):
    W = Walls(L)
    for part in (court, hall, relay, canal, bore):
        part(L, W)
