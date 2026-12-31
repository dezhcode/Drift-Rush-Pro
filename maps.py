"""Procedural texture sources for the circuit. Generate before baking in Blender."""
import numpy as np
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree
import os,struct,zlib
os.makedirs('maps',exist_ok=True)
R=np.random.default_rng(3907)
def write(name,a):
    a=(np.clip(a,0,1)*255+.5).astype('uint8')
    h,w=a.shape[:2]
    chunk=lambda k,d:struct.pack('>I',len(d))+k+d+struct.pack('>I',zlib.crc32(k+d))
    with open(name+'.png','wb') as f:
        f.write(b'\211PNG\r\n\032\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,0 if a.ndim==2 else 2,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(b'\x00'+r.tobytes() for r in a[::-1])))+chunk(b'IEND',b''))
N=512
y,x=np.mgrid[:N,:N].astype('float32')/N
def noise(freq,stretch=1):
    n=max(2,int(freq*stretch))
    return map_coordinates(R.normal(size=(freq,n)),(y*freq,x*n),mode='grid-wrap',order=3)
def normal(h,amount):
    dx,dy=[(np.roll(h,-1,a)-np.roll(h,1,a))*amount for a in (1,0)]
    v=np.stack([-dx,-dy,np.ones_like(dx)],2)
    return .5+.5*v/np.linalg.norm(v,axis=2,keepdims=True)
# 1. Aggregate at three scales and slowly varying oil/dust wear.
stone=R.normal(size=x.shape)
asphalt=.46+noise(4)*.061+noise(22)*.046+noise(71)*.041+noise(118)*.039+stone*.114+np.maximum(stone-1.68,0)*.22
write('maps/Pavement',asphalt)
write('maps/Aggregate',normal(asphalt,.64))
# 2. Warped Voronoi fissures and raised fractured lips.
def fracture(n):
    pts=np.stack(((x+noise(7)*.011+noise(32)*.0027)%1,(y+noise(6)*.013+noise(36)*.0029)%1),axis=2)
    d=cKDTree(R.random((n,2)),boxsize=1).query(pts,k=2)[0]
    return (d[:,:,1]-d[:,:,0])*N
d=fracture(25)
z=1-np.exp(-d*.26)+.2*np.exp(-((d-6)/2)**2)-.32*np.exp(-fracture(140)*.45)+.06*noise(47)+.015*stone
write('maps/Granite_normal',normal(z,2.85))
write('maps/Granite_cavity',np.clip(.32+.65*z,.21,1.0))
