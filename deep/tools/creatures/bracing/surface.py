"""Metric lofts. All measurements are in the original Blender rig, +Y forward."""
import numpy as np
import bpy
from mathutils.bvhtree import BVHTree
from lib.noise import noise
from lib.rig import V, unit

patches = []
BODY, SAC, LEAF = "body", "sac", "mantle"
SHOE, CHALK = "body__brace__timber", "body__deposit__chalk"


def normal(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def spline(points, n):
    p = np.array(points, float)
    t = np.linspace(0, len(p)-1, n+1)
    i = t.astype(int).clip(max=len(p)-2)
    t = (t-i)[:, None]
    a, b, c, d = (p[(i+k).clip(0, len(p)-1)] for k in [-1, 0, 1, 2])
    return b + .5*t*(c-a + t*(2*a-5*b+4*c-d + t*(3*(b-c)+d-a)))


def surface(xyz, finish, bone, group=BODY, density=1., wrap=True, reverse=False):
    rows, cols = np.array(xyz.shape[:2])-1
    dv, du = np.gradient(xyz, axis=(0,1))
    if wrap:
        du[:, 0] = du[:, -1] = xyz[:, 1]-xyz[:, -2]
    normals = normal(np.cross(du, dv))
    if reverse:
        normals *= -1
    ids = np.arange(xyz.shape[0]*xyz.shape[1]).reshape(xyz.shape[:2])[:-1,:-1].flatten()
    f = ids[:,None]+np.array([[0,1,cols+2],[0,cols+2,cols+1]]).reshape(1,-1)
    f = f.reshape(-1,3)
    if reverse:
        f = f[:, ::-1]
    def metric(axis):
        lengths = np.linalg.norm(np.diff(xyz,axis=axis),axis=-1).sum(axis=axis)
        return density*np.percentile(lengths,77)
    patches.append(dict(points=xyz, normals=normals, faces=f, bone=bone, finish=finish, group=group,
                        size=(metric(1),metric(0))))


def tube(points, radii, finish, bone, n=10, m=12, guide=(1,0,0), flat=1.,
         group=BODY, density=1., keel=0., grain=.0):
    """Tapered, transported sections with the seam on the sheltered side."""
    c = spline(points, n)
    tangent = normal(np.gradient(c, axis=0))
    u = []
    prev = V(guide)
    for t in tangent:
        if abs(t@unit(prev))>.995:
            prev = np.eye(3)[np.argmin(abs(t))]
        prev = unit(prev-t*(prev@t))
        u.append(prev)
    u = np.array(u)
    v = np.cross(tangent,u)
    r = np.maximum(spline(np.array(radii).reshape(len(radii),-1), n),.00035)
    a = np.linspace(-np.pi,np.pi,m+1)[None,:,None]
    section = u[:,None]*np.cos(a)*r[:,0,None,None] + v[:,None]*np.sin(a)*r[:,-1,None,None]*flat
    if keel:
        section *= 1+keel*(np.maximum(np.cos(a),0)**8 + .12*np.cos(4*a))
    xyz = c[:,None]+section
    if grain:
        xyz += section*noise(xyz.reshape(-1,3),.043,3).reshape(n+1,m+1,1)*grain
    surface(xyz,finish,bone,group,density)
    return xyz


def bulb(c, radii, finish, bone, n=10, m=16, group=BODY, density=1., lean=0.):
    a = np.linspace(-np.pi,np.pi,m+1)[None,:]
    t = np.linspace(-1.566,1.566,n+1)[:,None]
    p = np.stack([np.cos(t)*np.cos(a),np.cos(t)*np.sin(a),np.sin(t)+0*a],2)*radii
    p[:,:,2] += lean*p[:,:,1]
    surface(c+p,finish,bone,group,density)


def occlusion(samples):
    """Two Blender ray fields. The folded mantle never casts onto the timber socket."""
    for omit in [(SHOE,CHALK),(LEAF,CHALK)]:
        nodes = [p for p in patches if p["group"] not in omit]
        v, f, offset = [], [], 0
        for p in nodes:
            v.append(p["points"].reshape(-1,3))
            f.append(p["faces"]+offset)
            offset += len(v[-1])
        geo = bpy.data.meshes.new("Braced")
        geo.from_pydata(np.vstack(v).tolist(), [], np.vstack(f).tolist())
        geo.update()
        assert not geo.validate()
        tree = BVHTree.FromPolygons(np.vstack(v).tolist(),np.vstack(f).tolist(),all_triangles=True)
        bpy.data.meshes.remove(geo)
        j = np.arange(samples)+.5
        z = 1-2*j/samples
        dirs = np.stack([np.cos(j*2.4)*np.sqrt(1-z*z),np.sin(j*2.4)*np.sqrt(1-z*z),z],1)
        for p in nodes:
            if "ao" in p:
                continue
            rows,cols = p["points"].shape[:2]
            normals = p["normals"].reshape(-1,3)
            start = p["points"].reshape(-1,3)+normals*.001
            strength = (normals@dirs.T).clip(0,1)
            loss = np.zeros(len(start))
            for i,j in zip(*np.where(strength>.04)):
                d = tree.ray_cast(start[i],dirs[j],.145)[3]
                if d is not None:
                    loss[i] += strength[i,j]*(1-d/.145)
            a = (1-loss/strength.sum(axis=1).clip(.1)).reshape(rows,cols)
            p["ao"] = .64*a+.09*sum(np.roll(a,i,axis) for axis in [0,1] for i in [-1,1])
    for p in patches:
        p.setdefault("ao",np.ones(p["points"].shape[:2]))
