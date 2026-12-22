"""Logo letters, three icon concepts and two hero cut-outs for the store, in the same toy look as the sprites.
usage: python3 store_art.py [preview] logo icon_slurp icon_hero icon_squeeze udo_hero noodle_set"""
import sys; from kit3d import *
import re
from fontTools.ttLib import TTFont
HERE=os.path.dirname(os.path.abspath(__file__))+'/'; OUT=HERE+'raw_store/'; TAU=2*math.pi
args=sys.argv[1:]; PRE='preview' in args; args=[a for a in args if a!='preview']; Q=.28 if PRE else 1
FONT=HERE+'../fonts/bagel-fat-one-400.ttf'
src=open(HERE+'udo.py').read(); exec(src[src.index('import random'):src.index('for e in (sys.argv')])     # brings in udo(expression)
DOUGH=dict(wheat=('#f59a12','#ffc23a','#ffe58e'),beet=('#e0355f','#ff6f8d','#ffb9c4'),spinach=('#6aa81c','#9bd63c','#d4f38a'),pea=('#2f7be0','#64a8fa','#bfe0ff'),ube=('#8a4fd6','#b583f5','#e0c8ff'),carrot=('#ec5f12','#ff8a35','#ffc48e'),butter=('#ee8200','#ffbf24','#ffe88a'),udon=('#e9c58a','#fff0cf','#fffaf0'))
def sc(res,**k):
    r=tuple(int(x*Q) for x in res) if isinstance(res,tuple) else int(res*Q)
    a=dict(key=.8,fill=.85,world_strength=.45,rim=1.1); a.update(k); reset(r,64,**a)
def smooth(P,n=14):
    """Catmull-Rom through (x,y,z) points."""
    P=[Vector(p) for p in P]; P=[P[0]*2-P[1]]+P+[P[-1]*2-P[-2]]; out=[]
    for i in range(1,len(P)-2):
        a,b,c,d=P[i-1:i+3]
        for k in range(n):
            t=k/n; out.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    out.append(P[-2]); return out
def noodle(P,r,dough,face='happy',look=(0,0),head=1.42,splay=.5,hoff=(0,0,0),sesame=False,nohead=False,eyes=1.0):
    """Three soft strands that melt into one plump face. P = tail .. head in world units (x,y,z), drawn in the picture plane."""
    dk,md,lt=DOUGH[dough]; kw=dict(rough=.17,coat=1,sss=.16)
    m=[mat('a',dk,'vinyl',**kw),mat('b',md,'vinyl',**kw),mat('c',mix(md,lt,.35),'vinyl',**kw)]
    S=smooth(P); N=len(S); nr=[]
    for i in range(N):
        d=(S[min(N-1,i+1)]-S[max(0,i-1)]); d.y=0; d=d.normalized() if d.length>1e-6 else Vector((1,0,0)); nr.append(Vector((d.z,0,-d.x)))
    tube([tuple(p+Vector((0,r*.20,0))) for p in S[2::2]],r*.80,m[0],res=3)
    for k,(off,yo,mm) in enumerate(((-.62,.05,m[1]),(.62,.05,m[1]),(0,-.30,m[2]))):
        a=[5,2,0][k]; pts=[]; rad=[]
        for i in range(a,N,2):
            u=i/(N-1); t=max(0,1-i/16); w=math.sin(i*.42+k*2.1)*.035*r; o=off*(1+splay*t*t)*(1 if u<.93 else .8)
            pts.append(tuple(S[i]+nr[i]*(o*r+w)+Vector((0,yo*r,0)))); rad.append(.55+.45*min(1,(i-a)/7) if i-a<7 else 1)
        tube(pts,r*.44,mm,radii=rad,res=3)
    if nohead: return
    h=S[-1]+Vector(hoff); R=r*head; ball(tuple(h),R,(1.06,.86,.98),mat('hd',mix(dk,md,.75),'vinyl',mix(md,lt,.45),g0=.05,g1=.95,**kw))
    face3(h.x,h.y-R*.70,h.z,R,face,look,dk,eyes)
def face3(x,y,z,R,face,look,dk,eyes=1.0):
    ln=mat('ln',darker(dk,.72),'vinyl',sss=0); ex=R*.40; ez=z+R*.12; er=R*.34*eyes
    if face in('happy',):
        for s in(-1,1): tube([(x+s*ex-er*.8,y+.03*R,ez-er*.35),(x+s*ex,y-R*.10,ez+er*.6),(x+s*ex+er*.8,y+.03*R,ez-er*.35)],R*.085,ln)
    elif face=='squint':
        for s in(-1,1): tube([(x+s*(ex+er*.7),y,ez+er*.6),(x+s*(ex-er*.5),y-R*.08,ez),(x+s*(ex+er*.7),y,ez-er*.6)],R*.085,ln)
    else:
        for s in(-1,1): ball((x+s*ex,y+R*.06,ez),er*1.13,(1,.5,1.1),ln); eye((x+s*ex,y,ez),er,look,squash=1.08)
    for s in(-1,1): cheek((x+s*R*.72,y+R*.16,z-R*.22),R*.17,'#ff5a78')
    mz=z-R*.34; mo=mat('mo','#5a0f22','vinyl',sss=0,rough=.35); to=mat('to','#ff7d8e','vinyl')
    if face=='wow': ball((x,y+.02*R,mz-R*.06),1,(R*.15,R*.08,R*.20),mo); ball((x,y-R*.03,mz-R*.15),1,(R*.09,R*.05,R*.08),to)
    elif face in('grin','happy'):
        pts=[(R*.32*math.cos(a),R*.30*math.sin(a)) for a in [math.pi+math.pi*i/20 for i in range(21)]]; slab(chaikin(pts,2),R*.05,R*.035,mo,(x,y-R*.02,mz+R*.06)); ball((x,y-R*.05,mz-R*.12),1,(R*.17,R*.06,R*.085),to)
    elif face=='worry': tube([(x-R*.16,y,mz-R*.06),(x-R*.05,y-R*.03,mz+R*.02),(x+R*.05,y-R*.03,mz-R*.04),(x+R*.16,y,mz+R*.03)],R*.045,ln)
    else: smile((x,y-R*.02,mz+R*.02),R*.42,R*.13,R*.045,ln)
def toque(dx=0,dz=0,s=1):
    w=mat('w','#ffe9d2','vinyl','#ffffff',rough=.5); cyl((dx,-.05,.80+dz),.60,.40,w,bevel=.08,rot=(-4,0,0)); torus((dx,-.05,.66+dz),.61,.055,mat('r','#e8372c','vinyl'),rot=(-4,0,0))
    blob([(dx,0,1.22+dz,.52)]+[(dx+.46*math.cos(a),.40*math.sin(a),1.16+dz+.06*(k%2),.36) for k,a in enumerate([TAU*i/7+.2 for i in range(7)])]+[(dx,0,1.45+dz,.40)],w,res=.05)
def onion(x,y,z,r,rot): torus((x,y,z),r,r*.42,mat('so','#5fc22e','vinyl','#a8ee5a',rough=.2),rot=rot)
A={}
def reg(f): A[f.__name__]=f; return f
@reg
def logo():
    sc((1620,900),ortho=4.42,pitch=6,target=(.02,0,-.02),key=.85,fill=.95)
    F=TTFont(FONT); cm=F.getBestCmap(); upm=F['head'].unitsPerEm; size=2.75; adv=lambda c:F['hmtx'][cm[ord(c)]][0]/upm*size
    x=-1.72; Y=[.02,-.10,.06,-.03]; R0=[5,-4,4,-5]
    for i,c in enumerate('lurp'):
        w=adv(c)*.985; cu=text3d(c,FONT,size,.34,.075,None,(0,0,0),(90,0,0)); bpy.ops.object.select_all(action='DESELECT'); cu.select_set(True); bpy.context.view_layer.objects.active=cu
        bpy.ops.object.convert(target='MESH'); o=bpy.context.object; bpy.ops.object.transform_apply(location=False,rotation=True,scale=False)
        zs=[v.co.z for v in o.data.vertices]; xs=[v.co.x for v in o.data.vertices]; cx=(min(xs)+max(xs))/2
        if i==0: base=min(zs); 
        o.data.materials.clear(); g=dict(g0=.05,g1=.95) if c!='p' else dict(g0=.30,g1=1.0)
        o.data.materials.append(mat('L%d'%i,'#ffb81f','vinyl','#fffbe6',rough=.16,coat=1,sss=.1,emit=.30,emit_color='#ffe3a0',**g)); gw=max(xs)-min(xs)
        for p in o.data.polygons: p.use_smooth=False
        o.location=(x+gw/2-cx,-.03*i,Y[i]-base-.98); o.rotation_euler=(0,math.radians(R0[i]),0); x+=gw+.075
    # the exclamation mark: a tall drop and a fishcake for the dot
    ex=x+.36; rd=mat('ex','#ffb81f','vinyl','#fffbe6',rough=.16,coat=1,emit=.30,emit_color='#ffe3a0')
    blob([(ex-.02+.10*t,0,-.34+1.42*t,.19+.17*t,.20,.24) for t in [i/8 for i in range(9)]],rd,res=.04)
    pts=[((.36+.03*math.cos(12*a))*math.cos(a),(.36+.03*math.cos(12*a))*math.sin(a)) for a in [TAU*i/150 for i in range(150)]]
    slab(pts,.20,.05,mat('fw','#fffaf2','vinyl',rough=.3),(ex-.04,-.08,-.80),(90,0,0))
    for k in range(5): a=TAU*k/5+math.pi/2; ball((ex-.04+.18*math.cos(a),-.25,-.80+.18*math.sin(a)),.105,(1,.35,.74),mat('fp','#ff4f86','vinyl'),rot=(0,-math.degrees(a),0))
    ball((ex-.04,-.25,-.80),.06,(1,.5,1),mat('fy','#ffd34d','vinyl'))
    # S is a living noodle
    noodle([(-3.42,0,-.52),(-3.02,0,-.86),(-2.46,0,-.84),(-2.10,0,-.46),(-2.32,0,-.02),(-2.80,0,.22),(-3.10,0,.62),(-2.86,0,1.04),(-2.52,-.06,1.12)],.30,'wheat','grin',(.35,.0),head=1.46,hoff=(.12,-.14,-.03))
@reg
def icon_slurp():
    sc(1024,ortho=1.94,pitch=5,target=(.03,0,.06),key=.72,fill=.75,world_strength=.4)
    udo('open'); toque(0,.05); fy=-.80; mo=mat('mo','#5a1526','vinyl',sss=0)
    for sx in(-1,1): ball((sx*.335,fy+.05,.19),.285,(1,.40,1.16),mat('es','#2a1533','vinyl')); eye((sx*.335,fy+.02,.19),.268,(-sx*.02+.30,-.62),iris='#8a3f12')
    noodle([(0,-.84,-.38),(.0,-1.06,-.46),(.0,-1.24,-.70),(.18,-1.30,-.90),(.46,-1.32,-.90),(.63,-1.34,-.72)],.150,'butter','wow',(-.35,.45),head=1.80,splay=0,hoff=(.01,-.06,.13),eyes=1.14)
@reg
def icon_hero():
    sc(1024,ortho=2.25,pitch=12,target=(0,0,.02),key=.80,fill=.8,world_strength=.42)
    red=mat('r','#b80f16','vinyl','#ff4a36',rough=.12,coat=1); w=mat('w','#fff2dc','vinyl',rough=.2,coat=.8); gd=mat('g','#ffc23d','vinyl',rough=.15,coat=1)
    lathe([(0,-1.7),(.7,-1.5),(1.12,-.95),(1.24,-.55),(1.20,-.50),(1.12,-.55),(.9,-1.0),(0,-1.3)],red); torus((0,0,-.52),1.20,.075,w); torus((0,0,-.86),1.16,.035,gd); cyl((0,0,-.66),1.10,.06,mat('br','#c25a0c','vinyl',rough=.06,coat=1),bevel=.02)
    dk,md,lt=DOUGH['butter']; kw=dict(rough=.16,coat=1,sss=.18); cs=[mat('n%d'%i,c,'vinyl',**kw) for i,c in enumerate((md,mix(dk,md,.55),mix(md,lt,.45)))]
    blob([(0,-.10,.08,.80,.62,.72),(0,-.10,-.20,.86,.62,.52)],mat('hb',mix(dk,md,.7),'vinyl',mix(md,lt,.5),g0=.05,g1=.95,**kw),res=.045)
    # a nest of strands that run over the head from one side of the bowl to the other
    random.seed(9)
    for k in range(17):
        u=k/16; y=-.50+1.05*u; Rx=.76+.26*math.sin(min(1,u*1.6)*math.pi/2); Rz=.72+.20*math.sin(min(1,u*1.6)*math.pi/2); tl=random.uniform(-.16,.16); ph=random.random()*6; P=[]
        for i in range(13):
            a=math.pi*(1.16-1.32*i/12); wb=.028*math.sin(i*1.7+ph); P.append(((Rx+wb)*math.cos(a+tl),y+.05*math.sin(i*1.1+ph),(Rz+wb)*math.sin(a+tl)*1.0+.02))
        tube(P,.098,cs[k%3],res=5)
    for x,y,z,r,rx,rz in((-.42,-.30,.80,.17,70,-28),(.52,-.22,.74,.15,64,34),(.06,-.05,.98,.19,78,8)): torus((x,y,z),r,.078,cs[(int(x*10))%3],rot=(rx,0,rz))
    tube([(-.05,-.33,.84),(-.16,-.36,1.00),(-.34,-.38,1.05)],.075,cs[0],radii=[1.1,.9,.6])
    face3(0,-.76,.02,.80,'grin',(.0,.12),dk,1.08)
    ball((.78,-.72,-.52),.26,(1,.8,.62),mat('e','#fff4e2','vinyl',coat=.8),rot=(28,0,-14)); ball((.79,-.83,-.45),.15,(1,.7,.7),mat('y','#ff9e14','vinyl',rough=.1,coat=1,emit=.2),rot=(28,0,0))
    onion(-.72,-.86,-.50,.13,(50,20,0)); onion(-.46,-.98,-.62,.10,(70,-20,10))
@reg
def icon_squeeze():
    sc(1024,ortho=2.5,pitch=4,target=(0,0,0),key=.80,fill=.8,world_strength=.42)
    noodle([(-1.9,.35,-1.2),(-1.25,.33,-.95),(-1.02,.30,-.30),(-.95,.25,.30),(-.72,.2,.58)],.40,'spinach','sleepy',(.60,-.35),head=1.22,splay=0,hoff=(.02,-.05,.05))
    noodle([(1.95,.35,-.35),(1.35,.33,-.15),(1.10,.30,.25),(.78,.2,.62)],.40,'pea','worry',(-.60,-.40),head=1.22,splay=0,hoff=(-.02,-.05,.05))
    noodle([(.95,-.02,-1.7),(.85,-.05,-1.15),(.55,-.10,-.78),(.08,-.25,-.50)],.58,'beet','grin',(.0,.12),head=1.24,splay=0,hoff=(-.06,-.25,.10),eyes=1.1)
    noodle([(-1.9,.45,.62),(-1.2,.45,1.05),(-.4,.45,1.22),(.5,.45,1.12),(1.9,.45,1.15)],.30,'butter',nohead=True,splay=0)
    noodle([(-1.4,.25,-1.5),(-.7,.25,-1.12),(-.2,.25,-1.6)],.28,'carrot',nohead=True,splay=0)
@reg
def udo_hero():
    sc((1080,1080),ortho=3.72,pitch=7,target=(.40,0,.34),key=.72,fill=.8,world_strength=.42)
    udo('happy'); toque()
    ch=mat('ch','#a32418','vinyl','#e8452e',rough=.15,coat=1); gd=mat('gd','#ffc23d','vinyl')
    for d in(0,1): tube([(1.02+.10*d,-.52-.02*d,.30),(1.40+.08*d,-.62,1.52-.05*d)],.05,ch,radii=[1.15,.65]); tube([(1.03+.10*d,-.52,.34),(1.06+.10*d,-.53,.44)],.066,gd)
    noodle([(1.20,-.70,1.62),(1.46,-.74,1.66),(1.60,-.74,1.30),(1.42,-.74,.98),(1.56,-.74,.66)],.125,'butter','grin',(-.4,.2),head=1.7,hoff=(.02,-.05,-.08))
@reg
def noodle_set():
    sc((1440,800),ortho=4.0,pitch=4,target=(0,0,0),key=.8,fill=.9)
    noodle([(-3.25,0,-1.35),(-2.95,0,-.70),(-2.35,0,-.72),(-2.05,0,-1.25),(-1.55,0,-1.20),(-1.45,0,-.50),(-1.85,0,.05),(-2.25,0,.55),(-2.05,0,1.05)],.27,'beet','grin',(.2,.35),head=1.36)
    noodle([(-.95,0,1.35),(-.55,0,1.05),(-.75,0,.45),(-.30,0,.05),(.30,0,.35),(.62,0,.02),(.35,0,-.55),(-.05,0,-.95)],.27,'spinach','wow',(0,-.4),head=1.36)
    noodle([(1.35,0,1.45),(1.95,0,1.50),(2.45,0,1.10),(2.15,0,.55),(1.55,0,.40),(1.45,0,-.15),(1.95,0,-.45),(2.60,0,-.30),(2.90,0,-.80)],.27,'pea','happy',(0,0),head=1.36)
for n in args: A[n](); render(OUT+n+('_pre' if PRE else '')+'.png')
