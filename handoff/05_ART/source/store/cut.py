"""Cuts Udo and the flying noodles out of the big renders. Run ../store_art.py udo_hero noodle_set first.  python3 cut.py"""
import os,sys
HERE=os.path.dirname(os.path.abspath(__file__))+'/'; PACK=os.path.abspath(HERE+'../../..')+'/'
import numpy as np
from PIL import Image,ImageEnhance
from scipy.ndimage import label
R=HERE+'../raw_store/'; O=PACK+'07_APP_STORE/logo/'
def grade(im,s=1.25,c=1.07,b=1.05):
    a=im.getchannel('A'); r=im.convert('RGB'); r=ImageEnhance.Color(r).enhance(s); r=ImageEnhance.Contrast(r).enhance(c); r=ImageEnhance.Brightness(r).enhance(b); r.putalpha(a); return r
def src(n): f=R+n+'.png'; f=f if os.path.exists(f) else R+n+'_pre.png'; print(f); return grade(Image.open(f).convert('RGBA'))
if __name__=='__main__':
    u=src('udo_hero'); u.crop(u.getbbox()).save(O+'udo-hero.png',optimize=True)
    n=src('noodle_set'); l,k=label(np.asarray(n.getchannel('A'))>8); big=sorted(((l==i).sum(),i) for i in range(1,k+1))[-3:]; box=sorted((np.where(l==i)[1].min(),np.where(l==i)[0].min(),np.where(l==i)[1].max(),np.where(l==i)[0].max(),i) for _,i in big)
    for b,name in zip(box,('pink','green','blue')):
        a=np.asarray(n).copy(); a[...,3]=np.where(l==b[4],a[...,3],0); Image.fromarray(a).crop((b[0],b[1],b[2]+1,b[3]+1)).save(O+f'noodle-{name}.png',optimize=True)
