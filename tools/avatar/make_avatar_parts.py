"""Draws the original layered art of the character editor (avatar).

Usage: python3 tools/avatar/make_avatar_parts.py [out_dir]   (default: textures/avatar)

Every part is a transparent PNG of the same canvas (256 x 512, full body, facing the viewer),
so the game draws the chosen parts on top of each other:
    back pass:  extras/<n>_back.png, head/<n>_back.png   (cape, long hair behind the body)
    then:       skin, outfit, face, eyes, head, glasses, extras, disk
Writes <out_dir>/<category>/<n>.png, <out_dir>/parts.conf (number of options per category)
and <out_dir>/check.png (the mark on the chosen item).
Option 0 of glasses, extras and disk is "none" and has no picture.
All shapes are drawn here from simple geometry; nothing is traced from other games.
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

W, H = 256, 512          # canvas of every part
S = 4                    # drawn 4x larger, then scaled down (smooth edges)
INK = (24, 24, 38, 255)  # outline colour
OUT = 5                  # outline thickness at 4x (about 1.25 px in the game)

CATEGORIES = ["outfit", "head", "face", "eyes", "glasses", "extras", "disk", "skin"]


def sc(points):
    return [(x * S, y * S) for x, y in points]


def box(x0, y0, x1, y1):
    return [x0 * S, y0 * S, x1 * S, y1 * S]


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


class Layer:
    """A part picture made of pieces; each piece gets its own outline, so a sleeve in front
    of the body still shows its edge."""

    def __init__(self):
        self.img = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))

    def piece(self, draw_fn, shade_fn=None, outline=True):
        tmp = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        draw_fn(ImageDraw.Draw(tmp))
        mask = tmp.getchannel("A")
        if shade_fn:
            # cel shading: darker areas, only where the piece is
            sh = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
            shade_fn(ImageDraw.Draw(sh))
            sh.putalpha(Image.composite(sh.getchannel("A"), Image.new("L", sh.size, 0), mask))
            tmp = Image.alpha_composite(tmp, sh)
        if outline:
            grown = mask.filter(ImageFilter.MaxFilter(OUT * 2 + 1))
            ink = Image.new("RGBA", self.img.size, INK)
            ink.putalpha(grown)
            self.img = Image.alpha_composite(self.img, ink)
        self.img = Image.alpha_composite(self.img, tmp)

    def lines(self, draw_fn):
        """Details drawn on top without an outline (folds, buttons, lashes)."""
        tmp = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        draw_fn(ImageDraw.Draw(tmp))
        self.img = Image.alpha_composite(self.img, tmp)

    def save(self, path):
        self.img.resize((W, H), Image.Resampling.LANCZOS).save(path, optimize=True)


def limb(d, pts, width, fill):
    p = sc(pts)
    d.line(p, fill=fill, width=int(width * S), joint="curve")
    r = width * S / 2
    for x, y in (p[0], p[-1]):
        d.ellipse([x - r, y - r, x + r, y + r], fill=fill)


# ---------------------------------------------------------------- body geometry
L_ARM = [(87, 172), (76, 236), (70, 298)]
R_ARM = [(169, 172), (180, 236), (186, 298)]
L_LEG = [(114, 292), (112, 390), (112, 476)]
R_LEG = [(142, 292), (144, 390), (144, 476)]
TORSO = [(90, 162), (166, 162), (172, 178), (160, 236), (160, 296), (96, 296), (96, 236), (84, 178)]
HEAD = (94, 46, 162, 134)          # skull
JAW = [(96, 98), (160, 98), (152, 128), (128, 150), (104, 128)]
EYE_L, EYE_R, EYE_Y = 112, 144, 104


def head_shape(d, fill, grow=0):
    x0, y0, x1, y1 = HEAD
    d.ellipse(box(x0 - grow, y0 - grow, x1 + grow, y1 + grow), fill=fill)
    d.polygon(sc(JAW), fill=fill)


# ---------------------------------------------------------------- skin
SKINS = [(255, 224, 196), (244, 200, 164), (222, 172, 128), (186, 132, 92), (140, 94, 64), (98, 66, 46)]


def make_skin(tone):
    c = SKINS[tone] + (255,)
    dk = shade(c, 0.86)
    L = Layer()
    # legs, then the body with arms (the outfit covers most of it)
    L.piece(lambda d: [limb(d, L_LEG, 24, c), limb(d, R_LEG, 24, c)])
    L.piece(lambda d: [d.polygon(sc(TORSO), fill=c), d.rectangle(box(118, 130, 138, 166), fill=c),
                       limb(d, L_ARM, 17, c), limb(d, R_ARM, 17, c)],
            lambda d: d.polygon(sc([(118, 148), (138, 148), (138, 166), (118, 166)]), fill=dk))
    # hands
    L.piece(lambda d: [d.ellipse(box(60, 292, 80, 316), fill=c), d.ellipse(box(176, 292, 196, 316), fill=c)])
    # ears, then the head
    L.piece(lambda d: [d.ellipse(box(86, 92, 100, 116), fill=c), d.ellipse(box(156, 92, 170, 116), fill=c)])
    L.piece(lambda d: head_shape(d, c),
            lambda d: d.polygon(sc([(150, 100), (162, 96), (152, 128), (134, 146)]), fill=dk))
    return L


# ---------------------------------------------------------------- outfits
def top(d, color, sleeve="long", length=298):
    d.polygon(sc([(86, 160), (170, 160), (176, 178), (164, 236), (164, length), (92, length), (92, 236), (80, 178)]), fill=color)


def sleeves(d, color, kind="long", width=23):
    if kind == "long":
        limb(d, L_ARM[:2] + [(71, 290)], width, color)
        limb(d, R_ARM[:2] + [(185, 290)], width, color)
    elif kind == "short":
        limb(d, [(88, 174), (80, 212)], width + 2, color)
        limb(d, [(168, 174), (176, 212)], width + 2, color)


def pants(d, color, cuff=468):
    d.polygon(sc([(94, 280), (162, 280), (164, 300)]), fill=color)
    limb(d, [(114, 292), (112, 390), (112, cuff)], 29, color)
    limb(d, [(142, 292), (144, 390), (144, cuff)], 29, color)


def shoes(d, color):
    d.rounded_rectangle(box(96, 462, 126, 492), radius=7 * S, fill=color)
    d.rounded_rectangle(box(130, 462, 160, 492), radius=7 * S, fill=color)


def outfit_hoodie():
    L = Layer()
    teal, jeans, sneak = (40, 150, 160, 255), (60, 84, 140, 255), (235, 235, 240, 255)
    L.piece(lambda d: pants(d, jeans), lambda d: d.polygon(sc([(140, 296), (160, 296), (152, 468), (140, 468)]), fill=shade(jeans, .85)))
    L.piece(lambda d: shoes(d, sneak), lambda d: [d.rectangle(box(96, 484, 126, 492), fill=(200, 60, 60, 255)), d.rectangle(box(130, 484, 160, 492), fill=(200, 60, 60, 255))])
    L.piece(lambda d: [top(d, teal, length=300), sleeves(d, teal)],
            lambda d: d.polygon(sc([(150, 170), (176, 178), (164, 300), (148, 300)]), fill=shade(teal, .82)))
    L.piece(lambda d: d.polygon(sc([(104, 158), (152, 158), (140, 180), (128, 186), (116, 180)]), fill=shade(teal, .7)))  # hood rim
    L.lines(lambda d: [d.rounded_rectangle(box(106, 250, 150, 280), radius=4 * S, outline=shade(teal, .6), width=S * 2),
                       d.line(sc([(122, 186), (120, 214)]), fill=(240, 240, 240, 255), width=S * 2),
                       d.line(sc([(134, 186), (136, 214)]), fill=(240, 240, 240, 255), width=S * 2)])
    return L


def outfit_longcoat():
    L = Layer()
    navy, gold, shirt, dark = (36, 44, 92, 255), (230, 186, 70, 255), (120, 60, 70, 255), (34, 34, 44, 255)
    L.piece(lambda d: pants(d, dark))
    L.piece(lambda d: [d.rounded_rectangle(box(94, 440, 128, 494), radius=6 * S, fill=(60, 44, 36, 255)),
                       d.rounded_rectangle(box(128, 440, 162, 494), radius=6 * S, fill=(60, 44, 36, 255))])
    L.piece(lambda d: top(d, shirt, length=290))
    # open coat: two long panels to the knees
    L.piece(lambda d: [d.polygon(sc([(84, 160), (118, 160), (124, 230), (116, 410), (72, 404), (86, 236), (78, 178)]), fill=navy),
                       d.polygon(sc([(138, 160), (172, 160), (178, 178), (170, 236), (184, 404), (140, 410), (132, 230)]), fill=navy),
                       sleeves(d, navy, width=24)],
            lambda d: d.polygon(sc([(150, 160), (178, 178), (184, 404), (160, 406)]), fill=shade(navy, .78)))
    L.lines(lambda d: [d.line(sc([(118, 162), (124, 230), (116, 408)]), fill=gold, width=S * 3),
                       d.line(sc([(138, 162), (132, 230), (140, 408)]), fill=gold, width=S * 3),
                       d.line(sc([(72, 403), (116, 409)]), fill=gold, width=S * 3),
                       d.line(sc([(140, 409), (184, 403)]), fill=gold, width=S * 3),
                       d.rectangle(box(62, 280, 80, 286), fill=gold), d.rectangle(box(176, 280, 194, 286), fill=gold)])
    L.piece(lambda d: [d.polygon(sc([(98, 150), (116, 162), (104, 192)]), fill=navy), d.polygon(sc([(158, 150), (140, 162), (152, 192)]), fill=navy)])  # collar
    return L


def outfit_blazer():
    L = Layer()
    blue, white, grey, tie = (44, 82, 170, 255), (245, 245, 248, 255), (110, 110, 122, 255), (200, 40, 50, 255)
    L.piece(lambda d: pants(d, grey))
    L.piece(lambda d: shoes(d, (40, 30, 30, 255)))
    L.piece(lambda d: [top(d, blue), sleeves(d, blue)],
            lambda d: d.polygon(sc([(150, 170), (176, 178), (164, 300), (150, 300)]), fill=shade(blue, .8)))
    L.piece(lambda d: d.polygon(sc([(114, 160), (142, 160), (128, 232)]), fill=white))
    L.piece(lambda d: d.polygon(sc([(124, 168), (132, 168), (135, 222), (128, 232), (121, 222)]), fill=tie))
    L.lines(lambda d: [d.line(sc([(114, 160), (128, 232), (142, 160)]), fill=INK, width=S * 2),
                       d.ellipse(box(124, 246, 132, 254), fill=(230, 200, 90, 255)), d.ellipse(box(124, 266, 132, 274), fill=(230, 200, 90, 255)),
                       d.rectangle(box(102, 196, 116, 200), fill=white)])
    return L


def outfit_tank():
    L = Layer()
    black, olive, boot = (36, 36, 44, 255), (104, 112, 62, 255), (70, 50, 34, 255)
    L.piece(lambda d: pants(d, olive), lambda d: [d.rectangle(box(98, 360, 112, 388), fill=shade(olive, .8)), d.rectangle(box(146, 360, 160, 388), fill=shade(olive, .8))])
    L.piece(lambda d: [d.rounded_rectangle(box(95, 446, 129, 494), radius=6 * S, fill=boot), d.rounded_rectangle(box(127, 446, 161, 494), radius=6 * S, fill=boot)])
    L.piece(lambda d: d.polygon(sc([(100, 160), (112, 160), (128, 176), (144, 160), (156, 160), (164, 236), (164, 300), (92, 300), (92, 236)]), fill=black))
    L.piece(lambda d: d.rectangle(box(92, 284, 164, 296), fill=(90, 60, 40, 255)))  # belt
    L.lines(lambda d: [d.rectangle(box(122, 284, 134, 296), fill=(200, 200, 210, 255)),
                       d.rectangle(box(64, 282, 82, 290), fill=black), d.rectangle(box(174, 282, 192, 290), fill=black)])  # wristbands
    return L


def outfit_techsuit():
    L = Layer()
    white, cyan, grey = (232, 236, 244, 255), (40, 200, 230, 255), (150, 160, 176, 255)
    L.piece(lambda d: pants(d, white, cuff=478), lambda d: [d.polygon(sc([(140, 300), (160, 300), (152, 478), (140, 478)]), fill=shade(white, .84))])
    L.piece(lambda d: shoes(d, grey))
    L.piece(lambda d: [top(d, white, length=300), sleeves(d, white)],
            lambda d: d.polygon(sc([(150, 170), (176, 178), (164, 300), (150, 300)]), fill=shade(white, .84)))
    L.piece(lambda d: d.polygon(sc([(112, 156), (144, 156), (148, 174), (108, 174)]), fill=grey))  # high collar
    L.lines(lambda d: [d.line(sc([(128, 176), (128, 300)]), fill=cyan, width=S * 3),
                       d.line(sc([(96, 210), (160, 210)]), fill=cyan, width=S * 2),
                       d.line(sc([(112, 300), (112, 470)]), fill=cyan, width=S * 2),
                       d.line(sc([(144, 300), (144, 470)]), fill=cyan, width=S * 2),
                       d.line(sc([(78, 230), (72, 286)]), fill=cyan, width=S * 2),
                       d.line(sc([(178, 230), (184, 286)]), fill=cyan, width=S * 2),
                       d.ellipse(box(122, 228, 134, 240), fill=cyan)])
    return L


def outfit_redjacket():
    L = Layer()
    red, black, white = (186, 40, 46, 255), (30, 30, 36, 255), (240, 240, 240, 255)
    L.piece(lambda d: pants(d, black))
    L.piece(lambda d: shoes(d, white), lambda d: [d.rectangle(box(96, 486, 126, 492), fill=black), d.rectangle(box(130, 486, 160, 492), fill=black)])
    L.piece(lambda d: top(d, black, length=296))
    L.piece(lambda d: [d.polygon(sc([(84, 160), (120, 160), (118, 280), (92, 284), (92, 236), (78, 178)]), fill=red),
                       d.polygon(sc([(136, 160), (172, 160), (178, 178), (164, 236), (164, 284), (138, 280)]), fill=red),
                       sleeves(d, red)],
            lambda d: d.polygon(sc([(150, 168), (178, 178), (164, 284), (150, 282)]), fill=shade(red, .78)))
    L.piece(lambda d: [d.polygon(sc([(100, 144), (118, 158), (110, 188), (92, 166)]), fill=red), d.polygon(sc([(156, 144), (138, 158), (146, 188), (164, 166)]), fill=red)])
    L.lines(lambda d: [d.rectangle(box(66, 270, 80, 282), fill=black), d.rectangle(box(176, 270, 190, 282), fill=black),
                       d.line(sc([(118, 190), (118, 278)]), fill=(250, 210, 80, 255), width=S * 2)])
    return L


def outfit_tunic():
    L = Layer()
    purple, sash, dark, trim = (98, 52, 140, 255), (230, 176, 60, 255), (46, 36, 60, 255), (200, 190, 230, 255)
    L.piece(lambda d: pants(d, dark))
    L.piece(lambda d: [d.rounded_rectangle(box(94, 444, 128, 494), radius=6 * S, fill=(40, 30, 50, 255)), d.rounded_rectangle(box(128, 444, 162, 494), radius=6 * S, fill=(40, 30, 50, 255))])
    # sleeveless long tunic, split at the front
    L.piece(lambda d: [d.polygon(sc([(92, 160), (164, 160), (172, 176), (164, 236), (176, 420), (132, 424), (128, 330), (124, 424), (80, 420), (92, 236), (84, 176)]), fill=purple)],
            lambda d: d.polygon(sc([(150, 168), (172, 176), (176, 420), (150, 422)]), fill=shade(purple, .78)))
    L.piece(lambda d: d.rectangle(box(90, 270, 166, 286), fill=sash))
    L.lines(lambda d: [d.line(sc([(80, 419), (124, 423)]), fill=trim, width=S * 3), d.line(sc([(132, 423), (176, 419)]), fill=trim, width=S * 3),
                       d.line(sc([(128, 164), (128, 270)]), fill=trim, width=S * 2),
                       d.polygon(sc([(120, 278), (128, 270), (136, 278), (128, 286)]), fill=(150, 40, 60, 255))])
    return L


def outfit_trench():
    L = Layer()
    beige, brown, shirt = (196, 166, 116, 255), (90, 64, 44, 255), (52, 60, 70, 255)
    L.piece(lambda d: pants(d, (58, 56, 64, 255)))
    L.piece(lambda d: shoes(d, brown))
    L.piece(lambda d: [d.polygon(sc([(84, 160), (172, 160), (178, 178), (168, 236), (176, 424), (80, 424), (88, 236), (78, 178)]), fill=beige), sleeves(d, beige, width=24)],
            lambda d: d.polygon(sc([(148, 166), (178, 178), (176, 424), (148, 424)]), fill=shade(beige, .8)))
    L.piece(lambda d: d.polygon(sc([(112, 158), (144, 158), (128, 200)]), fill=shirt))
    L.piece(lambda d: [d.polygon(sc([(96, 152), (114, 158), (126, 214), (104, 190)]), fill=beige), d.polygon(sc([(160, 152), (142, 158), (130, 214), (152, 190)]), fill=beige)])
    L.piece(lambda d: d.rectangle(box(86, 268, 170, 280), fill=brown))
    L.lines(lambda d: [d.line(sc([(128, 214), (128, 424)]), fill=shade(beige, .6), width=S * 2),
                       *[d.ellipse(box(116, y, 122, y + 6), fill=brown) for y in (226, 252, 300, 330)],
                       *[d.ellipse(box(134, y, 140, y + 6), fill=brown) for y in (226, 252, 300, 330)],
                       d.rectangle(box(124, 268, 134, 280), fill=(210, 190, 120, 255))])
    return L


OUTFITS = [outfit_hoodie, outfit_longcoat, outfit_blazer, outfit_tank, outfit_techsuit, outfit_redjacket, outfit_tunic, outfit_trench]


# ---------------------------------------------------------------- hair (head)
def cap(d, color, top=36, sides=112):
    """The hair over the skull."""
    d.chord(box(88, top, 168, 120), 180, 360, fill=color)
    d.rectangle(box(88, 76, 101, sides), fill=color)
    d.rectangle(box(155, 76, 168, sides), fill=color)


def hair_spiky():
    c, hi = (40, 140, 150, 255), (220, 240, 240, 255)
    front = Layer()
    spikes = [(84, 96), (66, 60), (96, 54), (86, 20), (116, 40), (126, 4), (140, 38), (168, 14), (160, 52), (192, 52), (172, 92)]

    def f(d):
        cap(d, c, top=34, sides=100)
        d.polygon(sc(spikes), fill=c)
        # bangs
        d.polygon(sc([(92, 70), (100, 96), (110, 80), (120, 95), (128, 80), (136, 95), (146, 80), (156, 96), (164, 70)]), fill=c)
    front.piece(f, lambda d: d.polygon(sc([(140, 38), (168, 14), (160, 52), (192, 52), (172, 92), (150, 78)]), fill=shade(c, .8)))
    front.lines(lambda d: d.polygon(sc([(120, 95), (124, 76), (132, 76), (128, 82)]), fill=hi))  # a white lock
    return front, None


def hair_neat():
    c = (58, 40, 30, 255)
    front = Layer()

    def f(d):
        cap(d, c, top=38, sides=104)
        d.polygon(sc([(88, 74), (96, 98), (106, 88), (166, 88), (168, 74)]), fill=c)  # side part
    front.piece(f, lambda d: d.polygon(sc([(130, 40), (168, 70), (168, 104), (150, 90)]), fill=shade(c, .78)))
    front.lines(lambda d: d.line(sc([(112, 44), (108, 72)]), fill=shade(c, 1.4), width=S * 2))
    return front, None


def hair_long():
    c = (226, 226, 236, 255)
    back = Layer()
    back.piece(lambda d: d.polygon(sc([(88, 80), (168, 80), (182, 250), (160, 262), (128, 250), (96, 262), (74, 250)]), fill=c),
               lambda d: d.polygon(sc([(128, 80), (168, 80), (182, 250), (160, 262), (128, 250)]), fill=shade(c, .82)))
    front = Layer()

    def f(d):
        cap(d, c, top=36, sides=110)
        d.polygon(sc([(88, 76), (84, 196), (98, 150), (100, 96), (116, 92), (128, 74), (140, 92), (156, 96), (158, 150), (172, 196), (168, 76)]), fill=c)
    front.piece(f, lambda d: d.polygon(sc([(140, 40), (168, 76), (172, 196), (158, 150)]), fill=shade(c, .8)))
    return front, back


def hair_ponytail():
    c = (196, 60, 52, 255)
    back = Layer()
    back.piece(lambda d: [d.polygon(sc([(150, 54), (196, 70), (204, 150), (186, 220), (178, 150), (160, 96)]), fill=c)],
               lambda d: d.polygon(sc([(178, 90), (204, 150), (186, 220), (186, 140)]), fill=shade(c, .78)))
    front = Layer()

    def f(d):
        cap(d, c, top=38, sides=100)
        d.polygon(sc([(90, 70), (96, 100), (110, 84), (122, 94), (132, 80), (166, 92), (166, 70)]), fill=c)
    front.piece(f, lambda d: d.polygon(sc([(134, 40), (166, 70), (166, 92)]), fill=shade(c, .8)))
    front.piece(lambda d: d.ellipse(box(150, 50, 166, 66), fill=(250, 210, 60, 255)))  # hair tie
    return front, back


def hair_bob():
    c = (30, 30, 40, 255)
    front = Layer()

    def f(d):
        cap(d, c, top=38, sides=136)
        d.rectangle(box(88, 88, 102, 140), fill=c)
        d.rectangle(box(154, 88, 168, 140), fill=c)
        d.polygon(sc([(92, 72), (96, 92), (164, 92), (164, 72)]), fill=c)  # straight fringe
    front.piece(f, lambda d: d.polygon(sc([(128, 40), (166, 70), (168, 140), (154, 140)]), fill=shade(c, 1.5)))
    front.lines(lambda d: d.arc(box(102, 46, 140, 90), 200, 290, fill=(110, 110, 140, 255), width=S * 2))
    return front, None


def hair_wild():
    c = (226, 112, 44, 255)
    front = Layer()
    pts = [(88, 86), (56, 74), (84, 70), (64, 30), (100, 46), (104, 2), (126, 34), (146, 0), (156, 40), (190, 22), (176, 66), (204, 78), (168, 86)]

    def f(d):
        cap(d, c, top=34, sides=108)
        d.polygon(sc(pts), fill=c)
        d.polygon(sc([(94, 72), (100, 98), (114, 84), (128, 98), (140, 84), (156, 98), (162, 72)]), fill=c)
    front.piece(f, lambda d: d.polygon(sc([(146, 0), (156, 40), (190, 22), (176, 66), (204, 78), (168, 86), (150, 80)]), fill=shade(c, .78)))
    front.lines(lambda d: [d.line(sc([(112, 40), (106, 16)]), fill=shade(c, 1.25), width=S * 2), d.line(sc([(140, 36), (146, 12)]), fill=shade(c, 1.25), width=S * 2)])
    return front, None


def hair_sideswept():
    c = (236, 196, 90, 255)
    front = Layer()

    def f(d):
        cap(d, c, top=36, sides=104)
        d.polygon(sc([(86, 72), (90, 100), (104, 86), (152, 98), (142, 86), (170, 100), (168, 66)]), fill=c)
    front.piece(f, lambda d: d.polygon(sc([(96, 84), (152, 98), (142, 86), (120, 82)]), fill=shade(c, .82)))
    return front, None


def hair_undercut():
    c, side = (24, 24, 30, 255), (90, 90, 100, 255)
    front = Layer()
    front.piece(lambda d: [d.chord(box(90, 40, 166, 116), 180, 360, fill=side), d.rectangle(box(90, 76, 98, 100), fill=side), d.rectangle(box(158, 76, 166, 100), fill=side)])
    front.piece(lambda d: [d.polygon(sc([(92, 60), (110, 30), (150, 26), (174, 44), (168, 70), (100, 74)]), fill=c),
                           d.polygon(sc([(150, 60), (186, 50), (168, 76)]), fill=c)],
                lambda d: d.polygon(sc([(150, 26), (186, 50), (168, 76), (140, 70)]), fill=shade(c, 2.2)))
    return front, None


HAIRS = [hair_spiky, hair_neat, hair_long, hair_ponytail, hair_bob, hair_wild, hair_sideswept, hair_undercut]


# ---------------------------------------------------------------- faces (brows, nose, mouth)
def make_face(kind):
    L = Layer()
    brow = (50, 36, 30, 255)
    mouth_dark = (110, 40, 40, 255)
    nose = (150, 90, 70, 160)

    def brows(d, tilt=0, y=88, thick=3):
        d.line(sc([(102, y + tilt), (122, y - tilt)]), fill=brow, width=S * thick)
        d.line(sc([(134, y - tilt), (154, y + tilt)]), fill=brow, width=S * thick)

    def f(d):
        d.line(sc([(129, 112), (126, 120), (130, 121)]), fill=nose, width=S * 2)
        if kind == 0:      # calm
            brows(d)
            d.line(sc([(120, 134), (136, 134)]), fill=INK, width=S * 2)
        elif kind == 1:    # smile
            brows(d, tilt=-1)
            d.arc(box(116, 124, 140, 140), 20, 160, fill=INK, width=S * 2)
        elif kind == 2:    # big grin
            brows(d, tilt=-2)
            d.chord(box(114, 126, 142, 144), 0, 180, fill=mouth_dark)
            d.rectangle(box(118, 135, 138, 138), fill=(250, 250, 250, 255))
        elif kind == 3:    # serious
            brows(d, tilt=3, thick=4)
            d.line(sc([(118, 135), (138, 133)]), fill=INK, width=S * 2)
        elif kind == 4:    # smirk
            d.line(sc([(102, 88), (122, 86)]), fill=brow, width=S * 3)
            d.line(sc([(134, 84), (154, 88)]), fill=brow, width=S * 3)
            d.line(sc([(118, 135), (132, 135), (140, 130)]), fill=INK, width=S * 2)
        elif kind == 5:    # surprised
            brows(d, tilt=-2, y=84)
            d.ellipse(box(123, 128, 133, 140), fill=mouth_dark)
    L.lines(f)
    return L


# ---------------------------------------------------------------- eyes
IRIS = [(60, 140, 230), (60, 170, 90), (220, 150, 40), (200, 40, 50), (140, 70, 200), (130, 140, 150)]


def make_eyes(kind):
    L = Layer()
    iris = IRIS[kind] + (255,)
    dark = shade(iris, .45)

    def one(d, cx, mirror):
        s = -1 if mirror else 1
        if kind in (0, 4):        # big round
            d.ellipse(box(cx - 9, EYE_Y - 9, cx + 9, EYE_Y + 8), fill=(255, 255, 255, 255))
            d.ellipse(box(cx - 6, EYE_Y - 7, cx + 6, EYE_Y + 8), fill=iris)
            d.ellipse(box(cx - 3, EYE_Y - 3, cx + 3, EYE_Y + 4), fill=dark)
            d.arc(box(cx - 10, EYE_Y - 10, cx + 10, EYE_Y + 8), 190, 350, fill=INK, width=S * 3)
        elif kind in (1, 3):      # sharp
            pts = [(cx - 10 * s, EYE_Y + 2), (cx - 2 * s, EYE_Y - 7), (cx + 10 * s, EYE_Y - 4), (cx + 6 * s, EYE_Y + 5), (cx - 4 * s, EYE_Y + 6)]
            d.polygon(sc(pts), fill=(255, 255, 255, 255))
            d.ellipse(box(cx - 5, EYE_Y - 6, cx + 5, EYE_Y + 6), fill=iris)
            d.ellipse(box(cx - 2, EYE_Y - 3, cx + 2, EYE_Y + 3), fill=dark)
            d.line(sc([(cx - 11 * s, EYE_Y + 3), (cx - 2 * s, EYE_Y - 8), (cx + 11 * s, EYE_Y - 5)]), fill=INK, width=S * 3)
        elif kind == 2:           # half-closed, relaxed
            d.chord(box(cx - 9, EYE_Y - 7, cx + 9, EYE_Y + 7), 350, 190, fill=(255, 255, 255, 255))
            d.chord(box(cx - 6, EYE_Y - 6, cx + 6, EYE_Y + 7), 340, 200, fill=iris)
            d.chord(box(cx - 3, EYE_Y - 3, cx + 3, EYE_Y + 4), 330, 210, fill=dark)
            d.line(sc([(cx - 10, EYE_Y - 1), (cx + 10, EYE_Y - 1)]), fill=INK, width=S * 3)
        else:                     # narrow, cool
            d.ellipse(box(cx - 10, EYE_Y - 4, cx + 10, EYE_Y + 5), fill=(255, 255, 255, 255))
            d.ellipse(box(cx - 5, EYE_Y - 4, cx + 5, EYE_Y + 5), fill=iris)
            d.ellipse(box(cx - 2, EYE_Y - 2, cx + 2, EYE_Y + 3), fill=dark)
            d.line(sc([(cx - 11, EYE_Y - 3), (cx + 11, EYE_Y - 5)]) if not mirror else sc([(cx - 11, EYE_Y - 5), (cx + 11, EYE_Y - 3)]), fill=INK, width=S * 3)
        # highlight
        d.ellipse(box(cx + 1, EYE_Y - 4, cx + 4, EYE_Y - 1), fill=(255, 255, 255, 255))

    L.lines(lambda d: [one(d, EYE_L, False), one(d, EYE_R, True)])
    return L



# ---------------------------------------------------------------- glasses
def make_glasses(kind):
    L = Layer()
    if kind == 1:      # round
        def f(d):
            for cx in (EYE_L, EYE_R):
                d.ellipse(box(cx - 12, EYE_Y - 11, cx + 12, EYE_Y + 11), outline=(60, 50, 40, 255), width=S * 2, fill=(200, 230, 255, 50))
            d.line(sc([(EYE_L + 12, EYE_Y - 2), (EYE_R - 12, EYE_Y - 2)]), fill=(60, 50, 40, 255), width=S * 2)
            d.line(sc([(EYE_L - 12, EYE_Y - 2), (92, EYE_Y - 4)]), fill=(60, 50, 40, 255), width=S * 2)
            d.line(sc([(EYE_R + 12, EYE_Y - 2), (164, EYE_Y - 4)]), fill=(60, 50, 40, 255), width=S * 2)
        L.lines(f)
    elif kind == 2:    # dark shades
        L.piece(lambda d: [d.rounded_rectangle(box(EYE_L - 14, EYE_Y - 9, EYE_L + 11, EYE_Y + 8), radius=4 * S, fill=(20, 20, 30, 240)),
                           d.rounded_rectangle(box(EYE_R - 11, EYE_Y - 9, EYE_R + 14, EYE_Y + 8), radius=4 * S, fill=(20, 20, 30, 240)),
                           d.rectangle(box(EYE_L + 10, EYE_Y - 7, EYE_R - 10, EYE_Y - 4), fill=(20, 20, 30, 255))])
        L.lines(lambda d: [d.line(sc([(EYE_L - 10, EYE_Y - 5), (EYE_L - 4, EYE_Y - 7)]), fill=(140, 140, 170, 255), width=S * 2),
                           d.line(sc([(EYE_R - 6, EYE_Y - 5), (EYE_R, EYE_Y - 7)]), fill=(140, 140, 170, 255), width=S * 2)])
    elif kind == 3:    # visor band
        L.piece(lambda d: d.polygon(sc([(88, EYE_Y - 10), (168, EYE_Y - 10), (166, EYE_Y + 6), (128, EYE_Y + 10), (90, EYE_Y + 6)]), fill=(60, 220, 230, 170)))
        L.lines(lambda d: d.line(sc([(96, EYE_Y - 6), (160, EYE_Y - 6)]), fill=(220, 255, 255, 200), width=S * 2))
    elif kind == 4:    # half rim
        def f(d):
            for cx in (EYE_L, EYE_R):
                d.line(sc([(cx - 13, EYE_Y - 7), (cx + 13, EYE_Y - 7)]), fill=(140, 30, 40, 255), width=S * 3)
                d.arc(box(cx - 13, EYE_Y - 12, cx + 13, EYE_Y + 10), 0, 180, fill=(140, 30, 40, 120), width=S * 1)
            d.line(sc([(EYE_L + 13, EYE_Y - 7), (EYE_R - 13, EYE_Y - 7)]), fill=(140, 30, 40, 255), width=S * 2)
        L.lines(f)
    elif kind == 5:    # monocle
        def f(d):
            d.ellipse(box(EYE_R - 12, EYE_Y - 12, EYE_R + 12, EYE_Y + 12), outline=(220, 180, 60, 255), width=S * 3, fill=(220, 240, 255, 50))
            d.line(sc([(EYE_R + 8, EYE_Y + 9), (166, 150), (160, 190)]), fill=(220, 180, 60, 255), width=S * 1)
        L.lines(f)
    return L


GLASSES = 6


# ---------------------------------------------------------------- extras
def make_extra(kind):
    front, back = Layer(), None
    if kind == 1:    # scarf
        c = (210, 50, 60, 255)
        front.piece(lambda d: [d.rounded_rectangle(box(106, 146, 152, 172), radius=10 * S, fill=c),
                               d.polygon(sc([(136, 162), (152, 166), (160, 236), (144, 240)]), fill=c)],
                    lambda d: d.polygon(sc([(144, 168), (152, 166), (160, 236), (150, 238)]), fill=shade(c, .75)))
        front.lines(lambda d: [d.line(sc([(146, 236), (146, 246)]), fill=c, width=S * 2), d.line(sc([(152, 236), (153, 246)]), fill=c, width=S * 2), d.line(sc([(158, 234), (160, 244)]), fill=c, width=S * 2)])
    elif kind == 2:  # headband
        c = (240, 240, 245, 255)
        front.piece(lambda d: [d.polygon(sc([(90, 70), (166, 70), (168, 82), (88, 82)]), fill=c),
                               d.polygon(sc([(164, 74), (188, 86), (184, 96), (162, 82)]), fill=c)])
        front.lines(lambda d: d.ellipse(box(122, 71, 134, 81), fill=(40, 120, 200, 255)))
    elif kind == 3:  # cape
        c, lining = (30, 30, 40, 255), (170, 30, 40, 255)
        back = Layer()
        back.piece(lambda d: d.polygon(sc([(82, 158), (174, 158), (214, 440), (128, 460), (42, 440)]), fill=lining),
                   lambda d: d.polygon(sc([(82, 158), (128, 158), (128, 460), (42, 440)]), fill=c))
        front.piece(lambda d: [d.polygon(sc([(80, 156), (104, 160), (86, 206), (70, 200)]), fill=c), d.polygon(sc([(176, 156), (152, 160), (170, 206), (186, 200)]), fill=c)])
        front.piece(lambda d: [d.ellipse(box(98, 156, 112, 170), fill=(230, 190, 70, 255)), d.ellipse(box(144, 156, 158, 170), fill=(230, 190, 70, 255))])
    elif kind == 4:  # headphones
        c = (50, 50, 60, 255)
        front.piece(lambda d: d.arc(box(84, 34, 172, 130), 180, 360, fill=c, width=S * 6))
        front.piece(lambda d: [d.rounded_rectangle(box(80, 88, 98, 122), radius=6 * S, fill=c), d.rounded_rectangle(box(158, 88, 176, 122), radius=6 * S, fill=c)])
        front.lines(lambda d: [d.ellipse(box(84, 98, 94, 112), fill=(60, 220, 120, 255)), d.ellipse(box(162, 98, 172, 112), fill=(60, 220, 120, 255))])
    elif kind == 5:  # pendant
        front.lines(lambda d: d.arc(box(110, 140, 146, 196), 20, 160, fill=(220, 190, 80, 255), width=S * 2))
        front.piece(lambda d: d.polygon(sc([(128, 190), (138, 202), (128, 218), (118, 202)]), fill=(60, 200, 210, 255)))
    elif kind == 6:  # shoulder armour
        c = (150, 160, 176, 255)
        front.piece(lambda d: d.chord(box(150, 154, 196, 200), 180, 360, fill=c),
                    lambda d: d.chord(box(172, 154, 196, 200), 180, 360, fill=shade(c, .75)))
        front.piece(lambda d: d.chord(box(156, 170, 200, 210), 180, 360, fill=c))
        front.lines(lambda d: d.ellipse(box(168, 164, 174, 170), fill=(60, 60, 70, 255)))
    return front, back


EXTRAS = 7


# ---------------------------------------------------------------- duel disks (worn on the left forearm, all original shapes)
def rot(pts, cx, cy, deg):
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    return [(cx + (x - cx) * ca - (y - cy) * sa, cy + (x - cx) * sa + (y - cy) * ca) for x, y in pts]


def make_disk(kind):
    L = Layer()
    cx, cy = 73, 268  # forearm
    if kind == 1:    # long bar with five card slots
        body, glow = (70, 80, 100, 255), (80, 220, 255, 255)
        bar = rot([(cx - 6, cy - 10), (cx + 6, cy - 10), (cx + 6, cy + 104), (cx - 6, cy + 104)], cx, cy, 38)
        L.piece(lambda d: d.polygon(sc(bar), fill=body))
        for i in range(5):
            slot = rot([(cx - 4, cy + 14 + i * 19), (cx + 4, cy + 14 + i * 19), (cx + 4, cy + 28 + i * 19), (cx - 4, cy + 28 + i * 19)], cx, cy, 38)
            L.lines(lambda d, s=slot: d.polygon(sc(s), fill=glow))
        L.piece(lambda d: d.ellipse(box(cx - 13, cy - 13, cx + 13, cy + 13), fill=body))
        L.lines(lambda d: d.ellipse(box(cx - 6, cy - 6, cx + 6, cy + 6), fill=glow))
    elif kind == 2:  # round shield
        L.piece(lambda d: d.ellipse(box(cx - 30, cy - 30, cx + 30, cy + 30), fill=(170, 60, 50, 255)),
                lambda d: d.pieslice(box(cx - 30, cy - 30, cx + 30, cy + 30), 0, 180, fill=(130, 40, 36, 255)))
        L.lines(lambda d: [d.ellipse(box(cx - 20, cy - 20, cx + 20, cy + 20), outline=(240, 200, 80, 255), width=S * 2),
                           d.ellipse(box(cx - 7, cy - 7, cx + 7, cy + 7), fill=(240, 200, 80, 255))])
    elif kind == 3:  # crescent wings
        wing = (230, 230, 240, 255)
        L.piece(lambda d: [d.polygon(sc([(cx, cy - 10), (cx - 60, cy - 40), (cx - 40, cy), (cx - 66, cy + 20), (cx, cy + 12)]), fill=wing)],
                lambda d: d.polygon(sc([(cx, cy + 2), (cx - 40, cy), (cx - 66, cy + 20), (cx, cy + 12)]), fill=shade(wing, .8)))
        L.piece(lambda d: d.ellipse(box(cx - 12, cy - 12, cx + 12, cy + 12), fill=(110, 60, 170, 255)))
        L.lines(lambda d: d.ellipse(box(cx - 5, cy - 5, cx + 5, cy + 5), fill=(240, 120, 255, 255)))
    elif kind == 4:  # compact gauntlet with a holo panel
        L.piece(lambda d: d.rounded_rectangle(box(cx - 13, cy - 22, cx + 13, cy + 22), radius=5 * S, fill=(50, 54, 64, 255)))
        L.lines(lambda d: [d.polygon(sc([(cx - 14, cy - 18), (cx - 64, cy - 34), (cx - 64, cy + 16), (cx - 14, cy + 4)]), fill=(80, 230, 180, 90)),
                           d.line(sc([(cx - 14, cy - 18), (cx - 64, cy - 34), (cx - 64, cy + 16), (cx - 14, cy + 4)]), fill=(140, 255, 210, 220), width=S * 2),
                           d.rectangle(box(cx - 6, cy - 14, cx + 6, cy - 4), fill=(140, 255, 210, 255))])
    elif kind == 5:  # hexagon tech plate
        hexa = [(cx + 30 * math.cos(math.radians(a)), cy + 30 * math.sin(math.radians(a))) for a in range(0, 360, 60)]
        inner = [(cx + 16 * math.cos(math.radians(a)), cy + 16 * math.sin(math.radians(a))) for a in range(30, 390, 60)]
        L.piece(lambda d: d.polygon(sc(hexa), fill=(40, 70, 60, 255)),
                lambda d: d.polygon(sc([hexa[0], hexa[1], hexa[2], (cx, cy)]), fill=(30, 52, 46, 255)))
        L.lines(lambda d: [d.polygon(sc(inner), outline=(120, 240, 120, 255), width=S * 2), d.ellipse(box(cx - 5, cy - 5, cx + 5, cy + 5), fill=(120, 240, 120, 255))])
    elif kind == 6:  # flame disk (story mode reward): a blade of three flame tongues around a gold core
        red, orange, gold = (196, 48, 30, 255), (250, 130, 40, 255), (255, 214, 90, 255)
        flame = [(cx + 6, cy - 12), (cx - 22, cy - 30), (cx - 30, cy - 58), (cx - 40, cy - 30), (cx - 58, cy - 40),
                 (cx - 52, cy - 10), (cx - 74, cy + 4), (cx - 46, cy + 12), (cx - 56, cy + 34), (cx - 22, cy + 18), (cx + 6, cy + 12)]
        inner = [(cx, cy - 8), (cx - 22, cy - 20), (cx - 28, cy - 38), (cx - 36, cy - 18), (cx - 50, cy - 6),
                 (cx - 38, cy + 6), (cx - 42, cy + 22), (cx - 18, cy + 10), (cx, cy + 8)]
        L.piece(lambda d: d.polygon(sc(flame), fill=red),
                lambda d: d.polygon(sc([(cx + 6, cy), (cx - 74, cy + 4), (cx - 46, cy + 12), (cx - 56, cy + 34), (cx - 22, cy + 18), (cx + 6, cy + 12)]),
                                    fill=shade(red, .75)))
        L.lines(lambda d: d.polygon(sc(inner), fill=orange))
        L.piece(lambda d: d.ellipse(box(cx - 13, cy - 13, cx + 13, cy + 13), fill=(70, 40, 30, 255)))
        L.lines(lambda d: [d.ellipse(box(cx - 8, cy - 8, cx + 8, cy + 8), fill=gold),
                           d.ellipse(box(cx - 3, cy - 3, cx + 3, cy + 3), fill=(255, 250, 220, 255))])
    return L


DISKS = 7  # option 6 is unlocked in story mode (story/story.conf)


def check_mark(path):
    size = 32 * S
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([2 * S, 2 * S, 30 * S, 30 * S], fill=(20, 20, 30, 255))
    d.ellipse([4 * S, 4 * S, 28 * S, 28 * S], fill=(250, 214, 70, 255))
    d.line([(9 * S, 16 * S), (14 * S, 21 * S), (23 * S, 11 * S)], fill=(20, 20, 30, 255), width=3 * S, joint="curve")
    img.resize((32, 32), Image.Resampling.LANCZOS).save(path, optimize=True)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "..", "textures", "avatar")
    for c in CATEGORIES:
        os.makedirs(os.path.join(out, c), exist_ok=True)
    counts = {}
    for i in range(len(SKINS)):
        make_skin(i).save(os.path.join(out, "skin", f"{i}.png"))
    counts["skin"] = len(SKINS)
    for i, f in enumerate(OUTFITS):
        f().save(os.path.join(out, "outfit", f"{i}.png"))
    counts["outfit"] = len(OUTFITS)
    for i, f in enumerate(HAIRS):
        front, back = f()
        front.save(os.path.join(out, "head", f"{i}.png"))
        if back:
            back.save(os.path.join(out, "head", f"{i}_back.png"))
    counts["head"] = len(HAIRS)
    for i in range(6):
        make_face(i).save(os.path.join(out, "face", f"{i}.png"))
    counts["face"] = 6
    for i in range(len(IRIS)):
        make_eyes(i).save(os.path.join(out, "eyes", f"{i}.png"))
    counts["eyes"] = len(IRIS)
    for i in range(1, GLASSES):
        make_glasses(i).save(os.path.join(out, "glasses", f"{i}.png"))
    counts["glasses"] = GLASSES
    for i in range(1, EXTRAS):
        front, back = make_extra(i)
        front.save(os.path.join(out, "extras", f"{i}.png"))
        if back:
            back.save(os.path.join(out, "extras", f"{i}_back.png"))
    counts["extras"] = EXTRAS
    for i in range(1, DISKS):
        make_disk(i).save(os.path.join(out, "disk", f"{i}.png"))
    counts["disk"] = DISKS
    check_mark(os.path.join(out, "check.png"))
    with open(os.path.join(out, "parts.conf"), "w", encoding="utf-8", newline="\n") as fp:
        fp.write("# Character editor parts, written by tools/avatar/make_avatar_parts.py\n")
        fp.write("# <category> = number of options (0 .. n-1); glasses, extras and disk option 0 is none\n")
        fp.write(f"canvas = {W} {H}\n")
        for c in CATEGORIES:
            fp.write(f"{c} = {counts[c]}\n")


if __name__ == "__main__":
    main()
