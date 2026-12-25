"""This level's Halden signs: tools/world/.tools/venv/bin/python game/levels/l4_fever/signs.py, then `run.sh import` and
materials.gd. Borrows the drawing functions of tools/world/textures.py, without running it."""
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[2] / "tools/world"
kit = {"__name__": "textures", "__file__": str(TOOLS / "textures.py")}
exec((TOOLS / "textures.py").read_text().split("\nfor g in sys.argv")[0], kit)
kit["OUT"] = HERE / "textures"
plate, text, logo = (kit[k] for k in ("plate", "text", "logo"))
CREAM, TEAL, ORANGE, INK, RED, MUSTARD, HEAVY, BOLD, PLAIN = (kit[k] for k in ("CREAM", "TEAL", "ORANGE", "INK", "RED", "MUSTARD", "HEAVY", "BOLD", "PLAIN"))

# name: headline, lines, ground, bar
NOTICES = dict(
    f_touch=("PLEASE DO NOT TOUCH THE PRODUCT", ["It may touch back.", "Gloves are in the blue bin."], CREAM, TEAL),
    f_warm=("GROWTH AREA", ["We are growing! So is this.", "Report anything new to Relay Four."], MUSTARD, INK),
    f_line=("LINE 4", ["Warm. Sticky. Valuable.", "Not for drinking, Petrie."], CREAM, ORANGE),
    f_bleed=("BLEEDING? SAY SO!", ["Yours: see the first-aid tin.", "The wall's: see your foreman."], CREAM, RED),
    f_face=("DRILL FACE  >>>", ["1,100 m done. Nearly at the good part!", "Hard hats beyond this point."], TEAL, INK),
    f_noise=("WHAT NOISE?", ["Regular knocking is normal.", "Irregular knocking is not. Run."], MUSTARD, INK),
    f_rig=("UNATTENDED MACHINE", ["It knows the way.", "Stand behind it. Well behind it."], CREAM, RED),
)


def main():
    for i, (name, (head, lines, bg, bar)) in enumerate(NOTICES.items()):
        ink = CREAM if bg == TEAL else INK

        def f(d, w, h):
            d.rectangle((0, 0, w, h * 0.30), fill=bar); text(d, (w / 2, h * 0.15), head, int(h * 0.19), CREAM, HEAVY, width=w * 0.92)
            for k, s in enumerate(lines):
                text(d, (w / 2, h * (0.47 + 0.24 * k)), s, int(h * (0.12 if k == 0 else 0.095)), ink, BOLD if k == 0 else PLAIN, width=w * 0.9)
        plate(name, 640, 400, bg, f, 70 + i)


main()
