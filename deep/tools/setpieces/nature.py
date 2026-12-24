"""Shared natural materials for baking: sea rock and weathered bone."""
from lib import G


def rock(name, texel=1.0, tide=.6, green=.5, dark=1.0, layers=1.0, extra=None):
    """Wet sea rock in metres; texel > 1 for smaller pieces. tide: height of the weed line."""
    g = G(name)
    x, y, z = g.xyz()
    n0 = g.noise(.12 * texel, 5, .6, .6)
    n1 = g.noise(.7 * texel, 7, .62, .8)
    n2 = g.noise(5 * texel, 6, .65)
    tilt = z + x * .18 + y * .1 + n0 * 2.5 / texel
    strata = g.wave(.55 * texel, 2.2, 4, "Z", v=g.vec(0.0, 0.0, tilt))
    crack = g.voro(.55 * texel, "DISTANCE_TO_EDGE", v=g.vec(x + n1 * .8 / texel, y + n0, z * 1.7)).step(.05, .0)
    crack2 = g.voro(2.4 * texel, "DISTANCE_TO_EDGE", v=g.vec(x + n1 * .6 / texel, y, z * 1.4)).step(.05, .0)
    up = g.up()
    c = g.mix((.045 * dark, .046 * dark, .048 * dark), (.17 * dark, .155 * dark, .135 * dark), (n1 * .9 + strata * .45 * layers - .2).step(.05, .85))
    c = g.mix(c, (.20 * dark, .15 * dark, .10 * dark), n0.step(.5, .75) * .45)
    c = g.mix(c, (.012, .012, .013), (crack.max(crack2 * .6)) * .8)
    lichen = (up * .5 + n2 * .8 + n0 * .3).step(.92, 1.1) * z.step(tide + .5, tide + 2.5)
    c = g.mix(c, (.33, .33, .27), lichen * .5)
    ochre = (up * .3 + g.noise(2.1 * texel, 5, .7) + n0 * .3).step(.98, 1.08) * z.step(tide + .3, tide + 1.5)
    c = g.mix(c, (.34, .20, .03), ochre * .55)
    line = z + (n1 - .5) * 1.4
    wet = line.step(tide + 1.4, tide)
    weed = line.step(tide + .1, tide - .4) * (n2 * .8 + up * .4).step(.35, .7) * green
    c = g.mix(c, g.mix(c, (0, 0, 0), .55), wet)
    c = g.mix(c, (.030, .042, .012), weed * .85)
    barn = g.voro(9 * texel).step(.35, .2) * (line - tide - .1).abs().step(.55, .1) * n1.step(.42, .55)
    c = g.mix(c, (.36, .34, .29), barn * .7)
    g.color, g.rough = c, .92 - wet * .55 + weed * .15 - lichen * .02
    g.bump(n1 * 1.0 + strata * .5 * layers - crack * .5, .35 / texel, .8)
    g.bump(n2 + crack2 * -.5 + barn * .5, .07 / texel, .8)
    g.ao_dist = 3 / texel
    if extra:
        extra(g)
    g.finish()
    return g


def bone(name, texel=1.0, moss=.4, ruin=1.0):
    """Pale, long weathered: chalky stone at a glance, porous bone up close.
    Attributes: along (metres), worn (0..1 broken spongy areas), groove."""
    g = G(name)
    n0 = g.noise(.35 * texel, 5, .6, .5)
    n1 = g.noise(2.2 * texel, 6, .62)
    n2 = g.noise(14 * texel, 5, .65)
    u, w, a = g.attr("along"), g.attr("worn"), g.attr("around")
    fib = g.noise(1, 5, .65, .4, v=g.vec(u * .7 * texel, a * 26, n0 * .6))       # fibres run lengthwise
    crack = g.voro(1, "DISTANCE_TO_EDGE", v=g.vec(u * .22 * texel + n1 * .25, a * 5 + n0 * .8, 0.0)).step(.035, 0)
    pore = g.voro(16 * texel).step(.42, .12)
    pits = g.voro(5 * texel).step(.28, .10) * n1.step(.5, .62)
    up = g.up()
    c = g.mix((.27, .255, .215), (.50, .485, .42), (n0 * .7 + fib * .5 - .08).clamp())
    c = g.mix(c, (.27, .18, .095), (1 - n0).step(.48, .72) * .5)
    c = g.mix(c, (.30, .14, .075), w * .55)
    dark = crack.max(pits * .6).max(w * pore).max(g.attr("groove") * .9)
    c = g.mix(c, (.055, .035, .022), dark * .8)
    cav = 1 - g.ao(1.6 / texel, 8)
    c = g.mix(c, (.085, .058, .036), (cav * 1.2 + (n1 - .5) * .4).step(.2, 1.0) * .8)
    grow = (up * .55 + n1 * .7 + n0 * .4).step(.95, 1.2) * moss
    c = g.mix(c, g.mix((.05, .075, .035), (.14, .15, .07), n2), grow * .85)
    drip = g.noise(1.1 * texel, 5, .7, v=g.scale(g.pos(), (1, 1, .1))).step(.56, .70)
    c = g.mix(c, (.12, .09, .06), drip * .45)
    g.color, g.rough = c, .80 + grow * .15 - drip * .3
    g.bump(n1 * .7 + fib * .6 - crack * 1.2, .07 / texel, .9)
    g.bump(n2 * .6 - pits * 1.2 - w * pore * 2.0 + fib * .5, .022 / texel, .9)
    g.ao_dist = 2.5 / texel
    g.finish()
    return g
