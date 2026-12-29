"""Each piece bends about old joint axes. Coordinates in metres, Blender +Y forward."""
import numpy as np
from surface import surface, tube, bulb
X,Y,Z = np.eye(3)
sides = [(1,"_r"),(-1,"_l")]


def chain(a,b,axis,y0,y1):
    def weights(p):
        k = np.clip((p[:,axis]-y0)/(y1-y0),0,1)
        k = k*k*(3-2*k)
        return {a:1-k,b:k}
    return weights


def ridge(p,r,mat,bone,group,guide=X,n=12,m=12,**kw):
    return tube(p,r,mat,bone,n,m,guide,group=group,**kw)
