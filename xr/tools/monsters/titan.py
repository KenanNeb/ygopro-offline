"""Our own divine monster: a giant of white stone and gold, a crowned face of light, four wings of
rays and a sun turning behind it. It calls the light down from its raised hand.

    python titan.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, box, cone, ellipsoid, feather, keys, lathe, ring, tube, wave

m = Monster('titan', {
    'stone': ('#7a7468', '#fbf4e4'), 'gold': ('#8a5a12', '#ffdc6a'), 'light': ('#ffc23a', '#fffce0'), 'blue': ('#1a3a8a', '#6aa8ff'), 'dark': ('#2a2018', '#6a5640'), 'ray': ('#f0a01a', '#fff3b0'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.86, 0), (0, 1.0, 0))
m.bone('chest', 'hips', (0, 1.14, 0), (0, 1.55, 0))
m.bone('head', 'chest', (0, 1.8, 0.03), (0, 2.1, 0.08))
m.bone('sun', 'chest', (0, 1.72, -0.36))
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'leg.{k}', 'hips', (0.19 * s, 0.82, 0), (0.22 * s, 0.48, 0.02))
    m.bone(f'foot.{k}', f'leg.{k}', (0.23 * s, 0.44, 0.01), (0.24 * s, 0.08, 0.14))
    m.bone(f'arm.{k}', 'chest', (0.42 * s, 1.62, 0), (0.6 * s, 1.28, 0.02))
    m.bone(f'hand.{k}', f'arm.{k}', (0.61 * s, 1.24, 0.03), (0.66 * s, 0.88, 0.14))
    m.bone(f'wing.{k}', 'chest', (0.14 * s, 1.6, -0.24), (0.9 * s, 2.0, -0.4))
    m.bone(f'low.{k}', 'chest', (0.14 * s, 1.46, -0.24), (0.8 * s, 1.1, -0.4))
m.bone('palm', 'hand.r', (-0.67, 0.84, 0.18))

m.skin(ellipsoid((0, 0.92, 0), (0.27, 0.19, 0.2)), 'stone', 'hips')
m.skin(tube([(0, 0.94, 0), (0, 1.16, 0), (0, 1.4, 0)], [0.21, 0.2, 0.28], 12, 8), 'stone', 'hips', 'chest')
m.skin(ellipsoid((0, 1.52, 0), (0.37, 0.27, 0.25)), 'stone', 'chest')
m.skin(tube([(0, 1.62, 0), (0, 1.9, 0.04)], [0.14, 0.13], n=5), 'stone', 'chest', 'head')
m.skin(ellipsoid((0, 2.03, 0.07), (0.2, 0.24, 0.21)), 'stone', 'head')
m.skin(ellipsoid((0, 1.9, 0.14), (0.12, 0.1, 0.12)), 'stone', 'head')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(ellipsoid((0.16 * s, 1.56, 0.14), (0.18, 0.14, 0.13)), 'stone', 'chest')
    m.skin(tube([(0.17 * s, 0.86, 0), (0.22 * s, 0.6, 0.03), (0.23 * s, 0.42, 0.01), (0.24 * s, 0.12, 0.0)], [0.17, 0.155, 0.115, 0.1], n=11), 'stone', 'hips', f'leg.{k}', f'foot.{k}')
    m.skin(ellipsoid((0.245 * s, 0.08, 0.1), (0.115, 0.08, 0.2)), 'stone', f'foot.{k}')
    m.skin(tube([(0.36 * s, 1.62, 0), (0.54 * s, 1.44, 0), (0.61 * s, 1.24, 0.03), (0.66 * s, 0.98, 0.1)], [0.15, 0.14, 0.11, 0.095], n=11), 'stone', 'chest', f'arm.{k}', f'hand.{k}')
    m.skin(ellipsoid((0.67 * s, 0.88, 0.14), (0.1, 0.12, 0.1)), 'stone', f'hand.{k}')

# the face: calm, eyes of light, a gold beard-guard and a crown of rays
for s in (1, -1):
    m.add(ellipsoid((0.08 * s, 2.045, 0.262), (0.05, 0.02, 0.025), (0, 14 * s, 8 * s), 9, 5), 'light', 'head', True)
    m.add(tube([(0.02 * s, 2.085, 0.285), (0.1 * s, 2.105, 0.26), (0.17 * s, 2.08, 0.2)], [0.014, 0.018, 0.006], 5, 5), 'gold', 'head', True)
    m.add(box((0.195 * s, 1.98, 0.06), (0.05, 0.3, 0.18), (0, 0, -4 * s), 0.02), 'gold', 'head')
m.add(tube([(0, 2.07, 0.27), (0, 1.99, 0.305), (0, 1.965, 0.29)], [0.02, 0.032, 0.03], 6, 4), 'stone', 'head', True)
m.add(box((0, 1.905, 0.262), (0.085, 0.014, 0.02), (0, 0, 0)), 'dark', 'head')
m.add(tube([(0, 1.85, 0.25), (0, 1.76, 0.28), (0, 1.66, 0.29)], [0.055, 0.045, 0.02], 4, 4), 'gold', 'head')
m.add(ring(0.212, 0.04, (0, 2.17, 0.06), (-8, 0, 0), 18, 5), 'gold', 'head', True)
for i in range(9):
    a = np.radians(-100 + 25 * i)
    p = np.array([0.21 * np.sin(a), 2.18 + 0.03 * np.cos(a), 0.06 + 0.21 * np.cos(a)])
    l = 0.3 if i == 4 else (0.2 if i % 2 == 0 else 0.13)
    m.add(tube([p, p + [0.05 * np.sin(a), l * 0.5, 0.05 * np.cos(a)], p + [0.09 * np.sin(a), l, 0.08 * np.cos(a)]], [0.034, 0.03, 0], 4, 4), 'gold' if i % 2 == 0 else 'ray', 'head')
m.add(ellipsoid((0, 2.2, 0.275), (0.04, 0.05, 0.025), seg=8, rings=6), 'blue', 'head', True)

# the armour: a wide collar, a chest piece, a belt with a long front cloth, greaves and bracers
for r, y, slot in ((0.4, 1.63, 'gold'), (0.33, 1.68, 'blue'), (0.26, 1.72, 'gold')):
    m.add(lathe([(r, -0.03), (r + 0.015, 0), (r - 0.07, 0.05), (r - 0.09, 0.02)], (0, y, 0.0), (8, 0, 0), 20, loop=True), slot, 'chest', True)
m.add(ellipsoid((0, 1.42, 0.25), (0.1, 0.1, 0.045), seg=14, rings=7), 'gold', 'chest', True)
m.add(ellipsoid((0, 1.42, 0.28), (0.062, 0.062, 0.035), seg=12, rings=6), 'light', 'chest', True)
for i in range(8):
    a = i * np.pi / 4
    cone(m, (0.095 * np.cos(a), 1.42 + 0.095 * np.sin(a), 0.255), (0.17 * np.cos(a), 1.42 + 0.17 * np.sin(a), 0.24), 0.022, 'gold', 'chest', sides=4, n=3)
m.add(ring(0.262, 0.048, (0, 0.98, 0), (0, 0, 0), 20, 6), 'gold', 'hips', True)
m.add(ellipsoid((0, 0.98, 0.265), (0.07, 0.06, 0.03), seg=10, rings=6), 'blue', 'hips', True)
for z, slot, w in ((0.24, 'blue', 0.2), (-0.23, 'blue', 0.26)):
    m.add(box((0, 0.68, z), (w, 0.56, 0.025), (0, 0, 0), 0.008, 0.8), slot, 'hips')
    m.add(box((0, 0.42, z), (w * 1.02, 0.05, 0.035), (0, 0, 0), 0.008), 'gold', 'hips')
for i in range(8):   # a skirt of gold plates
    a = np.radians(36 + 36 * i + (36 if i >= 4 else 0))
    d = np.array([np.sin(a), 0, np.cos(a)])
    m.add(box(d * 0.27 + [0, 0.83, 0], (0.13, 0.26, 0.03), (-10 * np.cos(a), np.degrees(a), 10 * np.sin(a) * 0), 0.012, 1.2), 'gold' if i % 2 else 'stone', 'hips')
for s, k in ((1, 'l'), (-1, 'r')):
    m.add(ellipsoid((0.43 * s, 1.7, 0.0), (0.2, 0.13, 0.2), (0, 0, -26 * s), 14, 7), 'gold', f'arm.{k}', True)
    cone(m, (0.47 * s, 1.78, 0.0), (0.64 * s, 2.0, -0.02), 0.055, 'gold', f'arm.{k}', (0.01 * s, -0.02, 0), 5, 4)
    m.add(tube([(0.625 * s, 1.18, 0.045), (0.655 * s, 1.0, 0.095)], [0.135, 0.12], 12, 3), 'gold', f'hand.{k}', True)
    m.add(ellipsoid((0.665 * s, 1.09, 0.185), (0.05, 0.065, 0.025), (-14, 0, 0), 8, 5), 'blue', f'hand.{k}', True)
    m.add(tube([(0.23 * s, 0.4, 0.015), (0.24 * s, 0.16, 0.005)], [0.145, 0.125], 12, 3), 'gold', f'foot.{k}', True)
    m.add(ellipsoid((0.232 * s, 0.45, 0.1), (0.09, 0.09, 0.06), seg=10, rings=6), 'gold', f'foot.{k}', True)
    for i in range(3):
        m.add(tube([(0.67 * s + (i - 1) * 0.055, 0.8, 0.17), (0.67 * s + (i - 1) * 0.06, 0.72, 0.2), (0.665 * s + (i - 1) * 0.055, 0.67, 0.17)], [0.035, 0.033, 0.024], 6, 4), 'stone', f'hand.{k}', True)
    m.add(tube([(0.6 * s, 0.86, 0.2), (0.57 * s, 0.78, 0.25)], [0.035, 0.024], 6, 3), 'stone', f'hand.{k}', True)
    # wings of rays
    root = np.array([0.14 * s, 1.6, -0.26])
    for i in range(7):
        a = np.radians(70 - 14 * i)
        l = 0.92 - 0.05 * abs(i - 2)
        feather(m, root + [0.05 * s, 0, 0], root + [np.cos(a) * l * s, np.sin(a) * l, -0.16], 0.075, 'ray' if i % 2 else 'stone', f'wing.{k}', 0, 0.2, 4, 5)
    root = np.array([0.14 * s, 1.44, -0.26])
    for i in range(5):
        a = np.radians(-22 - 14 * i)
        l = 0.76 - 0.04 * abs(i - 1)
        feather(m, root + [0.05 * s, 0, 0], root + [np.cos(a) * l * s, np.sin(a) * l, -0.14], 0.065, 'gold' if i % 2 else 'stone', f'low.{k}', 0, 0.2, 4, 5)
# the sun behind its shoulders
c = np.array([0, 1.86, -0.4])
m.add(ring(0.4, 0.035, c, (90, 0, 0), 28, 6), 'gold', 'sun', True)
m.add(ring(0.31, 0.02, c, (90, 0, 0), 24, 5), 'light', 'sun', True)
for i in range(12):
    a = i * np.pi / 6
    d = np.array([np.sin(a), np.cos(a), 0])
    cone(m, c + d * 0.42, c + d * (0.62 if i % 2 == 0 else 0.54), 0.045, 'light' if i % 2 == 0 else 'gold', 'sun', sides=4, n=3)


# ---------- moves ----------
def idle(t):
    b, late = wave(t), wave(t, -0.15)
    return {'hips@': (0, 0.008 * b, 0), 'hips': (1, 0, 0), 'chest': (2 * b, 3 * wave(t, 0.2), 0), 'head': (-2 * late, 6 * wave(t, 0.15), 0), 'sun': (0, 0, 30 * t), **both('arm', 3 * b, 0, 6 + 3 * late), **both('hand', -14 + 3 * late, 0, 0),
            **both('wing', 0, 6 * b, 5 * late), **both('low', 0, 5 * late, -4 * b), **both('leg', 0, 0, 3), **both('foot', 0, 0, -3)}


def attack(t):
    # Raises the right hand to the sun (to 0.4), brings the light down towards its target.
    k = lambda *p: float(keys(t, *p))
    up, out = k((0, 0), (0.34, 1), (0.4, 1), (0.48, 0), (1, 0)), k((0, 0), (0.4, 0), (0.48, 1), (0.72, 1), (1, 0))
    return {'hips@': (0, 0, -0.04 * up + 0.08 * out), 'hips': (-4 * up + 6 * out, 0, 0), 'chest': (-8 * up + 10 * out, -14 * up + 16 * out, 0), 'head': (-10 * up - 4 * out, 8 * up - 10 * out, 0), 'sun': (0, 0, 30 * t + 120 * k((0, 0), (0.4, 0.7), (1, 1)) * 0.5),
            'arm.r': (-168 * up - 84 * out, 0, -6 + 14 * up), 'hand.r': (-14 + 6 * up - 6 * out, 0, 0), 'arm.l': (-14 * up + 18 * out, 0, 6 + 16 * up), 'hand.l': (-14 - 20 * up, 0, 0),
            **both('wing', 0, -22 * up + 20 * out, 16 * up - 12 * out), **both('low', 0, -20 * up + 18 * out, -14 * up + 8 * out), 'leg.l': (-14 * out, 0, 3), 'leg.r': (12 * out, 0, -3), 'foot.l': (12 * out, 0, -3), 'foot.r': (4 * out, 0, 3)}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips@': (0, 0, -0.07 * k), 'hips': (-5 * k, 0, 0), 'chest': (-10 * k, 10 * k, 0), 'head': (-8 * k, 12 * k, 8 * k), 'sun': (0, 0, -20 * k), **both('arm', -14 * k, 0, 6 + 14 * k), **both('hand', -14 - 10 * k, 0, 0), **both('wing', 0, 20 * k, -12 * k), **both('low', 0, 16 * k, 8 * k), **both('leg', 8 * k, 0, 3), **both('foot', 0, 0, -3)}


def defend(t):
    # The wings closed in front of it, arms crossed behind them.
    b = wave(t)
    return {'hips@': (0, -0.02 + 0.006 * b, 0), 'hips': (3, 0, 0), 'chest': (5 + b, 0, 0), 'head': (4, 0, 0), 'sun': (0, 0, 30 * t), **both('arm', -40, -16, 0), **both('hand', -72, -44, 0), **both('wing', 0, -76 + 3 * b, -8), **both('low', 0, -72 + 3 * b, 8), **both('leg', -8, 0, 4), **both('foot', 10, 0, -4)}


m.clip('idle', 4.0, idle, loop=True)
m.clip('attack', 1.5, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 3.0, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/titan.glb', triangles=1900)
