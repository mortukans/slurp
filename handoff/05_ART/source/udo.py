import sys; from kit3d import *
import os; OUT=os.path.dirname(os.path.abspath(__file__))+'/raw/'
import random
def udo(expr):
    skin=mat('bun','#ffbe7a','vinyl','#ffe6bd',rough=.36,sss=.2,g0=.0,g1=.6,coat=.4)
    pleat=mat('pl','#ffe2b4','vinyl',rough=.4,sss=.2,coat=.3)
    red=mat('red','#e8372c','vinyl'); gold=mat('nood','#ffb52e','vinyl',rough=.2,coat=.9,sss=.12)
    full=expr in('chew',)
    parts=[(0,0,-.05,1.0,.86,.84),(0,0,-.35,1.04,.88,.62)]
    if full: parts+=[(-.62,-.32,-.3,.5,.44,.44),(.62,-.32,-.3,.5,.44,.44)]
    blob(parts,skin,res=.045,smooth=10)
    # pleats: twisted folds that meet in a knob
    for i in range(9):
        a=2*math.pi*i/9
        P=[]
        for k in range(6):
            t=k/5; r=.10+.62*(1-t)**.9; z=.43+.40*(t**.75)-.0; aa=a+t*1.25
            zz=.79-(r*r)*.50+.10*t
            P.append((r*math.cos(aa),r*.9*math.sin(aa),zz))
        tube(P,.085,pleat,radii=[.25,.8,1,1,.95,.8])
    ball((0,0,.93),.15,(1,1,.85),pleat); tube([(-.05,0,1.0),(.03,-.03,1.09),(.1,.0,1.05)],.05,pleat)
    # scarf
    torus((0,0,-.64),.90,.10,red,rot=(5,0,0))
    ball((0.0,-.93,-.66),.13,(1,.7,.9),red)
    for sx in(-1,1):
        o=cone((sx*.17,-.95,-.80),.15,.30,.05,red,rot=(0,sx*-38+180*0,0),bevel=.03); o.scale=(1,.45,1)
    # feet + hands
    shoe=mat('sh','#6b2b20','vinyl')
    for sx in(-1,1): ball((sx*.42,-.28,-1.0),.24,(1.05,1.25,.62),shoe)
    hz=dict(happy=.42,worry=-.02,cheer=.62).get(expr,-.34); hx=dict(happy=1.12,worry=.62,cheer=1.12).get(expr,1.03); hy=dict(worry=-.86).get(expr,-.32)
    for sx in(-1,1): ball((sx*hx,hy,hz),.215,(1,.95,1.05),skin)
    # face
    fy=-.80
    ez=.17; ex=.31
    if expr=='happy':
        for sx in(-1,1): tube([(sx*ex-.17,fy-.0,ez-.05),(sx*ex-.09,fy-.05,ez+.09),(sx*ex,fy-.06,ez+.13),(sx*ex+.09,fy-.05,ez+.09),(sx*ex+.17,fy-.0,ez-.05)],.045,mat('ln','#2a1533','vinyl'))
    elif expr=='sleep':
        for sx in(-1,1): tube([(sx*ex-.17,fy-.0,ez+.05),(sx*ex-.09,fy-.05,ez-.03),(sx*ex,fy-.06,ez-.05),(sx*ex+.09,fy-.05,ez-.03),(sx*ex+.17,fy-.0,ez+.05)],.04,mat('ln','#2a1533','vinyl'))
    elif expr=='hurt':
        for sx in(-1,1):
            tube([(sx*(ex+.13),fy-.0,ez+.13),(sx*(ex-.10),fy-.05,ez+.02),(sx*(ex+.13),fy-.0,ez-.10)],.048,mat('ln','#2a1533','vinyl'))
    else:
        look=dict(idle=(0,-.15),open=(0,-.75),chew=(0,.1),worry=(0,-.8)).get(expr,(0,0))
        for sx in(-1,1): eye((sx*ex,fy+.07,ez),.215 if expr!='open' else .235,look,iris='#7a3a16')
    # brows: little noodles
    bz=dict(open=.60,worry=.53,happy=.52,hurt=.45,sleep=.40).get(expr,.50); tilt=dict(worry=.10,hurt=-.10).get(expr,.0)
    for sx in(-1,1):
        y0=fy+.10+(.06 if bz>.5 else 0)
        tube([(sx*.17,y0-.04,bz-.02+tilt),(sx*.32,y0-.03,bz+.06),(sx*.49,y0+.04,bz-.01-tilt)],.052,gold,radii=[.8,1.1,.7])
    # mouth
    mz=-.26; mo=mat('mo','#5a1526','vinyl',sss=0,rough=.35)
    if expr=='open':
        torus((0,fy-.10,mz-.12),.20,.06,mat('lip','#ffc6a0','vinyl'),rot=(84,0,0)); ball((0,fy-.03,mz-.12),1,(.2,.09,.2),mo)
    elif expr=='happy':
        ball((0,fy-.03,mz-.10),1,(.25,.1,.19),mo); ball((0,fy-.10,mz-.19),1,(.15,.06,.08),mat('to','#ff7d8e','vinyl'))
    elif expr=='chew': tube([(-.10,fy-.13,mz-.13),(0,fy-.15,mz-.10),(.10,fy-.13,mz-.13)],.03,mo)
    elif expr in('worry','hurt'): tube([(-.13,fy-.05,mz-.20),(-.05,fy-.09,mz-.13),(.05,fy-.09,mz-.17),(.13,fy-.05,mz-.12)],.032,mo)
    elif expr=='sleep': ball((0.02,fy-.07,mz-.14),1,(.075,.05,.075),mo)
    else: smile((0,fy-.085,mz-.08),.24,.08,.03,mo)
    # curly noodle moustache
    my=fy-.13-(.03 if full else 0); up=dict(open=.05,happy=.03).get(expr,0)
    for sx in(-1,1):
        P=[(sx*.02,my,mz+.05+up),(sx*.16,my-.02,mz+.075+up),(sx*.33,my+.02,mz+.005+up),(sx*.49,my+.08,mz+.015+up),(sx*.585,my+.15,mz+.12+up),(sx*.52,my+.12,mz+.20+up),(sx*.43,my+.07,mz+.15+up)]
        tube(P,.072,gold,radii=[1.05,1.2,1.05,.9,.75,.6,.45])
    # nose + cheeks
    ball((0,fy-.13,mz+.16),.085,(1.15,.8,.9),mat('ns','#ffb98c','vinyl'))
    for sx in(-1,1): cheek((sx*(.67 if not full else .82),(-.655 if not full else -.70),-.14+(.03 if full else 0)),.15,'#ff7a6e')
for e in (sys.argv[1:] or ['idle','open','chew','happy','worry','hurt','sleep']):
    reset(512,32,ortho=2.75,pitch=8,target=(0,0,-.02),key=.72,fill=.8,world_strength=.42); udo(e); render(OUT+'udo_%s.png'%e)
