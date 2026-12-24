"""Small CPU renders for checking work."""
import math
import numpy as np
import bpy
from mathutils import Vector


def setup(res=(480, 480), samples=16, fog=(0.012, 0.014, 0.018), scale=1.0, floor=True):
    sc = bpy.context.scene
    for n in ("key", "rim", "fill", "cam", "floor"):
        if n in bpy.data.objects:
            bpy.data.objects.remove(bpy.data.objects[n])
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.cycles.denoiser = "OPENIMAGEDENOISE"
    sc.cycles.max_bounces = 3
    sc.cycles.use_persistent_data = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.view_settings.exposure = 0.3
    w = bpy.data.worlds.new("stage")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*fog, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 4
    sc.world = w
    for name, loc, size, power, col in (
            ("key", (1.6, 2.2, 2.4), 0.9, 95, (1.0, 0.86, 0.70)),
            ("rim", (-1.8, -2.0, 2.0), 1.0, 120, (0.45, 0.68, 1.0)),
            ("fill", (-2.4, 1.6, 0.8), 2.0, 26, (0.62, 0.75, 1.0))):
        d = bpy.data.lights.new(name, "AREA")
        d.size, d.energy, d.color = size * scale, power * scale * scale, col
        o = bpy.data.objects.new(name, d)
        o.location = Vector(loc) * scale
        o.rotation_euler = (Vector((0, 0, 0.4 * scale)) - o.location).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(o)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    if floor:
        bpy.ops.mesh.primitive_plane_add(size=60)
        f = bpy.context.object
        f.name = "floor"
        m = bpy.data.materials.new("floor")
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        ch = m.node_tree.nodes.new("ShaderNodeTexChecker")
        ch.inputs["Scale"].default_value = 60 * 4
        ch.inputs["Color1"].default_value = (0.10, 0.105, 0.11, 1)
        ch.inputs["Color2"].default_value = (0.075, 0.08, 0.085, 1)
        m.node_tree.links.new(ch.outputs[0], b.inputs["Base Color"])
        b.inputs["Roughness"].default_value = 0.65
        f.data.materials.append(m)
    return cam


def aim(cam, target, dist, yaw, pitch, lens=70):
    """yaw 0 looks at the model's face (+Y), 90 at its right side (+X)."""
    y, p = math.radians(yaw), math.radians(pitch)
    d = Vector((math.sin(y) * math.cos(p), math.cos(y) * math.cos(p), math.sin(p)))
    cam.location = Vector(target) + d * dist
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens


def shoot():
    sc = bpy.context.scene
    path = bpy.app.tempdir + "shot.exr"
    sc.render.filepath = path
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"
    sc.render.filepath = path = bpy.app.tempdir + "shot.png"
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(path, check_existing=False)
    w, h = im.size
    px = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(px)
    bpy.data.images.remove(im)
    return px.reshape(h, w, 4)[::-1, :, :3].copy()


def sheet(images, cols, path, quality=82, gap=3):
    h, w = images[0].shape[:2]
    rows = -(-len(images) // cols)
    out = np.full((rows * (h + gap) - gap, cols * (w + gap) - gap, 3), 0.02, np.float32)
    for i, a in enumerate(images):
        r, c = divmod(i, cols)
        out[r * (h + gap):r * (h + gap) + h, c * (w + gap):c * (w + gap) + w] = a
    H, W = out.shape[:2]
    im = bpy.data.images.new("sheet", W, H, alpha=False)
    buf = np.ones((H, W, 4), np.float32)
    buf[..., :3] = out[::-1]
    im.pixels.foreach_set(buf.ravel())
    im.file_format = "JPEG"
    im.filepath_raw = str(path)
    im.save(quality=quality)
    bpy.data.images.remove(im)
    print("wrote", path, flush=True)
