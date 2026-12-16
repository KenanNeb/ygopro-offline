"""Draws the app icons for the offline package (original art: two cards over a disc).
Run once with Pillow installed; the PNGs are committed under public/icons/."""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / 'public' / 'icons'
BG = (13, 15, 20)
DISC = (45, 95, 184)
GOLD = (201, 138, 27)
CARD = (28, 32, 44)


def card(size, angle, dx):
    s = size * 4
    w, h = int(s * 0.36), int(s * 0.52)
    layer = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    x0, y0 = (s - w) // 2 + int(dx * s), (s - h) // 2
    r = int(w * 0.08)
    d.rounded_rectangle([x0, y0, x0 + w, y0 + h], r, fill=GOLD)
    m = int(w * 0.07)
    d.rounded_rectangle([x0 + m, y0 + m, x0 + w - m, y0 + h - m], r // 2, fill=CARD)
    cx, cy, rr = x0 + w // 2, y0 + int(h * 0.42), int(w * 0.24)
    d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], outline=GOLD, width=max(2, int(w * 0.035)))
    d.polygon([(cx, cy - rr * 0.62), (cx + rr * 0.54, cy + rr * 0.36), (cx - rr * 0.54, cy + rr * 0.36)], fill=GOLD)
    bar = int(h * 0.74)
    d.rectangle([x0 + 2 * m, y0 + bar, x0 + w - 2 * m, y0 + bar + int(h * 0.05)], fill=GOLD)
    return layer.rotate(angle, resample=Image.BICUBIC, center=(s // 2, s // 2))


def icon(size, maskable=False):
    s = size * 4
    img = Image.new('RGBA', (s, s), BG + (255,))
    d = ImageDraw.Draw(img)
    pad = int(s * (0.16 if maskable else 0.06))
    d.ellipse([pad, pad, s - pad, s - pad], fill=DISC)
    scale = 0.8 if maskable else 1.0
    for angle, dx in ((14, -0.07), (-10, 0.07)):
        c = card(size, angle, dx)
        if scale != 1.0:
            small = c.resize((int(s * scale), int(s * scale)), Image.LANCZOS)
            c = Image.new('RGBA', (s, s), (0, 0, 0, 0))
            c.paste(small, ((s - small.width) // 2, (s - small.height) // 2))
        img.alpha_composite(c)
    return img.resize((size, size), Image.LANCZOS).convert('RGB')


OUT.mkdir(parents=True, exist_ok=True)
for size in (180, 192, 512):
    icon(size).save(OUT / f'icon-{size}.png', optimize=True)
icon(512, maskable=True).save(OUT / 'maskable-512.png', optimize=True)
print('icons written to', OUT)

# The iPhone app's icon: iOS rounds the corners itself, so it is the full-bleed square.
IOS = OUT.parent.parent / 'ios' / 'YGOProXR' / 'Assets.xcassets' / 'AppIcon.appiconset'
if IOS.is_dir():
    icon(1024, maskable=True).save(IOS / 'icon-1024.png', optimize=True)
    print('iPhone icon written to', IOS)
