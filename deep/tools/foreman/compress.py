"""Apply the project's BC7 imports only to the Foreman's extracted images."""

import re
from pathlib import Path

settings = {"compress/mode": "2", "compress/high_quality": "true", "compress/normal_map": "2", "detect_3d/compress_to": "0"}
models = Path(__file__).resolve().parents[2] / "game/models/creatures"
files = list(models.glob("foreman_dunmore_*.jpg.import"))
assert len(files) == 4
for path in files:
    text = path.read_text()
    assert "generator_parameters" in text
    for k, v in settings.items():
        text = re.sub(rf"^{k}=.*$", f"{k}={v}", text, flags=re.MULTILINE)
    path.write_text(text)
