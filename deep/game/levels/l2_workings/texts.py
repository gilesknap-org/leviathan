"""Rewrites the list of everything a player can read in deep/docs/levels/l2_workings.md, for the copy editor.
Run: tools/world/.tools/venv/bin/python game/levels/l2_workings/texts.py"""
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
DEEP = HERE.parents[2]
sys.path[:0] = [str(DEEP / "tools/world"), str(HERE)]
import dress, friends, parts, play, quiet, settle, steel  # noqa: E401
from cavekit import Level

L = Level("texts"); steel.build = lambda _l: None
play.build(L); friends.build(L); quiet.build(L)
out = ["## Texts\n", "Made by `texts.py`; edit the sources, not this list.\n", "**Places:** " + "; ".join(n["title"] for n in L.nodes if n["type"] == "Zone" and n.get("title")) + ".\n",
    "**Secrets:** " + "; ".join(n["title"] for n in L.nodes if n["type"] == "Secret") + ".\n"]
own = "\n".join((HERE / f).read_text() for f in ("anselm.gd", "keepsake.gd"))
prompts = {n[k] for n in L.nodes for k in ("verb", "locked_text") if n.get(k)} | set(re.findall(r'(?:verb|locked_text) = "([^"]+)"', own)); items = {n["title"] for n in L.nodes if n["type"] == "Pickup" and n.get("title")}
goals = [L.settings["level"]["first_objective"]] + [n["objective_on_complete"] for n in L.nodes if n.get("objective_on_complete")]
goals += re.findall(r'set_objective\("([^"]+)"', (HERE / "l2_workings.gd").read_text()) + re.findall(r'"([^"]+)"\)', "\n".join(l for l in (HERE / "l2_workings.gd").read_text().splitlines() if "else" in l and "set_objective" in l)) + ["One more fuse", "Two more fuses"]
out += ["**Objectives:** " + "; ".join(dict.fromkeys(goals)) + ".\n", "**Prompts:** " + "; ".join(sorted(prompts)) + ". **Notices:** " + "; ".join(re.findall(r'notice\("([^"]+)"', own)) + ". **Items:** " + "; ".join(sorted(items)) + ".\n", "### Signs and marks\n"]
for m in re.finditer(r'(notice|way|heat)\("(\w+)", (.+?)(?:, (?:bg|bar|seed|h|size)=.*|, \w+, \d+|, \d+)\)(?:;|$)', (HERE / "signs.py").read_text(), re.M):
    words = re.findall(r'"([^"]+)"', m[3]); out.append(f"- `{m[2]}`: " + " / ".join(words))
for m in re.finditer(r'decal\("(\w+)", rough_text\(.+?\[(.+?)\], \d', (HERE / "signs.py").read_text()):
    out.append(f"- `{m[1]}` (painted): " + " / ".join(re.findall(r'"([^"]+)"', m[2])))
out.append("- `p_temple` (poster): " + " / ".join(re.findall(r'text\(d, .+?, "([^"]+)"', (HERE / "signs.py").read_text().split("def temple")[1].split("def main")[0])))
out += ["- Shared signs used: " + ", ".join(sorted(set(re.findall(r'"((?:sign|poster|chalk|tally|noticeboard)\w*)"', "".join((HERE / f).read_text() for f in ("dress.py", "crews.py")))))) + "\n", "- `sign_pump4` (shared, on the dismantled pump): ABOUT THAT THUMP / It is Pump Four, five levels down. / It is meant to do that. / Kindly stop ringing Maintenance. / H. Orme, Chief Engineer. The five thermometers all say ROCK TEMPERATURE and show a degree mark.\n", "### Logs\n"]
for n in L.nodes:
    if n["type"] == "LogEntry" and n.get("text"):
        out.append(f"**{n['title']}** (`{n['name']}`)\n\n> " + n["text"].replace("\n", "\n> ") + "\n")
doc = DEEP / "docs/levels/l2_workings.md"
doc.write_text(doc.read_text().split("## Texts\n")[0].rstrip() + "\n\n" + "\n".join(out) + "\n")
