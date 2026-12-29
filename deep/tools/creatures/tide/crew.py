"""Separable head, hair, cloth and hardware patterns fitted before export."""
import json
import numpy as np
from shift import Y,unit,cache,colour,ramp
from hats import hats,cut

# age, face shaping, skin, hair, hat, main canvas, yoke, bindings
people={
 "7":(51,"F","947267","3e2e25","c88c42","e7a870","efa36c","ffac38"),
 "4":(59,"M","c0b29f","8b847d","cb7934","ff9e48","f4ba69","dccca6"),
 "3":(43,"M","887e67","332623","628579","e59e21","fbaa21","ff9b2b"),
 "8":(24,"F","dfc5b4","693a24","e6a335","ffd131","ffab21","dba058"),
 "1":(54,"F","a38c73","6f6663","b98c51","db963d","e7ab5a","efce84"),
 "2":(27,"F","825447","271f1c","db892d","466ebd","5586d7","f49f26"),
 "5":(32,"M","735040","231e1e","514646","c79535","ce9c45","ffac42"),
 "6":(38,"M","c38666","592c1f","eb9341","ef6327","ff8d31","edbd60"),
 "9":(46,"F","d6b798","68483c","cd8836","547359","b6d989","516844"),
 "10":(36,"M","be9e80","261f1e","bf8149","cb673a","d57b49","dc9839"),
}


def mix(rgb,amount,shade):
    rgb+=np.asarray(amount)[:,None]*(colour(shade)-rgb)


def head(kit,row,profile,number):
    age,gender,skin,hair,hat,*_=profile
    style=row["head"]
    woman=gender=="F"
    a=kit.base["skull"]
    v=a["v"]
    template=v.copy()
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
    # The lamp pulls warm highlights out of exposed flesh. Cool these locally.
    a["retain"]=1-complexion*{"1":.52,"2":.24,"3":.50,"4":.62,"5":.34,"6":.24,
                               "7":.38,"8":.64,"9":.53,"10":.37}[number]
    a["rgb"]*=1+complexion[:,None]*[.042,.206,.256]
    below_ear=ramp(1.79,1.75,z)*ramp(.035,-.004,y)*ramp(.065,.093,abs(x))
    mandible=ramp(.068,.090,abs(x))*ramp(.024,.061,y)*ramp(1.76,1.71,z)
    a["rgb"]*=1-.36*np.maximum(below_ear,mandible)[:,None]
    # Dust on the cheekbones, keeping the hollows under the eye.
    chalk={"2":.31,"3":.49,"5":.49,"9":.18,"10":.20}.get(number,.10)
    mix(a["rgb"],complexion*chalk*(.53+.47*cheek),"d5bf9d")
    hats(kit,number,hat,hair,skin,template)
    for cap in kit.parts["head"][4:]:
        cx,cy,cz=cap["v"].T
        fall=ramp(.014,.088,cy)*ramp(1.732,1.791,cz)
        mix(cap["rgb"],fall*(.62 if number in ("2","3","5") else .41 if number=="9" else .22),"efbc6d")
    # Individual cant from the shared collar. Keep the crown inside the target.
    tilt=np.deg2rad({"7":-5,"4":5,"8":-2,"6":6,"9":-6,"1":4,"10":-3}.get(number,0))
    for piece in [a,*kit.parts["head"][4:]]:
        v=piece["v"]
        k=tilt*ramp(1.535,1.615,v[:,2])
        x=v[:,0].copy()
        v[:,0]+=(v[:,2]-1.558)*np.sin(k)
        v[:,2]-=x*np.sin(k)
    for name in ("claws","swing"):
        piece=kit.base[name]
        piece["rgb"]*=[.82,.79,.72]
    # The shaded side of the moult stays dark underneath the bright rim.
    carapace=kit.base["back"]
    cx,cy,cz=carapace["v"].T
    crest=ramp(1.49,1.63,cz)*ramp(-.04,-.15,cy)
    carapace["rgb"]*=1-.34*crest[:,None]
    growth(kit,row["growth"])


def growth(kit,stage):
    # One folded leaf shape, three ages of the colony.
    leaf=kit.base["leaves"]
    x,y,z=leaf["v"].T.copy()
    tip=ramp(.14,.237,x)
    if stage!="III":
        k=1 if stage=="I" else 2
        assert len(leaf["t"])==3*452
        cut(leaf,np.arange(1356)<k*452)
        tip=ramp(.14,.237,leaf["v"][:,0])
        # Fold the free limbs in toward the spine. Keep the amber knot exposed
        # and unchanged, tuck the outer lower plates under the shoulder blades.
        claw=kit.base["claws"]
        v=claw["v"]
        factor=(1 if k==1 else .44)
        far=ramp(.066,.162,abs(v[:,0]))
        v[:,0]*=1-.31*factor*far
        v[:,2]-=far*factor*(.211+.092*ramp(.005,.19,v[:,1]))
        v[:,1]-=.075*far*factor
        back=kit.base["back"]
        p=back["v"]
        skirt=ramp(1.38,1.19,p[:,2])*ramp(.063,.159,np.abs(p[:,0]))
        p[:,0]*=1-.38*factor*skirt
        p[:,1]+=.065*factor*skirt
    if stage=="I":
        leaf["v"][:,0]-=.031*tip
        leaf["v"][:,2]-=.022*tip
        leaf["rgb"]*=[.85,.83,.87]
    elif stage=="III":
        leaf["v"][:,1]-=.016*tip
        leaf["v"][:,2]+=.027*tip


def hair_cap(kit,style,hair):
    # Locks flow around the broken brim. Each tuft tapers into the close undercut.
    wave="waves" in style
    crop="crop" in style
    n=12 if wave else 8
    if style=="curls":
        for i in range(14):
            a=.74+.126*i
            t=np.linspace(0,5.8,7)
            r=.104+.008*np.sin(t)+.004*np.sin(i*5)
            h=1.777-.039*a+.011*np.cos(3*i)
            p=np.stack([-r*np.sin(a+.166*np.cos(t)),1.02*r*np.cos(a+.166*np.cos(t)),h+.021*np.sin(t+.44)],1)
            kit.cord("head","head",p,[.004,.009,.011,.010,.010,.006,.001],colour(hair)*(.8+.17*np.cos(i*7)),2+i%4,5,.82)
        return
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
    # Fill the sleeves and trouser legs out from their own centre lines.
    upper=ramp(1.02,1.29,z)*ramp(1.576,1.455,z)
    sleeve=ramp(.155,.259,abs(x))*upper
    trousers=ramp(.178,.348,z)*ramp(.957,.741,z)
    hip=ramp(.62,.807,z)*ramp(1.095,.936,z)*ramp(.295,.215,abs(x))
    width=(.018 if full else .011 if broad else -.010)
    v[:,0]+=width*np.tanh((x-.115*np.sign(x))/.052)*trousers
    v[:,0]+=np.sign(x)*((.022 if broad else .009 if full else -.011)*sleeve+width*hip)
    v[:,1]+=np.tanh(14*y)*width*(trousers+.77*hip+.8*sleeve)
    v[:,1]+=(.028 if full else -.007)*waist*ramp(.042,.115,y)
    # Dye the yoke and the lower suit independently of exposed tissue, boots and brass.
    blood=np.exp(-((x+.085)/.07)**4-((z-1.255)/.094)**4)*ramp(.052,.079,y)
    cuff=ramp(.36,.29,abs(x))
    metal=ramp(.987,1.024,z)*ramp(1.13,1.086,z)
    canvas=ramp(.136,.277,z)*ramp(1.606,1.547,z)*(1-.95*blood)*(1-.87*metal)
    # Keep the old ochre in the oil and shadow where the new dye
    # takes poorly. Harder deposits follow the wet knee and front hem.
    tide=.017*np.sin(38*x+12*y)+.008*np.sin(86*y-55*z)+.005*np.cos(74*x+33*z)
    front=ramp(-.01,.075,y)
    pit=ramp(.128,.207,abs(x))*np.exp(-((z-1.319+tide)/.105)**2)
    belly=front*np.exp(-((z-1.151+tide)/.053)**2-((x-.041)/.109)**2)
    hem=ramp(.414,.286,z+tide)
    hollow=np.exp(-((z-.529+tide)/.084)**2)*ramp(.028,-.046,y)
    tear=np.exp(-((x+.115+tide*.28)/.064)**4-((z-.495+tide*.55)/.079)**4)*front
    spill=front*np.exp(-((x-.079+tide)/.071)**2-((z-.832)/.101)**2)
    grime=np.maximum.reduce([.85*pit,.76*belly,.71*hem,.83*hollow,tear,.70*spill])
    if id in ("2","3","6"):
        grime*=1-(.54 if id=="2" else .32)*ramp(1.09,1.19,z)
    a["retain"]=1-canvas*(.96-.81*grime)
    mix(a["rgb"],canvas,cloth)
    if id=="9":
        # Sun-faded olive cloth stops at the belt. The rust trousers retain
        # their original underdye, even along the edge of the waistband.
        jacket=canvas*ramp(1.073,1.121,z)
        mix(a["rgb"],jacket,"abce7e")
        a["retain"]*=1-.99*jacket
    mix(a["rgb"],canvas*ramp(1.145,1.260,z),yoke)
    # The faded denim and bottle-green jackets stop at the belt.
    if id in ("2","9"):
        mix(a["rgb"],canvas*ramp(1.087,1.016,z),"f86521" if id=="2" else "c96526")
    # Dust catches at raised creases and the faded outside of each knee.
    knee=ramp(.018,.085,y)*np.exp(-((z-.51-.016*np.sin(45*x))/.127)**2)
    shoulder=ramp(.074,.186,abs(x))*np.exp(-((z-1.458)/.097)**2)
    grit=.77+.12*np.sin(68*y+31*x)+.11*np.cos(104*z+55*x)
    worn=(.10*ramp(.13,.21,abs(x))+.47*knee+.61*shoulder)*grit
    if id in ("2","9"):
        worn*=1-.64*ramp(1.1,1.28,z)
    mix(a["rgb"],canvas*worn,"e6d6b5")
    # Pale, dirty belt. Two broad waxed tapes running up the shoulder,
    # and a broken band about the calf for the underground crews.
    mix(a["rgb"],metal*.86,"e4cd9d")
    tape=ramp(.042,.016,abs(abs(x)-.121+.031*(z-1.3)))*ramp(1.05,1.21,z)*ramp(1.54,1.46,z)
    if id in ("1","4","6","8"):
        tape=np.maximum(tape,np.exp(-((z-.358+.008*np.sin(x*34))/.031)**4))
    if id not in ("2","9"):
        mix(a["rgb"],canvas*tape*(.72+.22*grit),"ff9a2c" if id=="3" else "ffdda0")
    a["rgb"]*=1-canvas[:,None]*(.042+.033*np.sin(y*33+z*14+1.9*np.cos(32*x)))[:,None]
    # Ground-in black coal. A crescent on each kneecap, seat rubbed
    # at the sit bones, and streaks from the boot lip up the hem.
    grit=.5+.19*np.sin(83*z+51*y)+.18*np.cos(117*x-37*z)+.13*np.sin(133*y+67*x)
    bent=z+.59*tide+.014*np.sin(31*x)
    kneel=front*np.exp(-((bent-.474)/.057)**2)*ramp(.083,.041,abs(abs(x)-.113))
    seat=ramp(-.032,-.105,y)*np.exp(-((bent-.894-.17*x)/.101)**2-((abs(x)-.082)/.103)**4)
    seat*=.76+.14*np.sin(31*x+23*z)
    if id!="9":
        seat+=.34*ramp(-.022,-.096,y)*np.exp(-((bent-.793-.09*x)/.093)**2)
        seat=np.minimum(1.,seat)
    cuff_dirt=ramp(.36,.244,z+tide)*(.74+.26*np.sin(39*x+23*y))
    coal=canvas*np.maximum.reduce([kneel,seat,cuff_dirt])*(.44+.58*grit)
    mix(a["rgb"],coal,"242422")
    a["retain"]+=.71*coal*(1-a["retain"])
    # A hand follows the outside seam down and in. A shoulder of oil
    # fades more slowly on the inside edge. The rest of the thigh gets
    # a wiped finish, specified in the lowest four percent of dye alpha.
    if id in ("1","3","5","6","7","8","10"):
        bias=-1 if id in ("1","3","8","10") else 1
        drag=abs(x)-(.113+.012*bias)-(.866-z)*.085+.009*np.sin(11*z+int(id)*1.7)
        drag+=.27*tide
        thigh=front*ramp(1.01,.877,bent)*ramp(.389,.599,bent)
        wiped=thigh*(.90 if id=="1" else .43)
        uptake=np.exp(-(drag/np.where(drag>0,.041,.082))**2)
        uptake*=.79+.19*np.sin(13*z+26*x+bias)+.11*grit
        a["retain"]*=1-wiped
        smear=thigh*uptake*(.96 if id=="1" else .60)
        mix(a["rgb"],smear,"362419")
        # Carry a film of oil from the heel of the palm down the leg.
        # The inside of this curved mark is wider and loses its edge first.
        mark=thigh*np.exp(-(drag/.053)**2)*(.78+.22*grit)
        a["rgb"]*=1.-((.34 if id=="1" else .19)*mark)[:,None]
    if id in ("2","3","8"):
        # Some of the grease has rubbed off the high faces of the
        # loaded thigh. Keep the soaked lower legs and seat.
        high=ramp(.39,.65,z)*ramp(1.025,.94,z)*ramp(-.10,.03,y)
        a["retain"]*=1-(.85 if id=="2" else .34)*high
    mix(a["rgb"],tear*.89,"a04a38")
    cloth_pocket=ramp(.065,.048,abs(x-.096))*ramp(.11,.077,abs(z-1.362))*ramp(.069,.098,y)
    if row["sewn"]!="pocket":
        # Flatten the insulated pocket back into the yoke, including its three repairs.
        v[:,1]-=.014*cloth_pocket
        a["rgb"]*=1-cloth_pocket[:,None]*.18
        kit.parts["body"]=kit.parts["body"][:5]
    else:
        kit.parts["body"][5]["rgb"]*=colour(yoke)
    if id=="5":
        mix(a["rgb"],canvas*ramp(.11,.24,abs(x))*ramp(.80,1.26,z),"e79f56")
    if row["upper"]=="oilskin":
        oilskin(kit,trim,id)
    elif row["upper"]=="bib":
        bib(kit,cloth,trim)
    else:
        zip_front(kit,"92ad66" if id=="9" else trim,full,id)
    cuff_and_boot(kit,row,"d99035" if id=="2" else trim)
    sewn(kit,row,id,trim)
    roots(kit,row["growth"])


def zip_front(kit,trim,full,number):
    # The collar is turned down for stores and up for a shaft draught.
    rise=.022 if number in ("2","6") else -.031
    for side in [-1,1]:
        path=[(.113*side,-.033,1.514),(.109*side,.045,1.512+rise),(.072*side,.094,1.476+rise),(.022*side,.129,1.393+rise)]
        kit.cord("body","chest",path,[.029,.045,.035,.014],trim,7,6,.42)
    path=np.array([(.002,.131,1.414+rise),(.008,.136,1.35),(-.005,.144,1.267),(.006,.146,1.189),(.001,.158,1.106)])
    if full:
        path[:,1]+=[0,.007,.026,.036,.039]
    kit.cord("body","chest",path,.015,"74543d",1,6,.48)
    follow_spine(kit.parts["body"][-1])
    kit.cord("body","chest",path+[.003,.008,0],.004,"b79662",2,5)
    follow_spine(kit.parts["body"][-1])
    kit.bar("body","chest",path[1]+[0,.012,0],(.008,.003,.017),.004,"c1ab74",6,.06,-.19)


def follow_spine(part):
    k=ramp(1.21,1.31,part["v"][:,2])
    part["w"][:,2]=1-k
    part["w"][:,3]=k


def oilskin(kit,trim,id):
    # Rolled storm collar. The high point is behind the head and folds over one shoulder.
    rings=[]
    a=np.linspace(0,2*np.pi,20)
    for r,h in [(1.0,1.396),(.98,1.48),(.91,1.538),(.92,1.554),(.86,1.554),(.79,1.487)]:
        lift=(.024*np.cos(a)-.036*np.sin(a)+.013*np.cos(a*3))*ramp(1.403,1.544,h)
        rings.append(np.stack([.169*r*np.cos(a),.136*r*np.sin(a)-.018,h+lift],1))
    kit.strip("body","888c8d" if id=="7" else "814e38",5,"chest",rings)
    kit.cord("body","chest",rings[3],.005,trim,1,5,.72,(0,0,1))
    salt=rings[3].copy()
    salt[:,2]-=.012+.005*np.sin(5*a)
    salt[:,1]+=.004
    if id=="7":
        kit.cord("body","chest",salt,.005,"e6ded1",4,4,.66,(0,0,1))
        kit.cord("body","chest",[(.152,.064,1.513),(.079,.129,1.464),(-.042,.145,1.418),(-.119,.111,1.364)],[.003,.008,.004,.002],"e0d4c4",7,4,.61)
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
    wear*=1-.32*np.exp(-((depth-.38)/.35)**2-((side-4)/1.85)**2)
    kit.add("body",colour(cloth)*wear[:,None],0,"chest",v,t,[(u/10,s/5) for s in range(6) for u in range(11)])
    kit.cord("body","chest",rings[-1],.004,trim,4,5,.75)
    for side in (-1,1):
        start=rings[-1][1 if side<0 else -2]
        kit.cord("body","chest",[start-[0,0,.032],start+[0,.006,.01],(.116*side,.072,1.488),(.125*side,-.002,1.533),(.126*side,-.106,1.475)],[.018,.021,.022,.024,.020],trim,1,7,.35)
        strap=kit.parts["body"][-1]
        height=strap["v"][:,2]
        strap["rgb"]*=(.85-.37*np.exp(-((height-1.482+.019*side)/.043)**2))[:,None]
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
    if code=="wallet":
        kit.bar("body","chest",(.106,.133,1.364),(.063,.011,.073),.014,"654832",1,.34,-.087,.011,.009)
        kit.bar("body","chest",(.106,.146,1.36),(.052,.004,.059),.009,"a47f55",1,.34,-.087,.013,.006)
        kit.cord("body","chest",[(.054,.171,1.416),(.09,.166,1.419),(.147,.142,1.410)],.006,"d1c096",7,4)
    if code=="pocket":
        if id=="2":
            for i in range(3):
                kit.cord("body","chest",[(.068,.171,1.428-i*.013),(.083,.168,1.426-i*.013),(.099,.166,1.423-i*.013)],.003,"ede4cc",4,4)
        else:
            for i in range(7):
                x=.095+.007*i
                z=1.423-.006*i
                kit.cord("body","chest",[(x,.165-.002*i,z-.014),(x+.009,.167-.002*i,z),(x+.009,.158-.002*i,z+.009)],.0017 if i%2 else .003,"c4b393",7,4)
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
        guard=kit.parts["body"][-2]
        x,y,z=guard["v"].T
        if id=="5":
            guard["rgb"]*=1-.38*(.5+.5*np.cos(x*293+z*57)*np.sin(y*282))[:,None]
        elif id=="10":
            mix(guard["rgb"],np.exp(-((z-1.129)/.045)**2),"ceb187")
        else:
            mix(guard["rgb"],np.exp(-((z+.72*x-.862)/.013)**2),"e0c39c")
    if code=="knee":
        for s in ([-1,1] if id=="6" else [-1]):
            bone="shin_l" if s<0 else "shin_r"
            kit.bar("body",bone,(s*.115,.095,.471),(.076,.027,.085),.034,"665041",3,0,.04,.009,.006)
            kit.cord("body",bone,[(s*.115+u*.047,.132,.486-.042*np.sin((u+1)*1.57)) for u in np.linspace(-1,1,8)],.006,"c0a57b" if id=="6" else "302c29",3,6)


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
            follow_spine(kit.parts["head"][-1])


def dress(kit,number):
    look=next(x for x in json.loads((cache/"host.looks.json").read_text())["looks"] if x["name"]==number)
    row=look["parts"]
    number=row.get("cut",number)
    head(kit,row,people[number],number)
    fit(kit,row,people[number],number)
    return row
