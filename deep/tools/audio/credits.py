"""Rewrites the audio section of docs/CREDITS.md: only the items the scripts really use."""
import json
import re

import dsp

PATH = dsp.HERE.parents[1] / "docs" / "CREDITS.md"
AUTHOR = {"see page": "independent.nu (sound library)"}
MARK = ("<!-- audio: written by tools/audio/credits.py -->", "<!-- /audio -->")
code = "\n".join(p.read_text() for p in dsp.HERE.glob("*.py") if p.name != "fetch_sources.py")
book = json.loads((dsp.SRC / "sources.json").read_text())
rows = [f"- {d['title']}, by {AUTHOR.get(d['author'], d['author'])}. {d['url']} CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`."
        for slug, d in sorted(book.items()) if re.search(rf"[\"']{re.escape(slug)}/", code)]
block = "\n".join([MARK[0], "## Audio", "", "Everything in `game/audio/sfx` and `game/audio/music` is original, made by the scripts in `tools/audio`. The sound effects, and the percussion",
                   "in the music, layer synthesis with recordings from these CC0 collections:", "", *rows, MARK[1]])
text = PATH.read_text()
if MARK[0] in text:
    text = text[:text.index(MARK[0])] + block + text[text.index(MARK[1]) + len(MARK[1]):]
else:
    text = text.rstrip() + "\n\n" + block + "\n"
PATH.write_text(text)
print(len(rows), "sources")
