"""Our own thunder monster: a storm cloud with a stern face, two strong arms with crackling bands,
drums of thunder behind it and a bolt below. It hurls lightning.

    python thunder.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, box, cone, ellipsoid, eyes, keys, lathe, ring, tube, wave

m = Monster('thunder', {
    'cloud': ('#3a4064', '#b8c2e4'), 'pale': ('#6a7296', '#f2f5ff'), 'skin': ('#2a4a8a', '#6fa8f0'), 'bolt': ('#e8a81a', '#fffbc0'), 'gold': ('#7a5216', '#ffd566'),
    'drum': ('#7a1f1f', '#e06a4a'), 'eye': ('#fff0a0', '#ffffff'), 'dark': ('#0e1020', '#2c3250'), 'white': ('#cfc8bd', '#ffffff'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.72, 0), (0, 0.4, 0))
m.bone('chest', 'hips', (0, 0.96, 0), (0, 1.35, 0))
m.bone('head', 'chest', (0, 1.5, 0.06), (0, 1.9, 0.12))
m.bone('jaw', 'head', (0, 1.6, 0.22), (0, 1.54, 0.42))
m.bone('drums', 'chest', (0, 1.44, -0.4))
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'arm.{k}', 'chest', (0.46 * s, 1.24, 0.02), (0.8 * s, 1.08, 0.06))
    m.bone(f'hand.{k}', f'arm.{k}', (0.82 * s, 1.08, 0.07), (0.88 * s, 0.98, 0.32))
m.bone('spark', 'hand.r', (-0.9, 1.04, 0.46))

# the cloud: puffs melted together
rng = np.random.default_rng(11)
m.skin(ellipsoid((0, 0.76, 0), (0.44, 0.27, 0.38)), 'cloud', 'hips', 'chest')
for i in range(9):
    a = 2 * np.pi * i / 9
    r = 0.2 + 0.05 * (i % 3)
    m.skin(ellipsoid((0.4 * np.sin(a), 0.62 + 0.08 * (i % 2), 0.34 * np.cos(a)), (r, r * 0.9, r)), 'pale' if i % 2 else 'cloud', 'hips')
m.skin(ellipsoid((0, 0.54, 0), (0.34, 0.2, 0.3)), 'cloud', 'hips')
m.skin(ellipsoid((0.06, 0.36, 0.0), (0.2, 0.16, 0.18)), 'cloud', 'hips')
m.skin(ellipsoid((0, 1.16, 0), (0.42, 0.36, 0.29)), 'skin', 'chest')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(ellipsoid((0.17 * s, 1.27, 0.17), (0.2, 0.15, 0.14)), 'skin', 'chest')
    m.skin(ellipsoid((0.47 * s, 1.28, 0.0), (0.2, 0.19, 0.19)), 'skin', f'arm.{k}', 'chest')
    m.skin(tube([(0.46 * s, 1.24, 0.0), (0.7 * s, 1.14, 0.02), (0.82 * s, 1.08, 0.09), (0.88 * s, 1.0, 0.33)], [0.16, 0.14, 0.115, 0.1], n=10), 'skin', f'arm.{k}', f'hand.{k}')
    m.skin(ellipsoid((0.89 * s, 0.99, 0.41), (0.12, 0.12, 0.13)), 'skin', f'hand.{k}')
m.skin(tube([(0, 1.36, 0), (0, 1.66, 0.08)], [0.17, 0.17], n=5), 'skin', 'chest', 'head')
m.skin(ellipsoid((0, 1.78, 0.1), (0.28, 0.27, 0.27)), 'skin', 'head')
m.skin(ellipsoid((0, 1.74, 0.36), (0.06, 0.07, 0.07)), 'skin', 'head')
for s in (1, -1):
    m.skin(ellipsoid((0.12 * s, 1.88, 0.3), (0.13, 0.05, 0.08), (12, 0, 20 * s)), 'skin', 'head')
# hair and beard of cloud
for x, y, z, r in ((0, 2.04, 0.04, 0.2), (0.2, 1.97, 0.02, 0.17), (-0.2, 1.97, 0.02, 0.17), (0.1, 2.0, -0.16, 0.18), (-0.12, 1.9, -0.18, 0.19), (0.27, 1.8, -0.04, 0.14), (-0.27, 1.8, -0.04, 0.14), (0.02, 2.16, -0.06, 0.13)):
    m.add(ellipsoid((x, y, z), (r, r * 0.86, r), seg=11, rings=7), 'pale', 'head', True)
for x, y, z, r in ((0, 1.5, 0.3, 0.13), (0.13, 1.55, 0.27, 0.11), (-0.13, 1.55, 0.27, 0.11), (0.22, 1.63, 0.17, 0.1), (-0.22, 1.63, 0.17, 0.1), (0, 1.39, 0.3, 0.09)):
    m.add(ellipsoid((x, y, z), (r, r * 0.95, r), seg=10, rings=6), 'pale', 'jaw', True)
m.add(ellipsoid((0, 1.635, 0.345), (0.095, 0.028, 0.045), seg=10, rings=5), 'dark', 'jaw', True)
for s in (1, -1):
    m.add(ellipsoid((0.085 * s, 1.685, 0.365), (0.1, 0.035, 0.045), (0, 14 * s, -16 * s), 9, 5), 'pale', 'head', True)
    m.add(ellipsoid((0.115 * s, 1.815, 0.335), (0.062, 0.042, 0.04), (0, 16 * s, 10 * s), 10, 6), 'eye', 'head', True)

def zigzag(points, wide, thick, slot, bone):
    """A bolt of lightning: a flat band with sharp corners, ending in a point."""
    p = [np.array(x, float) for x in points]
    v, f = [], []
    for i, a in enumerate(p):
        d = p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]
        side = np.cross(d, [0, 0, 1])
        side /= max(np.linalg.norm(side), 1e-6)
        w = wide * (1 - i / (len(p) - 1)) + 0.002
        v += [a - side * w, a + [0, 0, thick], a + side * w, a - [0, 0, thick]]
    for i in range(len(p) - 1):
        for j in range(4):
            a, b = i * 4 + j, i * 4 + (j + 1) % 4
            f.append((a, b, b + 4, a + 4))
    f.append((3, 2, 1, 0))
    m.add((np.array(v), f), slot, bone)
# lightning below the cloud, its point just over the ground
zigzag([(0.02, 0.48, 0.02), (0.18, 0.32, 0.03), (-0.04, 0.24, 0.02), (0.12, 0.04, 0.02)], 0.09, 0.045, 'bolt', 'hips')
zigzag([(-0.26, 0.5, 0.12), (-0.34, 0.36, 0.13), (-0.22, 0.31, 0.12), (-0.32, 0.14, 0.12)], 0.055, 0.03, 'bolt', 'hips')
zigzag([(0.34, 0.5, -0.12), (0.42, 0.38, -0.12), (0.32, 0.33, -0.12), (0.4, 0.18, -0.12)], 0.05, 0.03, 'bolt', 'hips')
zigzag([(0, 1.36, 0.285), (0.05, 1.22, 0.315), (-0.04, 1.17, 0.31), (0.02, 1.0, 0.28)], 0.05, 0.03, 'bolt', 'chest')
for s, k in ((1, 'l'), (-1, 'r')):
    m.add(ring(0.135, 0.035, (0.85 * s, 1.045, 0.21), (-70, 0, 0), 14, 5), 'gold', f'hand.{k}', True)
    m.add(ring(0.165, 0.035, (0.65 * s, 1.17, 0.02), (0, 0, 62 * s), 14, 5), 'gold', f'arm.{k}', True)
    for i in range(3):
        m.add(ellipsoid((0.89 * s + (i - 1) * 0.075, 0.98, 0.53), (0.045, 0.06, 0.05), seg=8, rings=5), 'skin', f'hand.{k}', True)
    m.add(ellipsoid((0.78 * s, 1.04, 0.45), (0.045, 0.05, 0.075), seg=8, rings=5), 'skin', f'hand.{k}', True)
    zigzag([(0.89 * s, 1.14, 0.35), (0.95 * s, 1.26, 0.39), (0.87 * s, 1.3, 0.37), (0.93 * s, 1.45, 0.39)], 0.035, 0.02, 'bolt', f'hand.{k}')
# five drums on a hoop behind the shoulders
R, C = 0.72, np.array([0, 1.42, -0.42])
m.add(tube([C + [R * np.sin(a), R * np.cos(a), 0] for a in np.radians(np.linspace(-118, 118, 13))], [0.03, 0.03], 6, 26), 'gold', 'drums', True)
for a in np.radians((-104, -52, 0, 52, 104)):
    p = C + [R * np.sin(a), R * np.cos(a), 0]
    m.add(lathe([(0, -0.085), (0.13, -0.085), (0.165, 0), (0.13, 0.085), (0, 0.085)], p, (90, 0, 0), 12), 'drum', 'drums')
    for z in (0.08, -0.08):
        m.add(ring(0.135, 0.02, p + [0, 0, z], (90, 0, 0), 12, 4), 'gold', 'drums')
    m.add(ellipsoid(p + [0, 0, 0.088], (0.115, 0.115, 0.014), seg=12, rings=4), 'pale', 'drums', True)
    zigzag([p + [-0.02, 0.085, 0.105], p + [0.035, 0.0, 0.108], p + [-0.03, 0.0, 0.108], p + [0.02, -0.085, 0.105]], 0.026, 0.008, 'bolt', 'drums')


# ---------- moves ----------
def idle(t):
    b, late = wave(t), wave(t, -0.18)
    return {'hips@': (0, 0.05 + 0.04 * b, 0), 'hips': (2 * late, 4 * wave(t, 0.2), 2 * late), 'chest': (2 * b, 0, 0), 'head': (-2 * late, 7 * wave(t, 0.1), 0), 'jaw': (1, 0, 0), 'drums': (0, 0, 7 * late), **both('arm', 5 * b, 0, 5 * late), **both('hand', -8 * late, 0, 0)}


def attack(t):
    # Raises the right fist to the drums (to 0.38), hurls the bolt down at its target.
    k = lambda *p: float(keys(t, *p))
    up, out = k((0, 0), (0.34, 1), (0.38, 1), (0.46, 0), (1, 0)), k((0, 0), (0.38, 0), (0.46, 1), (0.7, 0.9), (1, 0))
    return {'hips@': (0, 0.05 + 0.1 * up - 0.03 * out, -0.06 * up + 0.12 * out), 'hips': (-6 * up + 8 * out, 0, 0), 'chest': (-12 * up + 16 * out, -26 * up + 24 * out, 0), 'head': (4 * up - 8 * out, 20 * up - 18 * out, 0), 'jaw': (1 + 16 * out, 0, 0),
            'arm.r': (-150 * up - 60 * out, 0, -8 * up), 'hand.r': (-30 * up + 24 * out, 0, 0), 'arm.l': (-36 * up + 22 * out, 0, 16 * up), 'hand.l': (-26 * up, 0, 0), 'drums': (0, 0, 60 * up - 40 * out)}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips@': (0, 0.05 - 0.04 * k, -0.12 * k), 'hips': (-10 * k, 0, 0), 'chest': (-12 * k, 12 * k, 0), 'head': (-10 * k, 14 * k, 10 * k), 'jaw': (1 + 18 * k, 0, 0), **both('arm', -20 * k, 0, 20 * k), 'drums': (0, 0, -26 * k)}


def defend(t):
    b = wave(t)
    return {'hips@': (0, 0.02 + 0.02 * b, 0), 'hips': (6, 0, 0), 'chest': (8 + b, 0, 0), 'head': (4, 0, 0), 'jaw': (0, 0, 0), 'drums': (0, 0, 10 * b), **both('arm', -58 + b, -20, -8), **both('hand', -46, -46, 0)}


m.clip('idle', 3.6, idle, loop=True)
m.clip('attack', 1.25, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 2.8, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/thunder.glb', triangles=2100)
