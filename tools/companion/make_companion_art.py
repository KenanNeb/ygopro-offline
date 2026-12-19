"""Draws the original art of the companion monster beside the duel field.

Usage: python3 tools/companion/make_companion_art.py [out_dir]   (default: textures/companion)

Writes:
    pedestal_<n>.png  the stands (0 crystal, 1 stone, 2 ember, 3 silver, 4 gold), 256 x 128, seen from slightly above; the monster stands on the
                      middle of the top face at (128, TOP_Y) (see PEDESTAL_TOP_Y in gframe/companion_data.h)
    frame.png         white arched frame (160 x 200) drawn around the monster's picture, tinted in the game
    beam.png          white light rising from the stand (64 x 128), tinted in the game
    glow.png          soft white round glow (128 x 128), tinted in the game
    orb.png           a glass orb (96 x 96) shown when no card picture is available
    spark.png         a small soft dot (16 x 16) for the rising sparks
All shapes are drawn here from simple geometry.
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

S = 4                      # drawn 4x larger, then scaled down (smooth edges)
PW, PH = 256, 128          # pedestal canvas
TOP_Y = 40                 # centre of the top face
RX, RY = 104, 24           # top face radii
BODY = 34                  # height of the side wall


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def ellipse_pts(cx, cy, rx, ry, n=96, start=0.0, end=2 * math.pi):
    return [(cx + rx * math.cos(start + (end - start) * i / n), cy + ry * math.sin(start + (end - start) * i / n)) for i in range(n + 1)]


def polygon_pts(cx, cy, rx, ry, sides, rot):
    return [(cx + rx * math.cos(rot + 2 * math.pi * i / sides), cy + ry * math.sin(rot + 2 * math.pi * i / sides)) for i in range(sides)]


def scale(pts):
    return [(x * S, y * S) for x, y in pts]


def wall(draw, top, bottom, left_col, mid_col, right_col):
    """Side wall between a top outline and the same outline moved down: vertical strips, lit in the middle."""
    xs = [p[0] for p in top]
    x0, x1 = min(xs), max(xs)
    steps = int((x1 - x0) * S)
    for i in range(steps):
        x = x0 + i / S
        t = (x - x0) / max(1e-6, x1 - x0)
        col = lerp(left_col, mid_col, t / 0.45) if t < 0.45 else lerp(mid_col, right_col, (t - 0.45) / 0.55)
        y_top = lower_y(top, x)
        y_bot = lower_y(bottom, x)
        if y_top is None or y_bot is None:
            continue
        draw.line([(x * S, y_top * S), (x * S, y_bot * S)], fill=col, width=2)


def lower_y(outline, x):
    """The lowest y of a closed outline at a given x (its front edge)."""
    best = None
    n = len(outline)
    for i in range(n):
        (ax, ay), (bx, by) = outline[i], outline[(i + 1) % n]
        if (ax - x) * (bx - x) <= 0 and ax != bx:
            y = ay + (by - ay) * (x - ax) / (bx - ax)
            best = y if best is None else max(best, y)
    return best


def shift(pts, dy):
    return [(x, y + dy) for x, y in pts]


def pedestal(style):
    img = Image.new("RGBA", (PW * S, PH * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = PW / 2
    if style == 0:
        # "Crystal": a round dark-steel dais, a teal light ring set into the top and glowing slits in the wall
        base = ellipse_pts(cx, TOP_Y + BODY + 6, RX + 14, RY + 6)
        wall(d, base, shift(base, 8), (18, 26, 40, 255), (52, 70, 96, 255), (14, 20, 30, 255))
        d.polygon(scale(base), fill=(36, 48, 66, 255))
        top = ellipse_pts(cx, TOP_Y, RX, RY)
        wall(d, top, shift(top, BODY), (22, 32, 48, 255), (70, 92, 122, 255), (16, 22, 34, 255))
        for k in range(12):  # glowing slits on the front of the wall
            a = math.pi * (0.08 + 0.84 * k / 11)
            x = cx + RX * math.cos(a)
            y = TOP_Y + RY * math.sin(a)
            d.line(scale([(x, y + 8), (x, y + BODY - 8)]), fill=(90, 255, 230, 255), width=int(2.2 * S))
        d.polygon(scale(top), fill=(44, 60, 84, 255))
        d.polygon(scale(ellipse_pts(cx, TOP_Y, RX - 6, RY - 2)), fill=(30, 42, 60, 255))
        d.line(scale(ellipse_pts(cx, TOP_Y, RX - 14, RY - 4)), fill=(80, 255, 225, 255), width=int(3 * S))
        d.line(scale(ellipse_pts(cx, TOP_Y, RX - 26, RY - 7)), fill=(60, 200, 190, 200), width=int(1.5 * S))
        for k in range(6):  # small runes between the two rings
            a = 2 * math.pi * k / 6 + 0.3
            x = cx + (RX - 20) * math.cos(a)
            y = TOP_Y + (RY - 5.5) * math.sin(a)
            d.polygon(scale([(x - 3, y), (x, y - 2), (x + 3, y), (x, y + 2)]), fill=(160, 255, 240, 255))
        d.line(scale(top), fill=(140, 180, 210, 255), width=int(1.5 * S))
    elif style == 1:
        # "Stone": a hexagonal block of dark granite with a gold inlay
        rot = math.pi / 6
        base = polygon_pts(cx, TOP_Y + BODY + 6, RX + 14, RY + 6, 6, rot)
        wall(d, base, shift(base, 8), (34, 32, 38, 255), (88, 84, 90, 255), (26, 24, 30, 255))
        d.polygon(scale(base), fill=(64, 60, 68, 255))
        top = polygon_pts(cx, TOP_Y, RX, RY, 6, rot)
        wall(d, top, shift(top, BODY), (40, 38, 46, 255), (104, 98, 108, 255), (30, 28, 34, 255))
        # vertical edges of the hexagon on the front
        for x, y in top:
            if y >= TOP_Y - 1:
                d.line(scale([(x, y), (x, y + BODY)]), fill=(24, 22, 28, 255), width=int(1.2 * S))
        d.polygon(scale(top), fill=(96, 90, 100, 255))
        inner = polygon_pts(cx, TOP_Y, RX - 16, RY - 4, 6, rot)
        d.polygon(scale(inner), fill=(78, 72, 82, 255))
        d.line(scale(inner + inner[:1]), fill=(232, 190, 90, 255), width=int(2.4 * S))
        d.line(scale(polygon_pts(cx, TOP_Y, RX - 30, RY - 8, 6, rot) + polygon_pts(cx, TOP_Y, RX - 30, RY - 8, 6, rot)[:1]),
               fill=(200, 160, 70, 200), width=int(1.2 * S))
        d.line(scale(top + top[:1]), fill=(150, 144, 156, 255), width=int(1.5 * S))
        # a gold band round the wall
        band = shift(top, BODY * 0.55)
        front = [p for p in band if p[1] >= TOP_Y + BODY * 0.55 - 1]
        front.sort()
        d.line(scale(front), fill=(220, 178, 84, 255), width=int(2 * S))
    elif style == 3:
        # "Silver" (story mode reward): an octagonal dais of polished silver with a moon-blue ring and star marks
        rot = math.pi / 8
        base = polygon_pts(cx, TOP_Y + BODY + 6, RX + 12, RY + 6, 8, rot)
        wall(d, base, shift(base, 8), (70, 76, 88, 255), (170, 178, 192, 255), (52, 56, 66, 255))
        d.polygon(scale(base), fill=(120, 128, 142, 255))
        top = polygon_pts(cx, TOP_Y, RX, RY, 8, rot)
        wall(d, top, shift(top, BODY), (86, 92, 106, 255), (214, 222, 236, 255), (60, 64, 76, 255))
        for x, y in top:  # bright edges of the octagon on the front
            if y >= TOP_Y - 1:
                d.line(scale([(x, y), (x, y + BODY)]), fill=(236, 242, 255, 255), width=int(1.2 * S))
        d.polygon(scale(top), fill=(176, 184, 198, 255))
        inner = polygon_pts(cx, TOP_Y, RX - 12, RY - 3, 8, rot)
        d.polygon(scale(inner), fill=(132, 140, 156, 255))
        d.line(scale(ellipse_pts(cx, TOP_Y, RX - 22, RY - 6)), fill=(150, 210, 255, 255), width=int(2.6 * S))
        d.line(scale(ellipse_pts(cx, TOP_Y, RX - 34, RY - 9)), fill=(210, 236, 255, 200), width=int(1.2 * S))
        for k in range(8):  # four-pointed stars between the rings
            a = 2 * math.pi * k / 8 + rot
            x = cx + (RX - 28) * math.cos(a)
            y = TOP_Y + (RY - 7.5) * math.sin(a)
            d.polygon(scale([(x - 4, y), (x - 0.8, y - 0.6), (x, y - 2.6), (x + 0.8, y - 0.6), (x + 4, y),
                             (x + 0.8, y + 0.6), (x, y + 2.6), (x - 0.8, y + 0.6)]), fill=(240, 250, 255, 255))
        d.line(scale(top + top[:1]), fill=(240, 246, 255, 255), width=int(1.5 * S))
        band = shift(top, BODY * 0.5)
        front = sorted(p for p in band if p[1] >= TOP_Y + BODY * 0.5 - 1)
        d.line(scale(front), fill=(150, 210, 255, 255), width=int(1.8 * S))
    elif style == 4:
        # "Gold" (story mode final reward): a stepped round dais of gold with a ring of sun rays on top
        base = ellipse_pts(cx, TOP_Y + BODY + 6, RX + 16, RY + 7)
        wall(d, base, shift(base, 8), (96, 64, 16, 255), (220, 170, 60, 255), (72, 46, 10, 255))
        d.polygon(scale(base), fill=(170, 124, 36, 255))
        mid = ellipse_pts(cx, TOP_Y + BODY * 0.55, RX + 7, RY + 3)
        wall(d, mid, shift(mid, BODY * 0.45 + 2), (110, 74, 18, 255), (236, 190, 76, 255), (80, 52, 12, 255))
        d.polygon(scale(mid), fill=(196, 148, 48, 255))
        top = ellipse_pts(cx, TOP_Y, RX - 4, RY - 1)
        wall(d, top, shift(top, BODY * 0.55), (120, 82, 20, 255), (255, 214, 104, 255), (88, 58, 14, 255))
        for k in range(10):  # dark grooves on the upper step
            a = math.pi * (0.06 + 0.88 * k / 9)
            x = cx + (RX - 4) * math.cos(a)
            y = TOP_Y + (RY - 1) * math.sin(a)
            d.line(scale([(x, y + 4), (x, y + BODY * 0.55 - 3)]), fill=(140, 96, 24, 255), width=int(1.6 * S))
        d.polygon(scale(top), fill=(226, 178, 64, 255))
        d.polygon(scale(ellipse_pts(cx, TOP_Y, RX - 12, RY - 3)), fill=(150, 100, 24, 255))
        for k in range(16):  # sun rays
            a = 2 * math.pi * k / 16
            r0, r1 = (RX - 46, RX - 16) if k % 2 == 0 else (RX - 40, RX - 22)
            ry0, ry1 = r0 * RY / RX, r1 * RY / RX
            d.line(scale([(cx + r0 * math.cos(a), TOP_Y + ry0 * math.sin(a)), (cx + r1 * math.cos(a), TOP_Y + ry1 * math.sin(a))]),
                   fill=(255, 236, 150, 255), width=int(1.8 * S))
        d.ellipse([(cx - 14) * S, (TOP_Y - 3.5) * S, (cx + 14) * S, (TOP_Y + 3.5) * S], fill=(255, 226, 120, 255))
        d.line(scale(top), fill=(255, 232, 150, 255), width=int(1.5 * S))
        d.line(scale(mid), fill=(255, 220, 120, 255), width=int(1.2 * S))
    elif style == 2:
        # "Ember": a bronze bowl-shaped dais with a ring of embers on top
        base = ellipse_pts(cx, TOP_Y + BODY + 6, RX - 10, RY - 2)
        wall(d, base, shift(base, 8), (40, 20, 12, 255), (110, 62, 30, 255), (30, 14, 8, 255))
        d.polygon(scale(base), fill=(84, 46, 24, 255))
        top = ellipse_pts(cx, TOP_Y, RX, RY)
        # the wall narrows towards the bottom like a bowl: draw it in slices
        for i in range(BODY * S):
            t = i / (BODY * S)
            rx = RX - 18 * t * t
            ry = RY - 3 * t
            ring = ellipse_pts(cx, TOP_Y + t * BODY, rx, ry, 64, 0, math.pi)
            col_l, col_m, col_r = (70, 34, 16, 255), (176, 104, 48, 255), (52, 24, 12, 255)
            for j in range(len(ring) - 1):
                u = j / (len(ring) - 1)
                col = lerp(col_r, col_m, u / 0.55) if u < 0.55 else lerp(col_m, col_l, (u - 0.55) / 0.45)
                d.line(scale([ring[j], ring[j + 1]]), fill=col, width=2)
        d.line(scale(ellipse_pts(cx, TOP_Y + BODY * 0.5, RX - 5, RY - 1.5, 64, 0.05, math.pi - 0.05)), fill=(230, 170, 90, 255), width=int(1.6 * S))
        d.polygon(scale(top), fill=(120, 70, 34, 255))
        d.polygon(scale(ellipse_pts(cx, TOP_Y, RX - 8, RY - 2.5)), fill=(58, 26, 12, 255))
        d.line(scale(ellipse_pts(cx, TOP_Y, RX - 16, RY - 4.5)), fill=(255, 150, 40, 255), width=int(3.2 * S))
        d.line(scale(ellipse_pts(cx, TOP_Y, RX - 24, RY - 6.5)), fill=(255, 210, 90, 200), width=int(1.4 * S))
        d.line(scale(top), fill=(220, 150, 80, 255), width=int(1.5 * S))
    img = img.resize((PW, PH), Image.LANCZOS)
    # a soft shadow under the stand
    shadow = Image.new("RGBA", (PW, PH), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).ellipse([cx - RX - 16, TOP_Y + BODY + 6, cx + RX + 16, TOP_Y + BODY + 30], fill=(0, 0, 0, 150))
    shadow = shadow.filter(ImageFilter.GaussianBlur(5))
    return Image.alpha_composite(shadow, img)


def frame():
    w, h = 160, 200
    img = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    m = 6
    r = (w - 2 * m) / 2
    outline = ellipse_pts(w / 2, m + r, r, r, 64, math.pi, 2 * math.pi) + [(w - m, h - m * 3)]
    outline = [(m, h - m * 3)] + outline
    d.line(scale(outline), fill=(255, 255, 255, 255), width=int(3 * S), joint="curve")
    # small ornaments: a diamond at the top and two at the sides
    for x, y in ((w / 2, m), (m, h * 0.5), (w - m, h * 0.5)):
        d.polygon(scale([(x - 6, y), (x, y - 6), (x + 6, y), (x, y + 6)]), fill=(255, 255, 255, 255))
    img = img.resize((w, h), Image.LANCZOS)
    glow = img.filter(ImageFilter.GaussianBlur(4))
    a = glow.getchannel("A").point(lambda v: int(v * 0.9))
    glow.putalpha(a)
    return Image.alpha_composite(glow, img)


def beam():
    w, h = 64, 128
    img = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    px = img.load()
    for y in range(h):
        t = y / (h - 1)            # 0 top, 1 bottom
        half = 10 + 20 * t         # wider at the bottom
        for x in range(w):
            dx = abs(x - (w - 1) / 2) / half
            if dx >= 1:
                continue
            a = (1 - dx * dx) * (t ** 1.6)
            px[x, y] = (255, 255, 255, int(150 * a))
    return img


def glow():
    n = 128
    img = Image.new("RGBA", (n, n), (255, 255, 255, 0))
    px = img.load()
    for y in range(n):
        for x in range(n):
            r = math.hypot(x - (n - 1) / 2, y - (n - 1) / 2) / (n / 2)
            if r < 1:
                px[x, y] = (255, 255, 255, int(255 * (1 - r) ** 2))
    return img


def orb():
    n = 96
    img = Image.new("RGBA", (n * S, n * S), (0, 0, 0, 0))
    px = img.load()
    c = (n * S - 1) / 2
    rad = n * S / 2 - 2 * S
    for y in range(n * S):
        for x in range(n * S):
            dx, dy = (x - c) / rad, (y - c) / rad
            r2 = dx * dx + dy * dy
            if r2 > 1:
                continue
            z = math.sqrt(1 - r2)
            light = max(0.0, -0.45 * dx - 0.55 * dy + 0.7 * z)
            rim = (1 - z) ** 2
            v = int(min(255, 70 + 140 * light + 120 * rim))
            px[x, y] = (v, v, v, int(170 + 85 * rim))
    d = ImageDraw.Draw(img)
    d.ellipse([c - rad * 0.55, c - rad * 0.7, c - rad * 0.1, c - rad * 0.35], fill=(255, 255, 255, 230))
    return img.resize((n, n), Image.LANCZOS)


def spark():
    n = 16
    img = Image.new("RGBA", (n, n), (255, 255, 255, 0))
    px = img.load()
    for y in range(n):
        for x in range(n):
            r = math.hypot(x - 7.5, y - 7.5) / 8
            if r < 1:
                px[x, y] = (255, 255, 255, int(255 * (1 - r) ** 1.5))
    return img


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join("textures", "companion")
    os.makedirs(out, exist_ok=True)
    for style in range(5):  # 3 silver and 4 gold are story mode rewards
        pedestal(style).save(os.path.join(out, "pedestal_%d.png" % style), optimize=True)
    frame().save(os.path.join(out, "frame.png"), optimize=True)
    beam().save(os.path.join(out, "beam.png"), optimize=True)
    glow().save(os.path.join(out, "glow.png"), optimize=True)
    orb().save(os.path.join(out, "orb.png"), optimize=True)
    spark().save(os.path.join(out, "spark.png"), optimize=True)
    print("wrote", out)


if __name__ == "__main__":
    main()
