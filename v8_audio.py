"""Offline engine and drivetrain sound bank. Rebuild with python3 v8_audio.py.
The ref/raw directory is a local cache. Only the processed game clips are distributed.
"""
import json,subprocess
from pathlib import Path
import numpy as np
from scipy.io.wavfile import read,write
from scipy.signal import butter,sosfilt,sosfiltfilt
R=32000
audio=Path('DriftRush/audio')
sources=json.loads(Path('ref/engines.json').read_text())
cache=Path('ref/raw')
cache.mkdir(exist_ok=True)
def raw(key,a,b):
    f=cache/(key+'.wav')
    if not f.exists():
        temp=cache/(key+'.mp3')
        subprocess.run(['curl','-fsSL',sources[key]['link'],'-o',str(temp)],check=True)
        subprocess.run(['ffmpeg','-loglevel','error','-i',str(temp),'-ar',str(R),'-ac','1',str(f)],check=True)
    r,w=read(f)
    assert r==R
    return w[round(a*R):round(b*R)].astype(float)/32768
def norm(x):return (x-x.mean())/max(x.std(),1e-7)
def bp(x,lo,hi):
    return sosfiltfilt(butter(3,[lo,hi],fs=R,btype='bandpass',output='sos'),x)
def level(x):
    return norm(x/np.sqrt(1.e-6+sosfiltfilt(butter(1,7,fs=R,output='sos'),x*x).clip(0)))
def tune(key,a,b,root,track):
    # Integrate measured firing order into cycle time. A phase-matched overlap
    # keeps the exhaust pulse continuous when the sample wraps.
    x=raw(key,a,b)
    p=np.arange(len(x))/R
    freq=np.interp(p+a,*np.array(track).T)
    time=np.cumsum(freq/root)
    w=np.interp(np.arange(time[-1]),time,x)
    return level(bp(w,41,10800))
def loop(x,hz):
    fade=min(int(len(x)*.28),int(.19*R))
    n=int((len(x)-fade)*hz/R)
    # Pick the best seam within 3 cycles, checking both waveform and periodicity.
    best=-1e6
    for size in range(int((n-3)*R/hz),len(x)-fade,2):
        a,b=x[:fade],x[size:size+fade]
        quality=np.mean(a*b)/max(1e-5,a.std()*b.std())+.08*np.cos(2*np.pi*size*hz/R)
        if quality>best:best=quality;count=size
    angle=np.linspace(0,np.pi/2,fade)
    out=x[:count].copy()
    out[:fade]=x[:fade]*np.sin(angle)**2+x[count:count+fade]*np.cos(angle)**2
    return out
def print_stem(name,x,hz=0,level=.245):
    x=norm(x)
    x=.83*x+.17*norm(np.tanh(x*1.18))
    if hz:x=loop(x,hz)
    else:
        n=min(len(x)//4,1200)
        x[:110]*=np.linspace(0,1,110)
        x[-n:]*=np.linspace(1,0,n)**2
    x=np.tanh(level*norm(x))
    write(audio/(name+'.wav'),R,np.int16(x*31900))
    imp=audio/(name+'.wav.import')
    if not imp.exists():
        data=(audio/('idle.wav.import' if hz else 'shift.wav.import')).read_text()
        imp.write_text('[remap]\nimporter="wav"\ntype="AudioStreamWAV"\n\n[params]'+data.split('[params]')[1].replace('compress/mode=2','compress/mode=0'))
    else:
        imp.write_text(imp.read_text().replace('compress/mode=2','compress/mode=0'))
def lobe(x,f,g):
    return norm(bp(x,f,g))
def combine(*parts):
    a=np.zeros(max(round(t*R)+len(x) for t,x,g in parts))
    for t,x,g in parts:
        y=norm(x)
        n=min(len(x)//4,320)
        y[:n]*=np.linspace(0,1,n)
        y[-n:]*=np.linspace(1,0,n)
        i=round(t*R)
        a[i:i+len(x)]+=y*g
    return a
idle=raw('engine-rev0',.018,.963)
print_stem('idle',lobe(idle,43,3400)+.38*lobe(idle,110,650),61, .235)
bass=tune('car-revving0',.29,1.29,102,[(.3,117),(.55,128),(.8,136),(1.05,155),(1.29,168)])
print_stem('bass',bass+.32*lobe(bass,86,260)+.32*lobe(bass,600,2600),102)
f=tune('ferrari0',.054,.84,144,[(.05,132),(.145,147),(.25,149),(.35,146),(.45,139),(.55,137),(.65,127),(.75,119),(.85,114)])
print_stem('mid',f+.29*lobe(f,75,198)+.17*lobe(f,280,790),144)
hi=tune('race-car6',1.64,5.91,236,[(1.55,207),(1.8,212),(2.05,217),(2.3,222),(2.55,225),(2.8,229),(3.05,229),(3.55,230),(3.8,232),(4.05,236),(4.3,242),(4.55,251),(4.8,259),(5.05,266),(5.30,279),(5.55,285),(5.8,296)])
print_stem('top',hi+.26*lobe(hi,95,325)+.18*lobe(hi,715,3600),236)
intake=tune('car-revving0',2.14,4.16,214,[(2.1,215),(2.3,219),(2.55,223),(2.8,222),(3.05,231),(3.3,239),(3.55,245),(3.8,258),(4.05,265),(4.2,273)])
print_stem('power',lobe(intake,280,5400)+.39*lobe(intake,96,298),214)
print_stem('motor',lobe(idle,42,156)+.4*lobe(idle,142,440),61)
print_stem('rev',bp(raw('gear-shift1',.01,.475),45,7600),0,.215)
print_stem('blip',bp(raw('gear-shift3',.098,.703),52,4000),0,.219)
print_stem('lunge',bp(raw('car-revving10',.334,1.149),82,7200),0,.199)
snap=bp(raw('ferrari8',.01,.185),70,5000)
click=bp(raw('gear-shift7',2.24,2.42),290,8700)
print_stem('shift',combine((0,snap,.81),(.029,click,.41)),0,.186)
print_stem('crack',bp(raw('ferrari4',.907,1.158),65,7500),0,.184)
print_stem('upcut',bp(raw('race-car6',1.345,1.778),115,8400),0,.188)
