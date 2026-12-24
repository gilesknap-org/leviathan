"""Suit paint, wear, decals and grime; the growth uses the family skin."""
import numpy as np
from sdf import *
import skin
from skin import col
from hard import text_mask, stamp, offset

BOLT = .017


def bolts(poly, inset=.05):
    """Bolt places just inside a panel's outline."""
    q = offset(poly, inset)
    out = []
    for a, b in zip(q, np.roll(q, -1, 0)):
        L = np.linalg.norm(b - a)
        n = max(1, int(L / .17))
        out += [a + (b - a) * i / n for i in range(n)]
    return np.array(out)


def painter(M):
    parts = M.parts
    skinh = skin.parasite_height(1.5)
    halden = text_mask('HALDEN DEEP')
    unit7 = text_mask('RIG 07')
    danger = text_mask('KEEP CLEAR')
    nine = text_mask('9')

    def seg(uv, poly):
        d = np.full(len(uv), 9, F)
        for a, b in zip(poly, np.roll(poly, -1, 0)):
            ab = b - a
            t = np.clip((uv - a) @ ab / max(ab @ ab, 1e-9), 0, 1)
            d = np.minimum(d, np.linalg.norm(uv - a - t[:, None] * ab, axis=1))
        return d.astype(F)

    def paint(c):
        P, m, luv, pid = c['P'], c['m'], c['luv'], c['pidx']
        n = len(P)
        hard = pid >= 0
        # features that live on the flat caps of extruded panels
        hemq, claw, bolt, seam, stripe, ink, vent = (np.zeros(n, F) for _ in range(7))
        for i in np.unique(pid[hard]):
            p = parts[i]
            if p.poly is None or not p.hard:
                if p.name in ('pauldron', 'shroud', 'hem'):
                    q = np.flatnonzero((pid == i) & (m['paint'] > .5))
                    if len(q):
                        a = (c['st'][q, 1] - .5, c['st'][q, 0] - .5)
                        if p.name in ('shroud', 'hem'):
                            stripe[q] = 1
                            hemq[q] = p.name == 'hem'
                        else:
                            uv = np.stack([a[0] * -1.05, a[1] * 1.0], 1)
                            ink[q] = np.maximum(stamp(unit7[0], uv, (0, .26), .12, unit7[1]), stamp(danger[0], uv, (0, -.40), .05, danger[1]))
                            seam[q] = np.maximum(seam[q], sstep(.006, .002, np.abs(np.abs(a[1] + .02) - .335)))
                            if p.v[:, 0].mean() < 0:        # something raked this one
                                for g_ in range(4):
                                    d_ = np.abs(uv[:, 0] * .92 + uv[:, 1] * .38 + .10 - g_ * .075 + .015 * np.sin(uv[:, 1] * 14 + g_))
                                    claw[q] = np.maximum(claw[q], sstep(.016, .004, d_ + .10 * np.maximum(np.abs(uv[:, 1] - .05 + g_ * .03) - .22, 0)))
                            for bx in np.linspace(-.42, .42, 7):
                                bolt[q] = np.maximum(bolt[q], sstep(BOLT, BOLT * .8, np.hypot(a[0] - bx, a[1] + .30)))
                continue
            q = np.flatnonzero(pid == i)
            uv = luv[q]
            poly = np.asarray(p.poly)
            cap = np.abs(uv[:, 0]) < 40 - 0
            back = (uv[:, 0] > 40) & (uv[:, 0] < 70)
            uv = np.where(back[:, None], uv - V(50, 0), uv)
            flip = V(-1, 1) if (p.name or '').endswith('*') else V(1, 1)
            on = cap | back
            q, uv = q[on], uv[on]
            if not len(q):
                continue
            size = np.ptp(poly, 0).min()
            if p.name in ('hazard', 'hazard*'):
                stripe[q] = 1
            if m['paint'][q].mean() < .5 and p.name not in ('vent',):
                continue
            if size > .16:
                for b in bolts(poly, .042):
                    bolt[q] = np.maximum(bolt[q], sstep(BOLT, BOLT * .82, np.linalg.norm(uv - b, axis=1)))
            if size > .24 and p.name not in ('hazard', 'hazard*', 'claw', 'claw*'):
                seam[q] = np.maximum(seam[q], sstep(.0055, .002, seg(uv, offset(poly, .075))))
            nm = p.name
            if nm == 'vent':
                vent[q] = (np.abs(uv[:, 0]) < .13) * (np.abs(uv[:, 1]) < .22) * sstep(.25, .6, np.abs((uv[:, 1] * 22) % 1 - .5) * 2)
            if nm == 'chestplate':
                ink[q] = np.maximum(stamp(halden[0], uv, (0, .11), .062, halden[1]), stamp(danger[0], uv, (.0, -.02), .032, danger[1]))
            if nm == 'backplate':
                ink[q] = np.maximum(stamp(halden[0], uv, (0, .235), .052, halden[1]), stamp(nine[0], uv, (.22, .02), .15, nine[1]))
            if nm == 'flank':
                s = 1 if p.v[:, 0].mean() > 0 else -1
                ink[q] = np.maximum(ink[q], stamp(nine[0], uv, (-.32 * s, 2.86), .16, nine[1]))
            if nm in ('thigh', 'thigh*'):
                ink[q] = stamp(nine[0], uv * flip, (0, .10), .16, nine[1])
            if nm in ('shin', 'shin*', 'motor', 'palm'):
                b = np.abs(uv[:, 1] - np.median(uv[:, 1])) < .045
                stripe[q] = np.maximum(stripe[q], b * (nm != 'motor'))
        n1 = par(lambda p: fbm(p, 2.4, 4, .55, 201), P)
        n2 = par(lambda p: fbm(p, 11, 4, .6, 203), P)
        n3 = par(lambda p: fbm(p, 48, 3, .6, 207), P)
        drip = par(lambda p: fbm(p * V(1, 1, .10), 16, 3, .6, 211), P)
        ao = c['ao']
        e = c['edge']
        down = np.clip(-c['N'][:, 2], 0, 1)
        organic = np.clip(sum(m[k] for k in skin.MATS), 0, 1)

        # chipped paint: bare metal on corners and in scrapes, a rust halo round it
        wear = sstep(.020, .0, e - .030 * np.maximum(n2 + n3 * .6, 0) - .006) * hard
        scrape = par(lambda p: ridged(p * V(1, 1, .6), 5, 3, .55, 221), P)
        bare = np.clip(wear + sstep(.88, .96, scrape + n3 * .10) * .9 + sstep(.52, .60, n2 + n1 * .55 + .1) * .9 + claw, 0, 1)
        halo = np.clip(sstep(.050, .0, e - .05 * np.maximum(n2, 0) - .008) * hard + sstep(.80, .90, scrape) * .6 + sstep(.40, .55, n2 + n1 * .55 + .1) + sstep(0, .4, claw), 0, 1)
        grime = np.clip(.08 + (1 - ao * 1.1) * 1.25 + sstep(.05, .5, drip) * .55 + sstep(1.1, .15, P[:, 2]) * .5 + n1 * .3 + down * .3, 0, 1)

        a = mix(np.tile(col(206, 138, 22), (n, 1)), col(178, 112, 24), sstep(-.3, .4, n1))
        a = mix(a, col(226, 170, 62), sstep(.1, .6, n2) * .35)
        st = ((P[:, 0] * .8 + P[:, 2] + P[:, 1] * .5) * 7) % 1 if False else ((luv[:, 0] + luv[:, 1]) * 9) % 1
        sh = np.where(hemq > .5, c['st'][:, 0] * .5 + c['st'][:, 1] * 9, c['st'][:, 0] * 5 + c['st'][:, 1] * 2.0) % 1
        st = np.where(c['st'].sum(1) > 0, sh, st)
        a = mix(a, col(22, 21, 22), stripe * (np.abs(st - .5) < .25))
        a = mix(a, col(24, 23, 24), ink * (.95 - .5 * sstep(.1, .5, n3)))
        a = mix(a, col(96, 46, 22), halo * .85)
        a = mix(a, col(70, 66, 62), bare)
        a = mix(a, col(30, 23, 18), grime * .78)
        a = mix(a, col(20, 16, 14), np.maximum(seam, vent) * .85)
        al = a * m['paint'][:, None]
        ro = (.46 + .14 * n2 + .10 * n3 + .24 * grime - .10 * bare) * m['paint']
        me = bare * (1 - grime * .8) * .9 * m['paint']

        # worked steel: bright where it runs, blood-brown where it doesn't
        a = mix(np.tile(col(98, 96, 94), (n, 1)), col(66, 60, 56), sstep(-.3, .4, n2))
        a = mix(a, col(92, 50, 28), sstep(.0, .5, n1 + n2 * .6) * .7)
        a = mix(a, col(150, 146, 140), wear * .7)
        a = mix(a, col(26, 20, 17), np.clip(grime * 1.1, 0, 1) * .7)
        w = m['steel']
        al += a * w[:, None]
        ro += (.38 + .16 * n2 + .10 * n3 + .22 * grime) * w
        me += (.92 - .6 * sstep(.0, .5, n1 + n2 * .6)) * w

        a = mix(np.tile(col(38, 37, 38), (n, 1)), col(58, 50, 44), sstep(-.1, .5, n1))
        a = mix(a, col(92, 86, 80), wear * .6)
        a = mix(a, col(20, 16, 14), grime * .6)
        a = mix(a, col(8, 7, 7), vent)
        w = m['dark']
        al += a * w[:, None]
        ro += (.58 + .12 * n2 + .1 * grime) * w
        me += .35 * wear * w

        w = m['lamp']
        al += col(220, 210, 180) * w[:, None]
        ro += .15 * w
        em = V(1.0, .82, .50) * w[:, None]

        # coverall: faded orange under old blood; skin gone grey and tight
        weave = par(lambda p: noise(p, 260, 231), P)
        a = mix(np.tile(col(150, 78, 40), (n, 1)), col(96, 58, 44), sstep(-.3, .4, n1))
        a = mix(a, a * .7, sstep(-.2, .5, weave))
        blood = sstep(-.05, .35, n1 + n2 * .7 + .55 * sstep(.22, .05, np.linalg.norm((P - V(0, .08, 2.34)) * V(1, .8, .8), axis=1)))
        a = mix(a, col(48, 10, 10), blood * .88)
        w = m['cloth']
        al += a * w[:, None]
        ro += (.82 - .40 * blood) * w
        a = mix(np.tile(col(146, 128, 108), (n, 1)), col(98, 82, 84), sstep(-.3, .4, n2))
        a = mix(a, col(74, 34, 36), np.clip(1.15 - c['cav'], 0, 1) * .8)
        a = mix(a, col(60, 14, 14), sstep(.05, .5, n1 + n2 * .5) * .7)
        w = m['skin']
        al += a * w[:, None]
        ro += (.50 + .15 * n2) * w

        # oil and blood running from the growth, soaking the drum and the jaws
        gore = sstep(.45, .75, sstep(.80, .30, np.linalg.norm(P - V(1.02, .84, 1.26), axis=1)) * .52 + sstep(.70, .25, np.linalg.norm(P - V(-1.03, 1.05, 1.30), axis=1)) * .7
                     + sstep(.50, .15, np.linalg.norm(P - V(0, .42, 2.10), axis=1)) * .5 + n1 * .5 + n2 * .5 + .10) * (1 - organic)
        al = mix(al, col(58, 7, 8), gore * .85)
        ro = ro * (1 - gore) + .20 * gore
        me = me * (1 - gore)
        al = al * (.45 + .55 * np.clip(ao * 1.3, 0, 1))[:, None]
        if organic.max() > .01:
            r = skin.parasite_paint(c, 1.5, glow=.55)
            # these sacs are old and dark, lit only in the depths
            r['albedo'] = mix(r['albedo'], r['albedo'] * V(.55, .30, .14), m['amber'])
            r['emit'] = r['emit'] * mix(np.ones((n, 3), F), V(1, .62, .30) * (.45 + 1.0 * sstep(-.25, .45, n2 + n1 * .5))[:, None], m['amber'])
            al, ro, em = al + r['albedo'], ro + r['rough'], em + r['emit']
            al *= 1.0
        chip = np.clip(bare, 0, 1) * m['paint']
        feat = bolt * .0055 - seam * .0050 - vent * .008 - chip * .0007 - claw * .009 + ink * .0002

        def height(p, mm, st_, base=None):
            h = skinh(p, mm[:, :6], st_)
            f = mm[:, 6] + mm[:, 7] + mm[:, 8]
            q = f > .02
            if q.any():
                h[q] += f[q] * (fbm(p[q], 7, 3, .5, 241) * .0045 + fbm(p[q], 60, 3, .55, 243) * .0007 - ridged(p[q] * V(1, 1, .5), 34, 1, .5, 245) ** 6 * .0012)
            q = mm[:, 10] > .02
            if q.any():
                h[q] += mm[q, 10] * (fbm(p[q] * V(1, 1, .45), 26, 3, .55, 251) * .010 + noise(p[q], 260, 231) * .0004)
            q = mm[:, 11] > .02
            if q.any():
                h[q] += mm[q, 11] * (fbm(p[q], 45, 3, .55, 261) * .0030 - sstep(.8, .97, ridged(p[q], 60, 2, .5, 262)) * .0011)
            return h
        return dict(albedo=al, rough=np.clip(ro, .06, .95), metal=np.clip(me, 0, 1), emit=np.clip(em, 0, 1), height=height, texel_height=feat)
    return paint
