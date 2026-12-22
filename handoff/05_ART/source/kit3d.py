"""kit3d - pre-rendered glossy "toy" sprites for 2D games (Blender Cycles, CPU).
Import from a script run as:  studio/tools/r3d your_script.py
Units: a character is about 2 units tall, centred near origin. Camera looks along +Y (from -Y), Z is up, X right.
"""
import bpy, math, os, random
from mathutils import Vector, Matrix, noise

# ---------- colour ----------
def hexc(h, a=1.0):
    h = h.lstrip('#'); c = [int(h[i:i+2], 16)/255 for i in (0, 2, 4)]
    return tuple((x/12.92 if x <= .04045 else ((x+.055)/1.055)**2.4) for x in c) + (a,)
def mix(a, b, t):
    a, b = a.lstrip('#'), b.lstrip('#')
    return '#' + ''.join('%02x' % round(int(a[i:i+2],16)*(1-t)+int(b[i:i+2],16)*t) for i in (0,2,4))
def darker(h, t=.3): return mix(h, '#1a1030', t)
def lighter(h, t=.3): return mix(h, '#ffffff', t)

# ---------- scene ----------
def reset(res=512, samples=48, ortho=2.6, pitch=8, yaw=0, target=(0,0,0), world='#cfd8ff', world_strength=.55,
          key=1.0, fill=1.0, rim=1.0, exposure=0.0, look='AgX - Punchy', view='Standard'):
    """Fresh scene. ortho = visible height in units. pitch = camera degrees above horizon (0 = straight front, 90 = top down)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'; c = s.cycles
    c.device = 'CPU'; c.use_denoising = True
    _big = max(res) if isinstance(res, tuple) else res   # the denoiser makes 16 samples look like 48 at sprite size; keeps the shared queue moving
    c.samples = min(samples, 16 if _big <= 720 else 32); c.use_adaptive_sampling = True; c.adaptive_threshold = .03
    try: c.denoiser = 'OPENIMAGEDENOISE'
    except Exception: pass
    c.max_bounces = 5; c.transparent_max_bounces = 6; c.caustics_reflective = c.caustics_refractive = False
    s.render.film_transparent = True
    rx, ry = (res if isinstance(res, tuple) else (res, res))
    s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = rx, ry, 100
    s.render.image_settings.file_format = 'PNG'; s.render.image_settings.color_mode = 'RGBA'
    s.view_settings.view_transform = view
    if view == 'AgX':
        try: s.view_settings.look = look
        except Exception: pass
    s.view_settings.exposure = exposure
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True
    nt = w.node_tree; bg = nt.nodes.get('Background') or nt.nodes.new('ShaderNodeBackground')
    bg.inputs[0].default_value = hexc(world); bg.inputs[1].default_value = world_strength
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); s.collection.objects.link(cam); s.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = ortho * max(1, rx/ry)
    p, y = math.radians(pitch), math.radians(yaw); d = 12; t = Vector(target)
    cam.location = t + Vector((math.sin(y)*math.cos(p)*d, -math.cos(y)*math.cos(p)*d, math.sin(p)*d))
    cam.rotation_euler = (t-cam.location).to_track_quat('-Z', 'Y').to_euler()
    if pitch >= 89: cam.rotation_euler = (0, 0, y)
    def area(name, loc, size, power, col):
        l = bpy.data.lights.new(name, 'AREA'); l.energy = power; l.size = size; l.color = hexc(col)[:3]
        o = bpy.data.objects.new(name, l); s.collection.objects.link(o)
        off = cam.matrix_world if False else None
        # light rig is camera relative so every sprite of a game is lit identically
        rot = cam.rotation_euler.to_matrix(); o.location = t + rot @ Vector(loc)
        o.rotation_euler = (t-o.location).to_track_quat('-Z', 'Y').to_euler(); return o
    area('key',  (-3.2, 4.6, 5.0), 3.2, 430*key, '#fff4e2')     # big soft key, top-left
    area('fill', (4.6, .4, 4.2), 4.5, 130*fill, '#cfe0ff')      # cool fill, right
    area('rim',  (3.2, 3.4, -4.2), 2.4, 420*rim, '#ffffff')     # rim from behind, top-right
    area('rimL', (-4.2, .6, -3.4), 2.4, 200*rim, '#ffd9f2')
    return s

def render(path, trim=False):
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    s = bpy.context.scene; s.render.filepath = os.path.abspath(path)
    bpy.ops.render.render(write_still=True)
    if trim:
        from PIL import Image
        im = Image.open(path); b = im.getchannel('A').point(lambda v: 255 if v > 6 else 0).getbbox(); im.crop(b).save(path)
    print('rendered', path)

# ---------- materials ----------
def mat(name, color, kind='vinyl', color2=None, **kw):
    """kind: vinyl (glossy toy) | clay (soft matte) | gummy (translucent jelly) | glass | metal | glow | wool | flat
    color2 gives a bottom->top gradient (color bottom, color2 top) over the object's own height."""
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); I = b.inputs
    def S(k, v):
        if k in I: I[k].default_value = v
    S('Base Color', hexc(color))
    P = dict(vinyl=dict(r=.26, coat=.6, cr=.08, sss=.06), clay=dict(r=.62, coat=.0, cr=.3, sss=.12),
             gummy=dict(r=.12, coat=.8, cr=.05, sss=.45, tr=.25), glass=dict(r=.03, coat=0, cr=0, sss=0, tr=1.0),
             metal=dict(r=.22, coat=.2, cr=.1, sss=0, me=1.0), glow=dict(r=.5, coat=0, cr=0, sss=0),
             wool=dict(r=.95, coat=0, cr=0, sss=.15), flat=dict(r=1, coat=0, cr=0, sss=0))[kind]
    S('Roughness', kw.get('rough', P['r'])); S('Coat Weight', kw.get('coat', P['coat'])); S('Coat Roughness', P['cr'])
    S('Subsurface Weight', kw.get('sss', P['sss'])); S('Subsurface Radius', kw.get('sssr', (.25, .12, .08))); S('Subsurface Scale', .35)
    S('Transmission Weight', kw.get('trans', P.get('tr', 0))); S('Metallic', P.get('me', 0)); S('IOR', kw.get('ior', 1.42))
    if 'alpha' in kw: S('Alpha', kw['alpha'])
    if kind == 'glow' or 'emit' in kw:
        S('Emission Color', hexc(kw.get('emit_color', color))); S('Emission Strength', kw.get('emit', 1.6))
    if kind == 'wool': S('Sheen Weight', .8); S('Sheen Roughness', .4)
    if color2:
        tc = nt.nodes.new('ShaderNodeTexCoord'); sp = nt.nodes.new('ShaderNodeSeparateXYZ'); r = nt.nodes.new('ShaderNodeValToRGB')
        r.color_ramp.elements[0].color = hexc(color); r.color_ramp.elements[1].color = hexc(color2)
        r.color_ramp.elements[0].position = kw.get('g0', .15); r.color_ramp.elements[1].position = kw.get('g1', .85)
        nt.links.new(tc.outputs['Generated'], sp.inputs[0]); nt.links.new(sp.outputs[2], r.inputs[0]); nt.links.new(r.outputs[0], I['Base Color'])
    if 'bump' in kw:   # surface texture, e.g. bump=(scale, strength)
        n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = kw['bump'][0]; bp = nt.nodes.new('ShaderNodeBump')
        bp.inputs['Strength'].default_value = kw['bump'][1]; nt.links.new(n.outputs[0], bp.inputs['Height']); nt.links.new(bp.outputs[0], I['Normal'])
    return m

# ---------- geometry (every helper returns the object) ----------
def _fin(o, m, smooth=True):
    if m: o.data.materials.clear(); o.data.materials.append(m)
    if smooth and hasattr(o.data, 'polygons'):
        for p in o.data.polygons: p.use_smooth = True
    return o
def ball(loc=(0,0,0), r=1, scale=(1,1,1), m=None, rot=(0,0,0), seg=48):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=seg//2, radius=r, location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.object; o.scale = scale; return _fin(o, m)
def box(loc=(0,0,0), size=(1,1,1), bevel=.12, m=None, rot=(0,0,0), seg=6):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=[math.radians(a) for a in rot]); o = bpy.context.object
    o.scale = size; bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel: b = o.modifiers.new('b', 'BEVEL'); b.width = min(bevel, min(size)*.499); b.segments = seg; b.limit_method = 'NONE'
    return _fin(o, m)
def cone(loc=(0,0,0), r=.2, h=.5, r2=0.0, m=None, rot=(0,0,0), seg=24, bevel=0):
    bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r, radius2=r2, depth=h, location=loc, rotation=[math.radians(a) for a in rot]); o = bpy.context.object
    if bevel: b = o.modifiers.new('b', 'BEVEL'); b.width = bevel; b.segments = 4; b.limit_method = 'ANGLE'
    return _fin(o, m)
def cyl(loc=(0,0,0), r=.5, h=1, m=None, rot=(0,0,0), bevel=.05, seg=64): return cone(loc, r, h, r, m, rot, seg, bevel)
def torus(loc=(0,0,0), R=.5, r=.1, m=None, rot=(0,0,0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=64, minor_segments=24, location=loc, rotation=[math.radians(a) for a in rot])
    return _fin(bpy.context.object, m)
def tube(pts, r=.1, m=None, radii=None, closed=False, res=12):
    """Smooth round tube through 3D points. radii = per point multipliers for tapering."""
    cu = bpy.data.curves.new('t', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = 8; cu.resolution_u = res; cu.use_fill_caps = True
    sp = cu.splines.new('BEZIER'); sp.bezier_points.add(len(pts)-1); sp.use_cyclic_u = closed
    for i, (bp, p) in enumerate(zip(sp.bezier_points, pts)):
        bp.co = p; bp.handle_left_type = bp.handle_right_type = 'AUTO'; bp.radius = radii[i] if radii else 1
    o = bpy.data.objects.new('t', cu); bpy.context.scene.collection.objects.link(o)
    if m: cu.materials.append(m)
    if not closed:
        for p, k in ((pts[0], radii[0] if radii else 1), (pts[-1], radii[-1] if radii else 1)):
            if k > .05: ball(p, r*k, m=m, seg=24)
    return o
def blob(parts, m=None, res=.05, smooth=8):
    """Melt several balls into one smooth body. parts = [(x,y,z, r) or (x,y,z, rx,ry,rz)]. Best way to make soft characters."""
    obs = [ball(p[:3], 1, (p[3],)*3 if len(p) == 4 else p[3:6]) for p in parts]
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1: bpy.ops.object.join()
    o = bpy.context.object; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    r = o.modifiers.new('r', 'REMESH'); r.mode = 'VOXEL'; r.voxel_size = res; r.use_smooth_shade = True
    sm = o.modifiers.new('s', 'SMOOTH'); sm.factor = .6; sm.iterations = smooth
    sb = o.modifiers.new('u', 'SUBSURF'); sb.levels = sb.render_levels = 1
    return _fin(o, m)
def lathe(profile, m=None, loc=(0,0,0), steps=72, smooth=True):
    """Revolve [(radius, z), ...] around Z: cups, jars, bowls, bells, mushrooms."""
    me = bpy.data.meshes.new('l'); V=[]; F=[]; n=len(profile)
    for i in range(steps):
        a = 2*math.pi*i/steps
        V += [(r*math.cos(a), r*math.sin(a), z) for r, z in profile]
    for i in range(steps):
        for j in range(n-1):
            a, b = i*n+j, ((i+1) % steps)*n+j; F.append((a, b, b+1, a+1))
    me.from_pydata(V, [], F); me.update(); o = bpy.data.objects.new('l', me); o.location = loc
    bpy.context.scene.collection.objects.link(o); _fin(o, m, smooth)
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.remove_doubles(threshold=.0005); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT'); return o
def slab(outline, depth=.2, bevel=.05, m=None, loc=(0,0,0), rot=(90,0,0), holes=()):
    """Extrude a 2D outline [(x,y),...] into a bevelled plate (stars, hearts, leaves, badges). Default stands facing the camera."""
    cu = bpy.data.curves.new('s', 'CURVE'); cu.dimensions = '2D'; cu.fill_mode = 'BOTH'; cu.extrude = depth/2; cu.bevel_depth = bevel; cu.bevel_resolution = 6
    for pts in (outline, *holes):
        sp = cu.splines.new('POLY'); sp.points.add(len(pts)-1); sp.use_cyclic_u = True
        for p, q in zip(sp.points, pts): p.co = (q[0], q[1], 0, 1)
    o = bpy.data.objects.new('s', cu); o.location = loc; o.rotation_euler = [math.radians(a) for a in rot]
    bpy.context.scene.collection.objects.link(o)
    if m: cu.materials.append(m)
    return o
def star(n=5, R=1, r=.55, soft=4):
    pts = [((R if i % 2 == 0 else r)*math.sin(math.pi*i/n), (R if i % 2 == 0 else r)*math.cos(math.pi*i/n)) for i in range(2*n)]
    return chaikin(pts, soft)
def heart(s=1, n=60):
    return [(s*.062*16*math.sin(t)**3, s*.062*(13*math.cos(t)-5*math.cos(2*t)-2*math.cos(3*t)-math.cos(4*t))) for t in [2*math.pi*i/n for i in range(n)]]
def chaikin(p, k=3):
    for _ in range(k):
        q = []
        for i in range(len(p)):
            a, b = p[i], p[(i+1) % len(p)]; q += [(a[0]*.75+b[0]*.25, a[1]*.75+b[1]*.25), (a[0]*.25+b[0]*.75, a[1]*.25+b[1]*.75)]
        p = q
    return p
def text3d(s, font, size=1, depth=.18, bevel=.03, m=None, loc=(0,0,0), rot=(90,0,0), spacing=1.0):
    cu = bpy.data.curves.new('x', 'FONT'); cu.body = s; cu.font = bpy.data.fonts.load(os.path.abspath(font)); cu.size = size; cu.extrude = depth/2
    cu.bevel_depth = bevel; cu.bevel_resolution = 5; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.space_character = spacing
    o = bpy.data.objects.new('x', cu); o.location = loc; o.rotation_euler = [math.radians(a) for a in rot]; bpy.context.scene.collection.objects.link(o)
    if m: cu.materials.append(m)
    return o
def sphere_pts(n, seed=1):
    """n even directions on the unit sphere (fibonacci), slightly jittered."""
    random.seed(seed); g = math.pi*(3-5**.5); out=[]
    for i in range(n):
        z = 1-2*(i+.5)/n; r = math.sqrt(1-z*z); a = g*i+random.uniform(-.08,.08); out.append(Vector((r*math.cos(a), r*math.sin(a), z)))
    return out
def aim(o, d):
    """Point an object's +Z along direction d."""
    o.rotation_euler = Vector(d).to_track_quat('Z', 'Y').to_euler(); return o

# ---------- faces ----------
def eye(loc, r=.16, look=(0,0), iris=None, lid=0, squash=1.12, white=True):
    """Big glossy toy eye facing the camera (-Y). look=(x,z) -1..1. lid 0 open .. 1 closed (sleepy)."""
    x,y,z = loc; W = mat('ew','#ffffff','vinyl',sss=0,rough=.15); K = mat('ek','#1b1230','vinyl',sss=0,rough=.08); H = mat('eh','#ffffff','glow',emit=2.2)
    if white: ball((x,y,z), r, (1,.55,squash), W); pr=.66
    else: pr=1.0
    px, pz = x+look[0]*r*.26, z+look[1]*r*.26; fy = y-r*(.45 if white else .05)
    if iris: ball((px,fy,pz), r*(pr+.06), (1,.32,squash), mat('ei',iris,'vinyl',sss=0)); ball((px,fy-r*.12,pz), r*pr*.72, (1,.3,squash), K)
    else: ball((px,fy,pz), r*pr, (1,.36,squash), K)
    hy = fy-r*pr*.36
    ball((px-r*.2,hy,pz+r*.27), r*.2, (1,.4,1), H); ball((px+r*.2,hy+.01,pz-r*.22), r*.09, (1,.4,1), H)
    return (px,fy,pz)
def lid(loc, r, m, amount=.45):
    """Half-closed eyelid: call after eye() with the skin material."""
    x,y,z = loc; o = ball((x,y-.01,z+r*(1.12-amount*.9)*.52), r*1.1, (1,.72,.72*amount+.25), m); return o
def smile(loc, w=.3, h=.12, r=.028, m=None, open=0, tongue='#ff7d8e'):
    """Curved smile line at loc, or open mouth when open>0."""
    x,y,z = loc; m = m or mat('mo','#3a1830','vinyl',sss=0)
    if open:
        ball((x,y,z-h*.4), 1, (w*.5,.05,h*.5+open*.12), m); ball((x,y-.03,z-h*.55-open*.08), 1, (w*.28,.035,h*.2+open*.05), mat('to',tongue,'vinyl'))
    else: tube([(x-w/2,y+.02,z),(x-w*.27,y,z-h*.8),(x,y-.01,z-h),(x+w*.27,y,z-h*.8),(x+w/2,y+.02,z)], r, m)
def cheek(loc, r=.1, color='#ff8fa3'): return ball(loc, r, (1.15,.25,.75), mat('ck',color,'clay',rough=.8))
