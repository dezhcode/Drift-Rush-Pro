"""Visual-only bridge approaches. World/plan positions match the unchanged route.

The 22-degree orthographic bake compensates for projected height exactly as
structures.py does for the deck. Ramps ease down into the existing straight
road; no new collision or drive path is introduced.
"""
from math import sin, cos, radians


def approach_faces(idx, desc, length=190.0):
    if idx not in (8, 9):
        return []
    a, cy, h = desc['angle'], 8192*idx+desc['y'], desc['half']
    z_top, span = 113., 476.
    out = []
    def at(t,u,z):
        return (480+sin(a)*t+cos(a)*u,
                cy+cos(a)*t-sin(a)*u-(z-6)*sin(radians(22)), z)
    def row(sign,f):
        # Smooth endpoints remove the abrupt shadow and visible slab step.
        ease=f*f*(3.-2.*f)
        z=z_top+(6.06-z_top)*ease
        w=(h-5.50)+(133*1.155-(h-5.50))*ease
        # Travel along the same road centre; the stripe lines meet existing paint.
        stripe=(h-22.)+(136*1.155-(h-22.))*ease
        return sign*(span+length*f), z, w, stripe
    for sign in (-1,1):
        for k in range(10):
            t0,z0,w0,s0=row(sign,k/10); t1,z1,w1,s1=row(sign,(k+1)/10)
            face=[at(t0,-w0,z0),at(t0,w0,z0),at(t1,w1,z1),at(t1,-w1,z1)]
            out.append((face[::sign],'road'))
            for side in (-1,1):
                # Painted road edge, aligned with the deck pinstripe and ground road.
                a0,b0=sorted((side*(s0-3.0),side*(s0+3.0)))
                a1,b1=sorted((side*(s1-3.45),side*(s1+3.45)))
                out.append(([at(t0,a0,z0+.61),at(t0,b0,z0+.61),at(t1,b1,z1+.61),at(t1,a1,z1+.61)][::sign],'paint'))
                # Fill the slender visible approach side, but taper exactly to ground.
                e0,e1=side*w0,side*w1
                out.append(([at(t0,e0,5.9),at(t0,e0,z0),at(t1,e1,z1),at(t1,e1,5.9)][::(sign*side)],'edge'))
    return out
