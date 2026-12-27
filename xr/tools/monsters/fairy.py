"""Our own fairy: a small winged guardian in a bell-shaped robe, floating over its card with a sun
halo behind its head and a star between its hands. It lifts the star and lets it fly.

    python fairy.py <output folder>      (see body.py for what it needs)
"""
import math
import sys

import numpy as np

from body import Monster, both, ellipsoid, keys, lathe, ring, tube, wave

m = Monster('fairy', {
    'robe': ('#8a8fb8', '#ffffff'), 'trim': ('#8a5f16', '#ffdb70'), 'wing': ('#a9b8dc', '#ffffff'), 'tip': ('#3f7fd0', '#a8e4ff'), 'skin': ('#c98f78', '#ffe3cf'),
    'hair': ('#a86a2a', '#ffd48a'), 'dark': ('#2a2340', '#54487a'), 'glow': ('#ffd23f', '#fffbe0'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.95, 0), (0, 0.8, 0))
m.bone('skirt', 'hips', (0, 0.62, 0), (0, 0.15, 0))
m.bone('chest', 'hips', (0, 1.08, 0), (0, 1.35, 0))
m.bone('head', 'chest', (0, 1.52, 0.02), (0, 1.8, 0.05))
m.bone('halo', 'head', (0, 1.92, -0.24))
m.bone('star', 'chest', (0, 1.12, 0.52))
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'arm.{k}', 'chest', (0.24 * s, 1.36, 0.02), (0.4 * s, 1.14, 0.1))
    m.bone(f'hand.{k}', f'arm.{k}', (0.41 * s, 1.12, 0.1), (0.22 * s, 1.06, 0.42))
    m.bone(f'wing.{k}', 'chest', (0.1 * s, 1.32, -0.17), (0.6 * s, 1.75, -0.3))
    m.bone(f'fan.{k}', f'wing.{k}', (0.6 * s, 1.76, -0.3), (1.1 * s, 1.5, -0.34))
    m.bone(f'lock.{k}', 'head', (0.3 * s, 1.72, 0.0), (0.36 * s, 1.2, -0.02))

# neck, face, arms and hands in one skin
m.skin(ellipsoid((0, 1.8, 0.05), (0.31, 0.32, 0.3)), 'skin', 'head')
m.skin(tube([(0, 1.36, 0), (0, 1.62, 0.03)], [0.1, 0.1], n=5), 'skin', 'chest', 'head')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(tube([(0.4 * s, 1.13, 0.12), (0.31 * s, 1.08, 0.3), (0.2 * s, 1.06, 0.45)], [0.055, 0.05, 0.06], n=8), 'skin', f'hand.{k}')
    m.skin(ellipsoid((0.19 * s, 1.07, 0.47), (0.065, 0.075, 0.07)), 'skin', f'hand.{k}')

# the robe: hem to neck, following hips, skirt and chest
def cloth(p):
    if p[1] < 0.95:
        t = np.clip((0.95 - p[1]) / 0.6, 0, 1)
        return {'skirt': t, 'hips': 1 - t}
    t = np.clip((p[1] - 0.95) / 0.2, 0, 1)
    return {'chest': t, 'hips': 1 - t}
m.add(lathe([(0, 0.2), (0.44, 0.12), (0.5, 0.06), (0.47, 0.14), (0.4, 0.34), (0.31, 0.58), (0.235, 0.82), (0.205, 0.98), (0.235, 1.16), (0.27, 1.32), (0.2, 1.46), (0.1, 1.53), (0, 1.53)], seg=32, wave=(8, 0.1)), 'robe', cloth, True)
m.add(ring(0.218, 0.032, (0, 0.98, 0), seg=16, sides=5), 'trim', 'hips', True)
m.add(ellipsoid((0, 0.98, 0.235), (0.06, 0.06, 0.035), seg=12, rings=7), 'tip', 'hips', True)
m.add(lathe([(0, 1.53), (0.13, 1.53), (0.3, 1.42), (0.35, 1.33), (0.29, 1.36), (0, 1.4)], seg=24, wave=(6, 0.0)), 'tip', 'chest', True)   # a short cape
m.add(ring(0.33, 0.022, (0, 1.345, 0), seg=24, sides=5), 'trim', 'chest', True)
for i in range(8):     # drops along the hem and long front bands
    a = 2 * math.pi * i / 8
    m.add(ellipsoid((0.52 * math.cos(a), 0.12, 0.52 * math.sin(a)), (0.035, 0.05, 0.035), seg=6, rings=4), 'trim', 'skirt', True)
for s in (1, -1):
    v = [(0.05 * s, 0.93, 0.225), (0.08 * s, 0.7, 0.3), (0.11 * s, 0.45, 0.385), (0.13 * s, 0.24, 0.47)]
    m.add(tube(v, [0.035, 0.045, 0.05, 0.055], 5, 6, 1.0), 'tip', cloth, True)

for s, k in ((1, 'l'), (-1, 'r')):
    # wide sleeves
    m.add(tube([(0.2 * s, 1.38, 0.0), (0.34 * s, 1.24, 0.05), (0.41 * s, 1.12, 0.12)], [0.1, 0.105, 0.11], 10, 5), 'robe', f'arm.{k}', True)
    m.add(tube([(0.415 * s, 1.13, 0.08), (0.37 * s, 1.08, 0.2), (0.31 * s, 1.03, 0.32)], [0.1, 0.12, 0.165], 12, 5), 'robe', f'hand.{k}', True)
    m.add(ring(0.155, 0.022, (0.308 * s, 1.028, 0.322), (113, -23 * s, 0), 16, 5), 'trim', f'hand.{k}', True)
    # the face: big calm eyes, small cheeks
    m.add(ellipsoid((0.125 * s, 1.79, 0.31), (0.052, 0.082, 0.03), (0, 20 * s, 0), 10, 7), 'dark', 'head', True)
    m.add(ellipsoid((0.135 * s, 1.82, 0.338), (0.018, 0.024, 0.012), (0, 20 * s, 0), 8, 5), 'glow', 'head', True)
    m.add(tube([(0.07 * s, 1.92, 0.325), (0.13 * s, 1.94, 0.315), (0.19 * s, 1.915, 0.28)], [0.008, 0.016, 0.006], 5, 5), 'hair', 'head', True)
    # hair: two long locks
    m.add(tube([(0.24 * s, 1.92, 0.08), (0.35 * s, 1.66, 0.08), (0.36 * s, 1.4, 0.1), (0.43 * s, 1.16, 0.05), (0.38 * s, 0.96, 0.08)], [0.1, 0.1, 0.085, 0.06, 0], 7, 10), 'hair', f'lock.{k}', True)
    m.add(ring(0.075, 0.022, (0.372 * s, 1.36, 0.1), (0, 0, 8 * s), 12, 5), 'trim', f'lock.{k}', True)
m.add(ellipsoid((0, 1.665, 0.33), (0.04, 0.012, 0.012), seg=8, rings=5), 'dark', 'head', True)
# hair cap with a fringe
m.add(ellipsoid((0, 1.88, -0.02), (0.345, 0.31, 0.33), (-14, 0, 0), 16, 9), 'hair', 'head', True)
for x0, x1, y1 in ((-0.02, -0.2, 1.93), (0.0, 0.03, 1.97), (0.02, 0.22, 1.92)):
    m.add(tube([(x0, 2.16, 0.1), ((x0 + x1) / 2 * 1.2, 2.1, 0.28), (x1, y1, 0.335 - abs(x1) * 0.3)], [0.09, 0.085, 0], 7, 8), 'hair', 'head', True)
m.add(tube([(0, 1.95, -0.26), (0, 1.6, -0.34), (0, 1.25, -0.3), (0, 1.0, -0.38)], [0.2, 0.21, 0.15, 0], 8, 8), 'hair', 'head', True)

# the halo: a ring with sun rays
m.add(ring(0.36, 0.022, (0, 1.95, -0.26), (90, 0, 0), 24, 5), 'glow', 'halo', True)
for i in range(12):
    a = 2 * math.pi * i / 12
    d = np.array([math.cos(a), math.sin(a), 0])
    r = 0.62 if i % 3 == 0 else 0.5
    c = np.array([0, 1.95, -0.26])
    m.add(tube([c + d * 0.4, c + d * (0.4 + (r - 0.4) * 0.4), c + d * r], [0.012, 0.032, 0], 5, 5, 0.6), 'trim', 'halo')

# the star between the hands
points = []
for i in range(8):
    a = math.pi * i / 4 + math.pi / 2
    r = 0.16 if i % 2 == 0 else 0.06
    points.append((r * math.cos(a), r * math.sin(a), 0))
v = np.array(points + [(0, 0, 0.055), (0, 0, -0.055)]) + [0, 1.14, 0.55]
m.add((v, [(i, (i + 1) % 8, 8) for i in range(8)] + [((i + 1) % 8, i, 9) for i in range(8)]), 'glow', 'star')
m.add(ring(0.19, 0.01, (0, 1.14, 0.55), (90, 0, 0), 16, 4), 'trim', 'star', True)

# wings: three layers of feathers on an arm
def wing(s, k):
    shoulder, wrist, end = np.array([0.1 * s, 1.32, -0.17]), np.array([0.6 * s, 1.78, -0.3]), np.array([0.92 * s, 1.72, -0.33])
    m.add(tube([shoulder, (shoulder + wrist) / 2 + [0, 0.06, 0], wrist], [0.06, 0.07, 0.065], 8, 7), 'wing', f'wing.{k}', True)
    m.add(tube([wrist, (wrist + end) / 2 + [0, 0.03, 0], end], [0.065, 0.055, 0.03], 8, 6), 'wing', f'fan.{k}', True)
    def feather(base, tip, width, slot, bone, back):
        base, tip = np.array(base, float), np.array(tip, float)
        mid = base * 0.45 + tip * 0.55 + [0.03 * s, 0.02, 0]
        off = np.array([0, 0, -back])
        m.add(tube([base + off, mid + off, base * 0.12 + tip * 0.88 + off, tip + off], [width * 0.45, width, width * 0.75, 0], 4, 4, 0.22), slot, bone, True)
    arm = lambda t: shoulder + (wrist - shoulder) * t + [0, 0.05 * math.sin(math.pi * t), 0]
    hand = lambda t: wrist + (end - wrist) * t
    # long feathers with coloured ends, on the hand
    for i in range(6):
        t = i / 5
        a = math.radians(-78 + 72 * t)
        base = hand(t)
        length = 0.62 + 0.14 * math.sin(math.pi * t)
        feather(base, base + length * np.array([math.cos(a) * s, math.sin(a), 0]), 0.075, 'tip', f'fan.{k}', 0.02 + 0.006 * i)
        feather(base, base + length * 0.72 * np.array([math.cos(a) * s, math.sin(a), 0]), 0.082, 'wing', f'fan.{k}', -0.012 + 0.004 * i)
    # shorter ones on the arm
    for i in range(5):
        t = 0.12 + 0.2 * i
        a = math.radians(-96 + 14 * t)
        base = arm(t)
        length = 0.42 + 0.22 * t
        feather(base, base + length * np.array([math.cos(a) * s, math.sin(a), 0]), 0.078, 'wing', f'wing.{k}', 0.01)
        feather(base, base + length * 0.55 * np.array([math.cos(a) * s, math.sin(a), 0]), 0.075, 'robe', f'wing.{k}', -0.02)
wing(1, 'l')
wing(-1, 'r')


# ---------- moves ----------
FLOAT = 0.12
def air(t, up=0.0):
    return {'root@': (0, FLOAT + up + 0.035 * wave(t), 0), 'skirt': (5 * wave(t, -0.2), 0, 4 * wave(t, 0.1)), **both('lock', 4 * wave(t, -0.2), 0, 3 * wave(t, -0.1))}


def idle(t):
    flap = wave(t * 2)
    late = wave(t * 2, -0.16)
    return {**air(t), 'chest': (2 * wave(t, -0.1), 0, 0), 'head': (3 * wave(t, -0.2), 4 * wave(t, 0.25), 0), 'halo': (0, 0, 15 * wave(t)),
            'star@': (0, 0.03 * wave(t, 0.3), 0), 'star': (0, 0, 22.5 * wave(t)), **both('arm', 3 * wave(t), 0, 0),
            **both('wing', 0, 12 + 12 * flap, 8 * flap), **both('fan', 0, 12 * late, 9 * late)}


def attack(t):
    # Rises with the star over its head (to 0.38), then both hands send it forward (0.45).
    k = lambda *p: float(keys(t, *p))
    up = k((0, 0), (0.36, 1), (0.47, 0), (1, 0))
    out = k((0, 0), (0.38, 0), (0.48, 1), (0.72, 1), (1, 0))
    back = k((0, 0), (0.8, 0), (1, 1))
    gone = 0.45 < t < 0.8
    p = air(t, 0.16 * up)
    p.update({'chest': (-14 * up + 18 * out, 0, 0), 'head': (-10 * up - 6 * out, 0, 0), 'halo': (0, 0, 90 * k((0, 0), (0.45, 1), (1, 1))), 'skirt': (12 * up - 20 * out, 0, 0),
              'star@': ((0, -0.05, -0.45) if gone else (0, 0.62 * up, -0.22 * up + 0.25 * out * (t <= 0.45))), 'star': (0, 0, 180 * up),
              **both('arm', -78 * up - 34 * out, 0, 10 * up), **both('hand', -26 * up - 8 * out, 14 * up + 20 * out, 0),
              **both('wing', 0, 12 - 26 * up + 34 * out, 26 * up - 22 * out), **both('fan', 0, 10 * out, 16 * up - 16 * out)})
    if t >= 0.8:
        p['star@'] = (0, -0.05 * (1 - back), -0.45 * (1 - back))
    return p


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'root@': (0, FLOAT + 0.05 * k, -0.12 * k), 'chest': (-18 * k, 10 * k, 0), 'head': (-14 * k, 12 * k, 8 * k), 'halo': (16 * k, 0, 20 * k), 'skirt': (22 * k, 0, 0), 'star@': (0, 0.05 * k, 0),
            **both('arm', -26 * k, 0, 16 * k), **both('wing', 0, 12 - 24 * k, 22 * k), **both('fan', 0, 0, 14 * k)}


def death(t):
    # The halo goes out of true, the wings close and it sinks down on its side.
    d = float(keys(t, (0, 0), (0.45, 1), (1, 1)))
    f = float(keys(t, (0, 0), (0.25, 0), (0.85, 1), (1, 1)))
    return {'root@': (0.2 * f, FLOAT * (1 - f) + 0.36 * f, 0), 'root': (0, 0, 80 * f), 'chest': (12 * d, 0, 0), 'head': (16 * d, 0, 14 * f), 'halo': (34 * d, 0, 30 * d), 'skirt': (-10 * d, 0, 0),
            'star@': (0, -0.3 * d, 0.0), **both('arm', 14 * d, 0, 0), 'wing.l': (0, 12 + 44 * f, -46 * f), 'wing.r': (0, -12 - 60 * f, 50 * f), **both('fan', 0, 20 * f, -30 * f), **both('lock', 0, 0, 0)}


def defend(t):
    # Wraps the wings round itself like a shield.
    b = wave(t)
    p = air(t, -0.04)
    p.update({'chest': (8, 0, 0), 'head': (12 - b, 0, 0), 'halo': (0, 0, 15 * b), 'star@': (0, 0.02 * b, 0), **both('arm', -8, 0, 0),
              **both('wing', 0, -66 + 2 * b, -20), **both('fan', 0, -62 + 2 * b, -6)})
    return p


m.clip('idle', 2.8, idle, loop=True)
m.clip('attack', 1.4, attack)
m.clip('hit', 0.6, hit)
m.clip('death', 1.2, death)
m.clip('defend', 2.8, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/fairy.glb', voxel=0.035, triangles=650, smooth=3)
