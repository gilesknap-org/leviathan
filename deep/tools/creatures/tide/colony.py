"""Bind-shape variations for the three ages of the same parasitic colony."""
from functools import lru_cache
from io import BytesIO
import numpy as np
from PIL import Image
from shift import cache, ramp
from transfer import read


@lru_cache(maxsize=1)
def emission_sums():
    # Test the whole bounding rectangle of each UV triangle, with an extra
    # block either side for the mip filter. Lock all copies across UV seams.
    doc,buf=read(cache/"blank.glb")
    image=next(im for im in doc["images"] if im["name"]=="host_parasite_emit")
    view=doc["bufferViews"][image["bufferView"]]
    start=view.get("byteOffset",0)
    red=np.asarray(Image.open(BytesIO(buf[start:start+view["byteLength"]])).getchannel(0))
    blocks=red.reshape(512,8,512,8).max(axis=(1,3))
    sums=np.pad((blocks>7).astype(int),((1,0),(1,0))).cumsum(0).cumsum(1)
    return sums


def lit_vertices(part):
    sums=emission_sums()
    faces=part["t"]
    q=np.floor(512*part["uv"][faces]).astype(int)
    x,y=np.maximum(0,q.min(1)-1).T
    u,v=np.minimum(512,q.max(1)+2).T
    touched=(sums[v,u]-sums[y,u]-sums[v,x]+sums[y,x])>0
    _,idx=np.unique(part["v"],axis=0,return_inverse=True)
    idx=idx.ravel()
    return np.isin(idx,idx[faces[touched]].ravel())


@lru_cache(maxsize=1)
def amber_guard():
    part=np.load(cache/"back.npz")
    guard=lit_vertices(part)
    assert 250<guard.sum()<len(guard)*.7
    return guard


def alter(kit,profile):
    # A distended brood, a worn empty husk and a rider with its long leg
    # folded under. The same look index is already shared with late joiners.
    full,worn,side={"brood":(1.,.25,-1), "moult":(-1.,-1.,1), "fold":(.12,1.,-1)}[profile]
    part=kit.base["back"]
    v=part["v"]
    locked=amber_guard()
    fixed=v[locked].copy()
    x,y,z=v.copy().T
    # Only the free ends of the dorsal hooks. Keep the ridge underneath.
    tips=ramp(-.279,-.354,y)*ramp(.15,.08,abs(x))*ramp(1.70,1.57,z)*(~locked)
    v[:,1]-=.052*worn*tips
    v[:,2]+=.058*worn*tips*np.where(z<1.29,-.55,1.)
    v[:,0]+=tips*worn*.027*np.sign(x)
    flank=ramp(.125,.182,abs(x))*ramp(.30,.225,abs(x))*ramp(-.02,-.15,y)
    flank*=ramp(1.04,1.18,z)*ramp(1.56,1.45,z)*(~locked)
    v[:,0]+=full*.039*flank*np.sign(x)
    v[:,1]-=.042*full*flank
    part["rgb"]*=1+flank[:,None]*([.08,-.15,-.12] if full>0 else [-.31,-.16,-.10])
    if full<0:
        part["rgb"]+=tips[:,None]*[.38,.29,.2]
    assert np.array_equal(v[locked],fixed)
    # Keep BOTH joints seated. Measure arc length on the unfitted limb,
    # then curl just the free end around its distal articulation. Translating
    # a whole weighted phalanx can pull its socket apart when the clip plays.
    p=kit.base["claws"]["v"]
    bind=np.load(cache/"claws.npz")["v"]
    end=np.array([side*.286,-.143,1.850])
    t=(bind-end)@np.array([-side*.05,.8,-.6])
    finger=ramp(.22,.252,side*bind[:,0])*ramp(.005,.125,t)
    centre=p[np.linalg.norm(bind-end,axis=1)<.04].mean(axis=0)
    angle=np.deg2rad({"brood":20,"moult":-26,"fold":-41}[profile])*finger
    y,z=(p-centre)[:,1:].T
    p[:,1]=centre[1]+y*np.cos(angle)-z*np.sin(angle)
    p[:,2]=centre[2]+y*np.sin(angle)+z*np.cos(angle)
    offset={"brood":.051,"moult":-.038,"fold":.066}[profile]
    p[:,0]+=offset*side*ramp(.108,.306,bind[:,0]*side)
    assert np.isfinite(p).all()
    # Non-luminous, ribbed brood pouches flare laterally from the outer lips
    # of the two middle sacs. The amber atlas and exposed lobes stay fixed.
    if full==1:
        for s,z,r in [(-1,1.34,.063),(1,1.39,.054),(-1,1.239,.041),(1,1.266,.046)]:
            a=np.linspace(0,2*np.pi,10)
            rings=[]
            for u,b in [(-1,.57),(-.54,.94),(.03,1.),(.59,.78),(.87,.50),(1,.12)]:
                width=r*b*(1+.09*np.cos(4*a+u))
                rings.append(np.stack([s*(.163+.014*u)+width*.76*np.cos(a),
                    -.170-.022*u+width*np.sin(a), z+1.17*r*u+.006*np.sin(a)],1))
            kit.strip("head","803c39",0,"parasite",rings,True)
            pod=kit.parts["head"][-1]
            pod["rgb"]*=1-.33*np.cos(4*np.arctan2(pod["v"][:,1]+.17,pod["v"][:,0]-s*.163))[:,None]
    print("rider",profile,"locked vertices",locked.sum(),"pivot",centre.round(3))
