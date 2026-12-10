import math, os, sys, json
import cairocffi as cairo

INK=(0x22/255,0x18/255,0x4A/255); YEL=(1,0xD2/255,0x3F/255); PINK=(1,0x7A/255,0xB6/255)
PUR=(0x6A/255,0x45/255,0xF5/255); MINT=(0x6E/255,0xE7/255,0xB7/255); ORANGE=(1,0xB0/255,0x20/255)

def sun(ctx, cx, cy, s):
    """Smiling sun, drawn on a 1024 grid around (cx,cy) scaled by s. Extent radius ~410*s."""
    ctx.save(); ctx.translate(cx, cy); ctx.scale(s, s)
    ctx.set_line_join(cairo.LINE_JOIN_ROUND); ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    # rays: 12 rounded capsules
    for i in range(12):
        a = i * math.pi / 6 + math.pi / 12
        r1, r2 = 300, 395 if i % 2 == 0 else 370
        x1, y1 = r1*math.cos(a), r1*math.sin(a); x2, y2 = r2*math.cos(a), r2*math.sin(a)
        ctx.move_to(x1, y1); ctx.line_to(x2, y2)
        ctx.set_source_rgb(*INK); ctx.set_line_width(84); ctx.stroke_preserve()
        ctx.set_source_rgb(*YEL); ctx.set_line_width(50); ctx.stroke()
    # face disc
    ctx.arc(0, 0, 262, 0, 2*math.pi); ctx.set_source_rgb(*YEL); ctx.fill_preserve()
    ctx.set_source_rgb(*INK); ctx.set_line_width(26); ctx.stroke()
    # warm inner glow ring
    ctx.arc(0, 0, 205, math.pi*0.15, math.pi*0.85); ctx.set_source_rgb(*ORANGE); ctx.set_line_width(14); ctx.stroke()
    # shine
    ctx.save(); ctx.translate(-120, -150); ctx.rotate(-0.6); ctx.scale(1, 0.45)
    ctx.arc(0, 0, 60, 0, 2*math.pi); ctx.restore(); ctx.set_source_rgba(1,1,1,0.75); ctx.fill()
    # eyes
    for ex in (-88, 88):
        ctx.save(); ctx.translate(ex, -38); ctx.scale(1, 1.25); ctx.arc(0, 0, 27, 0, 2*math.pi); ctx.restore()
        ctx.set_source_rgb(*INK); ctx.fill()
        ctx.arc(ex+8, -50, 8, 0, 2*math.pi); ctx.set_source_rgb(1,1,1); ctx.fill()
    # cheeks
    for chx in (-150, 150):
        ctx.arc(chx, 50, 34, 0, 2*math.pi); ctx.set_source_rgb(*PINK); ctx.fill()
    # smile
    ctx.move_to(-105, 45); ctx.curve_to(-60, 150, 60, 150, 105, 45)
    ctx.set_source_rgb(*INK); ctx.set_line_width(28); ctx.stroke()
    ctx.restore()

def rounded(ctx, x, y, w, h, r):
    ctx.new_sub_path()
    ctx.arc(x+w-r, y+r, r, -math.pi/2, 0); ctx.arc(x+w-r, y+h-r, r, 0, math.pi/2)
    ctx.arc(x+r, y+h-r, r, math.pi/2, math.pi); ctx.arc(x+r, y+r, r, math.pi, 1.5*math.pi); ctx.close_path()

def render(mode, size, path):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size); ctx = cairo.Context(surf)
    k = size / 1024; ctx.scale(k, k)
    if mode == 'full':
        rounded(ctx, 8, 8, 1008, 1008, 230); ctx.set_source_rgb(*PUR); ctx.fill_preserve()
        ctx.save(); ctx.clip()
        ctx.arc(900, 130, 210, 0, 2*math.pi); ctx.set_source_rgb(*PINK); ctx.fill()
        ctx.arc(120, 930, 170, 0, 2*math.pi); ctx.set_source_rgb(*MINT); ctx.fill()
        ctx.restore()
        rounded(ctx, 8, 8, 1008, 1008, 230); ctx.set_source_rgb(*INK); ctx.set_line_width(16); ctx.stroke()
        sun(ctx, 512, 512, 1.0)
    elif mode == 'foreground':   # adaptive icon: keep inside the 66/108 safe circle
        sun(ctx, 512, 512, 0.305*1024/410)
    elif mode == 'logo':
        sun(ctx, 512, 512, 500/410)
    elif mode == 'background':
        ctx.rectangle(0, 0, 1024, 1024); ctx.set_source_rgb(*PUR); ctx.fill()
        ctx.arc(860, 170, 200, 0, 2*math.pi); ctx.set_source_rgb(*PINK); ctx.fill()
        ctx.arc(160, 880, 170, 0, 2*math.pi); ctx.set_source_rgb(*MINT); ctx.fill()
    os.makedirs(os.path.dirname(path), exist_ok=True); surf.write_to_png(path)

root = sys.argv[1]
res = os.path.join(root, 'branding/android/res')
for name, px in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
    render('full', px, f'{res}/mipmap-{name}/ic_launcher.png')
    fg = px * 108 // 48
    render('foreground', fg, f'{res}/mipmap-{name}/ic_launcher_foreground.png')
    render('background', fg, f'{res}/mipmap-{name}/ic_launcher_background_art.png')
os.makedirs(f'{res}/mipmap-anydpi-v26', exist_ok=True)
open(f'{res}/mipmap-anydpi-v26/ic_launcher.xml','w').write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background_art"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
''')
render('logo', 512, os.path.join(root, 'assets/icon/logo.png'))
render('full', 1024, '/home/claude/sunny-days-icon-preview.png')
print('done')
