"""Smooth the fitted cage along edges stressed by reaching or folding the legs."""
import numpy as np


def relax(part, matrices, sleeve=False):
    # Work across UV seams. Separate the low hanging sleeve from the trunk by
    # connectivity, since the two pieces of cloth nearly touch in the rest pose.
    v,index,inv=np.unique(part["v"],axis=0,return_index=True,return_inverse=True)
    inv=inv.ravel()
    w=part["w"][index].astype(float)
    w/=w.sum(1,keepdims=True)
    initial=w.copy()
    t=inv[part["t"]]
    pairs=np.unique(np.sort(np.vstack([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),axis=1),axis=0)
    a,b=pairs.T
    if sleeve:
        low=(v[:,2]<1.19)&(v[:,2]>.98)&(v[:,0]<-.204)
        u,d=pairs[low[a]&low[b]].T
        arm=(v[:,0]<-.38)&low
        while True:
            section=arm.copy()
            np.logical_or.at(arm,u,section[d])
            np.logical_or.at(arm,d,section[u])
            if np.array_equal(arm,section):
                break
        assert 100<arm.sum()<1300 and np.all(v[arm,0]<-.2)
        missing=arm&(w[:,14:17].sum(1)<.999)
        blend=np.clip(((v[missing]-[-.347,-.013,1.216])@[-.55,.125,-.82]+.055)/.110,0,1)
        w[missing]=0
        w[missing,14]=1-blend
        w[missing,15]=blend
    # Iterate on just the longer edges of the three posed meshes. A small
    # region of the old cloth is continuous between sleeve and torso and a
    # second spans the inner thighs. Preserve the rest of the painted weights.
    length=np.linalg.norm(v[a]-v[b],axis=1)
    point=np.column_stack((v,np.ones(len(v))))
    for step in range(100):
        peak=np.zeros(len(a))
        for transform in matrices:
            q=np.einsum("nij,nj->ni",(w@transform.reshape(len(transform),12)).reshape(-1,3,4),point)
            peak=np.maximum(peak,np.linalg.norm(q[a]-q[b],axis=1)-length)
        bad=peak>.035
        if not bad.any():
            break
        src=np.r_[a[bad],b[bad]]
        dst=np.r_[b[bad],a[bad]]
        mass=np.r_[peak[bad],peak[bad]]
        unique,ix=np.unique(src,return_inverse=True)
        mean=np.zeros((len(unique),len(matrices[0])))
        np.add.at(mean,ix.ravel(),w[dst]*mass[:,None])
        new=.56*w[unique]+.44*mean/mean.sum(1,keepdims=True)
        np.put_along_axis(new,np.argsort(new,axis=1)[:,:-4],0,axis=1)
        w[unique]=new/new.sum(1,keepdims=True)
    if sleeve:
        boot=v[:,2]<.24
        assert np.all(w[boot,27:].sum(axis=1)>.98), "leg weights escaped the shin chain"
        w[boot]=initial[boot]
    part["w"]=w[inv].astype("f")
    return step,peak.max()


def correct(base,cache,names):
    f=np.load(cache/"pressure.npz")
    matrices=f["frames"][:,[f["bones"].tolist().index(b) for b in names]]
    for label in ("suit","back"):
        rounds,peak=relax(base[label],matrices,label=="suit")
        print("fit",label,rounds,"max edge growth",round(1000*peak,2),"mm")
