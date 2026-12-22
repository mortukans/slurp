"""Exports the art that the prototype draws in code (rooms, tables, bowls, paintings, noodles, faces, buttons, icons) to picture files.
usage: python3 export_code_art.py <path to 03_PLAYABLE_PROTOTYPE/index.html> <path to 05_ART>      needs: pip install playwright pillow, and Chrome"""
import sys, os, io, base64
from PIL import Image
from playwright.sync_api import sync_playwright
HTML, OUT = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
WORLDS = ['lantern-ramen', 'trattoria', 'pho-garden', 'beach-udon-bar', 'zero-g', 'royal-banquet']
CHROME = os.environ.get('CHROME', '/usr/bin/google-chrome')
JS = """
window.X = { spr:{}, cv(w,h){const c=document.createElement('canvas');c.width=Math.round(w);c.height=Math.round(h);return c}, url(c){return c.toDataURL('image/png')} };
(async()=>{ for (const n in window.SPR_SRC){ const im=new Image(); im.src=window.SPR_SRC[n]; await im.decode(); X.spr[n]=im } })()
"""
def save(url, path, jpg=False, size=None):
    im = Image.open(io.BytesIO(base64.b64decode(url.split(',')[1]))).convert('RGBA')
    if size: im = im.resize(size, Image.LANCZOS)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if jpg: im.convert('RGB').save(path, quality=93, subsampling=0)
    else: im.save(path, optimize=True)
    return im
with sync_playwright() as pw:
    b = pw.chromium.launch(executable_path=CHROME, args=['--no-sandbox', '--allow-file-access-from-files'])
    p = b.new_context(viewport={'width': 430, 'height': 932}, device_scale_factor=3, is_mobile=True, has_touch=True).new_page()
    p.goto('file://' + HTML + '?shot=1'); p.wait_for_function('window.__game && window.__game.ready'); p.evaluate(JS)
    # rooms with table, as used on the play screen (counter edge at y = 217 points) and on the splash (60%)
    for w, name in enumerate(WORLDS, 1):
        for kind, y0 in (('play', 217), ('splash', 559)):
            if kind == 'splash' and w > 1: continue
            u = p.evaluate("([w,y])=>{const c=X.cv(1290,2796),x=c.getContext('2d');x.scale(3,3);Scenes.play(x,w,430,932,y,X.spr,3);return X.url(c)}", [w, y0])
            save(u, f'{OUT}/backgrounds/bg_{kind}_{w}_{name}.jpg', True)
        u = p.evaluate("w=>{const c=X.cv(1290,1440),x=c.getContext('2d');x.scale(3,3);Scenes.table(x,w,430,0,480,3,0);return X.url(c)}", w)
        save(u, f'{OUT}/backgrounds/table_tile_{w}_{name}.jpg', True)
        u = p.evaluate("w=>{const c=X.cv(1290,900),x=c.getContext('2d');x.scale(3,3);Scenes.back[w](x,430,300,X.spr);return X.url(c)}", w)
        save(u, f'{OUT}/backgrounds/room_{w}_{name}.jpg', True)
    # paintings, in the six bowl colours they appear in, and the 12 rims full and empty
    for i in range(30):
        u = p.evaluate("i=>{const c=X.cv(512,512),x=c.getContext('2d');Pictures.draw(x,i,256,256,440,Bowl.STYLES[(i/5)|0].pal);return X.url(c)}", i)
        n = p.evaluate("i=>Pictures.list[i].name", i).lower().replace(' ', '-'); save(u, f'{OUT}/paintings/painting_{i:02d}_{n}.png')
    MASK = "{id:1,w:5,h:5,shape:'round',mask:['01110','11111','11111','11111','01110'],noodles:[]}"
    for i in range(12):
        sid = p.evaluate("i=>Bowl.STYLES[i].id", i)
        for face in ('full', 'empty'):
            u = p.evaluate("([i,f])=>{const cell=512/(5*1.13+2*.95+.1),b=Bowl.build(%s,cell,.74,i,i<6?i+1:1,(i*5)%%30),s=b[f],c=X.cv(512,512);c.getContext('2d').drawImage(s,(512-s.width)/2,(512-s.height)/2);return X.url(c)}" % MASK, [i, face])
            save(u, f'{OUT}/bowls/bowl_{sid}_{face}.png')
    # noodles: one bent sample per dough plus pepper and ice; faces in all moods
    NOOD = """([k,pts])=>{const N=Noodle,z=96,c=X.cv(4.4*z,3.4*z),x=c.getContext('2d');x.scale(z,z);const HOT={name:'pepper',edge:'#6b0808',dark:'#c4170c',mid:'#f7391a',light:'#ffb03a',pat:'fleck',ink:'#ffe27a'};
      const m=N.mix,d0=N.DOUGH[k<8?k:4],ICE={name:'ice',edge:m(d0.edge,'#2f6f9e',.55),dark:m(d0.dark,'#4fa8ea',.68),mid:m(d0.mid,'#8fd4ff',.74),light:m(d0.light,'#eefaff',.8),pat:d0.pat,ink:m(d0.ink,'#cfeeff',.6)};
      const dough=k===8?HOT:k===9?ICE:null,ci=k<8?k:k===8?0:4;N.env.broth=Bowl.BROTH[0][3];const T=N.track(pts),P=N.pose(T,0,T.len,{seed:k*2.4});N.shadow(x,P,.3);N.body(x,P,ci,{dough});
      N.head(x,P.headX,P.headY,1,0,ci,{dough,mood:k===8?'sweat':k===9?'sleep':'idle'});return X.url(c)}"""
    doughs = p.evaluate("Noodle.DOUGH.map(d=>d.name)") + ['pepper', 'frozen']
    for k, n in enumerate(doughs):
        save(p.evaluate(NOOD, [k, [[.7, 2.7], [.7, .8], [2.2, .8], [2.2, 2.3], [3.7, 2.3]]]), f'{OUT}/noodles/noodle_{k}_{n}.png')
        if k < 8:
            for mood in ('idle', 'blink', 'open', 'happy', 'ouch', 'sleep', 'sweat'):
                u = p.evaluate("([k,m])=>{const c=X.cv(240,240),x=c.getContext('2d');x.translate(120,120);x.scale(200,200);Noodle.head(x,0,0,0,1,k,{mood:m});return X.url(c)}", [k, mood])
                save(u, f'{OUT}/noodles/faces/face_{n}_{mood}.png')
    # Udo's kitchen, complete
    p.evaluate("__game.setSave({onb:true,level:300,decor:12,stars:Object.fromEntries(Array.from({length:299},(_,i)=>[i+1,3]))});__game.goto('kitchen')"); p.wait_for_timeout(300)
    save(p.evaluate("document.querySelector('#kc').toDataURL('image/png')"), f'{OUT}/backgrounds/kitchen_complete.jpg', True)
    # icons that are drawn in code
    for n in ('calendar', 'noads', 'gear3', 'platei'): save(p.evaluate("n=>window.SPR_SRC[n]", n), f'{OUT}/ui/icon_{n}.png')
    # buttons, panel, ribbon, pill: cut from the real style sheet on a transparent page
    p.evaluate("""()=>{document.querySelector('#app').innerHTML='<div id=k style="position:absolute;inset:0;overflow:auto;padding:30px;display:flex;flex-wrap:wrap;gap:46px;align-content:flex-start"></div>';
      document.documentElement.style.background='transparent';document.body.style.background='transparent';document.querySelector('#app').style.background='transparent';
      const k=document.querySelector('#k'),st=document.createElement('style');st.textContent='#k>*{flex:none;position:relative!important;left:auto!important;top:auto!important;transform:none!important;animation:none!important}#k .dn{transform:translateY(5px) scale(.985)!important}';document.head.append(st);
      const add=(id,h)=>{const w=document.createElement('div');w.id=id;w.innerHTML=h;k.append(w)};
      for(const c of ['green','red','amber','teal','plum','grey'])for(const s of ['normal','pressed'])add('btn_'+c+'_'+s,`<div class="btn ${c==='green'?'':c} ${s==='pressed'?'dn':''}" style="width:220px"></div>`);
      add('panel','<div class="panel" style="width:320px;height:300px;animation:none"></div>');add('ribbon','<div class="rib" style="position:relative;left:0;top:0;transform:none;width:230px"></div>');add('pill','<div class="pill" style="width:130px;height:44px"></div>');add('side_button','<div class="sbtn"><div class="ic"></div></div>');add('helper_button','<div class="bst"><div class="ic"></div></div>')}""")
    p.wait_for_timeout(300)
    for i in p.evaluate("[...document.querySelectorAll('#k>div')].map(e=>e.id)"):
        p.evaluate("i=>{for(const e of document.querySelectorAll('#k>div'))e.style.visibility=e.id===i?'visible':'hidden'}", i)
        r = p.evaluate("i=>{const e=document.getElementById(i);e.scrollIntoView();const r=e.getBoundingClientRect();return [r.x,r.y,r.width,r.height]}", i)
        m = 26; path = f'{OUT}/ui/{i}.png'
        p.screenshot(path=path, omit_background=True, clip=dict(x=max(0, r[0]-m), y=max(0, r[1]-m), width=r[2]+2*m, height=r[3]+2*m))
        im = Image.open(path).convert('RGBA'); bb = im.getchannel('A').getbbox(); im.crop(bb).save(path, optimize=True)
    b.close()
print('done')
