"""Draw card pictures for cards that have none (anime cards, our fan cards).

Usage:
  python3 make_card_images.py <cards.cdb> <out dir> [--skip-existing <pics dir>]... [--only ID ...]

Writes <out dir>/<id>.jpg (421x614, same size as the game's pictures).
The art box gets an abstract pattern generated from the card's ID: no official artwork is used.
"""
import argparse
import os
import random
import sqlite3
import textwrap

from PIL import Image, ImageDraw, ImageFont

W, H = 421, 614
HERE = os.path.dirname(os.path.abspath(__file__))
FONT_DIR = os.path.join(HERE, "..", "..", "fonts")
FONT_BOLD = os.path.join(FONT_DIR, "arialbd.ttf")
FONT_TEXT = [p for p in (os.path.join(FONT_DIR, "simhei.TTF"), os.path.join(FONT_DIR, "simhei.ttf"), FONT_BOLD)
             if os.path.exists(p)][0]

TYPE_MONSTER, TYPE_SPELL, TYPE_TRAP = 0x1, 0x2, 0x4
TYPE_NORMAL, TYPE_EFFECT, TYPE_FUSION, TYPE_RITUAL = 0x10, 0x20, 0x40, 0x80
TYPE_SYNCHRO, TYPE_TOKEN, TYPE_XYZ = 0x2000, 0x4000, 0x800000
TYPE_PENDULUM, TYPE_LINK = 0x1000000, 0x4000000
SPELLTRAP_KIND = [(0x10000, "Quick-Play"), (0x20000, "Continuous"), (0x40000, "Equip"),
                  (0x80000, "Field"), (0x100000, "Counter"), (0x80, "Ritual")]
ATTRIBUTES = {0x1: "EARTH", 0x2: "WATER", 0x4: "FIRE", 0x8: "WIND", 0x10: "LIGHT", 0x20: "DARK", 0x40: "DIVINE"}
ATTRIBUTE_COLOR = {"EARTH": (120, 90, 50), "WATER": (40, 110, 200), "FIRE": (210, 60, 30),
                   "WIND": (50, 160, 80), "LIGHT": (230, 200, 60), "DARK": (90, 40, 120),
                   "DIVINE": (200, 160, 40), "SPELL": (30, 140, 110), "TRAP": (170, 40, 110)}
RACES = ["Warrior", "Spellcaster", "Fairy", "Fiend", "Zombie", "Machine", "Aqua", "Pyro", "Rock",
         "Winged Beast", "Plant", "Insect", "Thunder", "Dragon", "Beast", "Beast-Warrior", "Dinosaur",
         "Fish", "Sea Serpent", "Reptile", "Psychic", "Divine-Beast", "Creator God", "Wyrm", "Cyberse",
         "Illusion"]
FRAME = [  # first match wins
    (TYPE_TOKEN, (160, 160, 160)), (TYPE_LINK, (30, 80, 160)), (TYPE_XYZ, (35, 35, 40)),
    (TYPE_SYNCHRO, (225, 225, 225)), (TYPE_FUSION, (130, 70, 160)), (TYPE_RITUAL, (90, 130, 210)),
    (TYPE_SPELL, (30, 140, 110)), (TYPE_TRAP, (170, 40, 110)), (TYPE_EFFECT, (200, 110, 50)),
    (TYPE_NORMAL, (215, 180, 90)),
]


def font(path, size):
    return ImageFont.truetype(path, size)


def frame_color(ctype):
    for bit, color in FRAME:
        if ctype & bit:
            return color
    return (200, 110, 50)


def race_name(race):
    names = [RACES[i] for i in range(len(RACES)) if race & (1 << i)]
    return "/".join(names) or "?"


def fit_text(draw, text, box, max_size, min_size=9):
    """Return (font, lines) for the biggest font size at which text fits into box."""
    x0, y0, x1, y1 = box
    for size in range(max_size, min_size - 1, -1):
        f = font(FONT_TEXT, size)
        avg = max(1, draw.textlength("abcdefghijklmnopqrstuvwxyz", font=f) / 26)
        width = max(10, int((x1 - x0) / avg))
        lines = []
        for para in text.split("\n"):
            lines.extend(textwrap.wrap(para, width) or [""])
        if len(lines) * (size + 2) <= y1 - y0:
            return f, lines
    f = font(FONT_TEXT, min_size)
    avg = max(1, draw.textlength("abcdefghijklmnopqrstuvwxyz", font=f) / 26)
    lines = []
    for para in text.split("\n"):
        lines.extend(textwrap.wrap(para, int((x1 - x0) / avg)) or [""])
    return f, lines[: (y1 - y0) // (min_size + 2)]


def art(img, box, code, accent, emblem):
    """Original art: soft radial light in the attribute colour, glowing particles and the
    attribute emblem. Varies with the card ID. No official artwork is used."""
    rnd = random.Random(code)
    bx0, by0, bx1, by1 = box
    w, h = bx1 - bx0, by1 - by0
    from PIL import ImageFilter
    # radial gradient: light centre, dark edges
    cx, cy = rnd.uniform(0.35, 0.65) * w, rnd.uniform(0.35, 0.6) * h
    grad = Image.radial_gradient("L").resize((w * 2, h * 2))
    grad = grad.crop((int(w - cx), int(h - cy), int(w - cx) + w, int(h - cy) + h))
    dark = tuple(int(c * 0.12) for c in accent)
    light = tuple(min(255, int(c * 1.25 + 40)) for c in accent)
    canvas = Image.composite(Image.new("RGB", (w, h), dark), Image.new("RGB", (w, h), light), grad)
    # soft glowing orbs and particles
    glow = Image.new("RGB", (w, h), (0, 0, 0))
    g = ImageDraw.Draw(glow)
    for _ in range(rnd.randint(4, 7)):
        r = rnd.randint(25, 90)
        x, y = rnd.randint(0, w), rnd.randint(0, h)
        c = tuple(min(255, int(a * rnd.uniform(0.8, 1.5) + 30)) for a in accent)
        g.ellipse([x - r, y - r, x + r, y + r], fill=c)
    glow = glow.filter(ImageFilter.GaussianBlur(28))
    canvas = Image.blend(canvas, Image.composite(glow, canvas, glow.convert("L")), 0.55)
    d = ImageDraw.Draw(canvas)
    for _ in range(rnd.randint(40, 80)):
        x, y = rnd.randint(0, w), rnd.randint(0, h)
        r = rnd.choice((1, 1, 1, 2, 2, 3))
        a = rnd.randint(170, 255)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(a, a, min(255, a + 20)))
    # emblem: ring + attribute name, blurred glow behind it
    er = int(min(w, h) * 0.24)
    ex, ey = int(cx), int(cy)
    halo = Image.new("L", (w, h), 0)
    ImageDraw.Draw(halo).ellipse([ex - er - 18, ey - er - 18, ex + er + 18, ey + er + 18], fill=200)
    halo = halo.filter(ImageFilter.GaussianBlur(22))
    canvas = Image.composite(Image.new("RGB", (w, h), light), canvas, halo)
    d = ImageDraw.Draw(canvas)
    d.ellipse([ex - er, ey - er, ex + er, ey + er], outline=(255, 255, 255), width=4)
    d.ellipse([ex - er + 10, ey - er + 10, ex + er - 10, ey + er - 10], outline=(255, 255, 255), width=1)
    size = 34 if len(emblem) <= 5 else 28
    d.text((ex, ey), emblem, font=font(FONT_BOLD, size), fill=(255, 255, 255), anchor="mm",
           stroke_width=2, stroke_fill=dark)
    img.paste(canvas, (bx0, by0))


def draw_card(row, out_path):
    code, ctype, atk, deff, level, race, attribute, name, desc = row
    name = " ".join((name or "").split())
    img = Image.new("RGB", (W, H), frame_color(ctype))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, W - 1, H - 1], outline=(20, 20, 20), width=4)
    dark_frame = ctype & TYPE_XYZ or ctype & TYPE_LINK
    ink = (240, 240, 240) if dark_frame else (15, 15, 15)

    # name bar
    d.rectangle([18, 18, W - 18, 64], fill=tuple(min(255, c + 25) for c in frame_color(ctype)),
                outline=(30, 30, 30), width=2)
    size = 26
    while size > 12 and d.textlength(name, font=font(FONT_BOLD, size)) > W - 100:
        size -= 1
    d.text((28, 41), name, font=font(FONT_BOLD, size), fill=ink, anchor="lm")

    # attribute badge
    if ctype & TYPE_MONSTER:
        attr = next((n for b, n in ATTRIBUTES.items() if attribute & b), "?")
    else:
        attr = "SPELL" if ctype & TYPE_SPELL else "TRAP"
    color = ATTRIBUTE_COLOR.get(attr, (120, 120, 120))
    d.ellipse([W - 62, 22, W - 24, 60], fill=color, outline=(20, 20, 20), width=2)
    d.text((W - 43, 41), attr[0], font=font(FONT_BOLD, 20), fill=(255, 255, 255), anchor="mm")

    # level / rank / link / spell-trap kind
    if ctype & TYPE_MONSTER and not ctype & TYPE_LINK:
        lv = level & 0xff
        label = ("Rank " if ctype & TYPE_XYZ else "Level ") + str(lv)
        stars = "★" * min(lv, 13)
        d.text((W - 26, 82), stars, font=font(FONT_TEXT, 18), fill=(250, 200, 40) if not ctype & TYPE_XYZ else (20, 20, 20),
               anchor="rm")
        d.text((28, 82), label, font=font(FONT_BOLD, 14), fill=ink, anchor="lm")
    elif not ctype & TYPE_MONSTER:
        kind = next((n for b, n in SPELLTRAP_KIND if ctype & b), "Normal")
        word = "Spell" if ctype & TYPE_SPELL else "Trap"
        d.text((W - 26, 82), f"[{kind} {word} Card]", font=font(FONT_BOLD, 16), fill=ink, anchor="rm")

    # art
    art_box = (46, 100, W - 46, 100 + (W - 92))
    art(img, art_box, code, color, attr)
    d.rectangle(art_box, outline=(25, 25, 25), width=3)

    # text box
    tb = (28, art_box[3] + 14, W - 28, H - 28)
    d.rectangle(tb, fill=(238, 230, 205), outline=(40, 40, 40), width=2)
    y = tb[1] + 6
    if ctype & TYPE_MONSTER:
        kinds = [n for b, n in ((TYPE_FUSION, "Fusion"), (TYPE_RITUAL, "Ritual"), (TYPE_SYNCHRO, "Synchro"),
                                (TYPE_XYZ, "Xyz"), (TYPE_PENDULUM, "Pendulum"), (TYPE_LINK, "Link"),
                                (TYPE_TOKEN, "Token")) if ctype & b]
        kinds.append("Effect" if ctype & TYPE_EFFECT else "Normal")
        d.text((tb[0] + 8, y), f"[{race_name(race)} / {' / '.join(kinds)}]", font=font(FONT_BOLD, 13), fill=(20, 20, 20))
        y += 20
    bottom = tb[3] - (28 if ctype & TYPE_MONSTER else 6)
    f, lines = fit_text(d, (desc or "").replace("\r", ""), (tb[0] + 8, y, tb[2] - 8, bottom), 15)
    for line in lines:
        d.text((tb[0] + 8, y), line, font=f, fill=(20, 20, 20))
        y += f.size + 2
    if ctype & TYPE_MONSTER:
        d.line([(tb[0] + 6, tb[3] - 26), (tb[2] - 6, tb[3] - 26)], fill=(40, 40, 40), width=1)
        a = "?" if atk == -2 else str(atk)
        if ctype & TYPE_LINK:
            stats = f"ATK/{a}  LINK-{level & 0xff}"
        else:
            df = "?" if deff == -2 else str(deff)
            stats = f"ATK/{a}  DEF/{df}"
        d.text((tb[2] - 8, tb[3] - 13), stats, font=font(FONT_BOLD, 15), fill=(20, 20, 20), anchor="rm")
    d.text((W - 30, H - 14), str(code), font=font(FONT_TEXT, 10), fill=ink, anchor="rm")
    img.save(out_path, "JPEG", quality=72, optimize=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cdb")
    ap.add_argument("out")
    ap.add_argument("--skip-existing", action="append", default=[])
    ap.add_argument("--only", type=int, nargs="*")
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    db = sqlite3.connect(args.cdb)
    rows = db.execute("select d.id, d.type, d.atk, d.def, d.level, d.race, d.attribute, t.name, t.desc "
                      "from datas d join texts t on t.id = d.id").fetchall()
    made = skipped = 0
    for row in rows:
        code = row[0]
        if args.only and code not in args.only:
            continue
        if any(os.path.exists(os.path.join(p, f"{code}.jpg")) for p in args.skip_existing):
            skipped += 1
            continue
        draw_card(row, os.path.join(args.out, f"{code}.jpg"))
        made += 1
    print(f"made={made} skipped={skipped}")


if __name__ == "__main__":
    main()
