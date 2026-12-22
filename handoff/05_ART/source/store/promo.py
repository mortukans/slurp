"""Promo picture 1024 x 500.  python3 promo.py"""
import os; HERE=os.path.dirname(os.path.abspath(__file__))+'/'; PACK=os.path.abspath(HERE+'../../..')+'/'
import sys; sys.path.insert(0,HERE+'..')
from shot import page
P='file://'+PACK; L=P+'07_APP_STORE/logo/'; S=P+'05_ART/sprites/'
h=f'''<!DOCTYPE html><meta charset=utf-8><meta name=viewport content="width=1024,initial-scale=1"><style>*{{margin:0}}body{{width:1024px;height:500px;overflow:hidden;position:relative;background:#2A1236}}img{{position:absolute;filter:drop-shadow(0 12px 12px rgba(30,4,30,.5))}}.bg{{left:0;top:0;width:1024px;height:714px;filter:none}}.t{{position:absolute;left:0;right:0;bottom:0;height:96px;background:linear-gradient(#d98a4a 0 6px,#8a4522 6px,#4a1c10)}}.v{{position:absolute;inset:0;background:radial-gradient(circle at 30% 45%,rgba(255,170,70,.12),transparent 55%),radial-gradient(circle at 80% 60%,rgba(255,200,90,.45),transparent 40%)}}</style>
<img class=bg src="{P}05_ART/backgrounds/room_1_lantern-ramen.jpg"><div class=v></div><div class=t></div>
<img src="{L}udo-hero.png" style="right:-14px;top:52px;width:470px"><img src="{S}bowl.png" style="left:392px;top:330px;width:250px"><img src="{L}logo-slurp-full.png" style="left:34px;top:70px;width:520px">
<img src="{L}noodle-green.png" style="left:26px;top:342px;height:150px;transform:rotate(72deg)"><img src="{L}noodle-blue.png" style="left:232px;top:352px;height:140px;transform:rotate(80deg)"><img src="{S}egg.png" style="left:-26px;top:-30px;width:110px;transform:rotate(-20deg)"><img src="{S}fishcake.png" style="left:560px;top:-28px;width:96px;transform:rotate(14deg)">'''
open(HERE+'_p.html','w').write(h)
with page(HERE+'_p.html',1024,500,2) as p: p.wait_for_timeout(900); p.screenshot(path=HERE+'_p.png'); print([e for e in p.errors if 'accounts' not in e])
from PIL import Image; i=Image.open(HERE+'_p.png').convert('RGB'); i.resize((1024,500),Image.LANCZOS).save(PACK+'07_APP_STORE/promo-1024x500.png',optimize=True)

os.remove(HERE+'_p.html'); os.remove(HERE+'_p.png')
