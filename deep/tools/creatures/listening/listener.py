"""The silent listener. Long crossed forelimbs and four folded, independently hinged ears."""
from lofts import *

coat = "sleeves"
choir = "body__ear__choir"


def leaves(s,side,upper,tuned):
    prefix = "podu" if upper else "podd"
    hinge = chain(prefix+side,prefix+"2"+side,1,1.071,1.278)
    group = choir if tuned else "folds"
    h = 1 if upper else -1
    end = (1.574 if upper else 1.498) if tuned else (1.526 if upper else 1.564)

    def leaf(u,v):
        # A deep rolled longitudinal channel at the windward end.
        envelope = np.maximum(.001,np.sin(np.pi*u))**.61
        span = np.interp(u,[0,.18,.43,.67,.85,1],[.062,.139,.154,.113,.071,.009])
        opening = (.3 if upper else .2)
        curl = np.clip((u-(1-opening/(end-.806)))*8,0,1) if tuned else .08
        curve = -.055+v*(1.638 if upper else 1.586)
        outside = .026*np.exp(-((v-.74)/.16)**2)*envelope
        r = span*(1+.055*np.sin(5*u+2*v))+outside
        r += curl*(.029*np.cos(v*6.28)-.007)*envelope
        y = .806+u*(end-.806)+envelope*(.054*(v-.43)+.021*np.sin(v*5+u*7))
        x = s*(r*np.sin(curve)+envelope*(.02+.022*curl)*v+.002)
        z = 1.18+h*(r*np.cos(curve)+.019*envelope)-.018*u
        if tuned:
            x += s*.017*curl*u
            z += h*(.016*curl*u+.014*envelope)
        else:
            z += h*.049*envelope*u
        if not upper:
            # The return lip sits close to the jaw. Leave room for the lower
            # pair to turn apart at full gape without widening the silhouette.
            tuck = envelope*np.exp(-(v/.31)**2)
            x += s*.017*tuck
            z += .038*tuck
        return np.stack([x,y,z],axis=-1)
    u,v = np.meshgrid(np.linspace(0,1,25),np.linspace(0,1,14),indexing="ij")
    q = leaf(u,v)
    surface(q,"brow",hinge,group,1.42,False,s*h<0)
    # Pale underside just inside the plum fold. The original red fan runs
    # between the leaves, with its original emission and four-way weights.
    if tuned:
        lining = q.copy()
        lining[:,:,0] *= .70
        lining[:,:,2] = 1.18+.70*(lining[:,:,2]-1.18)
        surface(lining,"wax",hinge,group,1.,False,s*h>0)
    t = np.linspace(0,1,17)
    for margin in [0.,1.]:
        ridge(leaf(t,t*0+margin),[.006,.013,.009,.015,.004],"shell",hinge,group,Z,18,9,grain=.06)
    # A keel turns around the listening edge in profile.
    ridge(leaf(t,t*0+.715),[.002,.013,.022,.009,.002],"mantle",hinge,group,Z,17,9,keel=.4)
    if tuned:
        # Comb teeth are cut into the return, without luminous tips.
        for j,u0 in enumerate([.42,.51,.60,.675,.74,.79,.835]):
            v = np.linspace(.08,.81+.06*np.cos(j),5)
            p = leaf(u0+.06*(v-.2),v)
            p[:,0] *= .57
            p[:,2] = 1.18+.57*(p[:,2]-1.18)
            ridge(p,[.001,.007,.005,.0006],"wax",hinge,group,Y,6,6)
        grit = "body__sand__"+("right" if s==1 else "left")
        for j in [0,2,3,5,6,9]:
            a = .44+j*.044
            t = np.linspace(a,a+.036,4)
            ridge(leaf(t,t*0+.96)+[.011*s,0,.007*h],[.001,.005,.003,.0005],"sand",hinge,grit,Z,4,5)

def limbs(s,side):
    def draw(points,r,mat,bone,guide=X,n=12,m=12,**kw):
        return ridge(np.array(points)*[s,1,1],r,mat,bone+side,coat,guide,n,m,**kw)
    height = .021 if s>0 else -.007
    draw([(.206,.363,1.102),(.19,.332,1.197),(.148,.219,1.273),(.096,.082,1.314),(.071,-.053,1.335+height)],
         [(.045,.039),(.063,.039),(.067,.042),(.04,.029),(.004,.006)],"mantle","scap",X,19,18,keel=.28,grain=.065)
    draw([(.263,.335,1.113),(.241,.255,1.199),(.17,.145,1.276),(.107,.051,1.32+height)],
         [.01,.024,.026,.001],"brow","scap",X,15,12,keel=.28)
    draw([(.2,.36,1.108),(.271,.27,1.031),(.32,.186,.913),(.383,.077,.743)],
         [.047,.069,.049,.037],"muscle","uparm",Y,17,14)
    draw([(.221,.395,1.109),(.29,.303,1.047),(.35,.18,.91),(.382,.091,.777)],
         [(.009,.01),(.032,.051),(.021,.044),(.004,.008)],"shell","uparm",X,14,12,keel=.27)
    draw([(.373,.104,.724),(.387,.061,.754),(.402,-.012,.821),(.395,-.026,.845)],
         [.035,.055,.032,.002],"shell","forearm",X,13,12)
    draw([(.38,.081,.744),(.372,.156,.657),(.353,.289,.473),(.335,.42,.284)],
         [.047,.053,.033,.034],"cord","forearm",X,16,14)
    draw([(.348,.413,.295),(.372,.29,.461),(.416,.149,.647),(.41,.042,.745),(.408,-.012,.784)],
         [(.017,.024),(.048,.039),(.044,.053),(.027,.042),(.002,.003)],"plate","forearm",X,20,16,keel=.43)
    draw([(.33,.392,.332),(.337,.43,.273),(.34,.492,.217),(.339,.562,.171)],
         [(.029,.028),(.048,.048),(.064,.041),(.067,.043)],"shell","hand",X,14,14)
    # Load-bearing dorsal sleeves and polished nail sheaths. The old tips remain exposed.
    for j,(x,y,z,x1,y1,z1,x2,y2,z2) in enumerate([
        (.285,.545,.165,.222,.735,.235,.2,.865,.125),
        (.34,.57,.165,.345,.795,.255,.352,.94,.13),
        (.392,.545,.16,.488,.715,.23,.548,.825,.12),
        (.29,.43,.235,.185,.465,.185,.135,.52,.095)]):
        finger = "f"+"abcd"[j]
        draw([(x,y,z),(x*.75+x1*.25,y*.75+y1*.25,z*.75+z1*.25+.018),(x1,y1,z1+.007)],
             [.028,.025,.022],"shell",finger+"1",Z,10,10,keel=.18)
        draw([(x1,y1,z1),(x1*.62+x2*.38,y1*.62+y2*.38,z1*.62+z2*.38+.02),(x2,y2,z2+.004)],
             [.024,.022,.015],"brow",finger+"2",Z,10,10)
        draw([(x1,y1,z1+.002),(x1,y1+.023,z1+.024),(x2,y2,z2+.012)],
             [.012,.013,.002],"knuckle",finger+"2",X,9,8)
    # Long tendons converge into a double wrist fold.
    for i in [-1,1]:
        draw([(.378+i*.019,.088,.765),(.357+i*.022,.207,.611),(.337+i*.016,.342,.398),
              (.334+i*.012,.414,.306)], [.017,.022,.011,.009],"hide","forearm",Y,14,8)
        draw([(.316+i*.021,.402,.307),(.333+i*.031,.457,.273),(.339+i*.044,.511,.224),
              (.344+i*.055,.551,.194)], [.006,.012,.009,.004],"plate","hand",X,10,9)
    draw([(.11,-.53,1.012),(.186,-.382,.907),(.253,-.267,.763),(.27,-.20,.653)],
         [.061,.091,.059,.034],"muscle","thigh",X,14,14)
    draw([(.249,-.235,.687),(.23,-.366,.833),(.174,-.491,.961),(.141,-.55,1.037),(.141,-.602,1.059)],
         [(.018,.025),(.065,.063),(.063,.061),(.031,.044),(.002,.004)],"mantle","thigh",X,17,14,keel=.47)
    draw([(.267,-.191,.664),(.277,-.298,.583),(.25,-.52,.456),(.233,-.689,.378)],
         [.039,.054,.032,.026],"shell","shin",X,15,12)
    draw([(.233,-.685,.375),(.235,-.638,.293),(.245,-.567,.151),(.252,-.532,.07)],
         [.03,.038,.022,.028],"plate","foot",X,15,12)

    draw([(.247,-.677,.398),(.259,-.641,.302),(.261,-.562,.162),(.262,-.526,.062)],
         [.016,.021,.014,.009],"cord","foot",X,12,9)
    draw([(.244,-.217,.672),(.249,-.316,.558),(.233,-.532,.42),(.225,-.671,.358)],
         [.018,.028,.019,.007],"hide","shin",X,12,9)
    draw([(.153,-.485,.953),(.20,-.336,.848),(.274,-.186,.686),(.276,-.211,.636)],
         [.024,.045,.044,.009],"plate","thigh",X,13,10,keel=.33)


def sculpt():
    for s,side in sides:
        limbs(s,side)
        for tuned in [False,True]:
            for upper in [True,False]:
                leaves(s,side,upper,tuned)
        ridge([(s*.043,.39,1.167),(s*.059,.552,1.134),(s*.062,.722,1.18),(s*.047,.841,1.21)],
              [.031,.032,.028,.019],"cord",chain("neck1","neck2",1,.50,.658),coat,X,14,10)
        # Thin paired saddles overlap the old spine. End the dry shell before the
        # soft windpipe and leave the full sightline below the ribs to the gut.
        mirror = np.array([s,1,1])
        for path,radii,a,b,lo,hi in [
            ([(.031,.414,1.187),(.084,.335,1.236),(.102,.218,1.276),(.063,.106,1.327),(.023,.022,1.34)],
             [(.016,.009),(.069,.024),(.071,.028),(.059,.023),(.004,.003)],"spine2","chest",.02,.19),
            ([(.077,.15,1.275),(.092,.033,1.29),(.076,-.111,1.275),(.039,-.241,1.253),(.021,-.281,1.237)],
             [(.032,.012),(.056,.029),(.052,.025),(.026,.017),(.002,.001)],"spine1","spine2",-.21,-.056),
            ([(.061,-.14,1.239),(.085,-.238,1.187),(.071,-.371,1.149),(.043,-.483,1.125),(.022,-.553,1.109)],
             [(.014,.009),(.045,.027),(.049,.023),(.027,.016),(.003,.002)],"pelvis","spine1",-.434,-.30)]:
            ridge(np.array(path)*mirror,radii,"mantle",chain(a,b,1,lo,hi),coat,X,16,15,keel=.18,grain=.04)
        ridge(np.array([(.141,.31,1.18),(.176,.221,1.14),(.17,.12,1.054),(.145,.076,.982)])*mirror,
              [.026,.033,.018,.008],"cord",chain("spine2","chest",1,.02,.19),coat,Y,13,10)
