"""A vaulted pearl shield. Broad load faces and furled lips on the existing six bones."""
from lofts import *
from surface import normal, patches

fan = "vault"


def scute(base,d,n,length,width,bone,curl,seed,s=1,group=fan,cut=False):
    forward = normal(np.array(d,float))
    face = normal(np.array(n,float)-forward*np.dot(n,forward))
    cross = np.cross(forward,face)
    guide = np.array([s,1,1])
    def point(u,v,depth=0.):
        a = u*curl
        outward = (1-np.cos(a))*length/curl
        up = np.sin(a)*length/curl
        N = face*np.cos(a)[...,None]-forward*np.sin(a)[...,None]
        w = width*(.63+.37*np.sin(np.minimum(.5,u)*np.pi))*np.sqrt(1-.966*u**3.25)
        w *= 1+.043*np.sin(7*u+seed)+.02*np.cos(13*u+seed-1.8*v)
        # Raised off-centre ridge catches a single line of light at the turn.
        lip = min(.035,width*.12)*np.exp(-((v-.22)/.17)**2)*np.sin(u*np.pi)
        crown = -.45*w*v*v+lip+.008*np.sin(6*u+seed)
        bite = .012*(np.sin(v*5+seed)+.32*np.sin(v*11-seed))*u**3
        # One swept side bears most of the weight, the opposite edge is worn low.
        sweep = (.043 if length>.5 else .017)*np.cos(seed*3.8)*u**2
        bite += (.046*np.sin(seed+2.7*v)-(.039 if seed%3 else .007)*np.exp(-((v+.42)/.22)**2))*u**5*min(1,length/.64)
        # Recess an occasional split in both faces and the rolled bead.
        nick = (.022 if length>.80 else .012)*np.exp(-((u-.69-.12*np.sin(seed))/.041)**2)
        w -= nick*np.maximum(0,v*(-1 if seed%2 else 1))**5
        xyz = base+forward*(up+bite)[...,None]+face*outward[...,None]+cross*(v*w+sweep)[...,None]+N*(crown+depth)[...,None]
        if cut:
            floor = .756+.009*(xyz[...,0]-.32)
            xyz[...,2] = np.maximum(xyz[...,2],floor+.051*(xyz[...,2]-.756))
        return xyz*guide
    u,v = np.meshgrid(np.linspace(0,1,23),np.linspace(-1,1,15),indexing="ij")
    q = point(u,v)
    surface(q,"filed" if cut else "pearl",bone,group,1.12,False,s<0)
    surface(point(u,v,-.021*(1-.65*u)*(1-.74*v*v)),"lining",bone,group,.75,False,s>0)
    for chart in patches[-2:]:
        chart.update(seed=seed,old=length>.79)
    t = np.linspace(0,1,18)
    for e in [-1,1]:
        ridge(point(t,t*0+e),[.009,.016,.012,.009,.005],"bead",bone,group,face*guide,22,8,grain=.15)
    ridge(point(t*0+1,t*2-1),[.006,.009,.006],"bead",bone,group,face*guide,8,7)


def sculpt():
    scute((0,.44,1.58),(0,-.10,1),(0,1,.1),1.10,.322,"sh_top",-.81,1)
    for s,side in sides:
        for i,(base,d,n,l,w,bone,curl) in enumerate([
            ((.15,.43,1.56),(.36,-.18,1),(.18,1,.1),1.045,.326,"sh_top",-.86),
            ((.24,.42,1.52),(.86,-.32,.88),(.32,1,.1),1.01,.326,"sh_side"+side,-.96),
            ((.29,.41,1.45),(1,-.42,.36),(.4,1,.1),.962,.316,"sh_side"+side,-1.07),
            ((.30,.43,1.36),(1,-.46,-.18),(.42,1,.1),.843,.284,"sh_side"+side,-1.10),
            ((.10,.61,1.55),(.20,0,1),(.10,1,0),.806,.263,"sh_front",-.81),
            ((.19,.59,1.49),(.70,-.06,.80),(.26,1,0),.78,.27,"sh_front",-.91),
            ((.23,.58,1.40),(1,-.10,.18),(.36,1,0),.73,.245,"sh_low"+side,-1.04),
            ((.22,.58,1.31),(.92,-.06,-.46),(.34,1,0),.695,.241,"sh_low"+side,-1.01),
            ((.15,.59,1.24),(.42,-.02,-.90),(.20,1,.1),.665,.218,"sh_low"+side,-.81)]):
            if s==1 and i==8:
                scute(base,d,n,l,w,bone,curl,i+3,s,"skirt")
                scute(base,d,n,l,w,bone,curl,i+3,s,"body__wear__ground",True)
            else:
                scute(base,d,n,l,w,bone,curl,i+3+s,s)
        # A quieter inner tier with the same neck anchor. Beneath it the
        # original mask filaments stay independent of shield movement.
        for i,(base,d,n,l,w) in enumerate([
            ((.06,.74,1.60),(.20,.16,1),(.06,1,-.1),.475,.165),
            ((.13,.72,1.53),(.80,.10,.58),(.32,1,0),.45,.16),
            ((.14,.72,1.43),(.95,.06,-.25),(.42,1,0),.427,.15),
            ((.07,.73,1.35),(.36,.05,-1),(.15,1,.1),.46,.14)]):
            scute(base,d,n,l,w,"neck1",-.61,16+i+s,s)
        for bone,x,y,r in [("hoof",.52,.51,1.),("foot",.41,-.693,.93)]:
            for j in range(3):
                a = (j-1)*1.40
                p = np.array([x*s,y,0])
                out = np.array([s*np.sin(a),np.cos(a),0.])
                ridge([p+.043*out+.33*r*Z,p+.094*out+.245*r*Z,p+.113*out+.11*r*Z,p+.127*out+.043*r*Z],
                      [(.036,.026),(.064,.042),(.063,.028),(.023,.009)],"shoe",bone+side,fan,np.cross(out,Z),18,22,keel=.24,grain=.06,density=1.6)
        # The brow folds back into the mask, clear of both rows of light.
        for path,radii,mat,bone,up in [
            ([(.015,1.042,1.642),(.111,1.192,1.504),(.128,1.228,1.316),(.074,1.224,1.099),(.012,1.179,.931)],
                [.009,.031,.023,.016,.003],"bead","head",X),
            ([(.657,.145,.962),(.64,.115,.94),(.664,.149,.809),(.605,.354,.551),(.54,.475,.409)],
                [.015,.031,.026,.017,.007],"tendon","foreleg"+side,X),
            ([(.546,-.286,.925),(.552,-.337,.848),(.535,-.447,.731),(.464,-.66,.538),(.417,-.753,.459)],
                [.012,.033,.034,.021,.009],"tendon","shin"+side,X),
            ([(.56,.20,.887),(.526,.327,.768),(.523,.44,.637),(.52,.54,.397)],
                [(.024,.016),(.076,.033),(.063,.041),(.035,.017)],"greave","foreleg"+side,X),
            ([(.31,.417,1.489),(.543,.382,1.345),(.641,.235,1.09),(.638,.156,.939)],
                [.032,.061,.037,.008],"tendon","upleg"+side,X),
            ([(.275,-.6,1.433),(.468,-.549,1.312),(.579,-.35,1.047),(.55,-.25,.903)],
                [.033,.056,.036,.013],"tendon","thigh"+side,X)]:
            ridge(np.array(path)*[s,1,1],radii,mat,bone,fan,up,22,14)
    ridge([(0,1.006,1.699),(0,1.225,1.507),(0,1.311,1.306),(0,1.287,1.063),(0,1.19,.903)],
          [(.024,.015),(.036,.027),(.019,.027),(.014,.018),(.005,.007)],"bead","head",fan,X,29,16)
