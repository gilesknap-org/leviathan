#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p dist
engine="${GODOT:-godot}"
"$engine" --headless --path game --import
for target in Linux Windows; do
    "$engine" --headless --path game --export-release "$target"
done
"$engine" --headless --path game --script ../tests/notices.gd
python3 - <<'PY'
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

for system, extension in (("Linux", "x86_64"), ("Windows", "exe")):
    with ZipFile(f"dist/Leviathan-{system}.zip", "w", ZIP_DEFLATED, compresslevel=4) as archive:
        for file in (Path(f"dist/Leviathan.{extension}"), Path("QUICKSTART.md"), Path("dist/NOTICES.txt")):
            archive.write(file, file.name)
PY
