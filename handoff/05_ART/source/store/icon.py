"""Painted backgrounds for the three icons and the comparison sheet. Run ../store_art.py icon_hero icon_slurp icon_squeeze first.  python3 icon.py"""
import os,math,sys; import numpy as np
from PIL import Image,ImageDraw,ImageFilter,ImageFont,ImageEnhance
from cut import src,HERE,PACK
O=PACK+'07_APP_STORE/'; Z=1024
def hx(h): return np.array([int(h[i:i+2],16) for i in(1,3,5)],float)
def bg(stops,ray,rays=14,ra=.20,c=(.5,.46),ph=0):
    y,x=np.mgrid[0:Z*2,0:Z*2]/(Z*2.); dx,dy=x-c[0],y-c[1]; r=np.hypot(dx,dy)/.78; a=np.arctan2(dy,dx)+ph; out=np.zeros((Z*2,Z*2,3))
    for (r0,c0),(r1,c1) in zip(stops,stops[1:]): m=(r>=r0)&(r<=r1); t=((r-r0)/(r1-r0))[...,None]; out=np.where(m[...,None],hx(c0)*(1-t)+hx(c1)*t,out)
    out=np.where((r>stops[-1][0])[...,None],hx(stops[-1][1]),out); w=np.clip(np.sin(a*rays)*9+.5,0,1)[...,None]*ra*np.clip(1.15-r,0,1)[...,None]; out=out*(1-w)+hx(ray)*w
    return Image.fromarray(out.clip(0,255).astype('uint8')).resize((Z,Z),Image.LANCZOS).convert('RGBA')
def put(b,im,glow,ga=.8,gr=46,sh=True):
    a=im.getchannel('A'); g=Image.new('RGBA',b.size,glow); g.putalpha(a.filter(ImageFilter.GaussianBlur(gr)).point(lambda v:int(v*ga))); b.alpha_composite(g)
    e=Image.fromarray((np.asarray(a.filter(ImageFilter.GaussianBlur(5)),float)*1.9).clip(0,255).astype('uint8')); d=Image.new('RGBA',b.size,sh or '#000000'); d.putalpha(e); 
    if sh: b.alpha_composite(d)
    b.alpha_composite(im); return b
def fin(b,n): b.convert('RGB').save(O+n,optimize=True); print(n)
h=src('icon_hero').resize((Z,Z),Image.LANCZOS); fin(put(bg([(0,'#a878ff'),(.45,'#7a3ff0'),(1,'#3c149c')],'#d9b8ff',rays=11,ra=.28),h,'#ffd86a',.55,60,'#5a1a08'),'icon-1024.png')
s=src('icon_slurp').resize((Z,Z),Image.LANCZOS); fin(put(bg([(0,'#ff9a3a'),(.5,'#f4452a'),(1,'#b4101e')],'#ffd05a',rays=11,ra=.34,ph=.2),s,'#ffe08a',.45,50,'#5a1420'),'icon-b-1024.png')
q=src('icon_squeeze').resize((Z,Z),Image.LANCZOS); b=bg([(0,'#ffc24a'),(.5,'#ee8a1c'),(1,'#a84a0c')],'#ffe08a',rays=1,ra=0)
d=ImageDraw.Draw(b,'RGBA')
import random; random.seed(3)
for k in range(16): x,y,r=random.random()*Z,random.random()*Z,random.uniform(20,60); d.ellipse((x-r,y-r,x+r,y+r),fill=(255,224,138,70),outline=(255,240,190,150),width=5)
fin(put(b,q,'#7a2a08',.6,26,'#5a1c0c'),'icon-c-1024.png')
# comparison sheet
F=PACK+'05_ART/fonts/'; T=ImageFont.truetype(F+'dynapuff-700.ttf',50); t=ImageFont.truetype(F+'nunito-800.ttf',26); W=Image.new('RGB',(2080,1300),'#FFF6E4'); D=ImageDraw.Draw(W); D.rectangle((0,900,2080,1300),fill='#2A1236'); D.text((60,36),'Icon: three ideas',font=T,fill='#C4231F')
def rnd(im,s): im=im.resize((s,s),Image.LANCZOS); m=Image.new('L',(s*4,s*4)); ImageDraw.Draw(m).rounded_rectangle((0,0,s*4-1,s*4-1),int(s*4*.224),fill=255); return im,m.resize((s,s),Image.LANCZOS)
for i,(n,l) in enumerate((('icon-1024.png','A  Noodle nest (chosen)'),('icon-b-1024.png','B  Udo slurps'),('icon-c-1024.png','C  Packed bowl'))):
    im=Image.open(O+n); x=60+i*680; a,m=rnd(im,560); W.paste(a,(x,150),m); D.text((x+280,752),l,font=t,fill='#3A1230',anchor='mm')
    px=x
    for sz in (180,120,60,29): a,m=rnd(im,sz); W.paste(a,(px,1010+(180-sz)),m); D.text((px+sz/2,1226),str(sz),font=t,fill='#FFF6E4',anchor='mm'); px+=sz+38
W.save(O+'icon-comparison.png',optimize=True)
