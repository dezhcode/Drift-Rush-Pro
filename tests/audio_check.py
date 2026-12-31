"""Check a movie.gd capture and matching log. ffmpeg and NumPy required."""
import sys,subprocess,numpy as np
from pathlib import Path
src=Path(sys.argv[1])
rows=np.array([[int(n) for n in s.split()[1:]] for s in src.with_suffix('.log').read_text().splitlines() if s.startswith('drive ')])
x=np.frombuffer(subprocess.check_output(['ffmpeg','-v','error','-i',str(src),'-vn','-f','f32le','-ac','2','-ar','48000','-']),dtype='<f4').reshape((-1,2))
assert 16.1<=len(x)/48000<=16.3
assert np.max(abs(x))<.995
assert np.isfinite(x).all() and np.std(x)>.019
for level in [1,24]:
 a=rows[rows[:,1]==level]
 shifts=np.where(np.diff(a[:,2])==1)[0]+1
 blips=np.where(np.diff(a[:,2])==-1)[0]+1
 drops=[int(a[j,4]-min(a[j+1:j+3,4])) for j in shifts if j+1<len(a)]
 print('Stage',level,'gears',sorted(set(a[:,2].tolist())),'upshift drops',drops,'downshifts',len(blips))
 assert len(shifts)>=2 and len(blips)>=1 and max(drops)>1200
 assert min(a[shifts,5])<20
 assert a[:,4].max()<=8100 and min(a[:,2])==1
 assert not (np.diff(a[shifts,0])<17).any()
assert np.max(rows[:,2])==6
for start in [1,4,7,10,12,14]:
 y=x[48000*start:48000*(start+2)].mean(axis=1)
 spec=abs(np.fft.rfft(y*np.hanning(len(y))))**2
 print('at',start,'s','rms',round(20*np.log10(y.std()),1),'low band',round(100*spec[110:420].sum()/spec.sum(),1),'%')
 assert y.std()>.01
print('AUDIO PASS')
