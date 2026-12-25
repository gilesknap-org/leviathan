"""Writes .import files so world textures arrive with mipmaps and the right compression."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / "game/world/textures"
for p in ROOT.rglob("*"):
    if p.suffix not in (".webp", ".png", ".jpg") or Path(str(p) + ".import").exists():
        continue
    packed = p.stem in ("nrh", "wear")
    mode = 0 if p.parent.name == "noise" else 2
    Path(str(p) + ".import").write_text(f"""[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{p.relative_to(ROOT.parents[1])}"

[params]

compress/mode={mode}
compress/high_quality={"true" if packed else "false"}
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map={1 if p.stem == "normal" else 2 if packed or p.stem in ("water", "noise") else 0}
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
process/fix_alpha_border={"false" if packed else "true"}
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
""")
