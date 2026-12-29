"""Spitter. Run with tools/run.sh blender, preserving the approved rig in CREATURE_CACHE."""
import os
import sys
from pathlib import Path
sys.path[:0] = [str(Path(__file__).resolve().parent),str(Path(__file__).resolve().parents[1])]
import numpy as np
from lib.rig import V, unit
import spitter_rig as K
import spitter_model as M
import surface as mesh
from surface import tube, bulb, surface, BODY, SAC, LEAF, SHOE, CHALK
from transfer import read

S = Path(os.environ["CREATURE_CACHE"])
rig = K.make()
Z, Y, X = np.eye(3)[::-1]


def trunk():
    # The thorax narrows sharply behind the throat. Carry the old drowned arm.
    tube([(0,-.615,.58),(0,-.477,.61),(.012,-.21,.594),(.01,-.07,.588),
          (0,.169,.66),(0,.32,.713),(0,.49,.714),(0,.598,.70)],
         [(.005,.01),(.173,.179),(.235,.253),(.24,.255),(.26,.242),(.209,.195),(.145,.147),(.083,.084)],
         "belly",K.body_weights,23,28,grain=.048)
    tube([(-.18,.014,.53),(-.254,.055,.437),(-.24,.109,.347),(-.24,.141,.29)],
         [.052,.035,.023,.02],"hide",K.body_weights,9,10)
    for j in range(4):
        y = .116+.014*j
        tube([(-.24,y,.31),(-.246,y,.267),(-.228,y+.014,.244+.004*j)],
             [.012,.008,.003],"hide",K.body_weights,5,6)
    # Socket remains in the corpse. The inside has a thick, reflexed lip.
    a = np.linspace(0,2*np.pi,49)[None,:]
    r,z = np.array([[.12,.665],[.54,.694],[.83,.78],[1.,.878],[1.025,.932],
                    [1,.962],[.955,.979],[.915,.966],[.877,.924],[.72,.864],[.49,.817],[.01,.779]]).T
    R = r[:,None]*(1+.022*np.cos(5*a))
    surface(np.stack([.01+.311*R*np.cos(a),-.106+.37*R*np.sin(a),
                      z[:,None]+R*(.045*np.sin(a)+.016*np.cos(6*a+.8))],2),"cup",K.rib_weights)
    # Asymmetrical egg, a single uninterrupted chart. The top is under tension.
    a = np.linspace(-np.pi,np.pi,65)[None,:]
    t = np.linspace(-1.565,1.565,37)[:,None]
    w = np.cos(t)*(1+.026*np.sin(3*a+t)*np.cos(t)+.024*np.cos(5*a-2*t)*np.cos(t))
    surface(np.stack([.008+.291*w*np.cos(a)-.013*np.sin(t),-.109+.339*w*np.sin(a),
                      1.103+.297*np.sin(t)+w*(.012*np.sin(2*a)+.006*np.cos(4*a+t))],2),
            "amber",K.sac_weights,SAC)
    for s,side in K.SIDES:
        # The last support is broken on the quiet side. No bar crosses the sight line.
        for j,(y,h,r) in enumerate([(.139,1.17,.198),(.005,1.322,.303),(-.114,1.349,.324),(-.29,1.226,.273)]):
            if j==2 and s<0:
                h = 1.19
            p = [(s*.15,y,.665),(s*(r-.032),y+.014,.868),(s*r,y,.999),
                 (s*(r+.009),y-.04,1.053+.32*(h-1.08)),(s*r*.88,y-.074,1.058+.79*(h-1.08)),
                 (s*r*(.5 if h>1.3 else .73),y-.061,h)]
            tube(p,[(.02,.024),(.067,.044),(.044,.031),(.034,.025),(.022,.014),(.002,.002)],
                 "rib",K.rib_weights,16,10,Y,grain=.055)
            tube([(s*.112,y+.105,.407),(s*.216,y+.056,.535),(s*(r-.082),y+.04,.719),
                  (s*(r-.018),y+.03,.912), (s*r,y,1.045)],
                 [.008,.024,.036,.031,.002],"cord",K.body_weights,14,9,Y)
        # Cords lie on the wall and go with it when the sac bursts.
        for j,(angle,end) in enumerate([(23,.41),(57,.67),(135,.31),(253,.37),(308,.89)]):
            pts = []
            for t in np.linspace(-.585,end,9):
                theta = np.deg2rad(angle+13*t+4*np.sin(t*4))
                x = np.sqrt(1-t*t)
                pts.append((.008+s*.292*x*np.cos(theta),-.109+.34*x*np.sin(theta),1.103+.297*t))
            if (j%2==0)==(s>0):
                tube(pts,[.026,.017,.009,.003],"cord",K.sac_weights,16,9,Y,group=SAC)
        for j in range(3):
            y = -.231+.104*j
            tube([(s*.209,y,.733),(s*.263,y-.009,.826),(s*.295,y-.016,.89)],
                 [(.012,.006),(.029,.017),(.011,.006)],"salt",K.rib_weights,8,8,Y,group=CHALK)
    for j in range(2):
        y=.5-j*.115
        tube([(0,y+.102,.764),(0,y,.858),(0,y-.1,.945),(0,y-.125,.98+.039*j)],
             [(.028,.031),(.05,.043),(.03,.016),(.002,.002)],"plate",K.body_weights,9,14,X,keel=.14)


def funnel(points,radii,material,weight,rows,sides,density):
    # A fixed axis lets the lip turn back into a hollow bore without twisting the chart.
    c = mesh.spline(points,rows)
    r = mesh.spline(np.array(radii).reshape(len(radii),-1),rows)
    a = np.linspace(0,2*np.pi,sides+1)[None,:]
    q = np.stack([r[:,0,None]*np.cos(a),r[:,0,None]*0*a,-r[:,-1,None]*np.sin(a)],2)
    surface(c[:,None]+q,material,weight,density=density)


def face():
    # The brow, cheek and siphon all aim down the same line.
    funnel([(0,.416,.72),(0,.57,.715),(0,.689,.702),(0,.754,.675),(0,.788,.656),
          (0,.775,.656),(0,.736,.656),(0,.67,.656)],
         [(.116,.11),(.145,.113),(.121,.087),(.092,.073),(.078,.069),(.062,.049),(.045,.041),(.022,.02)],
         "mouth",K.head_weights,21,24,density=1.45)
    bulb((0,.545,.535),(.135,.156,.131),"throat",K.head_weights,13,22,density=1.2)
    for j in [-1,0,1]:
        tube([(j*.071,.681,.604),(j*.099,.653,.506),(j*.075,.548,.43),(j*.059,.429,.504)],
             [.009,.017,.011,.002],"cord",K.head_weights,11,8,Y)
    tube([(0,.438,.774),(0,.548,.787),(0,.665,.766),(0,.726,.772),(0,.779,.756)],
         [(.07,.03),(.137,.068),(.129,.057),(.102,.036),(.023,.009)],
         "brow",K.head_weights,12,20,X,keel=.09,density=1.6)
    for s,side in K.SIDES:
        tube([(s*.056,.751,.753),(s*.101,.67,.767),(s*.134,.577,.784),(s*.17,.47,.837),(s*.19,.416,.901)],
             [(.009,.011),(.035,.025),(.036,.025),(.027,.015),(.001,.001)],
             "plate",K.head_weights,15,12,Z,keel=.28,density=1.5)
        tube([(s*.083,.707,.706),(s*.128,.615,.722),(s*.191,.506,.76)],
             [.018,.033,.001],"plate",K.head_weights,8,10,Z,flat=.63)
        for x,y,z,r in [(.049,.772,.744,.016),(.085,.743,.749,.011),(.027,.782,.727,.007),(.073,.76,.72,.007)]:
            bulb((s*x,y-.006,z),(r*1.4,r*1.05,r*1.4),"socket","head",6,10,density=1.45)
            bulb((s*x,y+.004,z+.002),(r,r*.87,r),"eye","head",7,10,density=2.)
        # Opposing serrated mandibles with a raised cutting edge and a gum channel.
        jaw = "jaw_"+side
        tube([(s*.08,.625,.665),(s*.109,.69,.661),(s*.143,.791,.666),(s*.136,.883,.649),
              (s*.099,.957,.621),(s*.018,1.004,.61)],
             [(.024,.016),(.06,.042),(.052,.032),(.039,.022),(.02,.012),(.001,.001)],
             "jaw",jaw,19,15,Z,keel=.15,density=1.7)
        tube([(s*.082,.64,.674),(s*.138,.711,.69),(s*.162,.79,.693),(s*.146,.874,.664),(s*.133,.895,.654)],
             [.014,.034,.029,.015,.001],"shell",jaw,11,12,Y,flat=.53,keel=.23,density=1.5)
        tube([(s*.10,.676,.649),(s*.118,.799,.675),(s*.117,.865,.65),(s*.078,.953,.619)],
             [.016,.023,.024,.003],"gum",jaw,10,9,Z,flat=.48,density=1.45)
        for j in range(6):
            y=.729+j*.037
            x=.117-.024*((y-.81)/.127)**2
            z=.68-.27*(y-.74)
            l=[.034,.058,.041,.036,.047,.032][j]
            tube([(s*x,y,z),(s*(x-.014),y,z+.007),(s*(x-l),y-.004,z-.006)],
                 [.013,.011,.00055],"tooth",jaw,6,7,Y,density=1.45)
        tube([(s*.068,.53,.594),(s*.121,.595,.619),(s*.139,.674,.65)],
             [.023,.033,.013],"gum",K.head_weights,8,10)
    funnel([(0,.635,.655),(0,.719,.655),(0,.777,.653),(0,.805,.652),(0,.827,.652),
          (0,.829,.652),(0,.82,.652),(0,.786,.652)],
         [.037,.033,.024,.028,.034,.026,.018,.006],"nozzle","nozzle",18,18,density=1.65)
    for j in range(9):
        a=2*np.pi*j/9
        d=V(np.cos(a),0,np.sin(a))
        tube([V(0,.761,.655)+d*.072,V(0,.788,.655)+d*.062,V(0,.798,.655)+d*.044],
             [.013,.009,.0006],"tooth","head",5,6,Y,density=1.4)


def legs(s,side):
    # Muscle, sheath and exposed flexor travel over the same pivot.
    P = lambda *p: np.array(p)*[s,1,1]
    sh,el,wr,hip,knee,ank = [M.M(p,s) for p in (M.SHOULDER,M.ELBOW,M.WRIST,M.HIP,M.KNEE,M.ANKLE)]
    tube([(.08*s,.176,.775),sh,(.348*s,.222,.705),el,(.432*s,.174,.443)],
         [.118,.146,.117,.078,.038],"muscle",K.body_weights,16,15,Z,grain=.057)
    tube(P((.083,.258,.852),(.216,.351,.814),(.303,.297,.753),(.406,.228,.577),(.415,.185,.475)),
         [.029,.051,.042,.024,.009],"cord",K.body_weights,12,9,Z)
    tube(P((.103,.066,.862),(.24,.16,.899),(.354,.205,.792),(.404,.16,.644)),
         [.029,.063,.049,.009],"cord",K.body_weights,10,8,Y)
    tube([(.068*s,-.287,.601),hip,(.255*s,-.338,.52),knee,(.305*s,-.258,.366)],
         [.11,.139,.119,.078,.038],"muscle",K.body_weights,13,12,Z,grain=.044)
    tube(P((.122,-.272,.65),(.196,-.394,.678),(.256,-.455,.705),(.29,-.505,.768)),
         [(.052,.039),(.134,.09),(.085,.062),(.005,.008)],"plate",K.body_weights,10,14,Y,keel=.22,grain=.055)
    tube(P((.188,-.431,.617),(.267,-.355,.567),(.32,-.263,.463),(.314,-.215,.397)),
         [.077,.081,.06,.021],"shell",K.body_weights,10,12,Y,flat=.78,keel=.21)
    for fore,origin,end,bone,r in [(True,el,wr,"forearm_"+side,.102),(False,knee,ank,"shin_"+side,.058)]:
        length = np.linalg.norm(end-origin)
        mat = rig.rest_piece(bone)
        def local(x,y,z):
            return mat[:3,:3]@V(x,y,z*length)+origin
        tube([local(0,0,-.12),local(.013,0,.11),local(.024,0,.42),local(0,0,.8),local(0,0,1.075)],
             np.array([.36,.87,1.04,.66,.43])*r,"muscle",bone,12,13,mat[:3,0],flat=.88,grain=.04)
        tube([local(-r*.43,0,0),local(-r*.64,-.009,.25),local(-r*.7,0,.56),local(-r*.4,0,1)],
             r*np.array([.19,.34,.22,.085]),"cord",bone,10,8,mat[:3,0])
        tube([local(0,0,-.075),local(r*.58,0,.08),local(r*.86,0,.34),local(r*.66,0,.66),local(r*.38,0,1)],
             r*np.array([[.29,.43],[.55,.77],[.52,.82],[.26,.56],[.035,.15]]),
             "shell",bone,13,14,mat[:3,0],keel=.26)
        if fore:
            tube([local(.073,0,.04),local(.127,0,.247),local(.142,.01,.45),local(.091,.012,.79)],
                 [(.036,.059),(.043,.092),(.037,.072),(.004,.011)],"plate",bone,11,14,mat[:3,0],group=LEAF)
            # A rib of dry cuticle on the front of each weight-bearing limb.
            tube([origin+[0,.04,0],origin+[s*.04,.094,-.079],origin+[s*.034,.145,-.165],end+[s*.024,.019,.033]],
                 [(.014,.021),(.013,.042),(.018,.047),(.004,.007)],"flute",bone,14,12,Y,keel=.28,group=LEAF)
        foot = ("fist_" if fore else "foot_")+side
        pivot = rig.rest_piece(foot)
        k = 1. if fore else .62
        length = M.LH if fore else M.LT
        def digit(x,y,z):
            return pivot[:3,:3]@V(x*k,y*k,z)+end
        tube([digit(0,0,-.041),digit(.014,0,.025),digit(.012,0,length*.74),digit(0,0,length+.028)],
             k*np.array([[.016,.03],[.064,.074],[.069,.086],[.028,.054]]),
             "shell",foot,10,13,pivot[:3,0],keel=.13)
        for j in [-1,0,1]:
            base = length-.025
            far = .255 if j==0 else .212
            toe = [digit(.014,.047*j,base-.05),digit(.021,.057*j,base),
                   digit(.098,.083*j,base+.067*k),digit(.142,.104*j,base+.147*k),
                   digit(.167,.131*j,base+far*k)]
            tube(toe,k*np.array([.014,.033,.025,.013,.001]),"talon",foot,12,10,pivot[:3,0],flat=.76,keel=.21)
    # A high loaded shoulder with two overlapping lips and one lower, worn wing.
    for j in range(2 if s>0 else 1):
        h = .185 if s>0 else .038
        pts = P((.117,.33,.824),(.252,.285,.88),(.339,.245,.935),(.424,.214,.959+h*.57),(.431,.192,.935+h))
        pts += j*V(.038*s,.004,-.107)
        tube(pts, np.array([[.032,.047],[.103,.137],[.092,.13],[.043,.078],[.003,.008]])*(1-.24*j),
             "mantle",K.body_weights,16,18,Z,group=LEAF,keel=.46,grain=.087,density=1.23)
        # Splintered outer margin sweeps forward over the load face.
        lip = pts + P((.01,.008,.019),(.006,.105,.035),(.006,.088,.053),(.01,.025,.012),(.016,.01,.006))
        tube(lip,[(.006,.01),(.019,.037),(.026,.033),(.016,.026),(.001,.001)],
             "rim",K.body_weights,17,12,Z,group=LEAF,keel=.24,grain=.09,density=1.48)
    tube(P((.245,.35,.799),(.325,.324,.76),(.381,.257,.698),(.448,.183,.551)),
         [(.025,.021),(.086,.059),(.093,.06),(.011,.003)],"shell",K.body_weights,12,14,Y,keel=.17,group=LEAF)
    tube(P((.285,.365,.794),(.339,.361,.761),(.385,.324,.707),(.401,.283,.661)),
         [.004,.013,.017,.001],"salt",K.body_weights,12,9,Y,group=CHALK)


def brace(s,side,lower):
    # Swing a 170 mm timber round a vertical axis, and grow the lip out of its impression.
    # A shallow return folds under the edge. The twin rolled ends turn down 35 mm.
    bone = "forearm_"+side if lower else K.body_weights
    base = V(.466*s,.293,.341) if lower else V(.315*s,.345,.862)
    d = unit(V(.59*s,1,0))
    across = unit(V(1,-.59*s,0))
    h = .095 if lower else .125 if s>0 else .104
    def at(u,v,r=.17):
        angle = u*(.62 if lower else .797)*(1-.24*v*v+.044*np.sin(5*v+2*s*u))
        shell = base+(.17-r*np.cos(angle))[...,None]*d+(r*np.sin(angle))[...,None]*across
        shell[...,2] += h*v-.019*u**4-.017*s*u+.01*np.cos(4*u+v)+.011*np.sin(7*u+s*v)
        shell[...,0] -= s*(.008 if lower else .018)*v
        shell[...,1] -= (.041 if lower else .018)*v
        return shell
    u,v = np.meshgrid(np.linspace(-1,1,21),np.linspace(-1,1,13))
    surface(at(u,v),"pad",bone,SHOE,1.43,False,True)
    # The backward face grows into the limb.
    surface(at(u,v,.174+.087*(1-u*u)*(1-v*v)),"shell",bone,SHOE,1.,False)
    for j in [-1,1]:
        t = np.linspace(-1,1,9)
        p = at(j*np.ones_like(t),t)
        p = np.vstack([p[0]-.011*d-.035*Z,p[0]+.01*d-.012*Z,p])
        tube(p,[.001,.019,.029,.024,.018,.029,.013],"hook",bone,16,10,d,group=SHOE,keel=.21)
        tube(at(t,j*np.ones_like(t)),[.018,.024,.014,.022,.017],"edge",bone,13,10,d,group=SHOE)
    # Join the rolled lip into the shoulder with an overlapping growth plate.
    if not lower:
        tube([(s*.157,.163,.846),(s*.221,.216,.916),(s*.29,.246,.948),(s*.37,.218,.936),(s*.435,.216,.848)],
             [(.042,.017),(.082,.047),(.062,.045),(.057,.053),(.002,.005)],
             "shell",bone,15,14,Y,group=SHOE,keel=.21,grain=.071)
    for i,(x,y,l) in enumerate([(-.63,-.34,.71),(-.52,-.57,.49),(.32,-.13,.63),(.41,-.14,.39)]):
        u = x+.013*np.sin(np.arange(6)+i)
        tube(at(u,np.linspace(y,y+l,6),.168),[.0004,.004,.002,.00045],"wood",bone,7,6,d,flat=.72,group=SHOE)


def main():
    import pickle
    trunk()
    face()
    for s,side in K.SIDES:
        legs(s,side)
        brace(s,side,True)
        brace(s,side,False)
    # Compress the soft folds where the prop bears. Keep the relaxed outer
    # sleeve on the ordinary animal, and seat both costume meshes on this core.
    for p in mesh.patches:
        if p["group"]!=BODY or p["finish"] not in ("muscle","cord","shell"):
            continue
        q = p["points"]
        x,y,z = q.transpose(2,0,1)
        from lib.noise import smooth
        reach = smooth(.19,.286,abs(x))*smooth(.06,.17,y)
        load = smooth(.5,.424,z)*smooth(.145,.211,z)
        shoulder = smooth(.58,.707,z)*smooth(1.06,.944,z)
        depth = np.maximum(0,y-.248+.44*(z-.341))*load + np.maximum(0,y-.303)*shoulder
        q[:,:,1] -= depth*reach*.88
        dv,du = np.gradient(q,axis=(0,1))
        du[:,0] = du[:,-1] = q[:,1]-q[:,-2]
        p["normals"] = mesh.normal(np.cross(du,dv))
    doc,_ = read(S/"spitter.glb")
    names = [doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]]
    for p in mesh.patches:
        xyz = p["points"].reshape(-1,3)
        fn = p.pop("bone")
        w = np.zeros((len(xyz),len(names)))
        for bone,val in (fn(xyz) if callable(fn) else {fn:1.}).items():
            w[:,names.index(bone)] = val
        ids = np.argsort(-w)[:,:4]
        values = np.take_along_axis(w,ids,axis=1)
        p.update(joints=ids,weights=values/values.sum(axis=1,keepdims=True))
    for group in dict.fromkeys(p["group"] for p in mesh.patches):
        print(group,sum(len(p["faces"]) for p in mesh.patches if p["group"]==group),flush=True)
    mesh.occlusion(32)
    with (S/"skin.pkl").open("wb") as f:
        pickle.dump(mesh.patches,f)


if __name__=="__main__":
    main()
