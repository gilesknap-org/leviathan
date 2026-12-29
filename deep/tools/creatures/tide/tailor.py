"""Anatomical colour and weight corrections on the exported cage, in metres.

The main surfacing lives in paint.py. Here we can match the garment pattern to
the *final* surface, including its seams, without rerunning a Cycles projection.
"""
import sys
import io
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from transfer import read, write


def ramp(a,b,v):
    s = np.clip((v-a)/(b-a),0,1)
    return s*s*(3-2*s)


def array(doc, data, index):
    a = doc["accessors"][index]
    view = doc["bufferViews"][a["bufferView"]]
    assert "byteStride" not in view
    off = view.get("byteOffset", 0) + a.get("byteOffset", 0)
    dtype = {5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}[a["componentType"]]
    n = {"VEC2":2,"VEC3":3,"VEC4":4,"SCALAR":1}[a["type"]]
    return np.frombuffer(data, dtype, count=a["count"]*n, offset=off).reshape((-1,3 if n==1 else n))


def jaw(doc, data, p, v):
    # Upper arcade stays with the skull. The mandible takes the lower lip.
    x,y,z = v.T
    area = (z>1.55)&(z<1.69)&(y>-.005)&(abs(x)<.105)
    bones = [doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]]
    attrs = p["attributes"]
    joints = array(doc,data,attrs["JOINTS_0"])
    weights = array(doc,data,attrs["WEIGHTS_0"])
    under = ramp(.067,.035,abs(x))*ramp(.014,.058,y)
    mandible = ramp(1.632,1.615,z+.11*abs(x))*under*ramp(1.572,1.586,z)
    chin = ramp(1.593,1.576,z)*ramp(.010,.059,y)
    f = np.maximum(mandible,chin*under*ramp(1.556,1.582,z))
    h = ramp(1.565,1.615,z)
    joints[area] = [bones.index(k) for k in ("jaw","head","neck","chest")]
    weights[area] = np.stack((f,h*(1-f),(1-h)*(1-f),0*f),1)[area]


def chart(v,u,t,size):
    # Find the owning triangle once per texel, then invert its local UV basis.
    uv = (u if u.ndim==3 else u[t])*size
    dest = Image.new("I",(size,size),0)
    draw = ImageDraw.Draw(dest)
    faces = uv.astype(int).reshape((-1,6)).tolist()
    for i,face in enumerate(faces,1):
        draw.line(face+face[:2],i,width=5)
    for i,face in enumerate(faces,1):
        draw.polygon(face,fill=i)
    ids = np.asarray(dest)
    for row in range(0,size,128):
        iy,ix = np.nonzero(ids[row:row+128])
        iy += row
        if not len(ix):
            continue
        index = ids[iy,ix]-1
        a,b,c = uv[index].transpose(1,0,2)
        x,y = ix.astype('f')+.5-a[:,0],iy.astype('f')+.5-a[:,1]
        bx,by = (b-a).T
        cx,cy = (c-a).T
        det = bx*cy-by*cx
        det[abs(det)<1e-6]=1.
        j = np.clip((x*cy-y*cx)/det,0,1)
        k = np.clip((y*bx-x*by)/det,0,1-j)
        A,B,C = v[t[index]].transpose(1,0,2)
        yield (iy,ix), (A + j[:,None]*(B-A) + k[:,None]*(C-A)).T


def dye(c,mask,pigment):
    c += mask[:,None]*(np.asarray(pigment,'f')-c)


def face(c,x,y,z,stage):
    r,g,b = c.copy().T
    # Creases down from the alae. Deepen the temple beneath the helmet.
    under = ramp(.06,.088,y)*ramp(1.565,1.608,z)*ramp(1.806,1.743,z)
    orbit = ((x+.0356)/.026)**2+((z-1.713)/.019)**2
    dye(c,.34*under*np.exp(-orbit),[57,40,47])
    groove = np.exp(-((abs(x)-.016-(1.67-z)*.49)/.0032)**2-((z-1.653)/.024)**2)
    dye(c,.31*under*groove,[71,54,47])
    iris = np.hypot(x+.0358,z-1.7126)
    lid = ramp(.015,.010,abs(x+.0358)+1.9*abs(z-1.712))*ramp(.091,.095,y)
    dye(c,.44*lid*ramp(.005,.007,iris),[181,163,145])
    dye(c,.40*lid*ramp(.006,.0045,iris),[96,124,132])
    dye(c,.83*lid*ramp(.0033,.0023,iris),[17,19,29])
    spot = np.hypot(x+.0382,z-1.7142)
    dye(c,.97*lid*ramp(.00135,.00048,spot),[248,241,222])
    # Fissures between the incisors and a less uniform gum line.
    teeth = ramp(.040,.028,abs(x))*ramp(.079,.097,y)*ramp(1.650,1.630,z)*ramp(1.593,1.611,z)
    gaps = abs(np.sin(385*x+14*(z-1.629)))
    stain = teeth*ramp(115,174,g)
    dye(c,stain*(.16+.57*ramp(.32,.04,gaps)),[61,36,29])
    dye(c,teeth*ramp(21,80,r-g)*.34,[83,21,25])
    # Scraped horn. Keep the broad plate darker than shell edges and bone.
    horn = ramp(-3,14,b-r)*ramp(15,62,b)*ramp(197,134,b)
    c *= 1-horn[:,None]*np.array([.26,.25,.18],'f')
    if stage>=2:
        # Let the neck fall into the occlusion beneath the jaw.
        throat = ramp(1.627,1.559,z)*ramp(1.484,1.53,z)*ramp(.091,.046,y)*ramp(.114,.065,abs(x))
        dye(c,throat*.78,[58,29,29])
        # Wine-coloured mantle intervals between the mouths.
        plate = ramp(1.76,1.806,z)*ramp(.016,.041,x)*ramp(1.902,1.844,z)*ramp(-.045,.027,y)
        dye(c,plate*ramp(128,182,b)*.33,[148,125,92])
    if stage>=3:
        weather(c,x,y,z,horn)


def weather(c,x,y,z,horn):
    r,g,b = c.copy().T
    # Growth follows the transverse curve of the thorax. Break the ridge line
    # on chipped plates, allow the longest runs on the broad back.
    a = np.arctan2(x,-y-.045)
    growth = z+.27*y+.34*abs(x)+.006*np.sin(18*a+22*z)
    flake = .5+.24*np.sin(124*x-30*z)+.21*np.sin(132*z+84*y+3*np.sin(24*a))
    shell = horn*ramp(.09,-.02,y)*ramp(1.03,1.17,z)
    band = abs(np.sin(42*growth+1.5*np.cos(a*2)))
    dye(c,shell*ramp(.27,.06,band)*flake*.69,[162,143,99])
    dye(c,shell*ramp(.78,.99,band)*.35,[21,27,26])
    # Fine transverse layers on the tips. Keep the pale face untouched.
    outside = np.maximum.reduce([ramp(.096,.144,abs(x)),ramp(-.035,-.097,y),ramp(1.855,1.901,z)])
    bone = outside*ramp(123,176,b)*ramp(118,182,g)
    dye(c,bone*(.27+.21*flake+.17*np.sin(650*growth)),[119,85,51])
    # Flooded capillaries over the temple and cheek.
    skin = ramp(.081,.094,y)*ramp(1.769,1.722,z)*ramp(1.622,1.671,z)*ramp(-.005,-.042,x)*ramp(-.081,-.066,x)
    bed = skin*ramp(57,111,g)
    path = x+.054+.27*(z-1.684)+.0023*np.cos(288*z)+.001*np.sin(617*z)
    branch = path-.56*abs(z-1.688)+.0016*np.sin(331*z)
    vessels = ramp(.0015,.0001,np.minimum(abs(path),abs(branch)))
    dye(c,bed*(.11+.27*vessels),[59,66,75])
    # Dry dust in the socket and bruising along the tendon at the cheek.
    socket = np.exp(-((x-.035)/.023)**2-((z-1.712)/.021)**2)*ramp(.060,.091,y)
    dye(c,socket*ramp(96,152,b)*.47,[88,38,37])
    dye(c,ramp(1.717,1.668,z)*ramp(1.561,1.625,z)*ramp(.060,.086,y)*ramp(48,107,r-g)*.24,[66,25,29])



def suit(c,x,y,z,stage):
    # The radio pouch is turned 18 degrees and lies across one reflective stripe.
    r,g,b = c.copy().T
    u = .951*(x-.084)-.309*(y-.091)
    v = .309*(x-.084)+.951*(y-.091)
    h = z-1.344-.07*u
    fabric = ramp(.015,.024,v)*ramp(.062,.056,abs(u))*ramp(.078,.071,abs(h))
    edge = np.maximum(abs(u)-.048,abs(h+.025)-.036)
    seam = ramp(.003,.0005,abs(edge))
    thread = ramp(.0,.47,np.cos((u+h)*1130))*ramp(.0014,.0006,abs(edge))
    dye(c,fabric*seam*.74,[17,13,17])
    dye(c,fabric*thread*.83,[174,151,106])
    # Faded hazard twill, interrupted where the pocket creases.
    canvas = ramp(.038,.025,abs(u))*ramp(.013,.011,abs(h+.027))*fabric
    angle = (u-.55*h)*261
    dye(c,canvas*.84,[17,21,30])
    dye(c,canvas*ramp(-.3,.05,np.cos(angle))*.73,[207,156,66])
    flap = ramp(.048,.040,abs(h-.046))*fabric
    dye(c,flap*ramp(.003,.001,abs(h-.027))*.55,[67,37,25])
    # Cargo pocket welt and topstitching. A dirty line where the leg folds.
    u = abs(x)-.117
    edge = np.maximum(abs(u)-.050,abs(z-.681)-.045)
    pocket = ramp(.078,.096,y)*ramp(.068,.054,abs(u))*ramp(.086,.066,abs(z-.680))
    dye(c,pocket*ramp(.006,.001,abs(edge))*.55,[73,35,19])
    thread = ramp(.0019,.0004,abs(edge))*ramp(-.23,.22,np.cos(980*(u+z)))
    dye(c,pocket*thread*.85,[243,184,117])
    # The coal dust on a cuff carries down onto the uppers.
    boot = ramp(.24,.14,z)
    dirt = np.sin(x*382+3*np.cos(72*z))+np.sin(519*y+z*211)+np.sin(x*819-124*z)
    dye(c,boot*ramp(.03,.008,z+.003*dirt)*.76,[32,26,23])
    dye(c,boot*ramp(43,91,r-g)*.90,[60,45,36])
    dye(c,boot*ramp(.003,.0007,abs(z-.029-.028*y))*.59,[112,94,70])
    # Oxide in shadow, a faded sun-bleached crown over the shoulder.
    duck = ramp(12,63,r-g)*ramp(-2,30,g-b)*ramp(.21,.43,z)*ramp(1.62,1.48,z)
    dye(c,duck*(.08+.22*ramp(1.48,.38,z)),[62,48,38])



def finish(kind,source,out,stage):
    doc,data = read(source)
    data = bytearray(data)
    updated = {}
    if kind=="host":
        import finishes
        finishes.convert(doc,data,updated)
    for m in doc["meshes"]:
        name = m["name"]
        p, = m["primitives"]
        attr = p["attributes"]
        v = array(doc,data,attr["POSITION"])[:,[0,2,1]].copy()
        v[:,1]*=-1
        t = array(doc,data,p["indices"])
        uv = array(doc,data,attr["TEXCOORD_0"])
        if kind == "host":
            if name == "arm_hook" or (name=="body" and stage<2):
                continue
            if name == "head":
                jaw(doc,data,p,v)
            action = face if name == "head" else suit
        else:
            from detail import carapace
            action = carapace
        mat = doc["materials"][p["material"]]
        index = mat["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        im = doc["images"][doc["textures"][index]["source"]]
        key = im["bufferView"]
        view = doc["bufferViews"][key]
        offset = view["byteOffset"]
        image = Image.open(io.BytesIO(data[offset:offset+view["byteLength"]]))
        pixels = updated.get(key)
        if pixels is None:
            pixels = np.array(image)
            if kind=="host":
                finishes.glaze(pixels,"host_body")
        mask = t
        for ij,xyz in chart(v,uv,mask,image.width):
            c = pixels[ij].astype('f')
            action(c,*xyz,stage)
            if kind=="host":
                (finishes.copper if name=="head" else finishes.uniform)(c,*xyz)
            pixels[ij] = np.clip(c+.5,0,255).astype('uint8')
        if kind=="skitter":
            from detail import bands
            bands(pixels,stage)
        buf = io.BytesIO()
        Image.fromarray(pixels).save(buf,format="JPEG",quality=95,subsampling=0)
        updated[key] = buf.getvalue()
    binary=bytearray()
    for i,view in enumerate(doc["bufferViews"]):
        offset = view.get("byteOffset",0)
        raw = updated.get(i,data[offset:offset+view["byteLength"]])
        view["byteOffset"] = len(binary)
        view["byteLength"] = len(raw)
        binary.extend(raw)
        binary.extend(bytes(-len(binary)%4))
    write(doc,binary,out)


if __name__=="__main__":
    kind,source,out,*stage = sys.argv[1:]
    finish(kind,Path(source),Path(out),int(stage[0]) if stage else 4)
