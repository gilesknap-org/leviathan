"""Unroll each pressing at measured arc length. Shade one densely packed atlas for both actors."""
import sys
import pickle
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from skin import write

palette={
    'ochre':('d38a32',.47,.10), 'yellow':('f6bf54',.43,.09), 'blue':('425767',.42,.66),
    'ink':('242b32',.52,.46), 'iron':('565453',.52,.73), 'soot':('2e2928',.64,.55),
    'rubber':('242329',.83,.02), 'chrome':('d3e0e4',.19,.91), 'silver':('a2adb1',.32,.83),
    'steel':('798892',.39,.77), 'brass':('ddb26e',.38,.68), 'copper':('ab6544',.39,.72),
    'wine':('7f3224',.66,.02), 'glass':('2c3842',.14,.55), 'honey':('ffa423',.26,.1),
    'ember':('c6480a',.23,.2), 'lamp':('ffecbf',.2,.03), 'leather':('644332',.58,.04),
    'navy':('35404b',.9,0), 'canvas':('6d8184',.89,0), 'thread':('ffe6ac',.78,0),
    'patch':('bf9c61',.88,0), 'face':('c88b6b',.61,0), 'white':('c4bca5',.33,0),
    'iris':('597878',.21,.16), 'limbal':('332f2e',.21,.1), 'catch':('eee9cf',.12,.2),
    'brow':('3d3029',.86,0),
}


def mix(a,b,t):
    return a+(np.asarray(b)-a)*t[...,None]


def sm(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)


def layout(charts,v,n,dark,N,pad):
    for c in charts:
        rows=c['grid']
        ix=rows.ravel()
        c.update(pos=v[ix],normal=n[ix])
        if c['mat']=='face':
            # Planar across the face, opening out towards the nape.
            x,y,z=c['local'].T
            u=np.sign(x)*(np.abs(x)+np.maximum(0,.041-y)*1.27)
            t=np.clip(u/.56+.5,.008,.992)
            c['tex']=np.column_stack((t,(z-1.502)/.36))
            c['size']=np.array([2.95,1.90])
            continue
        q=v[rows]
        def length(g):
            dl=np.linalg.norm(np.diff(g,axis=1),axis=2).mean(0)
            return np.r_[0,np.cumsum(np.maximum(dl,.0004))]
        a,b=length(q),length(q.transpose(1,0,2))
        c['size']=np.array([a[-1],b[-1]])*c['density']
        c['u'],c['v']=a/a[-1],b/b[-1]
        c['tex']=np.stack(np.meshgrid(c['u'],c['v']),-1).reshape(-1,2)
        c['ao']=dark[rows]
    # Skyline packing. Four texel columns keep BC blocks off a neighbouring island.
    for density in np.arange(N/6,N/26,-N/260):
        bins=np.zeros(N//4,dtype=int)
        for c in sorted(charts,key=lambda c:-max(c['size'])):
            w,h=np.maximum(6,np.ceil(c['size']*density).astype(int))
            if max(w,h)+2*pad>N:
                break
            width=(w+2*pad+3)//4
            heights=np.lib.stride_tricks.sliding_window_view(bins,width).max(1)
            i=heights.argmin()
            y=heights[i]
            if y+h+2*pad>N:
                break
            bins[i:i+width]=(y+h+2*pad+3)//4*4
            c['rect']=(i*4,y,w,h)
        else:
            print('Atlas',N,'texels/m',density,'occupancy',bins.mean()/N)
            return
    raise ValueError('atlas overflow')


def portrait(u,v,grain,oil):
    x=(u-.5)*.56
    X=abs(x)
    z=1.502+.36*v
    spot=lambda a,h,w,t:np.exp(-((X-a)/w)**2-((z-h)/t)**2)
    c=np.array([194.,132.,99.])+np.zeros((*x.shape,3))
    # Tired lids, ruddy cheeks, the afterimage of a mask, soot caught in the furrows.
    c=mix(c,[163,76,62],.64*spot(.048,1.676,.025,.023)+.52*spot(0,1.68,.015,.014))
    c=mix(c,[98,61,54],.87*spot(.038,1.711,.023,.014))
    c=mix(c,[77,49,38],.78*spot(.035,1.735+.002*(x>0),.026,.006))
    c=mix(c,[93,52,43],.72*spot(.008,1.665,.006,.004))
    c=mix(c,[104,56,44],.43*spot(.023+(1.674-z)*.43,1.654,.003,.024))
    beard=sm(1.664,1.631,z-.5*np.maximum(X-.037,0))*(1-spot(0,1.634,.024,.013))
    hair=sm(.07,.102,X)*sm(1.666,1.709,z)
    stubble=np.maximum(.29*beard,hair)
    c=mix(c,[51,48,46],stubble*(.89+.4*grain))
    lips=spot(0,1.634-.003*(x/.034)**2,.03,.008)
    c=mix(c,[134,63,55],lips)
    c=mix(c,[51,32,31],.88*spot(0,1.635-.002*(x/.034)**2,.028,.0018))
    c=mix(c,[41,40,36],.41*spot(.054,1.69,.018,.033)*sm(-.4,.31,oil+grain*.21))
    for i in range(3):
        c*=1-.18*spot(.017,1.751+.006*i+.002*np.sin(x*88+i),.038,.00096)[...,None]
    # A greying moustache, clipped brows and crows' feet. The two sides differ.
    a=sm(.006,.016,X)*sm(.064,.048,X)*sm(.006,.001,np.abs(z-1.733-.003*(x>0)-.005*np.cos((X-.036)*96)+.085*(X-.034)))
    c=mix(c,[49,36,28],a*(.84+.35*grain+.32*oil))
    beard=sm(1.66,1.636,z)*sm(1.582,1.61,z)*sm(.080,.053,X)
    c=mix(c,[55,51,48],beard*(1-.8*lips)*(.39+.60*grain+.51*oil))
    moustache=sm(.011,.004,abs(z-1.649+.013*(X/.04)**2))*sm(.044,.027,X)
    fibres=.68*grain+.34*np.roll(grain,1,axis=0)+.14*np.roll(grain,2,axis=0)
    c=mix(c,[65,53,43],moustache*(.72+.33*grain+.28*oil+.18*fibres))
    c+=((grain+.37*fibres)*26*beard+fibres*21*moustache)[...,None]
    c=mix(c,[43,39,39],.34*sm(.025,.069,X)*sm(1.64,1.72,z)*sm(-.25,.22,oil+grain*.29))
    c=mix(c,[91,60,45],.39*spot(.024,1.693,.014,.014))
    for i in range(3):
        line=1.709+(.22*i-.29)*(X-.051)
        c*=1-.29*spot(.06,line,.009,.00095)[...,None]
    c*=1-.27*spot(.008,1.739,.0019,.013)[...,None]
    c*=1-.29*sm(1.736,1.763,z)[...,None]
    c=mix(c,[73,59,53],.59*spot(.077,1.704,.013,.053)*sm(-.35,.24,oil+grain*.7))
    c=mix(c,[62,50,41],.51*spot(.049,1.741,.035,.008)*sm(-.37,.24,oil+grain*.41))
    c=mix(c,[61,44,36],sm(1.735,1.761,z)*.51)
    for i in [0,1]:
        c*=1-.27*spot(.041,1.698+.003*i+9*(X-.038)**2,.019,.0014)[...,None]
    return c*(1+.128*grain+.171*oil)[...,None]


def make(cache,N):
    with open(cache/'assembly.bin','rb') as stream:
        v,n,dark,charts=pickle.load(stream)
    pad=N//512
    layout(charts,v,n,dark,N,pad)
    images={k:np.zeros((N,N,3),'u1') for k in ['albedo','orm','normal','emit']}
    images['normal'][:]=(128,128,255)
    rng=np.random.default_rng(3771)
    def field(k):
        a=rng.integers(0,256,size=(k,k),dtype='u1')
        return np.asarray(Image.fromarray(a).resize((N,N),Image.Resampling.BICUBIC),dtype='f')/255-.5
    grain=field(N)
    oil=field(N//70)*.54+field(N//24)*.36+field(N//11)*.2
    chips=field(N//7)*.63+field(N//3)*.33+.23*grain
    scars=Image.new('L',(N,N))
    pen=ImageDraw.Draw(scars)
    for i in range(int(N*N*.00072)):
        x,y=rng.integers(0,N,size=2).tolist()
        tip=rng.normal(0,14,size=2)
        pen.line((x,y,x+tip[0],y+tip[1]),int(rng.integers(52,230)))
    scratches=np.asarray(scars,dtype='f')/255
    for c in charts:
        mat=c['mat']
        x,y,w,h=c['rect']
        c['uv']=(c['tex']*[w-1,h-1]+[x+pad+.5,y+pad+.5])/N
        rect=np.s_[y+pad:y+pad+h,x+pad:x+pad+w]
        color,r,m=palette[mat]
        c0=np.array(list(bytes.fromhex(color)),dtype='f')
        u,vv=np.meshgrid(np.linspace(0,1,w,dtype='f'),np.linspace(0,1,h,dtype='f'))
        g,o,b,s=grain[rect],oil[rect],chips[rect],scratches[rect]
        if mat=='face':
            base=portrait(u,vv,g,o)
            ao,relief=1,g*.042
            r+=g*.11
        else:
            def interp(a):
                t=np.interp(u[0],c['u'],np.arange(len(c['u'])))
                l=np.interp(vv[:,0],c['v'],np.arange(len(c['v'])))[:,None]
                i,j=np.minimum(t.astype(int),a.shape[1]-2),np.minimum(l.astype(int),a.shape[0]-2)
                return (a[j,i]*(1-t+i)+a[j,i+1]*(t-i))*(1-l+j)+(a[j+1,i]*(1-t+i)+a[j+1,i+1]*(t-i))*(l-j)
            shadow=interp(c['ao'])
            ao=1-shadow*.78
            edge=interp(c['wear'])
            base=c0*(1+.235*o+.074*g-shadow*.47)[...,None]
            relief=g*.058+b*.12
            r=r+o*.19+g*.095
            if mat in ('ochre','yellow','blue','iron','steel','ink'):
                rust=sm(.42,.67,b+.60*edge+.27*o+.54*s)
                chip=sm(.58,.75,b+.65*edge+.3*o+.7*s)
                base=mix(base,[104,60,34],rust)
                base=mix(base,mix(np.array([65,74,82]),[175,180,178],sm(-.28,.32,o+.65*g)),chip)
                m=m+(.79-m)*chip
                r+=.16*rust-.29*chip
                relief-=chip*.23+s*.13
                base*=1-.31*sm(.27,.6,shadow+.6*o)[...,None]
            if mat in ('canvas','patch','thread','navy'):
                relief+=.036*np.cos((u*w+vv*h)*2.4)
            if mat in ('chrome','glass','white','limbal','iris','catch'):
                relief*=.12
        emission=np.zeros_like(base)
        if mat=='lamp':
            emission[:]=[248,215,156]
        if mat=='catch':
            emission[:]=[104,91,74]
        if mat in ('honey','ember'):
            light=sm(-.48,.35,o+.6*b+.4*vv)
            emission=mix(np.array([152,31,1]),[245,112,18],light)*(.23 if mat=='ember' else .91)
        dy,dx=np.gradient(relief)
        q=np.stack([-dx,dy,np.ones_like(dx)],-1)
        normal=q/np.linalg.norm(q,axis=2,keepdims=True)
        orm=np.stack(np.broadcast_arrays(ao,r,m,np.zeros_like(g))[:3],-1)
        for k,t in [('albedo',base),('orm',orm*255),('normal',normal*127+128),('emit',emission)]:
            images[k][y:y+h+pad*2,x:x+w+pad*2]=np.pad(np.clip(t,0,255).astype('u1'),((pad,pad),(pad,pad),(0,0)),mode='edge')
    write(cache,charts,images)


if __name__=='__main__':
    make(Path(sys.argv[1]),int(sys.argv[2]))
