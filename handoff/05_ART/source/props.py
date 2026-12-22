import sys; from kit3d import *
import os; OUT=os.path.dirname(os.path.abspath(__file__))+'/raw/'
TAU=2*math.pi
def C(r,a): return (r*math.cos(a), r*math.sin(a))
def scene(res=256,ortho=2.3,pitch=8,t=(0,0,0),**k):
    a=dict(key=.8,fill=.9,world_strength=.5); a.update(k); reset(res,28,ortho=ortho,pitch=pitch,target=t,**a)
def disc(r,z,h,m,b=.05): return cyl((0,z,0),r,h,m,rot=(90,0,0),bevel=b)   # coin facing the camera, z = depth towards camera is negative y
def sl(pts,y,d,b,m,rot=(90,0,0)): return slab(pts,d,b,m,(0,y,0),rot)
R={}
def reg(f): R[f.__name__]=f; return f
# ---------- toppings, seen from above ----------
@reg
def egg():
    scene(320); w=mat('w','#fff4e2','vinyl',rough=.25,coat=.8); blob([(0,0,-.12,.95,.42,.86),(0,0,.22,.76,.40,.80)],w,res=.05)
    ball((0,-.30,-.10),.60,(1,.42,1),mat('yr','#ff9a14','vinyl',rough=.15,coat=1)); ball((0,-.36,-.10),.50,(1,.45,1),mat('y','#ffb41f','gummy',sss=.5,trans=.0,emit=.25,emit_color='#ff8a00'))
@reg
def fishcake():
    scene(); pts=[C(.94+.07*math.cos(12*a),a) for a in [TAU*i/180 for i in range(180)]]
    sl(pts,0,.34,.07,mat('w','#fff7ef','vinyl',rough=.35)); p=mat('p','#ff5f8c','vinyl',rough=.3)
    for k in range(5):
        a=TAU*k/5+math.pi/2; x,z=C(.42,a); o=ball((x,-.26,z),.25,(1.0,.16,.72),p,rot=(0,-math.degrees(a),0))
    ball((0,-.27,0),.13,(1,.3,1),mat('c','#ffd34d','vinyl'))
@reg
def mushroom():
    scene(); b=mat('b','#6b3416','vinyl','#a85f2c',rough=.4,coat=.5); ball((0,0,0),.98,(1,.55,1),b)
    c=mat('c','#ffe6bd','vinyl',rough=.5)
    for k in range(3):
        a=math.pi*k/3+.3; P=[]
        for i in range(-6,7): r=i/6*.60; x,z=C(r,a); P.append((x,-.545*math.sqrt(max(0,1-(r/.98)**2))-.005,z))
        tube(P,.095,c,radii=[.2]+[1]*11+[.2])
@reg
def tomato():
    scene(); sl([C(.96+.02*math.cos(5*a),a) for a in [TAU*i/120 for i in range(120)]],0,.32,.09,mat('r','#f0301f','vinyl',rough=.2,coat=.9))
    f=mat('f','#ff7a5c','vinyl',rough=.25); s=mat('s','#ffd86b','gummy',trans=0)
    for k in range(5):
        a=TAU*k/5+.3; x,z=C(.50,a); ball((x,-.22,z),.25,(1.05,.25,.86),f,rot=(0,-math.degrees(a),0))
        for d in(-.1,.02,.13): xx,zz=C(.50+d*.6,a+d*1.6); ball((xx,-.30,zz),.05,(1.3,.6,.8),s,rot=(0,-math.degrees(a),0))
    ball((0,-.22,0),.16,(1,.3,1),mat('k','#ffb39c','vinyl'))
@reg
def meatball():
    scene(); m=mat('m','#7a3312','vinyl','#b8602a',rough=.35,coat=.6,bump=(5,.55)); ball((0,0,-.03),.93,(1,.7,1),m)
    s=mat('s','#d92c14','gummy',trans=0,sss=.2); blob([(-.1,-.45,.35,.5,.25,.33),(.35,-.42,.30,.3,.22,.28),(-.42,-.45,.05,.2,.2,.3),(.1,-.55,.1,.25,.16,.3)],s,res=.045)
    g=mat('g','#4fae2a','vinyl','#8be04e',rough=.25)
    for a in(35,150): ball((.24*math.cos(math.radians(a))-.05,-.72,.42+.05*math.sin(math.radians(a))),.24,(1.25,.3,.62),g,rot=(0,-a+(180 if a>90 else 0),0))
@reg
def lime():
    scene(); disc(.96,0,.34,mat('r','#4ea51c','vinyl',rough=.2,coat=.9),.09); disc(.84,-.03,.34,mat('w','#f3ffd9','vinyl'),.04)
    f=mat('f','#a6e03a','gummy',trans=0,sss=.4)
    for k in range(8):
        a=TAU*k/8; p=[C(.13,a+TAU/16)]+[C(.74,a+TAU/8*t) for t in(.10,.3,.5,.7,.90)]; sl(chaikin(p,2),-.20,.06,.03,f)
@reg
def prawn():
    scene(t=(.02,0,.02)); o=mat('o','#ff6a3c','vinyl','#ff9a6a',rough=.2,coat=.9); w=mat('w','#ffe9dc','vinyl')
    P=[(.62*math.cos(a),0,.62*math.sin(a)) for a in [math.radians(x) for x in range(-60,215,25)]]; n=len(P)
    tube(P,.36,o,radii=[.45+.60*(i/(n-1))**.7 for i in range(n)])
    for i in range(1,n-1,2): x,_,z=P[i]; k=.45+.60*(i/(n-1))**.7; a=math.atan2(z,x); torus((x,0,z),.345*k,.035,w,rot=(0,-math.degrees(a)+90-90,0)).rotation_euler=(0,0,0); bpy.context.object.rotation_euler=Vector((-math.sin(a),0,math.cos(a))).to_track_quat('Z','Y').to_euler()
    for s in(-28,22): ball((.40+.02*s/20,-.0,-.74-(.03 if s>0 else 0)),.25,(.55,.3,1),mat('t','#ff4a24','vinyl'),rot=(0,-55+s,0))
    eye((-.62,-.33,-.12),.11,(0,-.3))
@reg
def starcookie():
    scene(t=(0,0,-.03)); sl([(x*1.02,z*1.02) for x,z in star(5,1,.62,3)],0,.26,.08,mat('b','#c9792c','vinyl',rough=.5)); sl([(x*.80,z*.80) for x,z in star(5,1,.62,3)],-.16,.10,.05,mat('i','#8d6bff','vinyl',rough=.12,coat=1))
    random.seed(4)
    for k in range(13): a=random.random()*TAU; r=random.random()**.5*.52; x,z=C(r,a); tube([(x-.05*math.cos(a*3),-.27,z-.05*math.sin(a*3)),(x+.05*math.cos(a*3),-.27,z+.05*math.sin(a*3))],.03,mat('s%d'%k,['#ffe04d','#ffffff','#5fe3ff','#ff7db4'][k%4],'vinyl'))
@reg
def cloche():
    scene(384,world='#dfe8ff',world_strength=.35,key=1.1,rim=1.4); s=mat('s','#8f9cc4','vinyl','#f4f8ff',rough=.10,coat=1,sss=0,g0=.05,g1=.95); s2=mat('s2','#aab6da','vinyl','#ffffff',rough=.10,coat=1,sss=0); g=mat('g','#ff9d0a','vinyl','#ffd23d',rough=.12,coat=1)
    torus((0,0,0),.96,.10,g,rot=(90,0,0)); ball((0,.05,0),.95,(1,.72,1),s); torus((0,-.30,0),.80,.035,s2,rot=(90,0,0)); torus((0,-.50,0),.55,.03,s2,rot=(90,0,0))
    for k in range(12): a=TAU*k/12; tube([(r*math.cos(a),.05-.684*math.sqrt(max(0,1-(r/.95)**2))-.004,r*math.sin(a)) for r in(.30,.40,.48)],.022,s2)
    disc(.24,-.62,.10,g); ball((0,-.80,0),.17,(1,1,1),g)
# ---------- UI ----------
@reg
def coin():
    scene(); disc(.98,0,.24,mat('g','#ff9d0a','vinyl',rough=.15,coat=1),.08); disc(.78,-.06,.22,mat('g2','#ffc62e','vinyl',rough=.15,coat=1),.05)
    tm=mat('n','#fff0a8','vinyl',rough=.15,coat=1)  # a noodle nest swirl
    P=[(r*math.cos(a),-.20,r*math.sin(a)) for a,r in [(t*.42+.4,.10+.47*t/26) for t in range(27)]]; tube(P,.085,tm)
@reg
def star_won():
    scene(t=(0,0,-.05)); sl([(x*.90,z*.90) for x,z in star(5,1.12,.60,2)],0,.26,.13,mat('g','#ff8a00','vinyl','#ffb800',rough=.12,coat=1)); sl([(x*.60,z*.60) for x,z in star(5,1.12,.60,2)],-.20,.10,.10,mat('g2','#ffc400','vinyl','#ffe94a',rough=.10,coat=1))
@reg
def star_empty():
    scene(t=(0,0,-.05)); sl([(x*.90,z*.90) for x,z in star(5,1.12,.60,2)],0,.26,.13,mat('g','#5b3a63','vinyl','#7a5280',rough=.3)); sl([(x*.60,z*.60) for x,z in star(5,1.12,.60,2)],-.20,.06,.06,mat('g2','#3b2144','vinyl',rough=.35))
@reg
def heart_full():
    scene(t=(0,0,.06)); r=mat('r','#d8121c','vinyl','#ff4a3a',rough=.12,coat=1); blob([(sx*.42*(1-t)**.85,0,.30-1.12*t,(.50*(1-t)+.13*t),(.40*(1-t)+.12*t),(.50*(1-t)+.13*t)) for sx in(-1,1) for t in [i/9 for i in range(10)]],r,res=.045)
    g=mat('g','#3e9a1e','vinyl','#86d63e',rough=.2)   # a chilli stem makes it a chilli heart
    tube([(0,-.05,.55),(.02,-.05,.80),(.14,-.05,1.02)],.085,g,radii=[1.2,.9,1.1])
    for a in(-50,0,50): ball((.30*math.sin(math.radians(a)),-.20,.60-.10*abs(a)/50),.2,(.55,.4,1.0),g,rot=(0,180-a,0))
@reg
def gift():
    scene(320,ortho=2.6,pitch=16,yaw=24) if False else reset(320,28,ortho=2.75,pitch=16,yaw=26,target=(0,0,-.02),key=.8,fill=.9,world_strength=.5)
    r=mat('r','#ef3b2d','vinyl'); y=mat('y','#ffcf3d','vinyl',rough=.15,coat=1); box((0,0,-.35),(1.5,1.5,1.2),.12,r); box((0,0,.38),(1.66,1.66,.38),.12,mat('r2','#ff5a44','vinyl'))
    box((0,0,-.35),(.36,1.54,1.22),.05,y); box((0,0,-.35),(1.54,.36,1.22),.05,y); box((0,0,.38),(.38,1.70,.40),.06,y); box((0,0,.38),(1.70,.38,.40),.06,y)
    for s in(-1,1): tube([(0,0,.62),(s*.30,0,.98),(s*.62,0,1.0),(s*.60,0,.70),(0,0,.62)],.11,y)
    ball((0,-.02,.66),.17,(1,1,.9),y)
@reg
def lock():
    scene(t=(0,0,.12)); s=mat('s','#cfd6ea','metal',rough=.2); tube([(-.42,0,-.05),(-.42,0,.50),(-.28,0,.82),(0,0,.95),(.28,0,.82),(.42,0,.50),(.42,0,-.05)],.13,s)
    box((0,0,-.35),(1.45,.55,1.10),.22,mat('g','#ff9d0a','vinyl','#ffc93d',rough=.15,coat=1)); k=mat('k','#6b2f00','vinyl'); ball((0,-.27,-.25),.17,(1,.35,1),k); box((0,-.28,-.48),(.14,.08,.34),.04,k)
@reg
def crown():
    scene(320,t=(0,0,.02),pitch=12); g=mat('g','#ff9d0a','vinyl','#ffd23d',rough=.12,coat=1); n=5; P=[]
    import bmesh
    for i in range(120):
        a=TAU*i/120; P.append(a)
    me=bpy.data.meshes.new('c'); V=[];F=[]
    for i,a in enumerate(P):
        h=.30+.62*abs(math.cos(n*a/2))**1.6; V+=[(.80*math.sin(a),-.80*math.cos(a),-.62),(.95*math.sin(a),-.95*math.cos(a),-.62+h*1.15)]
    for i in range(120): j=(i+1)%120; F.append((2*i,2*j,2*j+1,2*i+1))
    me.from_pydata(V,[],F); o=bpy.data.objects.new('c',me); bpy.context.scene.collection.objects.link(o); m=o.modifiers.new('s','SOLIDIFY'); m.thickness=.14; b=o.modifiers.new('b','BEVEL'); b.width=.05; b.segments=4; _fin(o,g)
    torus((0,0,-.62),.83,.13,g)
    for k in range(-1,2): a=TAU*k/5; ball((.97*math.sin(a),-.97*math.cos(a),.50),.14,m=mat('j%d'%k,['#ff3f5e','#46c8ff','#ff3f5e'][k+1],'vinyl',rough=.08,coat=1)); ball((.86*math.sin(a+.0),-.94*math.cos(a),-.58),.12,(1,.6,1),mat('k%d'%k,['#46c8ff','#ff3f5e','#46c8ff'][k+1],'vinyl',rough=.08,coat=1))
@reg
def bulb():
    scene(t=(0,0,0)); y=mat('y','#ffbf1f','vinyl','#fff08a',rough=.12,coat=1,emit=.35,emit_color='#ffb300'); blob([(0,0,.28,.70),(0,0,-.10,.52),(0,0,-.34,.38)],y); g=mat('g','#8a93b8','metal',rough=.25)
    for z in(-.56,-.70,-.84): torus((0,0,z),.27-(.03 if z<-.8 else 0),.085,g)
    ball((0,0,-.95),.20,(1,1,.5),mat('k','#4a3a5c','vinyl')); w=mat('w','#ff7a00','glow',emit=1.5); tube([(-.22,-.58,.05),(-.13,-.68,.32),(0,-.70,.16),(.13,-.68,.32),(.22,-.58,.05)],.05,w)
@reg
def chopsticks():
    scene(t=(0,0,0)); r=mat('r','#c9201a','vinyl','#ff5a3c',rough=.15,coat=1); g=mat('g','#ffcf3d','vinyl',rough=.15,coat=1)
    for a,b in(((-.88,-.05,.62),(.52,-.05,-.72)),((-.50,.1,.95),(.70,.1,-.58))):
        A,B=Vector(a),Vector(b); tube([A,A.lerp(B,.5),B],.135,r,radii=[1.15,.9,.55]); tube([A.lerp(B,.10),A.lerp(B,.14)],.165,g); tube([A.lerp(B,.20),A.lerp(B,.23)],.155,g)
    n=mat('n','#ffc02e','vinyl',rough=.12,coat=1); tube([(.40,-.18,-.45),(.62,-.25,-.42),(.80,-.2,-.60),(.72,-.2,-.86),(.45,-.2,-.90),(.30,-.2,-.72),(.10,-.2,-.80),(-.12,-.2,-.92)],.10,n)
@reg
def peek():
    scene(ortho=2.4); f=mat('f','#1f9d94','vinyl','#4fe0cf',rough=.15,coat=1); l=mat('l','#bff4ff','vinyl',rough=.05,coat=1)
    for s in(-1,1): torus((s*.54,0,0),.40,.12,f,rot=(90,0,0)); ball((s*.54,.03,0),.38,(1,.22,1),l); ball((s*.54+.02,-.09,-.01),.17,(1,.3,1.05),mat('k','#1b1230','vinyl',rough=.05)); ball((s*.54-.05,-.15,.08),.06,m=mat('h','#fff','glow',emit=2) if False else mat('h','#ffffff','glow',emit=2)); tube([(s*.94,.02,.05),(s*1.06,.15,.12)],.09,f)
    tube([(-.16,-.02,.10),(0,-.06,.17),(.16,-.02,.10)],.09,f)
@reg
def moon():
    scene(); P=[]; y=mat('y','#ffb92e','vinyl','#ffe88a',rough=.18,coat=1,emit=.2)
    tube([(.18+.68*math.cos(a),0,.68*math.sin(a)) for a in [math.radians(d) for d in range(55,310,17)]],.33,y,radii=[.12+.95*math.sin(math.pi*i/14)**.8 for i in range(15)])
    b=mat('b','#2f7fe0','vinyl'); 
    for x in(-.62,-.34): ball((x,-.33,.10),.055,(1,.5,1.15),mat('k','#3a1830','vinyl'))
    smile((-.48,-.35,-.02),.14,.05,.018); cheek((-.70,-.30,-.04),.06); cheek((-.26,-.30,-.04),.06)
    sl([(x*.26+.55,z*.26+.18) for x,z in star(5,1,.55,2)],0,.12,.05,mat('s','#fff3b8','vinyl',rough=.1,coat=1))
@reg
def bowl():
    reset((640,560),40,ortho=3.05*560/640,pitch=24,target=(0,0,.12),key=.85,fill=.9,world_strength=.5)
    red=mat('r','#c3161c','vinyl','#ff4436',rough=.14,coat=1); w=mat('w','#fff2dc','vinyl',rough=.2,coat=.8); g=mat('g','#ffc23d','vinyl',rough=.15,coat=1)
    lathe([(0,-.86),(.46,-.86),(.50,-.70),(.62,-.66),(.95,-.36),(1.18,.05),(1.27,.36),(1.24,.40),(1.17,.36),(1.08,.05),(.6,-.4),(0,-.45)],red)
    torus((0,0,.385),1.235,.05,w); torus((0,0,.12),1.215,.028,g); 
    cyl((0,0,.20),1.14,.08,mat('br','#b9540c','vinyl',rough=.08,coat=1),bevel=.02)
    cols=['#ffb629','#ffd873','#ff9a1c']; random.seed(11)
    for k in range(20):
        a0=random.random()*TAU; R0=random.uniform(.28,.86); P=[]
        for i in range(9): a=a0+i*.38; r=R0+.09*math.sin(i*1.9+k); P.append((r*math.cos(a),r*math.sin(a),.28+.17*(1-R0)+.05*math.sin(i*1.2+k)+.012*k))
        tube(P,.075,mat('n%d'%(k%3),cols[k%3],'vinyl',rough=.14,coat=1,sss=.15))
    # egg, fishcake, spring onion, nori, chopsticks with a lifted noodle
    o=ball((.42,-.50,.62),.34,(1,.8,.62),mat('e','#fff4e2','vinyl',coat=.8),rot=(28,0,-10)); ball((.43,-.62,.70),.20,(1,.7,.7),mat('y','#ff9e14','vinyl',rough=.1,coat=1,emit=.2),rot=(28,0,0))
    pts=[C(.30+.022*math.cos(12*a),a) for a in [TAU*i/120 for i in range(120)]]; slab(pts,.07,.02,mat('fw','#fff7ef','vinyl'),(-.42,-.60,.60),(48,0,-12)); 
    for k in range(5): a=TAU*k/5; q=Matrix.Rotation(math.radians(48),3,'X')@Vector((.13*math.cos(a),.13*math.sin(a),.05)); ball((-.42+q.x,-.60+q.y,.60+q.z),.062,(1,.8,1),mat('fp','#ff5f8c','vinyl'))
    for x,y in((-.05,-.74),(.12,-.62),(-.12,-.52),(.86,-.18),(-.86,-.22),(.70,.1)): torus((x,y,.56 if abs(x)<.5 else .44),.075,.03,mat('so','#5fc22e','vinyl'),rot=(random.uniform(20,60),random.uniform(-30,30),0))
    box((-.72,.42,.72),(.55,.05,.85),.02,mat('no','#1d3b2a','vinyl',rough=.35),rot=(-12,8,18)); box((-.42,.52,.76),(.5,.05,.85),.02,mat('no2','#26493a','vinyl',rough=.35),rot=(-12,0,-6))
    ch=mat('ch','#7a2417','vinyl',rough=.15,coat=1)
    for d in(0,.16): tube([(.30+d,.25,.50),(1.32+d*.6,.35,1.36+d*.2)],.05,ch,radii=[.7,1.2])
@reg
def lantern():
    scene(384,ortho=2.7); 
    r=mat('r','#ff3a22','vinyl','#ff7a3a',rough=.4,emit=.7,emit_color='#ff4a1a'); pf=[(.42,-.78)]
    for i in range(10):
        z0=-.75+i*.15; 
        for t in(0,.5): z=z0+t*.15; pf.append((.45+.50*math.sqrt(max(0,1-(z/.86)**2))+(.035 if t else -.01),z))
    pf.append((.42,.78)); lathe(pf,r); k=mat('k','#3a1420','vinyl'); g=mat('g','#ffc23d','vinyl',rough=.15,coat=1)
    cyl((0,0,.84),.46,.16,k); cyl((0,0,-.84),.46,.16,k); torus((0,0,1.02),.13,.035,g,rot=(90,0,0)); cyl((0,0,-1.03),.05,.25,g); cone((0,0,-1.22),.12,.24,.07,g)
    m=mat('w','#fff1d0','glow',emit=1.1)   # noodle mark
    for z,s in((.16,1),(-.05,1),(-.26,1)): tube([(-.36,-.93,z),(-.18,-.99,z+.10),(0,-1.0,z),(.18,-.99,z-.10),(.36,-.93,z)],.05,m)
@reg
def soy():
    scene(384,ortho=2.5); lathe([(0,-1.0),(.50,-1.0),(.56,-.92),(.54,-.55),(.42,-.1),(.26,.28),(.22,.5),(.0,.5)],mat('g','#3a0f12','gummy',trans=.15,coat=1,sss=.1)); lathe([(0,.86),(.13,.86),(.24,.80),(.27,.55),(.27,.44),(0,.44)],mat('c','#e8372c','vinyl',coat=1)); tube([(.18,0,.68),(.38,0,.74),(.46,0,.68)],.06,mat('c2','#e8372c','vinyl'))
    lb=mat('l','#fff0d2','vinyl'); lathe([(.555,-.80),(.575,-.78),(.545,-.42),(.52,-.40)],lb); tube([(-.22,-.57,-.62),(-.1,-.60,-.54),(0,-.60,-.62),(.1,-.60,-.70),(.22,-.57,-.62)],.045,mat('q','#e8372c','vinyl'))
@reg
def oil():   # an oil jug with a handle and a pouring lip, so nobody takes it for a drink
    scene(384,ortho=2.6); g=mat('g','#e0a30f','gummy','#ffd94a',trans=.15,coat=1); lathe([(0,-1.0),(.62,-1.0),(.74,-.90),(.78,-.45),(.66,-.02),(.40,.26),(.24,.42),(.23,.62),(.33,.76),(.27,.78),(0,.70)],g)
    tube([(.22,0,.58),(.62,0,.62),(.86,0,.30),(.74,0,-.12)],.075,mat('h','#4f9c25','vinyl',coat=1)); cone((-.30,-.02,.76),.13,.26,.05,g,rot=(0,-62,0)); cyl((0,0,.80),.20,.16,mat('k','#4f9c25','vinyl',coat=1),bevel=.05); ball((0,0,.93),.12,m=mat('k2','#7cc93a','vinyl',coat=1))
    lathe([(.785,-.78),(.80,-.76),(.795,-.34),(.765,-.32)],mat('l','#fff0d2','vinyl'))
    lf=mat('gr','#4f9c25','vinyl'); ol=mat('ol','#4b7a1c','vinyl',coat=1)
    for x,z in((-.12,-.60),(.14,-.56)): ball((x,-.80,z),.13,(.85,.4,1.1),ol)
    ball((-.26,-.77,-.44),.15,(1.3,.3,.5),lf,rot=(0,28,0)); ball((.28,-.77,-.42),.15,(1.3,.3,.5),lf,rot=(0,-28,0))
@reg
def herbs():
    scene(384,ortho=2.5); lathe([(0,-1.0),(.45,-1.0),(.50,-.95),(.64,-.20),(.70,-.18),(.72,.02),(.66,.05),(.6,-.02),(0,-.05)],mat('p','#d2592b','vinyl','#ef8347',rough=.4)); random.seed(3); gs=[mat('g%d'%i,c,'vinyl',rough=.3) for i,c in enumerate(['#3f9a24','#5fc22e','#86dc46'])]
    for k in range(34):
        a=random.random()*TAU; r=random.random()**.6*.72; z=.22+.62*(1-(r/.8)**2)+random.uniform(-.08,.1); ball((r*math.cos(a),r*.7*math.sin(a)-.05,z),.23,(1.2,.42,.8),gs[k%3],rot=(random.uniform(-40,40),random.uniform(-60,60),random.uniform(-60,60)))
@reg
def steamer():
    scene(384,ortho=2.5,pitch=18); b=mat('b','#c98a3f','vinyl','#e8b266',rough=.45); d=mat('d','#9a5f24','vinyl',rough=.4)
    for z in(-.55,-.02): cyl((0,0,z),1.0,.46,b,bevel=.05); torus((0,0,z+.18),1.0,.055,d); torus((0,0,z-.18),1.0,.055,d)
    lathe([(1.0,.28),(1.03,.34),(.86,.48),(.45,.60),(0,.64)],b)
    for k in range(4): torus((0,0,.36+.07*k+.02),.90-.22*k,.022,d)
    tube([(-.16,0,.62),(-.12,0,.80),(.12,0,.80),(.16,0,.62)],.06,d)
@reg
def parasol():
    scene(448,ortho=2.7,pitch=6,t=(0,0,.05)); 
    for k in range(12):
        a0,a1=TAU*k/12,TAU*(k+1)/12; V=[];F=[]; me=bpy.data.meshes.new('p')
        for i in range(9):
            t=i/8; r=1.22*math.sin(t*1.25)/math.sin(1.25); z=.95-.78*(1-math.cos(t*1.25))/(1-math.cos(1.25)) if t>0 else .95
            for j in range(5): a=a0+(a1-a0)*j/4; bulge=1+.03*math.sin(math.pi*j/4)*t; V.append((r*bulge*math.cos(a),r*bulge*math.sin(a),z-(.05*math.sin(math.pi*j/4) if i==8 else 0)*-1))
        for i in range(8):
            for j in range(4): q=i*5+j; F.append((q,q+1,q+6,q+5))
        me.from_pydata(V,[],F); o=bpy.data.objects.new('p',me); bpy.context.scene.collection.objects.link(o); s=o.modifiers.new('s','SOLIDIFY'); s.thickness=.04; _fin(o,mat('c%d'%(k%2),['#ff5140','#fff3dc'][k%2],'vinyl',rough=.4))
    cyl((0,0,-.2),.045,2.2,mat('w','#e8c08a','vinyl'),bevel=.01); ball((0,0,1.0),.09,m=mat('y','#ffc23d','vinyl',coat=1))
@reg
def coconut():
    scene(384,ortho=2.6,pitch=14,t=(0,0,.12)); ball((0,0,-.25),.80,(1,1,.92),mat('c','#5b2d12','vinyl','#8a4b22',rough=.6,bump=(9,.7))); cyl((0,0,.36),.56,.14,mat('w','#fff7ea','vinyl',coat=.8)); cyl((0,0,.42),.46,.06,mat('m','#eaf7ff','vinyl',rough=.05,coat=1))
    tube([(.12,0,.35),(.26,0,1.05),(.52,0,1.22)],.06,mat('s','#ff4f7b','vinyl')); 
    p=mat('p','#ff5f8c','vinyl')
    for k in range(5): a=TAU*k/5+.3; x,z=C(.18,a); ball((-.40+x,-.42,.50+z),.13,(1,.5,1),p)
    ball((-.40,-.50,.50),.08,m=mat('y','#ffd34d','vinyl'))
@reg
def planet():
    scene(384,ortho=2.9); ball((0,0,0),.80,m=mat('p','#7a3cf0','vinyl','#ff7ac8',rough=.25,coat=.8)); 
    o=torus((0,0,0),1.18,.10,mat('r','#ffc94d','vinyl',rough=.15,coat=1),rot=(18,-20,0)); o.scale=(1,1,.35); m=mat('d','#ffb0e4','vinyl')
    for x,z,r in((-.32,.3,.17),(.30,-.28,.13),(.12,.45,.09)): ball((x,-math.sqrt(max(.01,.64-x*x-z*z))+.03,z),r,(1,.35,1),m)
@reg
def rocket():
    scene(384,ortho=2.9,t=(0,0,-.05)); lathe([(0,1.15),(.12,1.05),(.34,.70),(.46,.25),(.46,-.25),(.36,-.70),(0,-.70)],mat('w','#ffe9d0','vinyl','#ffffff',coat=1)); lathe([(0,1.17),(.13,1.06),(.355,.70),(.35,.66),(0,.66)],mat('r','#ff4436','vinyl',coat=1)); f=mat('f','#ff4436','vinyl',coat=1)
    for x in(-1,1): slab(chaikin([(x*.36,-.15),(x*.90,-.70),(x*.86,-1.0),(x*.32,-.68)],3),.14,.05,f)
    torus((0,-.43,.18),.21,.06,mat('y','#ffc23d','vinyl',coat=1),rot=(90,0,0)); ball((0,-.42,.18),.20,(1,.3,1),mat('b','#46c8ff','vinyl',rough=.05,coat=1)); blob([(0,0,-.90,.24),(0,0,-1.10,.15),(0,0,-1.25,.08)],mat('fl','#ffb52e','glow',emit=1.6))
@reg
def candles():
    scene(384,ortho=2.8,t=(0,0,.05)); g=mat('g','#ff9d0a','metal','#ffd23d',rough=.16); lathe([(0,-1.1),(.48,-1.1),(.46,-1.0),(.2,-.92),(.09,-.75),(.13,-.45),(.07,-.3),(.09,.1),(0,.12)],g)
    tube([(-.78,0,.10),(-.74,0,-.22),(-.40,0,-.34),(0,0,-.12),(.40,0,-.34),(.74,0,-.22),(.78,0,.10)],.065,g); w=mat('w','#fff4e0','vinyl')
    for x,h in((-.78,.12),(0,.24),(.78,.12)): cyl((x,0,h),.17,.09,g); cyl((x,0,h+.28),.10,.48,w); ball((x,0,h+.68),.10,(.8,.8,1.5),mat('f','#ffb52e','glow',emit=2.2)); ball((x,-.05,h+.64),.05,(.8,.8,1.5),mat('f2','#fff3b0','glow',emit=3))
@reg
def teapot():
    scene(384,ortho=2.7,pitch=12); b=mat('b','#1f7f8c','vinyl','#3fc7c4',rough=.12,coat=1); g=mat('g','#ffc23d','vinyl',rough=.12,coat=1); ball((0,0,-.2),.80,(1,.95,.80),b); torus((0,0,-.80),.40,.08,g); torus((0,0,.36),.34,.05,g); lathe([(.32,.38),(.24,.50),(0,.56)],b); ball((0,0,.65),.11,m=g)
    tube([(.70,0,-.25),(.98,0,-.05),(1.05,0,.25),(1.22,0,.36)],.13,b,radii=[1.5,1.1,.8,.75]); tube([(-.70,0,.12),(-1.05,0,.18),(-1.18,0,-.15),(-.95,0,-.48),(-.70,0,-.45)],.08,g)
    for k in range(6): a=TAU*k/6; x,z=C(.20,a); ball((x,-.77,-.2+z),.10,(1,.3,1),mat('p','#fff2dc','vinyl'))
    ball((0,-.79,-.2),.08,(1,.4,1),g)
@reg
def frog():
    scene(384,ortho=2.6,t=(0,0,-.02)); g=mat('g','#3f9f3a','vinyl','#8fe05a',rough=.14,coat=1); c=mat('c','#fff2cc','vinyl',coat=.8); blob([(0,0,-.45,.82,.66,.60),(0,-.05,.18,.66,.56,.50),(-.36,-.12,.58,.24),(.36,-.12,.58,.24)],g); ball((0,-.42,-.50),.52,(1,.5,.9),c)
    for s in(-1,1): eye((s*.36,-.28,.62),.20,(0,-.1)); ball((s*.62,-.50,-.90),.24,(1.3,1,.5),g); cheek((s*.46,-.50,.14),.10,'#ff8f86')
    smile((0,-.60,.20),.52,.13,.03); disc_=cyl((0,-.72,-.42),.26,.08,mat('k','#ffb41f','vinyl',coat=1),rot=(90,0,0)); torus((0,-.77,-.42),.16,.03,mat('k2','#fff0a8','vinyl'),rot=(90,0,0)); torus((0,-.12,-.12),.55,.06,mat('rd','#ef3b2d','vinyl'),rot=(8,0,0))
@reg
def radio():
    scene(384,ortho=2.6,pitch=12,t=(0,0,.12)); box((0,0,-.15),(2.0,.7,1.2),.26,mat('r','#1f9d94','vinyl','#4fd6c8',rough=.15,coat=1)); disc_=cyl((-.48,-.36,-.17),.42,.08,mat('c','#fff0d2','vinyl'),rot=(90,0,0)); 
    for r in(.30,.18,.07): torus((-.48,-.42,-.17),r,.03,mat('b','#7a4a2a','vinyl'),rot=(90,0,0))
    box((.50,-.36,.12),(.70,.08,.28),.05,mat('d','#ffb52e','glow',emit=.9)); 
    for x in(.30,.70): cyl((x,-.42,-.38),.13,.14,mat('k','#ff5a44','vinyl',coat=1),rot=(90,0,0))
    tube([(-.7,0,.42),(-.6,0,.72),(.6,0,.72),(.7,0,.42)],.06,mat('h','#fff0d2','vinyl')); tube([(.75,.1,.42),(1.05,.1,1.15)],.025,mat('a','#dfe6f5','metal')); ball((1.05,.1,1.15),.06,m=mat('a2','#ff5a44','vinyl'))
@reg
def stool():
    scene(384,ortho=2.6,pitch=14,t=(0,0,-.1)); cyl((0,0,.55),.72,.26,mat('s','#e8372c','vinyl','#ff6a52',coat=1),bevel=.12); torus((0,0,.44),.70,.06,mat('g','#ffc23d','vinyl',coat=1)); w=mat('w','#8a4b22','vinyl','#b86c36',rough=.35)
    for a in(45,135,225,315): x,y=C(.42,math.radians(a)); X,Y=C(.68,math.radians(a)); tube([(x,y,.40),(X,Y,-1.15)],.085,w)
    torus((0,0,-.45),.56,.05,w)
# ---------- hats: same camera as Udo, taller frame (512 x 704), so they drop straight on top of him ----------
def hatscene(): reset((512,704),32,ortho=2.75*704/512,pitch=8,target=(0,0,-.02+(2.75*704/512-2.75)/2*1.0),key=.76,fill=.85,world_strength=.45)
@reg
def hat_toque():
    hatscene(); w=mat('w','#ffe9d2','vinyl','#ffffff',rough=.5); cyl((0,-.05,.80),.60,.40,w,bevel=.08,rot=(-4,0,0)); torus((0,-.05,.66),.61,.05,mat('r','#e8372c','vinyl'),rot=(-4,0,0))
    blob([(0,0,1.22,.52)]+[(.46*math.cos(a),.40*math.sin(a),1.16+.06*(k%2),.36) for k,a in enumerate([TAU*i/7+.2 for i in range(7)])]+[(0,0,1.45,.40)],w,res=.05)
@reg
def hat_boater():
    hatscene(); s=mat('s','#e8a93a','vinyl','#ffd980',rough=.5); cyl((0,-.08,.70),.96,.09,s,bevel=.04,rot=(8,0,0)); cyl((0,-.10,.92),.58,.42,s,bevel=.07,rot=(8,0,0)); cyl((0,-.09,.82),.60,.17,mat('g','#2f9a3f','vinyl'),bevel=.02,rot=(8,0,0)); 
    for z in(.0,): torus((0,-.08,.72),.80,.02,mat('d','#c98423','vinyl'),rot=(8,0,0))
@reg
def hat_leaf():
    hatscene(); g=mat('g','#2f8f2a','vinyl','#8fe05a',rough=.25,coat=.7); pf=[(0,1.10),(.10,1.06),(.45,.88),(.85,.64),(1.06,.50),(1.05,.46),(.80,.58),(.4,.80),(0,1.0)]; o=lathe(pf,g); o.location=(0,-.08,0); o.rotation_euler=(math.radians(4),0,0)
    for k in range(11): a=TAU*k/11+.14; P=[(r*math.cos(a),r*math.sin(a)-.08,z+.012-.02*math.sin(a)*0) for r,z in((.10,1.07),(.45,.885),(.85,.645),(1.02,.525))]; P=[(x,y,z+ (y+.08)*.07) for x,y,z in P]; tube(P,.022,mat('v','#c9f58a','vinyl'),radii=[1.2,1,.8,.3])
    tube([(0,-.06,1.05),(.05,-.06,1.25),(.20,-.06,1.36)],.055,mat('st','#5fb53a','vinyl'))
@reg
def hat_shades():
    hatscene(); k=mat('k','#241433','vinyl','#4a2f78',rough=.05,coat=1); f=mat('f','#ff5140','vinyl',coat=1)
    for s in(-1,1): slab([(s*.33+x*.30,z*.25) for x,z in [(math.copysign(abs(math.cos(a))**.7,math.cos(a)),math.copysign(abs(math.sin(a))**.7,math.sin(a))) for a in [TAU*i/60 for i in range(60)]]],.10,.05,f,(0,-1.02,.19)); slab([(s*.33+x*.235,z*.185) for x,z in [(math.copysign(abs(math.cos(a))**.7,math.cos(a)),math.copysign(abs(math.sin(a))**.7,math.sin(a))) for a in [TAU*i/60 for i in range(60)]]],.05,.03,k,(0,-1.10,.19))
    tube([(-.08,-1.03,.24),(0,-1.07,.27),(.08,-1.03,.24)],.045,f)
    for s in(-1,1): o=tube([(s*.18,-1.16,.26),(s*.18+.12,-1.16,.33)],.02,mat('hl','#ffffff','glow',emit=1.5)); o=tube([(s*.33-.10,-1.16,.10+.10),(s*.33+.0,-1.16,.10+.19)],.022,mat('hl','#ffffff','glow',emit=1.2))
@reg
def hat_antenna():
    hatscene(); b=mat('b','#8d6bff','vinyl',coat=1); tube([(-.86,-.12,.42),(-.66,-.16,.80),(0,-.2,1.06),(.66,-.16,.80),(.86,-.12,.42)],.085,b)
    for s in(-1,1): tube([(s*.36,-.18,.98),(s*.42,-.18,1.25),(s*.58,-.18,1.48)],.04,b); slab([(s*.62+x*.24,1.62+z*.24) for x,z in star(5,1,.55,2)],.12,.06,mat('y','#ffb800','vinyl','#ffe35c',rough=.12,coat=1,emit=.25),(0,-.18,0))
@reg
def hat_crown():
    hatscene(); g=mat('g','#ff9d0a','vinyl','#ffd23d',rough=.12,coat=1); V=[];F=[]
    for i in range(120): a=TAU*i/120; h=.22+.42*abs(math.cos(5*a/2))**1.6; V+=[(.56*math.sin(a),-.56*math.cos(a)-.05,.72),(.68*math.sin(a),-.68*math.cos(a)-.05,.72+h)]
    for i in range(120): j=(i+1)%120; F.append((2*i,2*j,2*j+1,2*i+1))
    me=bpy.data.meshes.new('c'); me.from_pydata(V,[],F); o=bpy.data.objects.new('c',me); bpy.context.scene.collection.objects.link(o); m=o.modifiers.new('s','SOLIDIFY'); m.thickness=.10; b=o.modifiers.new('b','BEVEL'); b.width=.035; b.segments=4; _fin(o,g)
    torus((0,-.05,.72),.585,.10,g); ball((0,-.05,.86),.50,(1,1,.7),mat('v','#c3164a','clay'))
    for k in(-1,0,1): a=TAU*k/5; ball((.70*math.sin(a),-.70*math.cos(a)-.05,1.40),.10,m=mat('j%d'%k,['#46c8ff','#ff3f5e','#46c8ff'][k+1],'vinyl',rough=.08,coat=1)); ball((.62*math.sin(a),-.66*math.cos(a)-.05,.74),.085,(1,.6,1),mat('q%d'%k,['#ff3f5e','#46c8ff','#ff3f5e'][k+1],'vinyl',rough=.08,coat=1))
from kit3d import _fin
REDO=['star_won','star_empty','cloche','oil','moon']   # improved after the first batch
if __name__=='__main__':
    # one run renders everything that is still missing, named ones first
    todo=[n for n in sys.argv[1:] if n in R]+[n for n in R if n not in sys.argv[1:]]
    for n in todo:
        f=OUT+n+'.png'; mark=OUT+'.'+n+'.v2'
        if os.path.exists(f) and not (n in REDO and not os.path.exists(mark)): continue
        try:
            R[n](); render(f)
            if n in REDO: open(mark,'w').close()
        except Exception:
            import traceback; print('FAILED',n); traceback.print_exc()
        sys.stdout.flush()
