"""Our own plant: a walking flower with a big toothed mouth for a face, leaf arms, a pot of roots for
feet and a small bud on a vine. It spits a seed at its target.

    python plant.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, cone, ellipsoid, feather, keys, rot, tube, wave

m = Monster('plant', {
    'stem': ('#255a22', '#7ecb4a'), 'leaf': ('#1a4a28', '#58b04c'), 'petal': ('#a81f5a', '#ff8ac0'), 'heart': ('#b8781a', '#ffe27a'), 'root': ('#4a3018', '#b0834a'),
    'mouth': ('#4a0a24', '#b83058'), 'eye': ('#ffb02a', '#fff6a8'), 'dark': ('#1a0c12', '#40252e'), 'white': ('#cfc8bd', '#ffffff'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.42, 0), (0, 0.6, 0))
m.bone('stalk', 'hips', (0, 0.72, 0), (0, 1.0, 0.04))
m.bone('neck', 'stalk', (0, 1.08, 0.02), (0, 1.36, -0.02))
m.bone('head', 'neck', (0, 1.46, 0.0), (0, 1.62, 0.3))
m.bone('jaw', 'head', (0, 1.5, 0.12), (0, 1.38, 0.46))
m.bone('petals', 'head', (0, 1.62, 0.02), (0, 1.62, -0.1))
vine = [(-0.12, 0.62, -0.2), (-0.36, 0.9, -0.42), (-0.5, 1.32, -0.42), (-0.62, 1.66, -0.24)]
for i in range(3):
    m.bone(f'vine{i + 1}', f'vine{i}' if i else 'hips', vine[i], vine[i + 1])
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'arm.{k}', 'stalk', (0.14 * s, 1.0, 0.04), (0.46 * s, 0.98, 0.14))
    m.bone(f'hand.{k}', f'arm.{k}', (0.48 * s, 0.98, 0.16), (0.8 * s, 1.1, 0.36))
    for i, z in enumerate((0.2, -0.2)):
        m.bone(f'leg{i + 1}.{k}', 'hips', (0.18 * s, 0.3, z * 0.8), (0.46 * s, 0.1, z * 2))

m.skin(ellipsoid((0, 0.46, 0), (0.33, 0.27, 0.31)), 'root', 'hips')
m.skin(tube([(0, 0.6, 0), (0, 0.82, 0.03), (0, 1.12, 0.03), (0, 1.46, -0.02)], [0.24, 0.17, 0.13, 0.14], n=12), 'stem', 'hips', 'stalk', 'neck', 'head')
m.skin(ellipsoid((0, 1.62, 0.06), (0.4, 0.38, 0.3)), 'heart', 'head')
m.skin(tube(vine, [0.075, 0.055, 0.045, 0.05], n=14), 'stem', 'vine1', 'vine2', 'vine3')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(tube([(0.08 * s, 1.0, 0.03), (0.3 * s, 0.94, 0.08), (0.5 * s, 0.99, 0.17), (0.66 * s, 1.06, 0.26)], [0.09, 0.06, 0.055, 0.05], n=10), 'stem', 'stalk', f'arm.{k}', f'hand.{k}')
    for i, z in enumerate((0.2, -0.2)):
        m.skin(tube([(0.14 * s, 0.4, z * 0.7), (0.34 * s, 0.24, z * 1.5), (0.52 * s, 0.05, z * 2.3), (0.68 * s, 0.045, z * 2.7)], [0.13, 0.095, 0.07, 0.03], n=9), 'root', 'hips', f'leg{i + 1}.{k}')
for a in (0, 180):   # one root to the front, one to the back
    z = 1 if a == 0 else -1
    m.add(tube([(0.05, 0.34, 0.24 * z), (0.0, 0.14, 0.42 * z), (0.04, 0.03, 0.62 * z)], [0.1, 0.07, 0], 6, 6), 'root', 'hips', True)

# the face: a wide toothed mouth, two eyes above it
m.add(ellipsoid((0, 1.53, 0.2), (0.34, 0.17, 0.28), seg=16, rings=7), 'mouth', 'head', True)
m.add(ellipsoid((0, 1.425, 0.2), (0.35, 0.09, 0.3), (6, 0, 0), 16, 6), 'heart', 'jaw', True)
for i, a in enumerate(np.radians([-66, -44, -22, 0, 22, 44, 66])):
    x, z = np.sin(a) * 0.32, 0.2 + np.cos(a) * 0.265
    cone(m, (x, 1.46, z), (x * 1.0, 1.46 + (0.13 if i % 2 else 0.09), z + 0.01), 0.04, 'white', 'jaw', sides=5, n=3)
    if i < 6:
        a += np.radians(11)
        x, z = np.sin(a) * 0.325, 0.18 + np.cos(a) * 0.262
        cone(m, (x, 1.66, z), (x * 1.0, 1.55, z + 0.02), 0.04, 'white', 'head', sides=5, n=3)
m.add(tube([(0, 1.47, 0.24), (0, 1.47, 0.44), (0.02, 1.43, 0.6)], [0.07, 0.06, 0.03], 7, 6, 1.6), 'petal', 'jaw', True)
for s in (1, -1):
    m.add(ellipsoid((0.15 * s, 1.79, 0.29), (0.09, 0.08, 0.06), (-16, 22 * s, 18 * s), 12, 7), 'eye', 'head', True)
    m.add(ellipsoid((0.152 * s, 1.785, 0.342), (0.026, 0.055, 0.02), (-16, 22 * s, 0), 8, 6), 'dark', 'head', True)
    m.add(tube([(0.04 * s, 1.82, 0.34), (0.15 * s, 1.88, 0.33), (0.26 * s, 1.92, 0.25)], [0.028, 0.034, 0], 6, 5), 'stem', 'head', True)
# two rows of petals round the face, and small green ones behind
def petals(n, r, long, wide, z, back, slot, off=0.0):
    for i in range(n):
        a = 2 * np.pi * (i + off) / n
        out = np.array([np.sin(a), np.cos(a), 0])
        p = np.array([0, 1.62, z]) + out * r
        b = p + out * long + [0, 0, back]
        d = b - p
        side = np.cross(out, [0, 0, 1])
        up = np.cross(d / np.linalg.norm(d), side)
        # a cupped leaf: a middle line and two edges
        v, f = [], []
        steps = ((0, 0.35, 0), (0.3, 0.85, 0.02), (0.62, 1, 0.035), (0.86, 0.62, 0.02), (1, 0, 0))
        for q, w, c in steps:
            v += [p + d * q - side * wide * w + up * -c, p + d * q + up * (c + 0.012), p + d * q + side * wide * w + up * -c, p + d * q - up * 0.02]
        for j in range(len(steps) - 1):
            a0, b0 = j * 4, j * 4 + 4
            f += [(a0, a0 + 1, b0 + 1, b0), (a0 + 1, a0 + 2, b0 + 2, b0 + 1), (a0 + 2, a0 + 3, b0 + 3, b0 + 2), (a0 + 3, a0, b0, b0 + 3)]
        m.add((np.array(v), f), slot, 'petals', True)
petals(9, 0.3, 0.4, 0.17, 0.06, 0.1, 'petal')
petals(9, 0.3, 0.52, 0.17, -0.04, -0.06, 'petal', 0.5)
petals(6, 0.18, 0.34, 0.13, -0.16, -0.18, 'leaf', 0.5)
for s, k in ((1, 'l'), (-1, 'r')):
    # hands: three broad leaves like fingers
    w = np.array([0.64 * s, 1.05, 0.25])
    for d, wide in (((0.42, 0.24, 0.1), 0.12), ((0.44, 0.02, 0.26), 0.12), ((0.22, -0.16, 0.32), 0.09)):
        feather(m, w, w + np.array(d) * [s, 1, 1], wide, 'leaf', f'hand.{k}', 0.0, 0.22, 6, 5)
    for x, y, z in ((0.26, 0.98, 0.0), (0.44, 1.03, 0.1)):
        cone(m, (x * s, y, z), (x * s, y + 0.12, z - 0.06), 0.03, 'petal', f'arm.{k}', sides=5, n=3)
    for i, z in enumerate((0.2, -0.2)):
        cone(m, (0.5 * s, 0.07, z * 2.2), (0.64 * s, 0.02, z * 3.3), 0.05, 'root', f'leg{i + 1}.{k}', sides=5)
    feather(m, (0.1 * s, 0.7, 0.12), (0.42 * s, 0.68, 0.42), 0.12, 'leaf', 'hips', -0.06, 0.2)
    feather(m, (0.12 * s, 0.7, -0.1), (0.5 * s, 0.64, -0.3), 0.12, 'leaf', 'hips', -0.06, 0.2)
# the bud on the vine
b = np.array(vine[3])
for i in range(5):
    a = 2 * np.pi * i / 5
    feather(m, b + [0, -0.02, 0], b + [0.09 * np.cos(a), 0.26, 0.09 * np.sin(a) + 0.05], 0.075, 'petal', 'vine3', -0.02, 0.5, 6, 5)
    feather(m, b + [0, -0.03, 0], b + [0.12 * np.cos(a + 0.6), 0.1, 0.12 * np.sin(a + 0.6)], 0.045, 'leaf', 'vine3', 0, 0.5, 5, 4)
feather(m, np.array(vine[1]), np.array(vine[1]) + [-0.32, 0.06, -0.06], 0.09, 'leaf', 'vine2', -0.05, 0.2)
feather(m, np.array(vine[2]), np.array(vine[2]) + [0.26, 0.08, -0.12], 0.08, 'leaf', 'vine3', -0.05, 0.2)


# ---------- moves ----------
def vines(t, much=1.0):
    return {f'vine{i + 1}': (much * 4 * wave(t, 0.2 - 0.1 * i), 0, much * (5 + 3 * i) * wave(t, -0.12 * i)) for i in range(3)}


def idle(t):
    b, late = wave(t), wave(t, -0.15)
    return {'hips@': (0, 0.01 * b, 0), 'stalk': (3 * b, 0, 5 * wave(t, 0.25)), 'neck': (-3 * late, 0, -7 * wave(t, 0.2)), 'head': (2 * late, 8 * wave(t, 0.1), 4 * wave(t, 0.3)), 'jaw': (3 + 4 * late, 0, 0), 'petals': (0, 0, 3 * late),
            **both('arm', 4 * b, 0, 6 * late), **both('hand', 0, 0, 8 * wave(t, -0.3)), **vines(t)}


def attack(t):
    # Bends back with a full cheek (to 0.38), snaps forward and spits.
    k = lambda *p: float(keys(t, *p))
    back, out = k((0, 0), (0.36, 1), (0.45, 0), (1, 0)), k((0, 0), (0.37, 0), (0.45, 1), (0.6, 0.9), (1, 0))
    return {'hips@': (0, -0.05 * back, 0), 'hips': (-4 * back + 6 * out, 0, 0), 'stalk': (-24 * back + 26 * out, 0, 0), 'neck': (-26 * back + 22 * out, 0, 0), 'head': (24 * back - 40 * out, 0, 0), 'jaw': (3 - 4 * back + 34 * out, 0, 0),
            'petals': (0, 26 * back * 0, 34 * back - 24 * out), **both('arm', 10 * back - 24 * out, 30 * back - 24 * out, 34 * back - 6 * out), **both('hand', 0, 20 * back - 10 * out, 20 * back), **vines(t * 2, 1.4)}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips@': (0, 0, -0.06 * k), 'stalk': (-20 * k, 0, 8 * k), 'neck': (-18 * k, 8 * k, 0), 'head': (-10 * k, 12 * k, 14 * k), 'jaw': (3 + 20 * k, 0, 0), 'petals': (0, 0, -16 * k), **both('arm', -16 * k, 0, 30 * k), **both('hand', 0, 0, 14 * k), 'vine1': (0, 0, 14 * k), 'vine2': (0, 0, 18 * k)}


def defend(t):
    # The leaves folded over the face.
    b = wave(t)
    return {'hips@': (0, -0.05 + 0.006 * b, 0), 'stalk': (8 + b, 0, 0), 'neck': (-10, 0, 0), 'head': (12 - b, 0, 0), 'jaw': (0, 0, 0), **both('arm', -22, -46, 26 + b), **both('hand', -10, -56, 34), **vines(t, 0.6)}


m.clip('idle', 3.2, idle, loop=True)
m.clip('attack', 1.25, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 2.6, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/plant.glb', triangles=1700)
