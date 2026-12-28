"""Turn reference.gd's full-precision snapshot into bone-local AABBs, with no runtime file I/O."""
from pathlib import Path
import sys
import json

source = json.loads(Path(sys.argv[1]).read_text())
out = Path(__file__).resolve().parents[3] / "game/enemies/rest_boxes.gd"
lines = ["extends RefCounted",
         "# BodyMap measurements before the resculpt. Regenerate with tools/creatures/tide/reference.gd and boxes.py.",
         "# Keep the order for physical joints and networked bodies.",
         "const PARTS := {"]
for name in sys.argv[2:] or source:
    lines.append(f'\t&"{name}": {{')
    for bone,*box in source[name]:
        coords = ", ".join(format(x,".9g") for x in box)
        lines.append(f'\t\t&"{bone}": AABB({coords}),')
    lines.append("\t},")
lines.append("}")
out.write_text("\n".join(lines)+"\n")
