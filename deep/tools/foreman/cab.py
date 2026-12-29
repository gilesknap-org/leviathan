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
        p.pipe('ember',path,.008,7)
    # Bonded brass shoes on the edge of the glass bulb help it stay readable under the lamp.
    for angle in np.linspace(.1,2*pi-.48,6):
        axis=align(d)@V((cos(angle),sin(angle),0))
        pos=at+axis*(r*1.006)
        p.rod('copper',pos-d*.022,pos+d*.034,.019,10)
        p.nut(pos+d*.034,d,.013,'silver')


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
    for i in range(11):
        a=i*.253+.225
        p.grid('yellow',[(2.017,.485),(2.077,.482)],np.linspace(a,a+.128,4),
               lambda t,angle:pos(t,angle+(t[0]-2.017)*1.16),False,flip=s<0)
    # Two bent external stays on the seam, one repaired in primer.
    for j in range(2):
        a=.28+j*.183
        path=[pos((z,r),a) for z,r in [(2.098,.463),(2.276,.447),(2.538,.416),(2.727,.399)]]
        p.hose('wine' if s<0 and j else 'blue',path,.024 if j==0 else .017,8,14)
        for v in path[1:3]:
            p.nut(v+Y*.014,Y,.018)
    wrap('blue',[(2.577,.391),(2.607,.407,.86),(2.717,.397,.21),(2.737,.376)])
    wrap('yellow',[(2.627,.408),(2.652,.406)])
    for a in [.28,.69,1.33,1.8,2.45,2.86]:
        p.nut(pos((2.05,.477),a),V((s*sin(a),cos(a),.09)),.024)
    for a in [.41,pi-.41]:
        wrap('yellow',[(2.14,.441),(2.16,.471,.8),(2.53,.423,.22),(2.68,.402,.65),(2.714,.381)],a-.142,a+.142,5)
    out=X*s
    at=V((s*1.216,-.072,2.421))
    p.lathe('blue',[(-.07,.24),(-.012,.22,.45),(.012,.206,.8),(.012,0)],at,22,out)
    p.lathe('ochre',[(.01,.164),(.04,.159,.9),(.052,.134,.42),(.052,0)],at,22,out)
    p.box('ink',at+out*.06,(.201,.062,.027),.009,align(out))
    for j in range(2):
        r=.08*(-1 if j==0 else 1)
        p.nut(at+out*.055+Z*r,out,.021,'iron')
    for sign in [-1,1]:
        p.rod('steel',at+Y*sign*.134+out*.009-Z*.043,at+Y*sign*.134+out*.009+Z*.043,.016,9)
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
    p.box('blue',at+Y*.083,(.541,.221,.042),.019,R,corners=3)
    p.box('yellow',at+Y*.104,(.514,.185,.03),.014,R,corners=2)
    for s in [-1,1]:
        for y in [-1,1]:
            p.nut(at+V((s*(.338+.025*y),.063,y*.131)),Y,.035)
        p.rod('blue',at+V((.31*s,-.146,.075)),at+V((.31*s,-.012,.075)),.047,10)
    # The foundry name is raised metal lettering, readable across the floor.
    letters={'H':['0600','0333','3630'],'A':['00162630','0333'],'L':['060030'],
        'D':['00062635312000'],'E':['36060030','0323'],'N':['00063036'],'P':['00062635342303']}
    for j,c in enumerate('HALDEN DEEP'):
        for stroke in letters.get(c,[]):
            v=[at+V((.221-j*.043-int(a)*.0088,.123+.00078*int(b),int(b)*.012-.037)) for a,b in zip(stroke[::2],stroke[1::2])]
            for start,end in zip(v,v[1:]):
                p.rod('ink',start,end,.0052,6,.0004)
    for i in range(6):
        p.box('ink',at+V((-.181+i*.071,.075,-.162)),(.047,.091,.014),.006,R@rot(Z,.45))
    p.bone('chest','plate_back')
    for sign in [-1,1]:
        p.hose('steel',[(sign*.312,-.81,2.219),(sign*.319,-.898,2.312),(sign*.319,-.9,2.561),(sign*.312,-.81,2.624)],.021,10,13)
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
    p.box('ochre',(0,-.273,1.516),(.564,.094,.392),.035,rot(X,.028),corners=2)
    for s in [-1,1]:
        for sign in [-1,1]:
            p.nut((s*.221,-.324,1.53+sign*.114),-Y,.023)
    for i in range(4):
        p.box('ink',(-.142+.093*i,-.331,1.504),(.044,.021,.227),.008,rot(Y,-.43))
    p.bone('chest')
    p.box('blue',(0,-.056,1.929),(1.048,.654,.19),.046,corners=2)
    p.box('ink',(0,-.34,2.469),(.602,.18,.966),.05)
    p.box('leather',(0,-.192,2.454),(.47,.182,.707),.055,corners=3)
    p.box('steel',(0,-.531,2.868),(.583,.465,.25),.046)
    p.box('steel',(0,-.536,2.045),(.57,.448,.207),.045)
    p.box('ochre',(0,.012,3.112),(.89,.371,.082),.031,rot(X,-.12),corners=2)
    p.box('navy',(0,-.231,2.702),(.551,.1,.538),.042,corners=3)
    # Scuffed lip inside the cab, where the helmet rubs the paint.
    p.hose('iron',[(.19*cos(a),-.148,2.706+.186*sin(a)) for a in np.linspace(-.64,pi+.64,17)],.045,12,26)
    p.hose('steel',[(.19*cos(a),-.104,2.706+.186*sin(a)) for a in np.linspace(.35,pi+.18,18)],.006,8,24)
    p.hose('blue',[(-.48,.313,2.349),(-.25,.403,2.267),(0,.427,2.246),(.25,.403,2.267),(.48,.313,2.349)],.025,10,20)
    for side in [-1,1]:
        p.rod('blue',(side*.184,-.134,2.66),(side*.174,-.13,2.421),.044,12)
        p.nut((side*.185,-.086,2.636),Y,.024,'brass')
    for s,side in [(1,'_r'),(-1,'_l')]:
        p.bone('chest')
        p.box('blue',(s*.404,-.48,2.486),(.328,.633,1.018),.056,corners=2)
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
    # A field repair. Cold black hose, red oxide clamps and a spare feed loop over the shoulder.
    p.bone('chest')
    for i in range(3):
        p.hose('wine' if i==0 else 'rubber',[(-.5-i*.033,-.603,2.086),(-.499-i*.036,-.826,2.456),
               (-.586-i*.041,-.703,2.836),(-.638-i*.046,-.436,3.031),(-.503-i*.049,-.093,2.941)],
               .031+i*.0018,10,23)
    for z in [2.318,2.649]:
        p.box('ochre',(-.539,-.807,z),(.206,.098,.063),.014,rot(Y,-.133))
        for x in [-.607,-.47]:
            p.nut((x,-.862,z),-Y,.019)
    p.box('blue',(.464,-.823,2.47),(.161,.094,.62),.024)
    for j in range(5):
        p.box('steel',(.464,-.881,2.273+j*.104),(.136,.055,.038),.008,rot(X,.35))
    # The split down the pack was welded and plated over.
    p.box('ochre',(.023,-.762,2.955),(.452,.074,.156),.017,rot(Y,-.086))
    for j in range(5):
        x=-.13+j*.081
        p.nut((x,-.806,2.946+x*.086),-Y,.025)
    # Reinforcement at the cracked side of the frame. One pad is still on the old primer.
    for j in range(3):
        a=V((-.49,.326,2.357+j*.044))
        p.rod('wine',a-Z*.018,a+Z*.015,.053,16)
    p.hose('wine',[(-.486,.307,2.46),(-.454,.298,2.759),(-.408,.18,2.972),(-.45,-.137,3.093),(-.526,-.374,3.047)],.029,9,18)
    for y in [-.01,-.095]:
        p.rod('copper',(-.42,y,3.075),(-.42,y-.035,3.075),.06,14)
    lids()
