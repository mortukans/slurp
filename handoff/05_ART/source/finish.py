"""raw renders -> art/*.png: a little more colour and contrast, trimmed, plus sprites.json and the WebP set for the prototype.
usage: python3 finish.py"""
import os, json, base64, io, sys
from PIL import Image, ImageEnhance, ImageChops
H=os.path.dirname(os.path.abspath(__file__)); R=H+'/../sprites/'; raw=H+'/raw/'
FULL={'udo_idle','udo_open','udo_chew','udo_happy','udo_worry','udo_hurt','udo_sleep'}
USE=dict(udo_idle='Chef Udo, resting face',udo_open='Udo, mouth open while a noodle is in the air',udo_chew='Udo, cheeks full',udo_happy='Udo, cheering (win)',udo_worry='Udo, last heart',udo_hurt='Udo, after a bonk',udo_sleep='Udo, asleep after 22 s without a tap, also the blink frame',
 egg='topping, 2x2 or 1x1',fishcake='topping',mushroom='topping',tomato='topping',meatball='topping',lime='topping',prawn='topping',starcookie='topping, world 5',cloche='silver lid, seen from above, sits on a drawn tray',coin='coin',star_won='star won',star_empty='star not won',heart_full='chilli heart, life',heart_empty='life lost',gift='daily gift',lock='locked',crown='No-Ads Pass',bulb='Hint helper',chopsticks='Chopsticks helper',peek='Peek helper',moon='Midnight Menu',bowl='hero bowl for splash, icon start point and store art',
 hat_toque='Udo skin',hat_boater='Udo skin',hat_leaf='Udo skin',hat_shades='Udo skin',hat_antenna='Udo skin',hat_crown='Udo skin, pass only',lantern='prop, world 1, kitchen',soy='prop, world 1, kitchen',stool='prop, world 1, kitchen',oil='prop, world 2, kitchen',herbs='prop, worlds 2 and 3, kitchen',steamer='prop, world 3, kitchen',coconut='prop, world 4, kitchen',parasol='prop, world 4',planet='prop, world 5, kitchen',rocket='prop, world 5',radio='prop, world 5, kitchen',candles='prop, world 6, kitchen',teapot='prop, world 6, kitchen',frog='lucky frog, kitchen')
WEB=dict(bowl=560,egg=220,cloche=300,parasol=300); out=[]; web={}
def grade(im,sat=1.22,con=1.06,bri=1.03):
    a=im.getchannel('A'); rgb=im.convert('RGB'); rgb=ImageEnhance.Color(rgb).enhance(sat); rgb=ImageEnhance.Contrast(rgb).enhance(con); rgb=ImageEnhance.Brightness(rgb).enhance(bri); rgb.putalpha(a); return rgb
for n in USE:
    src=raw+('heart_full' if n=='heart_empty' else n)+'.png'
    if not os.path.exists(src): print('missing',n); continue
    im=Image.open(src).convert('RGBA')
    if n.startswith('udo'): im=grade(im,1.20,1.05,1.05)
    elif n=='heart_empty':
        a=im.getchannel('A'); g=ImageEnhance.Brightness(im.convert('L')).enhance(.62); im=Image.merge('RGB',(g.point(lambda v:int(v*.95+18)),g.point(lambda v:int(v*.68+8)),g.point(lambda v:int(v*1.0+24)))); im.putalpha(a)
    elif n=='mushroom': im=grade(im,1.15,1.05,1.30)
    else: im=grade(im)
    anchor=[.5,.5]
    if n in FULL: anchor=[.5,.92]
    elif n.startswith('hat_'): anchor=[.5,.94]
    else:
        b=im.getchannel('A').point(lambda v:255 if v>8 else 0).getbbox()
        if n in('egg','fishcake','mushroom','tomato','meatball','lime','prawn','starcookie','cloche','coin','star_won','star_empty','heart_full','heart_empty'):   # stay square and centred
            cx,cy=(b[0]+b[2])/2,(b[1]+b[3])/2; r=max(b[2]-b[0],b[3]-b[1])/2+2; b=(int(cx-r),int(cy-r),int(cx+r),int(cy+r))
        im=im.crop(b)
        if n in('lantern','soy','stool','oil','herbs','steamer','coconut','parasol','radio','candles','teapot','frog'): anchor=[.5,1.0]
    im.save(R+n+'.png'); out.append(dict(name=n,file=n+'.png',w=im.width,h=im.height,anchor=anchor,use=USE[n]))
    m=WEB.get(n,360 if n.startswith(('udo','hat')) else 190 if n in('coin','star_won','star_empty','heart_full','heart_empty') else 230); k=min(1,m/max(im.width,im.width if n.startswith('hat') else im.height)); w=im.resize((round(im.width*k),round(im.height*k)),Image.LANCZOS); bio=io.BytesIO(); w.save(bio,'WEBP',quality=88,method=6); web[n]='data:image/webp;base64,'+base64.b64encode(bio.getvalue()).decode()
# the wordmark is finished by compose_logo.py, here it only goes into the lists
if os.path.exists(R+'logo.png'):
    im=Image.open(R+'logo.png').convert('RGBA'); out.append(dict(name='logo',file='logo.png',w=im.width,h=im.height,anchor=[.5,.5],use='wordmark, splash, 330 points wide')); w=im.resize((990,round(im.height*990/im.width)),Image.LANCZOS); bio=io.BytesIO(); w.save(bio,'WEBP',quality=90,method=6); web['logo']='data:image/webp;base64,'+base64.b64encode(bio.getvalue()).decode()
json.dump(dict(note='Sizes in pixels. anchor is x,y from the top left, 0 to 1. Udo and the hats share one camera: put a hat on Udo by drawing it at the same width and the same bottom edge. Noodles, bowls and scenes are drawn in code, see DESIGN.md.',sprites=out),open(H+'/../sprites.json','w'),indent=1)
json.dump(web,open(H+'/../../03_PLAYABLE_PROTOTYPE/src/sprites.b64.json','w')); print(len(out),'sprites, web',sum(map(len,web.values()))//1024,'KB')
