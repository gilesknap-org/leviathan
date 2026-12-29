"""Separable head, hair, cloth and hardware patterns fitted before export."""
import json
import numpy as np
from shift import X,Y,Z,unit,cache,colour,ramp

# age, face shaping, skin, hair, hat, main canvas, yoke, bindings
people={
 "7":(51,"F","bd886d","453634","5d645b","676b79","8791ac","bf995a"),
 "4":(59,"M","c79884","887f76","d58238","ffba57","f5bc62","8c562d"),
 "3":(43,"M","b18366","332623","628579","68ce9f","79d7aa","c6b471"),
 "8":(24,"F","deb9a3","5c3221","b8afb0","bbd0d9","d6e5eb","e9ebdd"),
}


def mix(rgb,amount,shade):
    rgb+=np.asarray(amount)[:,None]*(colour(shade)-rgb)


def head(kit,row,profile):
    age,gender,skin,hair,hat,*_=profile
    style=row["head"]
    woman=gender=="F"
    a=kit.base["skull"]
    v=a["v"]
    x,y,z=v.T.copy()
    front=ramp(.022,.069,y)*ramp(1.799,1.742,z)*ramp(1.515,1.59,z)*ramp(.102,.074,abs(x))
    chin=ramp(1.666,1.606,z)*front
    cheek=np.exp(-((abs(x)-.050)/.029)**2-((z-1.673)/.024)**2)*front
    ridge=np.exp(-(x/.017)**2-((z-1.689)/.026)**2)*front
    jaw=np.exp(-((z-1.635)/.038)**2)*front
    arch=np.exp(-((z-1.738)/.014)**2)*front
    eye=np.exp(-((z-1.714)/.015)**2-((x+.037)/.021)**2)*front
    roundness,span,mandible,bridge,depth={
        "round":(.012,.09,.09,-.004,-.005),
        "long":(-.003,-.045,-.016,.010,.013),
        "oval":(.006,.026,-.093,.002,.004),
        "square":(.002,.067,.15,-.002,.002)}[style]
    v[:,0]*=1+span*front+mandible*jaw+(.058 if not woman else -.12)*chin
    v[:,0]+=np.sign(x)*cheek*roundness*.54
    v[:,1]+=roundness*cheek+ridge*(bridge+(-.006 if woman else .005))
    v[:,1]+=arch*(.001 if woman else .009)+chin*(.006 if not woman else -.002)
    v[:,2]-=chin*(depth+(.007 if not woman else -.005))
    v[:,2]+=eye*(.004 if woman else -.002)+cheek*(.005 if woman else -.003)
    v[:,2]-=.005*ramp(40,59,age)*jaw
    if age<30:
        v[:,0]*=1+.083*cheek-.053*chin
        v[:,1]+=.007*cheek-.008*ridge
        v[:,2]+=.004*chin+.004*arch
    # Cool half-shadow under the rim, lip and remaining eyebrow with silver at the temple.
    rgb=a["rgb"]
    complexion=front*(1-ramp(.015,.005,np.hypot(x+.036,z-1.713))*.90)
    rgb*=1+complexion[:,None]*(colour(skin)-1)
    rgb*=1-cheek[:,None]*[.005,.118,.09]
    stubble=jaw*ramp(1.672,1.636,z)*ramp(.019,.045,abs(x))
    if not woman:
        rgb*=1-stubble[:,None]*([.32,.255,.21] if age<56 else [.21,.14,.08])
    brow=np.exp(-((x+.038)/.022)**4-((z-1.737-.15*(x+.032))/.005)**2)
    mix(rgb,front*brow*.81,hair)
    sun=ramp(28,56,age)
    crow=np.exp(-((x+.059)/.019)**2-((z-1.709)/.014)**2)*front
    rgb*=1-crow[:,None]*sun*np.stack([.25+np.cos(z*607)*.13,.32+np.cos(z*607)*.17,.23+np.cos(z*607)*.08],1)
    helmet=ramp(.022,-.006,x)*ramp(.004,.048,y)*ramp(1.733,1.764,z)
    mix(rgb,helmet,hat)
    if row["hair"] in ("crop","silver_waves"):
        # Crumpled visor. The lamp is pressed into the brow and the curls push out below.
        brim=ramp(.118,.154,y)*ramp(.05,-.004,x)*ramp(1.718,1.758,z)
        v[:,1]-=.033*brim
        v[:,2]+=.023*brim
    if row["hair"]=="bare":
        dome=ramp(.027,-.016,x)*ramp(1.741,1.786,z)
        v[:,1]-=.034*dome*ramp(.09,.16,y)
        v[:,2]+=.010*dome
    if row["hair"]!="bare":
        hair_cap(kit,row["hair"],hair)
    for part in ("left","right"):
        kit.base[part]["rgb"]*=.26+.74*colour(skin)
    # One folded leaf shape, three ages of the colony.
    leaf=kit.base["leaves"]
    x,y,z=leaf["v"].T.copy()
    tip=ramp(.14,.237,x)
    if row["growth"]=="I":
        leaf["v"][:,0]-=.031*tip
        leaf["v"][:,2]-=.022*tip
        leaf["rgb"]*=[.85,.83,.87]
    elif row["growth"]=="III":
        leaf["v"][:,1]-=.016*tip
        leaf["v"][:,2]+=.027*tip


def hair_cap(kit,style,hair):
    # Locks flow around the broken brim. Each tuft tapers into the close undercut.
    wave="waves" in style
    crop="crop" in style
    n=14 if wave else 12
    for i in range(n):
        r=i/(n-1)
        a=.41+r*1.93
        h=1.765-.022*r+.007*np.cos(23*r)
        drop=(.018 if crop else .028)+r*(.093 if wave else .049)+.011*np.sin(47*r)
        path=[]
        for u in np.linspace(0,1,6):
            offset=.12*np.sin(6*u+5*r) if wave else .027*np.sin(8*u)
            b=a+.49*u+offset
            rad=.080+.018*np.sin(2.8*u)+(.008 if wave else .001)+.004*np.sin(27*r+6*u)
            path.append([-.96*rad*np.sin(b),.010+rad*np.cos(b),h+.027*(1-u)-drop*u-.008*np.sin(3*u)])
        col=colour(hair)*(.69+.22*np.sin(i*7)+.14*r)
        if i%5==0 and wave:
            col+=.056
        kit.cord("head","head",path,[.007,.009,.011,.009,.006,.001] if wave else [.005,.009,.009,.008,.004,.001],col,1+i%4,6,.60,(0,.8,.4))
    # Damp, kinked fringe tucked under the broken edge, clear of the eye.
    for i in range(6):
        r=i/5
        start=np.array([-.016-.033*r,.090+.003*np.sin(r*16),1.786-.014*r])
        path=[]
        for u in np.linspace(0,1,5):
            path.append(start+[-u*(.035+.010*r),.008*np.sin(u*4)-u*r*.006,-u*(.031+.028*r if wave else .018+.022*r)-.007*np.sin(6*u+r)])
        kit.cord("head","head",path,[.004,.007,.006,.004,.0008],colour(hair)*(.72+.35*r),2+i%3,5,.60)
    # A small hook of hair at the ear catching the helmet light.
    if wave:
        for i in range(3):
            x=-.089-.006*i
            kit.cord("head","head",[(x,.052,1.735),(x-.014,.037,1.711),(x-.012,.014,1.689),(x+.008,.032,1.675-i*.009),(x+.018,.040,1.677-i*.009)],[.005,.008,.010,.006,.001],colour(hair)*1.16,3,5)


def fit(kit,row,profile,id):
    _,_,_,_,_,cloth,yoke,trim=profile
    a=kit.base["suit"]
    v=a["v"]
    x,y,z=v.T.copy()
    high=ramp(1.0,1.22,z)*ramp(1.611,1.46,z)
    waist=ramp(.70,.91,z)*ramp(1.415,1.13,z)
    in_body=ramp(.31,.198,abs(x))
    broad=row["fit"]=="broad"
    full=row["fit"]=="full"
    extra=(.021 if broad else -.006)*high+(.023 if full else -.005)*waist
    v[:,0]+=np.sign(x)*extra*ramp(.04,.15,abs(x))*in_body
    v[:,1]+=np.sign(y)*ramp(.03,.09,abs(y))*in_body*(waist*(.017 if full else -.002)-high*(.012 if broad else 0)*ramp(.02,-.095,y))
    # Dye the yoke and the lower suit independently of exposed tissue, boots and brass.
    blood=np.exp(-((x+.085)/.07)**4-((z-1.255)/.094)**4)*ramp(.052,.079,y)
    cuff=ramp(.36,.29,abs(x))
    metal=ramp(.987,1.024,z)*ramp(1.13,1.086,z)
    canvas=ramp(.136,.277,z)*ramp(1.606,1.547,z)*(1-.95*blood)*(1-.87*metal)
    # In the shader, remove the tobacco cast under the cloth dye only.
    strength={"8":.98,"7":.72,"3":.57,"4":.13}.get(id,.68)
    a["retain"]=1-canvas*strength
    mix(a["rgb"],canvas,cloth)
    mix(a["rgb"],canvas*ramp(1.145,1.260,z),yoke)
    cloth_pocket=ramp(.065,.048,abs(x-.096))*ramp(.11,.077,abs(z-1.362))*ramp(.069,.098,y)
    if row["sewn"]!="pocket":
        # Flatten the insulated pocket back into the yoke, including its three repairs.
        v[:,1]-=.014*cloth_pocket
        a["rgb"]*=1-cloth_pocket[:,None]*.44
        kit.parts["body"]=kit.parts["body"][:5]
    else:
        kit.parts["body"][5]["rgb"]*=colour(yoke)
    if row["upper"]=="oilskin":
        oilskin(kit,trim)
    elif row["upper"]=="bib":
        bib(kit,cloth,trim)
    cuff_and_boot(kit,row,trim)
    sewn(kit,row,id,trim)
    roots(kit,row["growth"])


def oilskin(kit,trim):
    # Rolled storm collar. The high point is behind the head and folds over one shoulder.
    rings=[]
    a=np.linspace(0,2*np.pi,20)
    for r,h in [(1.0,1.396),(.98,1.48),(.91,1.538),(.92,1.554),(.86,1.554),(.79,1.487)]:
        lift=(.024*np.cos(a)-.036*np.sin(a)+.013*np.cos(a*3))*ramp(1.403,1.544,h)
        rings.append(np.stack([.169*r*np.cos(a),.136*r*np.sin(a)-.018,h+lift],1))
    kit.strip("body","716b68",5,"chest",rings)
    kit.cord("body","chest",rings[3],.005,trim,1,5,.72,(0,0,1))
    salt=rings[3].copy()
    salt[:,2]-=.012+.005*np.sin(5*a)
    salt[:,1]+=.004
    kit.cord("body","chest",salt,.003,"c6b890",4,4,.66,(0,0,1))
    kit.cord("body","chest",[(.15,.055,1.512),(.08,.113,1.445),(-.032,.117,1.396),(-.090,.097,1.347)],[.031,.047,.041,.012],"544e44",5,7,.36)


def bib(kit,cloth,trim):
    # Breast panel slopes down on the quiet side, cropped above the wound.
    rings=[]
    for s in np.linspace(0,1,6):
        u=np.linspace(-1,1,11)
        x=.022+(.125+.004*s)*u
        z=1.294+.106*s+.050*u+.031*u*u+.007*np.cos(5*u+s*3)
        y=.121-.031*u*u+.007*np.sin(8*u+s)+.007*u+.006*np.sin(5*s)
        rings.append(np.stack([x,y,z],1))
    v=np.vstack(rings)
    j=np.arange(55).reshape(-1,11)[:,:-1].ravel()
    t=np.vstack([np.stack([j,j+11,j+1],1),np.stack([j+1,j+11,j+12],1)])
    depth=np.tile(np.linspace(-1,1,11),6)
    side=np.repeat(np.arange(6),11)
    wear=.46+.13*side/5+.117*np.cos(depth*8+side/5)-.05*depth
    kit.add("body",colour(cloth)*wear[:,None],0,"chest",v,t,[(u/10,s/5) for s in range(6) for u in range(11)])
    kit.cord("body","chest",rings[-1],.004,trim,4,5,.75)
    for side in (-1,1):
        start=rings[-1][1 if side<0 else -2]
        kit.cord("body","chest",[start-[0,0,.032],start+[0,.006,.01],(.116*side,.072,1.488),(.125*side,-.002,1.533),(.126*side,-.106,1.475)],[.018,.021,.022,.024,.020],trim,1,7,.35)
        kit.bar("body","chest",start+[0,.011,0],(.017,.005,.011),.005,"ab9168",6)


def cuff_and_boot(kit,row,trim):
    sealed=row["cuffs"]=="sealed"
    a=np.linspace(0,2*np.pi,13)
    for s in [-1,1]:
        # Boot tops share the shin, leaving the foot and ball contact chain free.
        high=.32 if sealed else .218
        rings=[]
        for z,radius in [(.099,.061),(high-.037,.081),(high-.014,.085),(high,.087),(high+.003,.072)]:
            rings.append(np.stack([s*.121+radius*np.cos(a),-.009+radius*1.23*np.sin(a),z+.009*np.cos(a)],1))
        bone="shin_l" if s<0 else "shin_r"
        kit.strip("body","756a60" if sealed else "89725a",3,bone,rings)
        if not sealed:
            path=[(s*.12+(-1)**k*.034,.093-.003*abs(k-2),.116+k*.022) for k in range(5)]
            kit.cord("body",bone,path,.005,trim,4,5)
    for side in (-1,1):
        # The right sleeve ends above the hook split.
        if side==-1:
            axis=unit(np.array([-.50,.22,-.84]))
            start=np.array([-.349,-.013,1.216])+axis*(.178 if sealed else .136)
            bone="forearm_l"
            r=.053
        else:
            axis=np.array([.6,.03,-.8])
            start=np.array([.17,-.022,1.452])+axis*.104
            bone="upperarm_r"
            r=.078
        b=unit(np.cross(axis,Y))
        c=np.cross(axis,b)
        rings=[start+offset*axis+scale*r*(b*np.cos(a[:,None])+c*np.sin(a[:,None])) for offset,scale in [(-.052,1.13),(-.021,1.07),(.002,1),(.010,.83)]]
        kit.strip("body","726457" if sealed else trim,3 if sealed else 7,bone,rings)


def sewn(kit,row,id,trim):
    code=row["sewn"]
    if code=="keeper":
        kit.cord("body","chest",[(.124,.018,1.544),(.107,.104,1.474),(.077,.139,1.389),(.040,.143,1.34),(.003,.138,1.302)],[.018,.029,.025,.025,.019],"8f6852",1,8,.46)
        kit.bar("body","chest",(.076,.146,1.395),(.034,.006,.024),.008,trim,6,.12,.38)
        kit.bar("body","chest",(.077,.153,1.394),(.028,.004,.012),.006,"593d2b",1,.12,.38)
        if id=="8":
            for i in range(2):
                kit.cord("body","chest",[(.055,.15,1.357-.014*i),(.074,.151,1.35-.014*i),(.084,.148,1.347-.014*i)],.004,"eadabd",6,5)
    if code=="guard":
        kit.cord("body","forearm_l",[(-.345,.032,1.219),(-.37,.057,1.164),(-.415,.083,1.087),(-.45,.090,1.034)],[.044,.058,.055,.036],"9c6d42",1,9,.48)
        kit.cord("body","forearm_l",[(-.395,.079,1.161),(-.385,.092,1.132),(-.369,.095,1.102)],.012,trim,4,6)
    if code=="knee":
        for s in ([-1,1] if id=="6" else [-1]):
            bone="shin_l" if s<0 else "shin_r"
            kit.bar("body",bone,(s*.115,.095,.471),(.076,.027,.085),.034,"665041",3,0,.04,.009,.006)
            kit.cord("body",bone,[(s*.115+u*.047,.132,.486-.042*np.sin((u+1)*1.57)) for u in np.linspace(-1,1,8)],.009,"4c4039",3,6)


def roots(kit,stage):
    n={"I":1,"II":2,"III":3}[stage]
    for i in range(n):
        path=[(.16,.043,1.509),(.137,.092,1.465),(.115,.125,1.411),(.046,.145,1.355),(.016,.129,1.30),(.001,.134,1.224),(-.042,.138,1.171),(-.096,.144,1.103)]
        path=np.array(path[:[3,5,8][n-1]-(1 if i==2 else 0)])
        t=np.linspace(0,1,len(path))
        path[:,0]+=.018*i+.019*np.sin(6*t+i*3.7)*t
        path[:,1]+=.005*np.cos(i+5*t)
        path[:,2]+=.023*np.sin(4.6*t+i*2.9)*t
        if n==1:
            kit.cord("body","chest",path,[.007,.012,.003],"b19272",4,5)
        else:
            kit.cord("head","chest",path,np.linspace(.010-i*.002,.001,len(path)),"562d29",0,6,.7)


def dress(kit,number):
    look=next(x for x in json.loads((cache/"host.looks.json").read_text())["looks"] if x["name"]==number)
    row=look["parts"]
    head(kit,row,people[number])
    fit(kit,row,people[number],number)
