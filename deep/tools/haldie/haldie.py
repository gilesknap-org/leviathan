"""From deep/ run tools/run.sh blender tools/haldie/haldie.py, then tools/run.sh import."""
import sys
from pathlib import Path
from math import cos, sin, tau, pi, sqrt
sys.path.insert(0, str(Path(__file__).parent))
from press import Press, paint, circle, rotate, polar, export, V, X, Y, Z

butter = paint('ffca39', .32, 0, .38)
cream = paint('fff2c4', .34, 0, .20)
orange = paint('fa6917', .33, 0, .4)
red = paint('da2621', .405, 0, .27)
wine = paint('771b19', .44, 0, .18)
rose = paint('ff6745', .32, 0, .24)
ink = paint('201928', .45)
void = paint('180f18', .81)
brass = paint('d49747', .32, .74)
gold = paint('ffd68b', .25, .78)
steel = paint('88949c', .38, .82)
silver = paint('dae3e6', .22, .85)
iron = paint('464751', .44, .72)
grease = paint('312422', .28, .27)
rubber = paint('2d2933', .67)
linen = paint('fff8e7', .71)
seam = paint('c5aa8e', .68)
china = paint('fff9dc', .24)
glass = paint('101523', .12, .12)
iris = paint('216572', .23, .25)
hot = paint('ff6a14', .25, 2)


def rivet(p, at, direction, r=.03, mat=brass, n=10):
    p.lathe(mat, [(-.012, r), (0, r), (r*.45, r*.78), (r*.6, r*.34), (r*.6, 0)], at, n, direction)


def tooth(p, center, size, radius, turn, root):
    first = len(p.points)
    p.plate(china, center, size, radius, .016, turn, 2)
    for i in range(first, len(p.points)):
        x, z, y = p.points[i]
        local = turn.transposed() @ (V((x, y, -z)) - center)
        # A thin tea stain where the enamel meets the red rubber.
        t = max(0, root * local.y * 2 / size[1]) ** 3
        p.data[i] = ((.805 - .24*t, .732 - .30*t, .565 - .28*t), .45 + .16*t, 0, 0)


def barrel():
    p = Press('h_body')
    # Rolled drum. The mouth and the service hatch are openings through the sheet.
    def shell(a, b, lo, hi, n, m):
        def point(v, t):
            y = lo(t) * (1-v) + hi(t) * v
            return polar(t, y, .953 + .022 * sin((y - .2)*2.2))
        p.grid(butter, [i/m for i in range(m+1)], [a+(b-a)*i/n for i in range(n+1)],
               point, False, wear=lambda v,t: .38 if v in (0,1) else .012)
    edge, rear = .685, pi - .43
    bottom, top = lambda t: .14, lambda t: 1.74
    smile = lambda t: .912 + .125*(t/edge)**2
    shell(-edge, edge, smile, top, 26, 10)
    shell(-edge, edge, bottom, lambda t: .36, 26, 2)
    for a, b in ((edge,rear),(-rear,-edge)):
        shell(a,b,bottom,top,32,21)
    shell(rear,tau-rear,bottom,lambda t:.46,16,4)
    shell(rear,tau-rear,lambda t:1.34,top,16,5)
    p.lathe(iron, [(-.1,0),(-.075,.62),(.07,.88),(.125,.94),(.19,.94)], n=64)
    p.lathe(ink, [(.10,.94),(.32,.928),(.44,.829),(1.4,.829),(1.67,.92),(1.86,.92),(1.86,0)], n=64)
    for y in (.125,1.73):
        p.lathe(grease, [(y-.103,.94),(y-.09,.978),(y+.09,.978),(y+.103,.94)], n=72)
        p.lathe(brass, [(y+h,r) for h,r in [(-.09,.95),(-.082,.993),(-.063,1.013),
                    (-.046,1.017),(-.037,1.004),(.04,1.004),(.052,1.016),(.068,1.012),(.086,.99),(.09,.945)]], n=80)
        for a in circle(14):
            rivet(p, polar(a,y,1.002), polar(a,0,1), .032, steel)
    for s in (-1,1):
        a = s * 1.93
        p.pipe(grease, [polar(a,y,.957+.022*sin((y-.2)*2.2)) for y in [.21,.48,.75,1,1.25,1.5,1.64]], .009, 6)
        for y in (.30,.42,.83,1.22,1.55):
            rivet(p, polar(a+s*.046,y,.955+.022*sin((y-.2)*2.2)),polar(a+s*.046,0,1),.021,steel,8)
        p.lathe(iron, [(0,.295),(.06,.29),(.115,.245),(.14,.19)], (s*.895,1.35,0), 32, X*s)
        p.lathe(brass, [(.045,.285),(.05,.297),(.078,.297),(.09,.26)], (s*.895,1.35,0), 32, X*s)
        # A seaside sunrise stamped above the cooling slots. All marks follow the drum.
        def stripe(mat, lo, hi, y, h, curve=lambda t:0, radius=.981):
            p.grid(mat,[-h*.5,h*.5],[lo+(hi-lo)*i/24 for i in range(25)],
                   lambda dy,t:polar(s*1.42+t,y+dy+curve(t),radius),False)
        for y in (.254,1.595):
            stripe(wine,-.461,.458,y,.012,radius=.966 if y<1 else .967)
            stripe(cream,-.461,.458,y+.021,.009,radius=.968 if y<1 else .969)
        for i in range(3):
            y = .393+i*.092
            w = .246-i*.022
            path = [s*1.42+w*t/10 for t in range(-10,11)]
            p.grid(ink,[(y-.033,.974),(y+.034,.974)],path,lambda q,t:polar(t,*q),False)
            p.grid(butter,[(-.01,.988),(.004,1.003),(.025,1.002),(.045,.973),(.052,.966)],path,
                   lambda q,t:polar(t,y+q[0],q[1]-.025*((t-s*1.42)/w)**8),False,
                   wear=lambda q,t:.58 if q[0]==.004 else .04)
        for i in range(2):
            stripe(iris,-.228,.228,.717+.044*i,.022,lambda t:.011*cos(t*48))
        p.grid(orange,[.001,.127],[i*pi/28 for i in range(29)],
               lambda r,t:polar(s*1.42+r*cos(t),.789+r*sin(t),.981),False,True)
        for i in range(9):
            a = pi*(i+.5)/9
            p.grid(orange,[.15,.192+(i%2)*.015],[-.06,.06],
                   lambda r,b:polar(s*1.42+r*cos(a+b),.778+r*sin(a+b),.98),False,True)
        # Rosy cheek discs with inset porcelain freckles.
        a = s*.817
        rot = rotate(-a)
        p.ball(wine,polar(a,1,.969),(.162,.144,.054),24,10,rot)
        p.ball(rose,polar(a,1.01,.985),(.154,.131,.054),24,10,rot)
        for x,y in [(-.06,.026),(.012,.057),(.065,.01)]:
            p.ball(cream,polar(a,1.01,.985)+rot@V((x*s,y,-.048)),(.015,.015,.008),8,4,rot)
        # The jaw rides on a pair of sliding brass pins.
        for r,mat in [(.047,iron),(.029,silver)]:
            p.lathe(mat, [(.31,r),(.8 if mat==silver else .59,r)], polar(s*.702,0,.97), 12)
        rivet(p,polar(s*.706,.77,.961),polar(s*.706,0,1),.065,brass,16)
    arc = [-edge+2*edge*i/32 for i in range(33)]
    p.grid(void, [(.34,.93),(.36,.945),(1,.945),(1,.977)], arc,
           lambda row,t: polar(t, row[0] if row[0]<1 else smile(t),row[1]),False)
    p.pipe(wine,[polar(t,smile(t),.98) for t in arc],.031)
    for i in range(8):
        a = (i-3.5)*.142
        tooth(p,polar(a,smile(a)-.069,.975),(.134,.153,.112),.033,rotate(-a)@rotate(a*.53,Z),1)
    engine_frame(p)
    return p


def jaw():
    p = Press('h_jaw')
    arc = [-.713+1.426*i/36 for i in range(37)]
    rows = [(-.154,.892),(-.147,.96),(-.114,.995),(-.075,1.004),(.025,1.004),
            (.06,.992),(.072,.975),(.072,.907),(-.154,.892)]
    p.grid(butter,rows,arc,lambda row,a:polar(a,row[0]+.124*(a/.713)**2,row[1]),False,
           wear=lambda row,a: .85 if row[0] in (.06,-.114) else .02)
    p.pipe(wine,[polar(a,.074+.124*(a/.713)**2,.991) for a in arc],.022)
    for i in range(7):
        a = (i-3)*.14
        tooth(p,polar(a,.103+.124*(a/.713)**2,.973),(.133,.097,.09),.028,rotate(-a)@rotate(a*.49,Z),-1)
    for s in (-1,1):
        p.ball(brass,polar(s*.70,.093,.976),(.061,.131,.057),14,8)
    return p


def optics():
    eye, pupil, lid = [Press('h_'+key,2) for key in ('eye','pupil','lid')]
    for mat, profile in [(iron,[(-.115,.3),(-.04,.358),(.038,.352),(.08,.308)]),
                         (brass,[(-.01,.35),(.02,.363),(.05,.36),(.078,.34),(.079,.315),(.05,.298)]),
                         (ink,[(.034,.295),(.086,.315),(.099,.307),(.086,.281)])]:
        eye.lathe(mat,profile,n=48,axis=-Z,scale=(.97,1,1.09))
    eye.ball(china,(0,0,-.03),(.294,.332,.134),40,20)
    pupil.ball(ink,(0,0,-.005),(.138,.165,.048),32,12)
    pupil.ball(iris,(0,0,-.026),(.126,.153,.043),32,12)
    pupil.ball(glass,(0,-.006,-.047),(.102,.132,.039),32,14)
    for x,y,r in [(-.045,.059,.039),(.052,-.069,.016)]:
        pupil.ball(china,(x,y,-.079),(r,r,.012),14,8)
    # A continuous curved visor. Flat pressed caps would fold across the corners.
    def arch(t,v):
        h,depth = v
        x = .35*sin(t)
        y = -.019-.069*(x/.35)**2 + h*(.298*cos(t)+.012)
        z = -.107 + .139*(x/.35)**2 + depth + .035*h*h
        return V((x,y,z))
    arc = [pi*(i/40-.5) for i in range(41)]
    section = [(0,.098),(0,.022),(.045,.005),(.119,0),(.32,-.012),(.64,-.014),
               (.89,0),(.98,.016),(1,.035),(1,.097),(.85,.13),(.16,.13),(0,.098)]
    lid.grid(orange,section,arc,lambda v,t:arch(t,v),False,
             wear=lambda v,t:.77 if v[0] in (.045,.98) else .035)
    lid.pipe(wine,[arch(t,(.035,.001)) for t in arc],.021)
    for s in (-1,1):
        rivet(lid,arch(s*1.05,(.52,-.015)), -Z,.022,gold)
    return eye,pupil,lid


def engine_frame(p):
    p.plate(iron,(0,.9,.842),(.979,1.026,.185),.096,.02)
    p.plate(grease,(0,.9,.938),(.895,.948,.062),.064,.014)
    p.plate(void,(0,.9,.966),(.807,.861,.024),.072,.008)
    for s in (-1,1):
        for y in (.456,1.344):
            rivet(p,(s*.391,y,.962),Z,.022,steel)
        # Short stacks with sooted mouths, scarf rings, dark bores and a swaged lip.
        h = 2.31+.10*s
        p.pipe(brass,[(s*.50,1.41,.73),(s*.54,1.51,.838),(s*.584,1.629,.963),
                      (s*.60,1.75,1.029),(s*.60,1.86,1.05),(s*.60,h-.11,1.05)],.087,20)
        p.lathe(iron, [(-.14,.092),(-.11,.096),(-.082,.093),(-.05,.093),
                        (-.024,.11),(0,.11),(.014,.102),(.014,.081),(-.1,.078),(-.1,0)],
                (s*.60,h,1.05),24)
        p.lathe(gold, [(-.03,.104),(-.015,.114),(.005,.114),(.014,.102)],(s*.60,h,1.05),24)
        p.lathe(steel, [(1.806,.09),(1.814,.103),(1.854,.103),(1.866,.09)],(s*.60,0,1.05),24)
        # Pair of pressed reinforcement strips terminating at the door.
        p.pipe(brass,[(s*.452,.5,.906),(s*.48,.55,.9),(s*.48,1.26,.9),(s*.446,1.32,.906)],.031)
    for y in (.616,1.184):
        p.lathe(brass,[(-.115,0),(-.11,.04),(.11,.04),(.115,0)],(-.43,y,1.02),16)
        p.plate(brass,(-.466,y,.964),(.12,.147,.147),.035,.012)


def hatch():
    p = Press('h_hatch')
    p.plate(butter,(.43,0,0),(.86,.96,.079),.071,.023)
    p.plate(brass,(.436,0,.042),(.724,.809,.03),.095,.012)
    p.plate(butter,(.436,0,.056),(.697,.782,.033),.085,.012)
    for y in (-.284,.284):
        p.plate(steel,(.086,y,.036),(.179,.102,.037),.024,.01,corners=2)
        rivet(p,(.141,y,.053),Z,.021)
    p.plate(iron,(.788,0,.08),(.102,.234,.05),.041,.01)
    p.pipe(brass,[(.788,y,z) for y,z in [(-.086,.10),(-.086,.142),(-.069,.159),(.069,.159),(.086,.142),(.086,.10)]],.023,12)
    # The original red heart, pressed out of a single sheet.
    def heart(row, a):
        r,z = row
        return V((.421+sin(a)**3*r,.028+r*(13*cos(a)-5*cos(2*a)-2*cos(3*a)-cos(4*a))/16,z))
    p.grid(paint("bb271d",.53,0,.23),[(.212,.067),(.216,.081),(.208,.092),(.175,.102),(.001,.109)],
           circle(48),heart,flip=False,wear=lambda row,a: .8 if row[0]==.216 else .04)
    # Reinforcing cross on the inside face.
    for y in (-.31,.31):
        p.plate(iron,(.428,y,-.054),(.72,.062,.067),.025,.012,corners=2)
        for x in (.13,.73):
            rivet(p,(x,y,-.089),-Z,.02)
    return p


def engine():
    core, fan = Press('h_core'), Press('h_flywheel')
    core.lathe(brass,[(.092,0),(.094,.375),(.115,.397),(.148,.401),(.161,.39),(.161,.334),(.142,.316)],
               n=56,axis=Z)
    core.ball(hot,(0,0,.143),(.326,.34,.085),48,16)
    # Insulated bridge and winding clamps. Keep the live disk clear.
    core.plate(iron,(0,-.351,.189),(.612,.163,.043),.053,.012)
    core.plate(void,(0,-.351,.208),(.435,.126,.028),.043,.008)
    # Yellow flash stamped on the bakelite between the clips.
    core.grid(butter,[(.019,.052),(-.025,-.003),(.022,.002),(-.018,-.053)],
              [-.012,.012],lambda q,x:V((q[0]+x,q[1]-.35,.225)),False)
    for s in (-1,1):
        for j in range(2):
            core.plate(cream,(s*(.059+j*.036),-.35,.225),(.019,.006,.007),.002,.001,corners=1)
    for a in circle(20):
        if sin(a) > -.63:
            core.plate(iron,(.371*cos(a),.371*sin(a),.151),(.032,.056,.035),.01,.004,rotate(a,Z),1)
    for i in range(3):
        core.pipe(steel,[(-.12,.369+i*.022,.169),(-.067,.385+i*.022,.175),(.055,.385+i*.022,.175),(.12,.369+i*.022,.169)],.009,6)
    for a in circle(10):
        rivet(core,(.367*cos(a),.367*sin(a),.16),Z,.02,steel,8)
    for s in (-1,1):
        core.pipe(red if s<0 else orange,[(s*x,y,z) for x,y,z in [(.22,.248,.144),(.276,.341,.148),
                          (.348,.366,.142),(.395,.309,.135),(.39,.005,.13)]],.019)
        # Empty fuse clips. Wiped porcelain on the left, old oil on the right.
        core.plate(china if s<0 else paint('bb945d',.55),(s*.19,-.35,.231),(.139,.126,.066),.024,.009,corners=2)
        core.lathe(iron,[(0,.042),(.012,.045),(.02,.031),(.02,0)],(s*.19,-.35,.261),12,Z)
        for side in (-1,1):
            # Each spring curls inwards, then opens back out at its free end.
            core.grid(gold if s<0 else brass,[-.034,.034],
                      [(.026,.273),(.052,.29),(.052,.327),(.036,.35),(.063,.37),
                       (.074,.364),(.05,.35),(.064,.33),(.064,.284),(.028,.261),(.026,.273)],
                      lambda x,q:V((s*.19+x,-.35+side*q[0],q[1])),False,side>0)
        rivet(core,(s*.19,-.35,.282),Z,.017,steel)
    fan.lathe(iron,[(.208,.273),(.223,.307),(.241,.309),(.25,.294),(.25,.278),(.239,.269),(.208,.273)],n=48,axis=Z)
    for a in circle(5):
        fan.pipe(iron,[(r*cos(a+b),r*sin(a+b),.238) for r,b in [(.04,0),(.145,.13),(.22,.28),(.281,.5)]],
                 [.026,.017,.013,.019],8)
    fan.lathe(iron,[(.213,0),(.215,.084),(.25,.085),(.271,.068),(.271,0)],n=24,axis=Z)
    rivet(fan,(0,0,.27),Z,.047,brass,6)
    return core,fan


def bit():
    p = Press('h_drill')
    p.lathe(grease,[(-.119,0),(-.12,.879),(.06,.89),(.061,0)],n=72)
    p.lathe(brass,[(-.098,.873),(-.081,.934),(-.063,.962),(-.02,.967),(-.008,.947),
                   (.014,.948),(.045,.905),(.065,.834),(.065,0)],n=80)
    p.lathe(silver,[(-.052,.963),(-.048,.972),(-.03,.972),(-.027,.963)],n=80)
    def rad(u):
        return .86*(1-u)**.8+.02
    p.lathe(paint("876555",.4,.66),[(u*1.75,rad(u)*.806) for u in [i/24 for i in range(25)]],n=42)
    # Three swept cutting lands, double-ground with the leading face worn bright.
    for a in circle(3):
        def point(row,u):
            slope,k,w = row
            return polar(a+tau*2.4*u,1.75*u+slope*(.131-.113*u),rad(u)*k)
        path = [i/128 for i in range(129)]
        for mat,profile in [(orange,[(-1,.755,0),(-.65,.923,.07),(-.37,1.039,.65)]),
                            (silver,[(-.37,1.039,0),(-.127,1.111,0),(.014,1.116,0),(.23,1.065,0)]),
                            (orange,[(.23,1.065,.95),(.48,1.004,.18),(.94,.824,0),(1,.752,0)])]:
            p.grid(mat,profile,path,point,False,wear=lambda row,u:row[2])
        for u,flip in ((0,False),(1,True)):
            p.grid(silver,[-1,1],[.755,.93,1.111],lambda v,k:point((v*(1.18-k)*2.49,k,0),u),False,flip)
    p.lathe(steel,[(1.647,.093),(1.695,.102),(1.73,.085),(1.752,.062)],n=24)
    p.ball(red,(0,1.77,0),(.07,.07,.07))
    return p


def tie():
    p = Press('h_bow')
    for s in (-1,1):
        def fold(u,t):
            x = .075+.446*u
            height = .114+.15*u
            y = height*cos(t)+.02*u
            z = -.135 + (.074+.045*u)*sin(t) - .027*sin(pi*u)
            z += .032*cos(2*pi*cos(t))*(1-u)
            end = max(0,(u-.902)/.098)
            return V((s*x,y*(1-.18*end**2),z+.038*end**2))
        rows = [i/16 for i in range(17)]
        p.grid(red,rows,circle(36),fold,flip=s>0,wear=lambda u,t:.54 if u>.97 else .019)
        end = V((s*.55,.011,-.121))
        p.grid(wine,[0,.2,.86,.99],circle(36),
               lambda v,t:fold(1,t).lerp(end,v),flip=s>0)
        for u,v in [(.24,.50),(.34,-.52),(.53,.075),(.76,-.58),(.84,.56)]:
            at = fold(u,pi*1.5+v)
            p.ball(cream,at,(.042,.042,.016),16,8,rotate(-v*.45,X))
    p.plate(wine,(0,0,-.145),(.25,.26,.19),.08,.05)
    p.plate(red,(0,0,-.161),(.223,.246,.211),.091,.064)
    return p


def joint(leg=False):
    p = Press('h_leg' if leg else 'h_arm',2 if leg else 4)
    rings, r, step = (5,.191,.089) if leg else (6,.153,.071)
    p.ball(brass,(0,0,0),(r*1.07,r*1.07,r*1.07),20,10)
    # The arm pin seats inside the palm past the hollow cuff. At the elbow
    # its outer edge stays within the brass ball through the full bend.
    end = -.682 if leg else -.777
    p.lathe(steel,[(end,.105),(-.08,.105)],n=18)
    p.lathe(iron,[(-.59,r*.91),(-.564,r*.89),(-.551,r*.659),(-.118,r*.659),(-.11,r)],n=20)
    profile = []
    for i in range(rings):
        y = -.545+i*step
        for h,k in [(-.44,.68),(-.23,.954),(0,1),(.16,.97),(.395,.706)]:
            profile.append((y+h*step,k*r*(.94+.08*sin(i*.8))))
    p.lathe(rubber,profile,n=20)
    for y in (-.592,-.137):
        p.lathe(brass,[(y-.024,r*.83),(y-.016,r*1.04),(y+.016,r*1.04),(y+.022,r*.83)],n=20)
    return p


def glove():
    p = Press('h_glove',2)
    p.lathe(red,[(-.155,.17),(-.142,.226),(-.113,.251),(-.036,.259),(-.007,.248),(.011,.18),(.014,.136)],n=32)
    p.lathe(cream,[(-.085,.252),(-.079,.256),(-.061,.257),(-.057,.252)],n=32)
    p.ball(linen,(0,-.336,0),(.317,.304,.207),28,16)
    for i,(x,length) in enumerate([(-.178,.805),(0,.87),(.175,.818),(.267,.536)]):
        s = 1 if i==3 else 0
        def finger(q):
            u = -q.y
            return V((q.x+x*(.91+u*(1.42 if s else .57)),
                      -.242-u if s else -.411-u, q.z-.69*u*u-.012))
        amp = length-(.242 if s else .411)
        p.lathe(linen,[(-amp*u,r) for u,r in [(1,.001),(.974,.048),(.915,.081),(.779,.101),
                          (.656,.102),(.594,.099),(.51,.105),(.23,.116),(0,.111),(-.19,.061),(-.22,.001)]],
                n=16,deform=finger)
        p.pipe(seam,[finger(V((.10 if i>0 else -.10,-amp*u,.007))) for u in (.12,.36,.57,.76,.85)],.006,6)
    for x in (-.119,0,.119):
        p.pipe(seam,[(x*(1-y*.29),-.19-.24*y,.214*sqrt(1-(x/.32)**2-((.146-.24*y)/.31)**2)) for y in [i/7 for i in range(8)]],
               [.003,.013,.015,.016,.016,.015,.012,.003],8)
    # Raised welt and inset palm reinforcement. Three short hand stitches at the thumb.
    p.pipe(seam,[(.309*cos(a),-.336+.298*sin(a),-.047) for a in circle(44)],.012,8,True)
    def stitch(a):
        x,y = .227*cos(a),.212*sin(a)
        return (x,-.336+y,-.209*sqrt(1-(x/.317)**2-(y/.304)**2))
    p.pipe(seam,[stitch(a) for a in circle(48)],.0065,6,True)
    for i in range(3):
        a = .27+i*.16
        p.pipe(paint('967660',.74),[stitch(a-.05),stitch(a+.05)],.009,6)
    return p


def boot():
    p = Press('h_boot',2)
    p.lathe(red,[(-.027,.77),(.007,.974),(.058,1),(.138,.98),(.205,.89),(.265,.722),
                 (.306,.474),(.336,.147),(.337,0)], (0,0,-.156),36,scale=(.334,1,.51),
                 deform=lambda q: V((q.x*(1-.10*q.z),q.y+max(q.y,0)*q.z*.14,q.z)))
    p.lathe(wine,[(.177,.215),(.312,.226),(.342,.248),(.376,.241),(.389,.196),(.354,.144)],n=32)
    p.lathe(brass,[(.336,.245),(.342,.256),(.357,.256),(.363,.241)],n=32)
    p.lathe(cream,[(-.098,0),(-.098,.93),(-.074,1),(-.009,1),(.008,.982),(.011,.89)],
            (0,0,-.156),36,scale=(.349,1,.514))
    p.lathe(rubber,[(-.117,0),(-.116,.899),(-.102,.963),(-.083,.976),(-.077,.91)],(0,0,-.156),36,scale=(.349,1,.514))
    p.lathe(wine,[(-.042,.999),(-.035,1.006),(-.022,1.006),(-.018,.991)],
            (0,0,-.156),36,scale=(.349,1,.514))
    for i in range(5):
        z = i*.154-.45
        w = .274*sqrt(1-((z+.156)/.47)**2)
        p.pipe(iron,[(x*w,-.113,z+.039*cos(x*pi*2)) for x in [k/9 for k in range(-9,10)]],.025,6)
    return p


export([barrel(),jaw(),*optics(),bit(),tie(),joint(),joint(True),glove(),boot(),hatch(),*engine()])
