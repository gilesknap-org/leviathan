"""LATER. Tile of fractured shell and small limpet growths for the two mineral finishes."""
from pathlib import Path
from PIL import Image
import numpy as np
from tailor import ramp

rng=np.random.default_rng(45328)
n=512
v,u=np.indices((n,n),dtype='f')/n


def wav(k):
    a,b=rng.integers(-k,k+1,2)
    return np.sin(2*np.pi*(u*a+v*b)+rng.uniform(-np.pi,np.pi))


def noise(k):
    return sum(wav(k) for _ in range(7))*.53


m=noise(8)*.81+noise(20)*.34+noise(47)*.26+noise(91)*.14
grain=rng.standard_normal(m.shape).astype('f')
height=.64*m+.12*grain
k=7
offsets=rng.uniform(.09,.91,(k,k,2))
x=u*k+noise(12)*.05+noise(51)*.014
y=v*k+noise(13)*.046+noise(49)*.016
ix=np.floor(x).astype(int)
iy=np.floor(y).astype(int)
distance=[]
for a in [-1,0,1]:
    for b in [-1,0,1]:
        delta=offsets[(ix+a)%k,(iy+b)%k]
        distance.append(np.hypot(x-ix-a-delta[:,:,0],y-iy-b-delta[:,:,1]))
first,second=np.partition(distance,1,axis=0)[:2]
gap=second-first
ridge=ramp(.01,.23,gap)
height+=ridge*2.6-.64*first
tone=.55+.22*ridge+.128*m-.27*ramp(.08,.015,gap)-.1*first+.05*grain
# Irregular concentric ribs surround off-centre pits. Tile the neighbourhood
# explicitly so no hard cut appears when the chart is repeated over the back.
for k in range(205):
    x,y=rng.integers(0,n,2)
    radius=rng.uniform(4.,22.) if k<56 else rng.uniform(1.,7.)
    patch=np.arange(-int(radius*1.6),int(radius*1.6)+1)
    a,b=np.meshgrid(patch,patch)
    ij=((y+b)%n,(x+a)%n)
    theta=np.arctan2(b,a)
    r=np.hypot(a*rng.uniform(.78,1.23),b)/radius+.043*m[ij]+.031*np.sin(9*theta)
    valve=ramp(1.,.83,r)
    rib=np.sin(22*r+.5*np.cos(6*theta))*.19+.083*np.sin(19*theta)
    pit=ramp(.28,.16,r+.081*np.sin(theta))
    height[ij]+=valve*(1.2+2.6*(1-r)+rib-3.1*pit)
    tone[ij]+=valve*(.16+.09*r-.62*pit+rib*.31)
dy,dx=[(np.roll(height,-1,i)-np.roll(height,1,i))*.74 for i in (0,1)]
xyz=np.stack([-.9*dx,.9*dy,np.ones_like(dx)],2)
normal=xyz[:,:,:2]/np.linalg.norm(xyz,axis=2,keepdims=True)
pixel=np.concatenate([normal*.5+.5,tone[:,:,None]],axis=2)
Image.fromarray(np.uint8(255*np.clip(pixel,0,1))).save(Path("game/models/creatures/miner_crust.png"))
