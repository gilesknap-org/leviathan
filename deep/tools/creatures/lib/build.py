"""Assemble sculpted pieces: previews, game mesh, skin weights, textures."""
import os
from pathlib import Path
import numpy as np
import bpy
from mathutils import Matrix
from . import mesh, look, stage

CACHE = Path(os.environ.get("CREATURE_CACHE", os.path.expanduser("~/.cache/leviathan-creatures")))
CACHE.mkdir(parents=True, exist_ok=True)


class Piece:
    """A sculpted part and the places it appears.

    at: list of (matrix 4x4, object name, weights). weights is a bone name, or fn(points) -> {bone: array}
    given assembled rest-space points. A mirrored matrix (negative determinant) is allowed."""

    def __init__(self, name, make, tris, at, density=1.0, detail=None, masks=None, fibre=None, chart=.10, presmooth=0, keep=None):
        self.__dict__.update(locals())
        self.hi = None


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def sculpt(pieces, mats, emit, finish=None, cache=None):
    for p in pieces:
        # A stage may explicitly reuse its sculpt across preview, UV and bake runs.
        # Store geometry and masks only. Rebuild shader graphs on every invocation.
        path = CACHE / f"{cache}_{p.name}.blend" if cache else None
        if path and path.exists():
            p.hi, = read_objects(path)
        else:
            p.hi = mesh.sculpt(p.make(), p.detail, p.fibre, p.masks)
            if finish:
                finish(p.hi)
            if path:
                write_objects(path, [p.hi])
    # One material per combination actually used, so rays do not pay for layers that are not there.
    made = {}
    for p in pieces:
        use = p.hi["mats"].split(",")
        key = tuple(m for m in mats if m in use)
        if key not in made:
            made[key] = look.material("hi", key, emit)
        p.hi.data.materials.append(made[key])
    return list(made.values())


def write_objects(path, objects):
    bpy.data.libraries.write(str(path), set(objects), path_remap="ABSOLUTE")


def read_objects(path):
    with bpy.data.libraries.load(str(path)) as (src, dst):
        dst.objects = src.objects
    for ob in dst.objects:
        bpy.context.collection.objects.link(ob)
    return dst.objects


def save(name):
    bpy.ops.wm.save_as_mainfile(filepath=str(CACHE / (name + ".blend")), compress=False)


def load(name):
    bpy.ops.wm.open_mainfile(filepath=str(CACHE / (name + ".blend")))


def preview(pieces, path, views, res=(560, 460), samples=8, cols=2, scale=1.0, lens=60):
    """Render the high-poly model in its rest pose."""
    tmp = []
    for p in pieces:
        p.hi.hide_render = True
        for m, _, _ in p.at:
            o = bpy.data.objects.new("pv", p.hi.data)
            o.matrix_world = Matrix(np.asarray(m).tolist())
            bpy.context.scene.collection.objects.link(o)
            tmp.append(o)
    cam = stage.setup(res, samples, scale=scale)
    ims = []
    for yaw, pitch, dist, tgt in views:
        stage.aim(cam, tgt, dist, yaw, pitch, lens)
        ims.append(stage.shoot())
    stage.sheet(ims, cols, path, 88)
    for o in tmp:
        bpy.data.objects.remove(o)
    for n in ("key", "rim", "fill", "cam", "floor"):
        bpy.data.objects.remove(bpy.data.objects[n])


def _unwrap(ps, at, offs, chart_margin):
    lows = []
    for i, p in enumerate(ps):
        lo = mesh.lowpoly(p.hi, p.tris, presmooth=p.presmooth, keep=p.keep)
        off = offs[i]
        for o in (lo, p.hi):
            o.matrix_world = Matrix.Translation(off.tolist())
        me = lo.data
        v = mesh.coords(me) + off
        dn = np.full(len(v), p.density, np.float32) if np.isscalar(p.density) else p.density(v - off).astype(np.float32)
        me.vertices.foreach_set("co", v.ravel())
        lo.matrix_world = Matrix.Identity(4)
        mesh.put(me, "piece", np.full(len(v), i, np.float32))
        mesh.put(me, "dens", dn)
        print(f"  {p.name}: {len(me.polygons)} tris x{len(p.at)}", flush=True)
        lows.append(lo)
    low = mesh.join(lows, "low_" + at)
    mesh.unwrap(low, ps[0].chart, mesh.take(low.data, "dens"), chart_margin)
    return low


def assemble(pieces, hi_mat, size, outdir, tag, mat_of=None, extrude=.006, emit=2.0, quality=90, ao_strength=.6, chart_margin=.0022, stages=None, half=()):
    """Low-poly objects with baked materials.

    mat_of: {object name: atlas tag} when objects use different atlases. Returns {object name: object}."""
    mat_of = mat_of or {}
    atlases = {}
    for p in pieces:
        atlases.setdefault(mat_of.get(p.at[0][1], tag), []).append(p)
    # The packed material and glow maps can use half linear resolution.
    # Normal, colour and the AO projection retain the full atlas density.
    assert set(half).issubset({"orm", "emit"})
    objs = {}
    outdir.mkdir(parents=True, exist_ok=True)
    built = []
    for at, ps in atlases.items():
        offs = [np.array([i * 5.0, 0, 0], np.float32) for i in range(len(ps))]
        uv_path = CACHE / f"{at}_uv.blend"
        if stages and uv_path.exists():
            low, = read_objects(uv_path)
            for p, off in zip(ps, offs):
                p.hi.matrix_world = Matrix.Translation(off.tolist())
        else:
            low = _unwrap(ps, at, offs, chart_margin)
            if stages:
                write_objects(uv_path, [low])
        side = size.get(at, 1024) if isinstance(size, dict) else size
        if stages:
            # Each pass can be run separately. The last pass reads the others
            # from disk so only one large atlas needs to be resident at a time.
            channels = ["normal", "albedo", "orm"]
            if any("amber" in p.hi["mats"] or "eye" in p.hi["mats"].split(",") for p in ps):
                channels.append("emit")
            todo = [ch for ch in channels if ch in stages]
            for div in (1, 2):
                group = [ch for ch in todo if (ch in half) == (div == 2)]
                if not group:
                    continue
                baked = mesh.bake(low, [p.hi for p in ps], hi_mat, side//div, outdir, at, extrude, only=group)
                for ch, px in baked.items():
                    np.save(CACHE / f"{at}_{ch}.npy", px)
                del baked, px
            if "finish" not in stages:
                continue
            bpy.context.scene.render.engine = "CYCLES"
            img = {ch: np.load(CACHE / f"{at}_{ch}.npy", mmap_mode="c") for ch in channels}
            for ch, px in img.items():
                extent = side//2 if ch in half else side
                assert px.shape[:2] == (extent, extent), (ch, px.shape, extent)
        else:
            img = mesh.bake(low, [p.hi for p in ps], hi_mat, side, outdir, at, extrude)
        built.append((at, ps, low, img, offs))
    # Put every copy in its place.
    final, split = {}, []
    for at, ps, low, img, offs in built:
        idx = np.rint(mesh.take(low.data, "piece")).astype(int)
        v = mesh.coords(low.data)
        t = mesh.triangles(low.data)
        uv = np.empty(len(low.data.loops) * 2, np.float32)
        low.data.uv_layers[0].data.foreach_get("uv", uv)
        uv = uv.reshape(-1, 3, 2)
        for i, p in enumerate(ps):
            s = idx == i
            remap = np.cumsum(s) - 1
            f = s[t].all(1)
            pv, pt, pu = v[s] - offs[i], remap[t[f]], uv[f]
            for j, (m, oname, wfn) in enumerate(p.at):
                m = np.asarray(m, np.float32)
                q = pv @ m[:3, :3].T + m[:3, 3]
                tt, uu = (pt[:, ::-1], pu[:, ::-1]) if np.linalg.det(m[:3, :3]) < 0 else (pt, pu)
                w = {wfn: np.ones(len(q))} if isinstance(wfn, str) else wfn(q)
                final.setdefault(oname, []).append((q, tt, uu, w, at, j == 0))
    mats = {}
    for oname, chunks in final.items():
        n = np.cumsum([0] + [len(c[0]) for c in chunks])
        ob = mesh.new_object(oname, np.vstack([c[0] for c in chunks]), np.vstack([c[1] + k for c, k in zip(chunks, n)]))
        lay = ob.data.uv_layers.new(name="UVMap")
        lay.data.foreach_set("uv", np.vstack([c[2] for c in chunks]).ravel().astype(np.float32))
        first = np.concatenate([np.full(len(c[1]), c[5]) for c in chunks])
        ob["first"] = first.astype(int).tolist()
        skin(ob, chunks, n)
        ob["atlas"] = chunks[0][4]
        objs[oname] = ob
    # Occlusion of the whole model, first copies only so stacked UVs do not fight.
    for at, ps, low, img, _ in built:
        low.hide_render = True
        sz = img["albedo"].shape[0]
        tm = bpy.data.materials.new("ao_t")
        tm.use_nodes = True
        tx = tm.node_tree.nodes.new("ShaderNodeTexImage")
        tm.node_tree.nodes.active = tx
        for p in ps:
            p.hi.hide_render = True
        parts = [o for o in objs.values() if o["atlas"] == at]
        for o in parts:
            o.data.materials.append(tm)
        ao = None
        tmp = []
        for o in parts:
            c = o.copy()
            c.data = o.data.copy()
            bpy.context.scene.collection.objects.link(c)
            keep = np.array(o["first"], bool)
            _keep_faces(c, keep)
            o.hide_render = True
            rest = o.copy()
            rest.data = o.data.copy()
            bpy.context.scene.collection.objects.link(rest)
            rest.hide_render = False
            if (~keep).any():
                _keep_faces(rest, ~keep)
            else:
                rest.hide_render = True
            tmp += [c, rest]
        bases = tmp[::2]
        j = mesh.join(bases, "ao_low")
        ao = mesh.bake_ao(j, None, sz)
        for o in [j] + tmp[1::2]:
            bpy.data.objects.remove(o)
        for o in parts:
            o.hide_render = False
            o.data.materials.clear()
        surface_ao = ao if img["orm"].shape[0] == sz else ao.reshape(sz//2,2,sz//2,2).mean((1,3))
        img["orm"][..., 0] *= 1 - ao_strength * (1 - surface_ao)
        img["albedo"] *= (0.7 + 0.3 * ao)[..., None]
        files = {}
        for ch, px in img.items():
            files[ch] = mesh.save_image(px, outdir / f"{at}_{ch}.jpg", ch in ("albedo", "emit"), quality)
        has = float(img["emit"].max()) > .02 if "emit" in img else False
        e = emit.get(at, 0) if isinstance(emit, dict) else emit
        mats[at] = mesh.game_material(at, files, e if has else 0)
        for o in parts:
            o.data.materials.append(mats[at])
        bpy.data.objects.remove(low)
    for p in pieces:
        bpy.data.objects.remove(p.hi)
    for o in objs.values():
        del o["first"]
    return objs


def _keep_faces(ob, mask):
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for f, k in zip(list(bm.faces), mask) if not k], context="FACES")
    bm.to_mesh(ob.data)
    bm.free()


def skin(ob, chunks, n):
    names = sorted({b for c in chunks for b in c[3]})
    W = np.zeros((n[-1], len(names)))
    for c, k in zip(chunks, n):
        for b, w in c[3].items():
            W[k:k + len(c[0]), names.index(b)] = w
    top = np.sort(W, 1)[:, -4] if len(names) > 4 else 0
    if len(names) > 4:
        W[W < top[:, None]] = 0
    W[W < .01] = 0
    W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    for i, b in enumerate(names):
        g = ob.vertex_groups.new(name=b)
        for j in np.nonzero(W[:, i])[0]:
            g.add([int(j)], float(W[j, i]), "REPLACE")


def attach(objs, arm):
    for o in objs.values():
        o.parent = arm
        m = o.modifiers.new("Armature", "ARMATURE")
        m.object = arm


def tri_count(objs):
    return {k: sum(len(p.vertices) - 2 for p in o.data.polygons) for k, o in objs.items()}


def export(path):
    bpy.context.scene.render.fps, bpy.context.scene.render.fps_base = 30, 1.0
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", export_yup=True, export_apply=False,
        export_image_format="AUTO", export_tangents=False, export_normals=True,
        export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=False,
        export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=True,
        export_skins=True, export_influence_nb=4, export_all_influences=False, export_def_bones=False,
        export_rest_position_armature=True, export_extras=False, export_lights=False, export_cameras=False,
        export_morph=False)
    print("exported", path, f"{os.path.getsize(path) / 1e6:.1f} MB", flush=True)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
