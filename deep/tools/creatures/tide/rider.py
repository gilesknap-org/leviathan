"""The switchboard fitter. A loaded shoulder and the overlapping leaves of the rider."""
import numpy as np

BORDER = 256


def ease(a,b,t):
    t = np.clip((t-a)/(b-a),0,1)
    return t*t*(3-2*t)


def shape(obj, v, weight):
    # Work on the reduced sculpt before attaching the rig so Blender regenerates
    # the split normals. A pull shared across the sleeve and two separate skins.
    x,y,z = v.T.copy()
    side = ease(.015,.135,x)*ease(.41,.25,x)*ease(1.192,1.435,z)*ease(1.620,1.508,z)
    side *= ease(-.24,-.12,y)
    quiet = ease(-.018,-.150,x)*ease(1.199,1.410,z)*ease(1.572,1.49,z)
    if isinstance(weight,str) and weight.startswith("claw"):
        # A slimmer pair of levers. The axes and points of the talons are fixed.
        flip = -1 if weight.endswith("_l") else 1
        a = np.array([flip*.085,-.185,1.485])
        def unit(q):
            return q/np.linalg.norm(q)
        b = a+.23*unit([flip*.62,-.42,.66])
        c = b+.26*unit([flip*.22,.55,.80])
        d = c+.36*unit([flip*-.05,.80,-.60])
        k = ("upper","fore","tip").index(weight.split("_")[1])
        p,q = [a,b,c][k],[b,c,d][k]
        axis = unit(q-p)
        f = ((v-p)@axis)/np.linalg.norm(q-p)
        delta = v-p-f[:,None]*(q-p)
        length = np.linalg.norm(delta,axis=1)
        if k<2:
            scale = (.22 if flip<0 else .08)+ease(.043,.096,length)*.42
            v -= delta*scale[:,None]
        else:
            v += delta*(.17 if flip>0 else -.14)
        return
    v[:,2]+=.061*side-.031*quiet
    v[:,1]-=.037*side
    if obj=="body":
        # One side of the zip carries the load. Pull the chest pleats taut here
        # and let the opposing diagonal buckle on the flank.
        chest = ease(.046,.097,y)*ease(1.059,1.135,z)*ease(1.504,1.411,z)*ease(.24,.15,abs(x))
        drag = z-.62*x+.48*x*x
        v[:,1]+=chest*(.006*np.sin(drag*68+np.sin(131*drag))+.004*np.sin(drag*121))
        v[:,2]+=.022*chest*ease(-.055,.093,x)
        v[:,0]+=.011*chest
        # Fuller through the waist. Keep belt hardware above the outer fabric.
        v[:,0]+=np.sign(x)*.012*ease(.063,.16,abs(x))*ease(.64,.88,z)*ease(1.326,1.105,z)*ease(.32,.22,abs(x))
    if obj=="arm_hook":
        # Broader blade spine, diminishing towards the same striking point.
        if weight=="hook_blade":
            v[:,0]+=.014*ease(.465,.598,z)*ease(.82,.67,z)
    if obj!="head":
        return
    # Smooth the helmet's projections down against the skull and sweep back the ridge.
    hood = ease(1.887,1.932,z)*ease(.16,.091,abs(x))
    v[:,2]-=hood*.031
    v[:,1]-=hood*.025
    # Keep the old sac in place, but sweep the outer thorn tips back as one bank.
    free = ease(-.258,-.342,y)*ease(1.10,1.24,z)*ease(1.616,1.504,z)
    v[:,2]+=free*(.050+.14*(z-1.35))
    v[:,1]+=free*.038*ease(.035,-.061,x)
    # Take the little graspers on the unloaded side in towards the ribs.
    flank = quiet*ease(.081,-.06,y)
    v[:,0]+=.042*flank
    v[:,0]+=.047*ease(-.067,-.212,x)*ease(1.06,1.147,z)*ease(1.535,1.468,z)*ease(-.114,.035,y)
    v[:,1]-=.016*flank
    v[:,1]-=.041*ease(-.068,-.145,x)*ease(1.04,1.149,z)*ease(1.523,1.454,z)*ease(.005,.104,y)
    # Give the remaining eye a drooping outer corner and preserve the bony brow.
    lid = np.exp(-((x+.038)/.021)**2-((z-1.719)/.009)**2)*ease(.061,.089,y)
    v[:,2]-=lid*(.0013+.003*ease(-.026,-.053,x))
    jaw = np.exp(-((z-1.621)/.028)**2)*ease(.06,.096,y)
    v[:,2]-=.0045*jaw*ease(.005,.035,abs(x))
    v[:,0]*=1+.051*jaw


def leaves():
    """A socket worn hollow against the base of the arm, with three swept free lips.
    The underside turns back under the growing edge. The tucked wet fold is part
    of the same surface, so no new render pass is needed.
    """
    vertices,triangles,coords = [],[],[]
    for k in range(3):
        # Root to distal lip. The distal edge curls up and back behind the shoulder.
        path = np.array([[.133,.018,1.487],[.179,.048,1.562],
                         [.251,-.042,1.620],[.269,-.174,1.634]])
        path+=np.array([.034*k, .006*k, -.057*k])
        path[-1]+=[.004*k,.021*k,-.027*k]
        path[0]+=[.005*k,-.019*k,-.012*k]
        start = len(vertices)
        length,across = 19,12
        for i,t in enumerate(np.linspace(0.,1.,length)):
            s = 1-t
            q = np.array([s**3,3*s*s*t,3*s*t*t,t**3])@path
            width = (.008+.019*(1-t)+.068*np.sin(np.pi*t)**.72)*(1-.165*k)
            width *= 1+.031*np.sin(32*t+1.72*k)
            for j,theta in enumerate(np.linspace(0,2*np.pi,across,endpoint=False)):
                side = np.cos(theta)
                out = np.sin(theta)
                arch = (1-side*side)*width*.51
                thickness = (.005+.007*np.sin(t*np.pi))*np.sign(out)*abs(out)**.48
                up = (arch+thickness+.002*np.sin(17*side+9*t))
                point = q + np.array([.78,.06,-.61])*side*width+np.array([.61,.18,.78])*up
                point[1] += .020*(side**2)*t + .015*side*(1-t)
                point[2] += .01*np.cos(t*3.6)*side
                vertices.append(point)
                if i:
                    l = (j+1)%across
                    a,b = start+(i-1)*across+j,start+(i-1)*across+l
                    u0,u1 = (i-1)/(length-1),i/(length-1)
                    t0,t1 = j/across,(j+1)/across
                    triangles.extend([(a,b,b+across),(a,b+across,a+across)])
                    coords.extend([[(u0,t0),(u0,t1),(u1,t1)],[(u0,t0),(u1,t1),(u1,t0)]])
        for end in (0,length-1):
            a=start+end*across
            for j in range(1,across-1):
                face = (a,a+j,a+j+1)
                triangles.append(face if end else face[::-1])
                coords.append([(.08,.68),(.10,.71),(.09,.72)])
    uv = np.array(coords)
    uv[:,:,0] = (16+uv[:,:,0]*704)/4096
    uv[:,:,1] = (16+uv[:,:,1]*224)/4096
    v = np.array(vertices)
    return v,np.array(triangles),uv


def attach(chunks):
    v,t,u = leaves()
    s = ease(.005,-.161,v[:,1])*.83
    chunks["head"].append((v,t,u,{"chest":1-s,"parasite":s},"host_parasite"))
