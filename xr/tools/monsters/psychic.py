"""Our own psychic: a small hovering thinker with a huge glowing brain under glass, crossed legs, a
high collar and crystals that obey it. It strikes with its mind.

    python psychic.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, box, cone, ellipsoid, eyes, keys, lathe, ring, tube, wave

m = Monster('psychic', {
    'skin': ('#4a5a8a', '#b8c8f0'), 'suit': ('#2a1a4a', '#7a5ac0'), 'trim': ('#8a2a7a', '#ff8ae0'), 'brain': ('#c83a8a', '#ffb0dc'), 'glass': ('#5aa8c8', '#d8fbff'),
    'gold': ('#7a5216', '#ffd566'), 'crystal': ('#1fa8a0', '#b0fff0'), 'eye': ('#3ae0c8', '#e0fff8'), 'dark': ('#100a1c', '#332a4a'), 'white': ('#cfc8bd', '#ffffff'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.62, 0), (0, 0.8, 0))
m.bone('chest', 'hips', (0, 0.82, 0), (0, 1.1, 0))
m.bone('head', 'chest', (0, 1.26, 0.02), (0, 1.8, 0.02))
m.bone('brain', 'head', (0, 1.86, -0.04), (0, 2.1, -0.04))
m.bone('orbit', 'root', (0, 0.7, 0))
m.bone('halo', 'head', (0, 1.9, -0.05))
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'arm.{k}', 'chest', (0.25 * s, 1.1, 0), (0.46 * s, 0.88, 0.04))
    m.bone(f'hand.{k}', f'arm.{k}', (0.47 * s, 0.87, 0.05), (0.5 * s, 0.9, 0.34))
    m.bone(f'leg.{k}', 'hips', (0.16 * s, 0.56, 0.04), (0.44 * s, 0.46, 0.24))
    m.bone(f'foot.{k}', f'leg.{k}', (0.45 * s, 0.45, 0.24), (0.1 * s, 0.38, 0.36))

m.skin(ellipsoid((0, 0.62, 0), (0.26, 0.19, 0.22)), 'suit', 'hips')
m.skin(tube([(0, 0.62, 0), (0, 0.86, 0), (0, 1.12, 0)], [0.2, 0.19, 0.22], 12, 8), 'suit', 'hips', 'chest')
m.skin(tube([(0, 1.14, 0), (0, 1.34, 0.03)], [0.1, 0.11], n=5), 'skin', 'chest', 'head')
m.skin(ellipsoid((0, 1.5, 0.07), (0.3, 0.25, 0.28)), 'skin', 'head')
m.skin(ellipsoid((0, 1.68, 0.0), (0.38, 0.22, 0.36)), 'skin', 'head')
m.skin(ellipsoid((0, 1.38, 0.18), (0.16, 0.12, 0.13)), 'skin', 'head')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(tube([(0.2 * s, 1.1, 0.0), (0.36 * s, 0.98, 0.01), (0.47 * s, 0.87, 0.06), (0.5 * s, 0.89, 0.28)], [0.105, 0.09, 0.08, 0.07], n=10), 'suit', 'chest', f'arm.{k}', f'hand.{k}')
    m.skin(ellipsoid((0.505 * s, 0.9, 0.34), (0.08, 0.055, 0.09)), 'skin', f'hand.{k}')
    m.skin(tube([(0.12 * s, 0.56, 0.06), (0.34 * s, 0.5, 0.16), (0.46 * s, 0.45, 0.25)], [0.15, 0.13, 0.11], n=8), 'suit', 'hips', f'leg.{k}')
    m.skin(tube([(0.46 * s, 0.45, 0.25), (0.3 * s, 0.4, 0.36), (0.12 * s, 0.38, 0.38)], [0.11, 0.09, 0.075], n=8), 'suit', f'leg.{k}', f'foot.{k}')
    m.skin(ellipsoid((0.06 * s, 0.375, 0.39 + 0.05 * s), (0.13, 0.07, 0.08)), 'skin', f'foot.{k}')

eyes(m, (0.155, 1.56, 0.315), (0.11, 0.13, 0.07), (-8, 20, 16), pupil=(0.55, 0.62))
m.add(ellipsoid((0, 1.355, 0.305), (0.055, 0.013, 0.02), seg=8, rings=4), 'dark', 'head', True)
# a third eye on a gold band, and the glass with the brain above it
m.add(ring(0.375, 0.034, (0, 1.76, -0.01), (-4, 0, 0), 22, 6), 'gold', 'head', True)
m.add(ellipsoid((0, 1.775, 0.37), (0.075, 0.06, 0.03), seg=10, rings=6), 'gold', 'head', True)
m.add(ellipsoid((0, 1.775, 0.39), (0.045, 0.045, 0.03), seg=8, rings=6), 'eye', 'head', True)
rng = np.random.default_rng(4)
for s in (1, -1):    # two halves with folds
    m.add(ellipsoid((0.135 * s, 1.99, -0.02), (0.165, 0.2, 0.29), seg=14, rings=9), 'brain', 'brain', True)
    for i in range(5):
        a = np.radians(-60 + 30 * i)
        pts = [(s * (0.05 + 0.1 * q + 0.055 * np.sin(q * np.pi)), 1.99 + 0.215 * np.cos(q * 1.35) * np.cos(a * 0.75), -0.02 + 0.3 * np.sin(a) * (1 - 0.12 * q) + 0.025 * np.sin(q * 7 + i)) for q in np.linspace(0, 1, 6)]
        pts = [(x + s * 0.06 * q, y, z) for (x, y, z), q in zip(pts, np.linspace(0, 1, 6))]
        m.add(tube(pts, [0.035, 0.042, 0.042, 0.03], 5, 9), 'trim', 'brain', True)
# bands of the glass dome: ribs only, so that the brain is seen
for turn in (0, 60, 120):
    pts = [(0.37 * np.cos(q) * np.cos(np.radians(turn)), 1.76 + 0.5 * np.sin(q), 0.37 * np.cos(q) * np.sin(np.radians(turn)) - 0.01) for q in np.linspace(0, np.pi, 11)]
    m.add(tube(pts, [0.016, 0.016], 5, 16), 'glass', 'head', True)
m.add(ellipsoid((0, 2.27, -0.01), (0.07, 0.05, 0.07), seg=10, rings=6), 'gold', 'head', True)
cone(m, (0, 2.28, -0.01), (0, 2.46, -0.01), 0.035, 'crystal', 'head', sides=5)
m.add(ring(0.56, 0.018, (0, 1.9, -0.05), (16, 0, 12), 28, 5), 'crystal', 'halo', True)
for a in (0.4, 2.4, 4.6):
    p = np.array([0.56 * np.cos(a), 0, 0.56 * np.sin(a)])
    from body import rot
    m.add(ellipsoid(rot(16, 0, 12) @ p + [0, 1.9, -0.05], (0.05, 0.05, 0.05), seg=8, rings=6), 'eye', 'halo', True)
# the collar, the belt, bracers and a cape that hovers with it
for s, k in ((1, 'l'), (-1, 'r')):
    m.add(tube([(0.08 * s, 1.1, 0.16), (0.24 * s, 1.24, 0.04), (0.26 * s, 1.42, -0.16), (0.1 * s, 1.5, -0.3)], [0.05, 0.11, 0.15, 0.1], 6, 9, 0.3), 'trim', 'chest', True)
    m.add(ellipsoid((0.27 * s, 1.14, 0), (0.13, 0.08, 0.14), (0, 0, -30 * s), 12, 6), 'gold', f'arm.{k}', True)
    m.add(tube([(0.485 * s, 0.875, 0.14), (0.497 * s, 0.887, 0.25)], [0.092, 0.082], 9, 3), 'gold', f'hand.{k}', True)
    for i in range(3):
        m.add(tube([(0.505 * s + (i - 1) * 0.045, 0.905, 0.39), (0.505 * s + (i - 1) * 0.055, 0.93, 0.46), (0.505 * s + (i - 1) * 0.05, 0.985, 0.49)], [0.026, 0.024, 0.017], 5, 4), 'skin', f'hand.{k}', True)
    m.add(tube([(0.44 * s, 0.92, 0.32), (0.4 * s, 0.98, 0.36)], [0.027, 0.018], 5, 3), 'skin', f'hand.{k}', True)
    # a crystal over each palm
    p = np.array([0.51 * s, 1.08, 0.4])
    m.add(tube([p - [0, 0.085, 0], p, p + [0, 0.1, 0]], [0.004, 0.055, 0], 6, 3), 'crystal', f'hand.{k}')
m.add(ring(0.205, 0.03, (0, 0.76, 0), (0, 0, 0), 16, 5), 'gold', 'hips', True)
m.add(ellipsoid((0, 0.98, 0.2), (0.055, 0.075, 0.03), seg=8, rings=5), 'crystal', 'chest')
n = 7
v = []
for q, (w, y, z) in enumerate(((0.2, 1.2, -0.17), (0.3, 0.9, -0.3), (0.38, 0.6, -0.4), (0.42, 0.34, -0.42))):
    for i in range(n):
        x = 2 * i / (n - 1) - 1
        v.append((w * x, y - (0.1 * (i % 2) if q == 3 else 0), z + 0.12 * x * x + 0.03 * np.cos(i * np.pi)))
f = [(r * n + i, r * n + n + i, r * n + n + i + 1, r * n + i + 1) for r in range(3) for i in range(n - 1)]
k0 = len(v)
v += [(x, y, z + 0.02) for x, y, z in v]
f = f + [tuple(k0 + x for x in a[::-1]) for a in f]
edge = [i for i in range(n)] + [r * n + n - 1 for r in range(1, 4)] + [3 * n + i for i in range(n - 2, -1, -1)] + [r * n for r in (2, 1)]
f += [(a, b, b + k0, a + k0) for a, b in zip(edge, edge[1:] + edge[:1])]
m.add((np.array(v), f), 'trim', lambda p: {'chest': 1.0} if p[1] > 0.85 else {'hips': 1.0}, True, sheet=True)
# crystals that circle below, one of them just over the ground
for i in range(6):
    a = 2 * np.pi * i / 6
    y = 0.22 + 0.16 * (i % 2)
    p = np.array([0.72 * np.sin(a), y, 0.72 * np.cos(a)])
    m.add(tube([p - [0, 0.17, 0], p, p + [0, 0.12, 0]], [0.004, 0.065, 0], 5, 3), 'crystal' if i % 2 else 'trim', 'orbit')


# ---------- moves ----------
def spin(t, turns=1.0):
    return {'orbit': (0, 360 * turns * t, 0), 'orbit@': (0, 0.03 * wave(t), 0), 'halo': (4 * wave(t), 360 * turns * t, 4 * wave(t, 0.25))}


def idle(t):
    b, late = wave(t), wave(t, -0.18)
    pulse = 0.012 * max(0, wave(t * 3))
    return {'hips@': (0, 0.06 + 0.05 * b, 0), 'hips': (3 * late, 0, 0), 'chest': (-2 * late, 4 * wave(t, 0.2), 0), 'head': (2 * b, 7 * wave(t, 0.1), 3 * wave(t, 0.35)), 'brain@': (0, pulse, 0), **both('arm', 5 * b, 0, 5 * late), **both('hand', 5 * late, 0, 0), **both('leg', 2 * b, 0, 0), **spin(t)}


def attack(t):
    # Hands to its temples (to 0.38), then both thrown forward.
    k = lambda *p: float(keys(t, *p))
    think, out = k((0, 0), (0.3, 1), (0.38, 1), (0.46, 0), (1, 0)), k((0, 0), (0.38, 0), (0.46, 1), (0.68, 1), (1, 0))
    buzz = 0.012 * wave(t * 12) * think
    return {'hips@': (buzz, 0.06 + 0.12 * think, -0.06 * think + 0.08 * out), 'hips': (-6 * think + 12 * out, 0, 0), 'chest': (-6 * think + 8 * out, 0, 0), 'head': (10 * think - 14 * out, 0, 0), 'brain@': (0, 0.03 * think + buzz, 0),
            **both('arm', -78 * think - 62 * out, 0, 18 * think + 2 * out), **both('hand', -62 * think + 44 * out, -30 * think, 0), **both('leg', 4 * out, 0, 0), **spin(t, 1.0)}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips@': (0, 0.06 - 0.05 * k, -0.12 * k), 'hips': (-14 * k, 0, 6 * k), 'chest': (-8 * k, 10 * k, 0), 'head': (-12 * k, 14 * k, 12 * k), 'brain@': (0, 0.03 * k, 0), **both('arm', -24 * k, 0, 26 * k), **both('leg', -10 * k, 0, 0), 'halo': (20 * k, 0, 20 * k)}


def defend(t):
    b = wave(t)
    return {'hips@': (0, 0.02 + 0.02 * b, 0), 'hips': (6, 0, 0), 'chest': (6 + b, 0, 0), 'head': (8, 0, 0), **both('arm', -52 + 2 * b, -14, 0), **both('hand', -52, -34, 0), **spin(t)}


m.clip('idle', 4.0, idle, loop=True)
m.clip('attack', 1.25, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 3.0, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/psychic.glb', triangles=1900)
