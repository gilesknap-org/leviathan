"""Every text a player reads from a level's nodes, as Markdown for the copy editor: words.py <id>. Signs are pictures: list those by hand."""
import json
import sys
from pathlib import Path

FIELDS = {"title": "Title", "text": "Text", "verb": "Prompt", "locked_text": "Locked", "objective": "Objective", "objective_on_take": "Objective", "objective_on_complete": "Objective",
    "direct_text": "Line", "announce": "Announcement"}
data = json.loads((Path(__file__).parent / ".tools/build" / sys.argv[1] / "level.json").read_text())
logs, rows = [], []


def walk(node):
    if node["type"] == "LogEntry" and node.get("text"):
        logs.append((node["title"], node["text"]))
    else:
        rows.extend((FIELDS[k], v, node.get("name", node["type"])) for k, v in node.items() if k in FIELDS and isinstance(v, str) and v)
    for child in node.get("children", []):
        walk(child)


for n in data["nodes"]:
    walk(n)
first = data["settings"].get("level", {}).get("first_objective")
if first:
    rows.append(("Objective", first, "at the start"))
print("| Kind | Words | Where |\n| --- | --- | --- |")
for kind, words, where in sorted(set(rows)):
    print(f"| {kind} | {words} | {where} |")
for title, text in logs:
    print(f"\n**{title}**\n\n> " + text.replace("\n", "  \n> "))
