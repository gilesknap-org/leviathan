"""Posters, enamel signs, wayfinding, boards. Pictures are drawn by art.py and travel inside the glb as `own_*` materials."""
from fittings import *

ON_WALL = dict(origin="centre of the back, on the wall", ao=.2, budget=600)
POSTERS = {
    "deeper_together": "DEEPER, TOGETHER: three beaming miners in a shaft of light.",
    "pump_four": "HEAR A THUMP? IT'S ONLY PUMP FOUR! A smiling pump. Hang it wherever the thump is loudest.",
    "warm_walls": "WARM WALLS ARE HAPPY WALLS: geothermal comfort.",
    "red_amber": "RED AMBER: tomorrow's warmth, today. The product, as a jewel.",
    "report": "SAW SOMETHING ODD? Have a glass of water and a sit-down.",
    "tidy_shaft": "A TIDY SHAFT IS A HAPPY SHAFT.",
    "temple": "TEMPLE OF THE FIRST PEOPLE: Sunday tours under the pale arches. Level 2 clue.",
    "family": "41 OF US. ONE FAMILY.",
}


def paper(p, w, h, mat, seed):
    """Sheet with lifted corners and a slight buckle, taped or pinned."""
    g = p.rng
    nx, ny = 5, 7
    vs, uv, fs = [], [], []
    lift = [g.uniform(.0, .05) for _ in range(4)]
    for j in range(ny + 1):
        for i in range(nx + 1):
            s, t = i / nx, j / ny
            y = .004 + .004 * math.sin(s * 5 + seed) * math.sin(t * 6 + seed * 2)
            for k, (cs, ct) in enumerate(((0, 0), (1, 0), (0, 1), (1, 1))):
                y += lift[k] * max(0, 1 - math.hypot((s - cs) * 1.6, (t - ct) * 2.2) / .45) ** 2
            vs.append(((s - .5) * -w, y, (t - .5) * h)), uv.append((s, t))
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i
            fs += [(a, a + 1, a + nx + 2), (a, a + nx + 2, a + nx + 1)]
    p.mesh(vs, fs, mat, uv)
    p.mesh([V(*v) - V(0, .0012, 0) for v in vs], [f[::-1] for f in fs], SIGN)


for k, t in POSTERS.items():
    variant(f"poster_{k}", "props", t, lambda a, k=k: paper(a.part(), .6, .85, f"own_poster_{k}", len(k)), **ON_WALL)
variant("notice_geothermal", "props", "Typed survey notice: the walls are warm, that is ordinary, please do not listen to them. Level 1 clue.",
        lambda a: paper(a.part(), .3, .4, "own_notice_geothermal", 3), **ON_WALL)


def plate(a, name, w, h, post=False):
    """post: it stands on one, and is seen from behind."""
    p = a.part()
    p.box((0, .008, 0), (w, .016, h), STEEL, .004, skip="" if post else "y")
    # pillowed enamel face
    n = 3
    vs, uv, fs = [], [], []
    for j in range(n + 1):
        for i in range(n + 1):
            s, t = i / n, j / n
            vs.append((-(s - .5) * (w - .012), .0175 + .004 * (1 - (2 * s - 1) ** 2) * (1 - (2 * t - 1) ** 2), (t - .5) * (h - .012))), uv.append((s, t))
    for j in range(n):
        for i in range(n):
            q = j * (n + 1) + i
            fs.append((q, q + 1, q + n + 2, q + n + 1))
    p.mesh(vs, fs, f"own_sign_{name}", uv)
    for x in (-1, 1):
        for z in (-1, 1):
            p.rivet((x * (w / 2 - .028), .017, z * (h / 2 - .028)), (0, 1, 0), .009, seg=6)


for k, (w, h, t) in {
    "high_voltage": (.56, .42, "DANGER, HIGH VOLTAGE."), "open_shaft": (.56, .42, "DANGER, OPEN SHAFT, CLIP ON."), "no_flame": (.56, .42, "WARNING, GAS, NO NAKED FLAME."),
    "pressure": (.56, .42, "CAUTION, WALLS MAY MOVE. For places where they do."), "wet_floor": (.56, .42, "CAUTION, FLOOR WET ALWAYS."),
    "authorised": (.64, .48, "AUTHORISED STAFF ONLY. If you are lost, stay where you are. Somebody will come."),
    "days": (.96, .72, "THIS STATION HAS WORKED 000 DAYS WITHOUT AN INCIDENT."),
    "station_nine": (2.4, .6, "STATION NINE, A HALDEN DEEP COMMUNITY. For the entrance."),
}.items():
    variant(f"sign_{k}", "props", t, lambda a, k=k, w=w, h=h: plate(a, k, w, h, k == "no_flame"), **ON_WALL)
for k in ("dormitories", "workshop", "service_tunnel", "shaft", "pump_hall", "infirmary"):
    variant(f"sign_way_{k}", "props", f"Wayfinding plate: {k.replace('_', ' ').upper()}. Butt a sign_arrow against either end (centres 0.98 m apart).",
            lambda a, k=k: plate(a, f"way_{k}", 1.6, .35), **{**ON_WALL, "sockets": "sign_arrow at x = +-0.98"})
variant("sign_arrow", "props", "Yellow arrow plate. Points to the viewer's left as built; roll it 180 degrees about Z for right, 90 for up or down.",
        lambda a: plate(a, "arrow", .35, .35), **ON_WALL)


@prop(origin="centre of the back, on the wall", ao=.2)
def noticeboard(a):
    """Cork board, 1.6 x 1 m: shift rota with a night shift going sick, a memo about Pump Four, a tide table that runs too fast."""
    p = a.part()
    p.quad((0, .012, 0), 1.6, 1.0, "own_noticeboard", (0, 1, 0))
    for z in (-.52, .52):
        p.box((0, .015, z), (1.7, .03, .05), TIMBER, .006, grain=0)
    for x in (-.825, .825):
        p.box((x, .015, 0), (.05, .03, 1.0), TIMBER, .006, grain=2)


@prop(origin="floor centre, face toward -Z", ao=.4)
def survey_post(a):
    """Shoreline or pit survey post, 1.25 m: banded stake, brass datum, orange paint ring. Use pairs to show that something has moved."""
    p = a.part()
    p.box((0, 0, .6), (.07, .07, 1.2), TIMBER, .008, grain=2, tess=(0, 0, .3)), p.box((0, 0, 1.21), (.082, .082, .05), STEEL, .01)
    for z in (.85, 1.03):
        p.box((0, 0, z), (.074, .074, .08), PRED, .006)
    p.box((0, 0, .94), (.0735, .0735, .1), SIGN, .004)
    p.cyl((0, 0, 1.245), .02, .03, BRASS, seg=10, bevel=.006)
    with panel(p, (0, .0372, .62)):
        p.box((0, 0, .004), (.055, .16, .008), BRASS, .003)
        for i in range(5):
            p.box((-.012 + .004 * (i % 2), .055 - i * .025, .009), (.02 + .01 * (i % 2), .004, .003), RUB, 0)
    p.lathe([(.16, 0), (.15, .03), (.06, .07), (0, .075)], CON, seg=9, wear=.2)
    p.col((-.05, -.05, 0), (.05, .05, 1.25))
