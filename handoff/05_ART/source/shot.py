"""shot.py - drive a page and take screenshots.
from shot import page
with page('games/slurp/proto/index.html', w=390, h=844, dsf=3) as p:   # App Store 6.9": w=440,h=956,dsf=3 -> 1320x2868
    p.evaluate("__game.goto('play',{level:12})"); p.wait_for_timeout(500); p.screenshot(path='x.png')
p.errors holds console errors / exceptions."""
from contextlib import contextmanager
from playwright.sync_api import sync_playwright
import os
@contextmanager
def page(path, w=390, h=844, dsf=3, touch=True):
    with sync_playwright() as pw:
        b=pw.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--no-sandbox','--allow-file-access-from-files'])
        c=b.new_context(viewport={'width':w,'height':h}, device_scale_factor=dsf, has_touch=touch, is_mobile=True)
        p=c.new_page(); p.errors=[]
        p.on('console', lambda m: p.errors.append(m.text) if m.type=='error' else None); p.on('pageerror', lambda e: p.errors.append(str(e)))
        p.goto(path if '://' in path else 'file://'+os.path.abspath(path)); p.wait_for_timeout(400)
        yield p
        b.close()
