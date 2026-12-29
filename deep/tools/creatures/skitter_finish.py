"""Finish the packed skitter on the actual game surface, after the tissue bake."""
import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from lib import build, mesh
from lib.build import smoothstep as sm
import skitter_model as model


def read(path, data=False):
    im = bpy.data.images.load(str(path), check_existing=False)
    im.colorspace_settings.name = "Non-Color"
    w, h = im.size
    assert w == h and w > 0, path
    px = np.empty(w*h*4, np.float32)
    im.pixels.foreach_get(px)
    bpy.data.images.remove(im)
    src = px.reshape(h,w,4)[:,:,:3].copy()
    if data:
        return src
    return np.where(src <= .04045, src / 12.92, ((src + .055) / 1.055) ** 2.4)


def bladder_texels(me, extent):
    # Work across UV seams in object space. Disjoint projection cages make
    # this independent of the lighting and of the overhanging shell.
    tri = mesh.triangles(me)
    piece = np.rint(mesh.take(me, "piece")).astype(int)
    select = piece[tri[:, 0]] == 9
    pos = mesh.coords(me)[tri[select]]
    pos[:,:,0] -= 45
    uv = np.empty(6*len(tri), np.float32)
    me.uv_layers[0].data.foreach_get("uv", uv)
    uv = uv.reshape(-1,3,2)[select]*extent - .5
    xyz = np.zeros((extent,extent,3), np.float32)
    for (a,b,c), points in zip(uv, pos):
        i,j = np.maximum(np.ceil(np.minimum(a,np.minimum(b,c))).astype(int),0)
        u,v = np.minimum(np.floor(np.maximum(a,np.maximum(b,c))).astype(int)+1,extent)
        if u <= i or v <= j:
            continue
        y,x = np.mgrid[j:v,i:u]
        p,q = b-a,c-a
        det = p[0]*q[1]-p[1]*q[0]
        if abs(det)<1.e-5:
            continue
        s = ((x-a[0])*q[1]-(y-a[1])*q[0])/det
        t = (p[0]*(y-a[1])-p[1]*(x-a[0]))/det
        keep = (s>=0)&(t>=0)&(s+t<=1)
        xyz[y[keep],x[keep]] = np.stack([1-s[keep]-t[keep],s[keep],t[keep]],1) @ points
    # Extend into the same padding reserved for the source bake.
    for i in range(10):
        for axis in range(2):
            for step in (-1,1):
                shift = np.roll(xyz, step, axis)
                add = (xyz[:,:,2]==0)&(shift[:,:,2]!=0)
                xyz[add] = shift[add]
    mask = xyz[:,:,2] != 0
    assert mask.sum() > 20000
    return mask, xyz[mask]


def light(points, old):
    x,y,z = points.T
    shadows = model.sac_masks(points,None,None,None)["brood"]
    # Two translucent walls. Leave a darker holdfast and a narrow rim,
    # a soft orange-to-honey transition, and curved suspended shadows.
    high = (z-.236)/.110
    pole = np.clip(1.-high*high,0.,1.)
    pool = np.exp(-((x-.040)/.135)**2-((z-.243)/.089)**2)
    filament = .5+.5*np.cos(103*x+56*y-58*z+1.6*np.sin(48*z-29*y))
    grain = np.clip(old[:,0]-.38,-.38,.32)
    heat = np.clip(.13+.61*pole+.21*pool+.035*filament+.22*grain,0,1)
    lumen = (.135+.545*heat)*(.97-.76*shadows)
    rgb = np.stack([.90+.10*heat,.055+.30*heat**1.8,.005+.027*heat**2],1)
    return (rgb*lumen[:,None]*.83+.17*old).clip(0,1)


def finish():
    cache = build.CACHE
    build.reset()
    low, = build.read_objects(cache / "skitter_uv.blend")
    area, pts = bladder_texels(low.data,2048)
    build.load("skitter")
    skin = bpy.data.objects["skitter"].data
    t = mesh.triangles(skin)
    v = mesh.coords(skin)
    body = np.unique(t[:9380])
    assert abs(v[body,1].min()+.467) < .03
    # The aftmost shell edge used to cross the pole of the organ, leaving
    # two flat black facets there. Pull it under the preceding scale.
    smooth = mesh.Lap(len(v),t).blur(v,2)
    fold = sm(-.360,-.451,v[body,1])[:,None]
    v[body] += fold*(.44*(smooth[body]-v[body])+[0,.024,.023])
    skin.vertices.foreach_set("co",v.ravel())
    skin.update()
    masks = read(HERE.parents[1]/"game/models/creatures/skitter_living.png",True)
    masks = np.repeat(np.repeat(masks,2,axis=0),2,axis=1)
    for axis in range(2):
        masks = (np.roll(masks,-1,axis)+2*masks+np.roll(masks,1,axis))*.25
    r,g,b = np.moveaxis(masks,2,0)
    # Leave the blade tips light. The shell is darkest where the horn
    # has not worn down yet. Preserve the oxblood in the flexible joints.
    folder = cache/"polished"
    folder.mkdir(exist_ok=True)
    for ch in ("albedo","orm","emit"):
        name = "skitter_"+ch+".jpg"
        im = read(cache/"tex"/name,ch=="orm")
        if ch == "albedo":
            shell = (1-sm(.10,.39,b))*(1-sm(.1,.63,r))
            horn = sm(.11,.43,b)*(1-sm(.18,.62,r))
            tip = sm(.29,.59,im[:,:,2])
            im *= (1-.55*shell-.48*horn*(1-.65*tip))[:,:,None]
            im[area] *= [.72,.65,.60]
        elif ch == "orm":
            im[area,1] = .335
        else:
            im[area] = light(pts,im[area])
        img = mesh.save_image(im,folder/name,ch!="orm",97)
        # Avoid suffixed filenames in the glTF image table after loading
        # the source and the result into the same Blender session.
        src = bpy.data.images[name]
        src.filepath = str(folder/name)
        src.reload()
        bpy.data.images.remove(img)
    build.save("skitter")


if __name__ == "__main__":
    finish()
