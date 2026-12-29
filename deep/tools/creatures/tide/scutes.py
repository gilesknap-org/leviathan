"""Lamellae on the three overlapping shoulder valves.

u runs from the stalk to the free lip. v wraps over the vault, around the
edge, and back on the wet side. Work at chart resolution for shell relief
and in the same coordinates on the original fitted cage for its outline.
"""
import numpy as np
from tailor import ramp


def forms(u,v):
    side=np.cos(v*2*np.pi)
    rim=abs(np.sin(v*2*np.pi))
    wear=ramp(.43,.04,rim)
    # Successive ledges accrete on slightly different centres. A new lip
    # is bright on its uphill edge and wet in the shell under the overhang.
    crest=np.zeros_like(u)
    hollow=np.zeros_like(u)
    folds=np.zeros_like(u)
    for j,d in enumerate([.163,.312,.512,.715,.866]):
        off=.097*side**2+.045*np.sin(side*3.85+j*.87)+.014*side
        split=ramp(-.73,.24,np.cos(5*side+3.73*j)+.22*np.sin(17*side+4.1*j))
        width=.012+.009*(.5+.5*np.cos(7*side+j))
        a=u-d+off+.003*np.sin(24*side+j*4)
        strength=.36+.64*split
        crest+=strength*np.exp(-(a/width)**2)
        folds+=strength*np.exp(-(a/(width*2.81))**2)
        hollow+=strength*np.exp(-((a-.021)/.013)**2)
    scars=np.zeros_like(u)
    for j,x in enumerate([.247,.385,.648,.735,.84]):
        path=u-x-.081*rim*np.sin(11.*x)-.01*np.sin(rim*23+j)
        scars+=ramp(.45+.19*np.cos(j*6.7),.12,rim)*np.exp(-(path/.007)**2)
    return crest,hollow,folds,wear,scars


def chart(channel):
    j,i=np.indices((256,755),dtype="f")
    u=(i-16)/704
    v=1-(j-16)/224
    a=v*2*np.pi
    seed=np.random.default_rng(83)
    grit=seed.standard_normal(u.shape).astype('f')
    channel_line=np.sin(114*v+13*np.sin(4*u)+2*np.sin(19*u+v*34))
    broken=.58*grit+.38*np.sin(213*u+26*v)+.3*np.sin(39*u+13*np.sin(33*v))
    crease,trough,bank,wear,scars=forms(u+.00092*broken,v)
    edge=np.abs(np.sin(a))
    layers=(.5+.5*np.cos(44*edge+.52*broken+2*np.cos(31*u)))**2
    wear=np.maximum(wear,ramp(.923,.995,u+.012*broken))
    wet=np.clip(.72*trough+.8*scars+.60*ramp(.12,-.5,np.sin(a))+.20*(1-bank),0,1)
    rib=wear*(.39+.61*layers)
    ridge=np.minimum(1.,(.41*crease+.18*bank+.67*rib)*(.93+.064*broken))
    # Edges chip first. The pits are bowls with a raised calcareous bead
    # on one side. Thin abrasions from the overlying plate cross the ridges.
    pits=np.zeros_like(u)
    lips=np.zeros_like(u)
    for k in range(96):
        x,y=seed.uniform(13,726),seed.uniform(12,244)
        r=seed.uniform(.65,4.1)
        ys=slice(max(0,int(y)-10),int(y)+11)
        xs=slice(int(x)-12,int(x)+13)
        width=np.hypot((i[ys,xs]-x)*.77,j[ys,xs]-y)/r
        pits[ys,xs]+=ramp(1.,.16,width)
        lips[ys,xs]+=np.exp(-((width-.89)/.22)**2)*ramp(y-r,y+r,j[ys,xs])
    cuts=np.zeros_like(u)
    for k in range(26):
        x,y=seed.uniform(32,700),seed.uniform(10,243)
        theta=seed.uniform(-1.1,1.1)
        along=(i-x)*np.cos(theta)+(j-y)*np.sin(theta)
        across=(j-y)*np.cos(theta)-(i-x)*np.sin(theta)+.0018*along**2
        cuts+=np.exp(-(across/seed.uniform(.5,1.3))**2-(along/seed.uniform(8,35))**2)
    ridge*=.71
    wet=np.clip(wet+.41*trough+.24*pits+.31*crease,0,1)
    if channel=="albedo":
        base=np.stack([59-14*u+7*np.sin(a),23-9*u,33-7*u],2)
        c=base+(np.array([171,113,93])-base)*ridge[:,:,None]
        c*=1-.51*np.maximum(trough,scars)[:,:,None]
        c+=wet[:,:,None]*[8,-7,-4]
        c+=(1.1*channel_line+grit+1.7*broken-33*pits+31*lips+42*cuts)[:,:,None]
        return c
    if channel=="orm":
        return np.stack([186+54*bank-81*trough-67*scars-54*pits,154+12*ridge-99*wet-49*crease+19*cuts,0*u],2)
    if channel=="mask":
        return np.stack([np.zeros_like(u),wet*247,np.zeros_like(u)],2)
    h=4.6*crease+6.6*bank-2.3*trough+1.47*rib-2.05*scars+.067*channel_line+.018*grit-1.54*pits+.66*lips-.76*cuts
    dy,dx=np.gradient(h)
    normals=np.stack([-dx,dy*.73,np.ones_like(u)],2)
    return 127.5+127.5*normals/np.linalg.norm(normals,axis=2,keepdims=True)


def relief(piece):
    xyz=piece["v"]
    # Collapse only for the displacement calculation. The model retains
    # original UV seams and the two little triangular cap charts.
    unique,idx=np.unique(xyz,axis=0,return_inverse=True)
    idx=idx.ravel()
    u,v=((piece["uv"]*4096-[16,4096-16])/[704,-224]).T
    valid=abs(u*18-np.round(u*18))<.0002
    chart_index=np.zeros(len(unique),int)
    chart_index[idx[valid]]=np.where(valid)[0]
    assert np.all(valid[chart_index])
    u,v=u[chart_index],v[chart_index]
    crest,hollow,bank,wear,scars=forms(u,v)
    side=np.cos(2*np.pi*v)
    edge=ramp(.63,.95,np.abs(side))
    layer=ramp(.04,.24,u)*ramp(.98,.82,u)
    chip=np.zeros_like(u)
    for j,k in enumerate([4,7,11,13,15]):
        chip+=np.exp(-((u-k/18)/.03)**2)*(.5+.5*side*(-1)**j)
    thickness=(.0065*crest+.005*bank-.003*hollow-.003*scars)*np.sin(2*np.pi*v)
    gap=layer*edge*(.018*chip+.005*np.sin(83*u+side*3))
    delta=(thickness[:,None]*[.61,.18,.78]-(side*gap)[:,None]*[.78,.06,-.61])
    xyz+=delta[idx]
    piece["rgb"]*=1+(.18*crest+.17*edge*chip-.13*hollow)[idx,None]
