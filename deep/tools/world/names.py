"""Name plates: what lies behind a door, in enamel, for every place people built.

The words are the Zones' titles, so signs, map and title card agree. A plate's picture is drawn when it is first asked for;
after a new one run `build.sh textures`, `build.sh materials` and then the level again.
In a text "<", ">", "^", "v" and "/" (up and to the right) are arrows and "|" is a dividing line: "< WASHROOM | DORMITORY A >".

`heads` is the way the reader is walking: n (-z), s, e (+x) or w. The plate hangs on the reader's side and faces them.

Everything is held (docs/FLOATING.md): brackets go in to the wall line, rods up into the ceiling, posts down into whatever ground there is.
"""
import re

from PIL import Image, ImageDraw, ImageFont

import solids
import textures as T

ARROWS = {"<": "\u2190", ">": "\u2192", "^": "\u2191", "v": "\u2193", "/": "\u2197"}
SANS = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
YAW = {"n": 180, "s": 0, "e": 90, "w": -90}
AWAY = {"n": (0, 1), "s": (0, -1), "e": (-1, 0), "w": (1, 0)}  # from the wall to the reader
COLOURS = {"teal": T.TEAL, "ink": T.INK, "red": T.RED, "orange": T.ORANGE, "blue": (30, 84, 150), "yellow": (206, 146, 16), "green": (32, 112, 58), "cream": T.CREAM, "wood": (74, 52, 34)}
HIGH = 144


def picture(text, colour="teal"):
    """Material name and width over height."""
    slug = re.sub(r"[^a-z0-9]+", "_", "".join({"<": " l ", ">": " r ", "^": " u ", "/": " ur ", "|": " or "}.get(c, c) for c in re.sub(r"(^|\s)v(\s|$)", " d ", text)).lower()).strip("_")
    name = f"name_{slug}" + ("" if colour == "teal" else "_" + colour)
    path = T.OUT / f"signs/{name}.webp"
    if not path.exists():
        dark = colour in ("yellow", "cream"); ink = T.INK if dark else T.CREAM; accent = T.INK if dark else T.MUSTARD
        k = HIGH * 2; letters, arrows = ImageFont.truetype(T.HEAVY, int(k * 0.62)), ImageFont.truetype(SANS, int(k * 0.62))
        parts = [(ARROWS[w], arrows, accent) if w in ARROWS else ("|", None, ink) if w == "|" else (w, letters, ink) for w in re.findall(r"(?<!\S)[<>^v/|](?!\S)|(?:(?!(?<!\S)[<>^v/|](?!\S)).)+", text) if w.strip()]
        parts = [(w.strip(), f, c) for w, f, c in parts]
        measure = ImageDraw.Draw(Image.new("RGB", (8, 8))); gap = k * 0.24
        wide = [k * 0.04 if f is None else measure.textlength(w, font=f) for w, f, _ in parts]
        W = (int((sum(wide) + gap * (len(parts) - 1) + k * 0.6) / 2) + 3) // 4 * 4
        def draw(d, w, h):
            d.rectangle((h * 0.05, h * 0.05, w - h * 0.05, h - h * 0.05), outline=ink, width=int(h * 0.03))
            x = (w - sum(wide) - gap * (len(parts) - 1)) / 2
            for (s, f, c), l in zip(parts, wide):
                if f is None:
                    d.rectangle((x, h * 0.05, x + l, h * 0.95), fill=c)
                else:
                    d.text((x, h * 0.5), s, font=f, fill=c, anchor="lm")
                x += l + gap
        T.plate(name, W, HIGH, COLOURS[colour], draw, seed=sum(map(ord, slug)) % 97, amount=0.28)
    with Image.open(path) as im:
        return name, im.width / im.height


def board(m, text, at, yaw, h=0.46, most=3.4, colour="teal", deep=0.03):
    """A plate and its steel back, `deep` thick, into a mesh; at is the middle of its face. Returns its width."""
    name, ratio = picture(text, colour)
    h = min(h, most / ratio); w = h * ratio; r = solids.yaw_matrix(yaw)
    m.quad(name, w, h, at, r); m.box("steel_dark", (w + 0.05, h + 0.05, deep), at + r @ (0, 0, deep / 2 + 0.002), r, bevel=0.005)
    return w, h


def over(L, text, x, z, heads, y=0.0, back=0.27, up=3.37, h=0.46, most=3.4, colour="teal", lamp=True, aside=0.0, deep=0.03, group=""):
    """On the wall above a door or opening whose wall line runs through (x, z). back: how far the wall stands in front of that line there.
    deep: how thick the box behind the plate is. Over a kit door hang a blank plate and conduits: back 0.33 and deep 0.09 take them in.
    group: solo_only or coop_only, where one player and two have it in different places."""
    ax, az = AWAY[heads]; yaw = YAW[heads]; r = solids.yaw_matrix(yaw); m = solids.Mesh()
    at = solids.np.array([x + ax * (back + 0.05), y + up, z + az * (back + 0.05)]) + r @ (aside, 0, 0)
    w, h = board(m, text, at, yaw, h, most, colour, deep)
    for s in (-0.4, 0.4):       # as far as the wall line, which is inside the wall however thick that is
        m.box("steel_dark", (0.05, 0.08, back + 0.04), at + r @ (s * w, 0, back / 2 + 0.03), r, bevel=0.0)
    if lamp:
        # A hood along the top edge with a strip burning under it
        m.box("steel_dark", (min(w, 1.6), 0.035, 0.17), at + r @ (0, h / 2 + 0.05, -0.05), r, bevel=0.006); m.box("lamp_glass", (min(w, 1.6) - 0.1, 0.022, 0.035), at + r @ (0, h / 2 + 0.024, -0.09), r, bevel=0.0)
    L.mesh(m, solid=False, name="Name", far=70, group=group)


def hung(L, text, x, z, heads, y=0.0, back_text="", up=2.76, h=0.34, most=2.0, ceiling=3.12, colour="teal"):
    """Hung across a corridor on two rods. back_text: what the other side says."""
    yaw = YAW[heads]; r = solids.yaw_matrix(yaw); m = solids.Mesh(); c = solids.np.array([x, y + up, z], float)
    wide = h_ = 0
    for t, turn, away in ((text, 0, 1), (back_text, 180, -1)):
        if t:
            w, hh = board(m, t, c + r @ (0, 0, -0.03 * away), yaw + turn, h, most, colour); wide, h_ = max(wide, w), max(h_, hh)
    low = h_ / 2
    for s in (-0.42, 0.42):
        a = c + r @ (s * wide, 0, 0); m.rod("steel_dark", a - (0, low, 0), (a[0], y + ceiling + 0.1, a[2]), 0.012, 6); m.box("steel_dark", (0.1, 0.03, 0.06), (a[0], y + ceiling, a[2]), r, bevel=0.0)
    L.mesh(m, solid=False, name="Name", far=60)


def ground(L, x, y, z, reach=2.5):
    """Height of the rock nearest to y, or y where there is none."""
    step = 0.05; g, _ = L.sample((x, y - reach, z), (2, int(2 * reach / step) + 1, 2), step)
    if g is None:
        return y
    c = g[0, :, 0]; hit = solids.np.nonzero((c[:-1] >= 0) & (c[1:] < 0))[0]
    return float(y - reach + min(hit, key=lambda k: abs(k * step - reach)) * step) if len(hit) else y


def post(L, text, x, y, z, yaw, back_text="", h=0.36, most=2.4, high=2.1, colour="teal", sink=0.3, material="steel_galv", solid=True):
    """On two posts, each driven `sink` into the ground under it and set in concrete there. yaw: the way the plate faces, 0 to the north. After the rock is laid out."""
    r = solids.yaw_matrix(yaw); m = solids.Mesh(); c = solids.np.array([x, y + high, z], float); wide = 0
    for t, turn, away in ((text, 0, 1), (back_text, 180, -1)):
        if t:
            w, hh = board(m, t, c + r @ (0, 0, -0.065 * away), yaw + turn, h, most, colour); wide = max(wide, w)
    legs, feet = solids.Mesh(), solids.Mesh()
    for s in (-0.36, 0.36):
        a = c + r @ (s * wide, 0, 0); g = min(y, ground(L, a[0], y, a[2])); low, top = g - sink, a[1] + h / 2
        legs.box(material, (0.1, top - low, 0.1), (a[0], (top + low) / 2, a[2]), r, bevel=0.0); feet.box("concrete", (0.34, sink + 0.14, 0.34), (a[0], g + (0.14 - sink) / 2, a[2]), r)
    L.mesh(m, solid=False, name="Name", far=70); L.mesh(legs, solid=solid, name="NamePost", far=70); L.mesh(feet, solid=solid, name="NameFoot", far=70)
