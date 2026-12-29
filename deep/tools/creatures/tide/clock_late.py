"""LATER. Display robust centres across four orders, plus single-frame extremes."""
from collections import defaultdict
from pathlib import Path
from statistics import median
import sys

groups=defaultdict(list)
for line in Path(sys.argv[1]).read_text().splitlines():
    if line.startswith("LATER room "):
        _,_,depth,name,*values=line.split()
        groups[("room",float(depth),name)].append(list(map(float,values)))
    elif line.startswith("LATER bench "):
        _,_,kind,depth,which,*values=line.split()
        groups[(kind,float(depth),"crew" if which=="0" else kind)].append(list(map(float,values)))
    elif line.startswith("LATER memory"):
        print(line)
    elif "SCRIPT ERROR:" in line or "SHADER ERROR:" in line:
        raise ValueError(line)

assert len(groups)==24 and all(len(items)==4 for items in groups.values())
print("LATER scene, depth, group, median ms, p95 ms, max ms, draws, primitives, delta from crew ms")
for (scene,d,name),items in sorted(groups.items()):
    centre,upper,peak,draws,primitives=zip(*items)
    base=median(v[0] for v in groups[(scene,d,"crew")])
    print(scene,d,name,"%.3f %.3f %.3f %d %d %+.3f"%(
        median(centre),median(upper),max(peak),median(draws),median(primitives),median(centre)-base))
