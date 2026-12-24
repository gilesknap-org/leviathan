"""World pickups: static, light, origin at the centre of the base, resting on the ground.

run.sh blender pickups.py -- [name ...]
Weapons reuse the first-person mesh and its baked atlas, thinned and laid down; the rest are modelled here.
"""
import json
import math
import os
import sys
import numpy as np
import bpy
from mathutils import Matrix, Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geo
import bake
import fp
from geo import rot

V, T = Vector, Matrix.Translation
OUT = fp.OUT
UP = Matrix(((1, 0, 0), (0, 1, 0), (0, 0, 1))).to_4x4()


def crate(k, w, d, h, mat, lid=True):
    """Small pressed-steel ammunition tin, handle on top."""
    k.box((0, 0, h * .42), (w, d, h * .84), mat, 'weapon', .005, 2)
    if lid:
        k.box((0, 0, h * .90), (w + .006, d + .006, h * .20), mat, 'weapon', .004, 2)
    for s in (-1, 1):
        k.box((s * w * .5, 0, h * .40), (.004, d * .60, h * .44), mat, 'weapon', .0015, 1)
        for y in (-1, 1):
            k.box((s * w * .30, y * d * .5, h * .40), (.012, .005, h * .80), 'steel', 'weapon', .0012, 1)
    # over-centre latch and hinge
    k.box((0, d * .5 + .006, h * .76), (w * .22, .007, h * .30), 'steel', 'weapon', .0015, 1)
    k.cyl((-w * .13, d * .5 + .008, h * .90), (w * .13, d * .5 + .008, h * .90), .0036, 'dark', seg=8)
    k.cyl((-w * .42, -d * .5 - .003, h * .82), (w * .42, -d * .5 - .003, h * .82), .0042, 'steel', seg=8)
    # folded handle
    hw = w * .30
    z = h * 1.0
    k.tube([(-hw, 0, z), (-hw, .004, z + .010), (-hw * .8, .006, z + .016), (hw * .8, .006, z + .016), (hw, .004, z + .010), (hw, 0, z)], .0034, 'steel', seg=6, n=2)
    for s in (-1, 1):
        k.box((s * hw, 0, z + .002), (.014, .018, .005), 'steel', 'weapon', .001, 1)


FRONT = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0))).to_4x4()     # text on a +Y face
FLATM = Matrix(((-1, 0, 0), (0, -1, 0), (0, 0, 1))).to_4x4()    # text on top, read from +Y


def ammo_rivet(k):
    import w_rivet
    crate(k, .150, .100, .072, 'teal')
    k.text('RIVETS', .024, T((0, .0532, .030)) @ FRONT, 'stencil')
    k.text('12 x HD-7', .0100, T((0, .0532, .0125)) @ FRONT, 'stencil')
    # a spare drum leaning on the side
    w_rivet.drum(k, 'weapon', T((.108, .006, .0458)) @ rot(0, 0, 14))


def ammo_breacher(k):
    import w_breacher as b
    crate(k, .128, .096, .066, 'red')
    k.text('BREACH', .022, T((0, .0512, .030)) @ FRONT, 'stencil')
    k.text('SHOT 00', .0100, T((0, .0512, .0125)) @ FRONT, 'stencil')
    for x, y, r in ((.095, .010, 8), (.092, -.030, -26), (.030, .078, 74)):
        i = k.mark()
        b.shell(k, 'weapon', 0)
        k.xform(k.since(i), T((x, y, .0126)) @ rot(0, 0, r) @ T((0, -b.BY - .03, -b.BZ)))


def ammo_arc(k):
    """Coolant cell for the arc lance."""
    Z = (0, 0, 1)
    k.lathe([(.030, 0), (.036, .003), (.036, .020), (.031, .024)], (0, 0, 0), Z, 'cream', seg=22)
    k.lathe([(.0290, .022), (.0290, .094)], (0, 0, 0), Z, 'arcglow', seg=20)
    k.lathe([(.031, .092), (.036, .096), (.036, .118), (.030, .124), (.014, .124), (.014, .132), (.018, .133), (.018, .142), (.012, .144)], (0, 0, 0), Z, 'cream', seg=22)
    for i in range(4):
        a = math.radians(90 * i + 45)
        k.cyl((math.cos(a) * .033, math.sin(a) * .033, .016), (math.cos(a) * .033, math.sin(a) * .033, .102), .0042, 'copper', seg=8)
    for z in (.044, .070):
        k.ring((0, 0, z), Z, .0355, .0028, .0060, 'steel', seg=22)
    k.text('ARC', .014, T((0, .0365, .107)) @ FRONT, 'stencil')


def flare(k):
    import w_flare
    i = k.mark()
    w_flare.model(k)
    for o in [o for o in k.since(i) if o['bone'] == 'ember']:
        k.parts.remove(o)
        bpy.data.objects.remove(o)
    k.xform(k.since(i), T((0, 0, .0185)) @ rot(0, 0, 20))
    j = k.mark()
    for o in list(k.since(i))[:]:
        k.dup(o, T((.041, -.010, 0)) @ rot(0, 0, -9))
    k.ring((.020, -.004, .0185), (0, 1, 0), .001, .001, .001, 'dark', seg=3) if False else None


def injector(k):
    import w_injector
    i = k.mark()
    w_injector.model(k)
    for o in [o for o in k.since(i) if o['bone'] == 'needle']:
        k.parts.remove(o)
        bpy.data.objects.remove(o)
    k.lathe([(.0098, .104), (.0098, .126), (.0070, .146), (.0050, .150), (0, .150)], (0, 0, 0), (0, 1, 0), 'red', seg=14, cap=False)
    k.xform(k.since(i), T((0, 0, .0185)) @ rot(0, 62, 0))


def amber(k):
    """Raw lump: a cluster of chipped faceted growths in a stone crust."""
    import bmesh
    rng = np.random.default_rng(14)
    lumps = [((0, 0, .030), .034, 'amber'), ((.026, .010, .022), .023, 'amber'), ((-.024, .014, .020), .022, 'amber'), ((-.006, -.026, .020), .022, 'amber'), ((.012, .026, .016), .016, 'amber'),
             ((-.004, .004, .052), .018, 'amber'), ((.016, -.022, .010), .016, 'crust'), ((-.030, -.012, .009), .018, 'crust'), ((.036, .000, .007), .014, 'crust'), ((-.014, .034, .008), .015, 'crust')]
    for c, r, m in lumps:
        bm = bmesh.new()
        n = rng.normal(size=(26 if m == 'amber' else 18, 3))
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        p = n * r * rng.uniform(.82, 1.08, (len(n), 1)) * (1, 1, 1.12)
        for q in p:
            bm.verts.new(V(q) + V(c))
        res = bmesh.ops.convex_hull(bm, input=bm.verts)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
        for v in bm.verts:
            v.co.z = max(v.co.z, 0)
        k.add(bm, m, 'weapon', .0016, 1, 12, sharp=20)


def keycard(k):
    k.prism([(-.043, -.027), (.043, -.027), (.043, .021), (.037, .027), (-.043, .027)], 0, .0022, 'card', bevel=.0006, segs=1, m=Matrix(((0, 1, 0, 0), (0, 0, 1, 0), (1, 0, 0, 0), (0, 0, 0, 1))))
    k.box((0, .0170, .0023), (.086, .0120, .0004), 'cardred', bevel=0)
    k.text('HALDEN DEEP', .0068, T((.004, .0170, .0026)), 'stencil', depth=.0001)
    k.box((-.028, -.006, .0023), (.022, .026, .0004), 'cardgrey', bevel=0)
    k.lathe([(.0056, 0), (.0046, .0004), (0, .0004)], (-.028, -.001, .0024), (0, 0, 1), 'dark', seg=10, cap=False)
    k.box((-.028, -.0140, .0026), (.0150, .0085, .0004), 'dark', bevel=.0002, segs=1)
    k.text('SHAFT ACCESS', .0056, T((.014, .003, .0024)), 'ink', depth=.0001)
    k.text('LEVEL 2', .0084, T((.008, -.0085, .0024)), 'ink', depth=.0001)
    k.box((.030, -.017, .0024), (.012, .009, .0004), 'brass', bevel=0)
    for i in range(3):
        k.box((.030, -.0140 - i * .003, .0027), (.0125, .0004, .0002), 'dark', bevel=0)
    k.cyl((.0385, .0170, -.0001), (.0385, .0170, .0032), .0026, 'void', seg=8, bevel=0)
    # lanyard
    k.tube([(.0385, .0170, .003), (.050, .026, .0030), (.066, .020, .0022), (.072, .000, .0020), (.062, -.022, .0020), (.074, -.040, .0020), (.052, -.052, .0020), (.010, -.046, .0020), (-.030, -.044, .0020), (-.056, -.030, .0022),
            (-.060, .010, .0022), (-.050, .034, .0022), (-.010, .040, .0022), (.030, .036, .0026), (.0385, .0170, .003)], .0019, 'redrub', seg=6, n=4)


def fuse(k):
    """Power cell / fuse for station breakers: ceramic body, brass ends, a lit window."""
    Y = (0, 1, 0)
    k.lathe([(.022, -.100), (.032, -.096), (.034, -.090), (.034, -.062), (.030, -.058)], (0, 0, 0), Y, 'brass', seg=22)
    k.lathe([(.030, .058), (.034, .062), (.034, .090), (.032, .096), (.022, .100)], (0, 0, 0), Y, 'brass', seg=22)
    k.lathe([(.0290, -.060), (.0290, .060)], (0, 0, 0), Y, 'ceramic', seg=22)
    for y in (-.036, .036):
        k.ring((0, y, 0), Y, .0290, .0026, .006, 'steel', seg=22)
    k.lathe([(.0294, -.014), (.0304, -.013), (.0304, .013), (.0294, .014)], (0, 0, 0), Y, 'heat', seg=22, cap=False)
    for i in range(6):
        a = 60 * i
        k.box((.0305 * math.cos(math.radians(a)), 0, .0305 * math.sin(math.radians(a))), (.004, .074, .0065), 'steel', bevel=.001, segs=1, r=rot(0, -a))
    for s in (-1, 1):
        k.box((0, s * .108, 0), (.008, .026, .034), 'copper', bevel=.0014, segs=1)
    k.xform(k.parts, T((0, 0, .0350)) @ rot(0, 0, 24))


def fork(k):
    """Iri's tuning fork: big, hand-forged, a bone-pale handle wrapped in cord."""
    r = .0062
    pts = [(-.0165, .215, 0), (-.0168, .150, 0), (-.0165, .085, 0), (-.0125, .066, 0), (0, .058, 0), (.0125, .066, 0), (.0165, .085, 0), (.0168, .150, 0), (.0165, .215, 0)]
    k.tube(pts, r, 'cleansteel', seg=10, n=4)
    for s in (-1, 1):
        k.lathe([(r, 0), (r * 1.25, .001), (r * 1.25, .010), (r, .011)], (s * .0167, .160, 0), (0, 1, 0), 'brass', seg=12, cap=False)
    k.lathe([(.0062, .0560), (.0095, .050), (.0072, .044), (.0072, .034), (.0105, .031), (.0105, .026), (.0078, .024)], (0, 0, 0), (0, 1, 0), 'brass', seg=14, cap=False)
    k.lathe([(.0078, .024), (.0098, .004), (.0106, -.022), (.0090, -.050), (.0112, -.062), (.0092, -.070), (0, -.072)], (0, 0, 0), (0, 1, 0), 'bone', seg=14, cap=False, sharp=70)
    for i in range(5):
        k.torus((0, .012 - i * .0042, 0), (0, 1, .12), .0102, .0019, 'tape', seg=12, n=5)
    k.torus((0, -.077, 0), (1, 0, 0), .0062, .0013, 'brass', seg=12, n=5)
    k.xform(k.parts, T((0, -.07, .0115)))


def log(k):
    """Rugged data slate with a cracked, lit screen."""
    w, h, t = .118, .172, .020
    k.box((0, 0, t / 2), (w, h, t), 'dark', bevel=.0050, segs=2)
    for x in (-1, 1):
        for y in (-1, 1):
            k.box((x * (w / 2 - .006), y * (h / 2 - .006), t / 2), (.022, .022, t + .005), 'rubber', bevel=.0050, segs=2)
    k.box((0, .014, t + .0002), (w - .026, h - .058, .0030), 'steel', bevel=.0010, segs=1)
    k.box((0, .014, t + .0010), (w - .034, h - .066, .0024), 'screen', bevel=0)
    # waveform and text lines on the display
    z = t + .0024
    for i in range(23):
        a = abs(math.sin(i * 1.7) * math.sin(i * .37 + .4))
        k.box((-.036 + i * .00327, .032, z), (.0014, .004 + .026 * a, .0002), 'screenline', bevel=0)
    for i, ln in enumerate((.062, .070, .054, .066, .030)):
        k.box((-.036 + ln / 2, .004 - i * .0068, z), (ln, .0018, .0002), 'screenline', bevel=0)
    # controls
    y = -.066
    k.lathe([(.0095, 0), (.0095, .0022), (.0075, .0034), (0, .0034)], (0, y, t), (0, 0, 1), 'redrub', seg=16, cap=False)
    for x in (-.030, -.018, .018, .030):
        k.box((x, y, t + .001), (.0080, .0090, .0040), 'rubber', bevel=.001, segs=1)
    for i in range(4):
        k.box((.0, -.0800 + i * .0001 + 0, t), (.026, .0014, .0006), 'void', bevel=0) if i == 0 else None
    k.lathe([(.0040, 0), (.0040, .018), (.0030, .020)], (w / 2 - .020, h / 2 - .004, t / 2), (0, 1, 0), 'rubber', seg=8)
    k.box((-.034, -.0520 + .0, t + .0004), (.040, .0070, .0006), 'cream', bevel=0)
    k.text('I. VANCE', .0058, T((-.034, -.0520, t + .0008)), 'ink', depth=.0001)
    k.xform(k.parts, rot(0, 0, 0))


ITEMS = {'ammo_rivet': (ammo_rivet, 1024, 0), 'ammo_breacher': (ammo_breacher, 1024, 0), 'ammo_arc': (ammo_arc, 1024, 1.8), 'injector': (injector, 512, 1.8), 'flare': (flare, 512, 0),
         'amber': (amber, 1024, 1.8), 'keycard': (keycard, 512, 0), 'fuse': (fuse, 1024, 1.6), 'fork': (fork, 512, 0), 'log': (log, 1024, 1.2)}
WEAPONS = {'spanner': ('fp_spanner', .55, rot(0, 90, 0), 0.), 'rivet': ('fp_rivet', .30, rot(0, 82, 0), .24), 'breacher': ('fp_breacher', .30, rot(0, 84, 0), 0.),
           'arc': ('fp_arc', .30, rot(0, 82, 0), 2.), 'grapple': ('fp_grapple', .32, Matrix(), 1.5)}


def finish(ob, name, emit, meta):
    P = np.array([v.co for v in ob.data.vertices])
    lo, hi = P.min(0), P.max(0)
    ob.data.transform(T((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2])))
    ob.data.calc_loop_triangles()
    n = len(ob.data.loop_triangles)
    meta[name] = {'tris': n, 'size': [round(float(x), 3) for x in (hi - lo)[[0, 2, 1]]]}
    ob.name = ob.data.name = 'pickup_' + name
    bake.select(ob)
    p = os.path.join(OUT, f'pickup_{name}.glb')
    bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', use_selection=True, export_yup=True, export_animations=False, export_image_format='JPEG', export_jpeg_quality=84,
                              export_image_quality=84, export_skins=False, export_morph=False)
    print('pickup', name, n, 'tris', os.path.getsize(p) // 1000, 'KB', flush=True)


def shrink(img, n):
    img.scale(n, n)


def main(names):
    mp = os.path.join(OUT, 'pickups.json')
    meta = json.load(open(mp)) if os.path.exists(mp) else {}
    for n in names:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        import mat
        mat._cache.clear()
        if n in WEAPONS:
            src, ratio, r, emit = WEAPONS[n]
            with bpy.data.libraries.load(os.path.join(bake.CACHE, src + '.blend')) as (a, b):
                b.objects = ['weapon']
            ob = b.objects[0]
            bpy.context.scene.collection.objects.link(ob)
            ob.vertex_groups.clear()
            m = bake.final_material(src, bool(emit), emit or 1)
            for im in bpy.data.images:
                if im.name.startswith(src):
                    shrink(im, 1024)
            bake.set_final(ob, m)
            geo.Kit.mod(ob, 'DECIMATE', ratio=ratio, use_collapse_triangulate=True, delimit={'UV'})
            ob.data.transform(r)
        else:
            fn, size, emit = ITEMS[n]
            k = geo.Kit()
            fn(k)
            for o in k.parts:
                o['bone'] = 'weapon'
            ob = bake.join(k.parts, 'pickup')
            bake.unwrap(ob, .004)
            bake.bake(ob, 'pickup_' + n, size, emit=bool(emit), samples=12)
            bake.set_final(ob, bake.final_material('pickup_' + n, bool(emit), emit or 1))
            ob.vertex_groups.clear()
            ob.data.calc_loop_triangles()
            n3 = len(ob.data.loop_triangles)
            if n3 > 2900:
                geo.Kit.mod(ob, 'DECIMATE', ratio=2900 / n3, use_collapse_triangulate=True, delimit={'UV'})
        finish(ob, n, emit, meta)
    json.dump(meta, open(mp, 'w'), indent=1, sort_keys=True)


if __name__ == '__main__':
    a = [x for x in sys.argv[sys.argv.index('--') + 1:]]
    main(a or list(WEAPONS) + list(ITEMS))
