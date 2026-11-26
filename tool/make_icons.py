"""Rasterise the BYD shield into Android launcher icons (placeholder until the official logo).

Usage (from the project root):  python tool/make_icons.py android/app/src/main/res
Needs Pillow. Writes mipmap-*/ic_launcher*.png, the adaptive icon XML, colors.xml
and branding/play_store_icon_512.png.
"""
import os, re, sys
from PIL import Image, ImageDraw

RES = sys.argv[1]  # android/app/src/main/res
MAROON = (90, 15, 34, 255)
WHITE = (255, 255, 255, 255)

SHIELD = "M24 1.5 45 7.6v17.9c0 12.2-8.6 20.6-21 25-12.4-4.4-21-12.8-21-25V7.6L24 1.5Z"
WING_L = "M22.6 16.6c-3.4-3.2-8.2-4.3-12.8-3.3 1.3 1.5 2.8 2.7 4.6 3.5-1.2.1-2.3.5-3.2 1.2 3.7 1.7 7.9 1.7 11.4.3Z"
WING_R = "M25.4 16.6c3.4-3.2 8.2-4.3 12.8-3.3-1.3 1.5-2.8 2.7-4.6 3.5 1.2.1 2.3.5 3.2 1.2-3.7 1.7-7.9 1.7-11.4.3Z"
STAFF = "M24 13.5v27"
SNAKE_A = "M24 21.5c6.5 1.3 6.5 6.2 0 7.5s-6.5 6.2 0 7.5"
SNAKE_B = "M24 21.5c-6.5 1.3-6.5 6.2 0 7.5s6.5 6.2 0 7.5"

def parse(d):
    toks = re.findall(r"[A-Za-z]|-?\d*\.?\d+(?:e-?\d+)?", d)
    pts, polys = [], []
    x = y = 0.0; cmd = None; last_c2 = None; i = 0
    def num():
        nonlocal i
        v = float(toks[i]); i += 1; return v
    def cubic(p0, p1, p2, p3, n=24):
        out = []
        for k in range(1, n + 1):
            t = k / n; mt = 1 - t
            out.append((mt**3*p0[0] + 3*mt*mt*t*p1[0] + 3*mt*t*t*p2[0] + t**3*p3[0],
                        mt**3*p0[1] + 3*mt*mt*t*p1[1] + 3*mt*t*t*p2[1] + t**3*p3[1]))
        return out
    while i < len(toks):
        if re.match(r"[A-Za-z]", toks[i]):
            cmd = toks[i]; i += 1
            if cmd in "Zz":
                if pts: polys.append(pts); pts = []
                continue
        if cmd == "M":
            x, y = num(), num(); pts = [(x, y)]; cmd = "L"
        elif cmd == "L": x, y = num(), num(); pts.append((x, y))
        elif cmd == "V": y = num(); pts.append((x, y))
        elif cmd == "v": y += num(); pts.append((x, y))
        elif cmd == "H": x = num(); pts.append((x, y))
        elif cmd == "c":
            a = (x+num(), y+num()); b = (x+num(), y+num()); e = (x+num(), y+num())
            pts += cubic((x, y), a, b, e); last_c2 = b; x, y = e
        elif cmd == "s":
            a = (2*x - last_c2[0], 2*y - last_c2[1]); b = (x+num(), y+num()); e = (x+num(), y+num())
            pts += cubic((x, y), a, b, e); last_c2 = b; x, y = e
        else:
            raise ValueError(cmd)
    if pts: polys.append(pts)
    return polys

def draw_mark(img, ox, oy, scale, shield_col, mark_col):
    d = ImageDraw.Draw(img)
    T = lambda p: (ox + p[0]*scale, oy + p[1]*scale)
    for poly in parse(SHIELD): d.polygon([T(p) for p in poly], fill=shield_col)
    for path, w in ((STAFF, 1.9), (SNAKE_A, 1.7), (SNAKE_B, 1.7)):
        for poly in parse(path):
            q = [T(p) for p in poly]; r = w*scale/2
            d.line(q, fill=mark_col, width=int(w*scale), joint="curve")
            for p in (q[0], q[-1]): d.ellipse([p[0]-r, p[1]-r, p[0]+r, p[1]+r], fill=mark_col)
    for path in (WING_L, WING_R):
        for poly in parse(path): d.polygon([T(p) for p in poly], fill=mark_col)
    cx, cy = T((24, 12)); r = 2.3*scale
    d.ellipse([cx-r, cy-r, cx+r, cy+r], fill=mark_col)

def render(size, mark_frac, bg, shield, mark, rounded=False):
    S = 4  # supersample
    W = size*S
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    if bg:
        d = ImageDraw.Draw(img)
        if rounded: d.rounded_rectangle([0, 0, W-1, W-1], radius=int(W*0.22), fill=bg)
        else: d.rectangle([0, 0, W, W], fill=bg)
    h = W*mark_frac; scale = h/52; w = 48*scale
    draw_mark(img, (W-w)/2, (W-h)/2, scale, shield, mark)
    return img.resize((size, size), Image.LANCZOS)

dens = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
for name, f in dens.items():
    folder = os.path.join(RES, f"mipmap-{name}"); os.makedirs(folder, exist_ok=True)
    render(int(48*f), 0.62, MAROON, WHITE, MAROON, rounded=True).save(os.path.join(folder, "ic_launcher.png"))
    # Adaptive icon foreground: 108dp canvas, art inside the 66dp safe zone.
    render(int(108*f), 0.40, None, WHITE, MAROON).save(os.path.join(folder, "ic_launcher_foreground.png"))
any_dir = os.path.join(RES, "mipmap-anydpi-v26"); os.makedirs(any_dir, exist_ok=True)
open(os.path.join(any_dir, "ic_launcher.xml"), "w").write(
    '<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@color/ic_launcher_background"/>\n'
    '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n</adaptive-icon>\n')
open(os.path.join(RES, "values", "colors.xml"), "w").write(
    '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">#5A0F22</color>\n'
    '    <color name="splash_background">#F5EFEA</color>\n</resources>\n')
os.makedirs("branding", exist_ok=True)
render(512, 0.62, MAROON, WHITE, MAROON).save(os.path.join("branding", "play_store_icon_512.png"))
print("ok")
