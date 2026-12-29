"""Bake the skin in each loft's material coordinates. All colours in sRGB bytes."""
import numpy as np
from numpy import sin, cos, exp, pi, hypot
from PIL import Image

rng = np.random.default_rng(2727)
table = rng.standard_normal((512,512),dtype='f')


def ramp(a,b,x):
    t = np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)


def noise(a,b):
    x,y = np.floor(a).astype('i'),np.floor(b).astype('i')
    u,v = ramp(0,1,a-x).astype('f'),ramp(0,1,b-y).astype('f')
    def row(j):
        return (1-u)*table[j%512,x%512]+u*table[j%512,(x+1)%512]
    return row(y)*(1-v)+row(y+1)*v


def mix(a,b,w):
    return a+(np.array(b,'f')-a)*np.asarray(w,'f')[...,None]


def amber(x,y,z,big,mid,fine):
    """Soft coiled inclusions behind the membrane and bifurcating capillaries in it."""
    t = (z-1.103)/.297
    theta = np.arctan2((y+.109)/.339,(x-.008)/.291)
    shade = np.zeros_like(t)
    for origin,depth,w,h,tilt in [(1.35,.42,.4,.34,.65),(-.21,.24,.32,.28,-.81),
                                  (-1.8,.29,.42,.19,-.4),(2.84,.17,.215,.17,.28)]:
        a,b = sin(theta-origin),t-depth
        i,j = (a*cos(tilt)+b*sin(tilt))/w, (b*cos(tilt)-a*sin(tilt))/h
        d = hypot(i,j)
        arc = exp(-((d-.69)/.18)**2)*ramp(.45,-.3,i+.35*j)
        yolk = exp(-((i+.41)/.43)**2-((j-.32)/.4)**2)
        shade += (.82*arc+.95*yolk)*ramp(.5,.9,cos(theta-origin))
    veins = np.zeros_like(t)
    for k,root in enumerate([.62,2.18,-2.77,-1.23,-.21]):
        # Branches grow out of the same root, becoming finer toward the crown.
        tip = .54+.26*cos(k*5)
        axis = root+.28*t+.066*sin(t*9+k)+.02*mid+.004*fine
        for j in [0,1,-1,2]:
            start = -.52+.26*abs(j)
            branch = axis+j*(t-start)*(.37+.085*sin(15*t+k))
            dist = abs(sin((theta-branch)*.5))*2
            fade = ramp(start-.03,start+.06,t)*ramp(tip+.06,tip-.34,t)
            thick = (.022+.027*ramp(.44,-.27,t))/(1+abs(j))
            veins += fade*(.64*exp(-(dist/thick)**2)+.28*exp(-(dist/(thick*3))**2))
    # Hairlike terminal branches inside the lit part of the wall.
    for k,root in enumerate([1.28,1.95,-1.86,2.82,.12,-.73]):
        axis = root-.39*t+.052*sin(12*t+k)+.033*mid+.013*fine
        for j in [-1,0,1]:
            branch = axis+j*ramp(.04,.84,t)*(.28+.052*cos(7*t+k))
            d = abs(sin((theta-branch)*.5))*2
            veins += .45*ramp(.02,.28,t)*ramp(.95,.55,t)*exp(-(d/.011)**2)
    rim = ramp(-.55,.11,t)*(1-.27*ramp(.61,1.,t))
    light = (.26+.74*rim)*(1-.7*shade-.56*veins+.044*big+.018*mid)
    light = light.clip(.045,1.12)
    emit = np.stack([207*light,109*light**1.4,19*light**1.6],2)
    colour = mix(np.array([148,63,21],'f'),[91,32,18],shade*.72+veins*.88)
    return colour,emit,veins


def bake(p,w,h):
    def field(f):
        a = Image.fromarray(f.astype('f')).resize((w,h),Image.Resampling.BICUBIC)
        return np.asarray(a)
    x,y,z = [field(v) for v in p["points"].transpose(2,0,1)]
    ao = field(p["ao"]).clip(0,1)
    u,v = np.meshgrid(np.linspace(0,1,w,dtype='f'),np.linspace(0,1,h,dtype='f'))
    mat = p["finish"]
    width,height = p["size"]
    a,b = x+.71*y+.35*z,z-.36*x+.68*y
    big = noise(13*a+1.4,13*b)
    mid = noise(46*a+.35*big,46*b)
    fine = noise(166*a,166*b+.56*mid)
    cells = noise(392*a+.46*fine,392*b)
    grit = rng.standard_normal((h,w),dtype='f')
    wz = width*cos(2*pi*u)/6.283
    wx = width*sin(2*pi*u)/6.283
    fiber = noise(272*wx+mid*.16+51*wz,46*v*height+154*wz)
    split = ramp(1.35,2.16,fiber+.24*fine)
    zero = np.zeros_like(x)
    emit = np.zeros((h,w,3),'f')
    soft,wet,bone,rough = zero, zero, zero, zero+.85
    pigment = np.array([86,48,48],'f')
    relief = .12*mid+.055*fine+.032*cells+.018*grit
    mottling = big*.081+mid*.068+fine*.047+cells*.042+grit*.024
    if mat=="amber":
        pigment,emit,veins = amber(x,y,z,big,mid,fine)
        soft = zero+.95
        wet = .23+.18*veins
        rough = zero+.27
        relief = .012*mid+.011*fine+.005*grit+.11*veins
        mottling *= .21
        ao = .88+.12*ao
    elif mat=="eye":
        soft, wet, rough = zero+.58,zero+.92,zero+.16
        pigment = np.array([142,76,21],'f')
        emit[:] = [199,100,22]
        relief *= .04
    elif mat in ("belly","mouth","throat","muscle","hide","cup","socket","gum","nozzle","cord"):
        soft = zero+.93
        wet = zero+(.86 if mat in ("cup","nozzle","gum","mouth","socket") else .32)
        rough = zero+.4
        relief += .053*fiber-.18*split
        pigment = mix(np.array([77,24,34],'f'),[144,58,51],ramp(-1.8,2,big+mid*.5))
        if mat=="socket":
            pigment *= .32
        elif mat=="hide":
            pigment = mix(pigment,[146,103,79],.72)
        elif mat in ("belly","muscle"):
            pigment = mix(pigment,[95,60,59],ramp(-1,1,big+.23*mid)*.81)
            wet *= .34
            # The oil recedes in narrow sheltered triangles downstream of the cords.
            d = z-.659+.016*big+.006*mid+.002*fine
            oil = ramp(.023,-.008,d)
            if mat=="belly":
                for root in [-.29,-.135,.005,.139]:
                    oil *= 1-ramp(.013,-.002,abs(y-root-.06)-.038*ramp(.43,.66,z))
            pigment = mix(pigment,[40,24,28],oil*.66)
            wet += .24*oil
            pigment = mix(pigment,[166,108,63],.46*exp(-(d/.008)**2)*oil)
        elif mat=="throat":
            pigment = mix(pigment,[144,68,33],.6)
            emit = ramp(.62,.465,z)[...,None]*np.array([116,49,10])*(.85+.05*big[...,None])
        elif mat in ("mouth","nozzle"):
            pigment *= (1-.86*ramp(.57,.81,v))[...,None]
        elif mat=="cord":
            pigment = mix(pigment,[173,93,64],.24+.16*fiber)
        else:
            pigment *= 1.12
    elif mat in ("pad","wood","salt"):
        bone = zero+.43
        if mat=="pad":
            grain = noise(130*u+.21*mid,4*v)
            pigment = mix(np.array([43,22,21],'f'),[100,53,32],ramp(-1.1,2.,big+.42*grain))
            splinters = ramp(1.53,2.15,grain+.14*fine)*ramp(.11,.25,v)*ramp(.98,.81,v)
            pigment = mix(pigment,[226,187,118],splinters)
            relief += .08*grain+.17*splinters
            bone *= .45
        else:
            pigment = np.array([221,191,138] if mat=="wood" else [188,169,134],'f')
            relief *= 1.4
    else:
        # Load-bearing face grades into old horn. A few longitudinal fissures split the edge.
        t = v+.042*big+.022*mid+.015*fine+.008*grit
        edge = ramp(.63,.88,t)
        if mat in ("talon","jaw","rib"):
            edge = ramp(.32,.72,t)
        if mat=="flute":
            edge = .18+.57*ramp(.24,.83,t)
        if mat=="rim":
            edge = .28+.66*ramp(.22,.81,t)
        if mat=="tooth":
            edge = ramp(-.1,.22,t)
        if mat in ("edge","hook"):
            edge = .16+.48*ramp(-1.,1.,big)
        if mat in ("brow","shell"):
            edge = ramp(.84,.99,t)*.62
        horn = mix(np.array([108,67,42],'f'),[204,166,116],ramp(.24,.96,t))
        pigment = mix(mix(np.array([42,23,31],'f'),[97,57,47],ramp(-1.8,1.4,big+.36*mid)),horn,edge)
        bone = .14+.35*edge
        relief += .09*fiber-.38*split+.08*mid
        pigment *= (1+.095*fiber-.35*split)[...,None]
        if mat in ("shell","mantle","plate","brow"):
            wear = ramp(.36,1.1,mid+.81*fine+.65*cells)*ramp(.41,.97,v)
            pigment = mix(pigment,[184,124,80],wear*.34)
            relief += wear*.18
        if mat in ("mantle","shell","brow","rib"):
            # Abrasion streaks break up in the wet valleys, with an ivory cut surface.
            scuffs = ramp(1.3,2.35,.85*mid+.36*big+fine+.46*grit)*ramp(.26,.85,v)
            pigment = mix(pigment,[191,148,103],scuffs*.49)
            relief += .21*scuffs
        if mat=="jaw":
            pigment *= (1-.39*ramp(.84,1,t))[...,None]
        if mat=="plate":
            bone = .22+.27*edge
        if mat=="rib":
            pigment *= (.7+.3*ramp(.2,.68,t))[...,None]
    colour = pigment*((1+mottling)*(.42+.58*ao))[...,None]
    dy,dx = np.gradient(relief)
    q = np.stack([-dx,dy,np.ones_like(dx)],2)
    normals = 127.5*(1+q/np.linalg.norm(q,axis=2,keepdims=True))
    orm = np.stack([ao,rough+.053*mid+.048*fine,zero],2)*255
    mask = np.stack([soft,wet,bone],2)*255
    return dict(albedo=colour,normal=normals,orm=orm,emit=emit,living=mask)
