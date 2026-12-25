"""Marlow in the wheelhouse as the opening sees them from outside: somebody of 1.98 m seated in a yellow oilskin with the
hood up and nothing but dark in it. The arms are not here, they are the ones of play (HelmHands).
Origin between the eyes, +Y ahead, +Z up. The hood turns about the neck by itself.
  tools/run.sh blender tools/setpieces/helmsman.py"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *  # noqa: E402,F403

VOX = .005
NECK = np.array([0, -.075, -.19])


def ball(p, c, r):
    """An ellipsoid, near enough a distance."""
    q = (p - np.float32(c)) / np.float32(r)
    k = np.linalg.norm(q, axis=-1)
    g = np.linalg.norm(q / np.float32(r), axis=-1)
    return k * (k - 1) / np.maximum(g, 1e-6)


def rod(p, a, b, ra, rb):
    d, t = seg_dist(p, a, b)
    return d - mix(ra, rb, t)


def folds(p, along, across, seed):
    """Creases that run one way: long in `along`, close together in `across`."""
    q = np.stack([p @ np.float32(along), p @ np.float32(across), p @ np.float32(np.cross(along, across))], -1)
    return ridged(q * np.float32([3.2, 13.0, 5.0]) + .35 * fbm(p * 6, 2, seed=seed)[:, None], 2, seed=seed) - .5


def coat(p):
    x, y, z = p.T
    d = ball(p, (0, -.10, -.40), (.225, .150, .215))
    d = smin(d, ball(p, (0, -.12, -.62), (.238, .180, .25)), .08)
    d = smin(d, ball(p, (0, -.13, -.82), (.245, .215, .13)), .07)
    d = smin(d, ball(p, (0, -.145, -.29), (.175, .105, .115)), .06)          # the back, bent to the wheel
    for s in (-1, 1):
        d = smin(d, rod(p, (s * .05, -.085, -.205), (s * .195, -.075, -.270), .072, .080), .06)
        d = smin(d, rod(p, (s * .200, -.07, -.275), (s * .225, -.02, -.345), .082, .066), .05)
        d = smin(d, rod(p, (s * .11, -.10, -.83), (s * .19, .30, -.80), .118, .100), .05)
        d = smin(d, rod(p, (s * .19, .30, -.82), (s * .19, .27, -1.24), .092, .082), .03)
    # Slack cloth: across the back from the armpits, round the waist, over the lap
    back = smooth(.0, -.12, y)
    waist = gauss(z, -.60, .13)
    d = d - .022 * back * smooth(-.62, -.36, z) * folds(p, (.80, 0, .60), (-.60, 0, .80), 3) * smooth(-.02, .10, x)
    d = d - .022 * back * smooth(-.62, -.36, z) * folds(p, (-.80, 0, .60), (.60, 0, .80), 4) * smooth(.02, -.10, x)
    d = d - .030 * waist * folds(p, (1, 0, .12), (-.12, 0, 1), 7)
    d = d - .020 * smooth(-.70, -.80, z) * folds(p, (.2, 1, 0), (1, -.2, 0), 9)
    d = d - .004 * fbm(p * 9, 3, seed=11)
    # The storm flap over the shoulders, a second skin with an edge
    edge = -.445 + .045 * (x / .2) ** 2 + .008 * fbm(p * np.float32([9, 9, 0]), 2, seed=5)
    flap = smax(smax(d - .015 - .012 * smooth(-.34, -.445, z), edge - z, .006), np.abs(x) - .185, .02)
    d = np.minimum(d, flap)
    # The collar the hood goes into
    r = np.hypot(x / 1.12, y + .078)
    ring = np.abs(r - (.112 + .10 * np.clip(-.13 - z, -.1, .2))) - .010
    ring = smax(smax(ring, z + .165 + .02 * smooth(-.05, .1, y), .01), -.27 - z, .01)
    return smin(d, ring, .02)


def hood_body(p, grow):
    """The outside of the hood, `grow` metres larger."""
    x, y, z = p.T
    d = ball(p, (0, -.085, .000), (.136, .172, .172))
    d = smin(d, ball(p, (0, .030, .004), (.122, .125, .160)), .05)          # carried forward over the brow
    d = smin(d, ball(p, (0, -.190, .075), (.055, .085, .070)), .10)          # and to a blunt point behind
    d = smin(d, rod(p, (0, -.075, -.09), (0, -.085, -.27), .108, .128), .07)
    return d - grow


def rim(p):
    """How far ahead of the hood's edge: it hangs over at the brow and falls back towards the chin."""
    x, y, z = p.T
    return y - (.120 + .10 * smooth(-.02, .16, z) * .35 - .10 * smooth(-.03, -.20, z) - 1.6 * x * x)


def hood(p):
    x, y, z = p.T
    crease = .017 * folds(p, (0, .75, .66), (0, -.66, .75), 21) * smooth(.06, -.06, y) + .006 * fbm(p * 9, 3, seed=8)
    crease = crease + .020 * gauss(z, -.17, .06) * folds(p, (1, 0, 0), (0, 0, 1), 23)
    out = hood_body(p, .0) - crease
    shell = smax(out, -hood_body(p, -.014), .004)
    shell = smax(shell, rim(p), .006)
    # Its rolled edge with the cord in it
    lip = np.sqrt(np.maximum(np.abs(out + .004), 0) ** 2 + np.abs(rim(p) + .004) ** 2) - .0095
    # A seam from the brow over the crown
    seam = smax(np.abs(out) - .0035, np.abs(x) - .006, .004)
    seam = smax(seam, rim(p), .004)
    d = np.minimum(np.minimum(shell, lip), np.where(z > -.12, seam, 1))
    # Open below the chin only as far as the collar
    return smax(d, -.262 - z, .006)


def void(p):
    """What is in it: nothing, close behind the edge, so that no angle finds more."""
    return smax(hood_body(p, -.0125), rim(p) + .028 + .10 * np.maximum(.06 - np.hypot(p[:, 0], p[:, 2] + .01), 0), .02)


def main():
    reset()
    obs = []
    for name, fn, lo, hi, vox, n in (("coat", coat, (-.40, -.42, -1.36), (.40, .46, -.10), VOX, 26000),
                                     ("hood", hood, (-.24, -.36, -.30), (.24, .22, .26), .0035, 16000),
                                     ("void", void, (-.24, -.36, -.30), (.24, .22, .26), .006, 1500)):
        ob = decimate(voxel_mesh(fn, lo, hi, vox, name, cull=2.5), n)
        m = bpy.data.materials.new(name)
        m.diffuse_color = {"coat": (.33, .20, .05, 1), "hood": (.35, .21, .05, 1), "void": (0, 0, 0, 1)}[name]
        ob.data.materials.append(m)
        if name != "coat":
            ob.data.transform(Matrix.Translation(-Vector(NECK)))
            ob.location = NECK
        obs.append(ob)
    path = os.path.join(OUT, "helmsman.glb")
    select(*obs)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_animations=False)
    log("wrote", path, os.path.getsize(path) // 1000, "kB")
    if "look" in sys.argv:
        look(sys.argv[sys.argv.index("look") + 1])


def look(to):
    s = bpy.context.scene
    s.render.engine = "BLENDER_WORKBENCH"
    s.display.shading.light = "STUDIO"
    s.display.shading.color_type = "MATERIAL"
    s.display.shading.show_cavity = True
    s.render.resolution_x = s.render.resolution_y = 700
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 60
    s.collection.objects.link(cam)
    s.camera = cam
    for i, at in enumerate(((2.1, .35, .1), (1.5, 1.7, .2), (1.1, -1.9, .4), (0, 2.2, .1))):
        cam.location = at
        cam.rotation_euler = (Vector((0, -.05, -.35)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        s.render.filepath = f"{to}/{i}.png"
        bpy.ops.render.render(write_still=True)


main()
