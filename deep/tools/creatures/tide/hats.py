"""Fit a replacement crown inside the rider's grip. Coordinates in the head bind pose."""
import numpy as np
from shift import ramp

styles={"1":"knit","2":"scarf","3":"bare","4":"broken","5":"phones",
        "6":"tilted","7":"oil","8":"tin","9":"curled","10":"tin"}


def cut(part,keep):
    ix,inv=np.unique(part["t"][keep],return_inverse=True)
    for k in part.keys()-{"t"}:
        part[k]=part[k][ix]
    part["t"]=inv.reshape(-1,3)


def hats(kit,number,hat,hair,skin,template):
    style=styles[number]
    part=kit.base["skull"]
    v=part["v"]
    x,y,z=v.T.copy()
    # Recess the front lamp and its mounting under the new work cap. The eye
    # cluster is higher and on the positive side, in front of the crown seam.
    lamp=ramp(.102,.122,y)*ramp(1.753,1.769,z)*ramp(1.84,1.827,z)*ramp(.043,.032,abs(x))
    a0,b0,c0=template.T
    lamp_cut=(b0>.104)&(abs(a0)<.036)&(c0>1.76)&(c0<1.835)
    if style=="broken":
        cut(part,~lamp_cut[part["t"]].any(axis=1))
        # Indented empty socket, split mounting hoop and a loop of wire.
        a=np.linspace(0,2*np.pi,18)
        shell=[np.stack([-.005+w*np.cos(a),depth+np.sin(a)*.003,1.795+w*np.sin(a)],1)
               for w,depth in [(.041,.106),(.035,.126),(.031,.129),(.027,.126),(.025,.115),(.001,.113)]]
        kit.strip("head","45352b",0,"head",shell)
        kit.cord("head","head",shell[2],.0027,"886948",0,5,.86,(0,1,0))
        kit.cord("head","head",[(-.04,.118,1.797),(-.026,.137,1.769),(.009,.137,1.766),(.015,.119,1.796)],.003,"342c26",0,5)
        return
    if style in ("tilted","tin"):
        if style=="tilted":
            k=ramp(1.724,1.763,z)*ramp(.057,.008,x)
            v[:,1]-=.034*k
            v[:,2]+=k*(.009+.21*y)
        if number=="10":
            v[:,1]+=.013*ramp(1.752,1.77,z)*ramp(.119,.148,y)
            part["rgb"]*=1-.7*lamp[:,None]
        return
    # Work in the pre-morph skull so a visor bent by one of the fits cannot
    # fall below the cut. Clip the complete lamp, rim, and unoccupied left dome.
    skull_mask=(a0<.012)&(b0>-.09)&(c0>1.742)&(c0<1.881)
    extra=(b0>.110)&(a0<.024)&(c0>1.724)
    cut(part,~(skull_mask|lamp_cut|extra)[part["t"]].any(axis=1))
    # The surviving half wraps round the nape. The other half is occupied by
    # the feeding plate, amber buds and the buckled lip of the rider.
    a=np.linspace(-.60,4.02,30)
    front=np.cos(a)
    side=np.sin(a)
    size={"oil":1.095,"knit":1.055,"scarf":1.021,"bare":.934,"phones":1.035,"curled":1.041}[style]
    fabric={"bare":skin,"oil":"b09861","scarf":"934836","knit":"776c59"}.get(style,hair)
    r=.101*size
    z0=1.752 if style!="bare" else 1.741
    edge=ramp(.02,-.56,a)
    def ring(w,h,fold=0,lean=0):
        wrinkle=.002*np.cos(8*a-35*h)+.002*np.sin(11*a+13*h)
        R=(r*w+wrinkle*(.16 if style=="bare" else 1.))*(1-.36*edge)
        return np.stack([-R*side+lean,.001+1.14*R*front,z0+h-.009*(1-front)*w+fold-.005*edge],1)
    rings=[ring(.55,-.033),ring(.79,-.023),ring(.90,-.012),ring(1,.004)]
    for b in np.linspace(.20,1.53,7):
        lift=.123 if style=="knit" else .116
        rings.append(ring(np.cos(b),lift*np.sin(b),lean=(-.029 if style=="knit" else -.009)*np.sin(b)))
    kit.strip("head",fabric,6 if style!="bare" else 0,"head",rings)
    crown=kit.parts["head"][-1]
    crown["rgb"]*=1-.53*ramp(1.763,1.721,crown["v"][:,2])[:,None]
    # A pressure crease follows the edge under the rider and covers the cut
    # between the interrupted fabric and the hard growth.
    rim=np.array(rings)[:,3,:]
    kit.cord("head","head",rim,[.007,.009,.009,.007,.010,.012,.015,.013,.012,.008,.004],"502526",0,6,.87)
    kit.cord("head","head",[(-.004,.104,1.76),(.007,.108,1.787),(.019,.1,1.815),(.032,.085,1.831)],[.004,.008,.013,.004],"693a29",0,7,.7)
    if style=="bare":
        # Shade the short shaved stubble, keeping a high receded hairline.
        a0=crown
        q=a0["v"]
        t=ramp(1.764,1.806,q[:,2]-.13*q[:,1])
        a0["rgb"]*=(1-t[:,None]*[.47,.48,.43])*[.59,.51,.46]
        return
    if style=="oil":
        # An oval sou'wester, stiff at the front and trailing over the neck.
        brim=[]
        for w,h in [(1,.022),(1.25,.016),(1.43,0),(1.46,-.006),(1.40,-.010),(1.03,.003)]:
            fall=(w-1)*(.096*(front-.28)+.031*np.sin(3*a+.9))
            brim.append(ring(w,h,fall))
        kit.strip("head","a88950",0,"head",brim)
        kit.cord("head","head",brim[3],.005,"584632",0,5,.84,(0,0,1))
        kit.cord("head","head",[(-.098,.036,1.767),(-.118,.033,1.71),(-.107,-.01,1.631),(-.112,-.054,1.575)],[.051,.060,.051,.033],"8b7853",6,7,.25,(-1,0,0))
    if style in ("knit","scarf"):
        folds=[]
        for h,w in [(-.014,.96),(-.012,1.03),(.003,1.09),(.012,1.075),(.028,1.10),(.038,1.02),(.040,.98)]:
            folds.append(ring(w,h,.009*np.sin(2*a+h*19) if style=="scarf" else .006*np.sin(2*a)))
        kit.strip("head","884539" if style=="scarf" else "69594c",7,"head",folds)
        if style=="scarf":
            uv=kit.parts["head"][-1]["uv"]
            uv[:,0]=uv[0,0]+.18*(uv[:,0]-uv[0,0])
        kit.cord("head","head",folds[3],.0027,"b79c7b",4,4,.65,(0,0,1))
        if style=="scarf":
            for s in (-1,1):
                kit.cord("head","head",[(-.101,-.041,1.747),(-.132,-.073,1.71),(-.139+s*.017,-.094,1.661),(-.147+s*.042,-.124,1.586+s*.027)],[.017,.031,.022,.006],"c56140",5,6,.32)
    if style=="phones":
        kit.cord("head","head",[(-.118,.003,1.718),(-.13,.002,1.806),(-.093,.003,1.858),(-.037,.001,1.886),(.028,-.013,1.88)],.014,"534b3c",0,6,.56,(1,0,0))
        for x,width,hue in [(-.114,.063,"413c37"),(-.138,.053,"af762d"),(-.152,.033,"a6783b")]:
            kit.bar("head","head",(x,.005,1.702),(width*.78,.014,width),.022,hue,5,-1.57,.21)
