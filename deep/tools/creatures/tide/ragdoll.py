"""Add the original skitter ragdoll to the engine snapshot. Its live hits use spheres."""
from pathlib import Path
import sys
import json

boxes = json.loads((Path(sys.argv[1])/"reference.json").read_text())["skitter"]
path = Path("game/enemies/body_sizes.json")
source = path.read_text()
assert len(boxes) == 20 and all(len(row) == 8 for row in boxes)
start=source.index('"outline": ',source.index('"skitter": {'))+len('"outline": ')
_,length=json.JSONDecoder().raw_decode(source[start:])
arr=json.dumps(boxes,indent="\t").replace("\n","\n\t\t")
path.write_text(source[:start]+arr+source[start+length:])
