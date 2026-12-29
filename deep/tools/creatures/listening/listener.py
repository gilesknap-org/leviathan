"""The silent listener. Long crossed forelimbs and four folded, independently hinged ears."""
from lofts import *

coat = "sleeves"
choir = "body__ear__choir"


def leaves(s,side,upper,tuned):
    prefix = "podu" if upper else "podd"
    hinge = chain(prefix+side,prefix+"2"+side,1,1.071,1.278)
    group = choir if tuned else "folds"
    h = 1 if upper else -1
    end = (1.574 if upper else 1.462) if tuned else (1.526 if upper else 1.564)

    def leaf(u,v):
        # A deep rolled longitudinal channel at the windward end.
        envelope = np.maximum(.001,np.sin(np.pi*u))**.61
        span = np.interp(u,[0,.18,.43,.67,.85,1],[.062,.139,.154,.113,.071,.009])
        opening = (.3 if upper else .2)
        curl = np.clip((u-(1-opening/(end-.806)))*8,0,1) if tuned else .08
        curve = (.04 if upper else .09)+v*(1.36 if upper else 1.13)
        outside = .026*np.exp(-((v-.74)/.16)**2)*envelope
        r = span*(1+.055*np.sin(5*u+2*v))+outside
        r += curl*(.029*np.cos(v*6.28)-.007)*envelope
        y = .806+u*(end-.806)+envelope*(.054*(v-.43)+.021*np.sin(v*5+u*7))
        x = s*(r*np.sin(curve)+envelope*(.02+.022*curl)*v+.009)
        z = 1.18+h*(r*np.cos(curve)+.019*envelope)-.018*u
        if tuned:
            x += s*.052*curl*u
            z += h*(.036*curl*u+.024*envelope)
        else:
            z += h*.049*envelope*u
        return np.stack([x,y,z],axis=-1)
    u,v = np.meshgrid(np.linspace(0,1,25),np.linspace(0,1,14),indexing="ij")
    q = leaf(u,v)
    surface(q,"brow",hinge,group,1.42,False,s*h<0)
    t = np.linspace(0,1,17)
    for margin in [0.,1.]:
        ridge(leaf(t,t*0+margin),[.006,.013,.009,.015,.004],"shell",hinge,group,Z,18,9,grain=.06)
    # A keel turns around the listening edge in profile.
    ridge(leaf(t,t*0+.715),[.002,.013,.022,.009,.002],"mantle",hinge,group,Z,17,9,keel=.4)
    if tuned:
        # Comb teeth are cut into the return, without luminous tips.
        for j,u0 in enumerate([.42,.51,.60,.675,.74,.79,.835]):
            v = np.linspace(.15,.84+.09*np.cos(j),5)
            p = leaf(u0+.06*(v-.2),v)-np.array([s*.005,0,h*.007])
            ridge(p,[.001,.007,.005,.0006],"wax",hinge,group,Y,6,6)
        grit = "body__sand__"+("right" if s==1 else "left")
        for j in [0,2,3,5,6,9]:
            a = .44+j*.044
            t = np.linspace(a,a+.036,4)
            ridge(leaf(t,t*0+.96)+[.011*s,0,.007*h],[.001,.005,.003,.0005],"sand",hinge,grit,Z,4,5)
    # The folded membrane carries the two original hinge chains.
    if not upper:
        return
    def pleat(p):
        w = np.clip((1.268-p[:,2])/.16,0,1)
        a = hinge(p)
        b = chain("podd"+side,"podd2"+side,1,1.071,1.278)(p)
        return {**{k:v*(1-w) for k,v in a.items()},**{k:v*w for k,v in b.items()}}
    u,v = np.meshgrid(np.linspace(0,1,13),np.linspace(-1,1,19),indexing="ij")
    t = u*(.407+.076*np.cos(v*8)**2+.04*v)
    r = .05+.065*np.sin(t*6)+.014*np.cos(v*9*np.pi)
    q = np.stack([s*r*np.cos(v*.93),.825+t,1.187+.112*np.sin(v*1.1)],2)
    surface(q,"lining",pleat,group,1.12,False,s>0)


def limbs(s,side):
    def draw(points,r,mat,bone,guide=X,n=12,m=12,**kw):
        return ridge(np.array(points)*[s,1,1],r,mat,bone+side,coat,guide,n,m,**kw)
    height = .055 if s>0 else .005
    draw([(.206,.363,1.102),(.19,.332,1.197),(.155,.223,1.312),(.106,.094,1.373),(.061,-.053,1.379+height)],
         [(.045,.039),(.102,.069),(.113,.081),(.074,.053),(.004,.006)],"mantle","scap",X,19,18,keel=.28,grain=.065)
    draw([(.263,.335,1.113),(.28,.255,1.22),(.211,.125,1.302),(.132,.044,1.37+height)],
         [.01,.032,.039,.001],"brow","scap",X,15,12,keel=.28)
    draw([(.2,.36,1.108),(.271,.27,1.031),(.32,.186,.913),(.383,.077,.743)],
         [.047,.069,.049,.037],"muscle","uparm",Y,17,14)
    draw([(.221,.395,1.109),(.29,.303,1.047),(.35,.18,.91),(.382,.091,.777)],
         [(.009,.01),(.032,.051),(.021,.044),(.004,.008)],"shell","uparm",X,14,12,keel=.27)
    draw([(.373,.104,.724),(.387,.061,.754),(.402,-.012,.821),(.395,-.053,.891)],
         [.035,.055,.032,.002],"shell","forearm",X,13,12)
    draw([(.38,.081,.744),(.372,.156,.657),(.353,.289,.473),(.335,.42,.284)],
         [.047,.053,.033,.034],"cord","forearm",X,16,14)
    draw([(.348,.413,.295),(.372,.29,.461),(.416,.149,.647),(.431,.025,.749),(.442,-.039,.806)],
         [(.017,.024),(.044,.037),(.052,.077),(.027,.042),(.002,.003)],"plate","forearm",X,20,16,keel=.43)
    draw([(.33,.392,.332),(.337,.43,.273),(.34,.492,.217),(.339,.562,.171)],
         [(.029,.028),(.05,.049),(.068,.036),(.067,.043)],"shell","hand",X,14,14)
    # Load-bearing dorsal sleeves and polished nail sheaths. The old tips remain exposed.
    for j,(x,y,z,x1,y1,z1,x2,y2,z2) in enumerate([
        (.285,.545,.165,.222,.735,.235,.2,.865,.125),
        (.34,.57,.165,.345,.795,.255,.352,.94,.13),
        (.392,.545,.16,.488,.715,.23,.548,.825,.12),
        (.29,.43,.235,.185,.465,.185,.135,.52,.095)]):
        finger = "f"+"abcd"[j]
        draw([(x,y,z),(x*.75+x1*.25,y*.75+y1*.25,z*.75+z1*.25+.018),(x1,y1,z1+.007)],
             [.029,.024,.019],"shell",finger+"1",Z,10,10,keel=.18)
        draw([(x1,y1,z1),(x1*.62+x2*.38,y1*.62+y2*.38,z1*.62+z2*.38+.02),(x2,y2,z2+.004)],
             [.026,.023,.012],"brow",finger+"2",Z,10,10)
        draw([(x1,y1,z1+.009),(x1,y1+.023,z1+.024),(x2,y2,z2+.012)],
             [.012,.013,.002],"rim",finger+"2",X,9,8)
    draw([(.11,-.53,1.012),(.186,-.382,.907),(.253,-.267,.763),(.27,-.20,.653)],
         [.072,.095,.061,.034],"muscle","thigh",X,14,14)
    draw([(.249,-.235,.687),(.23,-.366,.833),(.193,-.505,.977),(.145,-.58,1.067),(.141,-.641,1.099)],
         [(.018,.025),(.074,.07),(.077,.086),(.04,.054),(.002,.004)],"mantle","thigh",X,17,14,keel=.47)
    draw([(.267,-.191,.664),(.277,-.298,.583),(.25,-.52,.456),(.233,-.689,.378)],
         [.039,.054,.032,.026],"shell","shin",X,15,12)
    draw([(.233,-.685,.375),(.235,-.638,.293),(.245,-.567,.151),(.252,-.532,.07)],
         [.03,.038,.022,.028],"plate","foot",X,15,12)


def sculpt():
    for s,side in sides:
        limbs(s,side)
        for tuned in [False,True]:
            for upper in [True,False]:
                leaves(s,side,upper,tuned)
        ridge([(s*.043,.39,1.167),(s*.059,.552,1.134),(s*.062,.722,1.18),(s*.047,.841,1.21)],
              [.031,.032,.028,.019],"cord",chain("neck1","neck2",1,.50,.658),coat,X,14,10)
