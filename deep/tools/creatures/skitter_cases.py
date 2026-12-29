"""Alternative shells. Run in Blender after skitter_finish, on the same cache.

The donor scenes contain weighted geometry only. All borrow the four existing
skin maps and one small common atlas of surface finishes for the new parts.
"""
import json
import struct
import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from lib import build, mesh
from lib.build import smoothstep as sm
from skitter import body_weights
from reskin import read

OUT = HERE.parents[1]/"game/models/creatures"
TAU = 2*np.pi
# Cross-section of a folded lip, capped at both ends. The top six edges
# roll over into the lining. Leave a chamfer on the exposed corners.
CROSS = [(0,-.34),(.035,.03),(.24,.19),(.54,.26),(.84,.16),(.97,.09),
         (1.,0.),(1.,-.40),(.969,-.68),(.68,-.82),(.29,-.81),(.047,-.75)]
PANELS = {"packing":(0,0), "half":(1,0), "bellows":(0,1), "kiln":(1,1)}


def hide_grain(x,y,seed):
    """Worn polygonal creases of unequal length in the stressed skin."""
    rng = np.random.default_rng(seed)
    a,b = np.floor(x).astype(int),np.floor(y).astype(int)
    points = rng.uniform(.04,.96,(96,96,2)).astype(np.float32)
    near = np.full_like(x,100.)
    other = near.copy()
    for u,v in np.ndindex(3,3):
        i,j = a+u-1,b+v-1
        jitter = points[i%96,j%96]
        dist = (x-i-jitter[:,:,0])**2+(y-j-jitter[:,:,1])**2
        other = np.minimum(other,np.maximum(near,dist))
        near = np.minimum(near,dist)
    return np.sqrt(other)-np.sqrt(near)


def atlas():
    """Four padded tiles. Derive tangent normals from the cut or braided relief."""
    w = 512
    maps = {name:np.zeros((2*w,2*w,3),np.float32) for name in ["albedo","orm","normal"]}
    y,x = np.mgrid[:w,:w].astype(np.float32)
    u,v = (x-12)/(w-24),(y-12)/(w-24)
    rng = np.random.default_rng(3044)
    for look,(i,j) in PANELS.items():
        def mix(a,b,t):
            return np.array(a) + (np.array(b)-np.array(a))*np.clip(t,0,1)[:,:,None]
        def wave(x):
            return np.cos(TAU*x)
        def vein(x,r):
            return np.exp(-(np.sin(np.pi*x)/r)**2)
        wear = rng.uniform(-1.,1.,x.shape)
        dust = wave(7*u+v)*wave(10*v-u)+.49*wave(48*u-8*v)
        grit = .51*wear+.23*dust
        rim = sm(.405,.485,v+.009*grit)*sm(.709,.638,v)
        edge = np.exp(-((v-.505-.008*grit)/.013)**2)
        lining = sm(.571,.660,v)
        horn = (.455,.243,.105)
        if look == "packing":
            # The crossing tow alternates at each intersection.
            keel = 1.21*wave(.53*v-.24*u)+.112*dust
            a,b = 10*u-15*v+keel,10*u+15*v+keel+.73*wave(.73*u)
            contact = sm(.017,.16,u)*sm(1.,.68,u)*sm(.54,.28,v)*sm(.018,.133,v)
            over = sm(-.24,.24,wave(.5*a)*wave(.5*b))
            braid = contact*((1-over)*vein(a,.49)+over*vein(b,.49))
            hair = contact*(wave(a*4.)*(1.-over)+wave(b*4.)*over)
            rub = sm(.12,.78,.12+.42*grit+.17*braid+.12*hair+.26*v)
            c = mix((.004,.003,.005),(.075,.055,.053),rub)
            trim = np.maximum(rim*sm(.05,.67,u),sm(.859,.966,u+.036*grit)*sm(.68,.535,v))
            c *= (.46+.55*sm(.04,.17,v))[:,:,None]
            c = mix(c,(.225,.113,.052),trim*(.65+.29*grit+.14*edge))
            c *= (1.-.41*sm(.53,.75,v))[:,:,None]
            relief = -.76*braid + .09*hair + trim*.65
            rough = .59-.11*trim+.07*braid
        elif look == "half":
            nick = vein(u*28+.39*wave(5*v),.17)
            pulse = .42+.34*wave(3*u+1.2*v)+.29*grit
            c = mix((.005,.002,.004),(.043,.017,.016),pulse)
            curl = sm(.400,.535,v+.022*grit)*sm(.99,.83,v)
            growth = vein(13*v+1.3*wave(3*u)+.09*grit,.19)
            c = mix(c,(.181,.069,.053),growth*.24)
            c = mix(c,(.55,.208,.184),curl*(.84+.14*grit-.12*nick))
            # Only two fragments of ticket pulp at the forward hinge.
            for a,b in ((.178,.163),(.214,.195)):
                cut = np.maximum(abs(u-a-.53*(v-b))/.010,abs(v-b)/.017)
                c = mix(c,(.043,.243,.414),sm(1.08,.78,cut+grit*.34))
            relief = .20*wave(5*v+2*u)-.13*nick+.35*curl+.23*growth
            rough = .76-.215*curl
        elif look == "bellows":
            # Scrubbed raised edge, wind-blown fines on the lee of each roll.
            # Flank tension stretches the small split cells into long creases.
            flank = sm(.105,.222,abs(v-.226))
            bend = v+.013*wave(1.65*u+v)+.002*dust
            curl = u+.082*wave(4.25*v+.3*u)+.014*dust+.007*wear
            net = hide_grain(10.1*curl+2.5*flank,56.*bend+1.12*wave(4.*v),27)
            cracks = sm(.093,.003,net)*sm(-.38,.58,dust+.48*grit)
            gather = vein(curl*11+1.62*wave(6*bend)+.11*dust,.34)
            gather *= (.11+.83*flank)*sm(-.71,.24,dust+.23)
            grain = vein(21*bend+1.5*curl+.38*dust,.28)
            ridge = sm(.21,.46,net)*(.44+.25*grit)
            coat = .34+.25*grit+.21*wave(6.*bend+u)+.19*grain+.32*ridge
            c = mix((.005,.003,.003),(.062,.029,.015),coat)
            c *= (1-.57*cracks-.52*gather)[:,:,None]
            wear = sm(.168,.025,u+.031*dust)*(.43+.19*grit+.18*grain)
            c = mix(c,(.167,.072,.029),wear)
            silt = sm(.56,.71,u+.046*dust+.052*grit)*sm(.67,.43,v)
            c = mix(c,(.002,.002,.003),silt*(.63+.17*grit))
            # Expose the red web in broken sections. The pale line follows
            # the torn free edge only where the coal has been rubbed off.
            crease = u+.048*grit+.025*wave(6*v)+.049*cracks-.035*gather
            rim = np.exp(-((crease-.725)/.026)**2)
            edge = rim*sm(.55,-.28,dust)*.47+wear*.12
            lining = np.maximum(sm(.50,.66,v)*sm(1.,.92,v),sm(.714,.798,crease))
            cord = vein(24*v+.56*wave(1.6*u)+.15*dust,.39)
            flesh = mix((.040,.002,.006),(.262,.019,.020),.47+.51*cord+.20*grit)
            c = mix(c,flesh,lining)
            relief = .133*grain+.202*wear-.63*cracks-.81*gather+.27*ridge
            relief = relief*(1-lining)+.36*lining*cord-.39*rim+.19*grit
            rough = .858+.064*silt-.069*wear-.632*lining
        elif look == "kiln":
            # A reach, a swollen knee, then a tapering shin. The brush of
            # ash follows the actual seat on each side of the pinched shell.
            edge = rim*.055
            seat = np.zeros_like(u)
            leg = np.zeros_like(u)
            for idx,centre in enumerate((.204,.485,.760)):
                shank = v-.258
                middle = centre+.037*(idx-1)*shank+.15*abs(shank)
                dist = (u-middle)+.002*grit
                knee = np.hypot((u-centre)/.040,shank/.054)
                radius = .023-.011*sm(.04,.21,abs(shank))
                stamp = sm(radius+.005,radius-.004,abs(dist))*sm(.24,.135,abs(shank))
                leg = np.maximum(leg,np.maximum(stamp,sm(1.06,.86,knee)))
                chalk = sm(.073,.032,abs(dist)+.016*grit+.005*dust)*sm(.234,.118,abs(shank))
                seat = np.maximum(seat,chalk)
            c = mix((.004,.003,.004),(.031,.017,.010),.42+.22*dust+.17*grit)
            c = mix(c,(.262,.185,.128),seat*(.61+.34*grit+.061*dust))
            c = mix(c,(.003,.002,.003),leg)
            relief = -.63*seat-.37*leg+.36*seat*grit+.12*vein(8*v+.3*dust,.18)
            coke = hide_grain(28*u+.25*dust,19*v+.11*grit,18)
            crack = sm(.095,.012,coke)*sm(-.29,.56,dust+.58*grit)
            ash = sm(.22,.52,grit+.105*dust)*(.28+.48*seat)
            c = mix(c,(.184,.138,.102),ash*(1-leg))
            c *= (1-.62*crack)[:,:,None]
            rough = .85+.057*seat+.042*leg
            relief += .29*grit-.67*crack+.14*ash
        c = mix(c,(.048,.005,.009),lining*.64)
        c = mix(c,horn,edge*.55)
        c *= (1+.24*grit)[:,:,None]
        relief += .088*grit+.22*edge
        dy,dx = np.gradient(relief)
        n = np.stack([-dx*.62,-dy*.82,np.ones_like(v)],2)
        tile = np.s_[j*w:(j+1)*w,i*w:(i+1)*w]
        maps["normal"][tile] = .5+.5*n/np.linalg.norm(n,axis=2)[:,:,None]
        maps["albedo"][tile] = c
        maps["orm"][tile] = np.stack([.89-.16*lining+.09*edge,rough+.055*grit,np.zeros_like(v)],2)
    for ch,px in maps.items():
        mesh.save_image(px,OUT/("case_shared_"+ch+".jpg"),ch=="albedo",97)


class Skin:
    def __init__(self, look):
        self.look = look
        self.vertices, self.faces, self.uv = [],[],[]

    def strip(self, rows, vspan=(0.,1.)):
        n,m,_ = np.shape(rows)
        base = len(self.vertices)
        pos = np.reshape(rows,(-1,3))
        self.vertices.extend(pos)
        tri, uv = [],[]
        def face(*corners):
            tri.append([r*m+c%m for r,c in corners])
            uv.append([(r/(n-1), vspan[0]+(vspan[1]-vspan[0])*c/m) for r,c in corners])
        for r in range(n-1):
            for c in range(m):
                face((r,c),(r+1,c),(r,c+1))
                face((r,c+1),(r+1,c),(r+1,c+1))
        if self.look == "bellows" and m == 50:
            # An arch is concave. Pair each top edge with its own underside
            # so the front cap leaves the opening underneath entirely clear.
            for c in range(m//2-1):
                near,far = m-1-c,m-2-c
                face((0,c),(0,c+1),(0,far))
                face((0,c),(0,far),(0,near))
                face((n-1,c),(n-1,far),(n-1,c+1))
                face((n-1,c),(n-1,near),(n-1,far))
        else:
            for c in range(1,m-1):
                face((0,0),(0,c),(0,c+1))
                face((n-1,0),(n-1,c+1),(n-1,c))
        tri,uv = np.array(tri), np.array(uv)
        # A cap needs area in UV space as well as geometry. Pull its inside
        # off the last texel column so the lining catches its own highlights.
        if self.look in ('packing','bellows','kiln') and m == len(CROSS):
            for i in range(2*m*(n-1),len(tri)):
                col = tri[i]%m
                if self.look in ("bellows","kiln"):
                    width,height = np.asarray(CROSS)[col].T
                    uv[i,:,0] = .28+.40*width+.012*height
                    uv[i,:,1] = .69-.080*(height+.3)
                    continue
                inside = vspan[0]+.5*(vspan[1]-vspan[0])
                uv[i,:,0] += np.where(uv[i,:,0]>.5,-1.,1.)*.032*(np.asarray(CROSS)[col,1]+.82)
                uv[i,:,1] = inside+.34*(np.asarray(CROSS)[col,0]-.5)
        a,b,c = pos[tri].transpose(1,0,2)
        if np.sum(a*np.cross(b,c)) < 0:
            tri,uv = tri[:,::-1],uv[:,::-1]
        if self.look == "bellows" and m == 50:
            # Keep the leading edge red and roll the lining over the flank.
            cap = slice(2*m*(n-1),None)
            side = np.minimum(tri[cap]%m, m-1-tri[cap]%m)/24.
            uv[cap,:,0] = .16+.55*side
            uv[cap,:,1] = np.where(tri[cap]%m < 25,.635,.734)
        self.faces.extend(tri+base)
        self.uv.extend((np.array(PANELS[self.look])+.024+.952*uv)*.5)

    def shell(self, shape, sections, thickness):
        rows = []
        for u in sections:
            row = []
            for v,delta in CROSS:
                x,y,z = shape(u,v)
                row.append((x,y,z+delta*thickness))
            rows.append(row)
        self.strip(rows)

    def packing(self):
        # A 35 mm channel between the two tracks. The right lip trails
        # the left so the leading edges cannot catch on the same tooth.
        def tread(s,step,u,v):
            # The leading leaf runs under the rear of the thorax. Each
            # broad foot becomes a thin overhang, staggered on the saddle.
            lead = .244-.211*step+.019*s
            length = .261+.040*step-.027*s
            root = sm(.0,.60,u)
            turn = sm(.68,1.,u)
            span = .141+.038*step+.031*root-.026*turn
            x = .0175+span*v-.027*v**3*(1-root)+.012*turn*(1-v)**2
            y = lead-length*u-.101*v**1.67+.052*v*u
            y -= .033*np.sin(np.pi*u)*np.sin(np.pi*v)
            z = .323+.041*step+.089*root-.018*turn-.010*s
            z += .019*np.sin(np.pi*v)-.040*v**3-.038*(1-v)**3
            z += .009*np.sin(9*v-5*u)*v-.008*np.cos(7*u+1.3*s)*v
            # Sink the outside into the shoulder at the root of each leaf.
            z -= .041*(1-root)*v**2
            return s*x,y,z

        for s in (-1,1):
            for step in range(2):
                self.shell(lambda u,v:tread(s,step,u,v),
                           [0,.06,.14,.23,.34,.47,.59,.72,.87,.95,1],.055)
        # Two twists of a single cut strand compressed into the back groove.
        # Sink both broken ends below the lip, including at full extension.
        for phase in [0.,np.pi]:
            rows=[]
            for u in np.linspace(0,1,24):
                t = u*TAU*3.2+phase
                x,y,z = tread(1,1,.54+.19*u,.06+.88*u)
                z += .011-.021*(1-sm(.02,.17,u)*sm(.98,.89,u))
                rows.append([(x,y+.004*np.cos(t)+.0035*np.cos(a),
                              z+.002*np.sin(t)+.003*np.sin(a))
                             for a in np.arange(5)*TAU/5])
            self.strip(rows,(.48,.58) if phase else (.26,.40))

    def half(self):
        for s in (-1,1):
            def wing(u,v):
                # Half a pitch of offset. Three concave 32 mm bites on each
                # return, with a fresh lip exposed on the underside.
                pitch = .286
                nearest = min(abs(u - (.5 + pitch*(k+.25*s))) for k in (-1,0,1))
                cut = np.sqrt(max(0,1-(nearest/.112)**2))
                tail = np.sin(np.pi*u)**.62
                x = .019+(.153+.035*tail)*v-.032*cut*v**3
                y = .228-.539*u-.075*v**2+.014*np.sin(v*6.)
                z = .382+.026*np.sin(np.pi*v)+.058*v**3+.008*s
                z += .026*tail-.065*(1.-tail)-.066*v**3*cut-.015*cut*v
                return s*x,y,z-(.083-.069*sm(.73,1.,u))*(1-v)**3
            self.shell(wing,np.linspace(0,1,43),.030)

    def bellows(self):
        # Creases follow the ribs down and back. A common curve at each
        # seam keeps the red web continuous as the two sides pucker.
        spans = (.144,.005,-.084,-.232,-.337)
        radii = (.183,.188,.206,.164,.136)
        heights = (.45875,.446,.427,.407,.377)
        def seam(k,x):
            a = abs(x)
            curl = .014*np.sin(5.3*x+k*1.72)+.007*np.sin(11*x-k*1.95)
            if not k:
                return spans[k]-.050*a**3
            tilt = (-.013,.018,-.026,.007)[k-1]
            return spans[k]+tilt*x-.054*a*a+curl*(1-.54*a)

        cross = np.linspace(-1.,1.,25)
        sections = [0,.065,.29,.52,.71,.80,.93,1]
        self.upper_edge = 37
        for k in range(4):
            rows = []
            for u in sections:
                row = []
                for under in (False, True):
                    for x in reversed(cross) if under else cross:
                        a = abs(x)
                        curl = sm(.77,1.,a)
                        pinch = np.sin(6.1*x+1.7*k+2.7*u)*(.004+.005*a)
                        span = (1-u)*radii[k]+u*radii[k+1]+.015*np.sin(np.pi*u)
                        # A return curls under the exposed outside edge.
                        # Terminate inside the old rib, below the shoulder.
                        side = x*(span-.060*curl+.82*pinch)
                        y = (1-u)*seam(k,x)+u*seam(k+1,x)-.014*u**3
                        z = (1-u)*heights[k]+u*heights[k+1]
                        z += .016*np.sin(np.pi*u)-.048*sm(.53,.99,u)
                        z += pinch*sm(.0,.32,u)-.024*a**2
                        z += (-.0275 if under else .0075)*(1-.52*curl)
                        z = z*(1-curl)+(.303-.013*under-.014*u)*curl
                        side *= 1-.073*under*sm(.42,.86,a)
                        row.append((side,y,z))
                rows.append(row)
            self.strip(rows)
            # Move wrinkles along the surface on the next band. Keep both
            # boundaries of the lining continuous across the width.
            tile = self.uv[-(2*len(rows)*len(rows[0])-4):]
            for uv in tile:
                t = (uv[:,1]-.512)/.476
                uv[:,1] += .008*np.sin(37.*t+1.9*k)*np.sin(2*np.pi*t)
        self.start_lip = len(self.vertices)
        def reed(u,v):
            x = 2*v-1
            return x*(.161-.026*u),.167-.187*u-.018*x*x,.374-.030*u-.032*abs(x)**3
        self.shell(reed,sections,.045)
        self.end_lip = len(self.vertices)

    def kiln(self):
        for side in (-1,1):
            def back(u,v):
                # The vents run diagonally into the hide. Leave a compressed
                # ridge of black shell in the centre between each pair.
                d = min(abs(u-k) for k in (.204,.485,.760))
                seat = np.exp(-(d/.063)**2)
                end = sm(.03,.22,u)*sm(1.,.85,u)
                cleft = np.exp(-((u-.49)/.175)**2)
                span = .197-.103*cleft-.038*seat-.031*(1-end)
                x = side*(v*span-.015*(1-v)**2)
                y = .233-.507*u-.089*v**1.23+.033*cleft*v
                z = .397+.033*end+.025*np.sin(np.pi*v)-.065*seat*sm(0,.66,v)
                z -= .036*v**3+.047*(1-end)+.041*cleft*(1-v)**2
                return x,y,z
            self.shell(back,np.linspace(0,1,49),.061)

    def weights(self,v):
        w = body_weights(v)
        if self.look == "bellows":
            # Relative to the chest the abdomen raises the lip by 64 mm
            # on crouch, then retracts it. Transfer just enough to close it.
            lip = slice(self.start_lip,self.end_lip)
            lift = .67*sm(-.012,.095,v[lip,1])
            w["body"][lip] -= lift
            w["abdomen"][lip] += lift
        return w

    def to_mesh(self):
        v,f = np.asarray(self.vertices,np.float32),np.asarray(self.faces,np.int32)
        ob = mesh.new_object("case",v,f)
        layer = ob.data.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv",np.asarray(self.uv,np.float32).ravel())
        build.skin(ob,[(v,f,None,self.weights(v))],[0,len(v)])
        imgs = {}
        for ch in ("albedo","orm","normal"):
            im = bpy.data.images.load(str(OUT/("case_shared_"+ch+".jpg")))
            im.colorspace_settings.name = "sRGB" if ch=="albedo" else "Non-Color"
            imgs[ch] = im
        ob.data.materials.append(mesh.game_material("case_shared", imgs))
        return ob


def share_images(source, target):
    doc,raw = read(source)
    assert not doc.get("animations") and len(doc["meshes"]) == 1
    # Godot resolves relative texture URIs to the existing imported images.
    # Repack only the mesh and bind data, keeping the same accessor order.
    discard = set()
    for im in doc["images"]:
        name = im["name"]
        assert name.startswith(("skitter_", "case_shared_")), name
        discard.add(im.pop("bufferView"))
        im.pop("mimeType")
        im["uri"] = ("" if name.startswith("case_") else "skitter_")+name+".jpg"
    data, views, index = bytearray(), [], {}
    for i,view in enumerate(doc["bufferViews"]):
        if i in discard:
            continue
        index[i] = len(views)
        a = view.get("byteOffset",0)
        view["byteOffset"] = len(data)
        data.extend(raw[a:a+view["byteLength"]])
        data.extend(bytes(-len(data)%4))
        views.append(view)
    for a in doc["accessors"]:
        a["bufferView"] = index[a["bufferView"]]
    doc["bufferViews"] = views
    doc["buffers"][0]["byteLength"] = len(data)
    header = json.dumps(doc,separators=(",",":")).encode()
    header += b" "*(-len(header)%4)
    target.write_bytes(struct.pack("<4sIII4s",b"glTF",2,len(header)+len(data)+28,len(header),b"JSON")
                       + header + struct.pack("<I4s",len(data),b"BIN\0") + data)


def make(look):
    build.load("skitter")
    base = bpy.data.objects["skitter"]
    # Roll the dorsal blades under the new growth. Never touch the separate
    # jaw, sac, six feet or sickles. Decimate only the covered upper shell.
    v = mesh.coords(base.data)
    faces = mesh.triangles(base.data)
    core = np.unique(faces[:9380])
    x,y,z = v[core].T
    fade = sm(.27,.156,y)*sm(-.403,-.29,y)*sm(.29,.37,z)
    v[core,2] -= .81*fade*np.maximum(z-.334,0)
    v[core,0] *= 1-.26*fade*sm(.116,.195,np.abs(x))
    if look == "kiln":
        # Tuck the remnant dorsal leaves into the waist, above the sac.
        waist = np.exp(-((y+.084)/.083)**2)*sm(.255,.323,z)
        v[core,0] *= 1.-.29*waist*sm(.065,.155,abs(x))
    base.data.vertices.foreach_set("co",v.ravel())
    base.data.update()
    subject = Skin(look)
    getattr(subject,look)()
    part = subject.to_mesh()
    selection = base.vertex_groups.new(name="under")
    selection.add(core[fade>.24].tolist(),1.,"REPLACE")
    mod = base.modifiers.new("under", "DECIMATE")
    mod.ratio = (24960-len(subject.faces))/len(faces)
    mod.use_collapse_triangulate = True
    mod.vertex_group = "under"
    mod.vertex_group_factor = 10.
    bpy.context.view_layer.objects.active = base
    bpy.ops.object.modifier_move_to_index(modifier=mod.name,index=0)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    base.vertex_groups.remove(base.vertex_groups["under"])
    ob = mesh.join([base,part],"skitter")
    print("Case",look,"triangles",len(ob.data.polygons),"new shell",len(subject.faces),flush=True)
    assert len(ob.data.polygons) <= 25000
    path = build.CACHE/f"shell_{look}.glb"
    build.export(path)
    share_images(path,OUT/f"skitter_{look}.glb")


if __name__ == "__main__":
    build.reset()
    atlas()
    for name in sys.argv[sys.argv.index("--")+1:] or PANELS:
        make(name)
