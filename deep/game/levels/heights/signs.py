"""Every word painted in the Heights. `python signs.py` draws the two atlases; layouts place entries by key with sign()."""
import math
from pathlib import Path

import numpy as np

from palette import M
from solids import yaw_matrix

HERE = Path(__file__).resolve().parent
FONTS = Path.home() / ".cache/heights/fonts"
CREAM, WHITE, CORAL, RED, MINT, JADE, BUTTER, SKY, NAVY, INK, PINK, GREEN, ORANGE = "fff3d4 fffdf6 ff5f4e d9211e 9be8c8 12876b ffd23f 58bdf2 1c3b7c 22162e ff7fb0 2c8f3a ff8420".split()

# key: (width m, height m, atlas, face, letters, border, lines). A line is (text, share of the height, font, colour or None).
S = {}


def add(key, w, h, face, ink, border, *lines, atlas="signs", shape="board"):
    S[key] = dict(w=w, h=h, face=face, ink=ink, border=border, lines=lines, atlas=atlas, shape=shape)


# Fascias
add("welcome", 8.0, 1.35, CORAL, WHITE, BUTTER, ("HALDEN HEIGHTS", 0.62, "Shrikhand"), ("where the sun always shines, eight till six", 0.24, "Lobster", CREAM))
add("way_out", 4.2, 0.8, NAVY, WHITE, BUTTER, ("REST PERIOD OVER", 0.5, "Limelight"), ("Please resume work", 0.3, "Lobster", BUTTER))
add("arcade", 13.0, 2.3, "7c1fa0", BUTTER, PINK, ("AMUSEMENTS", 0.86, "Chango"))
add("arcade_sub", 6.0, 0.7, INK, "41ffb0", PINK, ("everything here is a game", 0.7, "Lobster"))
add("rock_shop", 6.0, 0.95, PINK, WHITE, RED, ("THE ROCK SHOP", 0.8, "RammettoOne"))
add("photo", 5.2, 0.95, SKY, WHITE, NAVY, ("SMILE! Photographs", 0.72, "Lobster"))
add("tea", 8.0, 0.95, MINT, "0d5f4c", WHITE, ("The Second Shift Tea Room", 0.72, "Lobster"))
add("floats", 5.6, 0.8, BUTTER, RED, RED, ("PARADE FLOATS", 0.55, "Rye"), ("keep clear when jingling", 0.28, "Lobster", INK))
add("cable", 9.0, 1.2, NAVY, BUTTER, CORAL, ("CABLE CAR", 0.62, "Limelight"), ("For the Workings, board at the Kettle.", 0.26, "Lobster", WHITE))
add("golf", 5.0, 1.1, GREEN, BUTTER, WHITE, ("NINE HOLES", 0.6, "RammettoOne"), ("(ten since the subsidence)", 0.26, "Lobster", WHITE))
add("village", 4.6, 0.75, RED, WHITE, BUTTER, ("THE MODEL VILLAGE", 0.52, "Rye"), ("everyone is home", 0.3, "Lobster", BUTTER))
add("club", 3.4, 0.6, CREAM, GREEN, GREEN, ("THE CLUBHOUSE", 0.7, "Rye"))
add("lake", 5.0, 0.9, SKY, WHITE, CORAL, ("BOATING LAKE", 0.7, "Shrikhand"))
add("love", 7.0, 1.3, RED, WHITE, PINK, ("Tunnel of Love", 0.66, "Lobster"), ("LIGHTS WILL BE DIMMED", 0.2, "BowlbyOneSC", BUTTER))
add("wheel", 4.6, 0.9, BUTTER, RED, CORAL, ("THE BIG WHEEL", 0.72, "Chango"))
add("dodgems", 9.0, 1.0, RED, WHITE, BUTTER, ("DODGEMS", 0.82, "Chango"))
add("carousel", 4.0, 0.6, CORAL, WHITE, BUTTER, ("The Galloping Pit Ponies", 0.7, "Lobster"))
add("helter", 3.6, 0.8, WHITE, RED, SKY, ("HELTER-SKELTER", 0.66, "BowlbyOneSC"))
add("gallery", 9.0, 0.95, INK, BUTTER, RED, ("SHOOT DUCKS, WIN A TOKEN", 0.7, "Rye"))
add("prizes", 5.0, 0.7, RED, WHITE, BUTTER, ("PRIZES", 0.8, "Shrikhand"))
add("strength", 1.7, 0.8, RED, BUTTER, WHITE, ("TEST YOUR", 0.38, "Rye"), ("STRENGTH", 0.5, "Rye"))
add("icecream", 3.0, 0.6, PINK, WHITE, WHITE, ("ICE CREAM", 0.8, "Shrikhand"))
add("crescent", 4.6, 0.8, MINT, NAVY, WHITE, ("Haldie Crescent", 0.55, "Lobster"), ("SHOW HOMES  PLEASE WIPE FEET", 0.24, "BowlbyOneSC", CORAL))
add("committee", 3.4, 0.55, CREAM, NAVY, NAVY, ("RESIDENTS' COMMITTEE", 0.6, "BowlbyOneSC"))
add("sky_control", 3.0, 0.6, SKY, NAVY, WHITE, ("SKY CONTROL", 0.75, "BowlbyOneSC"))
add("tickets", 2.0, 0.42, RED, WHITE, BUTTER, ("TICKETS", 0.8, "Rye"))
add("jetty", 3.2, 0.55, WHITE, NAVY, SKY, ("SWANS THIS WAY", 0.7, "BowlbyOneSC"))
# Small boards
add("hours", 1.5, 1.0, WHITE, NAVY, NAVY, ("DAYLIGHT", 0.24, "BowlbyOneSC"), ("Sunrise 08:00", 0.18, "CaveatBrush"), ("Sunset 18:00", 0.18, "CaveatBrush"), ("(Sundays by arrangement)", 0.13, "CaveatBrush"))
add("no_running", 1.5, 0.9, WHITE, RED, RED, ("NO RUNNING", 0.34, "BowlbyOneSC"), ("unless advised", 0.22, "Lobster", NAVY))
add("tide", 1.6, 0.8, SKY, WHITE, NAVY, ("HIGH TIDE", 0.34, "BowlbyOneSC"), ("Tuesday, when Alf fills it", 0.2, "CaveatBrush"))
add("gulls", 1.5, 0.8, BUTTER, INK, RED, ("DO NOT FEED THE GULLS", 0.28, "BowlbyOneSC"), ("They are a gramophone", 0.22, "CaveatBrush"))
add("height", 1.1, 1.0, WHITE, RED, CORAL, ("YOU MUST BE", 0.17, "BowlbyOneSC"), ("THIS TALL", 0.27, "Chango", CORAL), ("TO RIDE", 0.17, "BowlbyOneSC"), ("Hair does not count", 0.12, "CaveatBrush", NAVY))
add("height_far", 1.1, 0.42, BUTTER, NAVY, CORAL, ("BIG WHEEL: FAR END", 0.34, "BowlbyOneSC"), ("Measure here. Save the walk.", 0.3, "CaveatBrush", RED))
add("restart", 1.7, 0.8, WHITE, RED, RED, ("IF WHEEL STOPS", 0.28, "BowlbyOneSC"), ("pull lever. Stay by it.", 0.22, "CaveatBrush", NAVY), ("It likes company.", 0.2, "CaveatBrush", NAVY))
add("lost", 1.6, 0.9, CREAM, NAVY, CORAL, ("LOST PROPERTY", 0.28, "BowlbyOneSC"), ("1 glove. 1 hat. 1 leg", 0.2, "CaveatBrush"), ("(wooden) (we hope)", 0.18, "CaveatBrush"))
add("staff", 1.2, 0.5, NAVY, WHITE, WHITE, ("STAFF ONLY", 0.55, "BowlbyOneSC"))
add("sky_door", 1.4, 0.6, "bfe6fb", "8fc8ea", "a9d8f3", ("this is not a door", 0.5, "CaveatBrush"))
add("deckchairs", 1.7, 0.9, WHITE, CORAL, CORAL, ("DECKCHAIRS", 0.3, "BowlbyOneSC"), ("Free to staff. Please", 0.19, "CaveatBrush", NAVY), ("report any that move", 0.19, "CaveatBrush", NAVY))
add("to_village", 1.6, 0.8, WHITE, CORAL, GREEN, ("TOKEN AT THE", 0.3, "BowlbyOneSC"), ("MODEL VILLAGE", 0.38, "Chango", GREEN))
add("mercy", 1.8, 0.9, WHITE, GREEN, GREEN, ("EIGHT STROKES MAXIMUM", 0.24, "BowlbyOneSC"), ("After that we both know", 0.2, "CaveatBrush", NAVY), ("how you feel", 0.2, "CaveatBrush", NAVY))
add("waive", 1.8, 1.1, WHITE, GREEN, GREEN, ("INCIDENT RULE", 0.22, "BowlbyOneSC"), ("In the event of an incident", 0.16, "CaveatBrush", NAVY), ("play all nine holes.", 0.16, "CaveatBrush", NAVY), ("Then report it.", 0.16, "CaveatBrush", NAVY))
add("cable_shut", 1.9, 1.2, NAVY, WHITE, BUTTER, ("CABLE CAR", 0.3, "Limelight", BUTTER), ("Board downstairs", 0.21, "Lobster"), ("at the Kettle", 0.21, "Lobster"))
add("no_exit", 1.1, 0.95, WHITE, RED, RED, ("NO EXIT", 0.32, "BowlbyOneSC"), ("UNTIL THE PARADE", 0.16, "BowlbyOneSC", NAVY), ("IS OVER", 0.2, "BowlbyOneSC", NAVY))
add("swan_rules", 1.8, 1.1, WHITE, NAVY, SKY, ("SWAN PASSENGERS", 0.2, "BowlbyOneSC", CORAL), ("Keep arms inside the swan.", 0.16, "CaveatBrush"), ("Whisper in the tunnel.", 0.16, "CaveatBrush"), ("The swans can hear you.", 0.16, "CaveatBrush"))
add("rinkpower", 1.3, 0.6, BUTTER, INK, INK, ("FLOOR POWER", 0.36, "BowlbyOneSC"), ("Feet off, please", 0.28, "CaveatBrush"))
add("fireworks", 1.2, 0.6, RED, BUTTER, BUTTER, ("FIREWORKS", 0.42, "Rye"), ("SAVE FOR PARADE", 0.22, "BowlbyOneSC", WHITE))
add("beach", 1.6, 0.8, WHITE, SKY, CORAL, ("BEACH", 0.38, "Shrikhand"), ("Sand counted nightly", 0.22, "CaveatBrush", NAVY))
add("lifeguard", 1.6, 0.8, RED, WHITE, WHITE, ("LIFEGUARD", 0.4, "BowlbyOneSC"), ("back in five minutes", 0.24, "CaveatBrush"))
add("piano", 1.1, 0.5, CREAM, INK, CORAL, ("PLEASE PLAY", 0.4, "Limelight"), ("not after six", 0.28, "CaveatBrush"))
add("menu_ice", 1.1, 1.6, INK, WHITE, "a5713a", ("FLAVOURS", 0.13, "Limelight", BUTTER), ("Pea", 0.1, "CaveatBrush"), ("Pea Ripple", 0.1, "CaveatBrush"), ("Vanilla (pea)", 0.1, "CaveatBrush"), ("Ninety-Nine: one flake,", 0.085, "CaveatBrush"), ("ninety-eight peas", 0.085, "CaveatBrush"))
add("menu_tea", 1.5, 1.8, INK, WHITE, "a5713a", ("TODAY", 0.11, "Limelight", BUTTER), ("Tea", 0.09, "CaveatBrush"), ("Stronger tea", 0.09, "CaveatBrush"), ("Tea for people who drill", 0.08, "CaveatBrush"), ("Scone, historic", 0.09, "CaveatBrush"), ("Soup of the day: Tuesday", 0.08, "CaveatBrush"), ("Cake: ask Olwen. Bravely.", 0.08, "CaveatBrush", PINK))
add("scores", 2.0, 1.5, INK, WHITE, BUTTER, ("GALLERY CHAMPIONS", 0.13, "Rye", BUTTER), ("1  K. Sparrow   410", 0.12, "CaveatBrush"), ("2  O. Pike   400", 0.12, "CaveatBrush"), ("3  O. Pike (left hand)   380", 0.11, "CaveatBrush"), ("4  C. Lamb   10", 0.12, "CaveatBrush"))
add("fill1", 0.8, 0.34, "cfe9f5", "4a6f87", "cfe9f5", ("FILLED 2 MAR", 0.6, "CaveatBrush"))
add("fill2", 0.8, 0.34, "c3e4f3", "4a6f87", "c3e4f3", ("FILLED AGAIN 14 APR", 0.5, "CaveatBrush"))
add("fill3", 0.8, 0.34, "b9def0", "4a6f87", "b9def0", ("AGAIN 9 JUN", 0.6, "CaveatBrush"))
add("fill4", 0.9, 0.34, "aed8ee", "4a6f87", "aed8ee", ("1 AUG. WIDER. WHY", 0.5, "CaveatBrush"))
for i, t in enumerate(["ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE"]):
    names = ["An Easy Start", "The Dog's Leg", "The Haunted Mill", "The Heaves", "Mount Productivity", "The Small Mine", "Round the Light", "Mind the Water", "Into the Blue"]; par = [2, 3, 3, 3, 4, 3, 4, 4, 3]
    add(f"hole{i + 1}", 0.95, 0.75, WHITE, GREEN, CORAL if i % 2 else JADE, (t, 0.3, "Chango"), (names[i], 0.2, "Lobster", NAVY), (f"par {par[i]}", 0.17, "CaveatBrush", CORAL))
# Stalls: an atlas of their own
_s = dict(atlas="stalls")
add("s_floss", 2.7, 0.5, PINK, WHITE, WHITE, ("CANDY FLOSS", 0.72, "Shrikhand"), **_s)
add("s_ducks", 2.7, 0.5, SKY, WHITE, BUTTER, ("HOOK A DUCK", 0.7, "Chango"), **_s)
add("s_coconut", 2.7, 0.5, GREEN, BUTTER, WHITE, ("COCONUTS (GLUED)", 0.62, "Rye"), **_s)
add("s_hats", 2.7, 0.5, BUTTER, RED, CORAL, ("HATS & BUCKETS", 0.66, "RammettoOne"), **_s)
add("s_hoopla", 2.7, 0.5, RED, BUTTER, WHITE, ("HOOPLA", 0.76, "Rye"), **_s)
add("s_whelks", 2.7, 0.5, NAVY, WHITE, SKY, ("WHELKS, TINNED", 0.66, "Limelight"), **_s)
add("s_toffee", 2.7, 0.5, "7a1f1a", BUTTER, RED, ("TOFFEE APPLES", 0.7, "Lobster"), **_s)
add("s_news", 2.7, 0.5, CREAM, INK, RED, ("YESTERDAY'S NEWS", 0.62, "Limelight"), **_s)
add("s_fortune", 2.7, 0.5, "4a1f7c", BUTTER, PINK, ("MADAME HALDEN SEES", 0.6, "Lobster"), **_s)
add("s_balloon", 2.7, 0.5, MINT, RED, WHITE, ("BALLOONS", 0.74, "Chango"), **_s)
add("tram", 3.0, 0.42, INK, BUTTER, BUTTER, ("THE FRONT, AND BACK", 0.66, "BowlbyOneSC"), **_s)
add("tram_side", 5.0, 0.4, RED, BUTTER, BUTTER, ("HALDEN HEIGHTS TRAMWAY", 0.62, "Rye"), **_s)
add("puppet", 2.2, 0.5, RED, WHITE, BUTTER, ("MR HALDIE'S PUPPETS", 0.54, "Rye"), **_s)
add("change", 1.9, 0.42, INK, "41ffb0", PINK, ("CHANGE", 0.78, "Chango"), **_s)
add("claw", 0.8, 0.3, RED, BUTTER, WHITE, ("ALMOST!", 0.72, "Chango"), **_s)
for _k, (_t, _f, _i) in enumerate((("DRILL!", RED, BUTTER), ("LUNCH", JADE, WHITE), ("SHIFT CHANGE", NAVY, PINK), ("ORE DEAR", ORANGE, INK), ("QUEUE", "4a1f7c", "41ffb0"), ("LIFT", SKY, NAVY))):
    add(f"cab{_k}", 0.72, 0.24, _f, _i, _i, (_t, 0.62, "Chango"), **_s)
add("price1", 0.7, 0.45, WHITE, RED, RED, ("3 goes", 0.4, "CaveatBrush"), ("1 regret", 0.34, "CaveatBrush", NAVY), **_s)
add("price2", 0.7, 0.45, BUTTER, INK, RED, ("Free*", 0.42, "CaveatBrush"), ("*from wages", 0.28, "CaveatBrush", RED), **_s)
add("price3", 0.7, 0.45, WHITE, NAVY, SKY, ("Fresh", 0.4, "CaveatBrush"), ("(in spirit)", 0.32, "CaveatBrush", CORAL), **_s)
add("photo_board", 1.9, 0.3, CREAM, RED, RED, ("ME ON MY HOLIDAYS", 0.66, "Lobster"), **_s)
add("huts", 1.5, 0.3, WHITE, NAVY, SKY, ("Dun Drillin", 0.7, "Lobster"), **_s)
add("huts2", 1.5, 0.3, WHITE, CORAL, CORAL, ("Seam View", 0.7, "Lobster"), **_s)
add("huts3", 1.5, 0.3, WHITE, JADE, BUTTER, ("Costa Halden", 0.7, "Lobster"), **_s)
add("p_hiring", 1.2, 1.7, MINT, NAVY, WHITE, ("SWIM", 0.17, "Shrikhand", RED), ("", 0.48, "Lobster"), ("The water is safe.", 0.08, "Lobster"), ("The other water is not.", 0.075, "CaveatBrush"), atlas="stalls", shape="swan")
add("p_tea", 1.2, 1.7, BUTTER, INK, RED, ("TEA IS A MEAL", 0.11, "Chango", RED), ("", 0.5, "Lobster"), ("Three meals a day.", 0.08, "Lobster"), ("Four on Sundays.", 0.08, "Lobster"), atlas="stalls", shape="sun")
# Posters and larger pictures: drawn below
add("p_haldie", 1.2, 1.7, "8fe0ff", WHITE, CORAL, ("DIG IN!", 0.16, "Chango", RED), ("", 0.52, "Lobster"), ("Haldie says: a rested miner", 0.075, "Lobster", NAVY), ("is a deeper miner", 0.075, "Lobster", NAVY), atlas="posters", shape="haldie")
add("p_sun", 1.2, 1.7, "ff9a4e", WHITE, BUTTER, ("GET SOME SUN", 0.12, "Shrikhand"), ("", 0.52, "Lobster"), ("It is on a rail.", 0.08, "Lobster"), ("Mind the rail.", 0.08, "Lobster"), atlas="posters", shape="sun")
add("p_home", 1.2, 1.7, "ffd1dc", NAVY, MINT, ("WHY LEAVE?", 0.13, "Limelight", RED), ("", 0.52, "Lobster"), ("Your home. Your street.", 0.075, "Lobster"), ("Your sky, two coats.", 0.075, "Lobster"), atlas="posters", shape="home")
add("p_wheel", 1.2, 1.7, "3a2a78", BUTTER, CORAL, ("SEE THE MINE", 0.11, "BowlbyOneSC"), ("", 0.54, "Lobster"), ("from a place where", 0.075, "Lobster", WHITE), ("you cannot see the mine", 0.075, "Lobster", WHITE), atlas="posters", shape="wheel")
add("p_swan", 1.2, 1.7, "2bb7c9", WHITE, WHITE, ("Romance", 0.16, "Lobster"), ("", 0.52, "Lobster"), ("Couples: Tue & Thu", 0.075, "BowlbyOneSC"), ("Others: also welcome", 0.07, "CaveatBrush"), atlas="posters", shape="swan")
add("p_parade", 1.2, 1.7, "e2231f", BUTTER, BUTTER, ("THE PARADE", 0.13, "Rye"), ("", 0.5, "Lobster"), ("Daily at five", 0.09, "Lobster", WHITE), ("Attendance is a pleasure", 0.065, "BowlbyOneSC", WHITE), ("and compulsory", 0.06, "CaveatBrush", WHITE), atlas="posters", shape="haldie")
add("postcards", 3.2, 1.9, CREAM, NAVY, CORAL, ("WISH YOU WERE HERE", 0.12, "Shrikhand", CORAL), ("", 0.64, "Lobster"), ("(You are)", 0.11, "CaveatBrush"), atlas="posters", shape="cards")
add("map", 2.4, 1.7, CREAM, NAVY, JADE, ("YOU ARE HERE", 0.12, "BowlbyOneSC", RED), ("", 0.7, "Lobster"), ("and why not", 0.08, "Lobster"), atlas="posters", shape="map")
add("notice", 1.0, 1.4, WHITE, NAVY, WHITE, ("NOTICE", 0.13, "BowlbyOneSC", RED), ("The sun stuck at 5 again.", 0.075, "CaveatBrush"), ("Do not hit it with the pole.", 0.075, "CaveatBrush"), ("The pole is for the clouds.", 0.075, "CaveatBrush"), ("", 0.08, "CaveatBrush"), ("Sky crack: same place,", 0.075, "CaveatBrush"), ("same shape. Use more filler.", 0.075, "CaveatBrush"), ("C. Lamb, Welfare", 0.075, "Lobster", CORAL), atlas="posters", shape="paper")
add("minutes", 1.0, 1.4, WHITE, NAVY, WHITE, ("COMMITTEE MINUTES", 0.085, "BowlbyOneSC"), ("1. Apologies: everyone.", 0.07, "CaveatBrush"), ("2. Hedge at No. 2 is paint.", 0.07, "CaveatBrush"), ("   Complaint upheld.", 0.07, "CaveatBrush"), ("3. Neighbours very quiet.", 0.07, "CaveatBrush"), ("   Letter of thanks sent.", 0.07, "CaveatBrush"), ("4. Neighbours are cardboard.", 0.07, "CaveatBrush"), ("   Letter withdrawn.", 0.07, "CaveatBrush"), atlas="posters", shape="paper")
add("glass", 1.6, 1.0, SKY, WHITE, NAVY, ("BREEZE", 0.3, "Shrikhand"), ("Supplied by ventilation", 0.18, "Lobster"), atlas="posters", shape="board")
SIZE = {"fascias": (2048, 2048), "signs": (2048, 2048), "posters": (2048, 2048), "stalls": (2048, 2048)}



def ppm(s):
    return 330 if s["atlas"] == "posters" else (118 if s["w"] > 4 else (190 if s["w"] > 2.2 else 265))


def pack():
    """Shelves, tallest first. Fills in each sign's pixel box."""
    for atlas, (W, H) in SIZE.items():
        x = y = row = 0
        for key, s in sorted(((k, s) for k, s in S.items() if s["atlas"] == atlas), key=lambda q: (-round(q[1]["h"] * ppm(q[1])), q[0])):
            w, h = round(s["w"] * ppm(s)), round(s["h"] * ppm(s))
            if x + w + 8 > W:
                x, y, row = 0, y + row + 8, 0
            s["px"] = (x + 4, y + 4, w, h); x += w + 8; row = max(row, h)
        assert y + row <= H, f"{atlas} is full: {y + row}"
        S["_" + atlas] = dict(atlas="", used=y + row)
    for k in [k for k in S if k[0] == "_"]:
        S.pop(k)


for s_ in S.values():
    if s_["atlas"] == "signs" and s_["w"] > 2.2:
        s_["atlas"] = "fascias"
pack()


def sign(m, key, pos, yaw=180, scale=1.0, lit=False, back=None):
    """Hang a sign with its middle at pos. yaw 180 faces south (+z), 0 north, 90 west, -90 east."""
    s = S[key]; W, H = SIZE[s["atlas"]]; x, y, w, h = s["px"]
    m.quad(M(s["atlas"] + ("_lit" if lit else "")), s["w"] * scale, s["h"] * scale, pos, yaw_matrix(yaw), uv=(x / W, y / H, (x + w) / W, (y + h) / H))
    if back:
        r = yaw_matrix(yaw); m.box(M(back), (s["w"] * scale + 0.1, s["h"] * scale + 0.1, 0.06), np.asarray(pos, float) + r @ np.array([0, 0, 0.036]), r)


def draw():
    from PIL import Image, ImageDraw, ImageFont
    import art
    files = {p.stem.split("-")[0].lower(): p for p in FONTS.glob("*.ttf")}
    col = lambda h: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
    for atlas, size in SIZE.items():
        sheet = Image.new("RGBA", size, (0, 0, 0, 0)); rng = np.random.default_rng(3)
        for key, s in S.items():
            if s["atlas"] != atlas:
                continue
            x, y, w, h = s["px"]; k = 2; im = Image.new("RGBA", (w * k, h * k), (0, 0, 0, 0)); d = ImageDraw.Draw(im); b = max(4, int(min(w, h) * k * 0.05)); r = int(min(w, h) * k * (0.02 if s["shape"] == "paper" else 0.16))
            d.rounded_rectangle((0, 0, w * k - 1, h * k - 1), r, fill=col(s["border"])); d.rounded_rectangle((b, b, w * k - 1 - b, h * k - 1 - b), max(r - b, 1), fill=col(s["face"]))
            if s["shape"] == "board" and min(w, h) > 90 and s["border"] != s["face"]:
                d.rounded_rectangle((b * 1.7, b * 1.7, w * k - 1 - b * 1.7, h * k - 1 - b * 1.7), max(r - b, 1), outline=col(s["border"]), width=max(2, b // 5))
            total = sum(l[1] for l in s["lines"]); free = max(1 - total, 0) / (len(s["lines"]) + 1); at = free if s["shape"] != "paper" else 0.06
            for line in s["lines"]:
                text, share, font = line[:3]; ink = line[3] if len(line) > 3 else s["ink"]; top, room = (0, h * k) if s["shape"] == "paper" else (b * 1.5, h * k - b * 3); tall = share * room
                if text:
                    f = ImageFont.truetype(str(files[font.lower()]), int(tall)); q = f.getbbox(text); fit = min(1.0, (w * k - b * 5) / max(q[2] - q[0], 1), tall / max(q[3] - q[1], 1))
                    f = ImageFont.truetype(str(files[font.lower()]), max(8, int(tall * fit))); q = f.getbbox(text); tw, th = q[2] - q[0], q[3] - q[1]
                    px, py = (w * k - tw) / 2 - q[0], top + (at + share / 2) * room - th / 2 - q[1]
                    if s["shape"] == "paper":
                        px = b * 2.5 - q[0]
                    if tall > 60 and font not in ("CaveatBrush",):
                        o = max(2, int(tall * 0.05)); d.text((px + o, py + o), text, font=f, fill=(20, 12, 34, 110))
                    d.text((px, py), text, font=f, fill=col(ink))
                elif s["shape"] != "paper":
                    art.picture(im, s["shape"], (b * 1.6, top + at * room, w * k - b * 1.6, top + (at + share) * room))
                at += share + (free if s["shape"] != "paper" else 0.025)
            im = im.resize((w, h), Image.LANCZOS); a = np.asarray(im).astype(np.float32)
            n = rng.normal(0, 1, (h // 6 + 2, w // 6 + 2)); n = np.asarray(Image.fromarray(((n - n.min()) / np.ptp(n) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(np.float32) / 255
            a[..., :3] *= (0.95 + 0.07 * n)[..., None]; sheet.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)), (x, y))
        # Bleed colour into clear pixels, so distant mip levels have no dark fringe
        rgba = np.asarray(sheet).copy(); clear = rgba[..., 3] == 0; rgba[clear, :3] = (240, 225, 200)
        Image.fromarray(rgba).save(HERE / "textures" / f"{atlas}.webp", quality=88, method=6)
        print(atlas, size, (HERE / "textures" / f"{atlas}.webp").stat().st_size // 1024, "KB")


if __name__ == "__main__":
    draw()
