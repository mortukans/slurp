"""Plays the prototype through real taps. python3 proto/tests/playtest.py [quick]"""
import os, sys, time; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))+'/../../05_ART/source')
from shot import page
F=__import__('os').path.dirname(__import__('os').path.abspath(__file__))+'/../index.html'; quick=len(sys.argv)>1
LEVELS=[1,2,3,4,5,7,10,12,14,20,23,30,41,52,54,60,75,102,104,120,152,156,170,202,205,220,252,256,270,300] if not quick else [2,12,52,102,152,202,252]
ok=0; T=time.time()
def st(p): return p.evaluate("__game.state()")
def tapn(p,i,end): x,y=p.evaluate(f"__game.at({i},{end})"); p.touchscreen.tap(x,y)
def click(p,a):
    p.wait_for_selector(f'[data-a="{a}"]',timeout=8000); p.wait_for_timeout(450); p.evaluate("a=>{const e=document.querySelector(`[data-a=\"${a}\"]`),r=e.getBoundingClientRect();if(r.top<60||r.bottom>innerHeight-110&&e.closest('#pbody'))e.scrollIntoView({block:'center'})}",a); p.wait_for_timeout(60); b=p.locator(f'[data-a="{a}"]').first.bounding_box(); p.touchscreen.tap(b['x']+b['width']/2,b['y']+b['height']/2); p.wait_for_timeout(250)
def closead(p):
    if st(p)['ad']: p.wait_for_function("!document.querySelector('#ad .close').disabled"); b=p.locator('#ad .close').bounding_box(); p.touchscreen.tap(b['x']+20,b['y']+20); p.wait_for_timeout(250); return True
    return False
def play(p,limit=200):
    p.wait_for_timeout(250); n=0; miss=0
    while n<limit:
        s=st(p)['play']
        if not s or s['status']!='play': break
        h=p.evaluate("__game.hint()"); tapn(p,h['i'],h['end']); n+=1; p.wait_for_timeout(40)
        s2=st(p)['play']
        if s2 and s2['left']>=s['left'] and s2['status']=='play': 
            miss+=1; p.wait_for_timeout(150)
            if miss>4: print('  taps have no effect, noodle',h,s['left']); break
    return n
with page(F,w=int(os.environ.get("W",390)),h=int(os.environ.get("H",844)),dsf=1) as p:
    p.wait_for_function("window.__game&&__game.ready",timeout=60000); p.evaluate("__game.reset();__game.setSave({onb:true,level:301,seen:{topping:1,egg:1,two:1,tie:1,ice:1,hot:1,cloche:1}})"); p.evaluate("__game.ads.fast=true")
    for l in LEVELS:
        p.evaluate(f"__game.goto('play',{{level:{l}}})"); n=play(p); s=st(p)['play']
        try: p.wait_for_function("__game.state().overlay||__game.state().ad",timeout=9000); closead(p); p.wait_for_function("__game.state().overlay",timeout=3000); won=p.locator('[data-a="next"]').count()>0
        except Exception as e: won=False
        good=won and s['mistakes']==0; ok+=good; print('level',l,'taps',n,'mistakes',s['mistakes'],'WON' if good else 'PROBLEM',s['status'])
    print(f'{ok}/{len(LEVELS)} levels won by tapping, {time.time()-T:.0f}s')
    # tutorial from a fresh install, through the splash
    p.evaluate("__game.reset();__game.goto('splash')"); p.touchscreen.tap(int(os.environ.get("W",390))/2,int(os.environ.get("H",844))-60); p.wait_for_timeout(400); assert st(p)['run']['n']==1
    for k in (1,2,3): play(p); p.wait_for_timeout(2600)
    print('tutorial:',st(p)['save']['onb'],st(p)['save']['level']); click(p,'next'); print('after tutorial screen:',st(p)['screen'])
    # journey button, then an intro card in the natural flow
    p.evaluate("__game.setSave({level:11})"); p.evaluate("__game.goto('home')"); click(p,'playcur'); play(p); p.wait_for_timeout(1800); print('ad after win:',closead(p)); click(p,'next'); print('level 12 rule card:',st(p)['overlay'],st(p)['run']['n']); click(p,'close')
    # lose: tap blocked noodles
    def bad(p,n):
        for _ in range(n):
            s=p.evaluate("(()=>{const f=__game.free(),v=__game.state().play;return v.alive.map((a,i)=>a&&!f.includes(i)?i:-1).filter(i=>i>=0)})()"); tapn(p,s[0],0); p.wait_for_timeout(700)
    p.evaluate("__game.goto('play',{level:26})"); p.wait_for_timeout(300); bad(p,3); p.wait_for_timeout(900); print('lost:',st(p)['play']['status'],'overlay',st(p)['overlay']); click(p,'revad'); closead(p); print('revived:',st(p)['play']['status'],st(p)['play']['hearts'])
    bad(p,2); p.wait_for_timeout(900); print('lost again, revive offered:',p.locator('[data-a="revad"]').count()); click(p,'retry'); a=closead(p); print('ad right after a reward ad (must be False):',a,'playing',st(p)['play']['status'])
    p.evaluate("__game.ads.skew+=200"); bad(p,3); p.wait_for_timeout(900); click(p,'retry'); print('ad after fail without revive:',closead(p))
    # helpers
    b0=st(p)['save']['boost'].copy(); click(p,'boost:hint'); click(p,'boost:peek'); click(p,'boost:sticks'); blocked=p.evaluate("(()=>{const f=__game.free(),v=__game.state().play;return v.alive.findIndex((a,i)=>a&&!f.includes(i))})()"); l0=st(p)['play']['left']; tapn(p,blocked,0); p.wait_for_timeout(300); print('helpers',b0,'->',st(p)['save']['boost'],'chopsticks took',l0-st(p)['play']['left'])
    p.wait_for_timeout(900); click(p,'boost:sticks'); print('refill card:',st(p)['overlay']); click(p,'rfad:sticks'); closead(p); print('after ad',st(p)['save']['boost']['sticks'])
    click(p,'pause'); click(p,'tog:music'); click(p,'close'); print('pause ok',st(p)['play']['status'])
    # daily
    p.evaluate("__game.goto('daily')"); click(p,'dailyplay'); p.wait_for_timeout(300); n=play(p); p.wait_for_timeout(1900); closead(p); click(p,'next'); print('daily solved in',n,'taps, streak',st(p)['save']['streak'])
    # midnight menu
    p.evaluate("__game.setSave({level:60})"); p.evaluate("__game.goto('endless')"); click(p,'menustart'); 
    for k in range(3): play(p); p.wait_for_function(f"__game.state().run.bowl=={k+2}&&__game.state().play.status=='play'",timeout=15000); p.wait_for_timeout(900)
    print('menu bowl',st(p)['run']['bowl'],'slurps',st(p)['run']['slurps']); bad(p,3); p.wait_for_timeout(900); click(p,'failhome'); print('ad at game over:',closead(p)); print('menu over, best',st(p)['save']['menuBest'],'overlay',st(p)['overlay'])
    # shop, pass, collection, kitchen, settings
    p.evaluate("__game.setSave({coins:5000});__game.goto('shop')"); click(p,'rfcoin:hint'); click(p,'buy:noads'); print('remove ads',st(p)['save']['noads']); p.evaluate("__game.setSave({noads:false})"); p.evaluate("__game.goto('pass')"); click(p,'plan:month'); click(p,'subscribe'); print('pass',st(p)['save']['pass'])
    p.evaluate("__game.goto('rims')"); click(p,'rim:ink'); click(p,'atab:hats'); click(p,'hat:hat_boater'); print('skins',st(p)['save']['rim'],st(p)['save']['hat']); p.evaluate("__game.setSave({coins:10});__game.goto('hats')"); click(p,'hat:hat_shades'); click(p,'tryskin:hat/hat_shades'); closead(p); p.wait_for_timeout(200); print('try skin: playing with',p.evaluate('__game.view.o.hat'),'owned',st(p)['save']['hats'])
    p.evaluate("(()=>{const s={};for(let i=1;i<40;i++)s[i]=3;__game.setSave({stars:s})})()"); p.evaluate("__game.goto('kitchen')"); click(p,'put'); print('decor',st(p)['save']['decor']); p.evaluate("__game.goto('settings')"); click(p,'tog:guide'); print('guide',st(p)['save']['set']['guide']); p.evaluate("__game.goto('gift')"); click(p,'take:1'); print('gift',st(p)['save']['giftIdx'])
    with_pass=p.evaluate("__game.ads.shown.length"); p.evaluate("__game.ads.skew+=500;__game.goto('play',{level:60})"); play(p); p.wait_for_timeout(1900); print('forced ad with pass (must be False):',closead(p))
    print('ads shown:',p.evaluate("__game.ads.shown")); print('ERRORS',[e for e in p.errors if 'ERR_' not in e])
