"""Add the original skitter ragdoll to the engine snapshot. Its live hits use spheres."""
from pathlib import Path
import sys
import json
from transfer import read

folder = Path(sys.argv[1])
doc,_ = read(folder/"skitter.glb")
nodes = doc["nodes"]
parents = {nodes[j]["name"]:n["name"] for n in nodes for j in n.get("children",[])}
boxes = json.loads((folder/"reference.json").read_text())["skitter"]
path = Path("game/enemies/body_sizes.json")
source = path.read_text()
outline = []
names = {row[0] for row in boxes}
for name,*values in boxes:
    parent = parents.get(name,"")
    while parent and parent not in names:
        parent = parents.get(parent,"")
    outline.append([name,parent]+values)
start=source.index('"outline": ',source.index('"skitter": {'))+len('"outline": ')
_,length=json.JSONDecoder().raw_decode(source[start:])
arr=json.dumps(outline,indent="\t").replace("\n","\n\t\t")
path.write_text(source[:start]+arr+source[start+length:])
