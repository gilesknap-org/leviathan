"""Compare installed geometry and actual Godot import files. Run from deep/ after import."""
from pathlib import Path
import json
import re
from validate import inspect
from transfer import read

game=Path("game")
m=game/"models/creatures"
looks=json.loads((m/"host.looks.json").read_text())["looks"]
source=m/"host.glb"
rig,bind,names,clips,surfaces,paints=inspect(source,True)
assert len(clips)==12 and len(rig)==35 and surfaces==3


def imports(path):
    meta=Path(str(path)+".import").read_text()
    return set(game/p for p in re.findall(r'^path(?:\.bptc)?="res://([^"]+)"',meta,re.M))


def cost(paths):
    assets=set()
    for path in paths:
        files=imports(path)
        assert files,path
        assets.update(files)
    return sum(p.stat().st_size for p in paths),sum(p.stat().st_size for p in assets)


fitted=[]
for row in looks:
    if "model" not in row:
        continue
    mesh=m/(row["model"]+".glb")
    assert row.get("inherit_materials")
    doc,_=read(mesh)
    assert "images" not in doc and "animations" not in doc
    assert all("COLOR_0" in p["attributes"] for item in doc["meshes"] for p in item["primitives"])
    assert inspect(mesh,True)==(rig,bind,names,[],surfaces,paints)
    fitted.append(mesh)
textures=list(m.glob("host_host_*.jpg"))+list(m.glob("host_*_living.png"))
assert len(textures)==9
print("SOURCE AND IMPORTED BYTES")
print("base",cost([source]))
print("shared textures",cost(textures))
print("outfits",len(fitted),cost(fitted))
print("total",cost([source,*textures,*fitted]))
print("PASS matched joint indices, skin binds, materials, draws, weights and UV triangles")
