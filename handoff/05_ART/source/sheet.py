"""sheet.py OUT.png [--bg #hex] [--h 300] [--cols 6] img1 img2 ...   contact sheet with labels, for checking your own work"""
import sys, os
from PIL import Image, ImageDraw
a=sys.argv[1:]; out=a.pop(0); bg='#6a6f8f'; h=300; cols=6; f=[]
while a:
    x=a.pop(0)
    if x=='--bg': bg=a.pop(0)
    elif x=='--h': h=int(a.pop(0))
    elif x=='--cols': cols=int(a.pop(0))
    else: f.append(x)
ims=[]
for p in f:
    i=Image.open(p).convert('RGBA'); w=max(1,round(i.width*h/i.height)); ims.append((os.path.basename(p),i.resize((w,h),Image.LANCZOS)))
rows=[ims[i:i+cols] for i in range(0,len(ims),cols)]; W=max(sum(i.width+12 for _,i in r)+12 for r in rows); H=len(rows)*(h+26)+12
S=Image.new('RGB',(W,H),bg); d=ImageDraw.Draw(S); y=12
for r in rows:
    x=12
    for n,i in r: S.paste(i,(x,y),i); d.text((x,y+h+2),n[:40],fill='white'); x+=i.width+12
    y+=h+26
S.save(out); print(out,S.size)
