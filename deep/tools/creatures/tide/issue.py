"""Register the fitted mesh for each completed row while retaining saved names and spawn choices."""
from pathlib import Path
import json
import sys

path=Path("game/models/creatures/host.looks.json")
source=path.read_text()
rows=json.loads(source)["looks"]
for row in rows:
    number=row["name"]
    if number not in sys.argv[1:]:
        continue
    if number=="plain":
        continue
    stem="miner_"+number
    assert path.with_name(stem+".glb").is_file()
    row["model"]=stem
    row["inherit_materials"]=True
    # Let the baked panel dye dominate. A small overall wash keeps the original look tint.
    tint=row["tints"]["host_body"]
    if min(bytes.fromhex(tint))<236:
        row["tints"]["host_body"]=bytes(236+round(19*c/255) for c in bytes.fromhex(tint)).hex()
if all("model" in r for r in rows[1:]):
    rows[0]["weight"]=0
dump=lambda r:json.dumps(r,separators=(",",":"))
text=[]
for row in rows:
    line=dump(row).replace(',"parts"',',\n\t\t "parts"')
    text.append("\t\t"+line)
path.write_text(source[:source.index('"looks":')]+'"looks": [\n'+",\n".join(text)+'\n\t]\n}\n')
