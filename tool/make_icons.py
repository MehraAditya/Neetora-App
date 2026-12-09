"""Build the app icons from the Neetora mark (branding/neetora_mark.png, transparent PNG).

Usage (from the project root):  python tool/make_icons.py
Needs Pillow. Writes Android mipmap-*/ic_launcher*.png, the iOS AppIcon set,
assets/brand/mark.png and branding/play_store_icon_512.png.
"""
import glob, os, re
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "android", "app", "src", "main", "res")
CREAM = (251, 246, 242, 255)
MARK = Image.open(os.path.join(ROOT, "branding", "neetora_mark.png")).convert("RGBA")


def icon(size, frac, bg=CREAM):
    """The mark centred on a square; `frac` is the share of the square it may fill."""
    canvas = Image.new("RGBA", (size, size), bg)
    mark = MARK.copy()
    mark.thumbnail((int(size * frac), int(size * frac)), Image.LANCZOS)
    canvas.alpha_composite(mark, ((size - mark.width) // 2, (size - mark.height) // 2))
    return canvas


# Android: legacy square icons, plus adaptive foregrounds (108dp canvas, 66dp safe zone).
for name, dp in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
    d = os.path.join(RES, f"mipmap-{name}")
    icon(round(48 * dp), 0.76).save(os.path.join(d, "ic_launcher.png"))
    icon(round(108 * dp), 0.46, (0, 0, 0, 0)).save(os.path.join(d, "ic_launcher_foreground.png"))

# iOS: every size in the AppIcon set, no transparency.
for f in glob.glob(os.path.join(ROOT, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset", "*.png")):
    pt, scale = re.search(r"-([\d.]+)x[\d.]+@(\d)x", f).groups()
    icon(round(float(pt) * int(scale)), 0.76).convert("RGB").save(f)

icon(512, 0.76).convert("RGB").save(os.path.join(ROOT, "branding", "play_store_icon_512.png"))
small = MARK.copy()
small.thumbnail((512, 512), Image.LANCZOS)
small.save(os.path.join(ROOT, "assets", "brand", "mark.png"))
print("icons written")
