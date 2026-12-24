"""Procedural surface looks shared by the parasite family, and their bakes.

Every high-poly mesh carries point attributes:
  opos  rest position, so patterns survive the exploded bake
  fpos  rest position squashed along the grain, for fibres
  w_<material>  material weights
  cav   curvature: below 0.5 in creases, above on ridges
  blood, grime, glow  masks
"""
import bpy
from .nodes import Graph, S


def flesh(g, P, F, a):
    big = g.noise(P, 0.09, 4)
    fib = g.noise(F, 0.011, 5, 0.6)
    fine = g.noise(F, 0.0035, 3)
    vein = g.veins(P, 0.045, 0.028, 3)
    fat = g.noise(P, 0.03, 4, seed=4).step(0.58, 0.72)
    c = g.mix(big.step(0.3, 0.7), (0.12, 0.012, 0.028), (0.36, 0.045, 0.06))
    c = g.mix(fib.step(0.42, 0.66), c, (0.52, 0.11, 0.105))
    c = g.mix(fat * 0.45, c, (0.55, 0.27, 0.17))
    c = g.mix(vein * 0.75, c, (0.07, 0.008, 0.04))
    h = fib * 0.0032 + fine * 0.0008 + vein * 0.0012 + big * 0.002
    return c, 0.2 + 0.24 * g.noise(P, 0.02, 3), 0.0, None, h


def chitin(g, P, F, a):
    big = g.noise(P, 0.12, 4, seed=1)
    pit = g.cells(P, 0.0065)
    lines = g.noise(F, 0.006, 4, 0.6, seed=2)
    scratch = g.veins(F, 0.03, 0.012, 1, 5)
    edge = a["cav"].step(0.56, 0.8)
    c = g.mix(big.step(0.35, 0.68), (0.020, 0.010, 0.018), (0.095, 0.028, 0.040))
    c = g.mix(lines.step(0.5, 0.75) * 0.5, c, (0.12, 0.04, 0.035))
    c = g.mix(edge * 0.85, c, (0.42, 0.165, 0.095))
    c = g.mix(scratch * 0.3 * big, c, (0.30, 0.17, 0.12))
    h = pit.step(0.0, 0.45) * 0.0006 + lines * 0.0011 + g.noise(P, 0.018, 4) * 0.0022 - scratch * 0.0005
    r = 0.17 + 0.26 * g.noise(P, 0.05, 5, seed=3) + pit.step(0.3, 0.0) * 0.15
    return c, r, 0.0, None, h


def bone(g, P, F, a):
    big = g.noise(P, 0.03, 4, seed=6)
    str_ = g.noise(F, 0.004, 4, 0.6, seed=7)
    crack = g.veins(F, 0.014, 0.02, 2, 8)
    c = g.mix(big.step(0.3, 0.7), (0.50, 0.37, 0.22), (0.82, 0.71, 0.52))
    c = g.mix(str_.step(0.55, 0.35) * 0.6, c, (0.25, 0.13, 0.07))
    c = g.mix(crack * 0.7, c, (0.09, 0.025, 0.02))
    c = g.mix(a["cav"].step(0.46, 0.25) * 0.8, c, (0.11, 0.025, 0.02))
    return c, 0.28 + 0.2 * big, 0.0, None, str_ * 0.0012 - crack * 0.0008


def amber(g, P, F, a):
    vein = g.veins(P, 0.075, 0.03, 3, 9).max(g.veins(P, 0.03, 0.022, 2, 3) * 0.7)
    lump = g.cells(P, 0.05).step(0.62, 0.15)
    clot = g.noise(P, 0.04, 4, seed=11).step(0.52, 0.7)
    glow = a["glow"]
    c = g.mix(g.noise(P, 0.06, 3), (0.42, 0.085, 0.008), (0.78, 0.28, 0.025))
    c = g.mix(clot * 0.6, c, (0.30, 0.035, 0.01))
    c = g.mix(vein * 0.85, c, (0.10, 0.008, 0.012))
    e = g.mix(lump, (0.75, 0.10, 0.004), (1.0, 0.33, 0.025))
    lit = glow * (1.0 - vein * 0.9) * (1.0 - clot * 0.75) * (0.35 + 0.65 * lump)
    h = vein * 0.0022 + g.noise(P, 0.012, 3) * 0.0008 + lump * 0.001
    return c, 0.12 + 0.12 * g.noise(P, 0.02, 3), 0.0, (e, lit), h


def eye(g, P, F, a):
    c = g.mix(g.noise(P, 0.01, 2), (0.02, 0.004, 0.004), (0.16, 0.02, 0.01))
    return c, 0.05, 0.0, ((1.0, 0.20, 0.02), a["glow"]), None


def gum(g, P, F, a):
    """Wet mouth lining."""
    n = g.noise(P, 0.012, 4)
    c = g.mix(n.step(0.3, 0.7), (0.20, 0.012, 0.03), (0.58, 0.09, 0.12))
    c = g.mix(g.veins(P, 0.025, 0.03) * 0.6, c, (0.12, 0.0, 0.05))
    return c, 0.12, 0.0, None, n * 0.0025


def skin(g, P, F, a):
    """Skin dead for months in a warm mine."""
    m = g.noise(P, 0.055, 5, 0.6)
    c = g.mix(m.step(0.35, 0.62), (0.30, 0.255, 0.19), (0.47, 0.40, 0.31))
    c = g.mix(g.noise(P, 0.08, 4, seed=3).step(0.5, 0.72) * 0.75, c, (0.17, 0.085, 0.13))
    c = g.mix(g.noise(P, 0.05, 4, seed=8).step(0.56, 0.75) * 0.5, c, (0.17, 0.20, 0.11))
    c = g.mix(g.veins(P, 0.05, 0.02, 2, 2) * 0.65, c, (0.10, 0.045, 0.10))
    c = g.mix(a["cav"].step(0.47, 0.3) * 0.8, c, (0.13, 0.045, 0.04))
    h = g.noise(P, 0.0035, 3) * 0.0007 + g.noise(F, 0.012, 4) * 0.0018
    return c, 0.42 + 0.2 * m, 0.0, None, h


def tooth(g, P, F, a):
    n = g.noise(P, 0.01, 4)
    c = g.mix(n, (0.50, 0.37, 0.20), (0.74, 0.62, 0.42))
    return g.mix(a["cav"].step(0.5, 0.3), c, (0.16, 0.05, 0.03)), 0.22, 0.0, None, n * 0.0004


def eyeball(g, P, F, a):
    c = g.mix(g.noise(P, 0.006, 3), (0.62, 0.60, 0.54), (0.80, 0.78, 0.72))
    return g.mix(g.veins(P, 0.012, 0.05) * 0.6, c, (0.35, 0.05, 0.04)), 0.08, 0.0, None, None


def _dirt(g, P, a, c, amount=1.0):
    n = g.noise(P, 0.11, 6, 0.62, seed=12)
    m = (n + a["grime"] * 0.55 + a["cav"].step(0.5, 0.3) * 0.12).step(0.52, 0.86) * amount
    return g.mix(m, c, (0.032, 0.022, 0.016)), m


def cloth(g, P, F, a):
    """Orange work drill, faded and filthy."""
    n = g.noise(P, 0.18, 5)
    c = g.mix(n, (0.60, 0.115, 0.012), (0.80, 0.21, 0.035))
    c = g.mix(a["cav"].step(0.53, 0.72) * 0.45, c, (0.85, 0.36, 0.12))
    c, m = _dirt(g, P, a, c)
    h = g.noise(P, 0.0022, 2) * 0.0011 + g.noise(P, 0.02, 4) * 0.0022
    return c, 0.74 + 0.14 * m, 0.0, None, h


def navy(g, P, F, a):
    c = g.mix(g.noise(P, 0.1, 5), (0.018, 0.022, 0.038), (0.05, 0.058, 0.085))
    c, m = _dirt(g, P, a, c, 0.8)
    return c, 0.8, 0.0, None, g.noise(P, 0.0022, 2) * 0.0011 + g.noise(P, 0.02, 4) * 0.002


def strip(g, P, F, a):
    """Reflective tape: silver between lime edges."""
    wear = g.noise(P, 0.025, 5, 0.65, seed=2).step(0.56, 0.66)
    c = g.mix(wear, (0.56, 0.58, 0.55), (0.24, 0.20, 0.13))
    c, m = _dirt(g, P, a, c, 0.75)
    return c, 0.34 + 0.4 * wear, 0.0, None, g.cells(P, 0.004) * 0.0004 + wear * -0.0005


def leather(g, P, F, a):
    n = g.noise(P, 0.05, 5)
    c = g.mix(n, (0.02, 0.014, 0.011), (0.075, 0.047, 0.032))
    c = g.mix(a["cav"].step(0.55, 0.75) * 0.6, c, (0.17, 0.115, 0.075))
    c, m = _dirt(g, P, a, c, 0.7)
    return c, 0.5 + 0.2 * n, 0.0, None, g.cells(P, 0.006, "DISTANCE_TO_EDGE").step(0.0, 0.2) * 0.0007 + n * 0.002


def shellhat(g, P, F, a):
    """Yellow helmet paint, chipped to grey fibre."""
    chip = (g.noise(P, 0.035, 6, 0.68, seed=3) + a["cav"].step(0.55, 0.8) * 0.16).step(0.63, 0.66)
    scr = g.veins(F, 0.03, 0.01, 1, 4)
    c = g.mix(g.noise(P, 0.09, 4), (0.62, 0.33, 0.012), (0.78, 0.47, 0.03))
    c = g.mix(chip.max(scr * 0.7), c, (0.16, 0.15, 0.13))
    c, m = _dirt(g, P, a, c, 0.9)
    return c, 0.33 + 0.35 * chip + 0.2 * m, 0.0, None, chip * -0.0009 - scr * 0.0004


def metal(g, P, F, a):
    rust = g.noise(P, 0.025, 6, 0.65, seed=5).step(0.48, 0.62)
    c = g.mix(rust, (0.34, 0.33, 0.31), (0.20, 0.075, 0.03))
    return c, 0.32 + 0.45 * rust, g.mix(rust, 0.95, 0.1), None, rust * 0.0006


def glass(g, P, F, a):
    crack = g.cells(P, 0.013, "DISTANCE_TO_EDGE").step(0.05, 0.0)
    c = g.mix(crack, (0.11, 0.13, 0.12), (0.5, 0.52, 0.48))
    return c, 0.08 + 0.5 * crack, 0.0, None, crack * -0.0009


def hair(g, P, F, a):
    n = g.noise(F, 0.0022, 3)
    return g.mix(n, (0.012, 0.008, 0.006), (0.075, 0.045, 0.03)), 0.42, 0.0, None, n * 0.0028


LOOKS = {f.__name__: f for f in (flesh, chitin, bone, amber, eye, gum, skin, cloth, navy, strip,
                                 leather, shellhat, metal, glass, hair, tooth, eyeball)}


def material(name, mats, emit_strength=1.6):
    """High-poly material; ['preview', 'albedo', 'orm', 'emit'] outputs are switched by use()."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    g = Graph(t)
    P, F = g.attr("opos", True), g.attr("fpos", True)
    a = {k: g.attr(k) for k in ("cav", "blood", "grime", "glow")}
    a["cav"] = a["cav"] + (g.noise(P, 0.012, 3) - 0.5) * 0.12
    total, col, rgh, met, emi, hei = None, None, 0, 0, None, 0
    jit = (g.noise(P, 0.008, 4) - 0.5) * 0.7
    for name_ in mats:
        c, r, me, e, h = LOOKS[name_](g, P, F, a)
        w = g.attr("w_" + name_)
        if col is None:
            total, col, rgh, met = w, c, r if isinstance(r, S) else S(g, r), me if isinstance(me, S) else S(g, me)
            hei = h if h is not None else S(g, 0.0)
            emi = g.tint(e[0], e[1]) if e else g.mix(0.0, (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))
            continue
        # Noise breaks up the seams between materials.
        edge = (w + jit * w * (1.0 - w) * 4).step(0.3, 0.7)
        col, rgh, met = g.mix(edge, col, c), g.mix(edge, rgh, r), g.mix(edge, met, me)
        hei = g.mix(edge, hei, h if h is not None else 0.0)
        emi = g.mix(edge, emi, g.tint(e[0], e[1]) if e else (0.0, 0.0, 0.0))
    # Blood over everything, glossy and dark where thick.
    bn = g.noise(P, 0.03, 6, 0.65, seed=20)
    b = (a["blood"] + (bn - 0.5) * 1.1 * a["blood"].step(0.0, 0.3)).step(0.38, 0.6)
    col = g.mix(b * 0.93, col, g.mix(bn.step(0.35, 0.65), (0.05, 0.003, 0.005), (0.19, 0.012, 0.012)))
    rgh = g.mix(b, rgh, 0.16 + 0.2 * bn)
    hei = hei + b * 0.0011
    emi = g.tint(emi, 1.0 - b * 0.8)
    crease = a["cav"].step(0.18, 0.5)
    col = g.tint(col, 0.45 + 0.55 * crease)

    n = t.nodes
    bump = n.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 1.0
    bump.inputs["Distance"].default_value = 1.0
    g.put(bump.inputs["Height"], hei)
    pr = n.new("ShaderNodeBsdfPrincipled")
    g.put(pr.inputs["Base Color"], col)
    g.put(pr.inputs["Roughness"], rgh.clamp())
    g.put(pr.inputs["Metallic"], met)
    g.put(pr.inputs["Emission Color"], emi)
    pr.inputs["Emission Strength"].default_value = emit_strength
    t.links.new(bump.outputs[0], pr.inputs["Normal"])
    comb = n.new("ShaderNodeCombineColor")
    g.put(comb.inputs[0], 0.25 + 0.75 * crease)
    g.put(comb.inputs[1], rgh.clamp())
    g.put(comb.inputs[2], met)
    out = n.new("ShaderNodeOutputMaterial")
    m["_"] = 0
    ports = {"preview": pr.outputs[0]}
    for key, sock in (("albedo", col.v), ("orm", comb.outputs[0]), ("emit", emi.v)):
        em = n.new("ShaderNodeEmission")
        t.links.new(sock, em.inputs[0])
        ports[key] = em.outputs[0]
    for k, s in ports.items():
        s.node.label = k
    t.links.new(pr.outputs[0], out.inputs[0])
    return m


def use(mat, key):
    """Send one of the material's channels to the output."""
    t = mat.node_tree
    out = next(n for n in t.nodes if n.type == "OUTPUT_MATERIAL")
    src = next(n for n in t.nodes if n.label == key)
    t.links.new(src.outputs[0], out.inputs[0])
