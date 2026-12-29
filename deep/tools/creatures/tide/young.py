"""Packing louse. The upper surface wears against a split packing gland."""
import numpy as np
import skitter
import skitter_model as M
from lib.sdf import Part,vec,rot
from lib.noise import smooth as sm
from lib.anatomy import eyes,hook,segment,talon,chitin_relief


def shell(p):
    # Tergites. Keep a narrow slit for the flexor between successive edges.
    for i,(y,z,w,angle) in enumerate([(-.407,.344,.088,-37),(-.324,.379,.134,-21),
                                       (-.237,.399,.151,-10),(-.145,.406,.155,-3),(-.056,.397,.151,1)]):
        c=vec(.006*np.sin(i*1.6),y,z-.109)
        R=rot(angle,0,(-1)**i*4)
        def flap(q):
            x,y,z=q.T
            tail=-.61+.24*x*x+.047*np.cos(8*x)+.012*np.sin(25*x)
            return np.maximum.reduce([.042-z,tail-y,y-.72])
        p.shell(c,(w,.148,.109),R,.008,flap,lip=.004,k=.002,mat="chitin",sharp=4)
        # Lamellae split at the median line, leaving paired worn crests.
        for s in (-1,1):
            pts=[c+R@vec(s*w*x,u,h) for x,u,h in
                 ((.12,.066,.089),(.26,.016,.107),(.37,-.041,.098),(.46,-.100,.075))]
            p.tube(pts,[.006,.018,.013,.004],flat=((0,0,1),.65),k=.007,n=18,mat="chitin")
        # Pale lip not quite the full width of the shell.
        v=np.linspace(-.75,.75,19)
        q=[c+R@vec(w*x,-.09+.038*x*x+.006*np.cos(8*x),.108*np.sqrt(max(0,1-x*x-(-.61+.24*x*x+.04*np.cos(8*x))**2))) for x in v]
        p.tube(q,[.002,.004,.006,.004,.002],k=.002,mat="bone")
    def hood(q):
        x,y,z=q.T
        return np.maximum.reduce([.04+.07*np.cos(y*11)-z,-.88+.32*abs(x)-y,y-.98+.36*x*x])
    p.shell((0,.135,.250),(.159,.229,.116),rot(-8),.012,hood,lip=.005,k=.005,sharp=4,mat="chitin")
    for s in (-1,1):
        # Two low steps, separated by a 35 mm saddle. The cut is polished on one side.
        v=np.array([s*.068,.120+s*.016,.367])
        p.box(v,(.052,.105,.034),rot(-8,6*s,-s*5),rnd=.022,k=.013,mat="chitin")
        p.box(v+[s*.001,-.082,.014],(.049,.026,.027),rot(-8,6*s,-s*5),rnd=.012,k=.004,mat="chitin")
        p.box(v+[s*.001,-.098,.022],(.048,.006,.020),rot(-8,6*s,-s*5),rnd=.005,k=.002,mat="bone")
        # Recessed red fold beneath the free side of the shield.
        p.tube([(s*.136,.225,.276),(s*.159,.149,.283),(s*.166,.070,.295),(s*.139,-.025,.309)],
               [.007,.013,.009,.007],k=.003,n=21,mat="flesh")
        for i in range(2):
            y=.125-.092*i
            b=vec(s*.121,y,.330)
            p.tube([b,b+[s*.034,-.031,.006],b+[s*.056,-.086,.018],b+[s*.049,-.124,.017]],
                   [.023,.024,.014,.002],flat=((0,0,1),.46),n=18,k=.009,mat="chitin")
        # Overhanging brow turns back on a pair of hard eyes.
        p.tube([(s*.04,.195,.351),(s*.068,.248,.334),(s*.081,.301,.316),(s*.053,.346,.313)],
               [.027,.025,.020,.014],flat=((0,0,1),.77),k=.016,n=16,mat="chitin")
    # A single frayed strand of packing wedged in the channel.
    for s in (-1,1):
        pts=[(.004*s*np.cos(t*141),t,.382-.13*t+.004*s*np.sin(t*141)) for t in np.linspace(.017,.197,27)]
        p.tube(pts,[.001,.004,.003,.001],k=.001,mat="bone")


def body():
    p=Part("body",.0021,["flesh","chitin","bone","amber","eye","gum"])
    p.xf=M.widen
    # Low, offset and pressurised, visible around the lower rim of the tail.
    p.ball((.005,-.226,.240),(.151,.204,.119),rot(9),k=.02,mat="amber")
    p.ball((.055,-.15,.210),(.105,.119,.09),k=.05,mat="amber")
    p.ball((-.062,-.28,.222),(.095,.11,.092),k=.043,mat="amber")
    p.ball((.020,-.383,.285),(.066,.075,.057),k=.05,mat="amber")
    p.ball((0,.10,.262),(.113,.193,.079),rot(-4),k=.047,mat="flesh")
    p.ball((0,-.03,.30),(.106,.132,.071),k=.05,mat="flesh")
    for s in (-1,1):
        for y,z in ((.205,.245),(.095,.245),(-.02,.25)):
            p.ball((s*.098,y,z),(.052,.044,.042),k=.024,mat="flesh")
            p.tube([(s*.018,y-.014,.191),(s*.069,y,.201),(s*.124,y,.243)],
                   [.014,.019,.012],k=.009,n=12,mat="chitin")
        for y0,y1,z1 in ((-.05,-.17,.20),(-.02,-.29,.275)):
            p.tube([(s*.09,y0,.27),(s*.15,(y0+y1)*.5-.02,.262),(s*.147,y1,z1),(s*.10,y1-.07,z1-.055)],
                   [.022,.015,.009,.002],n=21,k=.009,mat="flesh")
    p.tube([(0,.24,.195),(0,.10,.182),(0,-.06,.178),(.02,-.17,.155)],[.03,.034,.022,.006],k=.03,mat="flesh")
    # Seed the front around the jaw hinges. The palps sweep along the outer rims.
    p.ball((.012,.262,.192),(.042,.045,.034),k=.014,mat="amber")
    p.ball((0,.275,.262),(.076,.086,.063),k=.032,mat="flesh")
    p.ball((0,.345,.252),(.059,.055,.051),k=.022,mat="gum")
    p.cut("ball",(0,.40,.249),(.036,.075,.031),k=.008,mat="gum")
    shell(p)
    spots=[]
    for s in (-1,1):
        for x,y,z,r in ((.049,.354,.306,.015),(.075,.340,.302,.010),(.091,.323,.294,.008),
                        (.032,.369,.297,.007),(.062,.356,.280,.008)):
            spots.append(((s*x,y,z+s*.002),r,(s*.48,1,.26)))
        p.tube([(s*.027,.335,.214),(s*.044,.387,.184),(s*.037,.426,.182),(s*.020,.454,.195)],
               [.014,.011,.007,.002],n=18,k=.008,mat="flesh")
        p.tube([(s*.044,.350,.233),(s*.070,.383,.213),(s*.056,.413,.215)],
               [.010,.008,.002],n=16,k=.005,mat="chitin")
    eyes(p,spots)
    for a in np.linspace(0,2*np.pi,10,endpoint=False):
        radial=vec(np.cos(a),0,np.sin(a))
        b=vec(0,.386,.249)+.036*radial
        hook(p,b,b-.021*radial+[0,.017,0],radial*.004+[0,.009,0],.006,k=.002,root=None)
    return p


def cuticle(v,n,w):
    x,y,z=v.T
    d=chitin_relief(v,n,w,.56)
    # Keep the sac smooth. Press a diagonal braid into the high contact surfaces.
    top=w["chitin"]*sm(.348,.393,z)*sm(-.025,.055,y)
    braid=np.cos((y+.8*abs(x))*393+1.9*np.sin(140*x))
    return d*(1-.85*w["amber"]-.63*top)+top*.0011*braid


def span(name,L,r,bulge,end,bow):
    def make():
        p=segment(Part(name,.00165),L,r,bulge,end,bow=bow,crest=0,knee=1.18)
        # Folded arthrodial membrane, paired condyles, one lappet over the opening.
        for i in range(3):
            p.ball((-.002,0,.009+i*.008),(r*.91,r*.74,.006),k=.001,mat="flesh")
        for s in (-1,1):
            p.ball((.002,s*end*.74,L*.967),(end*.53,end*.34,end*.64),k=.004,mat="chitin")
            p.ball((.002,s*end*.996,L*.967),(end*.34,end*.117,end*.33),k=.001,mat="bone")
        p.tube([(bow+.81*bulge,0,.41*L),(.80*bulge+.52*bow,0,.68*L),
                (end*1.22,0,.951*L),(end*1.49,0,1.047*L)],
               [bulge*.41,bulge*.51,end*.67,.002],flat=((1,0,0),.44),k=.006,n=20,mat="chitin")
        return p
    return make


def pieces(rig):
    ps=skitter.pieces(rig)
    counts=[10900,1120,156,512,432,218,448,536,626]
    for p,n in zip(ps,counts,strict=True):
        p.tris=n
    ps[0].make,ps[0].detail=body,cuticle
    ps[0].density=lambda v:1+.8*sm(.23,.32,v[:,1])+.35*sm(.344,.391,v[:,2])
    ps[3].make=span("femur",.30,.028,.039,.024,.024)
    ps[4].make=span("tibia",.27,.026,.029,.019,.016)
    ps[5].make=lambda:talon(Part("tarsus",.0014),.25,.022,.020,serr=1,seed=3)
    ps[6].make=span("arm1",.17,.027,.037,.027,.014)
    ps[7].make=span("arm2",.20,.027,.036,.026,.018)
    ps[8].make=lambda:talon(Part("arm3",.00135),.27,.029,.064,serr=3,seed=9,sleeve=.66)
    return ps
