"""Rebuild edited gameplay stems from the freely downloadable ElevenLabs SFX library.
The game's pause screen and credits carry attribution. The original, unprocessed clips are not distributed."""
import numpy as np,subprocess
from scipy.signal import butter,sosfilt
from scipy.io.wavfile import read,write
from pathlib import Path
import json
rate=32000
def clip(source,name,lo,hi,loop=.12,hp=48,lp=10200):
    folder=Path("ref")
    path=folder/(source+'.wav')
    if not path.is_file():
        f=folder/(source+'.mp3')
        subprocess.run(['curl','-fsSL',json.loads((folder/'sounds.json').read_text())[source]['link'],'-o',str(f)],check=True)
        subprocess.run(['ffmpeg','-loglevel','error','-i',str(f),'-ac','1','-ar',str(rate),str(path)],check=True)
    r,x=read(path);assert r==rate
    x=x[int(rate*lo):int(rate*hi)].astype(float)
    if name=="motor":
        # Flatten the falling fundamental of the recorded rev tail before looping it.
        anchor=np.array([191,185,180,175,173,170,165,161,158,155,150,146,143,140,135,130,125,120,115,110,105])
        curve=np.interp(np.arange(len(x))/r,np.arange(len(anchor))*.1,anchor)
        clock=np.cumsum(curve/160)
        x=np.interp(np.arange(clock[-1]),clock,x)
    x=sosfilt(butter(3,[hp,lp],fs=r,btype='bandpass',output='sos'),x)
    x=np.tanh(.55*x/max(1,np.std(x)))
    if loop:
        n=int(rate*loop);w=np.linspace(0,np.pi/2,n)
        x[:n]=np.sin(w)*x[:n]+np.cos(w)*x[-n:]
        x=x[:-n]
    else:
        n=int(rate*.055);x[:n]*=np.linspace(0,1,n);x[-n:]*=np.linspace(1,0,n)
    write('DriftRush/audio/'+name+'.wav',rate,np.int16(x*29000/np.max(abs(x))))
clip('engine-rev2','idle',7.4,9.3,.22,52,3600)
clip('engine-rev2','motor',3.60,5.34,.235,45,5900)
clip('engine-rev2','rev',.17,2.38,0,45,7900)
clip('car-driving0','power',4.59,5.60,.14,58,7700)
clip('car-driving1','slide',.26,1.39,.16,605,8800)
