"""Step 1: real screens from the prototype for the store pictures, into cap/.  python3 capture.py"""
import os; HERE=os.path.dirname(os.path.abspath(__file__))+'/'; PACK=os.path.abspath(HERE+'../../..')+'/'
import sys; sys.path.insert(0,HERE+'..'); os.makedirs(HERE+'cap',exist_ok=True)
from shot import page
U='file://'+PACK+'03_PLAYABLE_PROTOTYPE/index.html?shot=1'
SAVE="{onb:true,level:%d,coins:%d,decor:%d,stars:Object.fromEntries(Array.from({length:%d},(_,i)=>[i+1,i%%5==3?2:3])),pass:false,noads:true,seen:{}}"
def ready(p,level=87,coins=2480,decor=7,noads=True):
    p.wait_for_function('window.__game && window.__game.ready'); p.evaluate("__game.setSave(%s)"%(SAVE%(level,coins,decor,level-1)).replace('noads:true','noads:'+str(noads).lower()))
def fly(p,level,moves,want=None,times=(),out='x',setup=None):
    p.evaluate(f"__game.manual(false)"); p.evaluate(f"__game.goto('play',{{level:{level},moves:{moves}}})"); p.wait_for_timeout(300)
    p.evaluate("__game.manual(true)"); t0=p.evaluate("performance.now()")+50; p.evaluate(f"__game.frameAt({t0})")
    fr=p.evaluate("__game.free().map(i=>[i,__game.view.level.noodles[i].dir,__game.view.level.noodles[i].path.length,__game.view.level.noodles[i].color])"); print(level,moves,fr)
    if want is None: return
    for i,(n,dt) in enumerate(want): p.evaluate(f"__game.frameAt({t0+dt})"); p.evaluate(f"__game.play({{i:{n},end:0}})")
    for t in times: p.evaluate(f"__game.frameAt({t0+t})"); 
    p.screenshot(path=HERE+f'cap/{out}.png')
with page(U,440,956,3) as p:
    ready(p); p.wait_for_timeout(200)
    fly(p,26,3,[(4,0)],[300,430,505],'s1')
    fly(p,58,6); p.evaluate("Play.peek(6000)"); t=p.evaluate("performance.now()")+400; p.evaluate(f"__game.frameAt({t})"); p.screenshot(path=HERE+f'cap/s2.png')
    p.evaluate("__game.manual(false);__game.goto('win',{level:30,stars:3})"); p.wait_for_timeout(500); p.screenshot(path=HERE+f'cap/s3.png')
    p.evaluate("__game.goto('win',{level:180,stars:3})"); p.wait_for_timeout(500); p.screenshot(path=HERE+f'cap/s3b.png')
    for k,(lv,mv) in enumerate(((206,0),(158,4),(262,2),(116,2),(272,3))):
        p.evaluate(f"__game.goto('play',{{level:{lv},moves:{mv}}})"); p.wait_for_timeout(500); p.screenshot(path=HERE+f'cap/w{k}.png')
    p.evaluate("__game.setSave({decor:11,stars:Object.fromEntries(Array.from({length:240},(_,i)=>[i+1,3]))});__game.goto('kitchen')"); p.wait_for_timeout(500); p.screenshot(path=HERE+f'cap/s6.png')
    p.evaluate("__game.setSave({level:241});__game.goto('album')"); p.wait_for_timeout(500); p.screenshot(path=HERE+f'cap/alb.png')
    p.evaluate("__game.goto('home')"); p.wait_for_timeout(500); p.screenshot(path=HERE+f'cap/map.png')
    print(p.errors)
