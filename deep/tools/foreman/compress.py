"""Apply the project's BC7 imports only to the extracted creature images."""

import re
import sys
from pathlib import Path

settings = {"compress/mode": "2", "compress/high_quality": "true", "compress/normal_map": "2", "detect_3d/compress_to": "0"}
models = Path(__file__).resolve().parents[2] / "game/models/creatures"
prefix = sys.argv[1] if len(sys.argv) > 1 else "foreman_dunmore"
files = list(models.glob(f"{prefix}_*.jpg.import"))
assert len(files) == 4
for path in files:
    text = path.read_text()
    assert "generator_parameters" in text
    for k, v in settings.items():
        text = re.sub(rf"^{k}=.*$", f"{k}={v}", text, flags=re.MULTILINE)
    path.write_text(text)
