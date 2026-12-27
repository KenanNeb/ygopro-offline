"""Our own fish: a toothy hunter of the deep that walks on its two strong fins, with a lamp on a rod
over its mouth and a tall sail on its back. It leaps at its target and bites.

    python fish.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, cone, ellipsoid, eyes, feather, keys, tube, wave

m = Monster('fish', {
    'skin': ('#1a3a6a', '#4f94d8'), 'belly': ('#7a94a0', '#eef8f4'), 'fin': ('#a83a1a', '#ff9a4a'), 'stripe': ('#0f2448', '#2f5ea0'), 'glow': ('#f0d23a', '#fffde0'),
    'eye': ('#d8c81a', '#fffbb0'), 'dark': ('#0a1018', '#283444'), 'mouth': ('#4a0f24', '#b83a5a'), 'white': ('#cfc8bd', '#ffffff'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.95, -0.1), (0, 1.0, -0.4))
m.bone('head', 'hips', (0, 1.05, 0.1), (0, 1.2, 0.6))
m.bone('jaw', 'head', (0, 0.92, 0.12), (0, 0.78, 0.7))
m.bone('rod', 'head', (0, 1.62, 0.3), (0, 2.0, 0.6))
m.bone('lamp', 'rod', (0, 2.02, 0.72), (0, 1.9, 0.98))
tail = [(0, 1.0, -0.5), (0, 1.14, -0.8), (0, 1.36, -1.02), (0, 1.62, -1.12)]
for i in range(3):
    m.bone(f'tail{i + 1}', f'tail{i}' if i else 'hips', tail[i], tail[i + 1])
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'leg.{k}', 'hips', (0.34 * s, 0.74, 0.02), (0.5 * s, 0.4, 0.0))
    m.bone(f'foot.{k}', f'leg.{k}', (0.5 * s, 0.32, -0.02), (0.56 * s, 0.06, 0.3))
    m.bone(f'fin.{k}', 'head', (0.46 * s, 1.06, 0.12), (0.9 * s, 1.1, -0.2))

m.skin(ellipsoid((0, 1.12, 0.12), (0.5, 0.52, 0.52)), 'skin', 'head', 'hips')
m.skin(ellipsoid((0, 1.0, -0.26), (0.38, 0.4, 0.46)), 'skin', 'hips')
m.skin(ellipsoid((0, 1.26, 0.44), (0.4, 0.3, 0.32)), 'skin', 'head')
m.skin(ellipsoid((0, 0.82, 0.02), (0.38, 0.26, 0.44)), 'belly', 'hips')
m.skin(tube([(0, 1.0, -0.3)] + tail, [0.34, 0.24, 0.15, 0.09, 0.075], n=16), 'skin', 'hips', 'tail1', 'tail2', 'tail3')
m.skin(tube([(0, 1.56, 0.26), (0, 1.86, 0.42), (0, 2.04, 0.68)], [0.1, 0.05, 0.035], n=9), 'skin', 'head', 'rod')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(ellipsoid((0.27 * s, 1.5, 0.48), (0.17, 0.1, 0.18), (10, 0, -14 * s)), 'skin', 'head')
    m.skin(tube([(0.28 * s, 0.82, 0.0), (0.44 * s, 0.58, 0.02), (0.51 * s, 0.32, -0.03), (0.54 * s, 0.1, 0.02)], [0.19, 0.15, 0.1, 0.1], n=10), 'skin', 'hips', f'leg.{k}', f'foot.{k}')
    m.skin(ellipsoid((0.55 * s, 0.075, 0.08), (0.12, 0.07, 0.14)), 'skin', f'foot.{k}')

eyes(m, (0.34, 1.38, 0.62), (0.115, 0.12, 0.085), (-6, 38, 0), pupil=(0.34, 0.5))
# a huge mouth with needle teeth
m.add(ellipsoid((0, 1.0, 0.36), (0.43, 0.14, 0.4), seg=18, rings=7), 'mouth', 'head', True)
m.add(ellipsoid((0, 0.88, 0.36), (0.47, 0.15, 0.45), (6, 0, 0), 20, 8), 'belly', 'jaw', True)
for i, a in enumerate(np.radians(np.linspace(-78, 78, 9))):
    x, z = np.sin(a) * 0.42, 0.36 + np.cos(a) * 0.4
    cone(m, (x, 0.94, z), (x * 1.03, 0.98 + (0.26 if i % 2 else 0.17), z + 0.03), 0.045, 'white', 'jaw', (0.02 * np.sin(a), 0, 0.02 * np.cos(a)), 5, 4)
for i, a in enumerate(np.radians(np.linspace(-68, 68, 8))):
    x, z = np.sin(a) * 0.4, 0.37 + np.cos(a) * 0.38
    cone(m, (x, 1.13, z), (x * 1.02, 0.92 - 0.04 * (i % 2), z + 0.02), 0.04, 'white', 'head', (0.02 * np.sin(a), 0, 0.02 * np.cos(a)), 5, 4)
# the lamp
m.add(tube([(0, 2.03, 0.66), (0, 2.06, 0.84), (0, 1.98, 0.96)], [0.034, 0.028, 0.022], 6, 5), 'skin', 'lamp', True)
m.add(ellipsoid((0, 1.9, 0.98), (0.095, 0.1, 0.095), seg=12, rings=8), 'glow', 'lamp', True)
for i in range(4):
    a = i * np.pi / 2
    feather(m, (0, 1.99, 0.97), (0.1 * np.cos(a), 1.9, 0.97 + 0.1 * np.sin(a)), 0.03, 'fin', 'lamp', 0, 0.4, 5, 4)
# fins: rays with skin between them
def sail(points, tips, slot_ray, slot_skin, bone, r=0.026):
    """A fan: a ray from each point to its tip, thin skin with a hollow edge between the rays."""
    points, tips = [np.array(p, float) for p in points], [np.array(p, float) for p in tips]
    name = bone if callable(bone) else lambda i: bone
    for i, (p, q) in enumerate(zip(points, tips)):
        m.add(tube([p, (p + q) / 2, q], [r, r * 0.8, 0], 5, 4), slot_ray, name(i))
    for i in range(len(points) - 1):
        p0, p1, q0, q1 = points[i], points[i + 1], tips[i] * 0.94 + points[i] * 0.06, tips[i + 1] * 0.94 + points[i + 1] * 0.06
        low = (q0 + q1) / 2 * 0.76 + (p0 + p1) / 2 * 0.24
        side = np.cross(q0 - p0, p1 - p0)
        side = side / max(np.linalg.norm(side), 1e-6) * 0.006
        v = np.array([p0, p1, q1, low, q0])
        v = np.vstack([v + side, v - side])
        m.add((v, [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5), (0, 4, 9, 5), (4, 3, 8, 9), (3, 2, 7, 8), (2, 1, 6, 7)]), slot_skin, name(i))
sail([(0, 1.56, 0.1), (0, 1.56, -0.06), (0, 1.5, -0.24), (0, 1.38, -0.42), (0, 1.24, -0.6)], [(0, 2.12, 0.02), (0, 2.24, -0.26), (0, 2.1, -0.54), (0, 1.86, -0.74), (0, 1.56, -0.84)], 'stripe', 'fin', 'hips', 0.032)
sail([(0, 1.5, -1.06), (0, 1.56, -1.1), (0, 1.6, -1.12), (0, 1.62, -1.1), (0, 1.6, -1.06)], [(0, 1.28, -1.5), (0, 1.56, -1.52), (0, 1.86, -1.5), (0, 2.12, -1.34), (0, 2.16, -1.02)], 'stripe', 'fin', 'tail3', 0.03)
for s, k in ((1, 'l'), (-1, 'r')):
    sail([(0.47 * s, 1.2, 0.08), (0.48 * s, 1.1, 0.06), (0.48 * s, 1.0, 0.04), (0.46 * s, 0.9, 0.02)], [(0.84 * s, 1.56, -0.18), (0.98 * s, 1.3, -0.24), (0.98 * s, 1.02, -0.26), (0.84 * s, 0.76, -0.22)], 'stripe', 'fin', f'fin.{k}', 0.028)
    f = np.array([0.55 * s, 0.075, 0.04])
    sail([f + [-0.05 * s, 0, 0], f, f, f + [0.05 * s, 0, 0]], [f + [-0.17 * s, -0.045, 0.36], f + [0.0, -0.045, 0.44], f + [0.17 * s, -0.045, 0.4], f + [0.3 * s, -0.045, 0.26]], 'stripe', 'fin', f'foot.{k}', 0.04)
    for x, y, z, l in ((0.475, 1.24, -0.06, 0.2), (0.41, 1.16, -0.28, 0.22), (0.33, 1.1, -0.48, 0.18)):
        m.add(ellipsoid((x * s, y, z), (0.05, l, 0.045), (0, 0, 12 * s), 8, 6), 'stripe', 'hips', True)
    for i in range(3):   # gills
        m.add(ellipsoid((0.485 * s, 1.2 - 0.02 * i, 0.3 - 0.075 * i), (0.025, 0.1, 0.018), (0, 0, 8 * s), 7, 5), 'dark', 'head', True)


# ---------- moves ----------
def tails(t, much=1.0):
    return {f'tail{i + 1}': (3 * wave(t, 0.1), much * (9 + 5 * i) * wave(t, -0.13 * i), 0) for i in range(3)}


def idle(t):
    b, late = wave(t), wave(t, -0.15)
    return {'hips@': (0, 0.015 * b, 0), 'hips': (2 * b, 0, 2 * wave(t, 0.25)), 'head': (-2 * late, 5 * wave(t, 0.2), 0), 'jaw': (5 + 5 * b, 0, 0), 'rod': (5 * late, 0, 6 * wave(t, 0.1)), 'lamp': (10 * wave(t, -0.25), 0, 12 * wave(t, -0.1)),
            **both('fin', 0, 10 * wave(t * 2), 6 * late), **both('leg', -2 * b, 0, 0), **tails(t)}


def run(t):
    a, c = wave(t), wave(t, 0.25)
    return {'root@': (0, 0.09 * abs(a), 0), 'hips': (12, 7 * a, 8 * a), 'head': (-10, -6 * a, 0), 'jaw': (18, 0, 0), 'rod': (-34 + 6 * c, 0, 0), 'lamp': (-26 + 10 * c, 0, 10 * a), **both('fin', 0, 28, 0), 'leg.l': (-8 - 40 * a, 0, 6), 'leg.r': (-8 + 40 * a, 0, -6),
            'foot.l': (22 * c, 0, 0), 'foot.r': (-22 * c, 0, 0), 'tail1': (-8, -14 * a, 0), 'tail2': (0, -16 * c, 0), 'tail3': (0, 18 * a, 0)}


def attack(t):
    # Coils back with the lamp raised (to 0.34), leaps with open jaws, snaps.
    k = lambda *p: float(keys(t, *p))
    back, leap = k((0, 0), (0.32, 1), (0.42, 0), (1, 0)), k((0, 0), (0.33, 0), (0.44, 1), (0.6, 0.35), (0.75, 0), (1, 0))
    bite = k((0, 0), (0.38, 0), (0.46, 1), (0.72, 0.8), (1, 0))
    return {'root@': (0, 0.26 * leap, -0.08 * back + 0.2 * bite), 'hips@': (0, -0.1 * back, 0), 'hips': (-14 * back + 20 * bite, 0, 8 * wave(t * 5) * bite * 0.7), 'head': (-14 * back - 4 * bite, 10 * wave(t * 5) * bite * 0.6, 0),
            'jaw': (5 + k((0, 0), (0.3, 34), (0.4, 44), (0.47, -4), (0.56, 14), (0.64, -4), (0.8, 0), (1, 0)), 0, 0), 'rod': (20 * back - 50 * bite, 0, 0), 'lamp': (30 * back - 30 * bite, 0, 0), **both('fin', 0, -16 * back + 30 * bite, 24 * back),
            **both('leg', -14 * back + 24 * leap, 0, 4), **both('foot', 24 * back + 20 * leap, 0, 0), 'tail1': (20 * back - 20 * bite, 0, 0), 'tail2': (0, 20 * wave(t * 2), 0), 'tail3': (0, 22 * wave(t * 2, -0.12), 0)}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips@': (0, 0, -0.1 * k), 'hips': (-14 * k, 8 * k, 6 * k), 'head': (-8 * k, 10 * k, 6 * k), 'jaw': (5 + 24 * k, 0, 0), 'rod': (30 * k, 0, 16 * k), 'lamp': (30 * k, 0, 20 * k), **both('fin', 0, -10 * k, 20 * k), **both('leg', 14 * k, 0, 0), 'tail1': (0, 22 * k, 0)}


def defend(t):
    # Low, mouth shut, side fins spread like shields in front.
    b = wave(t)
    return {'hips@': (0, -0.08 + 0.008 * b, 0), 'hips': (6, 0, 0), 'head': (4 + b, 0, 0), 'jaw': (-3, 0, 0), 'rod': (26 + 3 * b, 0, 0), 'lamp': (20, 0, 8 * b), **both('fin', 0, -76 + 4 * b, 0), **both('leg', -18, 0, 8), **both('foot', 14, 0, -6), **tails(t, 0.7)}


m.clip('idle', 3.0, idle, loop=True)
m.clip('run', 0.55, run, loop=True)
m.clip('attack', 1.25, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 2.6, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/fish.glb', triangles=2300)
