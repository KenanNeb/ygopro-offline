"""Our own reptile: a hooded cobra warrior, a man's chest and arms on a snake's body, with a bronze
collar and bracers. It slides to its target and strikes with its fangs and claws.

    python lizard.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, cone, curve, ellipsoid, eyes, keys, ring, tube, wave

m = Monster('lizard', {
    'skin': ('#2c5a1e', '#8cc84a'), 'belly': ('#a08a3a', '#fbeea0'), 'hood': ('#6a1f1a', '#e0683a'), 'gold': ('#7a4a16', '#f2b85a'), 'spot': ('#1a3a16', '#4a8a34'),
    'horn': ('#5a4a38', '#f0e0c0'), 'eye': ('#e8c01a', '#fff6a0'), 'dark': ('#120c08', '#362a20'), 'mouth': ('#5c0f1d', '#d0506a'), 'white': ('#cfc8bd', '#ffffff'),
})

ground = [(0.55, 0.06, -0.98), (0.1, 0.09, -1.0), (-0.42, 0.13, -0.78), (-0.44, 0.17, -0.32), (0.02, 0.2, -0.14), (0.36, 0.21, 0.12), (0.2, 0.22, 0.4), (-0.12, 0.26, 0.3), (-0.06, 0.48, 0.08)]
m.bone('root', None, (0, 0, 0))
m.bone('coil', 'root', (0, 0.2, 0.1), (0, 0.2, -0.3))
m.bone('tail', 'coil', (-0.42, 0.14, -0.66), (0.4, 0.07, -1.0))
m.bone('hips', 'root', (0, 0.42, 0.08), (0, 0.7, 0))
m.bone('chest', 'hips', (0, 0.86, 0), (0, 1.25, 0.02))
m.bone('neck', 'chest', (0, 1.38, 0.0), (0, 1.66, 0.04))
m.bone('head', 'neck', (0, 1.76, 0.08), (0, 1.9, 0.5))
m.bone('jaw', 'head', (0, 1.76, 0.2), (0, 1.68, 0.54))
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'arm.{k}', 'chest', (0.36 * s, 1.24, 0.0), (0.56 * s, 0.94, 0.04))
    m.bone(f'hand.{k}', f'arm.{k}', (0.57 * s, 0.92, 0.05), (0.6 * s, 0.68, 0.3))
    m.bone(f'hood.{k}', 'neck', (0.1 * s, 1.56, -0.02), (0.42 * s, 1.62, -0.04))

m.skin(tube(ground, [0.045, 0.09, 0.13, 0.165, 0.19, 0.205, 0.215, 0.22, 0.22], 12, 40), 'skin', 'tail', 'coil', 'hips')
m.skin(tube([ground[-1], (0, 0.72, 0.0), (0, 0.98, 0.0)], [0.22, 0.22, 0.24], 12, 8), 'skin', 'hips', 'chest')
m.skin(ellipsoid((0, 1.16, 0.01), (0.34, 0.27, 0.23)), 'skin', 'chest')
m.skin(tube([(0, 1.26, 0), (0, 1.5, 0.0), (0, 1.8, 0.1)], [0.2, 0.15, 0.17], n=7), 'skin', 'chest', 'neck', 'head')
m.skin(ellipsoid((0, 1.88, 0.18), (0.24, 0.17, 0.25)), 'skin', 'head')
m.skin(ellipsoid((0, 1.85, 0.4), (0.18, 0.1, 0.2)), 'skin', 'head')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(ellipsoid((0.13 * s, 1.99, 0.32), (0.09, 0.045, 0.14), (10, 0, -20 * s)), 'skin', 'head')
    m.skin(ellipsoid((0.38 * s, 1.24, 0.0), (0.16, 0.15, 0.15)), 'skin', f'arm.{k}', 'chest')
    m.skin(tube([(0.36 * s, 1.22, 0.0), (0.52 * s, 1.02, 0.02), (0.58 * s, 0.9, 0.06), (0.6 * s, 0.7, 0.26)], [0.12, 0.105, 0.09, 0.075], n=10), 'skin', f'arm.{k}', f'hand.{k}')
    m.skin(ellipsoid((0.6 * s, 0.67, 0.32), (0.085, 0.08, 0.1)), 'skin', f'hand.{k}')
m.plates([(0.52, 0.66, 0.16, 0.16), (0.64, 0.78, 0.165, 0.165), (0.76, 0.9, 0.17, 0.17), (0.88, 1.02, 0.18, 0.18), (1.0, 1.14, 0.19, 0.18), (1.12, 1.26, 0.17, 0.13), (1.42, 1.54, 0.1, 0.1), (1.52, 1.64, 0.1, 0.1), (1.62, 1.72, 0.1, 0.09)], 'belly', 0.018)

# the hood: a thick curved sheet on each side of the neck, dark behind, bright in front
for s, k in ((1, 'l'), (-1, 'r')):
    edge = [(0.04, 1.3), (0.2, 1.34), (0.36, 1.46), (0.44, 1.62), (0.42, 1.79), (0.3, 1.94), (0.13, 2.02)]
    for z, slot, grow in ((0.0, 'skin', 1.0), (0.035, 'hood', 0.9)):
        v, f = [], []
        for x, y in edge:
            x, y = x * grow, 1.64 + (y - 1.64) * grow
            for q in (0.0, 0.5, 1.0):   # from the neck to the edge, curling forward
                px, py = x * (0.12 + 0.88 * q), 1.64 + (y - 1.64) * (0.8 + 0.2 * q)
                v.append((px * s, py, -0.09 + 0.17 * q * q * (x / 0.44) + z))
        n = len(v)
        v += [(a, b, c - 0.03) for a, b, c in v]
        for i in range(len(edge) - 1):
            for j in range(2):
                a = i * 3 + j
                quad = (a, a + 3, a + 4, a + 1)
                f.append(quad if s < 0 else quad[::-1])
                f.append(tuple(x + n for x in (quad[::-1] if s < 0 else quad)))
            a = i * 3 + 2
            quad = (a, a + 3, a + 3 + n, a + n)
            f.append(quad if s < 0 else quad[::-1])
        m.add((np.array(v), f), slot, f'hood.{k}', True, sheet=True)
    m.add(ellipsoid((0.25 * s, 1.68, 0.02), (0.075, 0.1, 0.03), (0, -24 * s, 0), 10, 6), 'belly', f'hood.{k}', True)
    m.add(ellipsoid((0.255 * s, 1.68, 0.045), (0.034, 0.055, 0.02), (0, -24 * s, 0), 8, 5), 'dark', f'hood.{k}', True)

eyes(m, (0.165, 1.925, 0.37), (0.055, 0.058, 0.045), (0, 46, 10), pupil=(0.28, 0.9))
m.add(ellipsoid((0, 1.755, 0.36), (0.155, 0.045, 0.21), (6, 0, 0), 12, 6), 'belly', 'jaw', True)
m.add(ellipsoid((0, 1.778, 0.37), (0.125, 0.03, 0.175), (6, 0, 0), 10, 5), 'mouth', 'jaw', True)
m.add(tube([(0, 1.79, 0.46), (0, 1.79, 0.62), (0.05, 1.78, 0.74)], [0.02, 0.016, 0], 5, 5), 'mouth', 'jaw')
m.add(tube([(0, 1.79, 0.6), (-0.05, 1.78, 0.74)], [0.014, 0], 5, 3), 'mouth', 'jaw')
for s, k in ((1, 'l'), (-1, 'r')):
    cone(m, (0.085 * s, 1.81, 0.54), (0.09 * s, 1.65, 0.54), 0.026, 'white', 'head', (0, 0, 0.025), 5, 4)
    m.add(ellipsoid((0.05 * s, 1.9, 0.59), (0.016, 0.012, 0.012), seg=6, rings=4), 'dark', 'head')
    cone(m, (0.16 * s, 2.0, 0.14), (0.24 * s, 2.2, -0.08), 0.045, 'horn', 'head', (0.01 * s, 0.04, 0), 6, 5)
    # bracers, shoulder plates, claws
    m.add(tube([(0.585 * s, 0.86, 0.1), (0.597 * s, 0.74, 0.22)], [0.115, 0.1], 10, 3), 'gold', f'hand.{k}', True)
    m.add(ellipsoid((0.42 * s, 1.33, 0.0), (0.17, 0.1, 0.17), (0, 0, -28 * s), 12, 6), 'gold', f'arm.{k}', True)
    cone(m, (0.48 * s, 1.38, 0), (0.6 * s, 1.56, -0.02), 0.05, 'horn', f'arm.{k}', sides=6, n=4)
    for i in range(3):
        dx = (i - 1) * 0.05
        cone(m, (0.6 * s + dx, 0.64, 0.38), (0.6 * s + dx * 1.4, 0.55, 0.53), 0.032, 'horn', f'hand.{k}', (0, 0.03, 0.01), 5, 4)
    cone(m, (0.53 * s, 0.68, 0.35), (0.46 * s, 0.63, 0.46), 0.03, 'horn', f'hand.{k}', (0, 0.02, 0.01), 5, 4)
# the collar and the spots down its back
m.add(ring(0.215, 0.035, (0, 1.375, 0.01), (8, 0, 0), 18, 6), 'gold', 'chest', True)
m.add(ellipsoid((0, 1.31, 0.22), (0.06, 0.075, 0.03), seg=8, rings=5), 'hood', 'chest')
c = curve(ground, 30)
for i in range(3, 26, 3):
    r = np.interp(i / 29, np.linspace(0, 1, 9), [0.045, 0.09, 0.13, 0.165, 0.19, 0.205, 0.215, 0.22, 0.22])
    m.add(ellipsoid(c[i] + [0, r * 0.72, 0], (r * 0.62, r * 0.34, r * 0.62), seg=9, rings=5), 'spot' if i % 2 else 'hood', 'tail' if i < 10 else 'coil', True)
for i, y in enumerate((0.7, 0.88, 1.06, 1.22)):
    m.add(ellipsoid((0, y, -0.2 - 0.02 * (i > 1)), (0.1, 0.07, 0.04), seg=9, rings=5), 'spot', 'hips' if i < 1 else 'chest', True)
cone(m, (0.5, 0.065, -0.98), (0.86, 0.12, -0.9), 0.06, 'horn', 'tail', (0, 0.02, -0.02), 6, 5)


# ---------- moves ----------
def idle(t):
    b, late = wave(t), wave(t, -0.15)
    return {'hips': (2 * wave(t, 0.1), 0, 4 * b), 'chest': (-2 * late, 4 * wave(t, 0.2), -3 * late), 'neck': (2 * b, 0, -4 * wave(t, -0.25)), 'head': (-2 * b, 8 * wave(t, 0.1), 3 * wave(t, -0.3)), 'jaw': (2 + 3 * late, 0, 0), **both('hood', 0, -8 * late, 0),
            **both('arm', 4 * b, 0, 5 + 3 * late), **both('hand', -14 + 5 * late, 0, 0), 'tail': (0, 9 * wave(t, 0.4), 0)}


def run(t):
    # Slides: the whole body swings from side to side.
    a, c = wave(t), wave(t, 0.25)
    return {'root@': (0.05 * a, 0, 0), 'coil': (0, 12 * a, 0), 'tail': (0, -30 * c, 0), 'hips': (20, 8 * c, -8 * a), 'chest': (6, -8 * c, 8 * a), 'neck': (-8, 0, 4 * c), 'head': (-20, 0, 0), 'jaw': (14, 0, 0), **both('hood', 0, 10, 0), **both('arm', 26, 0, 16), **both('hand', -34, 0, 0)}


def attack(t):
    # Rears up with spread hood and arms (to 0.32), darts forward and bites, rakes with its claws.
    k = lambda *p: float(keys(t, *p))
    up, bite = k((0, 0), (0.32, 1), (0.42, 0), (1, 0)), k((0, 0), (0.33, 0), (0.43, 1), (0.56, 0.7), (0.66, 0.5), (1, 0))
    rake = k((0, 0), (0.36, -1), (0.5, -0.8), (0.6, 1), (0.75, 0.8), (1, 0))
    return {'hips@': (0, 0.06 * up, -0.04 * up + 0.14 * bite), 'hips': (-20 * up + 30 * bite, 0, 0), 'chest': (-12 * up + 16 * bite, 14 * rake * bite, 0), 'neck': (-14 * up + 18 * bite, 0, 0), 'head': (18 * up - 34 * bite, 0, 0), 'jaw': (2 + k((0, 0), (0.3, 30), (0.42, 40), (0.47, 0), (1, 0)), 0, 0),
            **both('hood', 0, -30 * up + 8 * bite, 0), 'arm.l': (-50 * up - 44 * max(0, rake) + 10 * min(0, rake) * -1, 0, 40 * up + 6), 'arm.r': (-50 * up - 44 * max(0, rake), 0, -40 * up - 6), **both('hand', -44 * up + 8 * bite, 0, 0), 'tail': (0, 20 * wave(t), 0)}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips': (-14 * k, 0, 6 * k), 'chest': (-12 * k, 10 * k, 0), 'neck': (-10 * k, 0, 0), 'head': (-8 * k, 14 * k, 12 * k), 'jaw': (2 + 24 * k, 0, 0), **both('hood', 0, 34 * k, 0), **both('arm', -20 * k, 0, 5 + 22 * k), **both('hand', -14 - 14 * k, 0, 0)}


def defend(t):
    # Arms crossed before the chest, the hood wide open.
    b = wave(t)
    return {'hips@': (0, -0.05 + 0.006 * b, 0), 'hips': (10, 0, 0), 'chest': (6 + b, 0, 0), 'neck': (-6, 0, 0), 'head': (-2 - b, 0, 0), 'jaw': (4 + 3 * b, 0, 0), **both('hood', 0, -26 + 3 * b, 0), **both('arm', -34, -10, 8), **both('hand', -58, -62, 0), 'tail': (0, 12 * b, 0)}


m.clip('idle', 3.2, idle, loop=True)
m.clip('run', 0.6, run, loop=True)
m.clip('attack', 1.2, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 2.6, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/lizard.glb', triangles=2500)
