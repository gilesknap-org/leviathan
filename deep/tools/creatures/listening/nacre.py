"""Polished nacre, growing margins and root-fed light for the warden."""
import numpy as np
from numpy import sin, cos, pi, exp
from PIL import Image
from paint import noise, mix, ramp


def normals(p, height):
    dy, dx = np.gradient(height)
    n = p["normal"]/127.5-1
    n[:,:,:2] *= .21
    n[:,:,0] -= dx
    n[:,:,1] += dy
    p["normal"] = 127.5*(1+n/np.linalg.norm(n,axis=2,keepdims=True))


def channels(u, v, phase):
    # All three orders follow one distorted field so the junctions stay joined.
    x = u+.045*sin(v*8+phase)+.023*sin(13*v+phase+u*5)+.006*sin(42*v+u*6)
    veins = np.zeros_like(u)
    for i in range(-2,3):
        y = i*(.107+.38*v-.073*v*v)
        y += .026*sin(8*v+phase+4*i)
        d = abs(x-y)
        root = exp(-(d/(.035-.017*v))**2)
        for j in (-1,1):
            start = .24+.09*cos(phase+5*i+2*j)
            t = (v-start).clip(0,1)
            limb = y+j*(t*(.60-.37*t)+.017*sin(16*t+i)*ramp(0,.14,t))
            side = .82*exp(-((x-limb)/(.021-.007*v))**2)*ramp(0,.03,t)
            tip = (t-.26-.07*sin(phase+i*j)).clip(0,1)
            fork = limb-j*(.50*tip+.011*sin(tip*24))
            minor = .57*exp(-((x-fork)/.012)**2)*ramp(0,.03,tip)
            root = np.maximum(root,np.maximum(side,minor))
        veins = np.maximum(veins,root)
    return veins*ramp(.98,.76,v)*ramp(.98,.88,abs(u))


def coat(piece, p, w, h):
    u,v = np.meshgrid(np.linspace(-1,1,w,dtype="f"),np.linspace(0,1,h,dtype="f"))
    def field(i):
        return np.asarray(Image.fromarray(piece["points"][:,:,i].astype("f")).resize((w,h)))
    x,y,z = [field(i) for i in range(3)]
    mat = piece["finish"]
    seed = piece.get("seed",1.)
    phase = 1.31*seed
    old = piece.get("old",False)
    grain = noise(62*x+77*y,61*z-48*y)
    cloud = noise(8*x+12*y,8*z-6*y)
    grit = noise(195*x+221*y,226*z-172*y)
    tone = .47+.19*v+.047*cloud+.022*grain+.018*grit
    glow = .005+.012*ramp(.85,1,v)
    rough = 120+14*grain+8*grit
    wet = .08+.05*cloud
    p["living"][:] = [21,19,54]
    if mat in ("pearl","filed","lining"):
        edge = np.maximum(abs(u),v**1.8)
        lv = channels(u,v,phase+.32*cloud)
        # Shelves end in a narrow chalk lip. Interrupted increments vary in
        # width, eroded furthest on the oldest, outer tier of the shield.
        q = v*(1+.30*u*u)+.085*u*u+.013*cloud+.003*grain
        q = q*(7.5+.8*cos(phase))+.21*sin(8*q+phase)
        arc = q-np.floor(q)
        lip = exp(-((arc-.885)/.074)**2)
        line = exp(-((arc-.972)/.035)**2)+.8*exp(-(arc/.05)**2)
        steps = (ramp(.0,.82,arc)*ramp(.986,.88,arc)-.5)*ramp(0,.23,v)
        ripple = cos(q*25+.28*grain)
        shell = ramp(.01,.77,v+.058*cloud+.017*grain)
        tone = .26+.43*shell+.046*cloud+.027*grain+.013*grit+.028*sin(phase)
        base = mix(np.array([54,73,92]),[211,196,169],tone)
        base += (.058*lip-.20*line+.072*steps+.013*ripple)[...,None]*180
        base = mix(base,[106,144,147],lv*.51)
        base = mix(base,[151,183,188],ramp(.85,1,edge)*.67)
        # Low relief changes the reflected colour and tightness of the
        # highlight as the camera turns across overlapping lamellae.
        glaze = .5+.5*sin(q*6+3*cloud+u*6)
        base += glaze[...,None]*[-9,3,12]+(1-glaze[...,None])*[8,1,1]
        rough = 108-48*glaze+36*line+14*grain+7*grit
        wet = .11+.21*glaze-.08*line
        height = .74*steps+.14*lip-.16*line+.046*ripple+.38*lv+.06*grain+.014*grit
        stain = ramp(.44,1.36,cloud-.37*grain+.23*grit)*ramp(.57,.90,edge)
        mark = ramp(1.07,1.88,noise(33*u-71*v,5*v+phase)+.24*grit)
        mark *= ramp(.38,.88,v)*ramp(.02,.63,grain+.64*cloud)
        if old:
            base = mix(base,[66,87,63],.69*stain)
            base = mix(base,[231,220,193],.78*mark)
            rough += 29*stain
            height -= .38*mark
        chip = ramp(.945,1.,edge+.044*grain+.018*grit)
        base = mix(base,[230,213,179],chip*.7)
        height -= .56*chip
        # Use the original palette and linear radiances, including the cool
        # lining. The original UV2 pass provides the moving surge.
        glow = .045*ramp(.84,1.,edge)+.05*ramp(.40,0,v)+.10*lv*ramp(.95,.1,v)
        if mat=="lining":
            base *= [.72,.81,.88]
            glow = .021+.15*lv*ramp(1.15,.1,v)+.045*ramp(.8,1.,edge)
        if mat=="filed":
            cuts = np.mod((x+.36*y)/.015+grit*.029,1.)
            # The contact face turns under the plate. Wear reaches up the
            # bevel where the stripes can still be seen from eye level.
            ground = ramp(.843,.786,z+.004*grain)
            base = mix(base,[77,65,56],ramp(.87,.838,z)*.63)
            base = mix(base,mix(np.array([42,35,34]),[237,221,181],ramp(.41,.55,cuts)),ground)
            rough += ground*52
            glow *= 1-ground*.87
            height += ground*(cuts-.5)*.35
    elif mat in ("shoe","greave"):
        ridge = (.5+.5*cos(pi*(u*6+.22*sin(v*4)+.035*grain)))**4
        grainline = noise(56*u+grain*.31,6*v)
        wear = ramp(.52,.97,v+.12*grain+.04*grit)
        if mat=="greave":
            wear *= .14
            tone += .13
        score = ramp(.75,1.61,grainline+.21*grit)
        base = mix(np.array([54,69,81]),[207,193,162],tone+.29*ridge+.075*grainline)
        base = mix(base,[67,54,49],wear*.83)
        base = mix(base,[233,210,159],score*wear)
        rough += wear*54
        height = 1.65*ridge+.16*grainline-.59*score*wear+.08*grit
    else:
        if mat=="tendon":
            tone *= .80
        if mat=="bead":
            tone += .08+.09*grain
            glow = .019+.006*grain
        base = mix(np.array([50,55,68]),[222,209,182],tone)
        height = .067*grain+.048*grit
    normals(p,height)
    p["albedo"] = base*(.63+.37*p["orm"][:,:,:1]/255)
    p["orm"][:,:,1] = np.clip(rough,46,210)
    p["living"][:,:,1] = np.clip(255*wet,0,139)
    tint = [.045,.42,.89] if mat=="lining" else [.1,.70,.95]
    linear = np.maximum(glow[...,None]*tint,0)
    p["emit"] = 255*np.where(linear<.0031308,linear*12.92,1.055*linear**(1/2.4)-.055)
