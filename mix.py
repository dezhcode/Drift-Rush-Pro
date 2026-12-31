"""Bake dry 32 kHz mono stems. Run after sound.py. Source takes are in ref/takes."""
from pathlib import Path
import numpy as np
from scipy.io.wavfile import read,write
from scipy.signal import butter,sosfilt,resample_poly
R=32000
D=Path('DriftRush/audio')
rng=np.random.default_rng(7)
def take(k):
    r,x=read('ref/takes/'+k+'.wav' if k in ('forest','stadium') else D/(k+'.wav'))
    x=x.astype(float)/32768
    return resample_poly(x.mean(1) if x.ndim>1 else x,R,r)
def bp(x,a,b):
    return sosfilt(butter(3,[a,b],btype='bandpass',fs=R,output='sos'),x)
def norm(x):return (x-x.mean())/max(x.std(),1e-5)
def save(k,x,loop=True,level=.198):
    x=x.copy()
    if loop:
        n=int(R*.18);m=np.sin(np.linspace(0,np.pi/2,n))**2
        x[:n]=x[:n]*m+x[-n:]*(1-m);x=x[:-n]
    else:
        x[:48]*=np.linspace(0,1,48)
        x[-640:]*=np.linspace(1,0,640)
    x=np.tanh(norm(x)*level)
    write(D/(k+'.wav'),R,(x*31600).astype('int16'))
    imp=D/(k+'.wav.import')
    if not imp.exists():
        src=(D/('idle.wav.import' if loop else 'shift.wav.import')).read_text()
        imp.write_text('[remap]\nimporter="wav"\ntype="AudioStreamWAV"\n\n[params]'+src.split('[params]')[1].replace('compress/mode=2','compress/mode=0'))
def time(n):return np.arange(int(n*R))/R
def noise(t,a,b):return norm(bp(rng.normal(size=len(t)),a,b))
def tone(t,hz):return np.sin(2*np.pi*t*hz)
t=time(2.18)
save('whine',tone(t,1030)+.32*tone(t,2060)+.15*noise(t,790,2240))
save('rub',noise(t,190,1280)*(.7+.21*tone(t,18))+.23*noise(t,2120,4850))
save('scream',noise(t,1500,5400)*.45+tone(t+.00021*tone(t,7),1230)*.55+noise(t,789,1280)*.74)
save('hill',noise(t,125,660)+.22*noise(t,800,2650))
save('birds',bp(take('forest')[R:9*R],410,9850))
save('stand',bp(take('stadium')[R:6*R],165,9000))
t=time(.38)
save('pop',sum(np.exp(-np.maximum(0,t-s)*42)*(t>s)*a*(noise(t,115,3350)+1.3*tone(t,124)) for s,a in [(.005,1),(.086,.47),(.174,.23)]),False,.15)
save('bite',(tone(t,880-570*t)+noise(t,220,1170))*np.exp(-t*19),False,.12)
t=time(.53)
save('passby',(noise(t,222,1290)+.46*noise(t,1730,5900))*np.exp(-((t-.22)/.119)**2),False)
save('blast',(noise(t,45,360)+.63*noise(t,510,6600)+tone(t,149-97*t))*np.exp(-t*6.8),False,.216)
