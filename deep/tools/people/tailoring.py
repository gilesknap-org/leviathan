"""Seams and wear where the cut panels of the original clothes meet.

From deep use tools/run.sh python python3 tools/people/tailoring.py olwen kit ...
"""
import sys
import numpy as np
from scipy import ndimage
from PIL import Image
import complexion_maps as atlas

GARMENTS = {"shirt", "apron", "suit", "waistcoat", "jumper", "cardigan", "trousers",
            "braces", "tie", "belts", "gloves", "rope", "vance_clothes"}


def tailor(who):
    actor = atlas.Actor(who)
    atlas.SIZE = 1024
    n = atlas.SIZE
    design = np.zeros((n,n,3),np.uint8)
    valid = np.zeros((n,n),bool)
    for mesh in actor.info["meshes"]:
        name = mesh["name"]
        if name not in GARMENTS:
            continue
        material = "_home" if who=="vance" else ""
        if not any(actor.info["materials"][p["material"]]["name"]==who+material for p in mesh["primitives"]):
            continue
        pos, uv, tri, labels = actor.mesh(name, material)
        xyz, parts = atlas.raster(pos,uv,tri,labels)
        face = parts>=0
        valid |= face
        # Large panels have a line of topstitching, recessed just inside the fold.
        dist = ndimage.distance_transform_edt(face)
        weight = np.clip((ndimage.maximum_filter(dist,17)-4.)*.23,0.,1.)
        dy,dx = np.gradient(ndimage.gaussian_filter(dist,1.8))
        y,x = np.nonzero(face)
        across = dist[face]
        angle = np.abs(dx[face]) < np.abs(dy[face])
        along = np.where(angle, x, y) / 3.55
        thread = np.clip(1.25*np.cos(6.283*along)+.62,0,1)*np.exp(-((across-3.7)/.75)**2)
        wear = np.exp(-((across-1.5)/1.45)**2)
        crease = np.exp(-((across-3.0)/1.08)**2)
        # Keep the fibre pattern below the wear so outlying cloth stays quiet.
        knit = name in ("jumper","cardigan")
        col = (np.clip(.50 + (.29*wear + .48*thread - .25*crease)*weight[face],0,1)*255).astype(np.uint8)
        design[face] = np.stack([col,np.full_like(col,255 if knit else 94),np.full_like(col,255)],1)
    d, pull = ndimage.distance_transform_edt(~valid,return_indices=True)
    rim = (d>0)&(d<=3)
    design[rim] = design[pull[0,rim],pull[1,rim]]
    path = atlas.ROOT / (who+"_tailoring.png")
    Image.fromarray(design).save(path)
    print(path.name, valid.sum(), path.stat().st_size)


if __name__=="__main__":
    for name in sys.argv[1:]:
        tailor(name)
