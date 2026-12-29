"""Project coal and oil onto the suit in its bind pose.

Keep RGB material membership. The unused fourth channel of the BC7 mask
stores the fraction of clean fabric. All outfits share one projection.
"""
from pathlib import Path
import os
import sys
import numpy as np
from PIL import Image
from tailor import array, chart, ramp
from transfer import read


def deposit(x, y, z):
    # Long broken streaks wrap each leg and follow the fabric at the knee.
    side = np.sign(x)
    u = abs(x)-.119
    a = np.arctan2(u, y-.018)
    front = ramp(-.02, .068, y)
    rear = ramp(.01, -.066, y)
    warp = a+.030*np.sin(22*z+3*a)+.017*np.cos(47*z+9*a)
    pull = .43*np.sin(8*warp+7*z+side)+.31*np.cos(19*warp-5*z)
    pull += .26*np.sin(34*warp+11*z+2*np.cos(18*z+side))
    # A softer mark across the weave. Keep the tracks the size of fingers
    # at the thigh, and let the threads break them up only at the rim.
    grit = .39*np.cos(97*x+51*y+28*z)+.29*np.sin(146*y-78*z+24*x)
    grit += .20*np.sin(211*x+157*z+4*np.cos(43*y))+.12*np.cos(485*y-207*x+312*z)
    bend = z+.023*np.sin(32*x+7*y)+.008*np.sin(54*y+15*z)+.021*grit
    cuff = ramp(.510, .301, bend-.076*pull+.021*side)
    knees = np.exp(-((bend-.49-.032*pull)/.101)**2)*(.76+.14*front+.15*rear)
    crease = .5+.5*np.cos(33*z+3*np.sin(9*a)+1.8*side)
    wick = ramp(.24,.45,z)*ramp(.90,.51,z)*ramp(-.20,.74,pull+.16*grit)
    lower = np.maximum.reduce([cuff, knees*(.41+.43*crease), wick*(.88+.14*rear)])
    # Contaminated hands fish for keys, wipe on one thigh, then move on.
    palm = front*np.exp(-((x-.059+.29*(z-.847))/.094)**2-((z-.843)/.086)**2)
    pocket = front*ramp(.011,.076,abs(x))*np.exp(-((bend-.736-.022*side)/.052)**2)
    pocket *= ramp(.172,.127,abs(x))*(.76+.19*np.sin(30*x+side))
    line = np.exp(-((u-.059+.015*pull)/.024)**2)*ramp(.54,.72,z)*ramp(1.01,.90,z)
    fingers = front*ramp(.48,.72,z)*ramp(1.01,.86,z)*ramp(.07,.93,pull+.34*grit)
    seat = rear*np.exp(-((bend-.873-.13*x)/.104)**2)*ramp(.185,.109,abs(x))
    seat *= .77+.18*np.cos(58*x+9*z)+.21*pull
    oil = np.maximum.reduce([palm, pocket, line, fingers, seat])
    # Faint residues next to the deep folds spread laterally.
    ride = .7+.16*np.cos(16*warp+2*side)+.14*np.sin(52*x-43*z)
    halo = ramp(.49,.76,z)*ramp(1.03,.935,z)*ride
    depth = np.maximum((.824+.17*rear)*lower, .64*oil+.285*halo)
    depth += .21*grit+.083*pull
    return ramp(.15,.26,z)*ramp(1.03,.974,z)*ramp(.042,.954,depth)


def apply(doc, binary, mask):
    suit = next(m for m in doc["meshes"] if m["name"]=="body")
    primitive, = suit["primitives"]
    pos, uv = [array(doc,binary,primitive["attributes"][k]) for k in ("POSITION","TEXCOORD_0")]
    xyz = pos[:,[0,2,1]].copy()
    xyz[:,1] *= -1
    # First surface of the source body has the shared overall charts.
    faces = array(doc,binary,primitive["indices"])[:18400]
    centre = xyz[faces].mean(1)
    trousers = (centre[:,2]<1.08) & (centre[:,2]>.1) & (abs(centre[:,0])<.26)
    pixels = np.full(mask.shape[:2],255,dtype=np.uint8)
    for ij, p in chart(xyz,uv,faces[trousers],len(mask)):
        pixels[ij] = np.rint(255-252*deposit(*p)).astype(np.uint8)
    return np.dstack([mask[:,:,:3],pixels])


if __name__=="__main__":
    source = Path(os.environ["CREATURE_CACHE"])/"shift/blank.glb"
    mask = Path(sys.argv[1])
    data = apply(*read(source),np.asarray(Image.open(mask)))
    Image.fromarray(data).save(mask)
