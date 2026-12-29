"""Cradle, lids and the four independent sockets."""
from works import *


def core(name,bone,center,d,r):
    at=V(center)
    p.bone(bone)
    # Fixed throat. Dark inner recess remains behind the fire after the cover comes away.
    p.lathe('ink',[(-.8*r,0),(-.8*r,1.18*r),(-.18*r,1.21*r),(0,1.16*r,.8),(0,.96*r),(-.22*r,.92*r)],at,22,d)
    p.lathe('copper',[(-.16*r,1.22*r),(-.06*r,1.22*r,1),(-.025*r,1.08*r,.53)],at,22,d)
    p.bone('core_'+name,'core_'+name,1.2)
    p.lathe('honey',[(-.54*r,.12*r),(-.3*r,.85*r),(0,.988*r),(.26*r,.91*r),(.44*r,.68*r),(.54*r,.29*r),(.56*r,0)],at,24,d,
            warp=lambda q:q*(1+.033*sin(q.x*91+q.z*12)*cos(q.y*47)))
    for i in range(3):
        path=[]
        for a in np.linspace(0,tau,21):
            a+=i*2
            rr=.67+.15*sin(2*a+i*3)+.044*sin(5*a)
            path.append(at+align(d)@V((rr*cos(a),rr*sin(a),.56*sqrt(1-rr**2)))*r)
        p.pipe('ember',path,.006,5)


def pauldrons(s,side):
    bone='uparm'+side
    core('arm'+side,bone,(s*1.085,-.08,2.40),X*s,.153)
    p.bone(bone,'plate_arm'+side)
    # The arm lid is a hollow split casting, narrower at the crown.
    def pos(t,a):
        z,r=t[:2]
        return V((s*(.814+r*sin(a)), -.07+r*1.005*cos(a), z+.022*cos(a)))
    def wrap(mat,profile,lo=.055,hi=pi-.055,n=20):
        p.grid(mat,profile,np.linspace(lo,hi,n),pos,False,flip=s<0,wear=lambda t,a: max(t[2] if len(t)>2 else .18,.88 if min(a-lo,hi-a)<.04 else 0))
    shell=[(2.002,.407),(1.99,.448,1),(2.01,.467,.45),(2.17,.44),(2.51,.396),(2.73,.384),
           (2.87,.336),(2.985,.242),(3.017,.145,.94),(3.017,.016),(2.973,.016),(2.958,.18),
           (2.893,.255),(2.75,.322),(2.48,.335),(2.17,.381),(2.002,.407)]
    wrap('ochre',shell)
    for a in [.055,pi-.055]:
        p.hose('blue',[pos(t,a) for t in shell[1:10]],.027,8,14)
    wrap('blue',[(2.011,.456),(2.014,.482,.85),(2.08,.478,.68),(2.10,.45)])
    wrap('steel',[(2.745,.37),(2.754,.393,1),(2.801,.377,.62),(2.806,.356)])
    for a in [.28,.69,1.33,1.8,2.45,2.86]:
        p.nut(pos((2.05,.477),a),V((s*sin(a),cos(a),.09)),.024)
    for a in [.41,pi-.41]:
        wrap('yellow',[(2.14,.441),(2.16,.471,.8),(2.53,.423,.22),(2.68,.402,.65),(2.714,.381)],a-.142,a+.142,5)
    out=X*s
    at=V((s*1.216,-.072,2.421))
    p.lathe('blue',[(-.07,.24),(-.012,.22,.45),(.012,.206,.8),(.012,0)],at,22,out)
    p.lathe('ochre',[(.01,.164),(.04,.159,.9),(.052,.134,.42),(.052,0)],at,22,out)
    p.box('ink',at+out*.06,(.201,.062,.027),.009,align(out))
    for a in arc(6):
        p.nut(at+out*.012+V((0,.183*cos(a),.183*sin(a))),out,.019)


def lids():
    core('chest','chest',(0,.268,1.98),Y,.154)
    core('back','chest',(0,-.618,2.42),-Y,.217)
    p.bone('chest','plate_chest',1.21)
    at=V((0,.418,1.989))
    R=rot(X,pi/2-.066)
    def corner(v):
        return V((v.x*(1+.53*min(v.y+.035,0)),v.y,v.z+.21*v.x**2))
    p.box('steel',at,(.9,.487,.089),.043,R,corner,3)
    p.box('ochre',at+Y*.043,(.844,.439,.059),.028,R,corner,3)
    p.box('blue',at+Y*.083,(.39,.288,.042),.019,R,corners=3)
    p.box('yellow',at+Y*.104,(.328,.23,.03),.014,R,corners=2)
    for s in [-1,1]:
        for y in [-1,1]:
            p.nut(at+V((s*(.338+.025*y),.063,y*.131)),Y,.035)
        p.rod('blue',at+V((.31*s,-.146,.075)),at+V((.31*s,-.012,.075)),.047,10)
        p.box('ink',at+V((s*.083,.126,.005)),(.138,.037,.016),.006,R@rot(Z,-s*.38))
    p.bone('chest','plate_back')
    at=V((0,-.801,2.438))
    p.box('steel',at,(.723,.742,.083),.037,R,corners=3)
    p.box('ochre',at-Y*.032,(.694,.707,.055),.024,R,corners=3)
    p.box('soot',at-Y*.062-Z*.023,(.532,.483,.042),.016,R)
    for j in range(6):
        p.box('blue',at-Y*.089+Z*(j*.077-.215),(.514,.107,.033),.01,rot(X,.42))
    for s in [-1,1]:
        for z in [-.286,.286]:
            p.nut(at+V((s*.287,-.062,z)),-Y,.03)
    p.hose('silver',[(x,-.87-.078*(abs(x)<.16),2.725) for x in [-.195,-.133,.132,.195]],.022,9,12)


def cab():
    p.bone('hips')
    p.box('ink',(0,0,1.548),(.721,.539,.325),.038)
    p.box('blue',(0,.25,1.519),(.569,.073,.429),.029,rot(X,-.199),
          lambda q:V((q.x*(1+.38*q.z),q.y-.65*q.x**2,q.z)))
    p.lathe('steel',[(1.642,.266),(1.708,.344,.66),(1.741,.352,.8),(1.759,.275),(1.83,.277)],n=26)
    p.bone('chest')
    p.box('blue',(0,-.056,1.929),(1.048,.654,.19),.046,corners=2)
    p.box('ink',(0,-.34,2.469),(.602,.18,.966),.05)
    p.box('leather',(0,-.192,2.454),(.47,.182,.707),.055,corners=3)
    p.box('steel',(0,-.531,2.868),(.583,.465,.25),.046)
    p.box('steel',(0,-.536,2.045),(.57,.448,.207),.045)
    p.box('ochre',(0,.012,3.112),(.89,.371,.082),.031,rot(X,-.12),corners=2)
    # Scuffed lip inside the cab, where the helmet rubs the paint.
    p.hose('steel',[(.203*cos(a),-.121,2.714+.218*sin(a)) for a in np.linspace(0,pi,10)],.033,10,18)
    for s,side in [(1,'_r'),(-1,'_l')]:
        p.bone('chest')
        p.box('ochre',(s*.404,-.48,2.486),(.328,.633,1.018),.056,corners=2)
        p.box('blue',(s*.557,-.501,2.431),(.07,.44,.665),.032)
        for i in range(5):
            p.box('steel',(s*.606,-.5,2.24+.089*i),(.054,.347,.04),.009,rot(Y,.3*s))
        p.box('iron',(s*.674,-.081,2.732),(.36,.431,.421),.051)
        at=V((s*.34,-.617,2.993))
        d=V((s*.112,-.109,1))
        p.lathe('iron',[(0,.071),(.045,.083,.65),(.249,.083),(.31,.059),(.497,.059,.83),(.497,.043),(.331,.043)],at,18,d)
        p.lathe('soot',[(.319,0),(.328,.053)],at,14,d)
        p.lathe('copper',[(.192,.082),(.195,.091,.43),(.235,.091,.52),(.24,.081)],at,16,d)
        pts=[(s*x,y,z) for x,y,z in [(.442,.245,1.947),(.487,.321,2.272),(.491,.33,2.547),(.44,.234,2.87),(.379,.045,3.071),(.356,-.389,3.017)]]
        p.hose('yellow',pts,.046,12,24)
        p.hose('blue',[(s*.532,-.265,2.892),(s*.465,.125,2.794),(s*.44,.272,2.505)],.032,9,10)
        for z,y in [(2.263,.32),(2.557,.325)]:
            p.rod('steel',(s*.484,y,z-.036),(s*.484,y,z+.036),.057)
        # Side ribs tuck into the leather at the small of his back. Keep his face clear.
        for j in range(3):
            p.hose('steel',[(s*.354,-.245,2.20+j*.096),(s*.264,-.036,2.265+j*.116),
                            (s*.224,.092,2.20+j*.115),(s*.155,.127,2.19+j*.101)],.019,8,9)
        at=V((s*.27,.141,3.182))
        p.lathe('ink',[(-.111,.03),(-.06,.084,.5),(.046,.092,.9),(.069,.075),(.036,.069)],at,18,Y)
        p.lathe('lamp' if s>0 else 'glass',[(.033,.076),(.051,.051),(.063,0)],at,18,Y)
        for j in range(2):
            p.hose('rubber' if j else 'wine',[(s*.17,-.64,2.049),(s*(.45+.067*j),-.839,2.17+.21*j),
                   (s*(.589+.044*j),-.615,2.65+.12*j),(s*.689,-.215,2.753)],.031-j*.006,9,20)
        p.bone(('hips','chest',(0,0,1.52),(0,0,1.95)))
        p.hose('rubber',[(s*.272,.155,1.518),(s*.408,.123,1.778),(s*.384,.269,1.964)],.042,9,11)
        for j in range(2):
            p.hose('wine',[(s*.193,-.129,1.445),(s*(.406+j*.053),-.243,1.689),(s*.469,-.562,2.032)],.028,7,12)
        pauldrons(s,side)
    lids()
