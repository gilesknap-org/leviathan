"""A bay of the lung: 12 m along Y, 16 m across, 10 m high, repeating end to end. Gristle hoops
with pleated translucent membrane slung between them. Key and clip `breathe` on both meshes."""
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
import skin
from lib import TAU, fbm, mix, norm, ridged, smooth, worley

quick = "quick" in lib.args()
L, HOOPS = 12.0, (-4.5, -1.5, 1.5, 4.5)


def wrap(y, k=1.0):
    """Two coordinates that repeat with the bay."""
    a = y / L * TAU
    return np.cos(a) * k * L / TAU, np.sin(a) * k * L / TAU


def noise(a, y, f, seed, o=4):
    c, s = wrap(y)
    q = np.stack([np.cos(a) * 8 + c, np.sin(a) * 9.6 + s, c * .7 - s * .5 + a * 2], -1)
    return fbm(q.reshape(-1, 3) * f, o, seed=seed).reshape(np.shape(a))


def wall(a, y, inhale):
    """Membrane surface. a from 0 (+X floor) to pi. Slack and pleated, or full and taut."""
    u = np.abs(((y - 1.5) / 3 + .5) % 1 - .5) * 2                  # 0 on a hoop, 1 midway
    sag = np.sin(u * np.pi / 2) ** 1.3
    cell = np.abs(np.sin(a * 4.5 + .35 * np.sin(y * TAU / L * 2))) ** .7
    out = sag * (.30 + .85 * cell) * mix(.55, 1.55, inhale)
    pleat = np.sin(a * 30 + 5 * noise(a, y, .22, 731)) * smooth(0, .25, u) * (1 - .55 * sag)
    out = out + pleat * mix(.13, .035, inhale) + .35 * noise(a, y, .30, 732)
    out = out * smooth(0, .10, a) * smooth(np.pi, np.pi - .10, a)
    rx, rz = 7.55 + .28 * inhale + out, 9.0 + .55 * inhale + out
    return np.stack([rx * np.cos(a), y, rz * np.sin(a) ** .92], -1)


def hoop(y0, seed):
    """Incomplete gristle ring, flattened, thicker at the foot."""
    a = np.linspace(-.02, np.pi + .02, 40)
    y = y0 + .22 * np.sin(a * 5 + seed) * np.sin(a)
    P = wall(np.clip(a, 0, np.pi), y, 0)
    P[0, 2] = P[-1, 2] = -.5
    r = .30 + .30 * np.abs(np.cos(a)) ** 3 + .06 * np.sin(a * 13 + seed)
    return P, r * (1.12 if int(seed / 2.1 + .5) % 2 else .74), a


def strut(a0, a1, y0, y1, r, n=8):
    t = np.linspace(0, 1, n)
    a, y = mix(a0, a1, t) + .05 * np.sin(t * np.pi * 2), mix(y0, y1, t)
    P = wall(a, y, 0)
    P -= norm(P * [1, 0, 1]) * .10
    return P, r * (1 - .35 * np.sin(t * np.pi)), a


def frame():
    curves = [hoop(y, i * 2.1) for i, y in enumerate(HOOPS)]
    rng = np.random.default_rng(4)
    H = list(HOOPS) + [HOOPS[0] + L]
    for i in range(4):                                              # branching gristle between hoops
        for k in range(5):
            a = .42 + k * .56 + rng.uniform(-.10, .10) + .14 * (i % 2)
            curves.append(strut(a, a + rng.uniform(-.22, .22), H[i], H[i + 1], rng.uniform(.10, .19)))
    parts, full = [], []
    for P, r, a in curves:
        big = len(P) == 40
        s = 8 if big else 5
        ob = lib.sweep("f", P, r, s, caps=False, flat=1.0)
        i = np.arange(len(P)).repeat(s)
        ln = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
        lay = ob.data.uv_layers.new(name="UVMap")
        for pl in ob.data.polygons:
            v = np.array(pl.vertices)
            j = (v % s).astype(float)
            if j.max() == s - 1 and j.min() == 0:
                j[j == 0] = s
            for li, x, y in zip(pl.loop_indices, j / s, ln[v // s] / 5):
                lay.data[li].uv = (x, y)
        q = lib.co(ob)
        y = P[i, 1]
        ca = np.clip(a[i], 0, np.pi)
        d = wall(ca, y, 1.0) - wall(ca, y, 0.0)
        full.append(q + d * smooth(-.4, 1.2, P[i, 2])[:, None])
        parts.append(ob)
    # fleshy kerb where wall meets floor
    n = 33
    y = np.linspace(-L / 2, L / 2, n)
    for s in (1, -1):
        th = np.linspace(-.5, np.pi + .3, 7)
        A, Y = np.meshgrid(th, y, indexing="ij")
        k = .85 + .25 * noise(A * 0 + s, Y, .5, 733)
        X = s * (7.5 + k * np.cos(A))
        Z = -.15 + .75 * k * np.sin(A)
        ob = lib.mesh("k", np.stack([X, Y, Z], -1).reshape(-1, 3), lib.grid_faces(7, n, flip=s > 0), uv=np.stack([A / np.pi * .5, Y / 6], -1).reshape(-1, 2))
        parts.append(ob)
        full.append(lib.co(ob))
    ob = lib.join(parts, "lung_frame")
    return ob, np.vstack(full)


def membrane_texture(n):
    v, u = np.meshgrid((np.arange(n) + .5) / n, (np.arange(n) + .5) / n, indexing="ij")
    a, y = u * np.pi, (v - .5) * L
    c, s = wrap(y)
    q = np.stack([np.cos(a) * 8 + c, np.sin(a) * 9.6 + s, c * .7 - s * .5], -1).reshape(-1, 3)
    w = q + .35 * np.stack([fbm(q * .8, 3, seed=740), fbm(q * .8, 3, seed=741), fbm(q * .8, 3, seed=742)], 1)
    net, big = np.zeros(n * n), np.zeros(n * n)
    for f, wd, k in ((.33, .070, 1), (.85, .075, .75), (2.3, .10, .5)):
        f1, f2, _ = worley(w * f, seed=743)
        e = smooth(wd, wd * .25, f2 - f1) * k
        net = np.maximum(net, e)
        big = big if k < 1 else e
    b, m = fbm(q * .35, 4, seed=744), fbm(q * 2.6, 4, seed=745)
    S = (n, n)
    t = np.clip(.5 + .8 * b + .35 * m, 0, 1)
    col = skin.lerp3((.34, .095, .095), (.68, .40, .35), t)
    col = skin.lerp3(col, (.20, .018, .026), np.clip(net, 0, 1) * .9)
    scar = smooth(.32, .5, fbm(q * .2 + 5, 3, seed=746))
    col = skin.lerp3(col, (.70, .55, .44), scar * .45)
    al = np.clip(.46 + .20 * m - .12 * b + .45 * net + .15 * scar, .35, 1)
    em = np.array([.50, .13, .085]) * (np.clip(.45 + b, 0, 1) * (1 - net * .85))[:, None]
    h = (.03 * m + .035 * net).reshape(S)
    nm = skin.normal_map(h, 27 / n, L / n)
    rough = np.clip(.32 + .3 * m + .12 * scar, .12, 1)
    im = dict(orm=skin.image("lung_orm", np.stack([1 - .3 * net, rough, 0 * net], -1).reshape(n, n, 3), False),
              normal=skin.image("lung_normal", nm, False), emit=skin.image("lung_emit", em.reshape(n, n, 3)))
    k = bpy.data.images.new("lung_window_color", n, n, alpha=True)
    px = np.concatenate([col, al[:, None]], 1)
    px[:, :3] = np.where(px[:, :3] <= .0031308, px[:, :3] * 12.92, 1.055 * np.maximum(px[:, :3], 1e-6) ** (1 / 2.4) - .055)
    lib.set_pixels(k, px.reshape(n, n, 4).astype(np.float32))
    k.pack()
    im["color"] = k
    return im


def main():
    lib.reset()
    nu, nv = 81, 33
    A, Y = np.meshgrid(np.linspace(0, np.pi, nu), np.linspace(-L / 2, L / 2, nv), indexing="ij")
    uv = np.stack([A / np.pi, Y / L + .5], -1).reshape(-1, 2)
    mem = lib.mesh("lung_membrane", wall(A, Y, 0).reshape(-1, 3), lib.grid_faces(nu, nv), uv=uv)
    if (lib.vnormals(mem) * lib.co(mem) * [1, 0, 1]).sum() > 0:
        mem.data.flip_normals()
    im = membrane_texture(256 if quick else 1024)
    m = lib.pbr("lung_membrane", im, emit_strength=.8, double=True)
    t = next(x for x in m.node_tree.nodes if x.type == "TEX_IMAGE" and x.image == im["color"])
    m.node_tree.links.new(t.outputs[1], m.node_tree.nodes["Principled BSDF"].inputs["Alpha"])
    m.surface_render_method = "BLENDED"
    lib.use(mem, m)
    fr, full = frame()
    lib.use(fr, lib.pbr("lung_gristle", skin.vessel_texture("lung_gristle", 256 if quick else 1024, (.34, .19, .15), (.74, .62, .51), glow=(.25, .05, .03), circ=2.4, rings=.22, net=.4), emit_strength=.10))
    root = lib.empty("lung_vault")
    for ob, tgt in ((mem, wall(A, Y, 1).reshape(-1, 3)), (fr, full)):
        ob.parent = root
        ob.shape_key_add(name="Basis")
        ob.shape_key_add(name="breathe").data.foreach_set("co", tgt.astype(np.float32).ravel())

        def b(t):                                                    # in 3.4, held .8, out 4.4, rest
            return smooth(.0, 3.4, t) ** 1.1 * (1 - smooth(4.2, 8.6, t) ** .8)
        lib.track(ob.data.shape_keys, "breathe", {'key_blocks["breathe"].value': b}, 10.0)
    lib.empty("light_behind_l", (-12, 0, 6), root)
    lib.empty("light_behind_r", (12, 0, 6), root)
    lib.export("lung_vault")


if __name__ == "__main__":
    main()
