"""LATER. Compare the final GLB data to each corresponding fitted miner."""
import json
from pathlib import Path
import sys
import numpy as np
from transfer import read
from validate import samples

m=Path("game/models/creatures")


def meshes(name):
    doc,data=read(m/("miner_"+name+".glb"))
    out={}
    for mesh in doc["meshes"]:
        p,=mesh["primitives"]
        out[mesh["name"]]={k:samples(doc,data,v) for k,v in
                            dict(**p["attributes"], indices=p["indices"]).items()}
    return out


def floats(table,key,n):
    spec,b=table[key]
    assert spec["componentType"]==5126
    return np.frombuffer(b,"<f4",count=n*spec["count"],offset=spec.get("byteOffset",0)).reshape(-1,n)


rows=json.loads((m/"host.looks.json").read_text())["looks"]
trades=[r for r in rows if "trade" in r.get("parts",{})]
assert len(trades)==14
for row in trades:
    trade=row["parts"]["trade"]
    name=row["name"]
    if sys.argv[1:] and name not in sys.argv[1:]:
        continue
    assert row["weight"]==0 and name==trade+row["parts"]["cut"]
    base=meshes(row["parts"]["cut"])
    new=meshes(name)
    assert base.keys()==new.keys()
    peak=0.
    for key,mesh in new.items():
        for stream in ("indices","JOINTS_0","WEIGHTS_0","TEXCOORD_0"):
            assert base[key][stream]==mesh[stream],(name,key,stream)
        move=floats(mesh,"POSITION",3)-floats(base[key],"POSITION",3)
        length=np.linalg.norm(move,axis=1)
        assert np.isfinite(length).all() and length.max()<=.08
        peak=max(peak,length.max())
        minerals=floats(mesh,"TEXCOORD_1",2)
        assert len(minerals)==len(move) and np.isfinite(minerals).all()
        dose=minerals[:,0 if trade=="storm" else 1]
        assert dose.min()>=0 and dose.max()<=1
        if trade=="storm":
            assert minerals[:,1].max()<0
        else:
            assert minerals[:,0].max()==0
    print(name,"matching topology, joints, UVs and weights, maximum movement in mm",round(float(peak)*1000,3))
