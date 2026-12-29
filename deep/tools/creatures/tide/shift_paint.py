"""Finish the two existing atlases once. The ten skins use the same texture objects."""
import os
from pathlib import Path
import io
import numpy as np
from PIL import Image, ImageFilter
from tailor import array, ramp, chart, dye
from transfer import read
import pallor
import scutes

root=Path(os.environ["CREATURE_CACHE"])/"shift"


def hands(c, xyz, basis, channel):
    pose=basis["pose"]
    pos=(xyz.T-pose[:3,3])@pose[:3,:3]
    x,y,z=pos.T
    chains=basis["knuckles"]
    z=z-chains[2,0,2]+.072
    joint=0.
    for knuckle in chains.reshape(-1,3):
        joint=np.maximum(joint,np.exp(-np.sum(((pos-knuckle)/.014)**2,axis=1)))
    nails=0.
    for nail,chain in zip(basis["nails"],chains):
        axis=chain[3]-chain[2]
        axis/=np.linalg.norm(axis)
        off=pos-nail
        along=off@axis
        width=np.linalg.norm(off-along[:,None]*axis,axis=1)
        nails=np.maximum(nails, ramp(1.18,.79,(along/.0068)**4+(width/.005)**3))
    forks=y+.006-.23*(z-.025)+.0031*np.sin(72*z+1.8)+.0007*np.cos(248*z)
    veins=np.minimum(abs(forks),abs(forks-.52*(z-.016))+.001*ramp(.02,-.01,z))
    network=ramp(.0024,.0005,veins)*ramp(-.005,.008,x)*ramp(.10,.048,z)
    grit=np.sin(y*661+np.sin(342*x)+41*z)+np.sin(817*z+6*np.cos(294*x))+.62*np.cos(x*1674+318*z)
    coal=np.clip(.22+.15*grit+.18*np.sin(z*122+6*np.cos(y*72)),0,1)
    if channel=="orm":
        c[:,1]=np.clip(156+22*coal-67*nails-27*joint,70,211)
        c[:,2]=0
        return
    r,g,b=c.copy().T
    shade=np.clip((.45*r+.33*g+.22*b)/185,.25,1.06)
    skin=np.stack([117+19*joint+6*grit,81-14*joint+3*grit,69-5*joint+3*grit],1)
    dye(c,ramp(22,91,g),skin*shade[:,None])
    dye(c,network*.48,[37,54,62])
    dye(c,coal*(.26+.43*ramp(.061,.138,z)),[28,20,21])
    dye(c,nails*.87,[133,102,78])
    dye(c,nails*(1-nails)*2.8,[38,23,20])


def swatches(a,at,ch):
    # Body uses an empty right margin. Hair and root strips share the scute gutter.
    for k in range(8):
        rows,cols=(slice(512*k,512*(k+1)),slice(3952,4096)) if at=="host_body" else (slice(-256,None),slice(800+404*k,1204+404*k))
        h,w=a[rows,cols].shape[:2]
        y,x=np.indices((h,w),dtype="f")
        u,v=x/w,y/h
        seed=np.random.default_rng(378+k)
        grain=seed.standard_normal((h,w)).astype('f')
        if at=="host_body":
            # Canvas, hide, nickel, rubber, cord, waxed oilskin, buckle face, binding.
            value=[174,136,155,84,184,150,184,148][k]
            rough=[210,139,96,149,200,117,113,197][k]
            metal=229 if k in (2,6) else 0
            relief=.32*grain+.29*np.sin(38*v+5*np.cos(6*u))
            if k==4:
                relief+=np.sin((u+v)*96)*.92
            if k in (4,7):
                # Salt crust on the folded hem and two irregular bands of
                # oil wicked up the webbing from the keeper and torn sleeve.
                grain_line=.021*np.sin(41*u+13*v)+.013*np.sin(66*v+9*u)+.005*grain
                pool=ramp(.14,.026,abs(v-.218-.062*np.sin(5*u)-grain_line))
                oil=ramp(.26,.052,np.hypot(.55*(u-.27),v-.72)+grain_line)
                rubbed=ramp(.23,.065,np.minimum(u,1-u)+grain_line)
                dark=.44*pool+.47*oil+.20*rubbed+.15*ramp(.48,.86,np.sin(42*u+3*grain_line))
                value=value*(.93-.75*dark)
                rough=rough-52*dark
                relief+=.53*dark+.45*np.sin(224*u+1.75*np.sin(22*v))
            if k==1:
                border=ramp(.26,.07,np.minimum(u,1-u))
                cracks=border*ramp(.83,.994,np.sin(154*v+8*u+1.4*np.cos(33*u+18*v)+.23*grain))
                value=value+26*border-72*cracks
                relief+=border*.61-1.82*cracks
            if k in (0,5,7):
                hem=ramp(.11,.03,np.minimum(u,1-u))
                relief+=.78*hem+np.sin(v*172)*hem*.39
                value=value-38*hem+24*hem*ramp(.15,.92,np.cos(v*172))
        else:
            value,rough,metal=177,151,0
            wave=u+.028*np.sin(v*5.6+k)+.009*np.cos(v*14+7*u)
            relief=np.sin(251*wave)+.54*np.sin(736*wave+4*np.cos(18*v))+.25*grain
            if k==0:
                value=199
                rough=81
                relief=.12*grain+.5*np.sin(23*u+4*np.cos(18*v))
            else:
                value=value+27*relief-51*(1-v)**3
        if at=="host_parasite" and k in (6,7):
            # Purl gutters alternate with raised ribs. Avoid the old zigzag
            # highlight by holding each wale perpendicular to the folded brim.
            angle=2*np.pi*(u*33+.026*np.sin(v*41+8*u))
            rib=np.cos(angle)
            relief=1.4*rib+.24*np.cos(92*v+np.sin(angle))+.29*grain
            value=158+12*rib+7*np.cos(194*v+.7*rib)
            rough=221
        if ch=="albedo":
            val=value+grain*6+relief*5
            c=np.stack([val,val*.97,val*.926],2)
        elif ch=="orm":
            c=np.stack([218+grain*3,rough+grain*8,metal+0*x],2)
        else:
            dy,dx=np.gradient(relief)
            c=np.stack([128+dx*12,128+dy*12,254+x*0],2)
        a[rows,cols]=np.clip(c,0,255)


def bake():
    doc,binary=read(root/"blank.glb")
    for im in doc["images"]:
        at,channel=im["name"].rsplit("_",1)
        if channel=="emit":
            continue
        view=doc["bufferViews"][im["bufferView"]]
        src=Image.open(io.BytesIO(binary[view["byteOffset"]:][:view["byteLength"]]))
        a=np.array(src)
        if at=="host_body":
            # Remove unresolved detail where the cloth was baked over a coarse twill.
            if channel in ("normal","albedo"):
                mask=Image.open(root/(at+"_living.png")).getchannel(2).resize(src.size)
                soft=src.filter(ImageFilter.GaussianBlur(1.55 if channel=="normal" else 1.24))
                a=np.array(Image.composite(soft,src,mask))
        else:
            a[-256:,:755]=np.clip(scutes.chart(channel),0,255)
        if channel!="normal":
            name,part,count=("body","left",3400) if at=="host_body" else ("arm_hook","right",2350)
            basis=dict(np.load(root/(part+"_basis.npz")))
            m=next(m for m in doc["meshes"] if m["name"]==name)
            p,=m["primitives"]
            v,uv=[array(doc,binary,p["attributes"][k]) for k in ("POSITION","TEXCOORD_0")]
            v=v[:,[0,2,1]].copy()
            v[:,1]*=-1
            t=array(doc,binary,p["indices"])[-count:]
            for ij,xyz in chart(v,uv,t,4096):
                c=a[ij].astype("f")
                hands(c,xyz,basis,channel)
                a[ij]=np.clip(c+.5,0,255)
        pallor.apply(doc,binary,a,at=="host_body",channel)
        swatches(a,at,channel)
        Image.fromarray(a).save(root/(im["name"]+".jpg"),quality=96,subsampling=0)
        print("Finished",im["name"],flush=True)
    for at in ("host_body","host_parasite"):
        a=np.array(Image.open(root/(at+"_living.png")))
        if at=="host_body":
            for i in (0,4,5,7):
                a[i*128:(i+1)*128,988:]=[0,0,244 if i!=5 else 153]
        else:
            mask=Image.fromarray(np.clip(scutes.chart("mask"),0,255).astype("uint8"))
            a[-64:,:189]=np.array(mask.resize((189,64),Image.Resampling.LANCZOS))
            a[-64:,200:301]=[170,174,0]
        pallor.apply(doc,binary,a,at=="host_body","living")
        if at=="host_body":
            import coal
            a=coal.apply(doc,binary,a)
        Image.fromarray(a).save(root/(at+"_shift.png"))


if __name__=="__main__":
    bake()
