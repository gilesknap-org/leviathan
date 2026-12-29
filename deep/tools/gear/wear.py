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


def gaussian(x):
    return np.exp(-x * x)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-7)


def jpeg(raw):
    read = """import sys, io
from PIL import Image
im = Image.open(io.BytesIO(sys.stdin.buffer.read())).convert("RGB")
sys.stdout.buffer.write(im.tobytes())"""
    a = np.frombuffer(subprocess.check_output(['/usr/bin/python3', '-c', read], input=raw), 'u1')
    size = int((a.size // 3) ** .5)
    return a.reshape(size, size, 3)


def save(path, pixels):
    write = """import sys
from PIL import Image
n = int(sys.argv[2])
im = Image.frombytes("RGB", (n, n), sys.stdin.buffer.read())
im.save(sys.argv[1], quality=95, subsampling=0, optimize=True)"""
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
    maps = {im['name'].split('_')[-1]: jpeg(buf(im['bufferView'])) for im in doc['images']
            if im['name'].startswith(prefix + '_')}
    m = 0 if name == 'arms' else 1
    prim = doc['meshes'][m]['primitives'][0]
    tr = attr(prim['indices']).astype('i').reshape(-1, 3)
    p, n, uv = [attr(prim['attributes'][key]) for key in ('POSITION', 'NORMAL', 'TEXCOORD_0')]
    if name == 'arms':
        # Hand.py packs the left hand onto exactly the same texels. Leave
        # the separate gauge, clamps and the five wrist folds untouched.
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
    exposed = sat(.6 * smooth(62, 95, y) + .65 * side + .3 * ridge + .34 * broad + .26 * wear)
    scuff = smooth(.65, 1.21, wear + .6 * grain + .4 * broad) * exposed
    base = mix(base, [173, 130, 84], (.20 + .15*palm)*exposed*suede + .47*scuff*(1-rubber))
    base = mix(base, [102, 99, 89], .42 * scuff * rubber)
    base *= (1 + .12*broad + .115*wear + .085*grain + .105*(pebble - .58)
             - .43*folds + .16*ridge - .40*hole)[:, None]
    base = mix(base, [202, 167, 109], sat(thread * .93))
    grime = smooth(.58, .05, orm[:, 0]) * .64 + .25 * smooth(-.4, -.78, broad + .38 * wear)
    base = mix(base, [25, 19, 16], sat(grime))
    orm[:, 0] *= 1 - .14 * folds - .22 * hole
    orm[:, 1] = sat(.63 + .13*rubber - .18*suede - .12*exposed + .09*wear + .13*thread + .12*folds)
    orm[:, 2] = 0
    relief = ((.45 - .35*rubber) * (pebble - .6) + .12*grain
              - .76*folds + .37*ridge + groove*welt + .47*thread - .25*scuff)
    return base, orm, relief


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
    warp = (u + .6 * large + .14 * small) * 1.11
    weft = (length - .12 * u + .4 * large) * 1.08
    diag = np.sin(2.0944 * (warp - weft))
    fibre = mix(np.sin(6.283 * warp), np.sin(6.283 * weft), smooth(-.12, .12, diag))
    d = 57 * np.sin(angle - 2.58) + .5 * large
    seam = smooth(0, .85, np.cos(angle - 2.58))
    t, hole, hem = stitch(abs(d) - 2.2, length, 4.6)
    t, hole = t * seam, hole * seam
    fold = smooth(.1, .68, abs(n[:, 1]))
    edge = smooth(.3, 2.3, np.hypot(x, z) - np.interp(length, [60, 80, 120, 195, 280], [47, 50, 53.5, 60, 62]).astype('f'))
    patch = smooth(17, 52, c[:, 0] - c[:, 2])
    thread = np.maximum(t, smooth(125, 158, c[:, 1]))
    stain = noise(u * .041, length * .049, 23) + .48*large + .19*small + .067*fuzz
    oil = smooth(.25, .46, stain) * smooth(295, 120, length)
    wet_ring = gaussian((stain - .31)/.05)
    shade = 1 + .15*large + .1*small + .036*fuzz + .054*fibre + .034*diag - .15*fold
    col = mix(c, [153, 107, 48], patch * .43)
    col = mix(col, [190, 151, 97], sat(edge * (.4 + .34*small) * patch))
    col = mix(col, [45, 34, 24], sat(.57*oil + .09*wet_ring + .23*hole))
    col = mix(col, [185, 154, 105], .88 * thread)
    col *= shade[:, None]
    orm[:, 1] = sat(.76 - .31 * oil + .09 * small - .07*edge)
    orm[:, 2] = 0
    relief = .185*fibre + .18*diag + .1*fuzz + .29*small + .75*hem*seam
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


def forged(name, p, n, c, orm, edge, valley, light):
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
    scar, lip = scratches(u, v, 13)
    scars = scar * smooth(-.55, .45, broad + .44 * patch)
    polish = smooth(.30, .77, edge + .34*patch + .21*tooth + .13*dust)
    bare = smooth(.51, .72, edge + .36 * patch + .31 * tooth + .21*dust + .19*broad)
    rubbed = sat((.54 * polish + .62 * bare + .91 * scars) * dry)
    raw = sat((.88*bare + .78*scars) * dry * coat)
    rim = sat(rubbed * steel + raw)
    black = smooth(105, 44, g) * steel
    clean = mix(c, [76, 85, 92], .40 * black)
    clean = mix(clean, [143, 148, 149], .29 * (steel - brass) * (1 - black))
    clean = mix(clean, [182, 126, 60], .40 * brass)
    clean = mix(clean, [34, 94, 92], .55 * teal * coat)
    clean = mix(clean, [137, 43, 23] if name == 'spanner' else [113, 38, 26], .45 * red * coat)
    # An oxide border between surviving enamel and the bright steel.
    oxide = sat(polish - bare) * coat
    clean = mix(clean, [103, 51, 24], oxide * .72)
    clean = mix(clean, [197, 197, 184], rim * (1 - brass) * .88)
    clean = mix(clean, [225, 177, 101], rim * brass * .86)
    if name == 'rivet':
        radius = np.hypot(x, z - 62)
        back = smooth(-74, -85, y) * smooth(25, 19, radius)
        grain = mix(grain, np.sin(radius * 11.3 + .55 * tooth), back)
    if name == 'spanner':
        # The teeth and the polished flats at the mouth see the most use.
        bite = smooth(292, 323, y) * smooth(18, 9, abs(x)) * steel
        rim = np.maximum(rim, bite * .65)
        clean = mix(clean, [195, 199, 193], bite * .57)
    alloy = sat(steel + raw)
    stain = noise(.07*u, .055*v, 9) - .39*broad + .26*patch + .13*tooth
    oil = sat(smooth(.19, .37, stain) * .68 + valley*.48) * (1 - .78 * rim)
    patina = smooth(.38, .85, -stain + .21*dust) * (1 - rim)
    pits = smooth(.56, .90, tooth - .31*dust) * patina * steel
    verdigris = patina * brass * smooth(.73, .28, ao - .45*valley)
    soot = sat((1 - dry) * .44 + .41 * valley + .12*oil)
    clean = mix(clean, [54, 86, 75], .74*verdigris)
    clean = mix(clean, [78, 42, 22], .60*pits)
    clean *= (1 + .055 * broad + .075*patch + .056*dust + .055*grain*alloy + .24*lip*alloy)[:, None]
    clean = mix(clean, [23, 19, 17], soot)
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
    new = np.stack([ao * (1 - .16*valley), roughness, metallic], 1)
    relief = ((.092*grain*alloy + .08*tooth + .065*dust - .56*scars + .20*lip
               - .43*pits - .57*raw - .27*valley - .39*stamp) * material * (1 - protect))
    return clean, mix(new, orm, protect), relief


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
    surface = raster(tr, pos, norm, uv, size)
    active = surface[:, :, 8] > 0
    relief = np.zeros((size, size), 'f')
    y, x = np.nonzero(active)
    if name == 'arms':
        outside = (y < size * .736) & (x > size * .74)
        active[y[outside], x[outside]] = False
    else:
        outside = np.zeros(len(y), bool)
    col, orm, normal = [maps[key].copy() for key in ('color', 'orm', 'normal')]
    for mask, fn in ([(y < size * .736, leather), (y >= size * .736, canvas)] if name == 'arms'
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
                base, finish, h = fn(name, *args, data[:, 6], data[:, 7], glow)
            col[rows] = np.clip(base, 0, 255)
            orm[rows] = sat(finish)*255
            relief[rows] = h
    print(name, 'texels', active.sum(), 'height range', relief.min(), relief.max(), flush=True)
    pad(active, [relief], 1)
    dy, dx = np.gradient(relief)
    base = normal[active].astype('f')/127.5 - 1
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
