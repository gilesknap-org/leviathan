"""High-quality paired shots by filename. Store every output under the spoiler folder."""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

folder = Path(sys.argv[1])
source = folder / "raw" / sys.argv[2]
mode = sys.argv[3]
GOLD = "#f2c675"
PALE = "#e6e2dd"
BG = "#101620"
SLATE = "#1d2933"


def typeface(n):
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", n)


def read(key, version, w, h, scale=1):
    with Image.open(source / (key + ("_new" if version else "_old") + ".jpg")) as im:
        k = min(im.width / w, im.height / h) * scale
        return im.crop(
            ((im.width - k * w) * 0.5, (im.height - k * h) * 0.5, (im.width + k * w) * 0.5, (im.height + k * h) * 0.5)
        ).resize((w, h), Image.Resampling.LANCZOS)


def pairs(file, rows, title, w=1360, h=765, cols=1, strip=False):
    head = 165
    block = h + 84
    out = Image.new("RGB", (cols * (w * 2 + 22) + 22, head + block * ((len(rows) + cols - 1) // cols) + 22), BG)
    pen = ImageDraw.Draw(out)
    pen.text((22, 17), "LATER     /     THE ENGINE     /     BROOD MOTHER", GOLD, typeface(28))
    pen.text((22, 66), title, PALE, typeface(58))
    for i, (key, caption, *opt) in enumerate(rows):
        x = 22 + (i % cols) * (2 * w + 22)
        y = head + i // cols * block
        pen.rectangle((x, y, x + w * 2, y + block - 11), SLATE)
        for j in range(2):
            pen.text(
                (x + j * w + 16, y + 14),
                ("REBUILT" if j else "ORIGINAL") + "   /   " + caption,
                GOLD if j else PALE,
                typeface(25),
            )
            out.paste(read(key, j, w, h, *opt), (x + w * j, y + 60))
    if strip:
        clips = ["idle", "attack_a", "attack_b", "slam", "spit", "birth", "climb", "stagger", "hit", "death_a"]
        sw = (out.width - 66) // 16
        sh = int(sw * 1.03)
        stage = Image.new("RGB", (out.width, out.height + len(clips) * (sh + 70) + 22), BG)
        stage.paste(out)
        for i, k in enumerate(clips):
            y = out.height + i * (sh + 70)
            ImageDraw.Draw(stage).text(
                (22, y),
                ["Breathing", "Bite", "Sweep", "Slam", "Acid", "Birth", "Climb", "Stagger", "Hit", "Death"][i],
                GOLD,
                typeface(27),
            )
            for j in range(16):
                stage.paste(read(k + "_" + str(j % 8), j // 8, sw - 2, sh, 0.94), (22 + j * sw + (j // 8) * 22, y + 46))
        out = stage
    print(file, out.size, flush=True)
    out.save(folder / (file + ".jpg"), quality=94, subsampling=0)
    out.thumbnail((1150, 2700))
    out.save(folder / "raw" / (file + ".jpg"), quality=96)


if mode in ("first", "all"):
    pairs(
        "first_brood",
        [
            ("l5_wake_5.94", "Resin giving way"),
            ("l5_wake_6.36", "First sight"),
            ("ring_6.0_1", "6 m, lamp on"),
            ("ring_15.0_0", "15 m, lamp off", 0.71),
        ],
        "First sight on the ring",
    )
if mode in ("round", "all", "first"):
    rows = [
        ("ring_6.0_0", "6 m, lamp off"),
        ("ring_6.0_1", "6 m, lamp on"),
        ("ring_15.0_0", "15 m, lamp off", 0.66),
        ("ring_15.0_1", "15 m, lamp on", 0.66),
    ]
    pairs("six_brood", rows, "Six and fifteen metres")
    pairs(
        "angles_brood",
        [
            (k, n)
            for k, n in [
                ("turn_32", "Three-quarter"),
                ("turn_90", "Side"),
                ("turn_180", "Back"),
                ("turn_-90", "Far side"),
                ("birth", "Birth"),
                ("roar", "Roar"),
                ("stagger", "Empty"),
            ]
        ],
        "Around the cradle",
        1080,
        790,
    )
if mode in ("all", "slings"):
    rows = [
        ("studio_10.0_45", "Neutral"),
        ("ring_6.0_1", "Front"),
        ("turn_32", "Three-quarter"),
        ("turn_90", "Side"),
        ("turn_180", "Back"),
        ("turn_-90", "Far side"),
        ("birth", "Birth"),
        ("roar", "Roar"),
        ("stagger", "Empty"),
        ("high", "Slings from above"),
        ("Perch8", "First ascent"),
        ("Perch17", "Drill deck"),
    ]
    rows += [
        ("l5_wake_" + t, "Wake    /    " + t + " s") for t in ["1.95", "3.3", "5.36", "5.94", "6.36", "6.8", "7.24", "7.81"]
    ]
    pairs("sheet_brood", rows, "The six hooks and the four cradles", 862, 641, 2, True)
    pairs(
        "bags_brood",
        [(f"loss_{i}_{a}", f"{i:04b}    /    " + ("+32°" if a == 32 else "−32°")) for i in range(16) for a in [32, -32]],
        "All sixteen losses",
        534,
        470,
        3,
    )
if mode == "heart":
    pairs(
        "heart_brood", [("heart_0", "Birth    /    0.74 scale"), ("heart_1", "Birth    /    0.74 scale")], "Through the resin"
    )
if mode == "live":
    chosen = (
        sys.argv[4:]
        if len(sys.argv) > 4
        else [p.stem.split("_")[1] for p in sorted(source.glob("live_*_new.jpg"), key=lambda p: int(p.stem.split("_")[1]))]
    )
    pairs("live_brood", [(f"live_{n}", f"Frame {n}") for n in chosen], "BroodFight", 860, 484, 2)
if mode == "details":
    pairs(
        "detail_brood",
        [
            (k, n, s)
            for k, n, s in [
                ("ring_6.0_1", "Cradle", 0.61),
                ("birth", "Knees", 0.80),
                ("l5_wake_6.8", "The crown", 0.60),
                ("l5_wake_7.24", "Gullet", 0.70),
                ("l5_wake_7.81", "The bite", 0.65),
                ("stagger", "Head down", 0.76),
            ]
        ],
        "The crown and the folded young",
        1060,
        676,
    )

if mode == "close" or mode == "all":
    rows = []
    for place in ["Ring", "Perch8", "Perch17"]:
        for yaw, dist, lit in [(0, "1.0", 1), (45, "2.5", 0), (90, "1.0", 0), (180, "2.5", 1)]:
            rows.append(
                (f"{place}_{dist}_{yaw}_{lit}", f"{place}   /   {dist} m   /   {yaw}°   /   {'Lamp' if lit else 'Room'}")
            )
    pairs("near_brood", rows, "Surface studies", 872, 572, 2)
    rows = [
        (f"studio_{d}_{a}", f"{a}°   /   {d} m")
        for d in ["1.0", "2.5", "6.0", "10.0", "15.0", "25.0"]
        for a in [0, 45, 90, 180]
    ]
    pairs("turn_brood", rows, "Turn and distance", 720, 456, 2)

if mode in ("first", "round", "all", "study"):
    pairs(
        "study_brood",
        [
            ("mouth", "3 m   /   Rasp", 0.55),
            ("bag", "3 m   /   Under the resin", 0.52),
            ("figure", "3 m   /   Cradle", 0.29),
            ("ring_6.0_1", "6 m   /   Lamp", 1.0),
        ],
        "Three metres on the ring",
        1184,
        706,
    )
    pairs(
        "side_brood",
        [(f"side_{a}", f"15 m   /   {a}°", 0.59) for a in [14, 27, -27, 55, 90, -90, 148]],
        "The four bags in the turn",
        1092,
        698,
    )

if mode in ("round", "all", "lamps"):
    pairs(
        "lamps_brood",
        [
            (key + suffix, caption + light, k)
            for key, caption, k in [("mouth", "Rasp", 0.58), ("bag", "Amber", 0.61), ("figure", "Cradle", 0.38)]
            for suffix, light in [("_off", "    /    Lamp off"), ("", "    /    Lamp on")]
        ],
        "Under the lamp",
        1056,
        640,
    )
