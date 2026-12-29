"""Fit the projected mask to any extra UV strip and import as a linear texture."""
from pathlib import Path
import os
import sys
import numpy as np
from PIL import Image
from rider import BORDER

out=Path("game/models/creatures")
for at in sys.argv[1:]:
    pixels=np.load(Path(os.environ["CREATURE_CACHE"])/(at+"_living.npy"))
    if at=="host_parasite":
        size=pixels.shape[0]
        h=BORDER*size//4096
        scaled=Image.fromarray(pixels).resize((size,size-h),Image.Resampling.LANCZOS)
        pixels[:-h]=np.asarray(scaled)
        pixels[-h:]=0
        pixels[-h:-h//2,:188,0]=198
        pixels[-h:-h//2,:188,1]=212
        pixels[-h//2-2:-h//2+2,:188,2]=128
    path=out/(at+"_living.png")
    Image.fromarray(pixels).save(path)
    params=path.with_suffix(".png.import")
    if not params.exists():
        params.write_text("""[remap]
importer="texture"
type="CompressedTexture2D"

[params]
compress/mode=2
compress/high_quality=true
compress/normal_map=2
mipmaps/generate=true
detect_3d/compress_to=0
""")
