"""Blender: lets the heap of broken concrete fall, and lays tarpaulins over what is under them. Writes settled.npz beside this file.
  run.sh blender tools/world/settle.py <in.npz> <out.npz> [heap|shroud|covered]     (a cloth takes ten minutes)
Input: `broken.py lumps <in.npz>` writes lump<k>, the corners of each lump. `broken.py join <out.npz>...` puts what came back into settled.npz. Everything here is y up; Blender is z up.
"""
import sys

import bpy
import numpy as np

src, dst = sys.argv[sys.argv.index("--") + 1:][:2]
given, out = np.load(src), {}
to, fro = (lambda v: np.asarray(v, float) @ np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)), (lambda v: np.asarray(v, float) @ np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float))


def fresh(frames):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.frame_start, s.frame_end, s.render.fps = 1, frames, 60
    return s


def mesh(name, v, f=(), collide=None):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in to(v)], [], [tuple(int(i) for i in t) for t in f]); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    return o


def heap():
    s = fresh(420); bpy.ops.rigidbody.world_add(); s.rigidbody_world.substeps_per_frame = 20; s.rigidbody_world.solver_iterations = 40
    s.rigidbody_world.point_cache.frame_end = 420
    def body(o, kind, shape, mass=1.0):
        bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.rigidbody.object_add(type=kind); b = o.rigid_body
        b.collision_shape, b.friction, b.restitution, b.mass, b.use_margin, b.collision_margin = shape, .95, .02, mass, True, .002
        b.linear_damping, b.angular_damping = .15, .35; o.select_set(False)
    bpy.ops.mesh.primitive_plane_add(size=20); body(bpy.context.object, "PASSIVE", "BOX")
    # What it lies on: the hidden core of the heap, a cone with its top off, and a ring that keeps it together
    a = np.linspace(0, 2 * np.pi, 17)[:-1]
    core = np.vstack([np.stack([.62 * np.cos(a), 0 * a, .62 * np.sin(a)], 1), np.stack([.18 * np.cos(a), 0 * a + .30, .18 * np.sin(a)], 1)])
    o = mesh("core", core, [tuple(range(16)), tuple(range(16, 32))]); body(o, "PASSIVE", "CONVEX_HULL")
    for q in np.linspace(0, 2 * np.pi, 21)[:-1]:
        bpy.ops.mesh.primitive_cube_add(size=1, location=(1.02 * np.cos(q), .98 * np.sin(q), 4), rotation=(0, 0, q)); o = bpy.context.object; o.scale = (.1, .5, 8); bpy.ops.object.transform_apply(scale=True, location=False, rotation=False); body(o, "PASSIVE", "BOX")
    rng, lumps = np.random.default_rng(2), []
    n = sum(k.startswith("lump") for k in given.files)
    for k in range(n):
        o = mesh(f"lump{k}", given[f"lump{k}"])
        r, q = rng.uniform(0, .30), rng.uniform(0, 6.283)
        o.location = (r * np.cos(q), r * np.sin(q), .8 + k * .34); o.rotation_euler = rng.uniform(-.7, .7, 3) + (0, 0, rng.uniform(0, 6))
        body(o, "ACTIVE", "CONVEX_HULL", float(np.prod(np.ptp(given[f"lump{k}"], axis=0))) * 2000); lumps.append(o)
    for f in range(1, 421):
        s.frame_set(f)
    C = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)  # y up from z up
    for k, o in enumerate(lumps):
        w = np.array(o.matrix_world)
        out[f"heap{k}"] = np.vstack([C @ w[:3, :3] @ C.T, (C @ w[:3, 3])[None]]).astype(np.float32)


def cloth(name, size, cells, height, bodies, frames=130, stiff=(18, .6), drop=(0, 0), turn=0.0):
    s = fresh(frames)
    bpy.ops.mesh.primitive_plane_add(size=20); floor = bpy.context.object
    for o in [floor] + bodies():
        bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.modifier_add(type="COLLISION"); c = o.collision
        c.thickness_outer, c.cloth_friction, c.damping = .006, 25, .8; o.select_set(False)
    nx, nz = cells
    x, z = np.meshgrid(np.linspace(-size[0] / 2, size[0] / 2, nx), np.linspace(-size[1] / 2, size[1] / 2, nz), indexing="ij")
    rng = np.random.default_rng(5)
    y = np.full_like(x, height) + .012 * np.sin(x * 9 + z * 4) + .012 * np.sin(z * 11 - x * 5)  # crumpled from the start, so it does not fold like paper
    ct, st = np.cos(turn), np.sin(turn)
    v = np.stack([x * ct - z * st + drop[0], y, x * st + z * ct + drop[1]], -1).reshape(-1, 3)
    a = (np.arange(nx - 1)[:, None] * nz + np.arange(nz - 1)).ravel()
    o = mesh(name, v, np.stack([a, a + 1, a + nz + 1, a + nz], 1))
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.modifier_add(type="CLOTH"); m = o.modifiers[-1]
    q, c = m.settings, m.collision_settings
    q.quality, q.mass, q.air_damping, q.time_scale = 10, .55, 1.5, 1.0
    q.tension_stiffness = q.compression_stiffness = stiff[0]; q.shear_stiffness, q.bending_stiffness, q.bending_damping = 8, stiff[1], 1.0
    c.collision_quality, c.distance_min, c.use_self_collision, c.self_distance_min, c.self_friction = 4, .006, True, .006, 10
    m.point_cache.frame_end = frames
    for f in range(1, frames + 1):
        s.frame_set(f)
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    p = np.array([w.co for w in e.vertices])
    out[name] = fro(p).reshape(nx, nz, 3).astype(np.float32)
    print("cloth", name, out[name].reshape(-1, 3).min(0), out[name].reshape(-1, 3).max(0))


def ball(at, r, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, radius=r, location=to([at])[0]); o = bpy.context.object
    o.scale = (scale[0], scale[2], scale[1]); return o


def limb(a, b, r):
    a, b = np.array(a, float), np.array(b, float); parts = []
    for t in np.linspace(0, 1, 7):
        parts.append(ball(a + (b - a) * t, r[0] + (r[1] - r[0]) * t))
    return parts


def somebody():
    """On their back, a little turned, one knee fallen outwards. Boots stay outside at +x."""
    return [ball((-.72, .115, .02), .105, (1.15, 1, .85))] + limb((-.50, .10, 0), (-.05, .085, .01), (.125, .115)) + limb((-.50, .085, -.13), (-.08, .05, -.24), (.055, .04)) + limb((-.50, .085, .13), (-.20, .06, .30), (.055, .04)) + \
        limb((-.02, .085, -.08), (.40, .12, -.14), (.085, .062)) + limb((.40, .12, -.14), (.88, .06, -.10), (.062, .045)) + limb((-.02, .085, .09), (.42, .075, .12), (.085, .062)) + limb((.42, .075, .12), (.88, .06, .10), (.06, .045))


def goods():
    """Two cases and a drum of something, as high as the artist's."""
    made = []
    for lo, hi, turn in (((-.60, 0, -.42), (.18, .90, .40), 3), ((.10, 0, -.38), (.62, .62, .36), -7), ((-.40, .90, -.30), (.05, 1.0, .20), 11)):
        lo, hi = np.array(lo), np.array(hi)
        bpy.ops.mesh.primitive_cube_add(size=1, location=to([(lo + hi) / 2])[0]); o = bpy.context.object
        d = hi - lo; o.scale = (d[0], d[2], d[1]); o.rotation_euler = (0, 0, np.radians(turn))
        bpy.ops.object.transform_apply(scale=True, rotation=True, location=False)
        bpy.context.view_layer.objects.active = o
        b = o.modifiers.new("b", "BEVEL"); b.width, b.segments = .02, 3
        s = o.modifiers.new("s", "SUBSURF"); s.subdivision_type, s.levels = "SIMPLE", 3
        made.append(o)
    return made


only = sys.argv[sys.argv.index("--") + 3:]
if not only or "heap" in only:
    heap()
if not only or "shroud" in only:
    cloth("shroud", (2.25, 1.62), (150, 108), .34, somebody)
if not only or "covered" in only:
    cloth("covered", (2.9, 2.6), (132, 118), 1.16, goods, stiff=(18, 1.2))
np.savez_compressed(dst, **out)
