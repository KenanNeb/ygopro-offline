"""What an equip card gives a monster: weapons, a shield, armour and the like, one shared piece for
each kind, all in one file. They are our own shapes, not copies of the pictures on the cards.

    python gear.py <output folder>      (see body.py for what it needs)

How a piece lies in the file (src/gear.js puts it on a model): a weapon is held at the origin and
points up (y), its edge to the front (z); a gun and a bow aim to the front; a shield, a mask and
armour look to the front. Armour, the mask and the necklace fit a body of half width, half height and half depth 1.
"""
import sys

import numpy as np

from body import Monster, box, curve, ellipsoid, lathe, outward, ring, tube
from glb import write_pieces

COLOURS = {
    'steel': ('#5a6574', '#d6e0ec'), 'gold': ('#8a5a12', '#ffdc6a'), 'wood': ('#4a2c14', '#b07a40'), 'leather': ('#3a1c12', '#8a4a2a'), 'red': ('#7a1420', '#f0505a'),
    'blue': ('#143a8a', '#6ab0ff'), 'glow': ('#1fa8d8', '#d8fbff'), 'dark': ('#12141c', '#444c5e'), 'white': ('#a8a29a', '#ffffff'), 'violet': ('#3a1a6a', '#a878f0'),
}
SLOTS = list(COLOURS)
pieces = {}


class Piece:
    def __init__(self, name):
        self.parts = []
        pieces[name] = self

    def add(self, shape, slot, smooth=False, sheet=False):
        self.parts.append((*(shape if sheet else outward(*shape)), slot, smooth))
        return self

    def mesh(self):
        P, N, S, I = [], [], [], []
        for v, f, slot, smooth in self.parts:
            v = np.asarray(v, float)
            faces = [(a[0], a[k], a[k + 1]) for a in f for k in range(1, len(a) - 1)]
            if smooth:
                n = np.zeros_like(v)
                for a, b, c in faces:
                    n[[a, b, c]] += np.cross(v[b] - v[a], v[c] - v[a])
                base = len(P)
                P += list(v); S += [slot] * len(v)
                N += list(n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9))
                I += [base + i for t in faces for i in t]
            else:
                for a, b, c in faces:
                    n = np.cross(v[b] - v[a], v[c] - v[a])
                    if np.linalg.norm(n) < 1e-9:
                        continue
                    for i in (a, b, c):
                        I.append(len(P)); P.append(v[i]); N.append(n / np.linalg.norm(n)); S.append(slot)
        P, N, I = np.array(P), np.array(N), np.array(I)
        size = np.ptp(P, 0).max()
        shade = shader._shade(P * 2 / size + [0, 1, 0], N, I.reshape(-1, 3))
        uv = np.stack([[(SLOTS.index(s) + 0.5) / len(SLOTS) for s in S], 1 - (0.25 + 0.75 * shade)], 1)
        return dict(pos=P, nrm=N, uv=uv, idx=I)


shader = Monster('gear', COLOURS)


def plate(outline, thick, turn=None):
    """A flat shape (x, y points going round) with a sharp edge: thick in its middle only."""
    o = np.array(outline, float)
    c = o.mean(0)
    n = len(o)
    v = [(x, y, 0) for x, y in o] + [(c[0], c[1], thick), (c[0], c[1], -thick)]
    f = [(i, (i + 1) % n, n) for i in range(n)] + [((i + 1) % n, i, n + 1) for i in range(n)]
    return np.array(v), f


def blade(length, wide, thick, base=0.0, tip=0.18, turn=False):
    """A two-edged blade along y; its flat side looks to x, so that its edge is to the front."""
    rows = [(base, wide * 0.9), (base + length * 0.1, wide), (base + length * (1 - tip), wide * 0.86), (base + length, 0)]
    v = []
    for y, w in rows:
        t = thick * (w / wide)
        v += [(0, y, w), (t, y, 0), (0, y, -w), (-t, y, 0)]
    f = [(i * 4 + k, i * 4 + (k + 1) % 4, i * 4 + 4 + (k + 1) % 4, i * 4 + 4 + k) for i in range(3) for k in range(4)] + [(3, 2, 1, 0)]
    return np.array(v), f


def grip(p, length, r=0.035, slot='leather', below=0.12, pommel='gold'):
    p.add(tube([(0, -below, 0), (0, length - below, 0)], [r, r], 8, 3), slot, True)
    if pommel:
        p.add(ellipsoid((0, -below - 0.02, 0), (r * 1.6, r * 1.5, r * 1.6), seg=8, rings=6), pommel, True)


def side(shape):
    """Turns a shape made facing z so that it faces x."""
    v, f = shape
    return np.asarray(v)[:, [2, 1, 0]] * [1, 1, -1], f


# ---------- weapons ----------
p = Piece('sword')
grip(p, 0.3)
p.add(tube([(0, 0.2, -0.24), (0, 0.17, -0.1), (0, 0.17, 0.1), (0, 0.2, 0.24)], [0.03, 0.045, 0.045, 0.03], 6, 7), 'gold', True)
p.add(ellipsoid((0, 0.18, 0), (0.055, 0.06, 0.06), seg=8, rings=6), 'red', True)
p.add(blade(1.12, 0.085, 0.032, 0.2), 'steel')
p.add(box((0, 0.6, 0), (0.05, 0.62, 0.022), (0, 0, 0)), 'glow')

p = Piece('dagger')
grip(p, 0.24, 0.032, 'dark')
p.add(tube([(0, 0.13, -0.13), (0, 0.16, 0), (0, 0.13, 0.13)], [0.022, 0.036, 0.022], 6, 5), 'gold', True)
p.add(blade(0.56, 0.07, 0.026, 0.15, 0.45), 'steel')

p = Piece('axe')
p.add(tube([(0, -0.3, 0), (0, 0.4, 0), (0, 1.02, 0)], [0.036, 0.04, 0.034], 8, 7), 'wood', True)
for y in (-0.28, 0.62, 1.0):
    p.add(ring(0.04, 0.018, (0, y, 0), seg=8, sides=5), 'gold', True)
for s in (1, -1):
    out = [(0.03 * s, 0.68), (0.2 * s, 0.6), (0.42 * s, 0.44), (0.5 * s, 0.68), (0.5 * s, 0.94), (0.42 * s, 1.16), (0.2 * s, 1.0), (0.03 * s, 0.94)]
    if s < 0:
        out = [(x * 0.7, 0.81 + (y - 0.81) * 0.75) for x, y in out]
    p.add(side(plate(out, 0.05)), 'steel')
p.add(tube([(0, 1.0, 0), (0, 1.1, 0), (0, 1.26, 0)], [0.045, 0.04, 0], 6, 4), 'steel')

p = Piece('spear')
p.add(tube([(0, -0.7, 0), (0, 0.9, 0)], [0.028, 0.03], 8, 6), 'wood', True)
p.add(tube([(0, -0.72, 0), (0, -0.84, 0)], [0.034, 0], 6, 3), 'steel')
p.add(ring(0.036, 0.02, (0, 0.88, 0), seg=8, sides=5), 'gold', True)
p.add(blade(0.44, 0.1, 0.034, 0.9, 0.72), 'steel')
for s in (1, -1):
    p.add(tube([(0, 0.9, 0.02 * s), (0, 0.94, 0.12 * s), (0, 1.06, 0.15 * s)], [0.024, 0.022, 0], 5, 5), 'steel')
    p.add(tube([(0.005, 0.84, 0.03 * s), (0.02, 0.7, 0.07 * s), (0.0, 0.54, 0.05 * s)], [0.03, 0.036, 0], 5, 5, 0.4), 'red')

p = Piece('scythe')
p.add(tube([(0, -0.6, 0), (0, 0.4, -0.03), (0, 1.12, 0)], [0.03, 0.034, 0.03], 8, 9), 'dark', True)
p.add(tube([(0, 1.08, -0.06), (0, 1.24, 0.16), (0, 1.22, 0.48), (0, 0.98, 0.76)], [0.05, 0.1, 0.085, 0], 6, 12, 0.24), 'steel', True)
p.add(ellipsoid((0, 1.1, -0.02), (0.06, 0.07, 0.08), seg=8, rings=6), 'gold', True)
p.add(tube([(0, 0.32, -0.03), (0, 0.34, 0.12)], [0.022, 0.024], 6, 3), 'leather', True)

p = Piece('mace')
p.add(tube([(0, -0.2, 0), (0, 0.66, 0)], [0.034, 0.034], 8, 5), 'wood', True)
p.add(ring(0.04, 0.02, (0, 0.58, 0), seg=8, sides=5), 'gold', True)
p.add(ellipsoid((0, 0.8, 0), (0.17, 0.17, 0.17), seg=12, rings=8), 'steel', True)
for d in [(1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1), (0, 1, 0)] + [(a, b, c) for a in (0.6, -0.6) for b in (0.52, -0.52) for c in (0.6, -0.6)]:
    d = np.array(d, float) / np.linalg.norm(d)
    c = np.array([0, 0.8, 0])
    p.add(tube([c + d * 0.14, c + d * 0.29], [0.05, 0], 5, 3), 'gold')

p = Piece('staff')
p.add(tube([(0, -0.62, 0), (0, 0.3, 0), (0, 0.94, 0)], [0.03, 0.034, 0.03], 8, 8), 'wood', True)
p.add(ellipsoid((0, 1.14, 0), (0.12, 0.13, 0.12), seg=12, rings=8), 'glow', True)
for i in range(4):
    a = i * np.pi / 2
    d = np.array([np.cos(a), 0, np.sin(a)])
    p.add(tube([(0, 0.9, 0), d * 0.17 + [0, 1.0, 0], d * 0.19 + [0, 1.18, 0], d * 0.06 + [0, 1.34, 0]], [0.034, 0.03, 0.026, 0], 6, 8), 'gold', True)
p.add(ring(0.04, 0.022, (0, 0.86, 0), seg=8, sides=5), 'gold', True)
p.add(ring(0.036, 0.016, (0, -0.52, 0), seg=8, sides=5), 'gold', True)

p = Piece('bow')
for s in (1, -1):
    p.add(tube([(0, 0.0, 0.05), (0, 0.24 * s, 0.1), (0, 0.5 * s, 0.0), (0, 0.72 * s, -0.16), (0, 0.8 * s, -0.12)], [0.042, 0.036, 0.03, 0.022, 0.012], 7, 12), 'wood', True)
    p.add(tube([(0, 0.74 * s, -0.17), (0, 0.0, -0.36)], [0.007, 0.007], 4, 2), 'white')
    p.add(ring(0.038, 0.014, (0, 0.13 * s, 0.085), (10 * s, 0, 0), 8, 5), 'gold', True)
p.add(tube([(0, -0.1, 0.065), (0, 0.1, 0.065)], [0.05, 0.05], 8, 3), 'leather', True)
p.add(tube([(0, 0.02, -0.36), (0, 0.02, 0.36)], [0.012, 0.012], 5, 3), 'wood')
p.add(tube([(0, 0.02, 0.34), (0, 0.02, 0.5)], [0.045, 0], 4, 3), 'steel')
for a in (0, 120, 240):
    d = np.array([np.sin(np.radians(a)), np.cos(np.radians(a)), 0]) * 0.055
    p.add(tube([(0, 0.02, -0.34), d + [0, 0.02, -0.3], d + [0, 0.02, -0.22], (0, 0.02, -0.16)], [0.006, 0.012, 0.012, 0.004], 4, 5), 'red')

p = Piece('gun')
p.add(tube([(0, -0.16, -0.05), (0, 0.06, 0.0)], [0.05, 0.055], 6, 3), 'dark', True)
p.add(box((0, 0.14, 0.08), (0.17, 0.19, 0.5), (0, 0, 0), 0.035), 'dark')
p.add(tube([(0, 0.15, 0.28), (0, 0.15, 0.86)], [0.075, 0.07], 10, 4), 'steel', True)
p.add(ring(0.082, 0.026, (0, 0.15, 0.84), (90, 0, 0), 12, 5), 'gold', True)
p.add(ring(0.08, 0.02, (0, 0.15, 0.5), (90, 0, 0), 12, 5), 'gold', True)
p.add(ellipsoid((0, 0.15, 0.862), (0.052, 0.052, 0.02), seg=10, rings=5), 'glow', True)
p.add(box((0, 0.27, 0.06), (0.06, 0.07, 0.24), (0, 0, 0), 0.015), 'steel')
for s in (1, -1):
    p.add(box((0.09 * s, 0.14, 0.06), (0.02, 0.05, 0.3), (0, 0, 0)), 'glow')

p = Piece('star')      # a thrown blade: shuriken, boomerang
for i in range(4):
    a = i * np.pi / 2
    r = np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]])
    pts = np.array([(0.0, 0.08), (0.13, 0.12), (0.34, 0.02), (0.56, 0.18), (0.4, -0.12), (0.12, -0.12), (0.02, -0.06)]) @ r.T
    v, f = plate(pts, 0.035)
    p.add(side((v + [0, 0.32, 0], f)), 'steel')
v, f = lathe([(0.075, -0.03), (0.13, -0.03), (0.13, 0.03), (0.075, 0.03)], (0, 0, 0), (0, 0, 90), 14, loop=True)
p.add((v + [0, 0.32, 0], f), 'gold')

p = Piece('whip')
grip(p, 0.28, 0.034, 'leather')
coil = [(0.0, 0.16, 0.0), (0, 0.4, 0.08), (0, 0.44, 0.36), (0, 0.2, 0.52), (0.02, -0.02, 0.34), (0.05, 0.1, 0.12), (0.07, 0.34, 0.2), (0.08, 0.3, 0.42), (0.09, 0.06, 0.6), (0.06, -0.1, 0.86), (0.02, 0.06, 1.06)]
p.add(tube(coil, [0.03, 0.026, 0.024, 0.022, 0.02, 0.019, 0.018, 0.016, 0.014, 0.012, 0.01], 6, 46), 'red', True)
p.add(tube([(0.02, 0.05, 1.04), (0.02, 0.1, 1.1), (0.02, 0.2, 1.14)], [0.03, 0.034, 0], 5, 4), 'gold')

p = Piece('claws')     # over a fist: the plate on its back, three blades to the front
p.add(lathe([(0.13, -0.13), (0.15, -0.11), (0.14, 0.11), (0.115, 0.13)], (0, 0, -0.02), (90, 0, 0), 12, loop=True), 'steel', True)
p.add(ring(0.142, 0.022, (0, 0, -0.13), (90, 0, 0), 12, 5), 'gold', True)
p.add(ellipsoid((0, 0.135, 0.02), (0.06, 0.035, 0.07), seg=8, rings=5), 'red', True)
for x in (-0.085, 0.0, 0.085):
    p.add(tube([(x, 0.08, 0.08), (x * 1.15, 0.1, 0.26), (x * 1.3, 0.06, 0.44), (x * 1.35, -0.06, 0.58)], [0.032, 0.036, 0.03, 0], 5, 8, 0.45), 'steel', True)

# ---------- worn ----------
p = Piece('shield')
out = [(0, 0.5), (0.2, 0.47), (0.38, 0.4), (0.4, 0.1), (0.32, -0.2), (0.16, -0.45), (0, -0.6), (-0.16, -0.45), (-0.32, -0.2), (-0.4, 0.1), (-0.38, 0.4), (-0.2, 0.47)]
for k, slot, z, h in ((1.0, 'gold', 0.0, 0.05), (0.86, 'blue', 0.025, 0.06), (0.32, 'gold', 0.06, 0.06)):
    n = len(out)
    v = [(x * k, y * k, z - 0.05) for x, y in out] + [(x * k, y * k, z) for x, y in out] + [(x * k * 0.55, y * k * 0.55, z + h) for x, y in out] + [(0, 0, z + h * 1.25)]
    f = [tuple(range(n))[::-1]] + [(r * n + i, r * n + (i + 1) % n, r * n + n + (i + 1) % n, r * n + n + i) for r in (0, 1) for i in range(n)] + [(2 * n + i, 2 * n + (i + 1) % n, 3 * n) for i in range(n)]
    p.add((np.array(v), f), slot)
p.add(ellipsoid((0, 0, 0.14), (0.075, 0.09, 0.05), seg=10, rings=6), 'red', True)
for s in (1, -1):
    p.add(tube([(0.03 * s, 0.28, 0.085), (0.18 * s, 0.33, 0.08)], [0.018, 0.012], 5, 3), 'gold')
    p.add(tube([(0.16 * s, 0.08, -0.05), (0.16 * s, 0.0, -0.1), (0.16 * s, -0.08, -0.05)], [0.018, 0.018], 5, 5), 'leather')

p = Piece('armour')    # a breastplate, a backplate, shoulder pieces and a belt, round a body of half size 1
def shell(front, slot, grow, y0=-0.95, y1=0.92, wide=78, rows=7, cols=10):
    v, f = [], []
    for r in range(rows + 1):
        q = r / rows
        y = y0 + (y1 - y0) * q
        w = grow * (0.8 + 0.26 * np.sin(np.pi * min(1, 0.18 + 0.72 * q)))          # a waist and a chest
        neck = max(0, q - 0.8) / 0.2
        for c in range(cols + 1):
            a = np.radians(-wide + 2 * wide * c / cols) * (1 - 0.18 * neck)
            dip = 0.22 * neck * max(0, np.cos(a * 1.4)) ** 3
            z = np.cos(a) * w * (1.0 - 0.1 * neck) * (1.06 if front else 0.98)
            v.append((np.sin(a) * w, y - dip, z if front else -z))
    f = [(r * (cols + 1) + c, r * (cols + 1) + c + 1, (r + 1) * (cols + 1) + c + 1, (r + 1) * (cols + 1) + c) for r in range(rows) for c in range(cols)]
    if not front:
        f = [a[::-1] for a in f]
    p.add((np.array(v), f), slot, True, sheet=True)
shell(True, 'steel', 1.1)
shell(False, 'steel', 1.08)
def on_front(points, grow=1.16):
    """Points (x, y) laid on the front of the breastplate."""
    out = []
    for x, y in points:
        q = (y + 0.95) / 1.87
        w = 1.1 * (0.8 + 0.26 * np.sin(np.pi * min(1, 0.18 + 0.72 * q))) * grow / 1.1
        out.append((x, y, np.sqrt(max(0.05, 1 - (x / w) ** 2)) * w * 1.03))
    return out
for s in (1, -1):    # gold edges, a ridge and two rows of plates
    p.add(tube(on_front([(0.0, 0.5), (0.2 * s, 0.6), (0.42 * s, 0.74), (0.62 * s, 0.8)]), [0.05, 0.05], 5, 9), 'gold', True)
    p.add(tube(on_front([(0.0, -0.12), (0.34 * s, -0.02), (0.66 * s, 0.18), (0.9 * s, 0.44)]), [0.045, 0.03], 5, 9), 'gold', True)
    for y in (-0.38, -0.64):
        p.add(tube(on_front([(0.02 * s, y - 0.06), (0.4 * s, y), (0.78 * s, y + 0.12)], 1.12), [0.07, 0.06, 0.03], 5, 8, 0.6), 'blue', True)
p.add(tube(on_front([(0, 0.5), (0, 0.2), (0, -0.3), (0, -0.8)]), [0.06, 0.05, 0.05, 0.05], 5, 9), 'gold', True)
p.add(lathe([(1.0, -0.09), (1.08, -0.04), (1.08, 0.06), (1.0, 0.1)], (0, -0.9, 0), (0, 0, 0), 26, loop=True), 'gold', True)
p.add(ellipsoid((0, -0.88, 1.08), (0.2, 0.17, 0.1), seg=10, rings=6), 'gold', True)
p.add(ellipsoid((0, 0.2, 1.22), (0.17, 0.2, 0.09), seg=10, rings=6), 'red', True)
for s in (1, -1):
    for i, (y, r) in enumerate(((0.86, 0.46), (0.62, 0.42))):
        p.add(ellipsoid(((1.12 + 0.1 * i) * s, y, 0), (r, 0.24, 0.62), (0, 0, -24 * s), 14, 7), 'steel' if i == 0 else 'blue', True)
    p.add(tube([(1.2 * s, 1.0, 0), (1.42 * s, 1.24, 0), (1.5 * s, 1.52, -0.02)], [0.13, 0.1, 0], 6, 5), 'gold')

p = Piece('mask')      # over a face of half width 1, looking to the front
v, f = ellipsoid((0, 0, 0), (1.02, 1.12, 0.62), seg=16, rings=10)
v[:, 2] = np.where(v[:, 2] < 0, v[:, 2] * 0.1, v[:, 2])
p.add((v, f), 'white', True)
for s in (1, -1):
    p.add(tube([(0.2 * s, 0.14, 0.61), (0.44 * s, 0.3, 0.55), (0.76 * s, 0.38, 0.38)], [0.05, 0.16, 0.02], 6, 6, 0.6), 'dark')
    p.add(tube([(0.3 * s, 0.7, 0.5), (0.5 * s, 1.1, 0.42), (0.62 * s, 1.6, 0.2)], [0.18, 0.13, 0], 6, 6), 'red', True)
    p.add(tube([(0.5 * s, -0.05, 0.54), (0.46 * s, -0.3, 0.52), (0.5 * s, -0.56, 0.42)], [0.06, 0.05, 0], 4, 4), 'red')
p.add(tube([(-0.4, -0.5, 0.5), (0, -0.62, 0.58), (0.4, -0.5, 0.5)], [0.03, 0.09, 0.03], 6, 7), 'dark')
p.add(tube([(0, 0.9, 0.42), (0, 0.4, 0.62)], [0.09, 0.04], 5, 4), 'gold')

p = Piece('horn')      # on top of a head of half width 1
p.add(tube([(0, -0.1, 0), (0.0, 0.5, 0.08), (0, 1.05, 0.26), (0, 1.6, 0.6)], [0.3, 0.24, 0.15, 0], 9, 12), 'white', True)
for q in (0.12, 0.42, 0.7):
    p.add(ring(0.29 - 0.12 * q, 0.035, (0, q, 0.02 + 0.09 * q), (8 + 12 * q, 0, 0), 10, 5), 'gold', True)
p.add(ring(0.38, 0.09, (0, -0.08, 0), seg=12, sides=6), 'gold', True)

p = Piece('necklace')  # round a neck of half width 1
p.add(tube([(np.sin(a) * 1.05, -0.35 * np.cos(a) - 0.1, np.cos(a) * 1.05) for a in np.linspace(-np.pi, np.pi, 17)], [0.07, 0.07], 6, 34), 'gold', True)
p.add(ellipsoid((0, -0.86, 1.12), (0.34, 0.4, 0.12), seg=12, rings=7), 'gold', True)
p.add(ellipsoid((0, -0.86, 1.2), (0.22, 0.27, 0.1), seg=10, rings=6), 'glow', True)
for s in (1, -1):
    p.add(ellipsoid((0.5 * s, -0.48, 0.98), (0.13, 0.14, 0.1), seg=8, rings=5), 'red', True)

p = Piece('wings')     # on a back of half width 1, spread
for s in (1, -1):
    p.add(tube([(0.2 * s, 0.2, -0.1), (0.8 * s, 0.8, -0.4), (1.5 * s, 1.1, -0.6)], [0.12, 0.1, 0.06], 7, 8), 'steel', True)
    root = np.array([1.45 * s, 1.08, -0.58])
    for i in range(6):
        a = np.radians(38 - 21 * i)
        l = 1.7 - 0.12 * i
        q = root + [np.cos(a) * l * s, np.sin(a) * l, -0.25]
        o = root - [0.16 * i * s, 0.12 * i, -0.03 * i]
        p.add(tube([o, o + (q - o) * 0.4, o + (q - o) * 0.75, q], [0.07, 0.15, 0.15, 0], 4, 6, 0.2), 'white' if i % 2 else 'glow')

# ---------- floating beside ----------
p = Piece('book')
for s in (1, -1):
    p.add(box((0.17 * s, 0.0, 0.0), (0.33, 0.46, 0.03), (0, -22 * s, 0), 0.008), 'violet')
    p.add(box((0.165 * s, 0.0, 0.035), (0.29, 0.41, 0.05), (0, -22 * s, 0), 0.01), 'white')
    for y in (0.18, -0.18):
        p.add(box((0.31 * s, y, 0.07), (0.07, 0.09, 0.06), (0, -22 * s, 0), 0.01), 'gold')
    for i in range(4):
        p.add(box((0.165 * s, 0.13 - 0.085 * i, 0.063), (0.18, 0.018, 0.01), (0, -22 * s, 0)), 'dark')
p.add(tube([(0, -0.24, -0.01), (0, 0.24, -0.01)], [0.035, 0.035], 6, 3), 'gold')

p = Piece('orb')
p.add(ellipsoid((0, 0, 0), (0.17, 0.17, 0.17), seg=16, rings=11), 'glow', True)
p.add(ring(0.25, 0.018, (0, 0, 0), (20, 0, 24), 24, 5), 'gold', True)
p.add(ring(0.25, 0.018, (0, 0, 0), (-70, 0, 24), 24, 5), 'gold', True)
for a in (30, 150, 270):
    a = np.radians(a)
    p.add(ellipsoid((0.33 * np.cos(a), 0.06 * np.sin(a * 2), 0.33 * np.sin(a)), (0.04, 0.04, 0.04), seg=7, rings=5), 'red', True)

if __name__ == '__main__':
    out = {k: v.mesh() for k, v in pieces.items()}
    write_pieces(f'{sys.argv[1]}/gear.glb', out, shader.palette_png(), {'source': 'made for this game with xr/tools/monsters, CC0 1.0'})
    print('gear', {k: len(v['idx']) // 3 for k, v in out.items()}, 'triangles')
