"""Bake small linear expression-safe maps for the original skinned UV islands.

From deep, run tools/run.sh python python3 tools/people/complexion_maps.py olwen kit ...
Requires numpy, scipy, Pillow. Source and destination in game/models/people.
"""
from pathlib import Path
import json
import struct
import sys
import numpy as np
from scipy import ndimage
from scipy.sparse import coo_matrix, csgraph
from PIL import Image

ROOT = Path(__file__).resolve().parents[2] / "game/models/people"


class Actor:
    def __init__(self, who):
        self.who = who
        self.file = (ROOT / (who+".glb")).read_bytes()
        size, = struct.unpack_from("<I", self.file, 12)
        self.info = json.loads(self.file[20:20+size])
        self.start = 28 + size

    def array(self, i):
        entry = self.info["accessors"][i]
        view = self.info["bufferViews"][entry["bufferView"]]
        assert "byteStride" not in view
        fmt = {5121:"u1", 5123:"<u2", 5125:"<u4", 5126:"<f4"}[entry["componentType"]]
        n = entry["count"]
        offset = self.start + view.get("byteOffset", 0) + entry.get("byteOffset", 0)
        width = {"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[entry["type"]]
        return np.frombuffer(self.file, fmt, n*width, offset).reshape(n, width)

    def mesh(self, name, material):
        mesh = next(m for m in self.info["meshes"] if m["name"]==name)
        p = next(p for p in mesh["primitives"] if self.info["materials"][p["material"]]["name"]==self.who+material)
        a = p["attributes"]
        pos = self.array(a["POSITION"])*1000
        uv = self.array(a["TEXCOORD_0"])
        tri = self.array(p["indices"]).reshape(-1,3)
        edges = coo_matrix((np.ones(tri.size), (tri.ravel(), np.roll(tri,1,axis=1).ravel())), shape=(len(pos),len(pos)))
        count, labels = csgraph.connected_components(edges, directed=False)
        return pos, uv, tri, labels

SIZE = 1536


def raster(pos, uv, tri, labels):
    """Interpolate the rest surface in each UV island. The result follows every morph."""
    coords = np.zeros((SIZE,SIZE,3), np.float32)
    pieces = np.full((SIZE,SIZE), -1, np.int32)
    texels = uv*SIZE-.5
    for f in tri:
        p = texels[f]
        x0, y0 = np.maximum(0, np.ceil(p.min(0)).astype(int))
        x1, y1 = np.minimum(SIZE, 1 + np.floor(p.max(0)).astype(int))
        if x0>=x1 or y0>=y1:
            continue
        (ax, ay), (bx, by) = p[1:] - p[0]
        det = ax*by - bx*ay
        if abs(det) < 1e-6:
            continue
        x = np.arange(x0,x1,dtype=np.float32)-p[0,0]
        y = np.arange(y0,y1,dtype=np.float32)[:,None]-p[0,1]
        u, v = (by*x-bx*y)/det, (ax*y-ay*x)/det
        j,i = np.nonzero((u>=0) & (v>=0) & (u+v<=1))
        a,b,c = pos[f]
        coords[j+y0,i+x0] = a+(b-a)*u[j,i,None]+(c-a)*v[j,i,None]
        pieces[j+y0,i+x0] = labels[f[0]]
    return coords, pieces


def skin(points, age, seed):
    """X, Y, Z in mm from the midpoint between the eyeballs. Facing -Z."""
    x, y, z = points.T
    a = abs(x)
    def area(cx,cy,rx,ry):
        return np.exp(-((a-cx)/rx)**2-((y-cy)/ry)**2)*np.clip(1-z/55,0,1)
    def mottling(size):
        return ndimage.map_coordinates(field, (points/size).T, order=1, mode="grid-wrap")
    field = np.random.default_rng(seed).normal(0,1,(79,81,73)).astype(np.float32)
    cheek = area(44,-20,23,18)
    nose = area(0,-30,17,17)
    lids = area(33,0,19,10)
    lips = area(0,-70,24,6)
    # Vary capillary colour separately from luminosity. Soft, cooler temples and jaw.
    flush = .20*cheek + .21*nose + .19*lips - .17*lids - .11*area(56,16,23,25) - .12*area(27,-83,41,23)
    flush += .055*mottling(8.0) + .035*mottling(2.5)
    luminance = .5 - .14*lids - .10*area(32,9,22,10) - .15*lips
    luminance -= .10*area(7,-36,10,4) + .10*area(0,-83,24,5)
    # Small broken creases radiate from the outer corner and fade into the cheek.
    lines = np.zeros_like(y)
    for slope in (-.62,-.34,-.1,.21):
        dy = y+2.5 - slope*(a-43) + .55*mottling(4.)
        lines += (np.exp(-(dy/.46)**2) - .40*np.exp(-((dy+.78)/.64)**2))*area(53,-4,9,13)
    for level in (31,39,47):
        dy = y-level-1.7*np.sin(x*.084+level*.2)-.45*mottling(8)
        lines += .55*(np.exp(-(dy/.65)**2)-.48*np.exp(-((dy+1)/.8)**2))*area(12,38,28,20)
    luminance -= .16*age*lines
    mottled = mottling(1.55)
    freckles = np.clip((mottled-1.17)*2,0,1) * (cheek + .7*nose + age*.4*area(44,13,26,35))
    luminance += .025*mottling(4.2) + .029*mottled - .22*freckles + .026*mottling(.65)
    return np.stack((.5+flush, luminance, .2*lips),axis=1)


def head_map(who):
    actor = Actor(who)
    pos, uv, tri, labels = actor.mesh("head", "_2")
    sizes = np.bincount(labels)
    # human.eyes creates a pole and eight rings of twenty points. The adjacent
    # sockets are deeper than the corneas. Neither a blink nor speech moves UVs.
    eyes = [i for i,n in enumerate(sizes) if n == 161 and np.ptp(pos[labels==i,2]) < 20]
    assert len(eyes)==2, who
    poles = [pos[labels==i][pos[labels==i,2].argmin()] for i in eyes]
    origin = np.mean(poles, axis=0) + np.array([0,0,14], np.float32)
    coords, pieces = raster(pos, uv, tri, labels)
    good = pieces >= 0
    image = np.zeros((SIZE,SIZE,3),np.float32)
    image[:,:,:2] = .5
    age = dict(olwen=.87,kit=.04,lamb=.71,dobbs=1.,anselm=.28,vance=.40)[who]
    image[good] = skin(coords[good]-origin, age, sum(map(ord, who)))
    if who == "anselm":
        # In this rig the two lip edges meet at 1847 mm in the unposed
        # head. Put the occlusion on the moving skin, never across the gap.
        x,y,z = coords[good].T
        width = np.clip((26-np.abs(x))/5,0,1)*np.clip((-z-158)/9,0,1)
        seam = y - (1847.2 - .002*x*x)
        shadow = np.exp(-(seam/1.35)**2)
        tips = np.clip(.52+.32*np.sin(4.5*x+.31*y)+.22*np.sin(2.7*x-.24*y),0,1)
        fringe = np.clip((seam-3.2-3.1*tips)*.75,0,1)*np.clip((14-seam)*.4,0,1)
        image[good,1] -= width*(.33*shadow+.23*fringe)
    for i,pole in zip(eyes,poles):
        use = pieces==i
        radius = np.ptp(pos[labels==i,0])*.5
        eye = (coords[use,:2]-pole[:2])/radius
        image[use] = np.column_stack((.5+.48*eye, np.ones(len(eye))))
    # Two 4x21 arches and the 6x7 tongue from human.teeth. Exclude unrelated
    # islands of the same size by their position within the mouth.
    for i in np.flatnonzero((sizes==84) | (sizes==42)):
        centre=pos[labels==i].mean(0) - origin
        if abs(centre[0]) < 5 and -105 < centre[1] < -50:
            image[pieces==i, 2] = .76 if sizes[i]==84 else .56
    # Eight texels of gutter before mip generation, with neutral arms elsewhere.
    distance, near = ndimage.distance_transform_edt(~good,return_indices=True)
    rim = (distance > 0)&(distance <= 8)
    image[rim] = image[near[0,rim],near[1,rim]]
    if who == "olwen":
        # A broad change of vertical normal across both raised cheeks turns
        # into a dark shelf in raking light. Soften only that roll, not the jaw.
        x,y,z = (coords-origin).transpose(2,0,1)
        cheeks = np.exp(-((np.abs(x)-37)/32)**4-((y+29)/22)**4)
        nose = .57*np.exp(-(x/20)**4-((y+28)/14)**4)
        mask = np.maximum(cheeks,nose)*np.clip((38-z)/31,0,1)
        mask *= good & (image[:,:,2]<.25)
        mask[rim] = mask[near[0,rim],near[1,rim]]
        image = np.dstack((image,1-.97*mask))
    out = ROOT / (who+"_detail.png")
    Image.fromarray(np.round(image.clip(0,1)*255).astype(np.uint8)).save(out)
    print(who, "eyes at", np.round(poles,2), "mm", out.stat().st_size, "bytes", flush=True)


if __name__ == "__main__":
    for name in sys.argv[1:]:
        head_map(name)
