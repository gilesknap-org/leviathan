"""Open the donor's four 10 by 25 fan charts, keeping the luminous UV coordinates."""
import io
import numpy as np
from PIL import Image,ImageDraw,ImageFilter


def sample(grid,u,v):
    u,v = np.clip(u,0,1)*9,np.clip(v,0,1)*24
    i,j = np.minimum(u.astype(int),8),np.minimum(v.astype(int),23)
    a,b = (u-i)[...,None],(v-j)[...,None]
    return (1-a)*((1-b)*grid[i,j]+b*grid[i,j+1])+a*((1-b)*grid[i+1,j]+b*grid[i+1,j+1])


def rebuild(old,faces,images,doc):
    grids = []
    for start in range(13300,15028,432):
        ids = np.unique(faces[start:start+432]).reshape(10,25)
        assert ids[-1,-1]-ids[0,0]==249
        grids.append(ids)
    parts = {k:[v] for k,v in old.items()}
    indices = [np.vstack([faces[:13300],faces[15028:]])]
    count = len(old["POSITION"])
    skin = Image.new("L",(2048,2048))
    veins = Image.new("L",skin.size)
    wet = Image.new("L",skin.size)
    tone = Image.new("L",skin.size)
    for k,ids in enumerate(grids):
        front = k%2==0
        rng = np.random.default_rng(197+k//2)
        m,n = 18,57
        u,v = np.meshgrid(np.linspace(0,1,m),np.linspace(0,1,n),indexing="ij")
        pos = sample(old["POSITION"][ids],u,v)
        N = sample(old["NORMAL"][ids],u,v)
        N /= np.maximum(np.linalg.norm(N,axis=2,keepdims=True),.001)
        # Root folds stand proud, the fan thins towards frayed ends.
        tooth = rng.uniform(-.014,.012,n)
        tooth[[9,18,26,37,43]] = [-.021,-.041,-.022,-.033,-.030]
        pos[:,:,2] -= u**4*tooth[None,:]*np.sin(np.pi*v)**.8
        pos += N*(.009*(1-u)**2+.0025*np.sin(v*41+3*u)**2*(1-u))[...,None]
        grid=np.arange(m*n).reshape(m,n)+count
        a = grid[:-1,:-1].ravel()
        f = (a[:,None]+[0,n,n+1,0,n+1,1]).reshape(-1,3)
        indices.append(f if front else f[:,::-1])
        count += m*n
        du,dv = np.gradient(pos,axis=(0,1))
        norm = np.cross(du,dv)*(1 if front else -1)
        norm /= np.maximum(np.linalg.norm(norm,axis=2,keepdims=True),1e-7)
        weights = np.zeros((10,25,len(doc["skins"][0]["joints"])))
        np.put_along_axis(weights,old["JOINTS_0"][ids],old["WEIGHTS_0"][ids],axis=2)
        weights = sample(weights,u,v)
        bones = np.argsort(-weights,axis=2)[:,:,:4]
        weights = np.take_along_axis(weights,bones,axis=2)
        for label in old:
            if label=="POSITION": x=pos
            elif label=="NORMAL": x=norm
            elif label=="WEIGHTS_0": x=weights/weights.sum(axis=2,keepdims=True)
            elif label=="JOINTS_0": x=bones
            else: x=sample(old[label][ids],u,v)
            parts[label].append(x.reshape(m*n,-1))
        chart = old["TEXCOORD_0"][ids]*2048
        def path(a,b):
            return list(map(tuple,sample(chart,np.asarray(a),np.asarray(b))))
        def line(target,a,b,col,width):
            ImageDraw.Draw(target).line(path(a,b),fill=col,width=width,joint="curve")
        t = np.linspace(0,1,81)
        for i in range(301):
            q = i/300
            x = t*0+q
            line(skin,x,t,255,5)
            line(wet,x,t,round(225*(1-q)**1.3),5)
            line(tone,x,t,round(120+78*q),5)
        for i,root in enumerate([.09,.245,.46,.61,.74,.94]):
            b = root+.018*np.sin(9*t+k//2+i)+.004*np.sin(27*t+i)
            line(veins,t,b,182,2)
            for j in range(3):
                st = .25+.2*j+rng.uniform(-.046,.046)
                x = st+t*rng.uniform(.21,.39)
                y = np.interp(st,t,b)+t*(.097 if (j+i)%2 else -.093)+.009*np.sin(t*9)
                line(veins,x,y,150,2)
                line(veins,x[28]+t*.16,y[28]+.031*t+.004*np.cos(12*t),119,1)
    def field(im,sigma):
        return np.asarray(im.filter(ImageFilter.GaussianBlur(sigma)),dtype='f')/255
    area=field(skin,1.2)
    linework=field(veins,.72)
    edge=field(veins,3.6)
    film=field(wet,2.3)
    red=field(tone,1.2)
    for image in doc["images"][:4]:
        label=image["name"].split("_")[-1]
        if label=="emit":
            continue
        j=image["bufferView"]
        p=np.array(Image.open(io.BytesIO(images[j])).convert("RGB"),dtype='f')
        if label=="albedo":
            p *= [.91,.84,.87]
            flesh = p*.35+red[...,None]*[210,60,37]+film[...,None]*[22,5,9]
            p += (flesh-p)*area[...,None]
            p *= 1-(.67*linework+.54*edge)[...,None]
        if label=="orm":
            p[:,:,1] = np.clip(p[:,:,1]*.72+70,91,219)*(1-area)+(155-105*film+12*linework)*area
        if label=="normal":
            dy,dx = np.gradient(linework*.38+edge*.84)
            p[:,:,:2] = 128+(p[:,:,:2]-128)*(.58-.26*area)[...,None]+np.stack([-dx,dy],2)*166
        buf=io.BytesIO()
        Image.fromarray(np.clip(p,0,255).astype("uint8")).save(buf,format="JPEG",quality=94,subsampling=0)
        images[j]=buf.getvalue()
    return {k:np.vstack(v) for k,v in parts.items()},np.vstack(indices)
