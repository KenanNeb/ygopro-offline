"""Our own winged beast: a war eagle on two strong legs, with a crest and three rows of feathers in
each wing. It flies at its target with its talons first.

    python bird.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, claws, cone, ellipsoid, eyes, feather, keys, tube, wave

m = Monster('bird', {
    'body': ('#2c4a6e', '#7fb4e0'), 'belly': ('#a8a08c', '#fffaf0'), 'wing': ('#1d3454', '#5a92c8'), 'tip': ('#8a5a14', '#ffd05e'), 'beak': ('#a8641a', '#ffc24a'),
    'horn': ('#3a332c', '#a89a86'), 'eye': ('#e0641a', '#ffe07a'), 'dark': ('#10141c', '#333c4c'), 'mouth': ('#5c0f1d', '#c4485a'), 'white': ('#cfc8bd', '#ffffff'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.8, -0.06), (0, 0.95, 0))
m.bone('chest', 'hips', (0, 1.05, 0.02), (0, 1.35, 0.1))
m.bone('neck', 'chest', (0, 1.5, 0.12), (0, 1.7, 0.16))
m.bone('head', 'neck', (0, 1.76, 0.18), (0, 1.9, 0.4))
m.bone('jaw', 'head', (0, 1.78, 0.4), (0, 1.74, 0.66))
m.bone('tail', 'hips', (0, 0.76, -0.36), (0, 0.5, -0.9))
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'leg.{k}', 'hips', (0.22 * s, 0.74, 0.0), (0.26 * s, 0.45, 0.06))
    m.bone(f'foot.{k}', f'leg.{k}', (0.27 * s, 0.36, -0.02), (0.28 * s, 0.06, 0.14))
    m.bone(f'wing.{k}', 'chest', (0.32 * s, 1.4, -0.04), (0.8 * s, 1.62, -0.2))
    m.bone(f'fan.{k}', f'wing.{k}', (0.82 * s, 1.62, -0.2), (1.35 * s, 1.5, -0.28))

m.skin(ellipsoid((0, 0.92, -0.04), (0.35, 0.36, 0.38), (18, 0, 0)), 'body', 'hips', 'chest')
m.skin(ellipsoid((0, 1.24, 0.08), (0.4, 0.4, 0.38), (12, 0, 0)), 'body', 'chest', 'hips')
m.skin(ellipsoid((0, 1.12, 0.25), (0.29, 0.42, 0.29), (10, 0, 0)), 'belly', 'chest', 'hips')
m.skin(tube([(0, 1.4, 0.1), (0, 1.62, 0.14), (0, 1.82, 0.2)], [0.3, 0.23, 0.25], n=7), 'belly', 'chest', 'neck', 'head')
m.skin(ellipsoid((0, 1.92, 0.22), (0.31, 0.29, 0.31)), 'belly', 'head')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(ellipsoid((0.15 * s, 2.05, 0.4), (0.14, 0.05, 0.1), (14, 0, 22 * s)), 'belly', 'head')        # brow
    m.skin(ellipsoid((0.23 * s, 0.68, 0.02), (0.18, 0.24, 0.2)), 'body', f'leg.{k}', 'hips')
    m.skin(tube([(0.32 * s, 1.38, -0.02), (0.58 * s, 1.56, -0.12), (0.82 * s, 1.62, -0.2)], [0.14, 0.1, 0.07], n=7), 'body', f'wing.{k}', 'chest')

eyes(m, (0.185, 1.95, 0.45), (0.075, 0.075, 0.055), (0, 34, 12), pupil=(0.45, 0.55))
# the hooked beak
m.add(tube([(0, 1.9, 0.42), (0, 1.91, 0.6), (0, 1.84, 0.76), (0, 1.7, 0.8)], [0.15, 0.115, 0.065, 0], 8, 9), 'beak', 'head', True)
m.add(tube([(0, 1.79, 0.42), (0, 1.77, 0.56), (0, 1.755, 0.68)], [0.09, 0.07, 0], 7, 5), 'beak', 'jaw', True)
m.add(ellipsoid((0, 1.815, 0.52), (0.07, 0.025, 0.11), seg=8, rings=5), 'mouth', 'jaw', True)
for s in (1, -1):
    m.add(ellipsoid((0.066 * s, 1.955, 0.6), (0.016, 0.014, 0.026), (0, 20 * s, 0), 6, 4), 'dark', 'head')
# crest, ruff and tail
for i, (x, l, up) in enumerate(((0, 0.5, 0.36), (0.09, 0.44, 0.28), (-0.09, 0.44, 0.28), (0.16, 0.36, 0.16), (-0.16, 0.36, 0.16))):
    feather(m, (x, 2.14 - abs(x) * 0.6, 0.12), (x * 2.4, 2.14 + up, 0.12 - l), 0.075, 'tip' if i < 3 else 'wing', 'head', -0.05, 0.3)
for i in range(11):
    a = np.radians(-150 + 30 * i)
    p = np.array([0.24 * np.sin(a), 1.62, 0.14 + 0.22 * np.cos(a)])
    d = np.array([np.sin(a), 0, np.cos(a)])
    feather(m, p, p + d * 0.16 + [0, -0.24, 0], 0.085, 'belly', 'neck', -0.02, 0.35, 5, 4)
for i in range(7):
    a = np.radians((i - 3) * 13)
    b = np.array([0.85 * np.sin(a), 0.36 + 0.05 * abs(i - 3), -0.38 - 0.72 * np.cos(a)])
    feather(m, (0.05 * (i - 3), 0.78, -0.32), b, 0.1, 'wing' if i % 2 else 'body', 'tail', -0.03, 0.16, 4, 5)
    m.add(ellipsoid(b + [0, 0.012, 0.03] - np.array([np.sin(a), 0, -np.cos(a)]) * 0.1, (0.055, 0.025, 0.075), (18, np.degrees(-a), 0), 6, 4), 'tip', 'tail', True)
for s, k in ((1, 'l'), (-1, 'r')):
    # legs: a scaly shank, three toes and one behind
    m.add(tube([(0.25 * s, 0.56, 0.02), (0.27 * s, 0.34, -0.03), (0.28 * s, 0.09, 0.02)], [0.085, 0.055, 0.06], 7, 6), 'beak', f'foot.{k}', True)
    for i in range(3):
        a = np.radians((i - 1) * 32)
        d = np.array([np.sin(a), 0, np.cos(a)])
        at = np.array([0.28 * s, 0.055, 0.02])
        m.add(tube([at, at + d * 0.14 + [0, 0.03, 0], at + d * 0.26], [0.055, 0.05, 0.042], 6, 4), 'beak', f'foot.{k}', True)
        cone(m, at + d * 0.24 + [0, 0.012, 0], at + d * 0.4 + [0, -0.045, 0], 0.04, 'horn', f'foot.{k}', (0, 0.045, 0))
    cone(m, (0.28 * s, 0.06, 0.0), (0.28 * s, 0.01, -0.24), 0.05, 'horn', f'foot.{k}', (0, 0.05, 0))
    for i in range(5):  # trousers
        a = np.radians(-100 + 50 * i)
        p = np.array([0.24 * s + 0.12 * np.sin(a), 0.6, 0.02 + 0.13 * np.cos(a)])
        feather(m, p, p + [0.05 * np.sin(a), -0.22, 0.05 * np.cos(a)], 0.075, 'body', f'leg.{k}', 0, 0.4, 5, 3)
    # wings: long feathers from the hand, shorter ones along the arm, two rows of covers
    wrist, elbow, sh = np.array([0.84, 1.63, -0.2]), np.array([0.58, 1.56, -0.13]), np.array([0.34, 1.42, -0.04])
    f = np.array([s, 1, 1])
    for i in range(7):
        a = np.radians(24 - 19 * i)
        l = 0.86 - 0.035 * i
        b = wrist + [np.cos(a) * l, np.sin(a) * l, -0.1 - 0.012 * i]
        feather(m, (wrist - [0.02, 0.01 * i, 0.012 * i]) * f, b * f, 0.085, 'wing', f'fan.{k}', 0, 0.16, 4, 5)
        m.add(ellipsoid((wrist + (b - wrist) * 0.86 + [0, 0, 0.012]) * f, (0.075, 0.048, 0.018), (0, 0, np.degrees(a) * s), 6, 4), 'tip', f'fan.{k}', True)
    for i in range(6):
        p = sh + (wrist - sh) * (0.12 + 0.15 * i)
        feather(m, p * f, (p + [0.12 + 0.03 * i, -0.62 + 0.012 * i, -0.1]) * f, 0.09, 'wing', f'wing.{k}', 0, 0.16, 4, 4)
    for i in range(8):
        p = sh + (wrist - sh) * (0.08 + 0.13 * i) + [0, 0.02, 0.035]
        feather(m, p * f, (p + [0.08 + 0.05 * i, -0.33 + 0.022 * i, 0.0]) * f, 0.075, 'body', f'wing.{k}', 0, 0.2, 4, 4)


# ---------- moves: the wings are spread in the file ----------
def fold(k, late=0.0):
    return {**both('wing', 0, 34 * k, -34 * k + 3 * late), **both('fan', 0, 40 * k, -52 * k + 4 * late)}


def idle(t):
    b, late = wave(t), wave(t, -0.15)
    look = float(keys(t, (0, 0), (0.2, 0), (0.28, 1), (0.5, 1), (0.6, -0.8), (0.8, -0.8), (0.9, 0), (1, 0)))
    return {'hips@': (0, 0.01 * b, 0), 'chest': (2 * b, 0, 0), 'neck': (-2 * late, 0, 0), 'head': (2 * late, 20 * look, 7 * look), 'jaw': (2, 0, 0), 'tail': (4 * late, 5 * wave(t, 0.3), 0), **fold(0.62 + 0.05 * b, late)}


def run(t):
    # In the air, body level, two wing beats.
    a, late = wave(t), wave(t, -0.18)
    return {'root@': (0, 0.42 - 0.08 * a, 0), 'hips': (48, 0, 0), 'chest': (8, 0, 0), 'neck': (-26, 0, 0), 'head': (-28, 0, 0), 'jaw': (12, 0, 0), 'tail': (-40 + 6 * late, 0, 0),
            **both('wing', -20, 6, 42 * a), **both('fan', 0, 8, 34 * late), **both('leg', 34, 0, 0), **both('foot', 26, 0, 0)}


def attack(t):
    # Rises with the wings up (to 0.32), stamps down on the target with both feet, pecks.
    k = lambda *p: float(keys(t, *p))
    up, down = k((0, 0), (0.3, 1), (0.44, 0.35), (0.62, 0.2), (1, 0)), k((0, 0), (0.3, 0), (0.42, 1), (0.6, 0.7), (1, 0))
    peck = k((0, 0), (0.55, 0), (0.66, 1), (0.8, 0), (1, 0))
    return {'root@': (0, 0.5 * up, 0.14 * down), 'hips': (10 * up - 34 * down + 26 * peck, 0, 0), 'chest': (-8 * up + 10 * down, 0, 0), 'neck': (-14 * up + 24 * down + 22 * peck, 0, 0), 'head': (10 * down + 8 * peck, 0, 0),
            'jaw': (4 + 24 * k((0, 0), (0.25, 1), (0.6, 0.8), (0.67, 0), (1, 0)), 0, 0), 'tail': (-20 * down, 0, 0), **both('leg', -62 * down + 14 * up, 0, 6 * down), **both('foot', 30 * down + 16 * up, 0, 0),
            **both('wing', 0, k((0, 21), (0.3, -10), (0.44, 26), (0.6, 4), (1, 21)), k((0, -21), (0.3, 46), (0.44, -26), (0.6, 16), (1, -21))), **both('fan', 0, k((0, 25), (0.3, 0), (0.44, 20), (0.6, 4), (1, 25)), k((0, -32), (0.3, 24), (0.44, -20), (0.6, 8), (1, -32)))}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips@': (0, 0, -0.12 * k), 'hips': (-14 * k, 8 * k, 0), 'chest': (-8 * k, 0, 0), 'neck': (-10 * k, 0, 0), 'head': (-10 * k, 16 * k, 12 * k), 'jaw': (2 + 26 * k, 0, 0), 'tail': (18 * k, 0, 0),
            **both('wing', 0, 21 - 24 * k, -21 + 40 * k), **both('fan', 0, 25 - 20 * k, -32 + 40 * k), **both('leg', 10 * k, 0, 0)}


def defend(t):
    # Both wings closed in front, the head looking over them.
    b = wave(t)
    return {'hips@': (0, -0.05 + 0.006 * b, 0), 'hips': (6, 0, 0), 'chest': (4 + b, 0, 0), 'neck': (-4, 0, 0), 'head': (4 - b, 0, 0), 'jaw': (2, 0, 0), 'tail': (8, 0, 0),
            **both('wing', 0, -84 + 2 * b, -20), **both('fan', 0, -34 + 2 * b, -38), **both('leg', -10, 0, 0), **both('foot', 10, 0, 0)}


m.clip('idle', 3.2, idle, loop=True)
m.clip('run', 0.5, run, loop=True)
m.clip('attack', 1.25, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 2.4, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/bird.glb', triangles=1700)
