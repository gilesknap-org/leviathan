"""Dry scutes, irrigated folds, oxblood muscle and workwear under coal dust."""
import io
import numpy as np
from PIL import Image
from rider import BORDER


def ramp(a,b,v):
    t = np.clip((v-a)/(b-a),0,1)
    return t*t*(3-2*t)


def paint(c,m,col):
    c += m[...,None]*(np.array(col,'f')-c)


def copper(c,x,y,z):
    # Warm, sun-browned face, violet at the lower lid. Spare the iris.
    r,g,b = c.copy().T
    skin = ramp(.048,.09,y)*ramp(1.789,1.751,z)*ramp(1.586,1.62,z)*ramp(.087,.052,abs(x))
    skin *= ramp(39,91,g)*ramp(-16,12,b-r+25)
    skin *= ramp(.006,.010,np.hypot(x+.0358,z-1.7126))
    nose = np.exp(-((x-.004)/.024)**2-((z-1.669)/.019)**2)
    cheek = np.exp(-((x+.051)/.029)**2-((z-1.68)/.021)**2)
    c *= 1-skin[:,None]*np.array([.075,.246,.306],'f')
    paint(c,skin*(.31*nose+.22*cheek),[153,76,65])
    brow = np.exp(-((x+.035)/.019)**4-((z-1.742-.26*(x+.037))/.0044)**2)
    paint(c,brow*ramp(.057,.089,y)*(.44+.22*np.sin(x*2370+z*298)),[54,34,26])
    for i in range(3):
        crease = np.exp(-((z-1.749-.005*i+.112*(x+.025)+.001*np.cos(147*x))/.0012)**2)
        paint(c,skin*crease*.25,[66,34,24])
    # Sulcus and a bruised, gently downturned lip.
    fold = np.exp(-((abs(x)-.021-(1.66-z)*.55)/.004)**2-((z-1.645)/.025)**2)
    paint(c,skin*fold*.44,[65,33,23])
    paint(c,np.exp(-((z-1.639+.21*abs(x))/.006)**2-(x/.034)**4)*skin*.47,[98,48,43])
    # The cups sit on one shared bed. The pale calcareous mouths darken to horn.
    bed = ramp(.017,.043,x)*ramp(1.745,1.793,z)*ramp(-.023,.046,y)
    paint(c,bed*ramp(40,147,g)*ramp(18,103,b)*.78,[81,48,36])


def uniform(c,x,y,z):
    r,g,b = c.copy().T
    fabric = ramp(1.687,1.579,z)*ramp(.147,.252,z)*ramp(.442,.285,abs(x))
    ember = ramp(17,50,r-g)*ramp(0,21,g-b)*fabric
    stripe = ramp(84,153,g)*ramp(62,126,b)*fabric
    lum = (r*.37+g*.5+b*.13)
    # Slate oil-stained yoke over a tobacco suit. Charcoal reinforced seat and knees.
    oxide = np.stack((lum*.91+3,lum*.68+1,lum*.37+6),1)
    slate = np.stack((lum*.35+2,lum*.471+3,lum*.53+4),1)
    shoulder = ramp(1.225,1.238,z-.112*x-.046*np.cos(9*x))
    pad = ramp(.142,.124,abs(z-.487))*ramp(.043,.076,y)
    bib = ramp(.225,.19,abs(x))*ramp(1.114,1.129,z-.12*x)*ramp(.104,.078,abs(y-.08))
    blue = np.maximum.reduce([shoulder*.94,pad*.69,bib*.47])
    paint(c,ember,oxide+(slate-oxide)*blue[:,None])
    paint(c,stripe*.96,np.stack((lum*.694,lum*.524,lum*.305),1))
    # Three mends, one for each phase, on an insulated pocket.
    u = .951*(x-.084)-.309*(y-.091)
    v = .309*(x-.084)+.951*(y-.091)
    h = z-1.344-.07*u
    badge = ramp(.017,.025,v)*ramp(.039,.033,abs(u))*ramp(.015,.011,abs(h+.027))
    paint(c,badge,[29,28,30])
    paint(c,badge*ramp(.0025,.001,abs(abs(u-np.clip(np.round(u/.016),-1,1)*.016)))*.88,[201,175,127])
    # A diagonal welt under load, edged by the last pale cord.
    q=z-.112*x-.046*np.cos(9*x)-1.232
    hem = ramp(.096,.077,abs(y-.086))*ramp(.268,.211,abs(x))*ember
    paint(c,hem*ramp(.013,.002,abs(q))*.78,[29,20,16])
    paint(c,hem*ramp(.0016,.0006,abs(q-.004))*ramp(-.12,.28,np.cos(990*x))*.81,[213,170,105])


def glaze(a,at):
    # Work in small strips, using the colour separations of the source bake.
    for j in range(0,len(a),128):
        c = a[j:j+128].astype('f')
        r,g,b = c.copy().transpose(2,0,1)
        raw = ramp(20,59,r-g)*ramp(29,-1,g-b)*ramp(15,63,r)
        paint(c,raw,np.stack([r*.49+7,g*.41+4,b*.36+5],2))
        if at=="host_parasite":
            shell = ramp(0,14,b-r)*ramp(17,51,b)*ramp(195,124,b)
            l = .19*r+.54*g+.27*b
            paint(c,shell,np.stack([l*.87+9,l*.45+2,l*.47+6],2))
            yellow = ramp(82,155,g)*ramp(37,98,g-b)*ramp(39,-5,r-g)
            paint(c,yellow*.72,[118,85,37])
        a[j:j+128]=np.clip(c+.5,0,255).astype('uint8')


def strip(image,channel):
    """A dedicated strip for overlapping scutes on the same four material maps."""
    w,h=image.size
    a=np.empty((h,w,3),np.uint8)
    a[:-BORDER] = image.resize((w,h-BORDER),Image.Resampling.LANCZOS)
    v,u=np.indices((BORDER,w),dtype='f')
    u=(u-16)/704
    v=1-(v-16)/224
    s=np.sin(2*np.pi*v)
    wash=np.sin(46*u+2*np.cos(13*v))+np.cos(48*v+7*np.sin(5*u))
    scar=np.sin(190*u+2.53*np.sin(v*39)+13*np.cos(v*8)+wash*1.6)
    line=np.sin(274*v+1.2*np.sin(12*u)+6.4*np.sin(11*v+5*u)+wash*.81)
    water=np.sin(19*u+2*np.sin(8*v))+.54*np.sin(58*u+4*v)
    edge=ramp(.44,.04,abs(s))*.94+ramp(.85,1,u)*.52
    worn=np.clip(edge+.032*line+.085*scar+.106*wash,0,1)
    if channel=="albedo":
        c=np.stack([61+6*water,35+4*water,32+4*water],2)
        c+= (scar*2+line*4)[:,:,None]
        paint(c,ramp(-.1,-.4,s),[65,19,23])
        paint(c,worn,[183,141,87])
    if channel=="normal":
        c=np.stack([128+scar*4,128+line*6+np.sin(19*v)*8,254+0*v],2)
    if channel=="orm":
        c=np.stack([167+71*ramp(.01,.32,u),162+8*scar+19*worn-83*ramp(-.02,-.36,s),0*u],2)
    if channel=="emit":
        c=np.zeros_like(a[-BORDER:])
    a[-BORDER:]=np.clip(c,0,255).astype('uint8')
    return a


def convert(doc,data,updated):
    for im in doc["images"]:
        if not im["name"].startswith("host_parasite_"):
            continue
        key = im["bufferView"]
        view = doc["bufferViews"][key]
        offset = view["byteOffset"]
        channel=im["name"].split("_")[-1]
        image=Image.open(io.BytesIO(data[offset:offset+view["byteLength"]]))
        pixels=strip(image,channel)
        if channel=="emit":
            # A broader interior, without opening any additional luminous areas.
            for j in range(0,len(pixels),128):
                rows = pixels[j:j+128]
                rows[:] = np.clip(rows.astype('f')*[1.18,1.23,1.0],0,255).astype('uint8')
        if channel=="albedo":
            glaze(pixels[:-BORDER],"host_parasite")
            updated[key]=pixels
        else:
            buf=io.BytesIO()
            Image.fromarray(pixels).save(buf,format="JPEG",quality=95,subsampling=0)
            updated[key]=buf.getvalue()
