"""This level's signs: tools/world/.tools/venv/bin/python game/levels/l5_engine/signs.py, then run.sh import and materials.gd."""
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[2] / "tools/world"
kit = {"__name__": "textures", "__file__": str(TOOLS / "textures.py")}
exec((TOOLS / "textures.py").read_text().split("\nfor g in sys.argv")[0], kit)
kit["OUT"] = HERE / "textures"
plate, text = kit["plate"], kit["text"]
CREAM, TEAL, ORANGE, INK, RED, MUSTARD, HEAVY, BOLD, PLAIN = (kit[k] for k in ("CREAM", "TEAL", "ORANGE", "INK", "RED", "MUSTARD", "HEAVY", "BOLD", "PLAIN"))
FONTS = HERE.parents[1] / "ui/fonts"          # the game's own lettering, so this draws the same on every machine
HEAVY, BOLD, PLAIN = (str(FONTS / f"Aileron-{k}.otf") for k in ("Heavy", "SemiBold", "Regular"))
(HERE / "textures/signs").mkdir(parents=True, exist_ok=True)


def notice(name, head, lines, bg=CREAM, bar=TEAL, w=512, h=360, seed=1, ink=INK, size=0.105):
    def f(d, w, h):
        d.rectangle((0, 0, w, h * 0.27), fill=bar); text(d, (w / 2, h * 0.135), head, int(h * 0.2), CREAM, HEAVY, width=w * 0.92)
        for i, s in enumerate(lines):
            text(d, (w / 2, h * (0.27 + 0.73 * (i + 0.62) / (len(lines) + 0.25))), s, int(h * size), ink, BOLD if i == 0 else PLAIN, width=w * 0.9)
    plate(name, w, h, bg, f, seed)


def way(name, title, sub, bg, seed, w=768, h=256):
    def f(d, w, h):
        d.rectangle((10, 10, w - 10, h - 10), outline=CREAM, width=7); text(d, (w / 2, h * 0.42), title, int(h * 0.44), CREAM, HEAVY, width=w * 0.88); text(d, (w / 2, h * 0.78), sub, int(h * 0.17), MUSTARD, BOLD, width=w * 0.88)
    plate(name, w, h, bg, f, seed)


way("s_deeper", "DEEPER TOGETHER", "HALDEN DEEP MINING  \u00b7  DEPOSIT FOUR", TEAL, 3, 1536, 288)
way("s_feed1", "FEED LINE 1", "SEPARATOR", RED, 4); way("s_feed2", "FEED LINE 2", "THE WET SIDE", RED, 5); way("s_feed3", "FEED LINE 3", "THE TOP", RED, 6)
notice("s_lookout", "VIEWING PLATFORM", ["Please do not wave.", "It does not wave back.", "Rail out of order"], seed=7)
notice("s_auto", "FULLY AUTOMATIC", ["This drill needs nobody.", "Thank you for", "your interest."], bar=ORANGE, seed=8)
notice("s_hands", "KEEP CLEAR", ["Loader starts", "without warning.", "So does everything else."], bar=RED, seed=9)
notice("s_noise", "QUIET, PLEASE", ["Hearing protection", "is provided by the", "thing in the middle."], bar=TEAL, seed=10)
notice("s_lost", "LOST PROPERTY", ["Hats 41, gloves 77,", "left boots 12.", "People: see front desk"], bar=MUSTARD, seed=11)
notice("s_valves", "FEED VALVES", ["1 Separator, down", "2 Wet side, west", "3 The top, up"], bar=RED, seed=12)
