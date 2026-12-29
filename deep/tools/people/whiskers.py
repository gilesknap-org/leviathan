"""Feather the edge of the underlying beard or crop beneath the existing hair cards."""
import sys
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
from PIL import Image
import complexion_maps as atlas


def trim(who):
    actor = atlas.Actor(who)
    beard = who == "anselm"
    atlas.SIZE = 1024
    pos, uv, tri, labels = actor.mesh("beard" if beard else "hair", "_3")
    xyz, pieces = atlas.raster(pos, uv, tri, labels)
    # Merge UV cuts before finding the physical perimeter. Never thin a UV seam.
    verts, inv = np.unique(np.round(pos,2), axis=0, return_inverse=True)
    triangles = inv.ravel()[tri]
    pairs = np.stack([triangles.ravel(), np.roll(triangles,1,axis=1).ravel()],1)
    edges, count = np.unique(np.sort(pairs,axis=1), axis=0, return_counts=True)
    a,b = verts[edges[count==1]].transpose(1,0,2)
    perimeter = np.vstack([a+(b-a)*k/8 for k in range(8)])
    keep = pieces>=0
    points = xyz[keep]
    x,y,z = points.T
    depth, _ = cKDTree(perimeter).query(points)
    # Strands split into clumps as they approach the edge. Full density inside.
    along = x - .28*z*np.sign(x) + 1.55*np.sin(.12*y+.05*x) + .3*np.sin(.3*y-.05*z)
    split = np.sin(along*3.1) + .8*np.sin(along*5.9) + .65*np.sin(along*1.21)
    edge = np.clip((depth+1.35*split-.48)/(5.8 if beard else 4.2),0,1)
    if beard:
        # Stay solid beneath the chin. Break the cheek line only, with
        # thin locks combed down towards the centre of the jaw.
        edge = np.maximum(edge,np.clip((1854-y)/12,0,1))
        along = x*(1+.0018*(1840-y)) + .52*np.sin(.11*y+.31*x)
        split = np.sin(along*3.7) + .7*np.sin(along*5.1) + .65*np.sin(along*1.24)
    result = np.zeros((atlas.SIZE,atlas.SIZE,3),np.uint8)
    result[keep] = (np.column_stack((edge,.5+.18*split, np.ones(len(edge))))*255).astype(np.uint8)
    dist, near = ndimage.distance_transform_edt(~keep,return_indices=True)
    rim = (dist>0)&(dist<=4)
    result[rim] = result[near[0,rim],near[1,rim]]
    path = atlas.ROOT / (who+"_hairline.png")
    Image.fromarray(result).save(path)
    print(who, len(perimeter), len(points), path.stat().st_size)


if __name__=="__main__":
    for name in sys.argv[1:]:
        trim(name)
