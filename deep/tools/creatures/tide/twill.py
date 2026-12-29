"""One seamless 128px warp and weft relief shared by all the shift coats."""
from pathlib import Path
import numpy as np
from PIL import Image

y,x=np.indices((128,128),dtype="f")*np.pi/4
warp=x+.11*np.sin(y*.5)+.07*np.sin(3*x/16)
weft=y+.13*np.cos(x*.5)+.09*np.cos(7*y/16)
over=.5+.5*np.tanh(2.3*np.cos((warp-weft)*.5))
rope=(np.cos(warp)*over+np.cos(weft)*(1-over))
twist=np.sin(warp-2*weft)*.13+np.sin(weft+3*warp)*.09
h=.66*rope+.22*over+twist+.13*np.sin((x+y)*.25)*np.cos(y*.5)
roll=lambda i: np.roll(h,1,i)-np.roll(h,-1,i)
rgb=np.stack([roll(1),roll(0),h],axis=2)
tile=np.clip(128+rgb*[89,89,118],0,255).astype("uint8")
Image.fromarray(tile).save(Path("game/models/creatures/miner_twill.png"))
