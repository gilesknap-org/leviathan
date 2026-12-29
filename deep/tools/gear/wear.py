"""Bake wear into the existing first-person UVs, preserving the shipped GLBs.

Run with tools/run.sh blender tools/gear/wear.py arms rivet breacher spanner.
This stage uses Blender's numpy and the system Python's Pillow JPEG codec.
All distances in the material functions are millimetres in the maker's frame.
"""
from pathlib import Path
import json
import subprocess
import sys
import time

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

ROOT = Path(__file__).resolve().parents[2] / 'game/models/gear'
OUT = ROOT / 'wear'
FIELD = np.random.default_rng(190477).uniform(-1, 1, 65536).astype('f')


def sat(x):
    return np.clip(x, 0, 1)


def smooth(a, b, x):
    s = sat((x - a) / (b - a))
    return s * s * (3 - 2 * s)


def mix(x, y, f):
    if np.ndim(x) == 2 and np.ndim(f) == 1:
        f = f[:, None]
    return x + (np.asarray(y, 'f') - x) * f


def noise(a, b, seed):
    """Smooth aperiodic value field, coherent across atlas cuts."""
    i, j = np.floor(a), np.floor(b)
    u, v = smooth(0, 1, a - i), smooth(0, 1, b - j)
    k = i.astype('i') * 151 + j.astype('i') * 2269 + seed * 3907
    def row(h):
        return mix(FIELD[h & 65535], FIELD[(h + 151) & 65535], u)
    return mix(row(k), row(k + 2269), v)


def volume(x, y, z, seed):
    """Trilinear noise for receivers where a planar projection streaks on a bevel."""
    layer = np.floor(z)
    val = noise(x + 113*layer, y - 47*layer, seed)
    return mix(val, noise(x + 113*(layer+1), y - 47*(layer+1), seed), smooth(0, 1, z-layer))


def gaussian(x):
    return np.exp(-x * x)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-7)


def jpeg(raw, scale):
    read = """import sys, io
from PIL import Image
im = Image.open(io.BytesIO(sys.stdin.buffer.read())).convert("RGB")
if int(sys.argv[1]) > 1:
    im = im.resize((im.width*2, im.height*2), Image.Resampling.BICUBIC)
sys.stdout.buffer.write(im.tobytes())"""
    a = np.frombuffer(subprocess.check_output(['/usr/bin/python3', '-c', read, str(scale)], input=raw), 'u1')
    size = int((a.size // 3) ** .5)
    return a.reshape(size, size, 3)


def save(path, pixels):
    write = """import sys
from PIL import Image
n = int(sys.argv[2])
im = Image.frombytes("RGB", (n, n), sys.stdin.buffer.read())
im.save(sys.argv[1], quality=92, subsampling=0, optimize=True)"""
    subprocess.run(['/usr/bin/python3', '-c', write, str(path), str(len(pixels))],
                   input=pixels.tobytes(), check=True)


def source(name):
    src = ROOT / f'fp_{name}.glb'
    raw = src.read_bytes()
    length = int.from_bytes(raw[12:16], 'little')
    doc = json.loads(raw[20:20 + length])
    def buf(index):
        view = doc['bufferViews'][index]
        at = 28 + length + view.get('byteOffset', 0)
        return raw[at:at + view['byteLength']]
    def attr(i):
        a = doc['accessors'][i]
        dtype = {5126: '<f4', 5123: '<u2', 5125: '<u4'}[a['componentType']]
        return np.frombuffer(buf(a['bufferView']), dtype, offset=a.get('byteOffset', 0)).reshape(a['count'], -1)
    prefix = 'arms' if name == 'arms' else 'fp_' + name
    maps = {im['name'].split('_')[-1]: jpeg(buf(im['bufferView']), 2 if name == 'arms' else 1) for im in doc['images']
            if im['name'].startswith(prefix + '_')}
    m = 0 if name == 'arms' else 1
    prim = doc['meshes'][m]['primitives'][0]
    tr = attr(prim['indices']).astype('i').reshape(-1, 3)
    p, n, uv = [attr(prim['attributes'][key]) for key in ('POSITION', 'NORMAL', 'TEXCOORD_0')]
    if name == 'arms':
        # Hand.py packs the left hand onto exactly the same texels. Leave
        # the separate gauge and the metal clamps untouched.
        tr = tr[p[tr, 0].mean(1) > 0]
        p = (p[:, [0, 2, 1]] * np.array([1, -1, 1], 'f') - np.array([.205, .530, -.285], 'f'))
        n = n[:, [0, 2, 1]] * np.array([1, -1, 1], 'f')
    else:
        skin = doc['skins'][doc['nodes'][next(i for i, nd in enumerate(doc['nodes']) if nd.get('mesh') == m)]['skin']]
        joints = [doc['nodes'][i]['name'] for i in skin['joints']]
        bind = attr(skin['inverseBindMatrices'])[joints.index('weapon')].reshape(4, 4)
        p = p @ bind[:3, :3] + bind[3, :3]
        n = n @ bind[:3, :3]
    print(name, len(tr), 'triangles', 'bounds mm', (p.min(0)*1000).round(2), (p.max(0)*1000).round(2), flush=True)
    return maps, tr, p * 1000, n, uv


def corners(t, p):
    """Dihedral angle across each edge, including normal and UV splits.

    A convex change over about twelve degrees abrades the covering. An
    inside corner retains dirt. A triangle diagonal has neither effect.
    """
    _, ids = np.unique(np.rint(p * 500).astype('i'), axis=0, return_inverse=True)
    ids = ids.reshape(-1)[t]
    a, b = np.roll(ids, 1, axis=1), np.roll(ids, 2, axis=1)
    edge = (np.minimum(a, b).astype('int64') * len(p) + np.maximum(a, b)).ravel()
    order = edge.argsort()
    equal = edge[order[1:]] == edge[order[:-1]]
    i, j = order[:-1][equal], order[1:][equal]
    tri = p[t]
    cross = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    normal = unit(cross)
    high = np.linalg.norm(cross, axis=1)[:, None] / np.maximum(
        np.linalg.norm(np.roll(tri, 1, axis=1) - np.roll(tri, 2, axis=1), axis=2), 1e-6)
    a, b = i // 3, j // 3
    amount = smooth(.018, .22, 1 - (normal[a] * normal[b]).sum(1))
    mid = tri.mean(1)
    sign = np.sign(((mid[a] - mid[b]) * normal[a]).sum(1))
    scores = np.zeros(len(t) * 3, 'f')
    scores[i] = scores[j] = sign * amount
    return high, scores.reshape(-1, 3)


def raster(t, p, n, uv, size):
    """Barycentric interpolation in the actual UVs of the shipped mesh."""
    v = uv[t] * size - .5
    low = np.maximum(np.ceil(v.min(1)).astype('i'), 0)
    spans = np.maximum(0, np.minimum(np.floor(v.max(1)).astype('i') + 1, size) - low)
    counts = spans.prod(1)
    ends = counts.cumsum()
    heights, scores = corners(t, p)
    surface = np.zeros((size * size, 9), 'f')
    start = 0
    while start < len(t):
        stop = ends.searchsorted(ends[start] + 480000, side='right')
        count = counts[start:stop]
        k = np.repeat(np.arange(start, stop), count)
        start = stop
        if not len(k):
            continue
        offset = np.arange(len(k)) - np.repeat(count.cumsum() - count, count)
        x, y = low[k, 0] + offset % spans[k, 0], low[k, 1] + offset // spans[k, 0]
        origin = v[k, 0]
        a, b = v[k, 1] - origin, v[k, 2] - origin
        dx, dy = x - origin[:, 0], y - origin[:, 1]
        det = a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]
        den = np.where(abs(det) < 1e-7, 1, det)
        u = (dx * b[:, 1] - dy * b[:, 0]) / den
        w = (dy * a[:, 0] - dx * a[:, 1]) / den
        ok = (u >= 0) & (w >= 0) & (u + w <= 1) & (abs(det) > 1e-7)
        bc = np.stack([1 - u[ok] - w[ok], u[ok], w[ok]], 1).astype('f')
        idx, k = y[ok] * size + x[ok], k[ok]
        surface[idx, :3] = np.einsum('ij,ijk->ik', bc, p[t[k]])
        surface[idx, 3:6] = unit(np.einsum('ij,ijk->ik', bc, n[t[k]]))
        d = bc * heights[k]
        surface[idx, 6] = np.max(gaussian(d / 1.45) * np.maximum(0, scores[k]), 1)
        surface[idx, 7] = np.max(gaussian(d / 2.4) * np.maximum(0, -scores[k]), 1)
        surface[idx, 8] = 1
    return surface.reshape(size, size, 9)


def stitch(d, along, spacing=3.65):
    """A twist of flax, its two needle holes and a compressed welt."""
    phase = (along / spacing + .5) % 1 - .5
    hole = gaussian((abs(phase) - .38) / .11) * gaussian(d / .75)
    thread = gaussian((d - .35 * phase) / .46) * smooth(.50, .28, abs(phase))
    height = (.44 * gaussian((abs(d) - 1.12) / .85) - .46 * gaussian(d / .85)
              + .83 * thread - .54 * hole)
    return thread, hole, height


def leather(p, n, c, orm):
    x, y, z = p.T
    top = smooth(.05, .57, n[:, 2])
    side = smooth(.15, .85, abs(n[:, 0]))
    u, v = x + .42 * z, y + .65 * z
    broad = noise(u * .066, v * .05, 91)
    wear = noise(u * .36, v * .31, 88)
    grain = noise(1.75 * u, 2.12 * v, 17)
    # Natural short veins subdivide pebbled skin. Vary the length and
    # direction of the grain with the distortion of the leather.
    a = .62 * u + .2 * v + .37 * wear
    b = .54 * v - .08 * u + .4 * broad
    i, j = np.floor(a), np.floor(b)
    h1 = h2 = np.full(len(a), 12, 'f')
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            seed = ((i.astype('i') + dx) * 1723 + (j.astype('i') + dy) * 673) & 65535
            d = ((a - i - dx - .5 - FIELD[seed] * .42)**2 +
                 (b - j - dy - .5 - FIELD[(seed + 173) & 65535] * .42)**2)
            h2, h1 = np.minimum(h2, np.maximum(h1, d)), np.minimum(h1, d)
    pebble = smooth(.01, .37, h2 - h1)
    # Restore the material breaks of the original hand sculpt. Keep the
    # dorsal pads graphite and work the ochre hide lighter at flex points.
    r, g, blue = c.T
    suede = smooth(8, 35, r - blue) * (1 - smooth(109, 146, g))
    thread = smooth(96, 146, g) * smooth(16, 48, r - blue)
    rubber = smooth(105, 62, r) * (1 - suede)
    palm = smooth(0, -.45, n[:, 2])
    leather = np.stack([120 + 18*broad, 75 + 15*broad, 42 + 11*broad], 1)
    base = mix(c, [68, 57, 46], .38 * (1 - rubber))
    base = mix(base, leather, .48 * suede)
    base = mix(base, [34, 37, 38], .62 * rubber)
    # Folds at the proximal phalanges and the branching folds at the web.
    knuckle = np.interp(x, [-36.5, -12, 12.5, 35], [94, 99, 94, 83]).astype('f')
    web = smooth(-10, -40, x) * smooth(112, 76, y)
    g1 = y - knuckle + 2 * broad + 2.6 * n[:, 0]
    joint = smooth(55, 92, y) * (1 - web)
    g2 = y - 27 + .57 * x - .007 * x*x + 1.7 * broad
    folds = np.zeros(len(x), 'f')
    ridge = folds.copy()
    for rel, mask in ((g1, joint), (g1 - 42, joint), (g1 - 68, joint), (g2, web + .48*palm),
                      (g2 - 14, .6 * web + .24 * side)):
        for shift, amp in ((-3.7, .64), (-.3, 1), (2.8, .70)):
            d = rel - shift + .45 * wear + .24 * shift * broad
            width = .55 + .22 * wear
            folds += gaussian(d / width) * amp * mask
            ridge += gaussian((d - .91) / .92) * amp * mask
    folds, ridge = sat(folds), sat(ridge)
    # A curved double-stitched thumb gusset. The continuous thread runs
    # alongside the original whip stitching around each fingertip.
    d = x + 38 + .0044 * (y - 47)**2 - .21 * (y - 47) + .20 * wear
    welt = smooth(5, 22, y) * smooth(94, 78, y) * smooth(-20, 2, z) * smooth(-19, -28, x)
    t, hole, groove = stitch(abs(d) - 1.65, y + .12*x)
    hole *= welt
    thread = np.maximum(thread, t * welt)
    # Thumb gusset. It follows the bent thumb, disappearing into the web.
    along = .74*(y-22) - .64*(x+28) - .2*(z+12)
    across = .65*(y-22) + .76*(x+28)
    angle = np.arctan2(across, z + 12 + .21*along)
    thumb = smooth(-29, -43, x) * smooth(6, 22, along) * smooth(110, 92, along)
    band = along - 35 + 2.5*np.sin(angle + .8) + .53 * broad + .12*wear
    binding = smooth(4.6, 3.4, abs(band)) * thumb
    ts, hs, stitch_h = stitch((abs(band) - 2.32) * .81, angle * 15.1, 4.75)
    thread = np.maximum(thread, ts * thumb)
    hole += hs * thumb
    flex = along - 64 + 3 * np.sin(angle) + .53*broad
    for off in [-4.1, -.7, 2.1, 4.4]:
        valley = flex - off + .38*wear + off*.18*broad
        folds = np.maximum(folds, thumb * gaussian(valley/.64))
        ridge = np.maximum(ridge, thumb * gaussian((valley-1)/.94))
    binding_height = (stitch_h*.8 - .7*gaussian((abs(band)-4.7)/.57)) * thumb
    base = mix(base, [55, 31, 18], binding * .9)
    base = mix(base, [38, 32, 29], thumb * smooth(38, 54, along) * .52)
    exposed = sat(.6 * smooth(62, 95, y) + .65 * side + .3 * ridge + .34 * broad + .26 * wear)
    scuff = smooth(.65, 1.21, wear + .6 * grain + .4 * broad) * exposed
    base = mix(base, [173, 130, 84], (.20 + .15*palm)*exposed*suede + .47*scuff*(1-rubber))
    base = mix(base, [102, 99, 89], .42 * scuff * rubber)
    base *= (1 + .12*broad + .115*wear + .085*grain + .105*(pebble - .58)
             - .43*folds + .16*ridge - .40*hole)[:, None]
    base = mix(base, [229, 189, 122], sat(thread * 1.25))
    grime = smooth(.58, .05, orm[:, 0]) * .64 + .25 * smooth(-.4, -.78, broad + .38 * wear)
    base = mix(base, [25, 19, 16], sat(grime))
    orm[:, 0] *= 1 - .14 * folds - .22 * hole
    orm[:, 1] = sat(.63 + .13*rubber - .18*suede - .12*exposed + .09*wear + .13*thread + .12*folds)
    orm[:, 1] = sat(orm[:, 1] + .09*suede - .24*ridge - .12*rubber)
    orm[:, 2] = 0
    relief = ((.45 - .35*rubber) * (pebble - .6) + .12*grain
              - .76*folds + .37*ridge + groove*welt + .47*thread - .25*scuff + binding_height)
    return base, orm, relief


def bellows(p, n, c, orm):
    # Preserve all five moulded rings and the metal clamp. Flatten the gloss
    # on rubber, rubbing through its thin dark skin on the exposed rolls.
    x, y, z = p.T
    around = np.arctan2(z, x) * 41
    nap = noise(around*.41, y*.6, 51)
    coarse = noise(around*.059, y*.085, 48)
    phase = sat(((16 - y)/60 - .24) / .76) * 5*np.pi
    crown = smooth(.67, 1, abs(np.sin(phase)))
    rub = crown * smooth(-.78, .45, coarse + .58*nap)
    dent = np.zeros(len(x), 'f')
    for start, length, r in ((-102, -25, 9), (-58, -11, 6), (-21, -27, 7),
                             (19, -34, 8), (43, -14, 12), (77, -23, 9), (104, -30, 8)):
        d = ((around-start)/r)**2 + ((y-length+.26*(around-start)+.18*nap)/2.85)**2
        dent += np.exp(-d*1.8) - .37*np.exp(-d*.62)
    # A sliver of scraped rubber sits to one side of a crease at the wrist.
    scratch = y + 13 - .26*(around-84) + .002*(around-84)**2 + .16*nap
    width = smooth(25, 6, abs(around-84))
    split = gaussian(scratch/.64) * width
    slip = gaussian((scratch+.9)/.54) * width
    dent = sat(1.9*dent + .84*split)
    tear = smooth(.48, .76, nap + .42*coarse) * rub
    dust = smooth(.53, .07, abs(np.sin(phase))) * .45
    color = mix(c, [28, 32, 34], .42)
    color = mix(color, [119, 105, 82], sat(rub*.68 + .28*tear + .56*slip))
    color = mix(color, [17, 14, 11], dent*.87)
    color *= (1 - .37*dent + .09*nap + .12*coarse - .45*dust)[:, None]
    orm[:, 1] = sat(.69 + .09*coarse + .07*nap - .13*rub + .15*dust)
    orm[:, 2] = 0
    return color, orm, .23*nap - 3.2*dent - .34*tear + .38*slip


def canvas(p, n, c, orm):
    x, y, z = p.T
    length = -y
    angle = np.arctan2(z, x)
    u = angle * 57
    # A double lock seam down the thumb side and a diagonal twill. The
    # warp threads turn under two wefts before showing at the surface.
    large = noise(.032 * u, .019 * length, 21)
    small = noise(.22 * u, .15 * length, 12)
    fuzz = noise(u, length, 71)
    warp = u + .55*large + .16*small
    weft = length - .12*u + .41*large
    diag = np.sin(2*np.pi * .74 * (warp - weft))
    fibre = mix(np.sin(6.283 * warp * 1.13), np.sin(6.283 * weft * 1.56), smooth(-.12, .12, diag))
    d = 57 * np.sin(angle - 2.58) + .5 * large
    # The return seam runs down the opposite side of the same sleeve.
    seam = np.ones_like(angle)
    t, hole, hem = stitch(abs(d) - 2.2, length, 4.6)
    t, hole = t * seam, hole * seam
    fold = smooth(.1, .68, abs(n[:, 1]))
    edge = smooth(.3, 2.3, np.hypot(x, z) - np.interp(length, [60, 80, 120, 195, 280], [47, 50, 53.5, 60, 62]).astype('f'))
    patch = smooth(17, 52, c[:, 0] - c[:, 2])
    thread = np.maximum(t, smooth(125, 158, c[:, 1]))
    stain = noise(u * .041, length * .049, 23) + .48*large + .19*small + .067*fuzz
    # A wick of hydraulic oil creeps along the grain from the collar. The
    # protruding folds on the elbow rub on the ground and hold pale dust.
    wick = noise(u*.16, length*.024, 63)
    cuff = smooth(210, 68, length)
    tide = smooth(-6, 5, 144 + 39*stain + 12*wick - length)
    oil = sat(.65*tide + .34*cuff + .33*smooth(.2, .68, stain) * cuff)
    tide_edge = gaussian((144 + 39*stain + 12*wick - length)/2.3)
    elbow = smooth(130, 245, length)
    dust = sat(.45*elbow + .72*edge - .26*fold + .23*small + .18*large) * patch
    # Dirt held in the troughs makes the folds readable across the room.
    dust *= .27
    # Smears of graphite on the outside of the elbow. Narrow offshoots
    # run down the warp from a dark tide of oil at the cuff.
    fold_ao = smooth(.91, .56, orm[:, 0])
    gully = sat(.71*fold_ao + .36*fold)
    gather = (1 - .31*elbow) * smooth(225, 90, length)
    trail = 0.0
    for start, along, size, width, skew in [(67, 275, 32, 10, .28), (119, 180, 19, 12, -.36),
                                            (22, 193, 27, 9, .47), (174, 308, 34, 16, -.12)]:
        dist = length - along
        rr = np.hypot((u-start + skew*dist)/width, dist/size)
        trail = np.maximum(trail, smooth(1.38, .49, rr+.32*large+.25*small+.08*fuzz))
    greasy = sat(.46*trail + .55*smooth(.20,.75, stain)*gather + .22*gully)
    oil = sat(oil + .42*greasy)
    orm[:, 0] *= 1 - .21*gully
    shade = 1 + .054*large + .045*small + .047*fuzz + .091*fibre + .065*diag - .095*fold
    col = mix(c, [139, 96, 34], patch * .54)
    col = mix(col, [191, 160, 109], sat(dust * (.35 + .35*elbow)))
    col = mix(col, [27, 23, 15], sat(.69*oil + .19*tide_edge + .24*hole + .46*greasy + .16*gully))
    col *= (1 - .34*gaussian(d/2.1) - .18*fold)[:, None]
    col = mix(col, [202, 166, 105], .93 * thread)
    col *= (shade * (.895+.095*oil))[:, None]
    orm[:, 1] = sat(.74 - .31*oil + .065*small + .07*dust - .04*edge)
    orm[:, 2] = 0
    relief = (.18*fibre + .16*diag + .075*fuzz + .08*small) * (1-.46*oil) + .93*hem*seam
    return col, orm, relief


def scratches(u, v, seed):
    """Short scores with paired lips, occasionally two from the same tooth."""
    result = np.zeros(len(u), 'f')
    ridge = result.copy()
    for i, (slope, pitch, length) in enumerate(((.12, 9, 43), (-.46, 12, 32), (1.6, 20, 41), (.04, 4.5, 24))):
        a, b = (v - slope*u) / pitch, (u + slope*v) / length
        k = (np.floor(a).astype('i') * 73 + np.floor(b).astype('i') * 2511 + seed + i*4087) & 65535
        offset = b % 1 - .5
        d = (a % 1 - .5 - .27*FIELD[k]) * pitch + offset * FIELD[(k+31) & 65535] * 2
        strength = sat(FIELD[(k+1061) & 65535] * 1.45) * smooth(.47, .11, abs(offset))
        width = (.19 + FIELD[(k+47) & 65535]*.085) * (1.55 if i == 2 else 1.)
        groove = gaussian(d / width) + .58 * gaussian((d - .87) / width) * (FIELD[k] > .6)
        result = np.maximum(result, groove * strength)
        ridge = np.maximum(ridge, gaussian((d + width) / width) * strength)
    return result, ridge


def contact(name, p, edge, patch, tooth):
    """Return paint loss, pooled oil, a print in that oil and hot steel."""
    x, y, z = p.T
    side = abs(x)
    roll = np.zeros(len(p), 'f')
    oil, finger, blue, soot = (roll.copy() for _ in range(4))

    def bolts(centres):
        result = roll * 0
        for cy, cz, rad in centres:
            d = np.hypot(y - cy, z - cz)
            result = np.maximum(result, gaussian((d - rad)/1.25) + .62*gaussian(d/rad))
        return sat(result)

    def drop(a, b):
        # Oil hangs from a screw and gathers in one drop at the lower end.
        at = a - .057*b - .44*np.sin(.28*b) - .23*tooth
        trail = smooth(-2, 1, b)*smooth(23, 18, b)*gaussian(at/(1.02 + .43*patch))
        return np.maximum(trail, gaussian(np.hypot(at, b - 21)/2.32))

    def print_mark(a, b):
        q = np.hypot(a + .22*b + .14*tooth, b*.68)
        ridges = .54 + .46*np.cos(8.4*q + 1.3*patch)
        return smooth(12, 5, q) * (.57 + .43*ridges)

    if name == 'rivet':
        # Datum lines from w_rivet.model. The top and left arrises strike
        # the rack. The thumb sweeps the rear corner below the gauge.
        receiver = (y > -79) & (y < 98) & (z > 12) & (z < 102)
        corners = np.minimum(abs(y+77), np.minimum(abs(z-94), abs(z-100)))
        lower = np.minimum(abs(z-50), abs(z-29))
        roll = receiver * (smooth(17, 24, side) * smooth(6, 1, np.minimum(corners, lower))
                           + smooth(90, 94, z) * smooth(19, 24, side) * .86)
        roll += smooth(-47, -77, y) * smooth(25, 17, side) * smooth(94, 83, z) * smooth(72, 84, z)
        roll += smooth(-14, -27, x) * gaussian((y+57)/13)*gaussian((z-57)/12)
        roll += smooth(139, 161, y)*smooth(208, 178, y)*smooth(15, 22, np.hypot(x, z-85))
        sidewall = smooth(16, 24, side)
        oil = bolts([(-50, 35, 3),(-50, 45, 3),(76, 42, 3),(24, 30, 3),
                     (-66, 89, 3),(6, 89, 3),(90, 62, 3)]) * sidewall
        oil += drop(y + 49, 36-z) * sidewall
        radial = np.hypot(x, z-62)
        oil += gaussian((radial - 13.5)/2.1) * smooth(-72,-86,y)
        oil += ((y > 16) & (y < 74) & (z > 98) & (side < 12)) * smooth(103, 100, z)
        finger = np.maximum(print_mark(x+11, y+57) * smooth(84, 93, z),
                            print_mark(y+57,z-68) * smooth(-18,-25,x))
        blue, soot = smooth(277, 331, y + 6*patch), smooth(332, 364, y + 5*patch)
    elif name == 'breacher':
        rear = (y < -4) & (z >= 36) & (z < 90) & (side < 33)
        # The right hammer fouls first. A triangular scrape reaches up
        # from the opposite edge where the receiver catches the holster.
        brow = abs(z - 76 - .14*x - 1.5*patch)
        lower = abs(z - 52 - .10*x + 1.8*patch)
        stripe = np.minimum(lower, np.minimum(brow, abs(z-89)))
        # The two hammers keep the edges of their slots swept clean.
        slots = smooth(94, 80, z) * smooth(70, 81, z) * smooth(12, 3, abs(side-19))
        roll = rear * np.maximum(smooth(26+2.1*patch, 32, side), .56*smooth(4.7, .6, stripe))
        roll += rear * (slots*.76 + .9*gaussian((x-27)/6)*gaussian((z-69)/15))
        roll += rear * .76*gaussian((x+25-.78*(z-54))/5)*gaussian((z-55)/7)
        roll *= .79 + .21*noise(.088*x,.092*z,66)
        roll += smooth(32, 40, z) * smooth(87, 82, y) * smooth(-32, -18, y) * smooth(25, 32, side) * smooth(64, 84, z)
        roll += smooth(25, 30, side) * smooth(5, 1.2, abs(z-12)) * smooth(80, 68, y)
        oil = bolts([(-26,34,3.5),(-18,56,3.5),(50,22,3.5),(48,55,3.5),(76,16,9)]) * smooth(26,34,side)
        oil += smooth(-22,-36,y) * (drop(x+19,77-z) + .62*drop(x-19,78-z)) * rear
        oil += .65*slots * rear + drop(y-50, 51-z) * smooth(-26,-32,x)
        finger = print_mark(x-6,z-57) * smooth(-17, -46, y)
        blue, soot = smooth(336, 396, y + 9*patch), smooth(394, 431, y + 9*patch)
    elif name == 'spanner':
        # Wear starts at the rails, crossing the red enamel onto the
        # surviving primer. A few large knocks interrupt the straight edge.
        shaft = smooth(48, 82, y) * smooth(258, 239, y)
        raw = np.maximum(smooth(10, 15, abs(z)), .72*smooth(6.3, 8.6, side))
        for length, across, width in ((93,-10,6),(123,13,8),(167,-14,9),(207,12,12),(227,-12,5)):
            raw += .95*gaussian((y-length)/width)*gaussian((z-across)/5)
        # Break up the long rails. Where paint remains, the red is still
        # saturated. Pick out scabs of primer beside a handful of deep chips.
        raw *= smooth(-.43, .57, noise(.074*y, .14*z, 38) + .49*patch)
        raw += .98*gaussian((y-201)/12)*gaussian((z-8)/7)
        raw += .94*gaussian((y-106)/8)*gaussian((z+9)/5)
        raw += 1.3*gaussian((y-158)/3.6)*gaussian((z+10)/4)
        roll = raw*shaft
        edge = edge * (1 - .51*shaft)
        oil = smooth(230, 268, y) * smooth(308, 277, y) * smooth(-8, -22, z)
    elif name == 'arc':
        # The vent flaps scrape the rounded shoulders of the transformer
        # housing. The hot ends of the prongs keep a violet oxide film.
        body = (y > -78) & (y < 88) & (z > 15)
        roll = smooth(24, 29, side) * smooth(87, 101, z) * body
        roll += smooth(-59, -76, y) * smooth(12, 27, side) * body
        roll += smooth(188, 194, y)*smooth(265, 259, y)*smooth(31, 40, side)*smooth(84, 98, z)
        oil = bolts([(-56, 34, 3.2), (-56, 80, 3.2), (72, 80, 3.2),
                     (62, 34, 3.2), (222, 46, 3.6), (222, 90, 3.6)]) * smooth(24, 31, side)
        oil += (gaussian((np.hypot(y-20,z-62)-10)/3) + drop(y-20,56-z)) * smooth(-26,-34,x)
        finger = print_mark(y+16, z-62)*smooth(-40,-47,x)
        oil += smooth(-67,-75,y) * gaussian((np.hypot(x,z-62)-20)/3)
        blue, soot = smooth(260, 350, y+9*patch), smooth(378, 425, y+5*tooth)
    elif name == 'grapple':
        # The cable rubs one path around the drum. Grease follows the axle.
        rim = np.hypot(y+142, z-92)
        roll = gaussian((rim-32)/2.7) * smooth(15, 21, side)
        roll += smooth(-110,-97,y)*smooth(-27,-42,y)*smooth(107,116,z)*smooth(14,21,side)
        roll += smooth(95, 158, y) * smooth(68, 80, z)
        oil = bolts([(-102,77,2.8),(-42,77,2.8),(-42,102,2.8),(-90,102,2.8),(-142,92,7)])
        oil *= smooth(17, 23, side)
        oil += smooth(24,30,side)*drop(y+142,88-z)
        oil += gaussian((np.hypot(x,z-88)-15)/2) * smooth(-15,-28,y) * smooth(-47,-33,y)
        finger = print_mark(y+85, x-4)*smooth(110,116,z)
    elif name == 'flare':
        # The striker catches on its knurled ridges in the pocket.
        roll = smooth(103,109,y)*smooth(16.8,19.4,np.hypot(x,z))
        roll += gaussian((y-130)/1.8)*smooth(13,18,side)
        finger = print_mark(x+4,y-117)*smooth(9,17,z)
    elif name == 'injector':
        # Rubbed thumb pad and the steel guards around the dose window.
        roll = gaussian((y+86)/3.3)*smooth(12,16,np.hypot(x,z))
        roll += smooth(50, 67, y)*smooth(96, 85, y)*smooth(14,16.5,np.hypot(x,z))*.58
        finger = print_mark(x,z+1)*smooth(-81,-88,y)
    pressure = sat(edge * .91 + roll + .18 * patch + .11 * tooth)
    return pressure, sat(oil), finger, blue, soot


def gauge_space(points):
    from w_rivet import GAUGE
    axis = np.array(GAUGE, 'f')
    return (points - 1000 * axis[:3, 3]) @ axis[:3, :3]


def gauge_type(pos, triangles):
    """Use the original embossed unit mark, which is under the bezel's cap."""
    p = gauge_space(pos)
    letter = (abs(p[:, 2]-6.1) < .018) & (abs(p[:, 1]+8.5) < 5) & (abs(p[:, 0]) < 12)
    return p[triangles[letter[triangles].all(1)], :2]


def glass(p, col, new, relief, tooth, type_faces):
    # The original dial is at 5.8 mm. The visible end of the brass lathe
    # covers that disc at 6.2 mm and is coplanar with the tick marks.
    x, y, z = gauge_space(p).T
    radius = np.hypot(x, y)
    face = (np.minimum(abs(z-5.8), abs(z-6.2)) < .035) & (radius < 19.3)
    if not face.any():
        return col, new, relief
    x, y, radius, tooth = x[face], y[face], radius[face], tooth[face]
    border = smooth(15.6, 19.0, radius + .82*tooth)
    path = np.interp(y, [-15,-12,-10,-8,-6,-5,-2,1], [-13,-12,-10.9,-11.3,-9.1,-9.4,-7.2,-7.1])
    crack = gaussian((x-path)/.27) * smooth(1, -3, y)
    crack += .67*gaussian((x+11+.53*(y+9))/.23) * smooth(-10,-8,y) * smooth(-3,-6,y)
    reflection = smooth(3.2, 5.7, y+.47*x) * smooth(12, 10.7, y+.47*x)
    value = mix(col[face], [182, 166, 127], .73)
    value = mix(value, [60, 39, 20], sat(.84*border + .84*crack))
    value = mix(value, [210, 239, 247], .33*reflection)
    # Project the existing ticks and unit text out onto the cap. Their
    # positions match w_rivet.gauge, including the red end of the scale.
    for i in range(16):
        a = np.radians(130 - 260*i/15)
        u, v = x*np.cos(a)+y*np.sin(a), y*np.cos(a)-x*np.sin(a)
        major = i % 3 == 0
        alpha = smooth(.71 if major else .52, .21, abs(u))
        alpha *= smooth(12.25 if major else 14.0, 12.6 if major else 14.4, v)*smooth(17.8, 17.35, v)
        value = mix(value, [155, 31, 12] if i > 11 else [29, 23, 17], alpha)
    label = np.zeros(len(x), 'f')
    for a, b, c in type_faces:
        for dx, dy in ((-.12,-.12),(-.12,.12),(.12,-.12),(.12,.12)):
            u, v = x + dx, y + dy
            signs = [(u-o[0])*(h[1]-o[1]) - (v-o[1])*(h[0]-o[0]) for o,h in ((a,b),(b,c),(c,a))]
            label += .25*(np.all(np.array(signs)>=0,0) | np.all(np.array(signs)<=0,0))
    col[face] = mix(value, [16, 15, 12], sat(label))
    new[face, 1] = .60 + .15*border - .16*reflection
    new[face, 2] = .03
    relief[face] += .09*reflection - .39*crack
    return col, new, relief


def forged(name, p, n, c, orm, edge, valley, light, type_faces):
    x, y, z = p.T
    r, g, b = c.T
    ao, rough, metal = orm.T
    # Tool axes follow the stock. On the rear cap use the radius of the
    # turned piece instead of linear grinding marks.
    u, v = y + .53*x, z + .7*x
    grain = noise(.14*u, 2.7*v, 21)
    dust = noise(.84 * (u - .59*v), 1.1 * (v + .41*u), 22)
    broad = noise(.039*u, .044*v, 35)
    patch = noise(.22*u, .31*v, 19)
    tooth = noise(.68*u, .81*v, 28)
    if name in ('rivet', 'breacher', 'arc', 'grapple'):
        # Keep the same chip size on an oblique surface and a flat side.
        broad = volume(x*.052, y*.042, z*.068, 35)
        patch = volume(x*.23, y*.19, z*.31, 19)
        tooth = volume(x*.77, y*.68, z*.81, 28)
        dust = volume(x*1.13, y*1.38, z*1.19, 22)
        grain = noise(x*.36+z*.13, (y+.52*z)*1.14, 21)
    dry = smooth(.55, .92, ao)
    steel = smooth(.32, .84, metal)
    brass = steel * smooth(14, 52, r - b)
    teal = smooth(9, 33, g - r)
    red = smooth(17, 57, r - g)
    coat = sat(red + teal) * (1 - steel)
    if name == 'breacher':
        # Don't scrape the timber below the receiver as if it were enamel.
        coat *= smooth(-4, 18, z)
    if name == 'spanner':
        coat *= smooth(33, 75, y)
    # Keep glass, the white gauge face and the sight dot clear of grit.
    protect = np.maximum(smooth(112, 166, c.min(1)) * (1 - steel), smooth(.08, .45, light))
    if name == 'rivet':
        protect = np.maximum(protect, ((z > 103) & (y < -28)).astype('f'))
    if name in ('rivet', 'breacher'):
        protect = np.maximum(protect, smooth(280, 313, y) * smooth(85, 93, z))
    if name == 'arc':
        # Exclude the glass, electric tube, trigger cable and lettering.
        ceramic = smooth(45, 82, g) * smooth(5, 30, r-b) * (1-steel)
        housing = (z > 12) & ((y < 88) | ((y > 187) & (y < 260)))
        coat = sat(coat + ceramic) * housing
        protect = np.maximum(protect*(1-.81*ceramic*housing), smooth(.08,.45,light))
        protect = np.maximum(protect, ((z > 105) & (y < -24) & (x < -5)).astype('f'))
        protect = np.maximum(protect, ((x < -31) & (z < 56) & (z > 31) & (abs(y-16)<46))*.85)
    elif name == 'grapple':
        coat *= smooth(54, 66, z)
        protect = np.maximum(protect, ((z > 116) & (abs(x) < 12) & (abs(y+66)<18)).astype('f'))
    elif name == 'flare':
        coat *= smooth(99, 106, y)
        protect = np.maximum(protect, ((y > 43) & (y < 81)).astype('f'))
    elif name == 'injector':
        coat *= smooth(-75,-82,y)
        # No grime over the vial, dosing marks, embossed cross or needle.
        protect = np.maximum(protect, sat(((y > 51) & (y < 91) & (np.hypot(x,z)<12.6)).astype('f')
                          + (y > 107) + ((y > 40) & (y < 54) & (z > 17)) + ((x < -15) & (y > 56) & (y < 89))))
    pressure, oil_pool, finger, heat, powder = contact(name, p, edge, patch, tooth)
    scar, lip = scratches(u, v, 13)
    scars = scar * smooth(.05, .64, broad + .44 * patch) * (.18+.82*pressure)
    lip *= (.17 + .83*pressure)
    if name == 'breacher':
        # A large quiet red face between the swept hammer arcs.
        grain *= .2 + .8*steel
    # The primer survives around the chipped rim. Leave each large flat
    # alone except where it is rubbed by the player's palm or the rack.
    wear = pressure + .19*patch + .17*tooth + .14*dust + .15*broad
    if name in ('spanner', 'breacher'):
        # Break up adjacent chips in groups. The forged head remains intact.
        receiver = smooth(249, 218, y) if name == 'spanner' else 1.
        left_on = smooth(-.03, -.37, volume(.13*x, .077*y, .105*z, 64))*receiver
        wear -= .62 * left_on
        scars *= 1 - left_on
    polish = smooth(.22, .56, wear)
    bare = smooth(.55, .76, wear)
    rubbed = sat((.32 * polish + .74 * bare + .85 * scars) * (.29+.71*dry))
    raw = sat((bare + .78*scars) * coat)
    rim = sat(rubbed * steel + raw)
    black = smooth(105, 44, g) * steel
    clean = mix(c, [76, 85, 92], .40 * black)
    clean = mix(clean, [143, 148, 149], .29 * (steel - brass) * (1 - black))
    clean = mix(clean, [182, 126, 60], .40 * brass)
    clean = mix(clean, [20, 78, 77], .75 * teal * coat)
    if name != 'grapple':
        clean = mix(clean, [144, 22, 13] if name == 'spanner' else [106, 22, 15], .65 * red * coat)
    # Leave the grapple's ochre housing and red canister at their original hue.
    # An oxide border between surviving enamel and the bright steel.
    oxide = sat(polish - bare) * coat
    clean = mix(clean, [155, 79, 35], oxide * .88)
    clean = mix(clean, [197, 197, 184], rim * (1 - brass) * .94)
    clean = mix(clean, [225, 177, 101], rim * brass * .86)
    if name == 'rivet':
        radius = np.hypot(x, z - 62)
        back = smooth(-74, -85, y) * smooth(25, 19, radius)
        grain = mix(grain, np.sin(radius * 11.3 + .55 * tooth), back)
    if name == 'spanner':
        # The teeth and the polished flats at the mouth see the most use.
        bite = smooth(292, 323, y) * smooth(18, 9, abs(x)) * steel
        rim = np.maximum(rim, bite * .65)
        head = smooth(240, 269, y) * steel
        unpolished = head * (1 - .86 * bite) * (1 - .87 * rim)
        clean = mix(clean, [63, 72, 76], .84 * unpolished)
        clean = mix(clean, [211, 214, 208], bite * .92)
        grain = mix(grain, noise(.053*y, 1.95*(z+x*.20), 34), head)
        clean *= (1 + head * (.12*patch + .13*grain))[:, None]
    alloy = sat(steel + raw)
    stain = noise(.07*u, .055*v, 9) - .39*broad + .26*patch + .13*tooth
    oil = sat(smooth(.26, .52, stain) * .35 + valley*.54) * (1 - .78 * rim)
    oil = sat(oil + oil_pool + .48*finger)
    patina = smooth(.38, .85, -stain + .21*dust) * (1 - rim)
    pits = smooth(.56, .90, tooth - .31*dust) * patina * steel
    verdigris = patina * brass * smooth(.73, .28, ao - .45*valley)
    soot = sat((1 - dry) * .44 + .41 * valley + .12*oil)
    clean = mix(clean, [54, 86, 75], .74*verdigris)
    clean = mix(clean, [78, 42, 22], .60*pits)
    clean *= (1 + .055 * broad + .075*patch + .056*dust + .055*grain*alloy + .24*lip*alloy)[:, None]
    clean = mix(clean, [23, 19, 17], soot)
    clean = mix(clean, [38, 56, 81], heat * (.75-.3*rim))
    clean = mix(clean, [20, 19, 20], .86*powder)
    clean = mix(clean, [22, 16, 12], .86*oil_pool)
    clean *= (1 - .22 * finger)[:, None]
    # Keep the original stencil and size marks. Reinforce the dark bottom
    # and the raised lip only within the stamping area on the old tool.
    stamp = np.zeros(len(x), 'f')
    if name == 'breacher':
        stamp = ((x < -35) & (abs(y - 12) < 32) & (z > 26) & (z < 51)) * smooth(65, 27, r)
    elif name == 'rivet':
        stamp = ((x < -24) & (((abs(y + 26) < 29) & (abs(z-66) < 10)) |
                 ((abs(y-46) < 28) & (abs(z-37) < 5)))) * smooth(95, 163, r)
    elif name == 'spanner':
        stamp = (abs(x) > 15.3) * (abs(y - 280) < 20) * smooth(82, 46, r)
    clean = mix(clean, c, sat(.8 * stamp + protect))
    finish = (.48 + .08*broad + .095 * patch + .057*grain*steel - .22*oil
              + .16*patina + .23*pits - .22*rim - .09*steel + .14*valley)
    material = sat(steel + coat + .64*valley)
    roughness = mix(rough, np.clip(finish, .17, .90), material * .86)
    metallic = mix(metal, .94, sat(raw + .40 * steel)) * (1 - .56*sat(pits + verdigris + valley*.44))
    roughness = mix(roughness, .56 + .06*patch, coat*(1-raw)*.89)
    roughness = mix(roughness, .34 + .066*patch, rim * .8)
    roughness = mix(roughness, .22 + .04*tooth, sat(oil_pool + finger))
    roughness = mix(roughness, .76 + .06*patch, powder)
    if name in ('rivet', 'breacher', 'arc'):
        # A ground edge shows a broad reflection. An exposed planar facet
        # aimed at the room light must not flare across the sight picture.
        back = smooth(-5, -33, y) * smooth(25, 42, z)
        if name == 'rivet':
            back *= smooth(107, 99, z)
        roughness = mix(roughness, .61 + .05*patch, raw*(.36+.57*back))
        roughness = mix(roughness, .50 + .054*tooth, steel * .48 * back)
        roughness = np.maximum(roughness, (.45 + .05*patch - .088*finger - .09*oil_pool) * back)
        clean = mix(clean, [91, 99, 100], raw*back*.67)
        if name == 'breacher':
            # On the rear face the blue steel remains in the depressions.
            metallic *= 1 - .32*raw*back
            roughness = np.maximum(roughness, back * (.54 - .19*oil_pool - .12*finger))
    if name == 'grapple':
        roughness = np.maximum(roughness, .53 * smooth(72, 114, z) * coat)
    if name == 'spanner':
        roughness = mix(roughness, .49 + .06*patch + .03*grain, head * .80)
        roughness = mix(roughness, .46 + .04*patch, raw * .71)
        metallic *= (1 - .18 * bite)
    if name in ('spanner', 'breacher'):
        # Mute the rails and raised stamp under the lamp. Preserve the two
        # jaw flats above the neck of the spanner and the breacher's brass.
        worn = sat(raw + .59*rim*steel) * (1-brass)
        if name == 'spanner':
            worn = np.maximum(worn, steel*.74) * smooth(249, 224, y)
        clean = mix(clean, [84, 89, 88], worn*.67)
        roughness = mix(roughness, .61 + .045*patch, worn*.9)
        metallic *= 1 - .19*worn
    new = np.stack([ao * (1 - .16*valley), roughness, metallic*(1-.74*powder)], 1)
    relief = ((.092*grain*alloy + .08*tooth + .065*dust - .56*scars + .20*lip
               - .43*pits - .57*raw - .27*valley - .39*stamp) * material * (1 - protect))
    new = mix(new, orm, protect)
    relief += .23 * oil_pool * (1-protect)
    if name == 'rivet':
        return glass(p, clean, new, relief, tooth, type_faces)
    return clean, new, relief


def pad(mask, arrays, rounds=7):
    """Copy a texel apron into the empty UV margins for anisotropic samples."""
    filled = mask.copy()
    for _ in range(rounds):
        last = filled.copy()
        for axis in (0, 1):
            for shift in (-1, 1):
                y, x = np.nonzero(np.roll(last, shift, axis) & ~filled)
                y0, x0 = (y-shift, x) if axis == 0 else (y, x-shift)
                y0, x0 = y0 % len(mask), x0 % len(mask)
                for array in arrays:
                    array[y, x] = array[y0, x0]
                filled[y, x] = True


def bake(name):
    start = time.monotonic()
    maps, tr, pos, norm, uv = source(name)
    size = len(maps['color'])
    type_faces = gauge_type(pos, tr) if name == "rivet" else None
    surface = raster(tr, pos, norm, uv, size)
    active = surface[:, :, 8] > 0
    relief = np.zeros((size, size), 'f')
    y, x = np.nonzero(active)
    if name == 'arms':
        band = (y > size * .304) & (y < size * .46) & (x > size*.74)
        outside = (y < size * .736) & (x > size * .74) & ~band
        active[y[outside], x[outside]] = False
    else:
        outside = np.zeros(len(y), bool)
    col, orm, normal = [maps[key].copy() for key in ('color', 'orm', 'normal')]
    for mask, fn in ([((y < size * .736) & ~band, leather), (y >= size * .736, canvas), (band, bellows)] if name == 'arms'
                     else [(~outside, forged)]):
        chosen = np.flatnonzero(mask & ~outside)
        for batch in np.array_split(chosen, max(1, len(chosen)//260000)):
            rows = y[batch], x[batch]
            data = surface[rows]
            args = data[:, :3], data[:, 3:6], col[rows].astype('f'), orm[rows].astype('f')/255
            if name == 'arms':
                base, finish, h = fn(*args)
            else:
                glow = maps['emit'][rows].max(1) / 255 if 'emit' in maps else np.zeros(len(data), 'f')
                base, finish, h = fn(name, *args, data[:, 6], data[:, 7], glow, type_faces)
            col[rows] = np.clip(base, 0, 255)
            orm[rows] = sat(finish)*255
            relief[rows] = h * (1.48 if name == "arms" else 1.0)
    print(name, 'texels', active.sum(), 'height range', relief.min(), relief.max(), flush=True)
    pad(active, [relief], 1)
    dy, dx = np.gradient(relief)
    base = normal[active].astype('f')/127.5 - 1
    if name == 'arms':
        # Keep the old fold lines but flatten their broad rubbery highlights.
        # The smoother cotton twill and the seam relief are then added on top.
        base[np.nonzero(active)[0] >= size*.736, :2] *= .61
    # glTF is +Y up. The atlas is held with its first row at the top.
    base[:, 0] -= dx[active]
    base[:, 1] += dy[active]
    normal[active] = (unit(base) + 1) * 127.5
    pad(active, [col, orm, normal])
    for key, array in (('color', col), ('orm', orm), ('normal', normal)):
        save(OUT / f'{name}_{key}.jpg', array)
    print('WROTE', name, 'seconds', round(time.monotonic() - start, 2), flush=True)


if __name__ == '__main__':
    OUT.mkdir(exist_ok=True)
    for part in sys.argv[sys.argv.index('--') + 1:]:
        bake(part)
