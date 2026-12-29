"""The cuticle on the packing louse, in metres."""
import numpy as np


def carapace(c,x,y,z,stage):
    from tailor import ramp,dye
    r,g,b=c.copy().T
    rho=abs(x)
    # Ichor under the cuticle. Preserve the pale shell edges and amber tissue.
    wet=ramp(25,62,r-g)*ramp(24,-5,g-b)
    keratin=ramp(101,160,b)*ramp(117,178,g)
    plate=(1-wet)*ramp(10,41,g)*ramp(144,105,g)
    dye(c,wet,np.stack([r*.43+9,g*.39+5,b*.29+6],1))
    dye(c,keratin*.60,[163,130,93])
    # A graphite rub where the pressure of the gland bears down from above.
    head=ramp(.17,.292,y)*ramp(.130,.077,rho)*ramp(.22,.29,z)
    saddle=ramp(-.13,.00,y)*ramp(.304,.210,y)*ramp(.314,.37,z)*ramp(.204,.14,rho)
    dye(c,plate*(.71*saddle+.29*head),np.stack([r*.42+3,g*.62+5,b*.59+9],1))
    if stage>1:
        joints(c,x,y,z,wet,plate,keratin)
    if stage>2:
        back(c,x,y,z,wet,plate,keratin)
    if stage>=4:
        # Wear concentrates to one side of the channel. Break the paired
        # marks above the eyes, cool the underside of the striking pair.
        high=ramp(.289,.339,z)*ramp(.386,.299,y)*ramp(.122,.187,y)*ramp(.132,.084,rho)
        pits=ramp(.43,1.36,np.sin(270*x-129*y)+np.sin(462*z+13*x))
        dye(c,high*(.15+.36*pits+.14*ramp(.0,-.086,x)),[61,40,28])
        blade=ramp(.115,.213,rho)*ramp(.141,.253,y)*keratin
        stria=.055*np.sin(695*z+11*np.cos(87*x))
        dye(c,blade*(.17+stria),[129,96,62])


def joints(c,x,y,z,wet,plate,keratin):
    from tailor import ramp,dye
    # The hollow on either side of the feeding cone.
    nose=ramp(.23,.338,y)*ramp(.126,.044,abs(x))*ramp(.191,.264,z)
    dye(c,nose*wet*.64,[47,21,23])
    lip=ramp(.338,.388,y)*ramp(.12,.081,abs(x))*ramp(.192,.218,z)
    dye(c,lip*keratin*.26,[224,201,148])


def back(c,x,y,z,wet,plate,keratin):
    from tailor import ramp,dye
    # The dorsal pressure field ends in paired, slanting rubs. They face
    # rearwards. The annuli on the leg are from the same chalky horn.
    a=abs(x)
    n=.41*np.sin(x*412+y*379)+.36*np.sin(266*y-21*z)+.15*np.sin(597*z+110*x)
    scutum=ramp(.35,.387,z)*ramp(.164,.126,a)*ramp(.254,.21,y)*ramp(-.025,.04,y)
    dye(c,scutum*plate*.62,[32,29,32])
    front=y-.36*(a-.068)+.004*n
    notch=ramp(.020,.036,a)*ramp(.161,.117,a)
    wear=ramp(.018,.008,abs(front-.213))*notch*ramp(.322,.365,z)
    dye(c,wear*(.74+.22*n),[169,128,76])
    # A hard fascia above each set of eyes, with violet recesses underneath.
    brow=z+.34*(y-.316)+.26*(a-.06)
    face=ramp(.23,.298,y)*ramp(.381,.346,y)*ramp(.119,.096,a)
    dye(c,face*ramp(.009,.001,abs(brow-.331))*(.70+.14*n),[168,116,61])
    dye(c,face*ramp(.33,.31,brow)*ramp(.24,.28,z)*plate*.48,[22,14,24])
    # A broad unmarked centre down the back, with a buff outer flange.
    tail=ramp(.028,-.06,y)*ramp(-.447,-.392,y)*ramp(.304,.35,z)
    band=a+.12*abs(y+.206)+.003*n
    dye(c,tail*plate*.56,[40,27,31])
    dye(c,tail*plate*ramp(.024,.004,abs(band-.12))*(.73+.17*n),[169,119,67])
    dye(c,tail*plate*ramp(.007,.002,abs(band-.093))*.61,[120,81,50])
    # Abraded stripe from the compressed braid on the two raised blocks.
    grain=np.cos(410*(y+.8*a)+1.8*np.sin(147*x))
    dye(c,scutum*notch*ramp(.25,.9,grain)*(.29+.1*n),[147,118,78])


def bands(pixels,stage):
    """Use segment coordinates so mirrored and instanced legs share the joint rings."""
    from tailor import chart,ramp,dye
    import os
    from pathlib import Path
    if stage<2:
        return
    for i,length in enumerate([.058,.30,.27,.25,.17,.20,.27],2):
        data=np.load(Path(os.environ["CREATURE_CACHE"])/f"skitter_{i}.npz")
        uv=data["u"].copy()
        uv[:,:,1]=1-uv[:,:,1]
        for ij,(x,y,z) in chart(data["v"],uv,data["t"],len(pixels)):
            c=pixels[ij].astype('f')
            t=z/length
            r,g,b=c.copy().T
            scuff=.22*np.sin(z*490+15*y)+.24*np.sin(211*x+373*y)+.21*np.sin(279*z-217*x)
            # Bleached annulus at the knee. Colour falls away on the flexor side.
            if i in (3,4,6,7):
                edge=t+.057*np.sin(64*y)+.043*scuff-.086*np.cos(50*x)
                cap=ramp(.010,.032,x)
                horn=ramp(.844,.903,edge)*ramp(1.069,1.009,edge)
                dye(c,horn*cap*(.71+.20*scuff),[194,150,94])
                line=ramp(.04,.005,abs(edge-.749))
                dye(c,(.66+.20*scuff)*line*cap,[206,160,98])
                # The raised dorsal rib is worn through to a lighter amber-brown.
                rib=ramp(.015,.005,abs(y+.002*np.sin(53*z)))*ramp(.024,.046,x)
                dye(c,rib*ramp(.73,.58,t)*(.49+.15*scuff),[146,105,69])
                dye(c,ramp(.142,.059,t)*.40,[24,17,21])
            elif i in (5,8):
                tip=ramp(.67,.87,t)
                dye(c,tip*(.68+.11*scuff),[80,48,25])
                root=ramp(.045,.005,abs(t-.304+.036*np.sin(81*y)+.055*scuff))*ramp(.004,.018,x)
                dye(c,root*.80,[168,127,77])
            pixels[ij]=np.clip(c+.5,0,255).astype(np.uint8)
