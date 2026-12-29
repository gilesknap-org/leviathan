"""Drive train. All lengths and pivot centres from creatures_b/foreman.py."""
from works import *


def jack(a,b,r,first,last=None,trim='ink',n=12):
    # Two pins. Linear blend between their moving frames maintains a continuous chrome stroke.
    a,b=V(a),V(b)
    d=b-a
    L=d.length
    for mat,rows in (
        (trim,[(0,.78),(.025,1,1),(.47,1,.25),(.50,.85,1)]),
        ('rubber',[(.43,1.04),(.46,1.14),(.49,1.1),(.50,.93),(.53,1.1),(.56,1.05),(.57,.60)]),
        ('chrome',[(.53,.56),(.95,.56)]),
        ('steel',[(.89,.72),(.91,.88,1),(.97,.88,.55),(1,.54),(1,0)])):
        p.bone((first,last,tuple(a),tuple(b)) if last else first)
        p.lathe(mat,[(u*L,t*r,*w) for u,t,*w in rows],a,n,d)


def shaft(o,d,r,w,mat='blue',n=16):
    p.rod(mat,o-d*w,o+d*w,r,n)
    end=o+d*w
    p.lathe('steel',[(0,r*.85),(.013,r*.77,1),(.013,r*.45)],end,n,d)
    p.nut(end+d*.012,d,r*.4)


def legs(s,side):
    h,k,a=V((s*.40,0,1.50)),V((s*.48,.20,.88)),V((s*.48,-.06,.25))
    out=X*s
    T,S,F=[b+side for b in ('thigh','shin','foot')]
    p.bone(T)
    shaft(h,out,.145,.18)
    R=rot(X,.31)@rot(Y,-s*.12)
    mid=(h+k)*.5
    p.box('ink',mid,(.31,.32,.59),.038,R)
    p.box('ochre',mid+Y*.156+Z*.04,(.438,.108,.535),.036,R,
          lambda q: V((q.x*(1+.42*q.z),q.y-.87*q.x**2,q.z)),2)
    p.box('blue',mid+Y*.21+Z*.055,(.265,.046,.36),.021,R)
    # A pale replacement strike plate on one thigh. Stamped nine in the shoe.
    Rn=R@rot(X,pi/2)
    plate=mid+Y*.249+Z*.058
    p.box('ochre' if s<0 else 'yellow',plate,(.201,.222,.024),.01,Rn,corners=2)
    nine=[(-.031,.006),(-.017,-.004),(.025,-.004),(.042,.018),(.042,.052),(.022,.073),(-.015,.073),(-.035,.056),(-.035,.008),(.012,-.071)]
    for start,end in zip(nine,nine[1:]):
        p.rod('ink',plate+Rn@V((*start,-.013)),plate+Rn@V((*end,-.013)),.011,6,.001)
    for j in [-1,1]:
        p.nut(mid+Y*.235+Z*.055+R@V((j*.095,0,.135)),Y,.019)
    jack(h+out*.175-Y*.025,k+out*.168+Y*.026,.063,T,S,'blue')
    jack(h-Y*.144,k-Y*.134-Z*.055,.059,T,S)
    p.bone(S)
    shaft(k,out,.153,.205,'iron')
    p.box('yellow',k+Y*.141,(.34,.108,.265),.045,rot(X,-.21),corners=2)
    p.box('ink',k+Y*.196,(.21,.019,.052),.008,rot(X,-.21))
    R=rot(X,-.39)
    mid=(k+a)*.5
    p.box('steel',mid,(.251,.266,.62),.046,R)
    p.box('ochre',mid+Y*.146-Z*.05,(.265,.099,.51),.023,R,
          lambda q: V((q.x*(1+.5*q.z),q.y-q.x*q.x,q.z)))
    for sign in [-1,1]:
        v=out*.155*sign
        jack(k+v-Z*.064,a+v+Y*.071,.05,S,F,'blue',10)
    p.bone(F)
    shaft(a,out,.11,.182)
    at=V((.48*s,.054,0))
    # Two parts of the shoe bear the load across the heel and the toe.
    p.box('rubber',at+Z*.077,(.421,.839,.091),.027,corners=2)
    for i in range(7):
        p.box('soot',at+Y*(i*.12-.36)+Z*.027,(.411,.082,.054),.012,rot(Z,.065*(-1)**i))
    p.box('blue',at+Z*.177,(.384,.798,.182),.048,
          warp=lambda q:V((q.x,q.y,q.z-.082*max(0,q.y*2.5)**2)),corners=2)
    p.box('ochre',at+Y*.241+Z*.164,(.414,.354,.147),.042,rot(X,-.174),corners=3)
    p.box('steel',at+Y*.422+Z*.108,(.39,.046,.057),.011)
    for j in [-1,1]:
        p.nut(at+Y*.415+Z*.157+X*.146*j,Y,.019)
    p.box('iron',at-Y*.354+Z*.158,(.398,.114,.164),.027)


def arms(s,side):
    A,B,C=[b+side for b in ('uparm','forearm','hand')]
    h,e,w=V((s*.92,-.06,2.72)),V((s*1.08,-.14,2.02)),V((s*1.04,.34,1.6))
    out=X*s
    p.bone(A)
    shaft(h,out,.175,.194)
    p.box('blue',(e+h)*.5,(.225,.25,.686),.036,align(h-e))
    p.bone(B)
    shaft(e,out,.14,.18)
    jack(h-Y*.182,e-Y*.128-Z*.089,.056,A,B)
    p.bone(B)
    d=(w-e).normalized()
    R=align(d)
    p.lathe('ochre',[(.046,.083),(.105,.168,1),(.123,.183,.4),(.414,.183,.5),(.46,.145,1),(.52,.142),(.54,.12)],e,20,d)
    for j in range(4):
        l=.18+j*.052
        p.lathe('steel',[(l-.014,.18),(l,.20,1),(l+.013,.2,.4),(l+.018,.178)],e,16,d)
    for sign in [-1,1]:
        v=out*.125*sign+V((0,.106,.113))
        jack(e+v,w+v,.043,B,C,'blue',10)
    p.bone(C)
    shaft(w,out,.119,.193)
    for j in range(2):
        v=-out*(.114+j*.043)
        p.bone((A,B,tuple(h),tuple(w)))
        p.hose('rubber' if j else 'wine',[h+v+Y*.11,e+v+V((0,.24,-.04)),e+v+V((0,.24,-.29)),w+v],.03-j*.006,8,13)
    # Back links articulate on the old pa and pb hinges. Feed lines hang to the tool socket.
    for key,(base,knee,cap) in {
        'pa': ((.20,-.58,2.92),(.58,-.42,3.55),(.50,.40,2.98)),
        'pb': ((.24,-.72,2.55),(.98,-1,3.10),(1.16,-.44,2.42))}.items():
        q,t=key+'1'+side,key+'2'+side
        a,b,c=[V((s*x,y,z)) for x,y,z in (base,knee,cap)]
        jack(a,b,.069,q,trim='blue')
        p.bone(t)
        shaft(b,out,.083,.067,'ochre',12)
        jack(b,c,.053,t,trim='ochre')
        p.bone(t)
        shaft(c,out,.052,.04,'iron',10)
        p.rod('copper',b.lerp(c,.144),b.lerp(c,.181),.064,14)
        p.rod('steel',b.lerp(c,.409),b.lerp(c,.436),.059,14)
        p.hose('rubber',[b,c*.48+b*.52+out*.065-Z*.084,c],.021,7,9)
        if key=='pb':
            p.bone((t,B,tuple(c),tuple(w)))
            p.hose('rubber',[c,c-Y*.045-Z*.246,e+out*.139-Y*.196-Z*.138,w+out*.131-Y*.09],.031,9,14)


def drum():
    c,w=V((1.02,.84,1.26)),V((1.04,.34,1.6))
    p.bone('hand_r')
    p.box('ink',w,(.42,.18,.22),.024)
    for s in [-1,1]:
        d=X*s
        p.box('ochre',(c+w)*.5+d*.213,(.063,.214,.78),.022,rot(X,.973),
              lambda q:V((q.x,q.y*(.87+2*q.z**2),q.z)))
        mid=(c+w)*.5+d*.249
        R=rot(X,.973)
        p.box('blue',mid,(.024,.127,.53),.011,R)
        p.box('yellow',mid,(.029,.072,.44),.012,R)
        for j in [-1,1]:
            p.nut(mid+d*.02+R@(Z*j*.192),d,.022)
        p.rod('iron',c+d*.152,c+d*.266,.125,20)
        p.nut(c+d*.266,d,.071,'steel')
    for mat,x in [('blue',.225),('ochre',.234)]:
        # Reinforced rolled deflector. An open arc leaves a view of all three rows.
        path=[(-x,.606),(-x,.644),(x,.644),(x,.606)] if mat=='blue' else [(-x,.635),(-x,.658),(-x+.023,.658),(-x+.023,.639)]
        p.grid(mat,path,np.linspace(2.025,3.11,22),lambda k,a:c+V((k[0],k[1]*cos(a),k[1]*sin(a))),False,wear=lambda k,a:.48)
    p.bone('cutter')
    p.lathe('iron',[(-.172,.081),(-.172,.303,.7),(-.14,.38,1),(-.13,.404,.4),(.13,.404,.55),(.14,.38,1),(.172,.303),(.172,.081)],c,36,X)
    for s in [-1,1]:
        p.lathe('steel',[(.145,.362),(.17,.34,1),(.18,.325,.64),(.18,.302),(.168,.292)],c,28,X*s)
        for a in arc(8):
            p.nut(c+V((s*.172,.248*cos(a),.248*sin(a))),X*s,.027)
    for j in [-1,0,1]:
        for a in arc(9):
            a+=j*tau/27
            n=V((0,cos(a),sin(a)))
            d=(n+V((.19*j,-.48*sin(a),.48*cos(a)))).normalized()
            base=c+X*(j*.099)+n*.392
            p.lathe('steel',[(0,.053),(.041,.056,.6),(.068,.048,1),(.068,.029)],base,8,d)
            p.lathe('silver',[(.06,.029),(.095,.032,.6),(.11,.028,.8),(.178,.014),(.19,.005)],base,8,d)
            p.lathe('ink',[(.065,.041),(.075,.041),(.08,.03)],base,8,d)


def clamp():
    p.bone('hand_l')
    p.box('blue',(-1.03,.475,1.477),(.337,.34,.282),.051)
    for up in [1,-1]:
        o=V((-1.03,.58 if up>0 else .55,1.50 if up>0 else 1.34))
        p.bone('claw_a' if up>0 else 'claw_b')
        shaft(o,X,.083,.204,'steel')
        R=rot(X,-.07 if up>0 else -.455)
        for offset in ([-.125,.125] if up>0 else [0]):
            width=.052 if up>0 else .079
            path=[(-.065,0,.056),(0,0,.116),(.21,.012,.137),(.418,.104,.118),(.534,.061,.122),
                  (.637,-.037,.114),(.7,-.191,.072),(.704,-.365,.007)]
            def jaw(t,a):
                y,z,r=t
                return o+X*offset+R@V((a[0]*width,y,up*(z+a[1]*r)))
            cross=[(-1,-.76),(-.75,-1),(.75,-1),(1,-.76),(1,.76),(.75,1),(-.75,1),(-1,.76)]
            p.grid('soot',path,cross,jaw,flip=up<0,wear=lambda t,a:.75 if a[1]<0 else .22)
            for s in [-1,1]:
                p.grid('ochre',path[:-1],[(s*.93,-.57),(s*1.09,-.48),(s*1.09,.77),(s*.94,.92)],jaw,False,flip=up*s<0,wear=lambda t,a:.62 if a[1]>.7 else .15)
                for t in [path[2],path[4]]:
                    p.nut(jaw(t,(s*1.09,.12)),s*X,.024)
            for j in range(4):
                pt=o+X*offset+R@V((0,.23+.09*j,up*(-.099+.017*j)))
                p.lathe('steel',[(0,.042),(.057,.028),(.092,.007)],pt,7,R@V((0,.25,-up)))
