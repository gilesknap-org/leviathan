"""Apply the smaller-textures BC7 recipe only to the requested creature's extracted textures."""
import re
import sys
from pathlib import Path

base = Path(__file__).resolve().parents[3] / "game/models/creatures"
want = {"compress/mode":"2","compress/high_quality":"true","compress/normal_map":"2","detect_3d/compress_to":"0"}
for kind in sys.argv[1:]:
    for path in base.glob(f"{kind}_*.jpg.import"):
        s = path.read_text()
        assert "generator_parameters" in s
        for k,v in want.items():
            s = re.sub(rf"^{k}=.*$",f"{k}={v}",s,flags=re.M)
        path.write_text(s)
