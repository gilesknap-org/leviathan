"""Breacher: two-barrel break-open mining shotgun knocked up from steam pipe, brass unions and an old pump handle.
Origin: web of the grip."""
import math
import numpy as np
from mathutils import Matrix, Vector
from geo import rot
import anim
from anim import Clip, Hand, V, bump, ringing, wave, tr, pose, padd, pmix

ID = 'fp_breacher'
T = Matrix.Translation
LEFT = Matrix(((0, 0, -1), (-1, 0, 0), (0, 1, 0))).to_4x4()
HOLD = T((.168, .398, -.222)) @ rot(2.5, -4, 4)
BX, BZ, BY = .0178, .064, .086      # bore offset, height, breech face
HINGE = T((0, .076, .016))
BONES = {
    'barrels': ('weapon', HINGE),
    'shell_l': ('barrels', T((-BX, BY, BZ))),
    'shell_r': ('barrels', T((BX, BY, BZ))),
    'hammer_l': ('weapon', T((-.0190, -.012, .070))),
    'hammer_r': ('weapon', T((.0190, -.012, .070))),
    'lever': ('weapon', T((0, .012, .0915))),
    'trigger': ('weapon', T((0, .030, .010))),
}
EMPTIES = {
    'muzzle': ('barrels', T((0, .436, BZ))),
    'eject': ('barrels', T((0, BY - .01, BZ)) @ rot(0, 0, 180)),
}
META = {'magazine': 2}


def shell(k, bone, x):
    """Red paper case with a brass head. Rim sits on the breech face."""
    c, d = (x, BY, BZ), (0, 1, 0)
    k.lathe([(.0045, .0006), (.0120, .0), (.0126, .0008), (.0126, .0022), (.0114, .0026), (.0114, .0170), (.0110, .0176)], c, d, 'brass', bone, 16)
    k.lathe([(.0034, -.0003), (0, -.0003)], c, d, 'copper', bone, 10, cap=False)
    k.lathe([(.0110, .0172), (.0111, .0560), (.0100, .0590), (.0072, .0590), (.0060, .0560), (0, .0560)], c, d, 'redrub', bone, 16, cap=False)
    k.ring((x, BY + .030, BZ), d, .0110, .0003, .0050, 'cream', bone, 16, bevel=0)


def model(k):
    # -- frame
    body = [(-.050, .036), (-.034, .012), (.060, .004), (.074, .003), (.0855, .010), (.0855, .080), (.070, .0895), (-.004, .0895), (-.030, .076), (-.050, .052)]
    f = k.prism(body, -.0320, .0320, 'redmine', bevel=0)
    top = k.box((0, .02, .098), (.024, .070, .018), 'dark', bevel=0)
    k.cut(f, top)
    k.bevel(f, .0036, 2)
    for s in (-1, 1):
        x = s * .0320
        k.prism([(-.036, .036), (-.024, .020), (.052, .013), (.060, .022), (.060, .056), (.044, .066), (.016, .070), (-.022, .064), (-.036, .050)],
                x, x + s * .0034, 'brass', bevel=.0012, segs=2)
        for y, z in ((-.026, .034), (-.018, .056), (.050, .022), (.048, .055)):
            k.bolt((x + s * .0034, y, z), (s, 0, 0), .0034, 'steel', kind='slot')
        k.lathe([(.0115, 0), (.0115, .0040), (.0095, .0056), (.0050, .0056), (.0040, .0040), (0, .0040)], (s * .0320, .076, .016), (s, 0, 0), 'steel', seg=18, cap=False)
    k.text('BREACH 2', .0100, T((-.03555, .012, .0445)) @ LEFT, 'ink', depth=.0002)
    k.text('HALDEN DEEP', .0060, T((-.03555, .012, .0305)) @ LEFT, 'ink', depth=.0002)
    # breech face with firing pins
    k.box((0, .0862, .050), (.0560, .0022, .066), 'steel', bevel=.0008, segs=1)
    for s in (-1, 1):
        k.lathe([(.0145, 0), (.0145, .0012), (.0030, .0012), (.0022, .0022), (0, .0022)], (s * BX, .0868, BZ), (0, 1, 0), 'cleansteel', seg=16, cap=False)
    # hammers
    for s, b in ((-1, 'hammer_l'), (1, 'hammer_r')):
        x = s * .0190
        k.prism([(-.0195, .0660), (-.0090, .0630), (-.0045, .0720), (-.0060, .0840), (-.0130, .0950), (-.0230, .1040), (-.0340, .1075), (-.0355, .1040), (-.0260, .0980), (-.0195, .0880), (-.0215, .0760)],
                x - .0042, x + .0042, 'steel', b, .0016, 2)
        for i in range(3):
            k.box((x, -.0325 + i * .0042, .1074 - i * .0020), (.0090, .0018, .0018), 'steel', b, .0004, 1, rot(28))
        k.cyl((x - s * .006, -.012, .070), (x + s * .0068, -.012, .070), .0052, 'dark', b, 12)
    # top lever
    k.lathe([(.0090, -.004), (.0090, .0030), (.0070, .0048), (0, .0048)], (0, .012, .0895), (0, 0, 1), 'brass', 'lever', 18, cap=False)
    k.prism([(-.0060, .0895), (.012, .0895), (.012, .0935), (-.0060, .0935)], -.0045, .0045, 'brass', 'lever', .0012, 1)
    lv = k.box((.0, -.012, .0925), (.0085, .036, .0050), 'brass', 'lever', .0018, 2)
    k.lathe([(.0060, -.004), (.0060, .004), (.0040, .0056)], (0, -.030, .0935), (0, 0, 1), 'brass', 'lever', 12)
    # -- grip: old pump handle wood on a pipe elbow
    k.prism([(-.040, .044), (-.022, .018), (.016, .012), (.013, -.006), (.004, -.030), (-.006, -.062), (-.010, -.088), (-.018, -.097), (-.046, -.090), (-.050, -.080),
             (-.044, -.052), (-.040, -.028), (-.045, -.006), (-.060, .016), (-.062, .034), (-.052, .046)], -.0170, .0170, 'wood', bevel=.0080, segs=3)
    k.box((0, -.0325, -.0950), (.034, .036, .008), 'brass', bevel=.0022, r=rot(-14))
    k.bolt((0, -.0325, -.0995), (0, .24, -1), .0042, 'steel', kind='slot')
    for s in (-1, 1):
        k.lathe([(.0075, 0), (.0075, .0016), (.0060, .0024), (0, .0024)], (s * .0166, -.020, -.030), (s, 0, 0), 'brass', seg=14, cap=False)
    for z in (-.062, -.070):  # wire binding over a split in the wood
        r = k.tube([(.0172 * math.cos(a), -.0275 + .0215 * math.sin(a), z - .0055 * math.sin(a)) for a in [2 * math.pi * i / 14 for i in range(14)]],
                   .0014, 'copper', seg=6, n=1, closed=True)
    # guard and trigger
    k.tube([(0, .008, .010), (0, .010, -.008), (0, .018, -.022), (0, .034, -.0275), (0, .052, -.022), (0, .061, -.006), (0, .063, .008)], .0044, 'brass', seg=8, n=3)
    for y, s in ((.022, 1), (.034, 1)):
        k.prism([(y, .012), (y + .009, .012), (y + .0095, .000), (y + .0135, -.013), (y + .009, -.0145), (y + .004, -.005), (y + .002, .003)], -.0040, .0040, 'steel', 'trigger', .0013, 2)
    # -- barrels
    bn = 'barrels'
    for s in (-1, 1):
        x = s * BX
        k.lathe([(.0122, .030), (.0122, 0), (.0160, 0), (.0172, .0012), (.0172, .040), (.0158, .0425), (.0158, .300), (.0150, .302), (.0150, .312), (.0092, .312)],
                (x, BY + .0022, BZ), (0, 1, 0), 'rawsteel', bn, 20, cap=False)
        k.cyl((x, BY + .030, BZ), (x, BY + .0305, BZ), .0123, 'void', bn, 12, bevel=0)
        # brass union
        k.lathe([(.0165, 0), (.0205, .0010), (.0205, .0170), (.0165, .0180)], (x, BY + .046, BZ), (0, 1, 0), 'brass', bn, 6, start=math.pi / 6 if s > 0 else math.pi / 6)
        k.lathe([(.0162, 0), (.0176, .001), (.0176, .006), (.0162, .007)], (x, BY + .0640, BZ), (0, 1, 0), 'brass', bn, 18, cap=False)
        # muzzle collar with crenellated teeth for biting rock
        k.lathe([(.0150, 0), (.0186, .001), (.0186, .030), (.0176, .031), (.0110, .031), (.0104, .029), (.0104, -.02)], (x, .388, BZ), (0, 1, 0), 'steel', bn, 20, cap=False)
        for i in range(6):
            a = math.radians(60 * i + 30)
            k.box((x + math.cos(a) * .0145, .4240, BZ + math.sin(a) * .0145), (.0085, .0130, .0068), 'steel', bn, .0010, 1, rot(0, -math.degrees(a)), None)
        k.cyl((x, .392, BZ), (x, .3925, BZ), .0110, 'void', bn, 12, bevel=0)
    # weld beads joining the pipes
    for y0, n in ((.152, 9), (.330, 7)):
        for i in range(n):
            k.lathe([(.0052, -.002), (.0050, .0006), (.0030, .0022), (0, .0026)], (0, y0 + i * .0052, BZ + .0098), (0, .35, 1), 'steel', bn, 8, cap=False, sharp=80)
    # rib, sight and clamps
    k.box((0, .262, BZ + .0162), (.0088, .118, .0040), 'dark', bn, .0009, 1)
    k.box((0, .376, BZ + .0160), (.0120, .016, .0050), 'dark', bn, .0010, 1)
    k.lathe([(.0030, 0), (.0030, .0060), (.0018, .0078), (0, .0078)], (0, .377, BZ + .0180), (0, 0, 1), 'brass', bn, 10, cap=False)
    for y in (.2020, .3180):
        n = 9
        ro = []
        for i in range(n + 1):
            a = math.radians(-90 + 180 * i / n)
            ro.append((BX + .0186 * math.cos(a), .0186 * math.sin(a)))
        out = ro + [(-x, z) for x, z in ro[::-1]]
        inn = [(x * .945 if abs(x) > .02 else x, z * .915) for x, z in out]
        m = T((0, 0, BZ)) @ Matrix(((0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))
        k.prism(out, y - .0045, y + .0045, 'cleansteel', bn, .0008, 1, m=m)
        k.box((-.0400, y, BZ + .004), (.0090, .0110, .0120), 'cleansteel', bn, .0010, 1)
        k.bolt((-.0400, y, BZ + .0095), (0, 0, 1), .0036, 'steel', bn, 'hex')
    # lump and hinge hook under the breech
    k.prism([(.0885, .052), (.0885, .030), (.0800, .026), (.0700, .0230), (.0660, .0140), (.0720, .0060), (.0840, .0050), (.100, .012), (.150, .040), (.150, .052)],
            -.0110, .0110, 'steel', bn, .0014, 2)
    # fore-end: wood block, brass caps, leather lashing
    k.prism([(.190, .052), (.186, .036), (.192, .026), (.215, .021), (.275, .021), (.302, .027), (.309, .040), (.306, .052)], -.0260, .0260, 'wood', bn, .0085, 3)
    k.box((0, .1905, .043), (.044, .0080, .026), 'brass', bn, .0024, 2)
    for i in range(5):
        k.tube([(.0278 * math.copysign(abs(math.cos(a)) ** .6, math.cos(a)), .226 + i * .0092, .0400 + .0206 * math.copysign(abs(math.sin(a)) ** .6, math.sin(a)))
                for a in [2 * math.pi * j / 14 for j in range(14)]], .0040, 'tape', bn, seg=6, n=1, closed=True)
    # pressure hose for the igniter, left side
    k.hose([(-.0330, .050, .074), (-.046, .070, .084), (-.050, .110, .092), (-.044, .150, .088), (-.036, .166, .078)], .0042, seg=8, n=4) if False else None
    # shells on the side in loops: spares
    for i in range(2):
        shell_at(k, (.0405, .004 + i * .0285, .058))
    k.box((.0368, .018, .046), (.0040, .062, .020), 'tape', bevel=.0014, segs=1)
    shell(k, 'shell_l', -BX)
    shell(k, 'shell_r', BX)


def shell_at(k, p):
    d = (0, 0, -1)
    p = V(p) + V((0, 0, .016))
    k.lathe([(.0045, .0006), (.0118, .0), (.0124, .0008), (.0124, .0022), (.0112, .0026), (.0112, .0150)], p, d, 'brass', 'weapon', 12)
    k.lathe([(.0110, .0148), (.0110, .0520), (.0095, .0540), (0, .0540)], p, d, 'redrub', 'weapon', 12, cap=False)


def V6(*a):
    return np.array(a, float)


O6 = (0,) * 6


def clips(k):
    solid = anim.bvh_of(k.parts, exclude=('shell_l', 'shell_r', 'hammer_l', 'hammer_r', 'trigger', 'lever'))
    shells = anim.bvh_of([o for o in k.parts if o['bone'] in ('shell_l', 'shell_r')])
    RH = anim.grip('r', (0, -.018, -.034), (0, .24, .97), (1, -.18, 0), .019, y=.080)
    r_hold = anim.close(RH, 'r', solid, digits=('middle', 'ring', 'pinky', 'thumb'), start=pose((6, 10, 20, -8, 10), (30, 40, 20)),
                        fixed={'index': (34, 50, 26, -2)})
    r_fire = padd(r_hold, index=(2, 15, 12))
    r_off = padd(r_hold, index=(-22, -30, -10))
    r_cock = padd(r_hold, thumb=(-12, -12, -10, 14, 0))
    LH = anim.grip('l', (0, .248, .040), (0, -1, 0), (-.70, 0, -.71), .0225, y=.080, skew=-16)
    l_hold = anim.close(LH, 'l', solid, digits=anim.DIG, start=pose((0, 10, 16, 8, -8), (30, 40, 20)))

    def idle(t, P=4.):
        return (.0010 * wave(t, P, 1, .2), .0012 * wave(t, P, 2, .1), .0030 * wave(t, P), .35 * wave(t, P, 1, .15), .35 * wave(t, P, 1, .4), .25 * wave(t, P, 1, .55))
    rk, lk = [(0, 'w', RH, r_hold)], [(0, 'barrels', LH, l_hold)]
    idle_ = Clip('idle', 4., idle, right=Hand('r', [(0, 'w', RH, r_hold), (2.6, 'w', RH, r_hold), (3, 'w', RH, padd(r_hold, index=(-3, -5, 0))), (3.5, 'w', RH, r_hold)]),
                 left=Hand('l', [(0, 'barrels', LH, l_hold), (1.0, 'barrels', LH, l_hold), (1.4, 'barrels', LH, padd(l_hold, index=(-5, -5, 0), middle=(-4, -3, 0))), (1.9, 'barrels', LH, l_hold)]), loop=True)

    def fire(name, side):
        def w(t):
            a, b, r = bump(t, 0, .036), bump(t, .02, .11), ringing(t, .22, 3.6, 9)
            return (.004 * a * side, -.062 * a - .022 * b + .006 * r, .018 * a + .020 * b - .006 * r,
                    9 * a + 7 * b - 2.4 * r, -side * 5 * a - 2 * b + 1.2 * r, 2.5 * a * side + 1.5 * b)
        h = [(0, (-48, 0, 0)), (.24, (-48, 0, 0)), (.36, (4, 0, 0)), (.40, O6[:3])]
        hm = lambda t: (0, 0, 0, float(anim.curve([(0, -48), (.30, -48), (.42, 5), (.46, 0)], t)[0]), 0, 0)
        return Clip(name, .58, w, {'hammer_r' if side > 0 else 'hammer_l': hm,
                                   'trigger': [(0, (0, 0, 0, 16, 0, 0)), (.10, (0, 0, 0, 16, 0, 0)), (.20, O6)]},
                    right=Hand('r', [(0, 'w', RH, r_fire), (.12, 'w', RH, r_fire), (.28, 'w', RH, r_cock), (.42, 'w', RH, r_hold)]),
                    left=Hand('l', lk), marks={'recoil_peak': .036, 'recoil_end': .46}, pull=lambda t, s: (0, -.03 * bump(t, 0, .06), 0))
    empty = Clip('fire_empty', .40, lambda t: (0, -.003 * bump(t, .03, .03), 0, -1.2 * bump(t, .03, .03), 0, 0), {
        'hammer_r': lambda t: (0, 0, 0, float(anim.curve([(0, 0), (.02, 0), (.05, -48), (.18, -48), (.32, 4), (.38, 0)], t)[0]), 0, 0),
        'trigger': [(0, O6), (.03, (0, 0, 0, 16, 0, 0)), (.12, (0, 0, 0, 16, 0, 0)), (.22, O6)]},
        right=Hand('r', [(0, 'w', RH, r_hold), (.03, 'w', RH, r_fire, 'out'), (.14, 'w', RH, r_fire), (.24, 'w', RH, r_cock), (.38, 'w', RH, r_hold)]),
        left=Hand('l', lk), marks={'click': .05})

    # reload, 1.95 s
    OPENA = -46.
    hinge = [(0, 0), (.17, 0), (.29, OPENA - 5), (.34, OPENA + 4), (.40, OPENA), (1.30, OPENA), (1.36, OPENA - 2), (1.465, 0), (1.95, 0)]

    def rel_w(t):
        a = anim.curve([(0, O6), (.12, (-.010, -.012, .014, 7, -6, 3)), (.30, (-.030, -.045, .062, 34, 10, 14)), (.55, (-.034, -.050, .066, 31, 14, 15)),
                        (.95, (-.030, -.044, .060, 33, 12, 13)), (1.16, (-.030, -.044, .056, 32, 11, 13)), (1.36, (-.026, -.040, .050, 27, 8, 10)),
                        (1.52, (-.004, -.020, .012, 3, -3, 2)), (1.68, (.001, -.004, -.004, -2, -1, 0)), (1.95, O6)], t)
        a = a + bump(t, .29, .04) * V6(0, 0, -.010, -4, 2, 0)
        a = a + bump(t, 1.06, .035) * V6(0, .008, -.008, -3, 0, 0) + bump(t, 1.16, .035) * V6(0, .009, -.009, -3.5, 0, 0)
        return a + bump(t, 1.465, .04) * V6(0, -.010, .012, 5, -4, 0)
    # spent cases: thrown back and to the right, tumbling; then the same bones come back as fresh rounds in the left hand
    HAND_IN = T((0, -.075, 0))                                  # lined up behind the chambers
    # carried in the barrels' frame; the pouch is below the left of the frame
    POUCH = T((-.17, -.26, -.30)) @ rot(-30, 20, 30)

    def shell_track(sd):
        pv = BONES['shell_l' if sd < 0 else 'shell_r'][1]
        com = T((0, .028, 0))

        def f(t):
            t0 = .30 + (.02 if sd > 0 else 0)
            if t < t0:
                return O6
            if t < .74:
                u = t - t0
                tum = T((sd * .30 * u + .10 * u, -1.15 * u, .62 * u - 2.6 * u * u)) @ com @ rot(-900 * u * (1 + .2 * sd), 160 * u * sd, 60 * u) @ com.inverted()
                m = tum
            else:
                ks = [(.74, POUCH), (.80, POUCH), (.985, HAND_IN @ rot(-3)), (1.03, HAND_IN), (1.10, T((0, -.018, 0))), (1.14, T((0, -.018, 0))), (1.185, Matrix())]
                es = ['', 'io', 'io', 'io', 'in', 'io', 'in']
                m = Matrix()
                for i in range(len(ks) - 1):
                    if ks[i][0] <= t < ks[i + 1][0]:
                        m = anim.mlerp(ks[i][1], ks[i + 1][1], anim.ease((t - ks[i][0]) / (ks[i + 1][0] - ks[i][0]), es[i + 1]))
                # the pair turns about the point between them
                piv = T((-sd * BX, 0, 0))
                m = piv @ m @ piv.inverted()
            return (*m.translation, *[math.degrees(a) for a in m.to_euler('YXZ')])
        return f
    # pinch: shells lie along the fingers, thumb on top; the hand comes from behind and left
    CH_ = V((0, BY + .012, BZ))
    PH = anim.grip('l', CH_, (.25, -.62, .74), (-.90, -.45, -.05), .0125, y=.128, skew=0, depth=.013)
    l_pinch = anim.close(PH, 'l', shells, digits=anim.DIG, start=pose((10, 16, 14, 4, 0), (30, 30, 14)), lim=(66, 60, 40))
    PUSH = anim.grip('l', (0, BY + .004, BZ), (.35, -.25, .9), (-.62, -.78, .05), .003, y=.118, skew=6, depth=.013)
    l_push = pmix(anim.FIST, anim.RELAX, .55)
    keys = [(0, 'barrels', LH, l_hold), (.36, 'barrels', LH, l_hold), (.42, 'barrels', LH @ tr((-.02, 0, -.01)), padd(l_hold, index=(-20, -20, 0), middle=(-20, -20, 0), ring=(-20, -20, 0), pinky=(-20, -20, 0), thumb=(-10, 0, 0))),
            (.74, 'shell_l', PH, l_pinch, 'io', (-.04, 0, 0)), (1.10, 'shell_l', PH, l_pinch),
            (1.14, 'barrels', PUSH @ tr((0, -.004, .012)), l_push, 'io'), (1.185, 'barrels', PUSH, l_push, 'in'),
            (1.21, 'barrels', PUSH, l_push), (1.36, 'barrels', LH @ tr((-.004, 0, -.006)), padd(l_hold, index=(-8, -8, 0)), 'io', (-.05, -.01, -.03)), (1.40, 'barrels', LH, l_hold), (1.95, 'barrels', LH, l_hold)]
    reload_ = Clip('reload', 1.95, rel_w, {
        'barrels': lambda t: (0, 0, 0, float(anim.curve(hinge, t)[0]), 0, 0),
        'lever': [(0, O6), (.08, O6), (.16, (0, 0, 0, 0, 0, -36)), (1.40, (0, 0, 0, 0, 0, -36)), (1.47, (0, 0, 0, 0, 0, 4)), (1.52, O6), (1.95, O6)],
        'shell_l': shell_track(-1), 'shell_r': shell_track(1),
        'hammer_l': [(0, O6), (.25, O6)], 'hammer_r': [(0, O6), (.25, O6)],
    }, right=Hand('r', [(0, 'w', RH, r_hold), (.08, 'w', RH, r_cock), (.17, 'w', RH, padd(r_cock, thumb=(4, 6, 6, -14, 0))), (.35, 'w', RH, r_off), (1.5, 'w', RH, r_off), (1.8, 'w', RH, r_hold)]),
        left=Hand('l', keys), marks={'open': .29, 'eject': .32, 'insert': 1.185, 'close': 1.465, 'ready': 1.62})

    down = (.02, -.10, -.36, -44, 10, -12)
    loose = padd(l_hold, index=(-20, -20, 0), middle=(-20, -20, 0), ring=(-20, -20, 0), pinky=(-20, -20, 0))
    draw = Clip('draw', .60, [(0, down), (.30, (.004, .010, .008, 6, -4, 2)), (.44, (0, -.002, -.005, -2, 1, 0)), (.60, O6)],
                right=Hand('r', rk), left=Hand('l', [(0, 'barrels', LH @ tr((0, 0, -.03)), loose), (.14, 'barrels', LH @ tr((0, 0, -.03)), loose), (.34, 'barrels', LH, l_hold)]), marks={'ready': .46})
    holster = Clip('holster', .40, [(0, O6), (.08, (0, .004, .008, 2, 0, 0)), (.40, down)], right=Hand('r', rk), left=Hand('l', lk))
    P = 2 / 3

    def sprint(t):
        s, c = wave(t, P), wave(t, P, 2, .1)
        return (-.050 + .017 * s, -.050 + .006 * c, -.030 + .012 * c, -13 + 2.6 * c, 15 + 3.5 * s, 33 + 3 * s)
    spr = Clip('sprint', P, sprint, right=Hand('r', rk), left=Hand('l', lk), loop=True)
    insp = Clip('inspect', 3.4, [(0, O6), (.45, (-.050, -.020, .046, 12, 42, 16)), (.95, (-.056, -.020, .050, 14, 48, 20)), (1.25, (-.040, -.040, .058, 26, 18, 14)), (1.95, (-.036, -.044, .060, 28, 14, 13)),
                                 (2.45, (-.040, .016, .046, 7, -36, -15)), (2.85, (-.040, .018, .048, 7, -40, -18)), (3.4, O6)], {
        'barrels': lambda t: (0, 0, 0, float(anim.curve([(0, 0), (1.10, 0), (1.28, -34), (1.36, -30), (1.92, -30), (2.06, 0)], t)[0]), 0, 0),
        'lever': [(0, O6), (1.04, O6), (1.10, (0, 0, 0, 0, 0, -36)), (2.0, (0, 0, 0, 0, 0, -36)), (2.08, O6)]},
        right=Hand('r', rk), left=Hand('l', lk), spring=(3.4, .65))
    melee = Clip('melee', .66, [(0, O6), (.12, (.030, -.080, .010, 6, -10, -10)), (.22, (-.115, .130, .050, 6, 36, 32)), (.28, (-.122, .116, .046, 5, 34, 30)), (.48, (-.010, -.018, -.006, -3, 4, 2)), (.66, O6)],
                 right=Hand('r', rk), left=Hand('l', lk), marks={'contact': .22})
    return [idle_, fire('fire', 1), fire('fire_b', -1), empty, reload_, draw, holster, spr, insp, melee]
