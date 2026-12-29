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


def joints(c,x,y,z,wet,plate,keratin):
    pass


def back(c,x,y,z,wet,plate,keratin):
    pass
