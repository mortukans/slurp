"""raw_store/logo.png -> finished wordmark with dark edge, depth and the ribbon. usage: python3 compose_logo.py <raw logo> <font DynaPuff> <out folder>"""
import sys, numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageEnhance, ImageFilter
from scipy.ndimage import distance_transform_edt as edt
raw, font, out = sys.argv[1:4]
def grade(im, s=1.25, c=1.08, b=1.05):
    a = im.getchannel('A'); r = im.convert('RGB'); r = ImageEnhance.Color(r).enhance(s); r = ImageEnhance.Contrast(r).enhance(c); r = ImageEnhance.Brightness(r).enhance(b); r.putalpha(a); return r
def grow(a, r):                       # smooth outline: alpha of everything within r pixels
    d = edt(np.asarray(a) < 128); return Image.fromarray((np.clip(r + .5 - d, 0, 1) * 255).astype('uint8'))
def layer(size, mask, col): i = Image.new('RGBA', size, col); i.putalpha(mask); return i
L = grade(Image.open(raw).convert('RGBA')); L = L.crop(L.getbbox()); k = 2100 / L.width; L = L.resize((2100, round(L.height * k)), Image.LANCZOS)
P = 120; W, H = L.width + 2 * P, L.height + 2 * P + 60; A = Image.new('L', (W, H)); A.paste(L.getchannel('A'), (P, P))
E1 = grow(A, 34); E2 = grow(A, 50)
def word(shadow=True):
    c = Image.new('RGBA', (W, H))
    if shadow: s = Image.new('L', (W, H)); s.paste(E2, (0, 66)); c.alpha_composite(layer((W, H), s.filter(ImageFilter.GaussianBlur(26)).point(lambda v: int(v * .55)), '#1a0418'))
    dep = np.zeros((H, W), 'uint8'); e = np.asarray(E2)
    for dy in range(0, 46): dep[dy:] = np.maximum(dep[dy:], e[:H - dy])
    c.alpha_composite(layer((W, H), Image.fromarray(dep), '#4a0612')); c.alpha_composite(layer((W, H), E2, '#7d0f1b')); 
    lt = Image.new('L', (W, H)); lt.paste(E1, (0, 0)); c.alpha_composite(layer((W, H), lt, '#b3182a'))
    ins = grow(A, 24); c.alpha_composite(layer((W, H), ins, '#7d0f1b'))
    c.alpha_composite(L, (P, P)); return c
w = word(); w.crop(w.getbbox()).save(out + '/logo-slurp.png', optimize=True)
# ribbon
S = 4; f = ImageFont.truetype(font, 150); tw = f.getlength('Noodle Escape'); rw, rh = int(tw + 170), 236
R = Image.new('RGBA', (rw + 120, rh + 130)); d = ImageDraw.Draw(R)
def rr(img, box, r, col): m = Image.new('L', (img.width * 2, img.height * 2)); ImageDraw.Draw(m).rounded_rectangle([v * 2 for v in box], r * 2, fill=255); m = m.resize(img.size, Image.LANCZOS); return layer(img.size, m, col), m
sh = rr(R, (60, 74, 60 + rw, 74 + rh), 80, '#1a0418')[1].filter(ImageFilter.GaussianBlur(18)).point(lambda v: int(v * .5)); R.alpha_composite(layer(R.size, sh, '#1a0418'))
R.alpha_composite(rr(R, (50, 26, 70 + rw, 64 + rh), 88, '#5a0a14')[0]); R.alpha_composite(rr(R, (60, 36, 60 + rw, 48 + rh), 80, '#941119')[0])
m = rr(R, (60, 36, 60 + rw, 24 + rh), 80, '#fff')[1]; g = np.zeros((R.height, R.width, 4), 'uint8'); t = np.clip((np.arange(R.height) - 36) / rh, 0, 1)[:, None]; a, b = np.array([255, 122, 90]), np.array([221, 46, 37]); g[..., :3] = (a * (1 - t) + b * t)[:, None, :].reshape(R.height, 1, 3); g = Image.fromarray(g); g.putalpha(m); R.alpha_composite(g)
R.alpha_composite(rr(R, (96, 50, 24 + rw, 66), 8, (255, 255, 255, 120))[0].point(lambda v: v) if False else layer(R.size, rr(R, (100, 50, 20 + rw, 64), 7, '#fff')[1].point(lambda v: int(v * .5)), '#ffffff'))
d = ImageDraw.Draw(R); cx, cy = 60 + rw / 2, 28 + rh / 2 
d.text((cx, cy + 9), 'Noodle Escape', font=f, fill='#7d0f1b', anchor='mm', stroke_width=5, stroke_fill='#7d0f1b'); d.text((cx, cy), 'Noodle Escape', font=f, fill='#fffaf0', anchor='mm')
F = Image.new('RGBA', (W, H + 210)); F.alpha_composite(R, (int(W * .405 - R.width / 2), H - 262)); F.alpha_composite(w)
# the leg of the p stays in front of the ribbon
F.crop(F.getbbox()).save(out + '/logo-slurp-full.png', optimize=True); print(Image.open(out + '/logo-slurp.png').size, Image.open(out + '/logo-slurp-full.png').size)
