"""Pair only frames sharing a pose and camera. Run through tools/run.sh python."""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

scratch = Path(sys.argv[1])
dest = Path(sys.argv[2])
dest.mkdir(parents=True, exist_ok=True)
gold = "#f4bf71"
white = "#e9dfc7"
grey = "#b5c5cc"
black = "#111920"
bg = "#1c2932"
fonts = Path("/usr/share/fonts/truetype/dejavu")


def font(px, bold=False):
    return ImageFont.truetype(str(fonts / ("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf")), px)


def crop(root, key, current, w, h, scale=1, center=(0.5, 0.5)):
    path = root / (key + ("_new.jpg" if current else "_old.jpg"))
    with Image.open(path) as im:
        x, y = im.width * center[0], im.height * center[1]
        k = min(im.width / w, im.height / h) * scale
        box = (round(x - w * k / 2), round(y - h * k / 2), round(x + w * k / 2), round(y + h * k / 2))
        return im.crop(box).resize((w, h), Image.Resampling.LANCZOS)


def pairs(out, title, sub, rows, ncol, w, h):
    gutter = 22
    top = 205
    step = h + 103
    page = Image.new("RGB", ((w * 2 + gutter) * ncol + gutter, top + step * ((len(rows) + ncol - 1) // ncol) + gutter), black)
    pen = ImageDraw.Draw(page)
    pen.text((gutter, 22), "THE WORKINGS     /     FOREMAN DUNMORE", gold, font(30, True))
    pen.text((gutter, 63), title, white, font(64, True))
    pen.text((gutter, 154), sub, grey, font(29))
    for i, (root, key, name, *opt) in enumerate(rows):
        x = gutter + i % ncol * (2 * w + gutter)
        y = top + i // ncol * step
        pen.rectangle((x, y, x + 2 * w, y + step - 14), bg)
        pen.text((x + 15, y + 8), name, white, font(30, True))
        for j in range(2):
            pen.text((x + 15 + w * j, y + 50), "REBUILT" if j else "ORIGINAL", gold if j else grey, font(23, True))
            page.paste(crop(root, key, j, w, h, *opt), (x + j * w, y + 84))
    if out.stem == "sheet_foreman":
        page = motion(page, rows[0][0])
    print(out, page.size, flush=True)
    page.save(out, quality=94, subsampling=0)


def motion(page, root):
    clips = [
        ("walk", "Walk"),
        ("run", "Run"),
        ("attack_a", "Saw"),
        ("attack_b", "Slam"),
        ("throw", "Slag"),
        ("charge_loop", "Charge"),
        ("stagger", "Kneel"),
        ("hit", "Hit"),
        ("death_a", "Death"),
    ]
    w = (page.width - 66) // 16
    h = round(w * 1.18)
    out = Image.new("RGB", (page.width, page.height + len(clips) * (h + 58) + 106), black)
    out.paste(page)
    pen = ImageDraw.Draw(out)
    pen.text((22, page.height + 12), "MOTION     /     ORIGINAL ON THE LEFT, REBUILT ON THE RIGHT", gold, font(29, True))
    for i, (key, name) in enumerate(clips):
        y = page.height + 79 + i * (h + 58)
        pen.text((22, y), name, white, font(27, True))
        for j in range(16):
            out.paste(crop(root, key + "_" + str(j % 8), j >= 8, w - 2, h), (22 + j * w + 22 * (j // 8), y + 41))
    return out


def assemble():
    final = scratch / "foundry"
    cut = scratch / "portrait"
    live = scratch / "combat"
    rows = []
    for d in [6, 15]:
        for region, name, lit in [("amber", "Cutting floor", 0), ("red", "Healed wall", 1)]:
            rows.append(
                (
                    final,
                    f"{region}_{d}.0_0_{lit}",
                    f"{d} m     /     {name}     /     lamp " + ("on" if lit else "off"),
                    0.85 if d == 6 else 0.49,
                )
            )
    pairs(
        dest / "six_foreman.jpg",
        "Six and fifteen metres",
        "Player eye     /     Matched centre crops     /     3840 × 2160 High",
        rows,
        1,
        1320,
        923,
    )
    rows = [
        (cut, "cut_" + t, s)
        for t, s in [
            ("8.6", "The turn"),
            ("10.4", "Headlamp"),
            ("16.4", "The last stride"),
            ("18.1", "Head down"),
            ("19.2", "Back to work"),
            ("20.7", "Under the lamp"),
            ("21.2", "He looks away"),
            ("22.4", "Reverse angle"),
        ]
    ]
    rows[5:5] = [
        (cut, "cut_19.2", "Detail    /    The operator", 0.415, (0.5, 0.45)),
        (cut, "cut_20.0", "Detail    /    Collar extension", 0.45, (0.5, 0.679)),
    ]
    pairs(
        dest / "cutscene_foreman.jpg",
        "Somebody is still at work",
        "cs_foreman     /     The original shot, lens and lighting     /     3840 × 2160 High",
        rows,
        1,
        1616,
        909,
    )
    rows = [
        (final, k, n)
        for k, n in [
            ("studio_6.0_45", "Neutral light    /    6 m"),
            ("studio_1.0_0", "Cab    /    1 m"),
            ("red_2.0_0_1", "Wall    /    2 m"),
            ("pit_2.5_45_1", "Pit    /    2.5 m"),
            ("amber_6.0", "Cutting floor"),
            ("turn_45", "Three-quarter"),
            ("turn_90", "Drum"),
            ("turn_-90", "Clamp"),
            ("turn_180", "Radiator"),
            ("open_180", "Back core"),
            ("open_90", "Right socket"),
            ("open_-90", "Left socket"),
            ("open_0", "Front core"),
            ("phase_1", "I    /    Saw"),
            ("phase_2", "II    /    Slag"),
            ("phase_3", "III    /    Vent"),
        ]
    ]
    rows.extend([(cut, "cut_19.2", "Dunmore", 0.57), (cut, "cut_20.0", "Harness and collar", 0.53, (0.5, 0.635))])
    rows.extend((live, "live_" + str(t), "FightForeman    /    Frame " + str(t)) for t in sys.argv[3:7])
    pairs(
        dest / "sheet_foreman.jpg",
        "The man in the cutting gear",
        "Rigid fittings and weighted drives     /     3840 × 2160 High     /     Eight frames per clip below",
        rows,
        2,
        845,
        766,
    )
    masks = Image.new("RGB", (4 * 800, 4 * 426), black)
    for i in range(16):
        for j, angle in enumerate([49, 229]):
            masks.paste(crop(final, f"loss_{i}_{angle}", True, 398, 390), ((i % 4) * 800 + 400 * j, (i // 4) * 426 + 36))
        ImageDraw.Draw(masks).text(
            ((i % 4) * 800 + 5, (i // 4) * 426 + 2),
            f"{i:04b}   "
            + ("   ".join(k for j, k in enumerate(["Chest", "Left", "Right", "Back"]) if i & (1 << j)) or "Intact"),
            gold,
            font(22),
        )
    masks.save(dest / "plates_foreman.jpg", quality=92)


def studies(healthy):
    """Optional middle frame from c8d25041. The left and right use the production take."""
    take = scratch / "portrait"
    for label, size, header, rows in [
        ("operator", 980, 66, [("cut_19.2", (0.5, 0.45), 0.50), ("cut_20.0", (0.5, 0.58), 0.65)]),
        ("cores", 810, 56, [("red_2.0", (0.5, 0.49), 0.45), ("open_0", (0.5, 0.596), 0.27), ("open_180", (0.5, 0.44), 0.32)]),
    ]:
        step = 970 if label == "operator" else size
        page = Image.new("RGB", (size * 3, step * len(rows)), black)
        for j, (key, center, zoom) in enumerate(rows):
            for i, (name, source, revision) in enumerate(
                [("ORIGINAL", take, False), ("FIRST PASS", healthy, True), ("REBUILT", take, True)]
            ):
                page.paste(crop(source, key, revision, size, step - header, zoom, center), (size * i, step * j + header))
                ImageDraw.Draw(page).text((size * i + 24, step * j + header // 4), name, gold, font(28, True))
        page.save(dest / (label + "_foreman.jpg"), quality=96, subsampling=0)
        if label == "operator":
            pair = Image.new("RGB", (2 * size, page.height))
            pair.paste(page.crop((0, 0, size, page.height)))
            pair.paste(page.crop((2 * size, 0, 3 * size, page.height)), (size, 0))
            pair.save(dest / "operator_final.jpg", quality=96, subsampling=0)


if __name__ == "__main__":
    assemble()
    if (scratch / "healthy").is_dir():
        studies(scratch / "healthy")
