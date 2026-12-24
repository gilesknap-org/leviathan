"""Rivet gun: pneumatic pistol-carbine. A twelve-rivet drum turns under an over-centre strap, an air bottle slung
under the barrel doubles as the fore-end, and a pressure gauge faces the user.  Origin: web of the grip."""
import math
import numpy as np
from mathutils import Matrix, Vector
from geo import rot
import anim
from anim import Clip, Hand, V, bump, ringing, wave, tr, pose, padd, pmix

ID = 'fp_rivet'
EMIT = 1.2
T = Matrix.Translation
LEFT = Matrix(((0, 0, -1), (-1, 0, 0), (0, 1, 0))).to_4x4()     # text on the left face

HOLD = T((.200, .335, -.192)) @ rot(4, -5, 14)
DR = V((0, .131, .0500))         # drum centre
BZ = .085                       # bore height
_g = V((-.020, -.040, .1165))
_z = (HOLD.inverted() @ V((0, 0, 0)) - _g).normalized() + V((0, 0, .35))     # the dial looks at the eye
_z.normalize()
_y = (V((0, 0, 1)) - _z * _z.z).normalized()
GAUGE = Matrix((_y.cross(_z), _y, _z)).transposed().to_4x4()
GAUGE.translation = _g
BONES = {
    'drum': ('weapon', T(DR)),
    'strap': ('weapon', T((.0485, .131, .0500))),
    'striker': ('weapon', T((0, -.072, .062))),
    'charger': ('weapon', T((.026, .045, .066))),
    'trigger': ('weapon', T((0, .036, .012))),
    'needle': ('weapon', GAUGE),
}
EMPTIES = {
    'muzzle': ('weapon', T((0, .366, BZ))),
    'eject': ('drum', T((-.045, .131, .070)) @ rot(0, 0, 90)),
}
META = {'magazine': 12, 'drum_step_deg': 30}


def drum(k, bone='drum', m=None):
    """Carousel of twelve rivets."""
    i0 = k.mark()
    y0, y1 = -.027, .027
    k.lathe([(.006, y0 - .004), (.0255, y0 - .004), (.0275, y0 - .001), (.0275, y1), (.022, y1 + .004), (.006, y1 + .004)],
            (0, 0, 0), (0, 1, 0), 'dark', bone, 24, cap=True)
    for y in (-.020, .016):
        k.lathe([(.020, -.0022), (.0450, -.0022), (.0458, -.0012), (.0458, .0012), (.0450, .0022), (.020, .0022)],
                (0, y, 0), (0, 1, 0), 'steel', bone, 28, cap=False)
    for i in range(12):
        a = math.radians(30 * i)
        c = V((math.cos(a) * .0365, 0, math.sin(a) * .0365))
        k.lathe([(.0072, y0 + .002), (.0072, y1 - .006), (.0050, y1 - .001), (.0050, y1 + .003), (0, y1 + .003)],
                c, (0, 1, 0), 'copper', bone, 9, cap=False)
        k.lathe([(.0076, y0 + .0024), (.0078, y0 + .001), (.0066, y0 - .0024), (.0036, y0 - .0046), (0, y0 - .0052)],
                c, (0, 1, 0), 'cleansteel', bone, 9, cap=False, sharp=70)
    k.cyl((0, y0 - .008, 0), (0, y0 - .003, 0), .0085, 'brass', bone, 14, .001)
    k.box((0, -.0085, .0470), (.007, .016, .004), 'dialred', bone, .001, 1)  # index mark, so the turn reads
    k.xform(k.since(i0), T(DR) if m is None else m)


def gauge(k):
    i0 = k.mark()
    k.lathe([(.012, -.012), (.0215, -.009), (.0225, -.006), (.0225, .0035), (.0238, .0045), (.0238, .0078), (.0222, .0095),
             (.0194, .0095), (.0188, .0062)], (0, 0, 0), (0, 0, 1), 'brass', 'weapon', 24)
    k.lathe([(.0192, .0058), (0, .0058)], (0, 0, 0), (0, 0, 1), 'dial', 'weapon', 20, cap=False)
    for i in range(16):
        a = 130 - 260 * i / 15
        r = rot(0, 0, a)
        mj = i % 3 == 0
        k.box(r @ V((0, .0158 if not mj else .0150, .0060)), (.0010 if mj else .0006, .0050 if mj else .0032, .0004),
              'dialred' if i > 11 else 'ink', 'weapon', 0, 1, r)
    k.text('BAR', .0058, T((0, -.0085, .0060)), 'ink', depth=.0001)
    k.box((0, .0050, .0074), (.0013, .0190, .0007), 'dialred', 'needle', 0)
    k.box((0, -.0052, .0074), (.0026, .0055, .0007), 'dialred', 'needle', 0)
    k.cyl((0, 0, .0060), (0, 0, .0088), .0026, 'brass', 'needle', 10, .0005)
    k.xform(k.since(i0), GAUGE)


def strap(k):
    """Hinged retaining strap over the top of the drum, seen closed."""
    n, a0, a1 = 14, 4, 172

    def ark(r):
        return [(r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), r * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
                for i in range(n + 1)]
    m = T((0, 0, DR.z)) @ Matrix(((0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))  # outline in x,z over y
    k.prism(ark(.0506) + ark(.0474)[::-1], .125, .143, 'steel', 'strap', .0008, 1, m=m)
    k.prism(ark(.0512)[2:-2] + ark(.0506)[2:-2][::-1], .1300, .1380, 'red', 'strap', 0, 1, m=m)
    k.cyl((.0500, .116, .056), (.0500, .163, .056), .0042, 'dark', 'strap', 12)
    k.box((-.0530, .134, .058), (.0050, .020, .018), 'brass', 'strap', .0014, 2, rot(0, 10))
    k.box((-.0570, .134, .0510), (.0060, .024, .0040), 'brass', 'strap', .0012, 2, rot(0, 24))


def model(k):
    # -- receiver
    body = [(-.078, .034), (-.064, .017), (.018, .017), (.026, .010), (.074, .010), (.098, .022), (.098, .092),
            (.086, .100), (.020, .100), (.008, .094), (-.060, .094), (-.078, .080)]
    r = k.prism(body, -.0245, .0245, 'teal', bevel=0)
    cut = k.box((0, .046, .110), (.026, .060, .026), 'dark', bevel=0)
    port = k.box((.0245, .045, .066), (.010, .062, .0115), 'dark', bevel=0)
    k.cut(r, cut, port)
    k.bevel(r, .0032, 2)
    k.box((.0205, .045, .066), (.002, .060, .0105), 'void', bevel=0)
    for s in (-1, 1):
        x = s * .0245
        pl = [(-.058, .030), (.012, .030), (.020, .024), (.066, .024), (.084, .034), (.084, .050), (-.058, .050)]
        k.prism(pl, x, x + s * .0032, 'dark', bevel=.0010, segs=2)
        for y, z in ((-.050, .0355), (-.050, .0450), (.076, .0420), (.024, .0300)):
            k.bolt((x + s * .0032, y, z), (s, 0, 0), .0030, 'steel', kind='cap')
        for i in range(4):  # louvres
            s > 0 or k.box((x + s * .0032, -.036 + i * .0105, .040), (.0040, .0050, .0120), 'dark', bevel=.0009, segs=1,
                  r=rot(0, 0, s * 24))
        k.box((x + s * .0006, -.018, .083), (.0024, .076, .0040), 'steel', bevel=.0007, segs=1)
        for y in (-.066, .006, .090):
            k.bolt((x, y, .0890 if y < .08 else .062), (s, 0, 0), .0032, 'steel')
    k.text('HD-7', .0165, T((-.02515, -.026, .0665)) @ LEFT, 'stencil')
    k.text('RIVET 12 BAR', .0062, T((-.02790, .046, .0375)) @ LEFT, 'stencil')
    # top rail with cooling slots, rear sight
    k.box((0, .046, .0975), (.022, .056, .006), 'dark', bevel=.0008, segs=1)
    for i in range(6):
        k.box((0, .024 + i * .0088, .1015), (.0215, .0052, .0050), 'steel', bevel=.0009, segs=1)
    k.box((.004, -.010, .0965), (.030, .018, .006), 'dark', bevel=.0012)
    for s in (-1, 1):
        k.prism([(-.017, .099), (-.004, .099), (-.008, .1115), (-.016, .1115)], .004 + s * .0085 - .0022,
                .004 + s * .0085 + .0022, 'dark', bevel=.0009, segs=1)
    # -- rear cap and striker
    k.lathe([(.0225, 0), (.0225, .010), (.0205, .013), (.0165, .013)], (0, -.076, .062), (0, -1, 0), 'steel', 'weapon', 22)
    for i in range(6):
        a = math.radians(60 * i + 30)
        k.bolt((math.cos(a) * .0190, -.0885, .062 + math.sin(a) * .0190), (0, -1, 0), .0023, 'dark', kind='cap')
    k.lathe([(.0125, -.03), (.0125, .012), (.0140, .014), (.0140, .019), (.0118, .022), (.0060, .022), (.0045, .019), (0, .019)],
            (0, -.082, .062), (0, -1, 0), 'cleansteel', 'striker', 22, cap=False)
    k.ring((0, -.0885, .062), (0, 1, 0), .0122, .0012, .0022, 'red', 'striker', 22)
    # -- gauge and its stem
    k.cyl((-.0145, -.042, .092), (-.0185, -.0405, .110), .0062, 'brass', seg=14)
    k.lathe([(.0095, 0), (.0095, .006), (.0080, .007)], (-.0145, -.042, .0935), (-.2, .05, 1), 'brass', seg=6)
    gauge(k)
    # -- drum cage
    for y, w, r in ((.0985, .004, .0235), (.1630, .008, .0480)):
        k.lathe([(r - .001, -w / 2), (r, -w / 2 + .001), (r, w / 2 - .001), (r - .001, w / 2)],
                (0, y, DR.z), (0, 1, 0), 'teal' if y < .12 else 'steel', seg=28)
    k.lathe([(.0125, 0), (.0125, .004), (.0085, .0055), (.0050, .0055), (.0050, .009), (0, .009)], (0, .1592, DR.z), (0, -1, 0), 'brass', seg=14, cap=False)
    k.lathe([(.0098, 0), (.0098, .0024), (.0080, .0024), (.0072, .0002), (0, .0002)], (0, .1592, DR.z + .0365), (0, -1, 0), 'cleansteel', seg=14, cap=False)
    k.box((0, .131, .0015), (.026, .070, .009), 'dark', bevel=.0015)
    strap(k)
    drum(k)
    # -- barrel
    k.lathe([(.0225, 0), (.0225, .010), (.0195, .014), (.0195, .060), (.0210, .062), (.0210, .068), (.0165, .070)],
            (0, .166, BZ), (0, 1, 0), 'teal', seg=22)
    for i in range(6):
        k.lathe([(.0135, 0), (.0205, .0006), (.0205, .0046), (.0135, .0054)], (0, .244 + i * .0108, BZ), (0, 1, 0),
                'steel', seg=20, cap=False)
    k.cyl((0, .230, BZ), (0, .322, BZ), .0140, 'dark', seg=20)
    k.lathe([(.0185, 0), (.0195, .001), (.0195, .016), (.0180, .018)], (0, .311, BZ), (0, 1, 0), 'brass', seg=6)
    k.pipe((0, .328, BZ), (0, .366, BZ), .0148, .0075, 'steel', seg=24, depth=.03, bevel=.0014)
    k.cyl((0, .336, BZ), (0, .3365, BZ), .0074, 'void', seg=16, bevel=0)
    for i in range(3):
        k.ring((0, .340 + i * .0075, BZ), (0, 1, 0), .0142, .0018, .0028, 'dark', seg=24)
    k.box((0, .319, BZ + .0205), (.0070, .012, .005), 'dark', bevel=.001)
    k.prism([(.313, .1040), (.325, .1040), (.322, .1185), (.318, .1185)], -.0014, .0014, 'dark', bevel=.0006, segs=1)
    k.cyl((0, .3176, .1160), (0, .3172, .1160), .0016, 'dialred', seg=8, bevel=0)
    # -- air bottle and fore-end
    bz = .037
    k.lathe([(.0060, -.004), (.0100, .000), (.0175, .004), (.0215, .012), (.0225, .020), (.0225, .150), (.0215, .158),
             (.0170, .166), (.0090, .171), (.0085, .178), (.0110, .179), (.0110, .187), (.0070, .188)],
            (0, .166, bz), (0, 1, 0), 'red', seg=22)
    k.ring((0, .184, bz), (0, 1, 0), .0222, .0022, .008, 'steel', seg=22)
    k.lathe([(.0222, 0), (.0252, .001), (.0252, .009), (.0240, .010), (.0240, .086), (.0252, .087), (.0252, .095), (.0222, .096)],
            (0, .200, bz), (0, 1, 0), 'ribrub', seg=22, cap=False)
    k.box((0, .309, .061), (.018, .016, .034), 'dark', bevel=.002)
    k.ring((0, .309, bz), (0, 1, 0), .0222, .0030, .014, 'dark', seg=22)
    for s in (-1, 1):
        k.bolt((s * .009, .309, .0635), (s, 0, 0), .0032, 'steel', kind='cap')
    k.cyl((0, .345, bz), (0, .345, bz - .018), .0042, 'brass', seg=12)
    k.lathe([(.0085, 0), (.0100, .001), (.0100, .005), (.0085, .006)], (0, .345, bz - .018), (0, 0, -1), 'red', seg=10)
    # -- hoses
    k.hose([(-.0250, -.012, .0755), (-.040, .006, .083), (-.0500, .070, .1080), (-.0480, .135, .1200), (-.0400, .195, .1140),
            (-.0265, .222, .0960), (-.0180, .230, .0900)], .0050, seg=8, n=4)
    k.box((-.0255, -.012, .0755), (.007, .015, .015), 'brass', bevel=.0015)
    k.hose([(.0200, .345, bz + .004), (.034, .318, .044), (.040, .270, .052), (.036, .205, .056), (.0262, .172, .050)],
           .0042, seg=8, n=4)
    k.cyl((.006, .345, bz + .003), (.021, .345, bz + .004), .0055, 'brass', seg=10)
    # -- charging handle, right side
    k.box((.0270, .045, .066), (.008, .014, .008), 'steel', 'charger', .001, 1)
    k.lathe([(.0045, 0), (.0045, .010), (.0075, .012), (.0085, .015), (.0085, .022), (.0070, .025)], (.030, .045, .066),
            (1, 0, 0), 'cleansteel', 'charger', 16)
    # -- grip, guard, trigger
    k.prism([(-.026, .022), (.020, .022), (.017, .004), (.010, -.014), (.0055, -.034), (-.002, -.070), (-.007, -.092),
             (-.016, -.099), (-.044, -.092), (-.046, -.084), (-.036, -.050), (-.031, -.024), (-.034, -.006), (-.042, .008)],
            -.0160, .0160, 'dark', bevel=.0065, segs=3)
    for s in (-1, 1):
        k.prism([(-.024, -.012), (.004, -.012), (-.001, -.036), (-.0085, -.072), (-.0125, -.086), (-.035, -.080), (-.029, -.052),
                 (-.0245, -.028)], s * .0145, s * .0188, 'griprub', bevel=.0020, segs=2)
        k.bolt((s * .0186, -.020, -.048), (s, 0, 0), .0032, 'steel', kind='slot')
    k.box((0, -.0265, -.0985), (.030, .032, .006), 'steel', bevel=.0018, r=rot(-14))
    k.tube([(0, .018, .012), (0, .0195, -.006), (0, .026, -.021), (0, .042, -.0265), (0, .060, -.021), (0, .068, -.004), (0, .069, .012)],
           .0042, 'dark', seg=8, n=3)
    k.prism([(.030, .016), (.040, .016), (.0405, .002), (.0445, -.012), (.0400, -.0135), (.0345, -.004), (.032, .006)],
            -.0042, .0042, 'steel', 'trigger', .0014, 2)
    k.torus((0, -.074, .024), (1, 0, 0), .0090, .0019, 'steel', seg=16, n=6)


# --- clips ---------------------------------------------------------------------------------------------------------
def V6(*a):
    return np.array(a, float)


O6 = (0,) * 6


def clips(k):
    solid = anim.bvh_of(k.parts, exclude=('strap', 'striker', 'charger', 'needle', 'trigger'))
    drum_only = anim.bvh_of([o for o in k.parts if o['bone'] == 'drum'])
    RH = anim.grip('r', (0, -.012, -.030), (0, .22, .975), (1, -.18, 0), .018, y=.080)
    r_hold = anim.close(RH, 'r', solid, digits=('middle', 'ring', 'pinky', 'thumb'),
                        start=pose((6, 10, 20, -8, 10), (30, 40, 20), (40, 60, 30), (40, 60, 30), (40, 60, 30)),
                        fixed={'index': (34, 52, 26, -2)})
    r_fire = padd(r_hold, index=(2, 14, 12))
    r_off = padd(r_hold, index=(-22, -30, -10))
    LH = anim.grip('l', (0, .250, .037), (0, -1, 0), (-.70, 0, -.71), .0245, y=.078, skew=-16)
    l_hold = anim.close(LH, 'l', solid, digits=anim.DIG, start=pose((0, 10, 16, 8, -8), (30, 40, 20)))
    # left hand round the drum: palm on its left side, thumb up
    DH = anim.grip('l', DR + V((0, .002, 0)), (0, -.30, 1), (-1, -.1, .12), .0455, y=.092, skew=6)
    l_drum = anim.close(DH, 'l', drum_only, digits=anim.DIG, start=pose((-4, 6, 10, 10, 0), (20, 30, 16)))
    # thumb at the strap latch
    SH = anim.grip('l', (-.056, .134, .060), (0, -.55, .8), (-.55, -.35, .75), .006, y=.150, skew=8, depth=.022)
    l_latch = pose((26, 22, 20, -6, 0), (26, 34, 20), (30, 36, 20), (36, 40, 24), (40, 44, 26))

    def idle(t, P=4.):
        s = wave(t, P)
        return (.0010 * wave(t, P, 1, .22), .0012 * wave(t, P, 2, .1), .0026 * s,
                .35 * wave(t, P, 1, .15), .30 * wave(t, P, 1, .4), .22 * wave(t, P, 1, .55))
    idle_ = Clip('idle', 4., idle, {'needle': lambda t: (0, 0, 0, 0, 0, 1.6 * wave(t, 4, 3) + 1.0 * wave(t, 4, 7))},
                 right=Hand('r', [(0, 'w', RH, r_hold), (2, 'w', RH, padd(r_hold, index=(-3, -4, 0), pinky=(-3, -2, 0))),
                                  (4, 'w', RH, r_hold)]),
                 left=Hand('l', [(0, 'w', LH, l_hold), (1.7, 'w', LH, padd(l_hold, index=(-5, -4, 0), middle=(-3, -2, 0))),
                                 (2.3, 'w', LH, l_hold), (4, 'w', LH, l_hold)]), loop=True)
    grab = [(0, 'w', RH, r_hold)]
    lhold = [(0, 'w', LH, l_hold)]

    def fire_w(t):
        a, r = bump(t, 0, .034), ringing(t, .10, 5.5, 15)
        return (.002 * a, -.040 * a + .005 * r, .010 * a - .003 * r, 6.2 * a - 1.6 * r, -2.6 * a + .8 * r, 1.2 * a)
    fire = Clip('fire', .40, fire_w, {
        'striker': lambda t: (0, -.026 * bump(t, 0, .034), 0, 0, 0, 0),
        'drum': [(0, O6), (.05, O6), (.13, (0, 0, 0, 0, 33, 0)), (.17, (0, 0, 0, 0, 29, 0)), (.21, (0, 0, 0, 0, 30, 0)),
                 (.4, (0, 0, 0, 0, 30, 0))],
        'needle': lambda t: (0, 0, 0, 0, 0, 70 * bump(t, 0, .05) + 9 * ringing(t, .15, 9, 9)),
        'trigger': [(0, (0, 0, 0, 18, 0, 0)), (.09, (0, 0, 0, 18, 0, 0)), (.2, O6)],
    }, right=Hand('r', [(0, 'w', RH, r_fire), (.10, 'w', RH, r_fire), (.22, 'w', RH, r_hold)]),
        left=Hand('l', lhold), marks={'recoil_peak': .034, 'recoil_end': .30})

    empty = Clip('fire_empty', .36, lambda t: (0, -.004 * bump(t, .02, .03), -.0015 * bump(t, .02, .03), -.9 * bump(t, .02, .035), 0, 0), {
        'striker': lambda t: (0, .004 * bump(t, .02, .03), 0, 0, 0, 0),
        'needle': lambda t: (0, 0, 0, 0, 0, 5 * ringing(t, .03, 11, 10)),
        'trigger': [(0, O6), (.04, (0, 0, 0, 20, 0, 0)), (.14, (0, 0, 0, 20, 0, 0)), (.24, O6)],
    }, right=Hand('r', [(0, 'w', RH, r_hold), (.04, 'w', RH, r_fire, 'out'), (.15, 'w', RH, r_fire), (.28, 'w', RH, r_hold)]),
        left=Hand('l', lhold), marks={'click': .04})

    # reload, 1.95 s: tip up, throw the latch, drum out and away, new drum in, slap the strap shut, rack
    def rel_w(t):
        a = anim.curve([(0, O6), (.20, (-.030, -.030, .034, 15, 24, 10)), (.46, (-.034, -.036, .040, 17, 28, 12)),
                        (.80, (-.022, -.026, .030, 12, 22, 8)), (1.10, (-.034, -.034, .042, 17, 26, 11)),
                        (1.34, (-.030, -.030, .036, 14, 16, 8)), (1.50, (-.008, -.012, .010, 6, -5, 2)),
                        (1.66, (.002, -.008, -.004, -2, -4, 0)), (1.95, O6)], t)
        a = a + bump(t, .22, .035) * V6(0, 0, -.004, -1.5, -3, 0)       # latch thrown
        a = a + bump(t, .44, .05) * V6(-.006, 0, .004, 0, 3, 0)         # drum pulled
        a = a + bump(t, 1.12, .035) * V6(.010, .004, -.008, -3, -7, -2)  # drum driven home
        a = a + bump(t, 1.36, .035) * V6(.006, 0, -.012, -5, -5, 0)     # strap slap
        return a + bump(t, 1.60, .04) * V6(0, -.012, 0, 2, 0, 0)
    IN = Matrix()
    dk = [(.40, IN), (.52, T((-.060, 0, .010))), (.72, T((-.17, -.16, -.40)) @ rot(20, -50, 10)),
          (.80, T((-.17, -.16, -.40)) @ rot(20, -50, 10)), (1.02, T((-.076, 0, .018)) @ rot(6, -16, 4)), (1.13, IN)]
    ez = ['', 'io', 'io', 'io', 'io', 'in']

    def drum_track(t):
        m = IN
        for i in range(len(dk) - 1):
            if dk[i][0] <= t < dk[i + 1][0]:
                f = anim.ease((t - dk[i][0]) / (dk[i + 1][0] - dk[i][0]), ez[i + 1])
                m = anim.mlerp(dk[i][1], dk[i + 1][1], f)
        return (*m.translation, *[math.degrees(a) for a in m.to_euler('YXZ')])
    SL = anim.grip('l', (-.022, .134, .100), (0, -1, .1), (-.72, -.1, .70), .004, y=.085)
    slap = pmix(anim.FLAT, anim.RELAX, .35)
    keys = [(0, 'w', LH, l_hold), (.03, 'w', LH, l_hold), (.20, 'w', SH, l_latch, 'io', (-.03, -.01, .02)),
            (.27, 'w', SH @ tr((.004, 0, .018), (14, 0, 0)), padd(l_latch, thumb=(-20, -10, 0), index=(-8, 0, 0)), 'out'),
            (.38, 'drum', DH, l_drum, 'io', (-.03, 0, 0)), (1.13, 'drum', DH, l_drum),
            (1.18, 'drum', DH @ tr((0, 0, .012)), padd(l_drum, index=(-14, -10, 0), middle=(-14, -10, 0), thumb=(-10, -8, 0))),
            (1.30, 'w', SL @ tr((-.01, 0, .034)), slap, 'io', (-.02, 0, .03)), (1.37, 'w', SL, slap, 'in'),
            (1.42, 'w', SL @ tr((0, 0, .008)), slap, 'out'),
            (1.62, 'w', LH, l_hold, 'io', (-.035, 0, -.01)), (1.95, 'w', LH, l_hold)]
    reload_ = Clip('reload', 1.95, rel_w, {
        'drum': drum_track,
        'strap': [(0, O6), (.22, O6), (.31, (0, 0, 0, 0, 118, 0)), (.38, (0, 0, 0, 0, 104, 0)), (.46, (0, 0, 0, 0, 108, 0)),
                  (1.26, (0, 0, 0, 0, 108, 0)), (1.375, O6), (1.95, O6)],
        'charger': [(0, O6), (1.52, O6), (1.60, (0, -.024, 0, 0, 0, 0)), (1.63, (0, -.024, 0, 0, 0, 0)), (1.68, O6)],
        'striker': [(0, O6), (1.54, O6), (1.61, (0, -.018, 0, 0, 0, 0)), (1.63, (0, -.018, 0, 0, 0, 0)), (1.67, O6)],
        'needle': lambda t: (0, 0, 0, 0, 0, float(anim.curve([(0, 0), (.24, 0), (.36, 118), (1.36, 118), (1.62, 20), (1.70, -8), (1.95, 0)], t)[0])
                             + 4 * ringing(t, 1.62, 9, 8)),
    }, right=Hand('r', [(0, 'w', RH, r_hold), (.2, 'w', RH, r_off), (1.6, 'w', RH, r_off), (1.9, 'w', RH, r_hold)]),
        left=Hand('l', keys), marks={'latch': .23, 'drum_out': .46, 'insert': 1.13, 'close': 1.37, 'ready': 1.68})

    down = (.02, -.10, -.34, -42, 12, -14)
    loose = padd(l_hold, index=(-20, -20, 0), middle=(-20, -20, 0), ring=(-20, -20, 0), pinky=(-20, -20, 0))
    off = LH @ tr((-.02, -.04, .03), (0, 0, 12))
    draw = Clip('draw', .55, [(0, down), (.27, (.004, .010, .006, 5, -4, 2)), (.40, (0, -.002, -.003, -1, 1, 0)), (.55, O6)],
                {'needle': lambda t: (0, 0, 0, 0, 0, 14 * ringing(t, .2, 7, 6))}, right=Hand('r', grab),
                left=Hand('l', [(0, 'w', off, loose), (.12, 'w', off, loose), (.34, 'w', LH, l_hold)]), marks={'ready': .40})
    holster = Clip('holster', .38, [(0, O6), (.07, (0, .004, .008, 2, 0, 0)), (.38, down)], right=Hand('r', grab),
                   left=Hand('l', lhold))

    def sprint(t, P=2 / 3):
        s, c = wave(t, P, 1), wave(t, P, 2, .1)
        return (-.055 + .016 * s, -.055 + .006 * c, -.030 + .011 * c, -13 + 2.4 * c, 16 + 3.5 * s, 34 + 3.0 * s)
    spr = Clip('sprint', 2 / 3, sprint, {'needle': lambda t: (0, 0, 0, 0, 0, 5 * wave(t, 2 / 3, 2))},
               right=Hand('r', grab), left=Hand('l', lhold), loop=True)

    turn = T(DR) @ rot(0, 32, 0) @ T(-DR)
    insp = Clip('inspect', 3.4, [(0, O6), (.45, (-.055, -.010, .050, 14, 46, 16)), (1.05, (-.062, -.012, .054, 16, 52, 20)),
                                 (1.35, (-.060, -.012, .054, 15, 49, 18)), (1.90, (-.050, .020, .058, 8, -38, -16)),
                                 (2.55, (-.048, .022, .060, 7, -44, -20)), (3.05, (.002, 0, -.002, -1, 2, 1)), (3.4, O6)], {
        'needle': lambda t: (0, 0, 0, 0, 0, 3 * wave(t, 3.4, 4)),
        'drum': [(0, O6), (.75, O6), (1.0, (0, 0, 0, 0, 62, 0)), (1.08, (0, 0, 0, 0, 60, 0)), (3.4, (0, 0, 0, 0, 60, 0))]},
        right=Hand('r', grab),
        left=Hand('l', [(0, 'w', LH, l_hold), (.45, 'w', LH, l_hold), (.75, 'w', DH @ tr((0, 0, .004)), l_drum, 'io', (-.02, 0, 0)),
                        (1.02, 'w', turn @ DH @ tr((0, 0, .004)), l_drum), (1.4, 'w', LH, l_hold, 'io', (-.02, 0, 0)), (3.4, 'w', LH, l_hold)]),
        spring=(3.2, .62))
    melee = Clip('melee', .62, [(0, O6), (.11, (.030, -.075, .012, 8, -10, -12)), (.21, (-.110, .135, .040, 2, 38, 34)),
                                (.27, (-.118, .120, .036, 1, 36, 32)), (.45, (-.010, -.018, -.006, -3, 4, 2)), (.62, O6)],
                 {'needle': lambda t: (0, 0, 0, 0, 0, 16 * ringing(t, .21, 8, 7))},
                 right=Hand('r', grab), left=Hand('l', lhold), marks={'contact': .21})
    return [idle_, fire, empty, reload_, draw, holster, spr, insp, melee]
