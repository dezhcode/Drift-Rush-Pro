"""Composite freshly rendered geometry back into the existing map plates.
Only the bridge neighborhoods are replaced, so every pixel outside the crop
is byte-identical to the previous terrain plate. Feather 32 pixels at crop
borders to prevent sampling noise discontinuities, not at the bridge itself.
"""
from pathlib import Path
import argparse,json
from PIL import Image
import numpy as np

p=argparse.ArgumentParser();p.add_argument('source_dir',type=Path);p.add_argument('crop_dir',type=Path);p.add_argument('out_dir',type=Path);p.add_argument('--indices',nargs='+',type=int,default=[3,8,9]);args=p.parse_args()
args.out_dir.mkdir(parents=True,exist_ok=True)
for i in args.indices:
    old=Image.open(args.source_dir/f'valley{i}.png').convert('RGB')
    roi=json.loads((args.crop_dir/f'bridge{i}.json').read_text()); x0,y0,x1,y1=roi
    new=Image.open(args.crop_dir/f'bridge{i}.png').convert('RGB')
    assert new.size==(x1-x0,y1-y0),(i,new.size,roi)
    y,x=np.mgrid[:new.height,:new.width]; mask=np.ones((new.height,new.width),dtype=np.float32)
    for distance,edge in [(x,x0>0),(new.width-1-x,x1<old.width),(y,y0>0),(new.height-1-y,y1<old.height)]:
        if edge:
            t=np.clip(distance/32.,0.,1.);mask*=t*t*(3.-2.*t)
    crop=Image.composite(new,old.crop(tuple(roi)),Image.fromarray(np.round(mask*255).astype('uint8'),'L'))
    old.paste(crop,(x0,y0));old.save(args.out_dir/f'valley{i}.png',compress_level=6)
    print(i,old.size,roi)
