#!/usr/bin/env python3
"""Phone texture pass (Jan 2027): sets Godot import settings so textures are small on disk and in phone memory.
3D textures (city photos, props, character/enemy skins): VRAM compressed (ETC2/ASTC on phones) + mipmaps.
Enemy/extra skins capped at 1024 px. Big 2D photos (menus, portraits): lossy WebP, capped at 1280 px.
Run from the repo root, then `godot --headless --import`."""
import glob, re, os
def setp(path, **kv):
    t = open(path).read()
    for k, v in kv.items():
        key = k.replace('__', '/')
        if re.search(r'^%s=' % re.escape(key), t, re.M):
            t = re.sub(r'^%s=.*$' % re.escape(key), '%s=%s' % (key, v), t, flags=re.M)
        else:
            t = t.rstrip('\n') + '\n%s=%s\n' % (key, v)
    open(path, 'w').write(t)
IMG = ('.png.import', '.jpg.import', '.jpeg.import', '.webp.import')
def imports(pattern):
    return [p for p in glob.glob(pattern, recursive=True) if p.lower().endswith(IMG) and '/mixamo/' not in p]
SKIN = re.compile(r'(_Image_\d+|_tex|_coloured_\d+|_albedo|camo_)', re.I)
n3d = n2d = 0
for p in imports('assets/city/**/*') + [q for q in imports('assets/characters/**/*') + imports('assets/cast/**/*') if SKIN.search(q)]:
    cap = 1024 if ('/cast/' in p) else 0
    setp(p, compress__mode=2, mipmaps__generate='true', process__size_limit=cap)
    n3d += 1
UI = imports('assets/ui/home/*') + imports('assets/ui/missions/*') + imports('assets/ui/lobby_background*') \
   + imports('assets/brand/bq_splash_background*') \
   + [q for q in imports('assets/characters/**/*') if not SKIN.search(q)]
for p in UI:
    setp(p, compress__mode=1, compress__lossy_quality=0.82, process__size_limit=1280)
    n2d += 1
print('3D textures ->VRAM:', n3d, ' 2D photos ->lossy:', n2d)
