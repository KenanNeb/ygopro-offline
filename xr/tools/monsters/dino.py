"""Our own dinosaur: a big-headed hunter on two legs with plates along its back, horns over its eyes
and a club at the end of its tail. It charges and bites.

    python dino.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, claws, cone, ellipsoid, eyes, keys, stone, tube, wave

m = Monster('dino', {
    'skin': ('#4a4a1c', '#a8b04e'), 'belly': ('#8a7a4a', '#f2e6b4'), 'stripe': ('#2e3414', '#6a7a34'), 'plate': ('#8a3a1a', '#f0884a'), 'horn': ('#5a4a38', '#f0e0c0'),
    'eye': ('#e8641a', '#ffe06a'), 'dark': ('#14100a', '#3c3222'), 'mouth': ('#5c0f1d', '#c4485a'), 'white': ('#cfc8bd', '#ffffff'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.9, -0.12), (0, 1.0, 0.1))
m.bone('chest', 'hips', (0, 1.05, 0.12), (0, 1.25, 0.4))
m.bone('neck', 'chest', (0, 1.32, 0.38), (0, 1.55, 0.5))
m.bone('head', 'neck', (0, 1.62, 0.5), (0, 1.7, 1.0))
m.bone('jaw', 'head', (0, 1.52, 0.58), (0, 1.42, 1.05))
tail = [(0, 0.95, -0.38), (0, 0.92, -0.78), (0.03, 0.98, -1.14), (0.06, 1.14, -1.42)]
for i in range(3):
    m.bone(f'tail{i + 1}', f'tail{i}' if i else 'hips', tail[i], tail[i + 1])
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'arm.{k}', 'chest', (0.27 * s, 1.1, 0.42), (0.34 * s, 0.94, 0.56))
    m.bone(f'hand.{k}', f'arm.{k}', (0.34 * s, 0.93, 0.56), (0.31 * s, 0.88, 0.74))
    m.bone(f'leg.{k}', 'hips', (0.26 * s, 0.86, -0.1), (0.34 * s, 0.56, 0.08))
    m.bone(f'shin.{k}', f'leg.{k}', (0.34 * s, 0.52, 0.08), (0.34 * s, 0.24, -0.18))
    m.bone(f'foot.{k}', f'shin.{k}', (0.34 * s, 0.2, -0.18), (0.36 * s, 0.07, 0.12))

m.skin(ellipsoid((0, 0.96, -0.14), (0.37, 0.37, 0.42)), 'skin', 'hips', 'chest')
m.skin(ellipsoid((0, 1.12, 0.22), (0.35, 0.35, 0.36)), 'skin', 'chest', 'hips')
m.skin(ellipsoid((0, 0.96, 0.18), (0.27, 0.3, 0.34)), 'belly', 'chest', 'hips')
m.skin(tube([(0, 1.18, 0.3), (0, 1.42, 0.46), (0, 1.64, 0.54)], [0.28, 0.24, 0.24], n=7), 'skin', 'chest', 'neck', 'head')
m.skin(ellipsoid((0, 1.74, 0.58), (0.31, 0.27, 0.32)), 'skin', 'head')
m.skin(ellipsoid((0, 1.69, 0.9), (0.24, 0.16, 0.32)), 'skin', 'head')
m.skin(ellipsoid((0, 1.76, 1.08), (0.17, 0.1, 0.13)), 'skin', 'head')
m.skin(tube([(0, 1.0, -0.2)] + tail, [0.34, 0.27, 0.19, 0.12, 0.08], n=18), 'skin', 'hips', 'tail1', 'tail2', 'tail3')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(ellipsoid((0.17 * s, 1.92, 0.74), (0.12, 0.07, 0.17), (8, 0, -12 * s)), 'skin', 'head')
    m.skin(ellipsoid((0.3 * s, 0.76, -0.04), (0.2, 0.32, 0.29), (-20, 0, 0)), 'skin', f'leg.{k}')
    m.skin(tube([(0.33 * s, 0.6, 0.06), (0.34 * s, 0.4, -0.06), (0.34 * s, 0.2, -0.18)], [0.17, 0.12, 0.085], n=7), 'skin', f'leg.{k}', f'shin.{k}')
    m.skin(tube([(0.34 * s, 0.24, -0.18), (0.35 * s, 0.1, -0.04), (0.36 * s, 0.08, 0.14)], [0.09, 0.1, 0.12], n=7), 'skin', f'foot.{k}')
    m.skin(tube([(0.24 * s, 1.14, 0.4), (0.35 * s, 0.97, 0.5), (0.33 * s, 0.9, 0.7)], [0.1, 0.075, 0.065], n=8), 'skin', f'arm.{k}', f'hand.{k}')
m.plates([(0.86, 1.0, 0.18, 0.2), (0.98, 1.12, 0.2, 0.19), (1.1, 1.24, 0.18, 0.15), (1.22, 1.36, 0.14, 0.12)], 'belly', 0.018)

eyes(m, (0.235, 1.81, 0.82), (0.07, 0.075, 0.06), (0, 52, 8), pupil=(0.3, 0.8))
m.add(ellipsoid((0, 1.51, 0.84), (0.2, 0.075, 0.33), (6, 0, 0), 14, 7), 'belly', 'jaw', True)
m.add(ellipsoid((0, 1.555, 0.85), (0.165, 0.045, 0.28), (6, 0, 0), 12, 5), 'mouth', 'jaw', True)
for s in (1, -1):
    for i, z in enumerate((0.72, 0.83, 0.94, 1.04, 1.12)):
        x = (0.205, 0.215, 0.195, 0.155, 0.095)[i]
        cone(m, (x * s, 1.64, z), (x * s * 1.02, 1.5 + 0.01 * (i % 2), z + 0.01), 0.034, 'white', 'head', sides=5, n=3)
        cone(m, (x * s * 0.88, 1.52, z - 0.04), (x * s * 0.92, 1.62, z - 0.03), 0.028, 'white', 'jaw', sides=5, n=3)
    m.add(ellipsoid((0.075 * s, 1.82, 1.17), (0.026, 0.018, 0.018), seg=7, rings=4), 'dark', 'head')
    cone(m, (0.18 * s, 1.94, 0.68), (0.27 * s, 2.24, 0.78), 0.075, 'horn', 'head', (0.03 * s, 0.02, -0.04), 7, 6)
cone(m, (0, 1.84, 1.02), (0, 2.06, 1.13), 0.07, 'horn', 'head', (0, 0.01, -0.02), 7, 5)
# plates in two rows down the back, stripes on the flanks, a club on the tail
line = [(1.88, 0.4, 0.2, 'head'), (1.66, 0.3, 0.24, 'neck'), (1.48, 0.14, 0.3, 'chest'), (1.36, -0.12, 0.34, 'hips'), (1.24, -0.4, 0.3, 'hips'), (1.12, -0.68, 0.24, 'tail1'), (1.1, -0.96, 0.18, 'tail2')]
for i, (y, z, l, b) in enumerate(line):
    x = 0.07 * (-1) ** i
    m.add(tube([(x, y - 0.12, z), (x * 1.5, y + l * 0.45, z - 0.05), (x * 1.7, y + l, z - 0.14)], [l * 0.4, l * 0.44, 0], 6, 5, 0.3), 'plate', b)
for s in (1, -1):
    for y, z, l, b in ((1.24, 0.12, 0.2, 'chest'), (1.12, -0.1, 0.22, 'hips'), (1.08, -0.34, 0.2, 'hips')):
        m.add(ellipsoid((0.31 * s * (1 if z > -0.3 else 0.86), y, z), (0.06, l * 0.75, 0.055), (0, 0, 24 * s), 8, 6), 'stripe', b, True)
m.add(stone((0.075, 1.24, -1.5), (0.17, 0.15, 0.18), 5, (20, 0, 0), 8, 6), 'horn', 'tail3')
for d in ((1, 0.2, 0), (-1, 0.2, 0), (0, 1, 0.1), (0.1, -0.1, -1)):
    d = np.array(d, float)
    cone(m, np.array([0.075, 1.24, -1.5]) + d * 0.1, np.array([0.075, 1.24, -1.5]) + d * 0.32, 0.07, 'horn', 'tail3', sides=5, n=3)
for s, k in ((1, 'l'), (-1, 'r')):
    claws(m, (0.36, 0.06, 0.2), s, f'foot.{k}', 0.1, 0.17, 0.05)
    cone(m, (0.34 * s, 0.1, -0.14), (0.34 * s, 0.02, -0.3), 0.045, 'horn', f'foot.{k}', sides=5, n=3)
    for dx in (-0.04, 0.04):
        cone(m, (0.325 * s + dx, 0.9, 0.73), (0.32 * s + dx * 1.3, 0.81, 0.84), 0.034, 'horn', f'hand.{k}', (0, 0.03, 0), 5, 4)


# ---------- moves ----------
def tails(t, much=1.0):
    return {f'tail{i + 1}': (3 * wave(t, 0.1), much * (8 + 4 * i) * wave(t, -0.13 * i), 0) for i in range(3)}


def idle(t):
    b, late = wave(t), wave(t, -0.15)
    return {'hips@': (0, 0.012 * b, 0), 'hips': (2 * b, 0, 0), 'chest': (-2 * late, 0, 0), 'neck': (-2 * b, 4 * wave(t, 0.2), 0), 'head': (3 * late, 8 * wave(t, 0.15), 3 * wave(t, 0.4)), 'jaw': (4 + 4 * b, 0, 0), **both('arm', 5 * late, 0, 0), **both('hand', 8 * wave(t * 2), 0, 0),
            **both('leg', -2 * b, 0, 0), **tails(t)}


def run(t):
    a, c = wave(t), wave(t, 0.25)
    return {'root@': (0, 0.07 * abs(a), 0), 'hips': (10, 0, 3 * a), 'chest': (4, -5 * a, 0), 'neck': (6, 0, 0), 'head': (-18, 4 * a, 0), 'jaw': (16, 0, 0), **both('arm', 14, 0, 0), 'leg.l': (-14 - 36 * a, 0, 0), 'leg.r': (-14 + 36 * a, 0, 0),
            'shin.l': (6 + 26 * c, 0, 0), 'shin.r': (6 - 26 * c, 0, 0), 'foot.l': (8 - 20 * c, 0, 0), 'foot.r': (8 + 20 * c, 0, 0), 'tail1': (10, 10 * a, 0), 'tail2': (0, 10 * a, 0), 'tail3': (0, 10 * a, 0)}


def attack(t):
    # Draws its head back with the jaws open (to 0.34), snaps, shakes what it holds.
    k = lambda *p: float(keys(t, *p))
    back, bite = k((0, 0), (0.32, 1), (0.42, 0), (1, 0)), k((0, 0), (0.34, 0), (0.44, 1), (0.75, 0.9), (1, 0))
    shake = wave(t * 5) * k((0, 0), (0.46, 0), (0.52, 1), (0.7, 1), (0.8, 0), (1, 0))
    return {'hips@': (0, -0.07 * back - 0.05 * bite, -0.1 * back + 0.12 * bite), 'hips': (-14 * back + 14 * bite, 0, 0), 'chest': (-6 * back + 8 * bite, 8 * shake, 0), 'neck': (-18 * back + 16 * bite, 8 * shake, 0), 'head': (20 * back - 14 * bite, 12 * shake, 14 * shake),
            'jaw': (4 + k((0, 0), (0.3, 36), (0.38, 38), (0.45, 0), (0.78, 2), (1, 0)), 0, 0), **both('arm', -20 * back + 12 * bite, 0, 0), **both('leg', -10 * back - 20 * bite, 0, 0), **both('shin', 14 * back + 14 * bite, 0, 0), **both('foot', 8 * back - 6 * bite, 0, 0),
            'tail1': (10 * back - 14 * bite, 10 * shake, 0), 'tail2': (0, 12 * wave(t), 0), 'tail3': (0, 14 * wave(t, -0.1), 0)}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips@': (0, 0, -0.1 * k), 'hips': (-10 * k, 0, 0), 'chest': (-8 * k, 8 * k, 0), 'neck': (-10 * k, 10 * k, 0), 'head': (-8 * k, 14 * k, 14 * k), 'jaw': (4 + 26 * k, 0, 0), **both('arm', -26 * k, 0, 0), **both('leg', 8 * k, 0, 0), 'tail1': (14 * k, 14 * k, 0)}


def defend(t):
    # Turned aside: the armoured tail comes round to the front.
    b = wave(t)
    return {'hips@': (0, -0.06 + 0.006 * b, 0), 'hips': (4, 34, 0), 'chest': (4 + b, -8, 0), 'neck': (6, -14, 0), 'head': (-4 - b, -18, 0), 'jaw': (6 + 3 * b, 0, 0), **both('arm', 8, 0, 0), **both('leg', -16, 0, 0), **both('shin', 20, 0, 0), **both('foot', -4, 0, 0),
            'tail1': (0, 40, 0), 'tail2': (0, 46, 0), 'tail3': (-10, 44 + 6 * b, 0)}


m.clip('idle', 2.8, idle, loop=True)
m.clip('run', 0.6, run, loop=True)
m.clip('attack', 1.3, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 2.6, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/dino.glb', triangles=2700)
