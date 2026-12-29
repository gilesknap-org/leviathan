"""One fictional operator. Work on the original CC0 head in human.py coordinates before fitting."""
from works import *


def head(cache,limit=22000):
    data=np.load(cache/'base/body.npz')
    v=data['v'].astype('f')*[-1.07,-1.07,1.07]+[0,-.045,.030]
    f=data['q']
    f=f[np.min(v[f,2],axis=1)>1.521]
    ix,inv=np.unique(f,return_inverse=True)
    v=v[ix]
    x,y,z=v.T
    face=np.abs(x)
    def zone(a,b,c,r,t,h):
        return np.exp(-((face-a)/r)**2-((y-b)/t)**2-((z-c)/h)**2)
    # A blunt bridge, a square jaw, one eyebrow raised, a long day under the eyes.
    x*=1+.092*zone(.045,.048,1.624,.052,.09,.045)
    x+=.003*zone(0,.129,1.679,.018,.021,.023)
    y+=.0036*zone(.038,.096,1.702,.026,.028,.006)
    y-=.0042*zone(.061,.073,1.66,.023,.042,.023)
    y+=.0051*zone(.036,.093,1.736,.032,.03,.01)
    y+=.004*zone(0,.098,1.604,.03,.03,.015)
    y-=.0027*np.exp(-((face-.022-(1.677-z)*.415)/.0036)**2-((z-1.656)/.026)**2-((y-.098)/.045)**2)
    z+=.004*(x>0)*zone(.043,.093,1.739,.027,.04,.02)
    z-=.003*zone(.033,.102,1.636,.014,.02,.008)
    # Hooded lids and the shallow tear trough of an older man.
    z-=.00255*zone(.035,.095,1.72,.019,.012,.006)
    y+=.00145*zone(.035,.095,1.72,.019,.012,.006)
    y-=.0025*zone(.039,.09,1.695,.022,.016,.003)
    # End his neck within the open collar. Leave the coat carrying both shoulders.
    v[:,0]*=1-.48*np.clip((1.581-z)/.055,0,1)
    v[:,1]*=1-.24*np.clip((1.58-z)/.04,0,1)
    # Quadric reduction keeps the curvature at the lids and lips.
    m=bpy.data.meshes.new('Dunmore')
    m.from_pydata(v.tolist(),[],inv.reshape(-1,4).tolist())
    m.update()
    ob=bpy.data.objects.new('Miner',m)
    bpy.context.collection.objects.link(ob)
    red=ob.modifiers.new('Portrait','DECIMATE')
    red.ratio=limit/(len(f)*2)
    bpy.context.view_layer.update()
    obj=ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    low=obj.to_mesh()
    low.calc_loop_triangles()
    a=np.array([q.co[:] for q in low.vertices])
    t=np.array([q.vertices[:] for q in low.loop_triangles])
    print('Head bounds',v.min(0),v.max(0),len(t))
    # Duplicate the cylindrical seam along the nape under the hard hat.
    u=np.arctan2(a[:,0],a[:,1])/(2*pi)+.5
    tex=np.column_stack((u,(a[:,2]-1.502)/.36))
    inds=np.where(np.ptp(u[t],axis=1)>.5)[0]
    extra,inv=np.unique(t[inds],return_inverse=True)
    tex=np.vstack([tex,np.column_stack([u[extra]+(u[extra]<.5),tex[extra,1]])])
    t[inds]=inv.reshape(-1,3)+len(a)
    a=np.vstack([a,a[extra]])
    indices=np.arange(len(a))+len(p.points)
    origin=V((0,.053,.992))
    p.points.extend((a+np.array(origin)).tolist())
    p.faces.extend(indices[t].tolist())
    p.charts.append(dict(mat='face',skin=('miner','miner_head',(0,0,2.535),(0,0,2.601)),part='body',grid=indices,tri=t,tex=tex,local=a))
    p.bone('miner_head',density=4)
    for s in [-1,1]:
        eye=origin+V((s*.0353,.0855,1.714))
        p.ball('white',eye,(.0128,)*3,20,11)
        for c,r,d in [('limbal',.0066,.0115),('iris',.0056,.01199),('soot',.0027,.0129)]:
            p.ball(c,eye+V((.00038,d,-.0023)),(r,.0008,r),16,6)
        p.ball('catch',eye+V((.00225,.0137,.0003)),(.0011,.00045,.0011),9,5)
        p.hose('leather',[(.083*s,.085,2.762),(.091*s,.083,2.721),(.092*s,.044,2.679)],.008,8,9)
        p.rod('ink',(.076*s,.047,2.698),(.103*s,.047,2.698),.045,14)
        p.rod('steel',(.101*s,.047,2.698),(.113*s,.047,2.698),.031,12)
    p.bone('miner_head',density=2.4)
    for s in [-1,1]:
        p.hose('ochre',[(s*.052,-.046,2.778),(s*.053,.018,2.834),(s*.046,.085,2.832),(s*.037,.145,2.787)],.006,9,14)
        p.rod('blue',(s*.104,.044,2.703),(s*.114,.044,2.703),.021,14)
        p.nut((s*.114,.044,2.703),X*s,.009,'silver')
        p.hose('rubber',[(s*.113,.047,2.7),(s*.113,.037,2.74),(s*.106,.012,2.773),(s*.083,.015,2.792)],.005,7,10)
    at=V((0,.046,2.745))
    R=rot(X,.074)@rot(Y,-.039)
    p.lathe('yellow',[(-.002,.101),(.032,.101,.24),(.07,.09),(.088,.071),(.101,.045),(.104,0)],at,26,scales=(1,1.2,1),turn=R)
    p.lathe('ochre',[(-.004,.094),(-.004,.122,.7),(.003,.124,1),(.009,.098)],at,30,scales=(1,1.21,1),turn=R)
    p.lathe('leather',[(.009,.102),(.031,.102)],at,26,scales=(1,1.204,1),turn=R)
    p.hose('ochre',[(0,-.067,2.776),(0,-.017,2.841),(0,.053,2.858),(0,.118,2.837),(0,.158,2.79)],.011,9,14)
    for sign in [-1,1]:
        p.nut((sign*.055,.146,2.78),Y,.007,'brass',10)
    at=V((0,.17,2.792))
    p.rod('ink',at-Y*.027,at+Y*.021,.031,16)
    p.lathe('silver',[(.018,.031),(.025,.03),(.025,.022)],at,20,Y)
    p.lathe('lamp',[(.022,.021),(.028,.015),(.029,0)],at,26,Y)
    p.lathe('steel',[(.021,.03),(.028,.029),(.028,.021)],at,24,Y)
    for sign in [-1,1]:
        p.lathe('brass',[(0,.05),(.004,.05),(.005,.043)],(.101*sign,.047,2.698),20,X*sign)


def pilot():
    p.bone('miner',density=2.7)
    p.lathe('canvas',[(2.006,.134),(2.22,.158),(2.275,.146),(2.35,.18),(2.44,.205),(2.486,.19),(2.515,.142),(2.543,.078)],
            (0,-.021,0),22,scales=(1,.755,1),warp=lambda q:q+Y*(.021*sin(q.z*6-.88)+.007*sin(q.x*39+q.z*72)))
    p.lathe('navy',[(2.478,.105),(2.522,.111),(2.549,.109,.5),(2.558,.097),(2.555,.066)],(0,.017,0),22)
    for z in [2.486,2.543]:
        p.lathe('leather',[(z-.004,.111),(z,.113),(z+.004,.11)],(0,.017,0),22)
    p.box('patch',(.018,.136,2.515),(.091,.019,.053),.007,rot(Y,.077))
    p.rod('brass',(-.009,.146,2.515),(-.009,.151,2.515),.011,12)
    def seam(pos,step):
        for i in range(5):
            a=V(pos)+step*i
            p.pipe('thread',[a,a+V((.004,.001,-.002)),a+V((.009,0,-.004))],.0014,5)
    seam((.039,.146,2.536),-Z*.009)
    for s in [-1,1]:
        p.pipe('thread',[(-.016,.146,2.515+s*.004),(-.009,.153,2.515+s*.002),(-.002,.146,2.515+s*.004)],.0011,5)
        p.box('leather',(s*.1,.104,2.467),(.065,.028,.091),.01,rot(Y,s*.183))
        p.nut((s*.105,.122,2.476),Y,.009,'brass')
    for s in [-1,1]:
        p.hose('canvas',[(s*.15,-.031,2.458),(s*.218,.028,2.412),(s*.267,.127,2.279),(s*.303,.24,2.245)],
            [.081,.082,.076,.073,.066,.067,.059,.063,.055,.061,.051,.046],12,12)
        p.hose('navy',[(s*.265,.128,2.288),(s*.285,.185,2.262),(s*.291,.209,2.252)],.065,12,4)
        p.ball('leather',(s*.304,.292,2.248),(.059,.071,.044),13,7)
        for j in range(4):
            x=s*(.269+j*.023)
            p.hose('leather',[(x,.314,2.255),(x,.351,2.242),(x,.363,2.201),(x,.344,2.182)],.012,7,7)
        p.hose('leather',[(s*.269,.269,2.259),(s*.244,.31,2.244),(s*.253,.334,2.223)],.016,7,6)
        seam((s*.302,.342,2.266),X*.008)
        p.hose('leather',[(s*.117,-.101,2.403),(s*.131,-.022,2.524),(s*.12,.087,2.485),(s*.104,.127,2.397),(s*.085,.117,2.184)],.027,8,12)
        p.box('brass',(s*.094,.147,2.35),(.064,.015,.062),.005)
        p.box('ink',(s*.094,.155,2.35),(.045,.012,.043),.004)
        p.box('yellow',(s*.109,.149,2.419),(.046,.009,.025),.004)
        p.rod('steel',(s*.294,.278,2.041),(s*.302,.338,2.231),.016,8)
    # The same amber spot that showed through his breast in the old suit.
    p.rod('steel',(0,.112,2.343),(0,.17,2.343),.074,22)
    p.lathe('honey',[(0,.059),(.018,.052),(.024,.016),(.024,0)],(0,.17,2.343),21,Y)
    p.box('ink',(0,.127,2.322),(.018,.011,.321),.004)
    p.box('brass',(0,.136,2.455),(.018,.008,.039),.003)
