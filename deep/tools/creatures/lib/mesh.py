"""From sculpted Parts to a game mesh: high-poly objects, decimation, UV charts, baking."""
import heapq
import math
import os
import numpy as np
import bpy
from . import look

MASKS = ("cav", "blood", "grime", "glow", "flush", "stubble")


def tri_edges(q):
    e = np.concatenate([q[:, [i, (i + 1) % q.shape[1]]] for i in range(q.shape[1])])
    return e


def vertex_normals(v, q):
    a, b, c = v[q[:, 0]], v[q[:, 1]], v[q[:, 2]]
    n = np.cross(b - a, c - a) if q.shape[1] == 3 else np.cross(c - a, v[q[:, 3]] - b)
    out = np.stack([np.bincount(q.ravel(), np.repeat(n[:, k], q.shape[1]), len(v)) for k in range(3)], 1)
    return (out / (np.linalg.norm(out, axis=1, keepdims=True) + 1e-20)).astype(np.float32)


class Lap:
    """Neighbour averaging over a mesh."""

    def __init__(self, n, q):
        e = tri_edges(q)
        self.a, self.b, self.n = e[:, 0], e[:, 1], n
        self.deg = np.maximum(np.bincount(self.a, minlength=n) + np.bincount(self.b, minlength=n), 1)

    def mean(self, x):
        x = np.asarray(x)
        if x.ndim == 1:
            return ((np.bincount(self.a, x[self.b], self.n) + np.bincount(self.b, x[self.a], self.n)) / self.deg)
        return np.stack([self.mean(x[:, k]) for k in range(x.shape[1])], 1)

    def blur(self, x, n):
        for _ in range(n):
            x = self.mean(x)
        return x


def curvature(v, n, lap, h):
    """0.5 on flat ground, up to 1 on ridges, down to 0 in creases; mixes three sizes."""
    out, p = 0, v
    done = 0
    for steps, gain in ((2, 0.20), (10, 0.12), (40, 0.075)):
        p = lap.blur(p, steps - done)
        done = steps
        out = out + np.tanh(((v - p) * n).sum(1) / h * gain * 2.2)
    return np.clip(0.5 + out * 0.32, 0, 1).astype(np.float32)


def new_object(name, v, faces):
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(v))
    me.vertices.foreach_set("co", np.asarray(v, np.float32).ravel())
    k = faces.shape[1]
    me.loops.add(faces.size)
    me.loops.foreach_set("vertex_index", faces.ravel().astype(np.int32))
    me.polygons.add(len(faces))
    me.polygons.foreach_set("loop_start", np.arange(0, faces.size, k, dtype=np.int32))
    me.update(calc_edges=True)
    me.validate()
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def put(me, name, data):
    vec = data.ndim == 2
    at = me.attributes.get(name) or me.attributes.new(name, "FLOAT_VECTOR" if vec else "FLOAT", "POINT")
    at.data.foreach_set("vector" if vec else "value", np.asarray(data, np.float32).ravel())


def take(me, name):
    at = me.attributes[name]
    vec = at.data_type == "FLOAT_VECTOR"
    out = np.empty(len(me.vertices) * (3 if vec else 1), np.float32)
    at.data.foreach_get("vector" if vec else "value", out)
    return out.reshape(-1, 3) if vec else out


def coords(me):
    out = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", out)
    return out.reshape(-1, 3)


def triangles(me):
    me.calc_loop_triangles()
    out = np.empty(len(me.loop_triangles) * 3, np.int32)
    me.loop_triangles.foreach_get("vertices", out)
    return out.reshape(-1, 3)


def drop_crumbs(v, q, w, keep=0.02):
    """Remove floating bits smaller than keep * the largest piece."""
    lab = np.arange(len(v))
    e = tri_edges(q)
    while True:
        m = np.minimum(lab[e[:, 0]], lab[e[:, 1]])
        new = lab.copy()
        np.minimum.at(new, e[:, 0], m)
        np.minimum.at(new, e[:, 1], m)
        new = new[new]
        if (new == lab).all():
            break
        lab = new
    ids, inv, cnt = np.unique(lab, return_inverse=True, return_counts=True)
    ok = (cnt > keep * cnt.max())[inv]
    remap = np.cumsum(ok) - 1
    q = q[ok[q].all(1)]
    return v[ok], remap[q].astype(np.int32), w[ok]


def sculpt(part, detail=None, fibre=None, masks=None, crumbs=0.02):
    """High-poly object from a Part.

    detail(p, n, w) -> outward displacement in metres; w is a dict of material weights.
    fibre(p) -> position squashed along the grain. masks(p, n, w, cav) -> dict of masks."""
    v, q, w = part.surface()
    v, q, w = drop_crumbs(v, q, w, crumbs)
    if part.xf:
        v = part.xf(v).astype(np.float32)
    lap = Lap(len(v), q)
    W = {m: w[:, i] for i, m in enumerate(part.mats)}
    if detail:
        n = vertex_normals(lap.blur(v, 2), q)
        d = detail(v, n, W)
        o = v
        v = (v + n * np.asarray(d)[:, None]).astype(np.float32)
    else:
        o = v
    n = vertex_normals(v, q)
    cav = curvature(v, n, lap, part.h)
    ob = new_object("hi_" + part.name, v, q)
    me = ob.data
    put(me, "opos", o)
    put(me, "fpos", fibre(o) if fibre else o)
    extra = masks(o, n, W, cav) if masks else {}
    for k in MASKS:
        put(me, k, cav if k == "cav" else np.broadcast_to(np.asarray(extra.get(k, 0.0), np.float32), len(v)))
    for k in extra.keys() - set(MASKS):
        put(me, k, extra[k])
    for m in part.mats:
        put(me, "w_" + m, W[m])
    ob["mats"] = ",".join(part.mats)
    print(f"  {part.name}: {len(v)} verts", flush=True)
    return ob


def axis_grain(a, b, squash=0.12, r=None):
    """Grain running along the axis a-b: returns a fibre function."""
    a, b = np.asarray(a, np.float32), np.asarray(b, np.float32)
    d = (b - a) / np.linalg.norm(b - a)
    return lambda p: p - np.outer((p - a) @ d, d) * (1 - squash)


def lowpoly(hi, tris, name=None, presmooth=0, keep=None):
    """Decimated copy. keep(points) in 0..1 marks areas that deserve more triangles."""
    bpy.context.view_layer.objects.active = hi
    lo = hi.copy()
    lo.data = hi.data.copy()
    lo.name = name or hi.name.replace("hi_", "lo_")
    lo.hide_render = False
    bpy.context.collection.objects.link(lo)
    if presmooth:
        m = lo.modifiers.new("s", "SMOOTH")
        m.iterations, m.factor = presmooth, 0.5
    n = sum(len(p.vertices) - 2 for p in lo.data.polygons)
    if keep:
        k = np.clip(keep(coords(lo.data)), 0, 1)
        g = lo.vertex_groups.new(name="keep")
        for q in np.unique(np.rint(k * 8)):
            g.add(np.nonzero(np.rint(k * 8) == q)[0].tolist(), float(q / 8), "REPLACE")
    # Two steps: a quick one, then a careful one on clean triangles.
    for target in ([tris * 8, tris] if n > tris * 20 else [tris]):
        m = lo.modifiers.new("d", "DECIMATE")
        m.ratio = min(1, target / n)
        m.use_collapse_triangulate = True
        if keep:
            m.vertex_group, m.invert_vertex_group, m.vertex_group_factor = "keep", True, 1.0
        apply(lo)
        n = len(lo.data.polygons)
    lo.vertex_groups.clear()
    me = lo.data
    for at in list(me.attributes):
        if at.name.startswith("w_") or at.name in MASKS or at.name == "fpos":
            me.attributes.remove(at)
    return lo


def apply(ob):
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    new = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    ob.modifiers.clear()
    old = ob.data
    ob.data = new
    bpy.data.meshes.remove(old)


# UV ---------------------------------------------------------------------------

def charts(me, size):
    """Split faces into compact, nearly flat charts about `size` across; marks seams."""
    t = triangles(me)
    v = coords(me)
    c = v[t].mean(1)
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    area = np.linalg.norm(n, axis=1) / 2
    n = n / (2 * area[:, None] + 1e-20)
    edge = {}
    nb = [[] for _ in t]
    for f, tri in enumerate(t):
        for i in range(3):
            k = (min(tri[i], tri[(i + 1) % 3]), max(tri[i], tri[(i + 1) % 3]))
            if k in edge:
                nb[f].append(edge[k])
                nb[edge[k]].append(f)
            else:
                edge[k] = f

    def grow(seeds, axes, update=None):
        # While finding seeds on a large atlas, flood only the region a new
        # seed wins. The relaxation passes below still rebuild every chart.
        if update is None:
            lab = np.full(len(t), -1)
            best = np.full(len(t), 1e9)
            start = 0
        else:
            lab, best, start = update
        heap = []
        for i, s in enumerate(seeds[start:], start):
            best[s] = 0
            heapq.heappush(heap, (0.0, int(s), i))
        while heap:
            d, f, i = heapq.heappop(heap)
            if lab[f] >= start or d > best[f]:
                continue
            lab[f] = i
            for g in nb[f]:
                if lab[g] < start:
                    k = float(n[g] @ axes[i])
                    if k < 0.25:
                        continue
                    e = d + float(np.linalg.norm(c[g] - c[f])) * (1 + 5 * (1 - k)) + size * 0.02 * (1 - float(n[g] @ n[f]))
                    if e < best[g]:
                        best[g] = e
                        heapq.heappush(heap, (e, g, i))
        return lab, best

    seeds = [int(np.argmax(area))]
    axes = [n[seeds[0]]]
    lab, best = grow(seeds, axes)
    limit = size * 1.2
    while True:
        bad = np.where(lab < 0, 1e6 + area, best)
        f = int(np.argmax(bad))
        if bad[f] < limit or len(seeds) > 400:
            break
        update = (lab, best, len(seeds)) if len(t) > 13000 else None
        # Add several far-apart seeds each time.
        for f in np.argsort(-bad)[:: max(1, len(bad) // 12)][:4]:
            if bad[f] >= limit:
                seeds.append(int(f))
                axes.append(n[f])
        lab, best = grow(seeds, axes, update)
    for _ in range(3):
        ns, na = [], []
        for i in range(len(seeds)):
            s = np.nonzero(lab == i)[0]
            if not len(s):
                continue
            a = (n[s] * area[s, None]).sum(0)
            a /= np.linalg.norm(a) + 1e-12
            m = (c[s] * area[s, None]).sum(0) / area[s].sum()
            ns.append(int(s[np.argmin(np.linalg.norm(c[s] - m, axis=1) + size * (1 - n[s] @ a))]))
            na.append(a)
        seeds, axes = ns, na
        lab2, best2 = grow(seeds, axes)
        if (lab2 < 0).any():
            for f in np.nonzero(lab2 < 0)[0]:
                near = [lab2[g] for g in nb[f] if lab2[g] >= 0]
                lab2[f] = near[0] if near else lab[f]
        lab = lab2
    return tidy(lab, nb, n, c, area, t, v, size), nb, t


def tidy(lab, nb, n, c, area, t, v, size):
    """Fold small charts into the neighbour they share the longest border with."""
    lab = lab.copy()
    for limit in (.10, .22, .35):
        for _ in range(3):
            ids, inv = np.unique(lab, return_inverse=True)
            ar = np.bincount(inv, area)
            nrm = np.stack([np.bincount(inv, n[:, k] * area) for k in range(3)], 1)
            nrm /= np.linalg.norm(nrm, axis=1, keepdims=True) + 1e-12
            border = {}
            for f in range(len(lab)):
                for g in nb[f]:
                    if inv[g] != inv[f]:
                        border.setdefault(inv[f], {}).setdefault(inv[g], 0)
                        border[inv[f]][inv[g]] += np.linalg.norm(c[f] - c[g])
            moved, done = False, set()
            for i in np.argsort(ar):
                if ar[i] > (size * limit) ** 2 or i in done or i not in border:
                    continue
                best = max(border[i], key=lambda j: border[i][j] * (.25 + max(0, nrm[i] @ nrm[j])))
                if nrm[i] @ nrm[best] < {.10: -.6, .22: -.1, .35: .3}[limit] and ar[i] > (size * .12) ** 2:
                    continue
                if best in done:
                    continue
                lab[inv == i] = ids[best]
                done |= {i, best}
                moved = True
            if not moved:
                break
    return lab


def unwrap(ob, size, density=1.0, margin=0.004):
    """Chart, unwrap and pack a triangle mesh. density: per-vertex texel weight."""
    me = ob.data
    lab, nb, t = charts(me, size)
    key = {}
    for f, tri in enumerate(t):
        for i in range(3):
            k = (min(tri[i], tri[(i + 1) % 3]), max(tri[i], tri[(i + 1) % 3]))
            key.setdefault(k, set()).add(int(lab[f]))
    for e in me.edges:
        a, b = e.vertices
        e.use_seam = len(key.get((min(a, b), max(a, b)), ())) != 1
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.001)
    bpy.ops.uv.average_islands_scale()
    if not np.isscalar(density):
        bpy.ops.object.mode_set(mode="OBJECT")
        uv = np.empty(len(me.loops) * 2, np.float32)
        me.uv_layers[0].data.foreach_get("uv", uv)
        vi = np.empty(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", vi)
        uv = uv.reshape(-1, 2)
        fl = np.repeat(np.arange(len(t)), 3)
        for i in np.unique(lab):
            s = lab[fl] == i
            uv[s] *= density[vi[s]].mean()
        me.uv_layers[0].data.foreach_set("uv", uv.ravel())
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=margin, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    print(f"  {ob.name}: {len(np.unique(lab))} charts, uv use {uv_use(me):.0%}", flush=True)


def uv_use(me):
    uv = np.empty(len(me.loops) * 2, np.float32)
    me.uv_layers[0].data.foreach_get("uv", uv)
    u = uv.reshape(-1, 3, 2)
    a, b = u[:, 1] - u[:, 0], u[:, 2] - u[:, 0]
    return float(np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum() / 2)


def join(obs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = name
    return obs[0]


# Baking -----------------------------------------------------------------------

def bake_device(sc):
    sc.cycles.device = "CPU"
    if os.environ.get("CREATURE_CUDA") == "1":
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "CUDA"
        prefs.refresh_devices()
        for device in prefs.devices:
            device.use = device.type == "CUDA"
            if device.use:
                print("Bake on", device.name, flush=True)
                sc.cycles.device = "GPU"


def bake(low, highs, hi_mat, size, outdir, tag, extrude=0.006, emission=True, only=None, samples=None, retry=True):
    """Bake normal, albedo, ORM and emission. Returns {channel: numpy image}."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    bake_device(sc)
    sc.cycles.use_denoising = False
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.cage_extrusion = extrude
    sc.render.bake.max_ray_distance = extrude * 4
    sc.render.bake.margin = max(8, size // 128)
    sc.render.bake.margin_type = "EXTEND"
    lm = bpy.data.materials.new("target")
    lm.use_nodes = True
    tex = lm.node_tree.nodes.new("ShaderNodeTexImage")
    lm.node_tree.nodes.active = tex
    low.data.materials.clear()
    low.data.materials.append(lm)
    bpy.ops.object.select_all(action="DESELECT")
    for h in highs:
        h.hide_render = False
        h.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    out = {}
    again = []
    for ch in only or ("normal", "albedo", "orm") + (("emit",) if emission else ()):
        im = bpy.data.images.new(f"{tag}_{ch}", size, size, float_buffer=True, alpha=False)
        im.colorspace_settings.name = "Non-Color"
        im.generated_color = (0.5, 0.5, 1, 1) if ch == "normal" else (0, 0, 0, 1)
        tex.image = im
        look.use(hi_mat, "preview" if ch == "normal" else ch)
        # The data and pigment passes contain no stochastic lighting.
        # One evaluation suffices on CPU workers. AO has its own sample count.
        sc.cycles.samples = samples or (1 if sc.cycles.device == "CPU" else 6)
        def shot(ext):
            sc.render.bake.cage_extrusion, sc.render.bake.max_ray_distance = ext, ext * 4
            bpy.ops.object.bake(type="NORMAL" if ch == "normal" else "EMIT", use_clear=False)
            px = np.empty(size * size * 4, np.float32)
            im.pixels.foreach_get(px)
            return px.reshape(size, size, 4)[..., :3].copy()
        px = shot(extrude)
        # Rays that started under the surface see nothing: fill those from a wider cage.
        gone = px.sum(-1) < (.05 if ch == "normal" else 1e-5)
        if retry and ch != "emit" and gone.any():
            wide = shot(extrude * 4)
            px[gone] = wide[gone]
            ch == "normal" and print(f"  {gone.mean():.1%} of texels needed the wide cage")
            if ch == "normal":
                again = gone
        elif ch == "emit" and len(again):
            wide = shot(extrude * 4)
            px[again] = wide[again]
        out[ch] = px
        bpy.data.images.remove(im)
        print(f"  baked {tag} {ch}", flush=True)
    look.use(hi_mat, "preview")
    return out


def bake_ao(low, others, size, distance=0.3, samples=48):
    """Soft occlusion of the assembled model, into low's UVs."""
    sc = bpy.context.scene
    bake_device(sc)
    sc.world = sc.world or bpy.data.worlds.new("w")
    sc.world.light_settings.distance = distance
    sc.render.bake.use_selected_to_active = False
    sc.cycles.samples = samples
    im = bpy.data.images.new("ao", size, size, float_buffer=True, alpha=False)
    im.colorspace_settings.name = "Non-Color"
    im.generated_color = (1, 1, 1, 1)
    tex = low.data.materials[0].node_tree.nodes.active
    tex.image = im
    bpy.ops.object.select_all(action="DESELECT")
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.bake(type="AO", use_clear=False)
    px = np.empty(size * size * 4, np.float32)
    im.pixels.foreach_get(px)
    a = px.reshape(size, size, 4)[..., 0].copy()
    bpy.data.images.remove(im)
    for _ in range(3):
        a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5
    return a


def srgb(x):
    x = np.clip(x, 0, 1)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - 0.055)


def save_image(px, path, color, quality=90):
    """Write an 8-bit JPG. color: linear colour data that needs sRGB encoding."""
    h, w = px.shape[:2]
    im = bpy.data.images.new("out", w, h, alpha=False)
    buf = np.ones((h, w, 4), np.float32)
    buf[..., :3] = srgb(px) if color else np.clip(px, 0, 1)
    im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(buf.ravel())
    sc = bpy.context.scene
    im.file_format = "JPEG"
    im.filepath_raw = str(path)
    im.save(quality=quality)
    bpy.data.images.remove(im)
    im = bpy.data.images.load(str(path), check_existing=False)
    im.colorspace_settings.name = "sRGB" if color else "Non-Color"
    return im


def game_material(name, imgs, emit=0.0, double=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = not double
    n, l = m.node_tree.nodes, m.node_tree.links
    pr = n["Principled BSDF"]

    def tex(im):
        t = n.new("ShaderNodeTexImage")
        t.image = im
        return t
    l.new(tex(imgs["albedo"]).outputs[0], pr.inputs["Base Color"])
    sep = n.new("ShaderNodeSeparateColor")
    l.new(tex(imgs["orm"]).outputs[0], sep.inputs[0])
    l.new(sep.outputs[1], pr.inputs["Roughness"])
    l.new(sep.outputs[2], pr.inputs["Metallic"])
    nm = n.new("ShaderNodeNormalMap")
    l.new(tex(imgs["normal"]).outputs[0], nm.inputs["Color"])
    l.new(nm.outputs[0], pr.inputs["Normal"])
    if emit:
        l.new(tex(imgs["emit"]).outputs[0], pr.inputs["Emission Color"])
        pr.inputs["Emission Strength"].default_value = emit
    grp = bpy.data.node_groups.get("glTF Material Output")
    if not grp:
        grp = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        grp.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    gn = n.new("ShaderNodeGroup")
    gn.node_tree = grp
    l.new(sep.outputs[0], gn.inputs[0])
    return m
