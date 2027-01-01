"""Regenerate the added Season 01 stage previews from actual terrain textures."""
from pathlib import Path
import ast,json
from PIL import Image,ImageEnhance
p=Path('DriftRush/campaign.gd').read_text()
routes=ast.literal_eval(p.split('const ROUTES = ')[1].split('const NAMES')[0])
mods=json.loads(Path('DriftRush/route.json').read_text())
out=Path('DriftRush/art/courses')
for i,parts in enumerate(routes[60:],60):
    sec=parts[0]; mod=mods[sec]
    im=Image.open(f'DriftRush/art/valley{sec}.png').convert('RGB'); w,h=im.size
    t=mod['turns'][(i*7+i//6)%len(mod['turns'])]
    x,y=mod['road'][round(t['first']+.49*(t['last']-t['first']))]
    cx=(x-mod['center']+2304)/4608*w; cy=(1-y/8192)*h
    bw=860+(i%3)*80; bh=bw/2
    x0=max(0,min(w-bw,cx-bw/2)); y0=max(0,min(h-bh,cy-bh/2))
    card=im.crop(tuple(round(v) for v in (x0,y0,x0+bw,y0+bh))).resize((320,160),Image.Resampling.LANCZOS)
    ImageEnhance.Contrast(card).enhance(1.05).save(out/f'{i+1:02d}.png',optimize=True)
