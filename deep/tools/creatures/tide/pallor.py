"""One projection shared by the whole shift. Preserve pupil catchlight and the eye colony."""
import numpy as np
from tailor import chart, array, ramp, dye


def apply(doc,binary,a,body,channel):
    name="body" if body else "head"
    m=next(m for m in doc["meshes"] if m["name"]==name)
    p,=m["primitives"]
    v,uv=[array(doc,binary,p["attributes"][k]) for k in ("POSITION","TEXCOORD_0")]
    v=v[:,[0,2,1]].copy()
    v[:,1]*=-1
    t=array(doc,binary,p["indices"])[:18400 if body else 12800]
    xyz=v[t].mean(1)
    if body:
        t=t[(xyz[:,2]<1.56)&(xyz[:,2]>.13)&((abs(xyz[:,0])<.32)|(xyz[:,2]>.975))]
    else:
        t=t[(xyz[:,2]>1.55)&(xyz[:,2]<1.795)&(xyz[:,1]>.002)]
    readings=[]
    for ij,points in chart(v,uv,t,len(a)):
        c=a[ij].astype("f")
        if body:
            legs=points[2]<1.08
            f=c[legs]
            fabric(f,*(b[legs] for b in points),channel)
            c[legs]=f
            if channel in ("albedo","orm"):
                soak(c,*points,channel)
        else:
            face(c,*points,channel,readings)
        a[ij]=np.clip(c+.5,0,255)
    if readings:
        print("cheek",channel,"RGB before/after",np.median(np.vstack(readings),axis=0).round(2))


def face(c,x,y,z,channel,readings):
    cheek=(x<-.024)&(x>-.065)&(z>1.65)&(z<1.694)&(y>.063)
    if cheek.any():
        before=c[cheek].copy()
    # A cool waxy cheek, with much less gloss than the lid margin or tongue.
    skin=ramp(.026,.065,y)*ramp(1.560,1.602,z)*ramp(1.75,1.738,z)*ramp(.080,.067,abs(x))
    injury=ramp(.016,.057,x)*ramp(1.633,1.689,z)
    jaw=ramp(1.652,1.63,z)*ramp(.050,.031,abs(x))
    skin*=1-np.maximum(injury,jaw)
    iris=np.hypot(x+.0357,z-1.7126)
    angle=np.arctan2(z-1.7126,x+.0357)
    eyelid=ramp(1.17,.83,((x+.0357)/.014)**2+((z-1.712)/.0064)**2)*ramp(.084,.092,y)
    rim=ramp(.010,.006,abs(z-1.712))*ramp(.022,.013,abs(x+.0357))*ramp(.078,.086,y)
    pore=.5*np.sin(3912*x+1.3*np.sin(2428*z))+.5*np.cos(3261*z-2.5*np.cos(3661*x))
    if channel=="living":
        dye(c,skin,[239,5,8])
        dye(c,rim,[214,82,12])
        dye(c,eyelid,[154,113,0])
    if channel=="orm":
        c[:,1]+=skin*(186+12*pore-c[:,1])
        c[:,2]*=1-skin
        c[:,1]+=rim*(121-c[:,1])
        c[:,1]+=eyelid*(94-c[:,1])
    if channel=="normal":
        c[:,0]+=skin*pore*9
        c[:,1]+=skin*9*np.sin(x*1046+z*3316+3*pore)
    if channel=="albedo":
        r,g,b=c.copy().T
        value=np.clip((.34*r+.55*g+.11*b)*1.19+12,34,200)
        wax=np.stack([value*1.088+3,value*.997,value*.976+4],1)+pore[:,None]*6
        dye(c,skin*.73,wax)
        shadow=np.exp(-((x+.037)/.027)**2-((z-1.698)/.010)**2)
        dye(c,.34*skin*shadow,[95,76,105])
        # Two interrupted venules, branching outwards from the socket.
        path=x-.023+.56*(z-1.719)+.0019*np.sin(z*175)+.0006*np.sin(z*569)
        turn=path-.37*(z-1.696)+.0012*np.sin(z*273)
        vein=ramp(.0013,.00022,np.minimum(abs(path),abs(turn)))*ramp(1.659,1.701,z)
        dye(c,.40*skin*vein,[67,51,81])
        dye(c,eyelid,[147,135,127])
        spokes=np.sin(19*angle+596*iris)+.55*np.sin(43*angle-1200*iris)
        dye(c,eyelid*ramp(.0068,.0058,iris),[25,37,44])
        dye(c,eyelid*ramp(.0059,.0049,iris),np.array([60,87,89])+11*spokes[:,None])
        dye(c,eyelid*ramp(.0035,.0029,iris),[15,19,27])
        haze=ramp(.005,.0015,np.hypot(x+.034,z-1.711))
        dye(c,eyelid*haze*.19,[113,131,139])
        dye(c,eyelid*ramp(.0010,.00042,np.hypot(x+.0385,z-1.7144)),[194,209,208])
    if cheek.any():
        readings.append(np.hstack([before,c[cheek]]))


def fabric(c,x,y,z,channel):
    # Dust on raised panels, no repeated bands across unrelated legs.
    k=ramp(.14,.236,z)*ramp(1.03,.973,z)*ramp(.312,.248,abs(x))
    stain=.5+.2*np.cos(27*x+16*y+2*np.sin(19*z))+.16*np.sin(96*y+13*z+3*np.cos(47*x))
    if channel=="living":
        dye(c,k,[0,2,246])
    if channel=="orm":
        c[:,1]+=k*(202+18*stain-c[:,1])
        c[:,2]*=1-k
    if channel=="albedo":
        lift=(1.24+stain*.17)[:,None]*c+np.array([10.,9.,8.])
        worn=np.exp(-((z-.472)/.073)**2)*ramp(.044,.098,y)
        dye(c,k,lift)
        dye(c,k*worn*(.17+.32*stain),[119,105,92])


def soak(c,x,y,z,channel):
    # A sweat tide below the collar and dark oil sunk into the loading side.
    front=ramp(.015,.068,y)*ramp(.19,.126,abs(x))*ramp(1.15,1.24,z)*ramp(1.56,1.49,z)
    wick=.004*np.sin(x*247+z*98)+.003*np.cos(z*514-x*179)+.001*np.cos(x*996+z*1311)
    neck=np.hypot(x*1.37,z-1.518)+wick
    sweat=ramp(.149,.056,neck)+.22*np.exp(-((neck-.139)/.006)**2)
    oil=np.zeros_like(x)
    for cx,cz,w,h in [(.059,1.409,.052,.055),(.041,1.351,.013,.039),(-.065,1.293,.024,.017),(-.032,1.318,.008,.012),(.054,1.271,.009,.012)]:
        q=np.hypot((x-cx+wick*.72)/w,(z-cz+wick)/h)
        oil+=ramp(1.02,.43,q)+.27*np.exp(-((q-1.01)/.132)**2)
    # Preserve breaks in the reflective tape where the sleeve rubbed
    # through, with a darker edge on the underside of the arm.
    wrap=ramp(.28,.36,abs(x))*ramp(1.227,1.162,z)*ramp(.98,1.075,z)
    stain=wrap*(.27+.28*np.sin(38*x+z*42+4*np.sin(57*y))+.12*np.cos(91*x+112*z)+.1*wick*90)
    amount=np.clip(front*(sweat*.54+oil*.39)+stain,0,.75)
    if channel=="albedo":
        c*=1-amount[:,None]*[.93,1.,1.04]
    else:
        c[:,1]*=1-.56*amount
