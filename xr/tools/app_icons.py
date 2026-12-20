"""Draws the phone apps' icons from the iPhone app's icon (ios/YGOProXR/Assets.xcassets): the
game app gets it as it is, the VR and AR apps get a gold "VR" or "AR" label at the bottom.
Run once with Pillow installed; the PNGs are committed (android/app/src/*/res, ios/*Assets)."""
import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

XR = Path(__file__).resolve().parent.parent
BASE = XR / 'ios' / 'YGOProXR' / 'Assets.xcassets' / 'AppIcon.appiconset' / 'icon-1024.png'
GOLD = (201, 138, 27)
DARK = (13, 15, 20)
ANDROID = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
FONTS = ['/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', '/Library/Fonts/Arial Bold.ttf', 'C:/Windows/Fonts/arialbd.ttf']


def font(size):
    for f in FONTS:
        if Path(f).exists():
            return ImageFont.truetype(f, size)
    sys.exit('no bold font found: add one to FONTS')


def badge(img, text):
    img = img.copy().convert('RGBA')
    s = img.width
    d = ImageDraw.Draw(img)
    w, h = int(s * 0.46), int(s * 0.2)
    x0, y0 = (s - w) // 2, int(s * 0.74)
    d.rounded_rectangle([x0, y0, x0 + w, y0 + h], int(h * 0.3), fill=GOLD, outline=DARK, width=max(2, s // 120))
    f = font(int(h * 0.72))
    box = d.textbbox((0, 0), text, font=f)
    d.text((x0 + (w - (box[2] - box[0])) / 2 - box[0], y0 + (h - (box[3] - box[1])) / 2 - box[1]), text, font=f, fill=DARK)
    return img


def main():
    base = Image.open(BASE).convert('RGBA')
    for app, label in [('game', None), ('vr', 'VR'), ('ar', 'AR')]:
        img = badge(base, label) if label else base
        for density, px in ANDROID.items():
            out = XR / 'android' / 'app' / 'src' / app / 'res' / f'mipmap-{density}' / 'ic_launcher.png'
            out.parent.mkdir(parents=True, exist_ok=True)
            img.resize((px, px), Image.LANCZOS).convert('RGB').save(out)
        ios = {'game': 'GameAssets.xcassets', 'vr': 'VRAssets.xcassets', 'ar': None}[app]
        if ios:
            folder = XR / 'ios' / 'Apps' / ios / 'AppIcon.appiconset'
            folder.mkdir(parents=True, exist_ok=True)
            img.convert('RGB').save(folder / 'icon-1024.png')
            (folder / 'Contents.json').write_text((BASE.parent / 'Contents.json').read_text())
            (folder.parent / 'Contents.json').write_text(json.dumps({'info': {'author': 'xcode', 'version': 1}}, indent=2) + '\n')
    # The AR app (the first iPhone app) keeps its folder; give its icon the label too.
    ar_folder = XR / 'ios' / 'Apps' / 'ARAssets.xcassets' / 'AppIcon.appiconset'
    ar_folder.mkdir(parents=True, exist_ok=True)
    badge(base, 'AR').convert('RGB').save(ar_folder / 'icon-1024.png')
    (ar_folder / 'Contents.json').write_text((BASE.parent / 'Contents.json').read_text())
    (ar_folder.parent / 'Contents.json').write_text(json.dumps({'info': {'author': 'xcode', 'version': 1}}, indent=2) + '\n')


if __name__ == '__main__':
    main()
