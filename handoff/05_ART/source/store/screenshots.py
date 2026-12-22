"""Step 2: six flowing store pictures, 1320 x 2868. Change captions, order and props at the top.  python3 screenshots.py [out folder]"""
import os; HERE=os.path.dirname(os.path.abspath(__file__))+'/'; PACK=os.path.abspath(HERE+'../../..')+'/'
import sys; sys.path.insert(0,HERE+'..')
from shot import page
from PIL import Image
P=PACK; S='file://'+P+'05_ART/sprites/'; C='file://'+HERE+'cap/'; L='file://'+P+'07_APP_STORE/logo/'; SRC='file://'+P+'03_PLAYABLE_PROTOTYPE/src/'; F='file://'+P+'05_ART/fonts/'
caps=['Tap. Slurp.<br>Gone.','Find the<br>free one','Find 30<br>paintings','300 bowls,<br>6 places','Ice, pepper,<br>silver lids','Fill Udo\'s<br>kitchen']
scr=['s1','s2','s3','w0','w2','s6']
W,H=1320,2868; PW=1040; PH=round(PW*2868/1320)
def ph(x,y,f,w=PW,rot=0,z=5): 
    h=round(w*2868/1320); return f'<div class="ph" style="left:{x}px;top:{y}px;width:{w}px;height:{h}px;transform:rotate({rot}deg);z-index:{z};border-radius:{w*.125}px;padding:{w*.022}px"><img src="{C}{f}.png" style="border-radius:{w*.105}px"></div>'
def sp(src,x,y,w,rot=0,z=8,blur=0): return f'<img class="sp" src="{src}" style="left:{x}px;top:{y}px;width:{w}px;transform:rotate({rot}deg);z-index:{z};{f"filter:blur({blur}px) drop-shadow(0 30px 30px rgba(30,4,30,.4))" if blur else ""}">'
B=''
for i in range(6):
    X=i*W; y=640
    B+=f'<div class="cap" style="left:{X}px">{caps[i]}</div>'+ph(X+(W-PW)//2,y,scr[i],rot=[-2,2,-2,0,2,-2][i])
X=0;B+=sp(L+'noodle-pink.png',-130,1880,520,-16)+sp(S+'fishcake.png',1050,470,250,18)+sp(S+'egg.png',-70,560,270,-14,8)
X=W;B+=sp(L+'noodle-green.png',X-150,420,430,18)+sp(S+'peek.png',X+870,2240,420,-10)+sp(S+'tomato.png',X+1130,560,240,12)
X=2*W;B+=sp(L+'udo-hero.png',X+470,2290,860,3,9)+sp(S+'star_won.png',X+1075,1560,240,16)+sp(S+'star_won.png',X-30,1980,250,-14)+sp(S+'star_won.png',X+60,2260,170,12)+sp(S+'coin.png',X+30,560,210,-10)
X=3*W;B+=ph(X-150,1180,'w1',560,-11,3)+ph(X+910,1180,'w3',560,11,3)+sp(S+'planet.png',X-40,500,360,-8)+sp(S+'rocket.png',X+1020,480,250,14)+ph(X-60,2230,'w4',10,0,1)
X=4*W;B+=sp(S+'cloche.png',X+850,2130,520,8)+sp(L+'noodle-blue.png',X-120,1960,560,10)+sp(S+'prawn.png',X+30,520,250,-14)+sp(S+'lime.png',X+1100,540,230,12)
X=5*W;B+=sp(S+'frog.png',X-60,2130,470,-6)+sp(S+'lantern.png',X+1010,440,320,7)+sp(S+'teapot.png',X+870,2360,460,6)+sp(S+'herbs.png',X-10,470,260,-8)
html=f'''<!DOCTYPE html><meta charset=utf-8><meta name=viewport content="width=7920,initial-scale=1,minimum-scale=1"><style>html{{overflow:hidden;width:7920px;height:2868px}}@font-face{{font-family:D;src:url({F}dynapuff-700.ttf)}}*{{margin:0;box-sizing:border-box}}body{{width:7920px;height:2868px;overflow:hidden;position:relative;background:#2A1236}}canvas{{position:absolute;left:0;top:0}}
.cap{{position:absolute;top:104px;width:1320px;text-align:center;font:700 206px/1.02 D;color:#FFF8E2;-webkit-text-stroke:46px #5a0a1c;paint-order:stroke fill;text-shadow:0 16px 0 #5a0a1c,0 34px 40px rgba(30,2,20,.5);z-index:20;letter-spacing:-2px}}
.ph{{position:absolute;background:linear-gradient(135deg,#4d3260,#1b0b26 40%,#0f0518);box-shadow:0 0 0 5px #7a5a92,0 60px 90px rgba(20,2,30,.6)}}.ph img{{width:100%;height:100%;display:block}}.sp{{position:absolute;filter:drop-shadow(0 34px 30px rgba(30,4,30,.45))}}</style><canvas id=c width=7920 height=2868></canvas>{B}
<script src="{SRC}noodle.js"></script><script>
const c=document.getElementById('c').getContext('2d'),W=1320,H=2868,TW=7920;
let g=c.createLinearGradient(0,0,TW,0);[['#e8452f',0],['#ef5a2a',.09],['#f0902a',.24],['#f2b030',.40],['#8a4fe0',.56],['#5a2ab8',.64],['#b02058',.77],['#c42a4a',.84],['#f08a35',.95],['#f29a3c',1]].forEach(a=>g.addColorStop(a[1],a[0]));c.fillStyle=g;c.fillRect(0,0,TW,H);
g=c.createLinearGradient(0,0,0,H);g.addColorStop(0,'rgba(50,4,40,.36)');g.addColorStop(.3,'rgba(50,4,40,0)');g.addColorStop(.75,'rgba(50,4,40,.05)');g.addColorStop(1,'rgba(40,2,40,.55)');c.fillStyle=g;c.fillRect(0,0,TW,H);
for(let i=0;i<6;i++){{const x=i*W+W/2,y=1300;c.save();c.translate(x,y);for(let k=0;k<18;k++){{c.rotate(Math.PI/9);const r=c.createRadialGradient(0,0,300,0,0,1700);r.addColorStop(0,'rgba(255,240,170,.26)');r.addColorStop(1,'rgba(255,240,170,0)');c.fillStyle=r;c.beginPath();c.moveTo(0,0);c.lineTo(-150,-1750);c.lineTo(150,-1750);c.closePath();c.fill()}}c.restore();const r=c.createRadialGradient(x,y,100,x,y,1100);r.addColorStop(0,'rgba(255,236,170,.55)');r.addColorStop(1,'rgba(255,236,170,0)');c.fillStyle=r;c.fillRect(x-1100,0,2200,H)}}
// our three waves as a quiet pattern
c.strokeStyle='rgba(255,255,255,.10)';c.lineWidth=16;c.lineCap='round';for(let i=0;i<26;i++)for(let j=0;j<10;j++){{const x=i*320+(j%2)*160,y=j*310+60;for(let k=0;k<3;k++){{c.beginPath();for(let t=0;t<=1.001;t+=.05)c.lineTo(x-60+t*120,y+k*34+Math.sin(t*9)*10);c.stroke()}}}}
// one noodle runs behind all six pictures
const N=Noodle;N.env.broth='#ffb84a';const U=330,pts=[];for(let i=-1;i<=24;i++){{pts.push([i*1.0+.0,(i%2?1760:2560)/U+(i%4===1?-1.4:0)])}}
const raw=[];for(let x=-400;x<=TW+500;x+=30)raw.push([x/U,(1500+560*Math.sin(x/W*Math.PI*2+.6)+220*Math.sin(x/W*Math.PI*.9))/U]);const T=N.even(raw),P=N.pose(T,0,T.len,{{seed:2,taperTail:false}});c.save();c.scale(U,U);N.shadow(c,P,.5);N.body(c,P,0,{{}});c.restore();
</script>'''
open(HERE+'_s.html','w').write(html)
with page(HERE+'_s.html',7920,2868,1,touch=False) as p:
    p.wait_for_timeout(2500); p.screenshot(path=HERE+'_all.png'); print([e for e in p.errors if 'accounts.google' not in e])
im=Image.open(HERE+'_all.png').convert('RGB'); print(im.size); out=sys.argv[1] if len(sys.argv)>1 else P+'07_APP_STORE/screenshots/en-US'
import os; os.makedirs(out,exist_ok=True)
for i in range(6): im.crop((i*W,0,i*W+W,H)).save(f'{out}/screenshot-{i+1}.jpg',quality=94,subsampling=0)
os.remove(HERE+'_s.html'); os.remove(HERE+'_all.png')
