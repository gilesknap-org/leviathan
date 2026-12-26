"""Writes docs/PUZZLES_TEXT.md from game/puzzles/text.json. Run: python text_list.py"""
import json
from pathlib import Path

DEEP = Path(__file__).resolve().parents[2]
ORDER = {
    "charts": "The Kettle", "boiler": "Station Nine", "post_1": "Station Nine, optional", "railway": "Halden Heights", "switchyard": "The Workings", "post_2": "The Workings, optional",
    "cards": "The Cisterns, laboratory", "locks": "The Cisterns, optional", "lens": "Topside", "ring": "Topside, optional", "rhythm": "The Fever", "duet": "The Garden"}
NAMES = {"hint_1": "First hint", "hint_2": "Second", "hint_3": "Third"}

HEAD = """# Words of the quiet puzzles

Drafts, for the copy editor. The game reads them from `game/puzzles/text.json`; change them there and run `tools/puzzles/text_list.py`, which writes this page.
Tully says the hints when asked at the yellow lamp. It uses no contractions. "Later" is said instead when the player has already done part of it.
Nothing before Topside may say that the island is alive. Papers and signs are pictures: changing their words means changing `tools/puzzles/pictures.py` too
The fifth phrase is never called THANK YOU, on a strip or by anyone, until `end_07`; its strip says `?`.
(the evidence leaves of `cards` are in its table `EVIDENCE`).
"""

SPOKEN = """
## Proposed spoken lines

None of these are in `core/script.json`; nothing depends on them. The hints above need recording as well: until then they are shown as text.
Their line ids are `pz_<puzzle>_<hint>`, for example `pz_boiler_hint_2_b`, and `pz_any_offer` for the offer.

| Puzzle | When | Who | Line |
| --- | --- | --- | --- |
| any, the first one | the player comes in | Tully | A yellow lamp. Nothing bad has ever happened to me beside a yellow lamp. |
| any | Tully has done it | Tully | There. I was never here. |
| boiler | the shaft door thaws | Tully | You have given a quarter of our steam to a tea urn. I want you to know that I noticed. |
| post_1 | HELLO is complete | Marlow | It gave me one more. Every time. |
| post_1 | after that | Tully | Pipework, I expect. |
| charts | the coasts agree | Marlow | The coasts match. The corners don't. |
| charts | after that | Kit | Shrunk. All three. By different amounts. I'm writing to the paper people. |
| railway | the bakery lights up | Tully | They are only small trains. I am only a small amount moved. |
| switchyard | the gate lifts | Tully | Six tons, the gate says. It has never once said thank you. |
| post_2 | the note reaches the hollow | Marlow | It went the long way round. |
| cards | the last strip is hung | Marlow | That's a funny sort of echo. |
| locks | the boat reaches the high pool | Tully | It has a lamp and nobody in it. I hope somebody is pleased. |
| lens | the fourth mark lights | Marlow | Morning. |
| ring | GO is complete | Tully | These stones are older than Halden. Older than the harbour. Somebody was told to go, and stayed near enough to write it down. |
| rhythm | she is calm | Marlow | That's it. That's it. Me too. |
| duet | the bud opens | Marlow | There it is. That's the one Vance couldn't find. |
"""


def main():
    text = json.loads((DEEP / "game/puzzles/text.json").read_text()); out = [HEAD, "## At every yellow lamp\n"]
    out += [f"- `{k}`: {v}" for k, v in text["shared"].items()]
    for id_, where in ORDER.items():
        out.append(f"\n## `{id_}`: {where}\n"); rows = text[id_]
        for k, v in rows.items():
            if k.startswith("hint"): out.append(f"- {NAMES[k[:6]]}{', later' if k.endswith('_b') else ', for two' if k.endswith('_d') else ', for two, the tap shut' if k.endswith('_c') else ''}: {v}")
        signs = [(k, v) for k, v in rows.items() if not k.startswith("hint")]
        if signs: out += ["", "Written in the room (` / ` is a new line or a separate mark):", ""] + [f"- `{k}`: {v}" for k, v in signs]
    (DEEP / "docs/PUZZLES_TEXT.md").write_text("\n".join(out) + "\n" + SPOKEN)


if __name__ == "__main__": main()
