"""This level's signs and chalk marks: tools/world/.tools/venv/bin/python game/levels/l2_workings/signs.py, then `run.sh import`
and materials.gd. Borrows the drawing functions of tools/world/textures.py."""
import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[2] / "tools/world"
OUT = HERE / "textures"
kit = {"__name__": "textures", "__file__": str(TOOLS / "textures.py")}
exec((TOOLS / "textures.py").read_text().split("\nfor g in sys.argv")[0], kit)
kit["OUT"] = OUT
plate, text, logo, decal, rough_text = (kit[k] for k in ("plate", "text", "logo", "decal", "rough_text"))
CREAM, TEAL, ORANGE, INK, RED, MUSTARD, HEAVY, BOLD, PLAIN = (kit[k] for k in ("CREAM", "TEAL", "ORANGE", "INK", "RED", "MUSTARD", "HEAVY", "BOLD", "PLAIN"))


def notice(name, head, lines, bg=CREAM, bar=TEAL, w=512, h=360, seed=1, ink=INK, size=0.105):
    def f(d, w, h):
        d.rectangle((0, 0, w, h * 0.27), fill=bar); text(d, (w / 2, h * 0.135), head, int(h * 0.2), CREAM, HEAVY, width=w * 0.92)
        for i, s in enumerate(lines):
            text(d, (w / 2, h * (0.27 + 0.73 * (i + 0.62) / (len(lines) + 0.25))), s, int(h * size * (1.0 if i < len(lines) - 1 else 0.9)), ink, BOLD if i == 0 else PLAIN, width=w * 0.9)
    plate(name, w, h, bg, f, seed)


def way(name, title, sub, bg, seed, small=0.17, ink=MUSTARD):
    def f(d, w, h):
        d.rectangle((12, 12, w - 12, h - 12), outline=CREAM, width=8); text(d, (w / 2, h * (0.4 if sub else 0.5)), title, int(h * 0.5), CREAM, HEAVY, width=w * 0.88); text(d, (w / 2, h * 0.78), sub, int(h * small), ink, BOLD, width=w * 0.86)
    plate(name, 768, 256, bg, f, seed)


def heat(name, deg, note, seed):
    def f(d, w, h):
        text(d, (w * 0.62, h * 0.13), "ROCK TEMPERATURE", int(h * 0.1), INK, HEAVY, width=w * 0.66); text(d, (w * 0.62, h * 0.45), f"{deg}\u00b0", int(h * 0.44), RED, HEAVY, width=w * 0.66)
        text(d, (w * 0.62, h * 0.76), note[0], int(h * 0.085), INK, PLAIN, width=w * 0.66); text(d, (w * 0.62, h * 0.88), note[1], int(h * 0.085), INK, PLAIN, width=w * 0.66)
        x = w * 0.14; top, low = h * 0.12, h * 0.8; k = (float(deg) - 15) / 25
        d.rounded_rectangle((x - 26, top, x + 26, low), 26, outline=INK, width=8); d.rectangle((x - 12, low - (low - top - 30) * k, x + 12, low), fill=RED); d.ellipse((x - 48, low - 30, x + 48, low + 66), fill=RED, outline=INK, width=8)
        for i in range(6):
            y = low - 30 - (low - top - 70) * i / 5; d.line((x + 34, y, x + 62, y), fill=INK, width=6)
    plate(name, 512, 400, CREAM, f, seed)


def temple(d, w, h):
    for i in range(7):
        k = 1 - i / 8.5; cx, y = w / 2, h * 0.76; r = w * 0.43 * k
        for s in (-1, 1):
            box = (cx - r, y - r * 1.35, cx + r, y + r * 1.35); a = (180, 262) if s < 0 else (278, 360)
            d.arc(box, *a, fill=tuple(int(c * (1 - 0.1 * i)) for c in CREAM), width=int(26 * k))
    text(d, (w / 2, h * 0.085), "THE FIRST PEOPLE'S", int(h * 0.075), CREAM, HEAVY, width=w * 0.88); text(d, (w / 2, h * 0.16), "TEMPLE", int(h * 0.1), MUSTARD, HEAVY)
    text(d, (w / 2, h * 0.84), "Carved by hand! Nobody knows whose.", int(h * 0.042), CREAM, BOLD, width=w * 0.9); text(d, (w / 2, h * 0.9), "Tours every second Sunday. Bring a jumper.", int(h * 0.034), CREAM, PLAIN, width=w * 0.9); logo(d, w / 2, h * 0.955, h * 0.02)


def main():
    way("w_workings", "THE WORKINGS", "MIND YOUR HEAD. MIND THE EDGE. MIND DUNMORE.", TEAL, 31)
    way("w_east", "EAST FACE", "AMBER PAYS DOUBLE. SWEAT IS FREE.", ORANGE, 32); way("w_timber", "TIMBER STORE", "KNOCK BEFORE YOU LEAN", (92, 64, 36), 33)
    way("w_sump", "THE SUMP", "WADERS ARE A PRIVILEGE", (40, 74, 92), 34); way("w_lift", "LIFT  ALL LEVELS", "MAXIMUM LOAD: 12 MEN OR 1 DUNMORE", INK, 35)
    notice("n_fuses", "LIFT OUT OF ORDER", ["Three fuses have been borrowed.", "East Face.  Timber Store.  Sump.", "Whoever has them, put them back.", "Dunmore"], bar=RED, seed=36)
    notice("n_drill", "RUNNING DRILL", ["Keep hands, hoses and", "Petrie well clear.", "It does not stop for lunch."], bg=MUSTARD, bar=INK, seed=37)
    notice("n_tank", "SETTLING TANK", ["Do not open the grating.", "Do not feed it.", "There is nothing in there."], bar=ORANGE, seed=38)
    notice("n_load", "SUSPENDED LOAD", ["Nine tonnes on a hook.", "Nobody stands under it twice."], bg=MUSTARD, bar=INK, h=300, seed=39, size=0.12)
    notice("n_measure", "TAPE MEASURES", ["Sign for your tape.", "They do NOT shrink.", "Stop asking."], bar=TEAL, seed=40)
    way("w_kettle", "THE KETTLE", "SOUP OR PASSENGERS. NOT BOTH.", ORANGE, 47)
    notice("n_skyline", "HALDEN HEIGHTS SKYLINE", ["We hope you enjoyed the ride.", "Please take your hats, bags", "and children with you."], bar=MUSTARD, seed=48)
    notice("n_nobody", "NOBODY IN HERE", ["Just wood.", "Please try somewhere else."], bar=TEAL, h=300, seed=49, size=0.12)
    way("w_pump4", "PUMP 4", "HALDEN DEEP", TEAL, 52)
    way("w_switch", "SWITCHYARD", "WHAT GOES IN MUST BE SORTED OUT.", TEAL, 50)
    way("w_fuse", "FUSE BOARD", "FIT ALL THREE HERE", ORANGE, 53, 0.25, CREAM); way("w_fuse_back", "FUSE BOARD", "", ORANGE, 54)
    notice("n_incline", "THIS IS AN INCLINE", ["It is not a siding.", "Whoever left these here,", "the Switchyard is that way.", "Dunmore"], bar=RED, seed=51)
    heat("t_24", "24.1", ("Cosy, isn't it?", "Normal for the depth."), 41); heat("t_29", "29.6", ("Normal for the depth.", "Shirts stay on."), 42); heat("t_33", "33.2", ("Normal for the depth.", "Drink water."), 43)
    heat("t_35", "35.4", ("Normal for the depth.", "Not that water."), 44); heat("t_37", "37.0", ("Hasn't moved in nine years.", "Gauge is probably stuck."), 45)
    plate("p_temple", 512, 720, (36, 62, 70), temple, 46, 0.5)
    pale = (0.74, 0.71, 0.66)
    decal("c_measure", rough_text((1024, 512), [(40, 30, 96, "Mon  4.0 m"), (40, 150, 96, "Wed  3.6"), (40, 270, 96, "Fri  3.0"), (560, 270, 96, "TAPE?!")], 62, 3), (0.75, 0.32, 0.06))
    decal("c_cut", rough_text((1024, 512), [(30, 60, 150, "CUT TO"), (30, 250, 150, "HERE  4 m")], 63, 4, HEAVY, 0.35), (0.85, 0.80, 0.70))
    decal("c_nine", rough_text((1024, 1024), [(50, 60, 84, "Pump 4: one every 9 sec"), (50, 200, 84, "same all night"), (50, 340, 84, "Orme stopped it Tues"), (50, 480, 84, "for the noise"), (50, 680, 120, "one every 9 sec")], 64, 1), pale)
    decal("c_sorry", rough_text((1024, 512), [(150, 150, 190, "SORRY")], 66, 3), pale)
    decal("c_dunmore", rough_text((1024, 512), [(40, 60, 120, "BACK TO WORK"), (40, 220, 120, "BACK TO WORK"), (40, 370, 120, "BACK TO WO")], 65, 4, HEAVY, 0.4), (0.30, 0.02, 0.02))
    settings = (TOOLS / "import_settings.py").read_text().replace('ROOT = Path(__file__).resolve().parents[2] / "game/world/textures"', f'ROOT = Path({str(OUT)!r})').replace("ROOT.parents[1]", "ROOT.parents[2]")
    exec(settings, {"__name__": "import_settings"})


main()
