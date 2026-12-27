"""Our own illusion monster: an empty cloak with a porcelain mask for a face, white gloves that float
beside it and two more masks, one laughing and one weeping. It points and its target sees ghosts.

    python phantom.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, box, cone, curve, ellipsoid, keys, lathe, ring, rot, tube, wave

m = Monster('phantom', {
    'cloak': ('#1c1236', '#6a4aa8'), 'lining': ('#7a1440', '#f0507a'), 'mask': ('#a89e98', '#ffffff'), 'gold': ('#7a5216', '#ffd566'), 'dark': ('#08050e', '#241c38'),
    'glow': ('#a83af0', '#f4c8ff'), 'glove': ('#a8a4b8', '#ffffff'), 'red': ('#8a1424', '#ff5a5a'), 'blue': ('#1a4a9a', '#7ac0ff'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.8, 0), (0, 0.4, 0))
m.bone('hem', 'hips', (0, 0.46, 0), (0, 0.1, 0))
m.bone('chest', 'hips', (0, 1.0, 0), (0, 1.36, 0))
m.bone('head', 'chest', (0, 1.5, 0.04), (0, 1.85, 0.1))
m.bone('hat', 'head', (0, 2.0, 0.0), (0, 2.3, 0))
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'arm.{k}', 'chest', (0.34 * s, 1.36, 0), (0.62 * s, 1.1, 0.08))
    m.bone(f'hand.{k}', f'arm.{k}', (0.76 * s, 1.0, 0.2), (0.8 * s, 1.0, 0.44))
    m.bone(f'mask.{k}', 'chest', (0.78 * s, 1.78, -0.1))
m.bone('finger', 'hand.r', (-0.79, 1.02, 0.52))

# the cloak: a wide bell with folds, dark inside
def cloth(rows, slot, thick=0.03, folds=9, open_front=0.0):
    """rows: (radius x, radius z, height, depth of the folds, z of the centre)."""
    n = folds * 4
    v, f = [], []
    a0 = np.radians(open_front)
    for rx, rz, y, deep, cz in rows:
        for i in range(n + 1):
            a = a0 + (2 * np.pi - 2 * a0) * i / n
            w = 1 + deep * np.cos(folds * a)
            v.append((np.sin(a) * rx * w, y + 0.035 * deep / 0.12 * np.cos(folds * a + 1), np.cos(a) * rz * w + cz))
    k = len(v)
    c = np.array([[0, 0, r[4]] for r in rows for _ in range(n + 1)])
    p = np.array(v)
    inner = p - (p - c) * [1, 0, 1] * thick / np.maximum(np.linalg.norm((p - c) * [1, 0, 1], axis=1, keepdims=True), 1e-6)
    out_f, in_f = [], []
    for r in range(len(rows) - 1):
        for i in range(n):
            a, b = r * (n + 1) + i, r * (n + 1) + i + 1
            out_f.append((a, a + n + 1, b + n + 1, b))
            in_f.append((b, b + n + 1, a + n + 1, a))
    return p, inner, out_f, in_f
rows = [(0.3, 0.24, 1.4, 0.0, 0), (0.36, 0.28, 1.24, 0.02, 0), (0.33, 0.27, 1.02, 0.05, 0), (0.36, 0.31, 0.8, 0.08, 0), (0.46, 0.42, 0.52, 0.1, -0.02), (0.58, 0.55, 0.26, 0.12, -0.05), (0.66, 0.64, 0.07, 0.13, -0.08)]
def hang(p):
    y = p[1]
    if y > 0.95: return {'chest': 1.0}
    if y > 0.7: t = (y - 0.7) / 0.25; return {'chest': t, 'hips': 1 - t}
    if y > 0.3: t = (y - 0.3) / 0.4; return {'hips': t, 'hem': 1 - t}
    return {'hem': 1.0}
outer, inner, fo, fi = cloth(rows, 'cloak', 0.03, 8, 14)
m.add((outer, fo), 'cloak', hang, True, sheet=True)
m.add((inner, fi), 'lining', hang, True, sheet=True)
n = 8 * 4 + 1
for side, flip in ((0, 1), (n - 1, -1)):   # the gold border of the opening and of the hem
    m.add(tube([outer[r * n + side] for r in range(len(rows))], [0.022, 0.022], 5, 14), 'gold', hang, True)
m.add(tube([outer[(len(rows) - 1) * n + i] for i in range(n)], [0.02, 0.02], 4, 66), 'gold', hang, True)
# nothing but dark smoke inside
m.skin(tube([(0, 0.4, -0.03), (0, 0.8, 0), (0, 1.2, 0), (0, 1.5, 0.02)], [0.3, 0.24, 0.27, 0.12], 12, 10), 'dark', 'hem', 'hips', 'chest', 'head')
m.skin(ellipsoid((0, 1.76, 0.0), (0.23, 0.27, 0.22)), 'dark', 'head')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(tube([(0.2 * s, 1.34, 0), (0.42 * s, 1.26, 0.02), (0.64 * s, 1.08, 0.1)], [0.15, 0.13, 0.14], n=8), 'cloak', f'arm.{k}', 'chest')
    # a wide sleeve with a gold edge
    d = np.array([0.22 * s, -0.16, 0.12]); d /= np.linalg.norm(d)
    a = np.array([0.5 * s, 1.19, 0.05])
    m.add(tube([a, a + d * 0.12, a + d * 0.26], [0.13, 0.17, 0.235], 12, 5), 'cloak', f'arm.{k}', True)
    m.add(tube([a + d * 0.262, a + d * 0.275], [0.2, 0.18], 12, 2), 'dark', f'arm.{k}')
    yaw, pitch = np.degrees(np.arctan2(d[0], d[2])), np.degrees(np.arccos(d[1]))
    m.add(ring(0.225, 0.022, a + d * 0.26, (pitch, yaw, 0), 16, 4), 'gold', f'arm.{k}', True)
    # the glove: palm, four fingers, thumb, cuff
    h = np.array([0.785 * s, 1.0, 0.3])
    m.add(ellipsoid(h, (0.085, 0.05, 0.1), (-8, 0, 0), 11, 7), 'glove', f'hand.{k}', True)
    m.add(tube([h + [-0.005 * s, 0, -0.09], h + [-0.01 * s, 0, -0.16]], [0.06, 0.085], 9, 3), 'glove', f'hand.{k}', True)
    for i in range(4):
        x = (i - 1.5) * 0.045
        l = 0.19 - 0.02 * abs(i - 1.3)
        curl = 0.03 + 0.025 * i if s > 0 else (0.0 if i == 2 else 0.06)
        m.add(tube([h + [x, 0.0, 0.07], h + [x * 1.25, 0.02, 0.07 + l * 0.5], h + [x * 1.35, 0.02 - curl, 0.07 + l]], [0.026, 0.025, 0.018], 6, 5), 'glove', f'hand.{k}', True)
    m.add(tube([h + [-0.07 * s, 0.01, 0.0], h + [-0.13 * s, 0.03, 0.07], h + [-0.13 * s, 0.03, 0.13]], [0.028, 0.026, 0.018], 6, 4), 'glove', f'hand.{k}', True)
# a high collar, a brooch, a ruff
m.add(tube([(0.2, 1.4, 0.12), (0.34, 1.6, -0.04), (0.2, 1.78, -0.26), (0, 1.82, -0.32), (-0.2, 1.78, -0.26), (-0.34, 1.6, -0.04), (-0.2, 1.4, 0.12)], [0.03, 0.14, 0.19, 0.2, 0.19, 0.14, 0.03], 6, 19, 0.22), 'lining', 'chest', True)
m.add(ellipsoid((0, 1.35, 0.25), (0.07, 0.08, 0.035), seg=10, rings=6), 'gold', 'chest', True)
m.add(ellipsoid((0, 1.35, 0.275), (0.045, 0.053, 0.025), seg=8, rings=5), 'glow', 'chest', True)

def face(at, size, bone, mood, turn=(0, 0, 0), slot='mask', mark='red'):
    """A porcelain mask: mood 0 plain, 1 laughing, -1 weeping."""
    at, R = np.array(at, float), rot(*turn)
    def put(shape, slot, smooth=True):
        v, f = shape
        m.add((np.array(v) * size @ R.T + at, f), slot, bone, smooth)
    v, f = ellipsoid((0, 0, 0), (0.8, 1.05, 0.5), seg=14, rings=10)
    v[:, 2] = np.where(v[:, 2] < 0, v[:, 2] * 0.12, v[:, 2])
    v[:, 0] *= np.where(v[:, 1] < 0, 1 - 0.42 * v[:, 1] ** 2, 1)      # a pointed chin
    put((v, f), slot)
    put(tube([(0, 0.25, 0.46), (0, 0.0, 0.6), (0, -0.14, 0.54)], [0.05, 0.1, 0.07], 6, 5), slot)
    for s in (1, -1):
        up = 0.16 * mood
        put(tube([(0.12 * s, 0.24, 0.49), (0.33 * s, 0.3 + up, 0.44), (0.54 * s, 0.24 - up * 0.4 + 0.1 * (mood == 0), 0.33)], [0.03, 0.125, 0.02], 7, 7, 0.6), 'dark')
        put(ellipsoid((0.32 * s, 0.3 + up * 0.6, 0.48), (0.045, 0.045, 0.04), seg=7, rings=5), 'glow')
        put(tube([(0.1 * s, 0.46, 0.46), (0.34 * s, 0.56 + 0.12 * mood, 0.39), (0.56 * s, 0.48 + 0.02 * mood, 0.27)], [0.018, 0.034, 0.01], 5, 6), 'gold')
    c = 0.17 * mood if mood else 0.05
    put(tube([(-0.3, -0.42 + c, 0.36), (0, -0.46 - c * 0.5, 0.45), (0.3, -0.42 + c, 0.36)], [0.012, 0.075 if mood else 0.035, 0.012], 7, 9), 'dark')
    if mood < 0:
        put(tube([(0.3, 0.1, 0.45), (0.31, -0.05, 0.42), (0.3, -0.2, 0.39)], [0.01, 0.055, 0.035], 7, 5), mark)
    else:
        put(tube([(0.34, 0.12, 0.45), (0.36, -0.06, 0.42), (0.33, -0.3, 0.36)], [0.045, 0.03, 0.003], 4, 4, 0.5), mark)
        put(tube([(-0.34, 0.12, 0.45), (-0.36, -0.06, 0.42), (-0.33, -0.3, 0.36)], [0.045, 0.03, 0.003], 4, 4, 0.5), mark)
face((0, 1.75, 0.13), 0.3, 'head', 0, (-4, 0, 0), mark='glow')
face((0.78, 1.78, -0.08), 0.2, 'mask.l', 1, (0, 16, -10), mark='red')
face((-0.78, 1.78, -0.08), 0.2, 'mask.r', -1, (0, -16, 10), mark='blue')
for s, k, mark in ((1, 'l', 'red'), (-1, 'r', 'blue')):   # ribbons on the loose masks
    for x in (0.13, -0.13):
        p = np.array([(0.78 + x) * s, 1.82, -0.1])
        m.add(tube([p, p + [0.06 * np.sign(x) * s, -0.16, -0.06], p + [0.02 * np.sign(x) * s, -0.34, -0.02], p + [0.07 * np.sign(x) * s, -0.5, -0.06]], [0.028, 0.03, 0.026, 0.0], 4, 8, 0.25), mark, f'mask.{k}', True)
# a tall bent hat with a gold band
m.add(lathe([(0, 1.94), (0.42, 1.95), (0.44, 1.98), (0.4, 2.005), (0.25, 2.02), (0, 2.02)], (0, 0.0, -0.02), seg=20), 'cloak', 'hat', True)
m.add(tube([(0, 1.98, -0.02), (0.0, 2.2, -0.03), (0.04, 2.42, -0.07), (0.16, 2.55, -0.13), (0.29, 2.5, -0.15)], [0.25, 0.2, 0.13, 0.08, 0.02], 12, 12), 'cloak', 'hat', True)
m.add(ring(0.245, 0.032, (0, 2.05, -0.02), seg=18, sides=5), 'gold', 'hat', True)
m.add(ellipsoid((0.3, 2.47, -0.15), (0.05, 0.05, 0.05), seg=8, rings=6), 'gold', 'hat', True)


# ---------- moves ----------
def masks(t, wide=0.0, turn=0.0):
    return {'mask.l': (6 * wave(t, 0.1), -turn, 9 * wave(t, 0.3)), 'mask.r': (6 * wave(t, 0.5), turn, 9 * wave(t, 0.7)), 'mask.l@': (wide, 0.06 * wave(t, 0.15), wide * 0.6), 'mask.r@': (-wide, 0.06 * wave(t, 0.65), wide * 0.6)}


def idle(t):
    b, late = wave(t), wave(t, -0.18)
    return {'hips@': (0, 0.03 + 0.03 * b, 0), 'hips': (3 * late, 0, 2 * wave(t, 0.3)), 'hem': (6 * wave(t, -0.3), 0, 5 * wave(t, 0.05)), 'chest': (-2 * late, 5 * wave(t, 0.2), 0), 'head': (3 * b, 8 * wave(t, 0.1), 9 * wave(t, 0.35)), 'hat': (0, 0, 4 * late),
            **both('arm', 6 * b, 0, 5 * late), **both('hand', -6 * late, 0, 6 * b), 'hand.l@': (0, 0.03 * wave(t, 0.4), 0), 'hand.r@': (0, 0.03 * wave(t, 0.7), 0), **masks(t)}


def attack(t):
    # Spreads the cloak (to 0.36), then points: the masks rush forward beside the finger.
    k = lambda *p: float(keys(t, *p))
    open_, out = k((0, 0), (0.32, 1), (0.36, 1), (0.45, 0), (1, 0)), k((0, 0), (0.36, 0), (0.45, 1), (0.7, 1), (1, 0))
    return {'hips@': (0, 0.03 + 0.1 * open_, -0.06 * open_ + 0.12 * out), 'hips': (-8 * open_ + 14 * out, 0, 0), 'hem': (-14 * open_ + 26 * out, 0, 0), 'chest': (-8 * open_ + 6 * out, -16 * open_ + 22 * out, 0), 'head': (8 * open_ - 14 * out, 12 * open_ - 16 * out, 16 * open_ - 10 * out),
            'arm.r': (-20 * open_ - 62 * out, 20 * open_, -50 * open_ + 6 * out), 'hand.r': (30 * out, 0, 0), 'hand.r@': (0.1 * out, 0, 0.18 * out), 'arm.l': (-20 * open_ + 30 * out, -20 * open_, 50 * open_ + 10 * out), 'hand.l': (-20 * open_, 0, 0),
            **masks(t, 0.1 * open_ + 0.0 * out, 0), 'mask.l@': (0.1 * open_ - 0.3 * out, 0.12 * open_, 0.6 * out), 'mask.r@': (-0.1 * open_ + 0.3 * out, 0.12 * open_, 0.6 * out), 'mask.l': (20 * out, 0, 40 * wave(t * 3) * out), 'mask.r': (20 * out, 0, -40 * wave(t * 3) * out)}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips@': (0, 0.03, -0.12 * k), 'hips': (-14 * k, 0, 0), 'hem': (26 * k, 0, 0), 'chest': (-10 * k, 14 * k, 0), 'head': (-12 * k, 20 * k, 22 * k), 'hat': (0, 0, 14 * k), 'hat@': (0, 0.08 * k, 0), **both('arm', -26 * k, 0, 26 * k), **masks(t, 0.1 * k), 'mask.l': (0, 0, 60 * k), 'mask.r': (0, 0, -60 * k)}


def defend(t):
    # Hides behind the two masks and its own hands.
    b = wave(t)
    return {'hips@': (0, 0.01 + 0.02 * b, 0), 'hips': (6, 0, 0), 'hem': (4 * b, 0, 0), 'chest': (8 + b, 0, 0), 'head': (4, 0, 6 * b), **both('arm', -56 + 2 * b, -30, -6), **both('hand', -66, 0, 20), **masks(t), 'mask.l@': (-0.5, -0.45 + 0.03 * b, 0.62), 'mask.r@': (0.5, -0.45 - 0.03 * b, 0.62)}


m.clip('idle', 3.8, idle, loop=True)
m.clip('attack', 1.3, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 2.8, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/phantom.glb', triangles=700)
