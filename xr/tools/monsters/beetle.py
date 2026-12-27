"""Our own insect: half beetle and half mantis, four legs under a round shell, the front raised with
two blades for arms and a forked horn. It scuttles to its target and cuts with both blades.

    python beetle.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, cone, ellipsoid, eyes, keys, tube, wave

m = Monster('beetle', {
    'shell': ('#164a2a', '#58c46a'), 'body': ('#1c2430', '#59687e'), 'belly': ('#6e6a34', '#e6dfa0'), 'horn': ('#5a3a14', '#f0b84a'), 'blade': ('#7a8a94', '#f2fbff'),
    'wing': ('#5fa8b8', '#d8fbff'), 'eye': ('#b81f2e', '#ff8a6a'), 'dark': ('#120c10', '#33262e'), 'white': ('#cfc8bd', '#ffffff'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.62, -0.2), (0, 0.62, -0.7))
m.bone('chest', 'hips', (0, 0.76, 0.08), (0, 1.3, 0.22))
m.bone('head', 'chest', (0, 1.42, 0.24), (0, 1.62, 0.42))
m.bone('tail', 'hips', (0, 0.62, -0.5), (0, 0.66, -1.0))
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'arm.{k}', 'chest', (0.26 * s, 1.24, 0.22), (0.56 * s, 1.1, 0.42))
    m.bone(f'hand.{k}', f'arm.{k}', (0.58 * s, 1.1, 0.44), (0.52 * s, 1.5, 0.75))
    m.bone(f'shell.{k}', 'hips', (0.08 * s, 0.96, -0.16), (0.3 * s, 0.8, -0.9))
    m.bone(f'wing.{k}', 'hips', (0.1 * s, 0.9, -0.2), (0.3 * s, 0.8, -1.0))
    m.bone(f'feeler.{k}', 'head', (0.12 * s, 1.84, 0.36), (0.4 * s, 2.2, 0.5))
    for i, z in enumerate((0.02, -0.5)):
        m.bone(f'leg{i + 1}.{k}', 'hips', (0.28 * s, 0.56, z), (0.66 * s, 0.72, z + (0.16 if i == 0 else -0.12)))
        m.bone(f'foot{i + 1}.{k}', f'leg{i + 1}.{k}', (0.68 * s, 0.72, z + (0.17 if i == 0 else -0.13)), (0.86 * s, 0.05, z + (0.3 if i == 0 else -0.3)))

m.skin(ellipsoid((0, 0.62, -0.48), (0.38, 0.3, 0.52)), 'belly', 'hips', 'tail')
m.skin(tube([(0, 0.6, -0.1), (0, 0.78, 0.1), (0, 1.06, 0.2), (0, 1.34, 0.22)], [0.27, 0.25, 0.27, 0.23], n=9), 'body', 'hips', 'chest')
m.skin(ellipsoid((0, 1.2, 0.2), (0.31, 0.24, 0.23)), 'body', 'chest')
m.skin(ellipsoid((0, 1.62, 0.34), (0.3, 0.23, 0.26)), 'body', 'head')
m.skin(ellipsoid((0, 1.52, 0.5), (0.17, 0.12, 0.13)), 'body', 'head')
m.skin(tube([(0, 1.3, 0.2), (0, 1.56, 0.3)], [0.13, 0.14], n=5), 'body', 'chest', 'head')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(tube([(0.22 * s, 1.24, 0.22), (0.42 * s, 1.1, 0.32), (0.58 * s, 1.1, 0.44)], [0.12, 0.085, 0.08], n=7), 'body', f'arm.{k}', 'chest')
m.plates([(0.74, 0.9, 0.16, 0.16), (0.88, 1.04, 0.18, 0.18), (1.02, 1.18, 0.19, 0.18), (1.16, 1.3, 0.17, 0.14)], 'belly', 0.02)

# a shield over the shoulders, the two halves of the shell and thin wings below them
m.add(ellipsoid((0, 1.3, 0.04), (0.37, 0.3, 0.17), (-24, 0, 0), 16, 9), 'shell', 'chest', True)
m.add(ellipsoid((0, 1.0, -0.1), (0.3, 0.17, 0.2), (-10, 0, 0), 14, 7), 'body', 'hips', True)
for s, k in ((1, 'l'), (-1, 'r')):
    v, f = ellipsoid((0, 0, 0), (0.43, 0.4, 0.68), (0, 0, 0), 20, 12)
    v[:, 0] = np.maximum(v[:, 0], 0.012)          # half an egg
    v = v * [s, 1, 1] + [0, 0.66, -0.5]
    m.add((v, f), 'shell', f'shell.{k}', True)
    for x, y, z, r in ((0.27, 0.98, -0.32, 0.075), (0.34, 0.84, -0.64, 0.085), (0.2, 0.96, -0.82, 0.06)):   # spots
        m.add(ellipsoid((x * s, y, z), (r, 0.05, r * 1.25), (-14 if z < -0.7 else 0, 0, -38 * s), 10, 5), 'horn', f'shell.{k}', True)
    n = 8
    v, f = [(0.08 * s, 0.86, -0.18)], []
    for i in range(n + 1):
        a = i / n
        v.append(((0.06 + 0.32 * np.sin(a * np.pi) ** 0.8 + 0.04 * a) * s, 0.84 + 0.02 * i / n, -0.2 - 0.98 * np.sin(a * np.pi / 2) * (1 - 0.25 * a)))
    f = [(0, i + 1, i + 2) if s > 0 else (0, i + 2, i + 1) for i in range(n)]
    m.add((np.array(v), f), 'wing', f'wing.{k}', True, sheet=True)
eyes(m, (0.2, 1.68, 0.47), (0.1, 0.12, 0.085), (-6, 40, -14), pupil=(0.26, 0.42))
# the forked horn, the small horns and the jaws
m.add(tube([(0, 1.78, 0.4), (0, 2.02, 0.56), (0, 2.24, 0.82)], [0.12, 0.085, 0.07], 8, 8), 'horn', 'head', True)
for s, k in ((1, 'l'), (-1, 'r')):
    m.add(tube([(0, 2.2, 0.78), (0.14 * s, 2.34, 0.9), (0.18 * s, 2.52, 0.92)], [0.065, 0.055, 0], 7, 6), 'horn', 'head', True)
    m.add(tube([(0.06 * s, 1.44, 0.54), (0.14 * s, 1.36, 0.68), (0.03 * s, 1.31, 0.78)], [0.045, 0.036, 0], 6, 6), 'horn', 'head')
    m.add(tube([(0.12 * s, 1.82, 0.36), (0.26 * s, 2.06, 0.38), (0.48 * s, 2.16, 0.5)], [0.022, 0.017, 0.014], 5, 7), 'dark', f'feeler.{k}')
    m.add(ellipsoid((0.5 * s, 2.165, 0.51), (0.045, 0.03, 0.03), seg=7, rings=5), 'horn', f'feeler.{k}', True)
    # arms: a raised forearm with a saw-toothed blade that hangs from it
    a, b = np.array([0.58 * s, 1.08, 0.44]), np.array([0.55 * s, 1.56, 0.66])
    m.add(tube([a, (a + b) / 2 + [0.03 * s, 0, -0.03], b], [0.085, 0.1, 0.06], 7, 6), 'shell', f'hand.{k}', True)
    m.add(tube([b + [0, -0.04, -0.02], b + [-0.01 * s, 0.05, 0.2], b + [-0.03 * s, -0.22, 0.42], b + [-0.05 * s, -0.56, 0.42]], [0.055, 0.1, 0.085, 0], 6, 10, 0.3), 'blade', f'hand.{k}', True)
    for i in range(4):
        p = a + (b - a) * (0.25 + 0.2 * i)
        cone(m, p + [0, 0, 0.05], p + [-0.01 * s, -0.03, 0.19], 0.03, 'horn', f'hand.{k}', sides=5, n=3)
    cone(m, a + [0.02 * s, 0, -0.04], a + [0.06 * s, -0.1, -0.22], 0.055, 'horn', f'hand.{k}', sides=6)
    for i, z in enumerate((0.02, -0.5)):
        d = 1 if i == 0 else -1
        hip, knee, foot = np.array([0.24 * s, 0.56, z]), np.array([0.68 * s, 0.8, z + 0.17 * d]), np.array([0.88 * s, 0.02, z + 0.32 * d])
        m.add(tube([hip, (hip + knee) / 2 + [0, 0.05, 0], knee], [0.1, 0.09, 0.065], 7, 6), 'body', f'leg{i + 1}.{k}', True)
        m.add(tube([knee + [-0.01 * s, 0.03, 0], (knee + foot) / 2 + [0.04 * s, 0.06, 0], foot], [0.075, 0.06, 0.012], 6, 7), 'shell', f'foot{i + 1}.{k}', True)
        cone(m, knee + [0, 0.02, 0], knee + [0.06 * s, 0.2, 0.02 * d], 0.045, 'horn', f'foot{i + 1}.{k}', sides=5)
        for q in (0.45, 0.65):
            p = knee + (foot - knee) * q
            cone(m, p, p + [0.13 * s, -0.02, 0.03 * d], 0.028, 'horn', f'foot{i + 1}.{k}', sides=5, n=3)


# ---------- moves ----------
def legs(f1, f2, side=0.0):
    return {'leg1.l': (0, -f1, side), 'leg1.r': (0, -f2, side), 'leg2.l': (0, -f2, side), 'leg2.r': (0, -f1, side)}


def idle(t):
    b, late = wave(t), wave(t, -0.15)
    buzz = max(0, wave(t, 0.3)) ** 6
    return {'hips@': (0, 0.012 * b, 0), 'chest': (2 * b, 0, 0), 'head': (3 * late, 8 * wave(t, 0.2), 5 * wave(t, 0.4)), 'arm.l': (0, 0, 3 * b), 'arm.r': (0, 0, -3 * late), 'hand.l': (6 * late, 0, 0), 'hand.r': (6 * b, 0, 0),
            **both('feeler', 8 * wave(t, 0.1), 0, 8 * wave(t, 0.35)), **both('shell', 5 * buzz, 5 * buzz * 2, 12 * buzz), **both('wing', 0, 14 * buzz, 0), 'tail': (3 * b, 0, 0)}


def run(t):
    a = wave(t)
    return {'root@': (0, 0.03 * abs(a), 0), 'hips': (4, 3 * a, 0), 'chest': (16, -4 * a, 0), 'head': (-14, 0, 0), **both('arm', 14, 0, 6), **both('hand', 18, 0, 0), **both('feeler', -34, 0, 6 * wave(t * 2)),
            'leg1.l': (0, -26 * a, 14 * max(0, wave(t, 0.25))), 'leg1.r': (0, -26 * a, -14 * max(0, wave(t, 0.75))), 'leg2.l': (0, 26 * a, 14 * max(0, wave(t, 0.75))), 'leg2.r': (0, 26 * a, -14 * max(0, wave(t, 0.25))),
            **both('shell', 6, 16, 26), **both('wing', 0, 34 + 14 * wave(t * 2), 0)}


def attack(t):
    # Rears with open shell and arms wide (to 0.32), snaps both blades together, stabs once more.
    k = lambda *p: float(keys(t, *p))
    up, cut = k((0, 0), (0.3, 1), (0.42, 0), (1, 0)), k((0, 0), (0.3, 0), (0.43, 1), (0.55, 0.4), (0.66, 1), (0.8, 0.6), (1, 0))
    return {'root@': (0, 0.05 * up, 0.1 * cut), 'hips': (-14 * up + 3 * cut, 0, 0), 'chest': (-12 * up + 24 * cut, 0, 0), 'head': (4 * up - 18 * cut, 0, 0),
            **both('arm', -34 * up - 10 * cut, 34 * up - 30 * cut, 30 * up - 10 * cut), **both('hand', -30 * up + 46 * cut, 10 * up - 18 * cut, 0), **both('feeler', -20 * cut, 0, 14 * up),
            **both('shell', 6 * up, 30 * up, 40 * up), **both('wing', 0, 40 * up + 10 * up * wave(t * 12), 0), 'leg1.l': (-10 * up, 10 * up, 12 * up), 'leg1.r': (-10 * up, -10 * up, -12 * up), 'leg2.l': (10 * up, 0, 0), 'leg2.r': (10 * up, 0, 0)}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips@': (0, -0.05 * k, -0.12 * k), 'hips': (-6 * k, 0, 0), 'chest': (-20 * k, 10 * k, 0), 'head': (-12 * k, 14 * k, 12 * k), **both('arm', -14 * k, 16 * k, 20 * k), **both('hand', -10 * k, 0, 0), **both('feeler', 26 * k, 0, -14 * k), **both('shell', 0, 10 * k, 14 * k)}


def defend(t):
    # Down on the ground behind crossed blades.
    b = wave(t)
    return {'hips@': (0, -0.1 + 0.006 * b, 0), 'chest': (16 + b, 0, 0), 'head': (4 - b, 0, 0), **both('arm', -8, -30, 8), **both('hand', 16, -34, 0), **both('feeler', -24, 0, 5 * b), **both('leg1', 0, 0, 9), **both('leg2', 0, 0, 9)}


m.clip('idle', 2.8, idle, loop=True)
m.clip('run', 0.42, run, loop=True)
m.clip('attack', 1.25, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 2.4, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/beetle.glb', triangles=1500)
