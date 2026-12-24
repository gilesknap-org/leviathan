"""Look at the kit: import the exported glbs, give them textured materials driven by the vertex colours, render."""
import math
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Vector

from kitlib import FLESH, MATERIALS, ROOT, TEXTURES, linear

MODELS = ROOT / "game/models"
_cache = {}


def textured(name, old):
    """Stand-in for the game's shader: R shows bare metal, G dirties, B wets."""
    if name in bpy.data.materials and bpy.data.materials[name].get("preview"):
        return bpy.data.materials[name]
    d = TEXTURES / name
    old.name = name + "_raw"
    m = bpy.data.materials.new(name)
    m["preview"] = 1
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    bsdf = N["Principled BSDF"]

    def node(kind, **k):
        n = N.new(kind)
        for a, b in k.items():
            setattr(n, a, b)
        return n

    def img(f, data):
        t = node("ShaderNodeTexImage")
        t.image = bpy.data.images.load(str(d / f), check_existing=True)
        if data:
            t.image.colorspace_settings.name = "Non-Color"
        return t.outputs["Color"]

    def math_(op, a, b, clamp=False):
        n = node("ShaderNodeMath", operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                L.new(v, n.inputs[i])
        return n.outputs[0]

    def mix(f, a, b, kind="MIX"):
        n = node("ShaderNodeMix", data_type="RGBA", blend_type=kind)
        for sock, v in ((n.inputs[0], f), (n.inputs[6], a), (n.inputs[7], b)):
            if isinstance(v, (int, float)):
                sock.default_value = v
            elif isinstance(v, tuple):
                sock.default_value = (*v, 1)
            else:
                L.new(v, sock)
        return n.outputs[2]

    vc = node("ShaderNodeVertexColor", layer_name="Color")
    sep = node("ShaderNodeSeparateColor")
    L.new(vc.outputs["Color"], sep.inputs[0])
    wear, grime, wet = sep.outputs[0], sep.outputs[1], sep.outputs[2]
    no = node("ShaderNodeTexNoise")
    no.inputs["Scale"].default_value = 9
    no.inputs["Detail"].default_value = 6
    geo = node("ShaderNodeNewGeometry")
    L.new(geo.outputs["Position"], no.inputs["Vector"])
    nz = no.outputs["Fac"]
    orm = node("ShaderNodeSeparateColor")
    L.new(img("orm.jpg", True), orm.inputs[0])
    alb = img("albedo.jpg", False)
    painted = "painted" in name or name in ("mat_hazard", "mat_sign")
    bare = (.16, .135, .12) if painted else (.42, .40, .37)
    living = name in FLESH or name == "mat_thread_glow"
    if living:
        bare = (.75, .62, .58)
    if name == "mat_concrete":
        bare = (.36, .345, .315)
    if name in ("mat_timber", "mat_bone", "mat_rock", "mat_rubber", "mat_tile", "mat_fabric", "mat_growth", "mat_amber", "mat_home", "mat_papers", "mat_crystal") or living:
        k = math_("MULTIPLY", wear, .25)
    else:
        k = math_("MULTIPLY", math_("SUBTRACT", math_("ADD", wear, nz), 1.0), 3.5, True)
    c = mix(k, alb, bare)
    gk = math_("MULTIPLY", math_("ADD", math_("MULTIPLY", grime, 1.05), math_("MULTIPLY", math_("SUBTRACT", nz, .5), .35)), 1.0, True)
    c = mix(gk, c, mix(1.0, c, (.17, .145, .115), "MULTIPLY"))
    wk = math_("MULTIPLY", math_("ADD", wet, math_("SUBTRACT", nz, .62)), 2.2, True)
    if living:  # B is translucency here, and everything living is a little wet
        thin, wk = wet, 0.0
    c = mix(wk, c, mix(1.0, c, (.5, .52, .54), "MULTIPLY"))
    L.new(c, bsdf.inputs["Base Color"])
    ro = math_("ADD", math_("MULTIPLY", orm.outputs[1], math_("SUBTRACT", 1, math_("MULTIPLY", wk, .8))), math_("MULTIPLY", gk, .1), True)
    L.new(ro, bsdf.inputs["Roughness"])
    me = math_("MAXIMUM", orm.outputs[2], math_("MULTIPLY", k, .8 if painted else 0))
    L.new(me, bsdf.inputs["Metallic"])
    nm = node("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = .8
    L.new(img("normal.jpg", True), nm.inputs["Color"])
    L.new(nm.outputs[0], bsdf.inputs["Normal"])
    if name == "mat_amber":
        L.new(c, bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = .5
        bsdf.inputs["Subsurface Weight"].default_value = .4
        bsdf.inputs["Subsurface Scale"].default_value = .05
    if name == "mat_crystal":
        bsdf.inputs["Subsurface Weight"].default_value, bsdf.inputs["Subsurface Scale"].default_value = .5, .1
        bsdf.inputs["Coat Weight"].default_value = .5
    if name in FLESH:
        bsdf.inputs["Subsurface Weight"].default_value = .35
        bsdf.inputs["Subsurface Scale"].default_value = .06
        L.new(c, bsdf.inputs["Subsurface Radius"])
        tr = node("ShaderNodeBsdfTranslucent")
        L.new(mix(1.0, c, (1.0, .62, .5), "MULTIPLY"), tr.inputs["Color"])
        ms = node("ShaderNodeMixShader")
        L.new(math_("MULTIPLY", thin, .6), ms.inputs[0]), L.new(bsdf.outputs[0], ms.inputs[1]), L.new(tr.outputs[0], ms.inputs[2])
        out = ms.outputs[0]
        if name == "mat_membrane":
            see = node("ShaderNodeBsdfTransparent")
            m2 = node("ShaderNodeMixShader")
            m2.inputs[0].default_value = .72
            L.new(see.outputs[0], m2.inputs[1]), L.new(out, m2.inputs[2])
            out = m2.outputs[0]
        L.new(out, N["Material Output"].inputs["Surface"])
        bsdf.inputs["Coat Weight"].default_value = .3
        bsdf.inputs["Coat Roughness"].default_value = .25
    if name == "mat_thread_glow":
        L.new(alb, bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 3
    return m


def dress(obs):
    for o in obs:
        if o.type != "MESH":
            continue
        for s in o.material_slots:
            n = s.material.name.split(".")[0].replace("_raw", "") if s.material else ""
            if (TEXTURES / n / "albedo.jpg").exists():
                s.material = textured(n, s.material)
            elif n == "mat_glass":  # the importer multiplies by COLOR_0, which is not a tint
                b = next(x for x in s.material.node_tree.nodes if x.type == "BSDF_PRINCIPLED").inputs["Base Color"]
                for l in list(b.links):
                    s.material.node_tree.links.remove(l)
                b.default_value = (.39, .48, .46, 1)


def load(name, folder=None, pos=(0, 0, 0), yaw=0, collision=False):
    """Instance of an exported glb. pos is Blender space; yaw in degrees counter-clockwise from above."""
    path = next(p for p in (MODELS / f / f"{name}.glb" for f in ([folder] if folder else ["kit", "props"])) if p.exists())
    if name not in _cache or not _cache[name]:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(path))
        new = [o for o in bpy.data.objects if o not in before]
        dress(new)
        col = bpy.data.collections.new("lib_" + name)
        for o in new:
            for c in list(o.users_collection):
                c.objects.unlink(o)
            if collision or "colonly" not in o.name:
                col.objects.link(o)
            else:
                bpy.data.objects.remove(o)
        _cache[name] = col
    e = bpy.data.objects.new(name, None)
    e.instance_type, e.instance_collection = "COLLECTION", _cache[name]
    e.location, e.rotation_euler = pos, (0, 0, math.radians(yaw))
    bpy.context.scene.collection.objects.link(e)
    return e


def setup(size=(960, 600), samples=48, ambient=.15, colour=(.55, .7, .85), exposure=0):
    _cache.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device, s.cycles.samples, s.cycles.use_denoising = "CPU", samples, True
    s.cycles.max_bounces, s.cycles.sample_clamp_indirect = 5, 4
    s.render.threads_mode, s.render.threads = "FIXED", 6
    s.render.resolution_x, s.render.resolution_y = size
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Medium High Contrast"
    s.view_settings.exposure = exposure
    s.render.image_settings.file_format = "PNG"
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*colour, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = ambient
    s.world = w
    return s


def light(kind, pos, power, colour=(1, 1, 1), size=.3, look=None, angle=60):
    d = bpy.data.lights.new("l", kind)
    d.energy, d.color = power, colour
    if kind == "SUN":
        d.angle = size
    elif kind == "AREA":
        d.size = size
    else:
        d.shadow_soft_size = size
    if kind == "SPOT":
        d.spot_size = math.radians(angle)
    o = bpy.data.objects.new("l", d)
    o.location = pos
    if look is not None:
        o.rotation_euler = (Vector(look) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)
    return o


def shoot(path, pos, look, lens=24, ortho=None):
    s = bpy.context.scene
    d = bpy.data.cameras.new("c")
    d.lens, d.clip_start = lens, .02
    if ortho:
        d.type, d.ortho_scale = "ORTHO", ortho
    o = bpy.data.objects.new("c", d)
    o.location = pos
    o.rotation_euler = (Vector(look) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    s.collection.objects.link(o)
    s.camera = o
    s.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def figure(pos, yaw=0, h=1.8):
    """Plain 1.8 m stand-in for scale."""
    m = bpy.data.materials.get("figure") or bpy.data.materials.new("figure")
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (.35, .12, .05, 1)
    e = bpy.data.objects.new("figure", None)
    bpy.context.scene.collection.objects.link(e)
    k = h / 1.8
    for c, r in (((0, 0, 1.66), (.1, .12, .14)), ((0, 0, 1.2), (.21, .13, .33)), ((-.1, 0, .45), (.09, .1, .46)), ((.1, 0, .45), (.09, .1, .46)),
                 ((-.27, 0, 1.1), (.06, .07, .36)), ((.27, 0, 1.1), (.06, .07, .36))):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, location=[a * k for a in c])
        o = bpy.context.object
        o.scale = [a * k for a in r]
        o.data.materials.append(m)
        o.parent = e
    e.location, e.rotation_euler = pos, (0, 0, math.radians(yaw))


def bounds(col):
    lo, hi = Vector([1e9] * 3), Vector([-1e9] * 3)
    bpy.context.view_layer.update()
    for o in col.objects:
        if o.type == "MESH":
            for v in o.data.vertices:
                p = o.matrix_world @ v.co
                for i in range(3):
                    lo[i], hi[i] = min(lo[i], p[i]), max(hi[i], p[i])
    return lo, hi


def thumb(name, folder, path, yaw=30, pitch=20, size=(400, 400), samples=24, hide_top=False, collision=False):
    """Three-point studio shot of one glb, seen from its front (Blender +Y) quarter unless yaw says otherwise."""
    setup(size, samples, .35, (.6, .7, .8))
    e = load(name, folder, collision=collision)
    lo, hi = bounds(e.instance_collection)
    c, r = (lo + hi) / 2, (hi - lo).length / 2
    a, b = math.radians(yaw), math.radians(pitch)
    d = Vector((math.sin(a) * math.cos(b), math.cos(a) * math.cos(b), math.sin(b)))
    side = Vector((d.y, -d.x, 0)).normalized()
    p = 60 * r * r
    light("AREA", c + (d + side * 1.1 + Vector((0, 0, 1.0))) * r * 2, p * 1.7, (1, .93, .82), r * 1.2, c)
    light("AREA", c + (d - side * 1.4) * r * 2, p * .5, (.7, .85, 1), r * 2, c)
    light("AREA", c + (-d + side * .5 + Vector((0, 0, 1.2))) * r * 2.2, p * 1.2, (.75, .9, 1), r, c)
    shoot(path, c + d * r * 3.6, c, 62)


def montage(files, path, cols, size, labels=None):
    pass
