"""Finish the packed skitter on the actual game surface, after the tissue bake."""
import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from lib import build, mesh, noise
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


def surface_texels(me, extent):
    # Work across UV seams in object space. Disjoint projection cages make
    # this independent of the lighting and of the overhanging shell.
    tri = mesh.triangles(me)
    piece = np.rint(mesh.take(me, "piece")).astype(int)
    select = piece[tri[:, 0]] >= 2
    pos = mesh.coords(me)[tri[select]]
    pos[:,:,0] -= 5*piece[tri[select]]
    uv = np.empty(6*len(tri), np.float32)
    me.uv_layers[0].data.foreach_get("uv", uv)
    uv = uv.reshape(-1,3,2)[select]*extent - .5
    xyz = np.zeros((extent,extent,3), np.float32)
    index = np.zeros((extent,extent), np.int8)
    for (a,b,c), points, group in zip(uv,pos,piece[tri[select,0]]):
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
        index[y[keep],x[keep]] = group
        xyz[y[keep],x[keep]] = np.stack([1-s[keep]-t[keep],s[keep],t[keep]],1) @ points
    # Extend into the same padding reserved for the source bake.
    for i in range(10):
        for axis in range(2):
            for step in (-1,1):
                donor = np.roll(index,step,axis)
                add = (index==0)&(donor>0)
                index[add] = donor[add]
                xyz[add] = np.roll(xyz,step,axis)[add]
    assert np.sum(index==9) > 20000
    return index, xyz


def blades(points, groups):
    # Paint in the segment's own coordinates. Let the collar curl around
    # the tendon, and sweep successive layers of horn towards the edge.
    x,y,z = points.T
    length = np.array([0,0,.058,.30,.27,.25,.17,.20,.27],np.float32)[groups]
    t = z/length
    claw = (groups==5)|(groups==8)
    grain = noise.noise(points,.008,46)
    chips = noise.noise(points,.0035,3)
    bend = np.sin(2.94*t)*np.where(groups==8,.062,.021)
    radial = np.where(claw,x-bend,x-.022*np.sin(t*np.pi))
    side = np.abs(y)
    wave = z-.51*radial+.28*side+.0035*grain+.0008*chips
    arch = wave*117+.41*np.sin(29*z+41*x+groups)
    ridge = np.exp(-(np.sin(np.pi*arch)/.36)**2)
    flake = sm(.365,.602,chips+.47*grain)*sm(.22,.71,ridge+.73*grain)
    mouth = np.minimum(wave, np.where(claw,1.,length-z+.27*x-.25*side))
    dirt = np.exp(-((mouth-.015)/.009)**2)*(.83+.35*grain)
    tendon = sm(.018,.002,mouth)*sm(.02,-.016,radial)
    # Only the hone and the end of the hook cut through to pale horn.
    bevel = np.where(claw,sm(.009,.001,side)*sm(.025,.045,z)*sm(.003,-.016,radial),
                     sm(.031,.069,radial)*sm(.018,.005,side))
    worn = np.where(claw,sm(.61,.978,t-1.65*radial+.054*grain),0.)
    scar = flake*sm(.018,.055,radial+.03*t)
    wear = np.clip(.34*bevel+.78*worn+.235*scar,0,1)
    coat = (.32+.11*grain+.088*chips)*(1-.44*ridge)*(1-.74*dirt)
    relief = .36*ridge+.07*grain-.64*scar-.28*dirt+.12*bevel
    return coat,wear,tendon,relief


def vessels(points):
    # Thin capillaries branch off two stems in the exposed dorsal wall.
    x,y,z = points.T
    arch = sm(.275,.332,z)
    curve = (.041+.019*np.sin(36*y+2.)+.007*np.cos(68*y))*(1+.65*sm(-.35,-.415,y))
    branch = np.zeros_like(x)
    for side in [-1,1]:
        d = side*x-curve+.009*side
        stem = np.exp(-(d/.0031)**2)
        for i in range(4):
            u = y+.275+.036*i+.012*side
            a = d*(-1 if i%2 else 1)
            path = u+.70*a+.004*np.sin(135*a+2*i)
            stem += .76*np.exp(-(path/.0019)**2)*sm(-.002,.007,a)*sm(.07,.017,a)
        branch = np.maximum(branch,stem)
    return arch*np.clip(branch,0,1)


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
    outer = (rgb*lumen[:,None]*.83+.17*old).clip(0,1)
    # The underside and the window between the dorsal leaves see different
    # depths of the same chamber. The curled inclusion sits below the wall.
    spot = np.exp(-((x-.013)/.075)**2-((y+.289)/.052)**2)
    q,p = (x-.003)/.047,(y+.282)/.038
    larva = np.exp(-((np.hypot(q,p)-.73)/.28)**2)*sm(.70,-.15,q-.67*p)
    ember = np.clip((.07+.85*spot+.065*filament+.17*grain)*(1-.77*larva),0,1)
    through = np.stack([.045+.56*ember,.006+.215*ember**2,.002+.018*ember],1)
    view = sm(.264,.326,z)[:,None]
    return (outer*(1-view)+through*view)*(1-.80*vessels(points)[:,None])


def finish():
    cache = build.CACHE
    build.reset()
    low, = build.read_objects(cache / "skitter_uv.blend")
    index, xyz = surface_texels(low.data,2048)
    area = index==9
    pts = xyz[area]
    limbs = (index>0)&(index<9)
    coat,wear,tendon,relief = blades(xyz[limbs],index[limbs])
    capillary = vessels(pts)
    height = np.zeros_like(index,dtype=np.float32)
    height[limbs], height[area] = relief, .34*capillary
    dy,dx = np.gradient(height)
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
    for ch in ("albedo","orm","normal","emit"):
        name = "skitter_"+ch+".jpg"
        im = read(cache/"tex"/name,ch in ("orm","normal"))
        if ch == "albedo":
            shell = (1-sm(.10,.39,b))*(1-sm(.1,.63,r))
            horn = sm(.11,.43,b)*(1-sm(.18,.62,r))
            tip = sm(.29,.59,im[:,:,2])
            im *= (1-.55*shell-.48*horn*(1-.65*tip))[:,:,None]
            soft = np.maximum(tendon,sm(.18,.62,r[limbs]))
            tint = im[limbs]*(.15+coat[:,None]*[.73,.51,.38])
            ground = .64*tint+.36*coat[:,None]*[.068,.023,.012]
            plate = ground+(np.array([.54,.324,.151])-ground)*wear[:,None]
            tissue = .79*im[limbs]+np.array([.071,.005,.002])*tendon[:,None]
            im[limbs] = plate+(tissue-plate)*soft[:,None]
            im[area] *= [.68,.62,.57]*(1.-.75*capillary[:,None])
        elif ch == "orm":
            im[limbs,1] = np.clip(.45+.21*im[limbs,1]-.12*wear-.20*soft,.23,.69)
            im[area,1] = .335-.082*capillary
        elif ch == "normal":
            im[:,:,0] -= dx*.26
            im[:,:,1] -= dy*.26
            im[:,:,2] = .5+np.sqrt(np.maximum(0,.25-(im[:,:,0]-.5)**2-(im[:,:,1]-.5)**2))
        else:
            im[area] = light(pts,im[area])
        img = mesh.save_image(im,folder/name,ch in ("albedo","emit"),97)
        # Avoid suffixed filenames in the glTF image table after loading
        # the source and the result into the same Blender session.
        src = bpy.data.images[name]
        src.filepath = str(folder/name)
        src.reload()
        bpy.data.images.remove(img)
    build.save("skitter")


if __name__ == "__main__":
    finish()
