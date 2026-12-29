"""Fit sculpted modules to the three damage surfaces. All dimensions in metres, +Y forward."""
from pathlib import Path
import os
import sys
import numpy as np
from transfer import read, write
from tailor import ramp

cache=Path(os.environ["CREATURE_CACHE"])/"shift"
X,Y,Z=np.eye(3)
names=["root","hips","spine","chest","neck","head","jaw","clavicle_r","upperarm_r","hook_fore","hook_blade","deadhand","deadhand_tip","clavicle_l","upperarm_l","forearm_l","hand_l","fingers_l","fingertips_l","thumb_l","parasite","claw_upper_r","claw_fore_r","claw_tip_r","claw_upper_l","claw_fore_l","claw_tip_l","thigh_r","shin_r","foot_r","toe_r","thigh_l","shin_l","foot_l","toe_l"]
groups={"body":["suit","left"],"arm_hook":["swing","right"],"head":["skull","back","claws","leaves"]}


def unit(v):
    return v/np.maximum(1e-9,np.linalg.norm(v,axis=-1,keepdims=True))


def colour(value):
    if isinstance(value,str):
        return np.array(list(bytes.fromhex(value)),float)/255
    return np.array(value,float)


class Kit:
    def __init__(self):
        self.base={}
        self.parts={name:[] for name in groups}
        for group,items in groups.items():
            for part in items:
                a=dict(np.load(cache/(part+".npz")))
                a["rgb"]=np.ones_like(a["v"])
                self.base[part]=a
                self.parts[group].append(a)

    def add(self,group,mat,swatch,bone,v,t,uv):
        v=np.array(v,float)
        rgb=np.broadcast_to(colour(mat),v.shape).copy()
        if group=="body":
            uv=(np.array(uv)*[118,476]+[3965,18+512*swatch])/4096
        else:
            uv=(np.array(uv)*[380,228]+[812+404*swatch,3854])/4096
        w=np.zeros((len(v),35),'f')
        for key,value in ({bone:1} if isinstance(bone,str) else bone).items():
            w[:,names.index(key)]=value
        self.parts[group].append(dict(v=v,t=np.array(t,int),uv=uv,w=w,rgb=rgb))

    def strip(self,group,mat,swatch,bone,rings,closed=False):
        # Each circular section repeats its first sample to split the axial UV seam.
        v=np.array(rings)
        m,n=v.shape[:2]
        idx=np.arange(m*n).reshape(m,n)
        a=idx[:-1,:-1].ravel()
        t=np.vstack((np.column_stack([a,a+1,a+1+n]),np.column_stack([a,a+n+1,a+n])))
        uv=np.array([(j/(n-1),i/(m-1)) for i in range(m) for j in range(n)])
        if closed:
            # Caps get a small independent planar chart.
            for i in [0,m-1]:
                j=idx[i]
                extra=np.stack((np.full(n-3,j[0]),j[1:-2],j[2:-1]),1)
                t=np.vstack((t,extra if i else extra[:,::-1]))
        self.add(group,mat,swatch,bone,v.reshape(-1,3),t,uv)

    def bar(self,group,bone,at,half,radius,col,swatch=1,turn=0.,roll=0.,curve=0.,sag=0.):
        # Rounded panel, slightly bowed away from its backing. Four bevel rings.
        x,y,z=half
        outer=np.array([np.cos(turn),-np.sin(turn),0.])
        f=np.array([np.sin(turn),np.cos(turn),0.])
        r=outer*np.cos(roll)+Z*np.sin(roll)
        u=Z*np.cos(roll)-outer*np.sin(roll)
        rings=[]
        for h,shrink in [(-1,.55),(-.57,0),(.47,0),(.93,.42),(1,.88)]:
            ring=[]
            for k in range(4):
                for a in np.linspace(k*np.pi*.5,(k+1)*np.pi*.5,4):
                    rad=radius*(1-shrink)
                    i=(1 if k in (0,3) else -1)*(x-radius)+np.cos(a)*rad
                    j=(1 if k<2 else -1)*(z-radius)+np.sin(a)*rad
                    arch=1-(i/x)**2
                    ring.append(np.array(at)+r*i+u*(j-sag*arch)+f*(h*y+curve*arch))
            rings.append(ring[::-1]+[ring[-1]])
        self.strip(group,col,swatch,bone,rings,True)

    def cord(self,group,bone,path,width,col,swatch=1,n=7,flat=1,axis=(0,1,0)):
        path=np.array(path,float)
        d=unit(np.gradient(path,axis=0))
        a=unit(np.cross(d,axis))
        b=np.cross(d,a)
        theta=np.linspace(0,2*np.pi,n+1)[None,:,None]
        widths=np.broadcast_to(width,(len(path),))[:,None,None]
        rings=path[:,None,:]+widths*(np.cos(theta)*a[:,None,:]+flat*np.sin(theta)*b[:,None,:])
        self.strip(group,col,swatch,bone,rings,True)

    def flap(self):
        # A curved fold over the old fastening, with a rolled, sewn lower lip.
        t=np.linspace(-1,1,12)
        rings=[]
        dye=[]
        for s,depth in [(0,-.009),(0,-.003),(.085,0),(.43,.003),(.84,.004),(.97,.003),(1,.001),(1,-.008)]:
            edge=(1-t*t)
            u=.061*t*(1-.17*s**6-.08*(1-s)**6)
            h=1.464-.068*s+.062*u-(.007+.010*s)*edge
            bow=.018*edge-.004*np.cos(99*u+2*s)+.004*np.sin(54*u-3*s)
            y=.125-.34*u+bow+depth-.020*(1-s)**5-.009*t**6
            rings.append(np.stack([.101+u,y,h],1))
            dye.extend(np.outer((.69+.22*s+.11*edge)*(.9+.1*np.cos(74*u)),[.34,.38,.41]))
        v=np.vstack(rings)
        m=len(t)
        j=np.arange((len(rings)-1)*m).reshape(-1,m)[:,:-1].ravel()
        faces=np.vstack((np.stack([j,j+1,j+m],1),np.stack([j+m,j+1,j+m+1],1)))
        uv=np.array([(a,b) for b in np.linspace(0,1,len(rings)) for a in np.linspace(.04,.96,m)])
        self.add("body",dye,0,"chest",v,faces,uv)
        for sign in (0,-1):
            side=np.array(rings)[:,sign]
            inner=side-[0,.016,0]
            j=np.arange(len(side)-1)*2
            faces=np.vstack((np.stack([j,j+1,j+2],1),np.stack([j+1,j+3,j+2],1)))
            uv=np.array([(a,b) for b in np.linspace(0,1,len(side)) for a in (.1,.3)])
            self.add("body","403832",1,"chest",np.stack([side,inner],1).reshape(-1,3),faces,uv)
        self.cord("body","chest",rings[-3]+[0,.001,0],.0014,"886e4f",4,5)
        self.bar("body","chest",(.101,.152,1.396),(.008,.004,.008),.007,"b18b53",2,.312)

    def close(self):
        # Let the cloth sag at the centre of the loaded pocket and turn the corners inwards.
        v=self.base["suit"]["v"]
        x,y,z=v.T.copy()
        u=.951*(x-.095)-.309*(y-.092)
        front=.309*(x-.095)+.951*(y-.092)
        h=z-1.365-.069*u
        w=ramp(.072,.052,abs(u))*ramp(.096,.064,abs(h))*ramp(.008,.025,front)
        bow=w*(1-np.minimum(1,(u/.062)**2))
        v[:,2]-=.013*bow+.003*w*np.sin(52*u)
        v[:,1]+=bow*(.009+.004*np.sin(61*h+u*16))-.005*w
        # The body SDF includes a sliver of the base mesh chin on the neck
        # bone. Fold that surface back under the neck before the real jaw moves.
        neck=ramp(1.551,1.587,z)*ramp(.081,.038,abs(x))*ramp(-.056,.019,y)
        v[:,1]-=neck*.058
        v[:,2]-=neck*.039
        self.base["suit"]["rgb"]*=1-neck[:,None]*[.76,.82,.82]
        button=ramp(.020,.009,abs(u))*ramp(.044,.023,abs(h-.04))*ramp(.015,.031,front)
        v[:,1]-=.014*button
        belt=ramp(.059,.031,abs(x))*ramp(.04,.023,abs(z-1.055))*ramp(.135,.153,y)
        v[:,1]-=belt*(.005+.004*(x/.05)**2)
        # Blunt the metal frame, round the catch and recess the tongue.
        self.bar("body","spine",(.001,.159,1.055),(.038,.005,.024),.009,"b49068",6,curve=.003)
        self.bar("body","spine",(.002,.165,1.055),(.029,.003,.016),.006,"695341",3,curve=.002)
        self.bar("body","spine",(.013,.170,1.056),(.020,.003,.004),.003,"ddc29b",2)
        self.flap()
        # Ease the mandible into the loose skin behind it. Keep the upper teeth fixed.
        a=self.base["skull"]
        x,y,z=a["v"].T.copy()
        jaw=ramp(.067,.043,abs(x))*ramp(.018,.071,y)*ramp(1.636,1.609,z+.12*abs(x))*ramp(1.542,1.593,z)
        below=ramp(1.631,1.60,z)*ramp(1.552,1.588,z)*ramp(.048,.087,y)*ramp(.077,.042,abs(x))
        a["v"][:,1]-=.009*below
        a["v"][:,2]+=.005*below
        a["v"][:,0]*=1-.087*below
        weights=a["w"]
        f=ramp(1.649,1.623,z)*ramp(1.541,1.586,z)*ramp(.080,.058,abs(x))*ramp(.004,.043,y)
        weights*=1-f[:,None]
        weights[:,6]+=f*jaw
        weights[:,5]+=f*(1-jaw)
        a["rgb"]*=1-below[:,None]*[.23,.31,.29]
        face=ramp(.024,.075,y)*ramp(1.78,1.75,z)*ramp(1.535,1.601,z)
        a["rgb"]*=1-face[:,None]*[.18,.215,.23]
        edge=ramp(.09,.05,abs(x))*ramp(1.578,1.597,z)*ramp(1.630,1.606,z)
        a["v"][:,2]+=.003*edge
        a["rgb"]*=1-ramp(1.617,1.56,z)[:,None]*[.44,.44,.40]
        from scutes import relief
        relief(self.base["leaves"])
        # Scallop only the exposed growth edge. Both sides of the seam agree.
        a=self.base["leaves"]
        q=a["v"]
        lip=ramp(.210,.278,q[:,0])*ramp(.012,-.085,q[:,1])
        for k in range(5):
            cut=lip*np.exp(-((q[:,2]+.24*q[:,1]-1.354-k*.054)/.009)**2)
            q[:,0]-=.008*cut
            q[:,1]+=.004*cut
            a["rgb"]+=cut[:,None]*[.32,.17,.05]

    def gather(self,group):
        pieces=self.parts[group]
        v,uv,w,c=[np.vstack([a[key] for a in pieces]) for key in ("v","uv","w","rgb")]
        shifts=np.cumsum([0]+[len(a["v"]) for a in pieces])
        t=np.vstack([a["t"]+k for a,k in zip(pieces,shifts)])
        retain=np.concatenate([a.get("retain",np.ones(len(a["v"]))) for a in pieces])
        deposits=None
        if "mineral" in pieces[0]:
            deposits=np.vstack([a["mineral"] for a in pieces])
        # Give end caps an independent non-degenerate chart inside their swatch.
        q=uv[t]
        ab,ac=q[:,1]-q[:,0],q[:,2]-q[:,0]
        flat=np.where(abs(ab[:,0]*ac[:,1]-ab[:,1]*ac[:,0])<1.e-14)[0]
        if len(flat):
            ind=t[flat].ravel()
            t[flat]=np.arange(len(v),len(v)+len(ind)).reshape(-1,3)
            v,w,c=[np.vstack([d,d[ind]]) for d in (v,w,c)]
            retain=np.r_[retain,retain[ind]]
            if deposits is not None:
                deposits=np.vstack([deposits,deposits[ind]])
            extra=uv[ind].copy().reshape(-1,3,2)
            extra[:]=extra.mean(axis=1,keepdims=True)+np.array([[0,0],[.00008,0],[0,.00008]])
            uv=np.vstack([uv,extra.reshape(-1,2)])
        # Area weighted normals across texture seams, also for warped cloth.
        _,ix=np.unique(np.round(v,6),axis=0,return_inverse=True)
        ix=ix.ravel()
        normal=np.zeros((ix.max()+1,3))
        p=v[t]
        n=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0])
        for k in range(3):
            np.add.at(normal,ix[t[:,k]],n)
        normals=unit(normal)[ix]
        normals[np.linalg.norm(normals,axis=1)<.5]=Z
        j=np.argsort(-w,axis=1,kind="stable")[:,:4]
        w=np.take_along_axis(w,j,1)
        w/=w.sum(1,keepdims=True)
        to_gltf=lambda a: (a[:,[0,2,1]]*[1,1,-1]).astype("<f4")
        assert len(v)<65536
        rgb=np.clip(c,0,1)**2.2
        result=dict(POSITION=to_gltf(v),NORMAL=to_gltf(normals),TEXCOORD_0=uv.astype("<f4"),
                    WEIGHTS_0=w.astype("<f4"),JOINTS_0=j.astype("u1"),indices=t.astype("<u2"),
                    COLOR_0=np.round(np.column_stack([rgb,retain])*255).astype("u1"))

        if deposits is not None:
            result["TEXCOORD_1"]=deposits.astype("<f4")
        return result

    def save(self,path,variant):
        doc,old=read(cache/"blank.glb")
        access=doc["accessors"]
        views=doc["bufferViews"]
        blocks={}
        total=0
        for mesh in doc["meshes"]:
            p,=mesh["primitives"]
            values=self.gather(mesh["name"])
            total+=len(values["indices"])
            for k,d in values.items():
                if k=="TEXCOORD_1":
                    p["attributes"][k]=len(access)
                    access.append(dict(bufferView=len(views),componentType=5126,type="VEC2"))
                    views.append(dict(buffer=0,target=34962))
                if k=="COLOR_0":
                    p["attributes"][k]=len(access)
                    access.append(dict(bufferView=len(views),componentType=5121,type="VEC4",normalized=True))
                    views.append(dict(buffer=0,target=34962))
                i=p["indices"] if k=="indices" else p["attributes"][k]
                a=access[i]
                a["count"]=d.size if k=="indices" else len(d)
                if k=="POSITION":
                    a.update(min=d.min(0).tolist(),max=d.max(0).tolist())
                blocks[a["bufferView"]]=d.tobytes()
        print(path.name,total,"triangles",flush=True)
        assert total<=60000
        skip=set()
        for im in doc["images"]:
            i=im["bufferView"]
            if variant:
                skip.add(i)
            elif not im["name"].endswith("_emit"):
                blocks[i]=(cache/(im["name"]+".jpg")).read_bytes()
        if variant:
            # This mesh is a skin for the base Host scene. Even external file URIs
            # cause Godot to recompress the same seven images per modified outfit.
            # Inherit those exact materials at dress time instead.
            for field in ("images","samplers","textures"):
                doc.pop(field,None)
            doc["materials"]=[dict(name=m["name"],doubleSided=True) for m in doc["materials"]]
            # The live model supplies its own clips. Drop animation keys from a costume.
            doc.pop("animations")
            keep={doc["skins"][0]["inverseBindMatrices"]}
            for mesh in doc["meshes"]:
                p,=mesh["primitives"]
                keep.update(p["attributes"].values())
                keep.add(p["indices"])
            remap={k:v for v,k in enumerate(sorted(keep))}
            doc["accessors"]=[access[k] for k in sorted(keep)]
            for mesh in doc["meshes"]:
                p,=mesh["primitives"]
                p["attributes"]={k:remap[v] for k,v in p["attributes"].items()}
                p["indices"]=remap[p["indices"]]
            skin=doc["skins"][0]
            skin["inverseBindMatrices"]=remap[skin["inverseBindMatrices"]]
            skip.update(set(range(len(views)))-{a["bufferView"] for a in doc["accessors"]})
        data=bytearray()
        packed=[]
        remap={}
        for i,view in enumerate(views):
            if i in skip:
                continue
            remap[i]=len(packed)
            off=view.get("byteOffset",0)
            raw=blocks[i] if i in blocks else old[off:off+view["byteLength"]]
            view.update(byteOffset=len(data),byteLength=len(raw))
            data+=raw+bytes(-len(raw)%4)
            packed.append(view)
        doc["bufferViews"]=packed
        for a in doc["accessors"]:
            a["bufferView"]=remap[a["bufferView"]]
        write(doc,data,path)


if __name__=="__main__":
    for number in sys.argv[1:]:
        kit=Kit()
        kit.close()
        if number!="plain":
            from crew import dress
            row=dress(kit,number)
        from load_fit import correct
        correct(kit.base,cache,names)
        if number!="plain" and row.get("rider"):
            from colony import alter
            alter(kit,row["rider"])
            if row.get("trade"):
                from late import wear
                wear(kit,row["trade"])
        path=cache/("host.glb" if number=="plain" else "miner_%s.glb"%number)
        kit.save(path,number!="plain")
