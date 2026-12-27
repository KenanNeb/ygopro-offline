"""Our own beast: a stocky four-legged one with a mane of spikes, sabre fangs and a tufted tail. It
gallops to its target and pounces.

    python beast.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, claws, cone, ellipsoid, eyes, keys, tube, wave

m = Monster('beast', {
    'fur': ('#6a3d18', '#e2a04c'), 'belly': ('#a8814e', '#fff0cc'), 'mane': ('#3c1712', '#b04a26'), 'horn': ('#6b5b48', '#f6ead0'),
    'eye': ('#2f9a4a', '#c8ff8a'), 'dark': ('#140c0a', '#3a2620'), 'mouth': ('#5c0f1d', '#c4485a'), 'white': ('#cfc8bd', '#ffffff'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.92, -0.42), (0, 0.95, -0.1))
m.bone('chest', 'hips', (0, 0.98, 0.02), (0, 1.05, 0.4))
m.bone('neck', 'chest', (0, 1.2, 0.4), (0, 1.42, 0.55))
m.bone('head', 'neck', (0, 1.46, 0.58), (0, 1.5, 0.95))
m.bone('jaw', 'head', (0, 1.36, 0.72), (0, 1.28, 1.1))
tail = [(0, 1.0, -0.72), (0, 1.1, -1.0), (0.04, 1.36, -1.2), (0.06, 1.62, -1.16)]
for i in range(3):
    m.bone(f'tail{i + 1}', f'tail{i}' if i else 'hips', tail[i], tail[i + 1])
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'arm.{k}', 'chest', (0.28 * s, 0.92, 0.34), (0.3 * s, 0.55, 0.36))
    m.bone(f'hand.{k}', f'arm.{k}', (0.31 * s, 0.46, 0.34), (0.32 * s, 0.08, 0.42))
    m.bone(f'leg.{k}', 'hips', (0.26 * s, 0.86, -0.5), (0.3 * s, 0.5, -0.42))
    m.bone(f'foot.{k}', f'leg.{k}', (0.3 * s, 0.44, -0.6), (0.31 * s, 0.08, -0.48))
    m.bone(f'ear.{k}', 'head', (0.26 * s, 1.74, 0.6), (0.36 * s, 1.95, 0.55))

m.skin(ellipsoid((0, 0.96, -0.42), (0.34, 0.33, 0.4)), 'fur', 'hips')
m.skin(ellipsoid((0, 1.0, 0.2), (0.39, 0.4, 0.46)), 'fur', 'chest', 'hips')
m.skin(tube([(0, 1.08, 0.36), (0, 1.32, 0.52), (0, 1.48, 0.62)], [0.32, 0.29, 0.27], n=7), 'fur', 'chest', 'neck', 'head')
m.skin(ellipsoid((0, 1.54, 0.72), (0.35, 0.31, 0.31)), 'fur', 'head')
m.skin(ellipsoid((0, 1.44, 0.98), (0.21, 0.14, 0.23)), 'belly', 'head')     # muzzle
m.skin(ellipsoid((0, 1.6, 0.94), (0.13, 0.1, 0.18)), 'fur', 'head')
m.skin(ellipsoid((0, 0.82, 0.08), (0.27, 0.24, 0.5)), 'belly', 'chest', 'hips')
m.skin(tube(tail, [0.11, 0.07, 0.055, 0.05], n=12), 'fur', 'tail1', 'tail2', 'tail3')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(ellipsoid((0.14 * s, 1.72, 0.92), (0.14, 0.06, 0.1), (12, 0, 16 * s)), 'fur', 'head')
    m.skin(ellipsoid((0.27 * s, 0.86, 0.34), (0.17, 0.27, 0.2)), 'fur', f'arm.{k}')
    m.skin(tube([(0.3 * s, 0.7, 0.36), (0.31 * s, 0.42, 0.33), (0.32 * s, 0.12, 0.38)], [0.15, 0.115, 0.12], n=8), 'fur', f'arm.{k}', f'hand.{k}')
    m.skin(ellipsoid((0.32 * s, 0.1, 0.46), (0.155, 0.1, 0.2)), 'fur', f'hand.{k}')
    m.skin(ellipsoid((0.26 * s, 0.76, -0.5), (0.18, 0.28, 0.26)), 'fur', f'leg.{k}')
    m.skin(tube([(0.28 * s, 0.62, -0.48), (0.3 * s, 0.42, -0.62), (0.31 * s, 0.12, -0.54)], [0.17, 0.1, 0.105], n=8), 'fur', f'leg.{k}', f'foot.{k}')
    m.skin(ellipsoid((0.31 * s, 0.09, -0.44), (0.14, 0.09, 0.2)), 'fur', f'foot.{k}')

eyes(m, (0.175, 1.63, 0.985), (0.075, 0.066, 0.05), (-6, 22, 14), pupil=(0.28, 0.85))
m.add(ellipsoid((0, 1.535, 1.2), (0.075, 0.05, 0.045), seg=10, rings=6), 'dark', 'head', True)
# the jaw with the fangs; the sabres hang from above
m.add(ellipsoid((0, 1.33, 0.94), (0.165, 0.06, 0.22), (6, 0, 0), 12, 6), 'belly', 'jaw', True)
m.add(ellipsoid((0, 1.362, 0.95), (0.135, 0.04, 0.19), (6, 0, 0), 10, 5), 'mouth', 'jaw', True)
for s in (1, -1):
    cone(m, (0.125 * s, 1.4, 1.1), (0.135 * s, 1.12, 1.1), 0.042, 'white', 'head', (0, 0, 0.035))
    cone(m, (0.07 * s, 1.34, 1.12), (0.075 * s, 1.44, 1.13), 0.024, 'white', 'jaw')
    for z in (1.0, 0.92):
        cone(m, (0.15 * s, 1.37, z), (0.155 * s, 1.28, z), 0.022, 'white', 'head')
# the mane: rings of spikes round the neck, swept back, longest on top
for ring_, (cy, cz, rx, ry, long, n, bone) in enumerate(((1.52, 0.56, 0.33, 0.33, 0.34, 13, 'head'), (1.36, 0.4, 0.36, 0.37, 0.42, 13, 'neck'), (1.16, 0.2, 0.34, 0.37, 0.4, 11, 'chest'))):
    for i in range(n):
        a = np.radians(-128 + 256 * i / (n - 1)) + 0.12 * (ring_ % 2)
        out = np.array([np.sin(a), np.cos(a), 0])
        l = long * (0.72 + 0.5 * max(0, np.cos(a))) * (1 + 0.12 * (-1) ** i)
        p = np.array([rx * np.sin(a), cy + ry * np.cos(a), cz]) - out * 0.06
        cone(m, p, p + out * l * 0.72 + [0, 0, -l * 0.75], 0.12, 'mane', bone, out * l * 0.14, 5, 4, 0.6)
for z, y, l in ((-0.1, 1.31, 0.24), (-0.32, 1.27, 0.2), (-0.54, 1.22, 0.17)):    # down the back
    cone(m, (0, y - 0.05, z), (0, y + l * 0.7, z - l), 0.085, 'mane', 'hips', (0, 0.05, 0), 5, 4, 0.5)
for i in range(6):   # the tail's tuft
    a = i * np.pi / 3
    d = np.array([np.sin(a) * 0.13, 0.26, np.cos(a) * 0.13])
    cone(m, np.array(tail[3]) - [0, 0.08, 0], np.array(tail[3]) + d, 0.085, 'mane', 'tail3', d * [0.5, 0, 0.5], 5, 4)
for s, k in ((1, 'l'), (-1, 'r')):
    cone(m, (0.25 * s, 1.72, 0.64), (0.4 * s, 2.04, 0.56), 0.11, 'fur', f'ear.{k}', (0.02 * s, 0.03, 0), 7, 5, 0.55, True)
    cone(m, (0.262 * s, 1.75, 0.69), (0.385 * s, 1.97, 0.6), 0.065, 'belly', f'ear.{k}', (0.02 * s, 0.03, 0.02), 6, 4, 0.5, True)
    claws(m, (0.32, 0.075, 0.6), s, f'hand.{k}', 0.1, 0.15, 0.046)
    claws(m, (0.31, 0.07, -0.3), s, f'foot.{k}', 0.09, 0.13)
    for y, z in ((0.98, 0.36), (0.8, 0.3)):   # tufts at the elbows
        cone(m, (0.38 * s, y - 0.1, z - 0.06), (0.5 * s, y - 0.16, z - 0.3), 0.075, 'mane', f'arm.{k}', (0.03 * s, 0, 0), 5, 4, 0.5)


# ---------- moves ----------
def sway(t, much=1.0):
    return {f'tail{i + 1}': (4 * wave(t, 0.2), much * (10 + 5 * i) * wave(t, -0.13 * i), 0) for i in range(3)}


def idle(t):
    b, late = wave(t), wave(t, -0.15)
    return {'chest': (1.5 * b, 0, 0), 'neck': (-2 * late, 0, 0), 'head': (2 * late, 7 * wave(t, 0.25), 0), 'jaw': (3 + 3 * b, 0, 0), 'hips@': (0, 0.012 * b, 0),
            **both('arm', -1.5 * b, 0, 0), **both('ear', 0, 0, -6 * max(0, wave(t * 2, 0.3))), **sway(t)}


def run(t):
    # A gallop: the back bends, front and back legs reach out and gather.
    a, c = wave(t), wave(t, 0.25)
    return {'root@': (0, 0.1 * max(0, c), 0), 'hips': (-7 * a, 0, 0), 'chest': (13 * a, 0, 0), 'neck': (10, 0, 0), 'head': (-14 - 6 * a, 0, 0), 'jaw': (14, 0, 0),
            'arm.l': (-8 - 46 * a, 0, 0), 'arm.r': (-8 - 46 * wave(t, -0.09), 0, 0), 'hand.l': (14 + 26 * c, 0, 0), 'hand.r': (14 + 26 * wave(t, 0.16), 0, 0),
            'leg.l': (6 + 42 * a, 0, 0), 'leg.r': (6 + 42 * wave(t, -0.09), 0, 0), 'foot.l': (8 - 24 * c, 0, 0), 'foot.r': (8 - 24 * wave(t, 0.16), 0, 0),
            **both('ear', -30, 0, 0), 'tail1': (24 + 10 * a, 0, 0), 'tail2': (-10, 0, 0)}


def attack(t):
    # Crouches (to 0.3), springs up on its hind legs and comes down with both paws and the fangs.
    k = lambda *p: float(keys(t, *p))
    down, up = k((0, 0), (0.24, 1), (0.36, 0), (1, 0)), k((0, 0), (0.24, 0), (0.38, 1), (0.5, 0), (1, 0))
    hit_ = k((0, 0), (0.38, 0), (0.48, 1), (0.68, 1), (1, 0))
    return {'root@': (0, 0.16 * up, 0.2 * k((0, 0), (0.24, -0.5), (0.46, 1), (0.7, 1), (1, 0))), 'hips@': (0, -0.12 * down, -0.05 * down), 'hips': (-44 * up + 3 * hit_, 0, 0),
            'chest': (8 * down - 12 * up + 3 * hit_, 0, 0), 'neck': (6 * up + 14 * hit_, 0, 0), 'head': (-10 * down + 22 * up - 4 * hit_, 0, 16 * hit_ * wave(t * 4) * 0.5), 'jaw': (6 + 30 * max(up, k((0, 0), (0.4, 1), (0.5, 0.25), (0.62, 0.8), (0.75, 0.1), (1, 0))), 0, 0),
            'arm.l': (-28 * down - 58 * up - 26 * hit_, 0, 14 * up), 'arm.r': (-28 * down - 70 * up - 26 * hit_, 0, -14 * up), **both('hand', 34 * down - 34 * up + 20 * hit_, 0, 0),
            **both('leg', -26 * down + 36 * up - 6 * hit_, 0, 0), **both('foot', 32 * down + 6 * up, 0, 0), **both('ear', -24 * max(up, hit_), 0, 0), 'tail1': (-20 * up + 12 * hit_, 0, 0), 'tail2': (0, 14 * wave(t * 2), 0)}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips@': (0, -0.05 * k, -0.12 * k), 'hips': (-6 * k, 0, 0), 'chest': (-6 * k, 8 * k, 0), 'neck': (-12 * k, 12 * k, 0), 'head': (-8 * k, 14 * k, 14 * k), 'jaw': (3 + 24 * k, 0, 0),
            **both('arm', -14 * k, 0, 8 * k), **both('leg', 12 * k, 0, 0), **both('ear', -34 * k, 0, 0), 'tail1': (30 * k, 0, 0)}


def defend(t):
    # Low on its front legs with the mane up.
    b = wave(t)
    return {'hips@': (0, -0.02 + 0.006 * b, 0), 'hips': (7, 0, 0), 'chest': (4 + b, 0, 0), 'neck': (6, 0, 0), 'head': (-20 - b, 0, 0), 'jaw': (14 + 3 * b, 0, 0),
            **both('arm', -50, 0, 8), **both('hand', 40, 0, 0), **both('leg', -26, 0, 0), **both('foot', 20, 0, 0), **both('ear', -34, 0, 0), 'tail1': (-22, 0, 0), 'tail2': (0, 12 * b, 0), 'tail3': (0, 14 * b, 0)}


m.clip('idle', 2.6, idle, loop=True)
m.clip('run', 0.55, run, loop=True)
m.clip('attack', 1.2, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 2.4, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/beast.glb', triangles=2600)
