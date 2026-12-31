"""Air wash, turbine spool, dump valve and dog clutch, generated locally."""
import numpy as np
from scipy.signal import butter,sosfilt
from scipy.io.wavfile import write
from pathlib import Path
import re
r=32000
rng=np.random.default_rng(744)
def time(d):return np.arange(int(d*r))/r
def n(t,lo,hi):
    y=sosfilt(butter(3,[lo,hi],fs=r,btype='bandpass',output='sos'),rng.normal(size=t.size))
    return y/y.std()
def save(name,y,loop=False):
    if loop:
        L=5600
        a=np.linspace(0,np.pi/2,L)
        y[:L]=y[:L]*np.sin(a)+y[-L:]*np.cos(a)
        y=y[:-L]
    else:y[-850:]*=np.linspace(1,0,850);y[:80]*=np.linspace(0,1,80)
    root=Path('DriftRush/audio')
    write(str(root/(name+'.wav')),r,np.int16(np.clip(y*26000/max(abs(y)),-32000,32000)))
    base=(root/('motor.wav.import' if loop else 'impact.wav.import')).read_text().split('[params]')[1]
    (root/(name+'.wav.import')).write_text('[remap]\n\nimporter="wav"\ntype="AudioStreamWAV"\n\n[params]'+base)
t=time(3.1)
save('air',(n(t,80,540)+.37*n(t,660,2700))*(.9+.08*np.sin(t*7)+.035*np.cos(t*18)),True)
t=time(2.4)
save('spool',.41*n(t,1120,1880)+.29*np.sin(t*6100+.8*np.sin(20*t))+.17*np.sin(t*11810)+.075*n(t,2600,7400),True)
t=time(.61)
save('valve',(1-np.exp(-66*t))*np.exp(-6*t)*(.83*n(t,2300,8900)+.49*n(t,780,1800)+.21*np.sin(6900*t-3300*t**2))*(1+.34*np.sin(t*77)))
t=time(.22)
save('shift',np.exp(-32*t)*(.76*n(t,255,1580)+np.sin(t*675-620*t*t))+(t>.055)*np.exp(-41*(t-.055))*(n(t,630,3300)*.62+np.sin(t*1270)))
