"""Our own Cyberse monster: a knight of light and plates that hovers, with loose hands, a visor for a
face and small cubes of data going round it. It shoots from its right hand.

    python cyber.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, box, cone, ellipsoid, keys, lathe, ring, rot, tube, wave

m = Monster('cyber', {
    'armour': ('#2b3a6e', '#8fa8f0'), 'white': ('#8f98b4', '#ffffff'), 'dark': ('#0c1020', '#2e3854'), 'glow': ('#12c8b8', '#b8fff2'), 'line': ('#d02a9a', '#ffa8e6'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.86, 0), (0, 0.5, 0))
m.bone('chest', 'hips', (0, 1.06, 0), (0, 1.4, 0))
m.bone('head', 'chest', (0, 1.66, 0.04), (0, 1.95, 0.08))
m.bone('orbit', 'root', (0, 1.0, 0))
m.bone('orbit2', 'root', (0, 1.0, 0))
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'arm.{k}', 'chest', (0.46 * s, 1.48, 0), (0.62 * s, 1.2, 0))
    m.bone(f'hand.{k}', f'arm.{k}', (0.7 * s, 1.02, 0.06), (0.72 * s, 0.76, 0.16))
    m.bone(f'fin.{k}', 'chest', (0.22 * s, 1.5, -0.26), (0.7 * s, 1.9, -0.5))
m.bone('palm', 'hand.r', (-0.72, 0.78, 0.3))

# the light inside
m.skin(tube([(0, 0.2, 0), (0, 0.6, 0), (0, 1.0, 0), (0, 1.4, 0), (0, 1.74, 0.03)], [0.04, 0.12, 0.15, 0.24, 0.1], n=14), 'glow', 'hips', 'chest', 'head')
# plates: a chest like an arrowhead, a waist, a skirt of blades
for s in (1, -1):
    m.add(box((0.2 * s, 1.4, 0.1), (0.36, 0.34, 0.24), (10, 22 * s, -14 * s), 0.05, 1.15), 'armour', 'chest')
    m.add(box((0.21 * s, 1.41, -0.14), (0.36, 0.36, 0.2), (-8, -16 * s, -10 * s), 0.05, 1.1), 'armour', 'chest')
    m.add(box((0.13 * s, 1.18, 0.12), (0.18, 0.16, 0.16), (6, 18 * s, 22 * s), 0.03), 'white', 'chest')
    m.add(box((0.24 * s, 1.55, 0.13), (0.3, 0.05, 0.16), (14, 22 * s, 12 * s), 0.015), 'white', 'chest')
    m.add(box((0.27 * s, 1.38, 0.232), (0.16, 0.022, 0.02), (10, 22 * s, -30 * s)), 'line', 'chest')
    m.add(box((0.25 * s, 1.31, 0.225), (0.11, 0.022, 0.02), (10, 22 * s, -30 * s)), 'line', 'chest')
m.add(ellipsoid((0, 1.36, 0.22), (0.1, 0.1, 0.07), seg=8, rings=4), 'glow', 'chest')
m.add(ring(0.125, 0.022, (0, 1.36, 0.225), (90, 0, 0), 8, 4), 'white', 'chest')
m.add(ring(0.19, 0.045, (0, 1.0, 0), (0, 0, 0), 8, 4), 'dark', 'hips')
m.add(ring(0.22, 0.028, (0, 0.9, 0), (0, 22, 0), 8, 4), 'white', 'hips')
for i in range(6):
    a = np.radians(60 * i + 30)
    d = np.array([np.sin(a), 0, np.cos(a)])
    long = 0.62 if i in (0, 5, 2, 3) else 0.52
    p, q = d * 0.2 + [0, 0.88, 0], d * 0.34 + [0, 0.88 - long, 0]
    side = np.cross(d, [0, 1, 0])
    v = np.array([p - side * 0.08, p + side * 0.08, (p + q) / 2 + side * 0.13 + d * 0.05, q, (p + q) / 2 - side * 0.13 + d * 0.05, (p + q) / 2 + d * 0.1, (p + q) / 2 + d * 0.01])
    m.add((v, [(0, 1, 5), (1, 2, 5), (2, 3, 5), (3, 4, 5), (4, 0, 5), (1, 0, 6), (2, 1, 6), (3, 2, 6), (4, 3, 6), (0, 4, 6)]), 'armour' if i % 2 else 'white', 'hips')
    e = q + d * 0.02 + [0, 0.1, 0]
    m.add(box(e + d * 0.02, (0.025, 0.2, 0.025), (0, np.degrees(a), 0), 0), 'line', 'hips')
m.add(tube([(0, 0.5, 0), (0, 0.3, 0), (0, 0.06, 0)], [0.05, 0.075, 0], 6, 5), 'glow', 'hips')
# the head: a helmet with a wide visor, a crest and two fins
m.add(box((0, 1.93, 0.04), (0.44, 0.36, 0.42), (0, 0, 0), 0.1, 0.86), 'armour', 'head')
m.add(box((0, 1.93, 0.2), (0.4, 0.15, 0.16), (0, 0, 0), 0.05), 'dark', 'head')
m.add(box((0, 1.94, 0.279), (0.3, 0.045, 0.02), (0, 0, 0), 0.008), 'glow', 'head')
for s in (1, -1):
    m.add(box((0.1 * s, 1.945, 0.288), (0.075, 0.075, 0.012), (0, 0, 45), 0.01), 'glow', 'head')
    m.add(box((0.245 * s, 1.9, 0.02), (0.06, 0.2, 0.2), (0, 0, 0), 0.025), 'white', 'head')
    m.add(tube([(0.26 * s, 1.96, 0.0), (0.38 * s, 2.14, -0.08), (0.42 * s, 2.4, -0.2)], [0.06, 0.07, 0], 4, 4, 0.4), 'white', 'head')
m.add(box((0, 1.8, 0.2), (0.24, 0.09, 0.16), (-14, 0, 0), 0.03, 1.3), 'white', 'head')
m.add(tube([(0, 2.06, 0.22), (0, 2.22, 0.02), (0, 2.2, -0.26)], [0.045, 0.1, 0], 4, 6, 0.45), 'line', 'head')
for s, k in ((1, 'l'), (-1, 'r')):
    # shoulders, loose forearms and hands
    m.add(box((0.53 * s, 1.52, 0), (0.3, 0.22, 0.32), (0, 0, -18 * s), 0.06, 0.8), 'armour', f'arm.{k}')
    m.add(box((0.6 * s, 1.63, 0), (0.24, 0.05, 0.36), (0, 0, -18 * s), 0.015), 'white', f'arm.{k}')
    m.add(box((0.585 * s, 1.4, 0), (0.17, 0.03, 0.19), (0, 0, -18 * s), 0.01), 'line', f'arm.{k}')
    m.add(tube([(0.61 * s, 1.34, 0), (0.67 * s, 1.18, 0.02)], [0.05, 0.05], 6, 3), 'glow', f'arm.{k}')
    m.add(box((0.71 * s, 1.03, 0.06), (0.21, 0.32, 0.23), (-16, 0, 5 * s), 0.05, 1.25), 'white', f'hand.{k}')
    m.add(box((0.79 * s, 1.04, 0.07), (0.07, 0.36, 0.13), (-16, 0, 5 * s), 0.03, 1.4), 'armour', f'hand.{k}')
    m.add(box((0.72 * s, 0.79, 0.14), (0.16, 0.14, 0.14), (-16, 0, 0), 0.03), 'dark', f'hand.{k}')
    for i in range(3):
        cone(m, (0.72 * s + (i - 1) * 0.06, 0.75, 0.17), (0.72 * s + (i - 1) * 0.075, 0.57, 0.26), 0.036, 'armour', f'hand.{k}', (0, 0, 0.03), 4, 3)
    cone(m, (0.64 * s, 0.8, 0.18), (0.58 * s, 0.68, 0.29), 0.034, 'armour', f'hand.{k}', (0, 0, 0.02), 4, 3)
    # three blades of light on the back
    for i, (x, y, l) in enumerate(((0.72, 0.62, 1), (0.84, 0.22, 0.9), (0.66, -0.16, 0.8))):
        a = np.array([0.2 * s, 1.5 - 0.08 * i, -0.28])
        b = a + np.array([x * s, y, -0.2]) * l
        m.add(tube([a, a + (b - a) * 0.3, a + (b - a) * 0.6, b], [0.03, 0.07, 0.075, 0], 4, 5, 0.25), 'line' if i == 1 else 'glow', f'fin.{k}')
# cubes of data on two rings
rng = np.random.default_rng(3)
for bone, r, y, n in (('orbit', 0.92, 0.55, 7), ('orbit2', 0.8, 1.05, 4)):
    for i in range(n):
        a = 2 * np.pi * i / n + rng.uniform(-0.2, 0.2)
        size = rng.uniform(0.045, 0.085)
        m.add(box((r * np.sin(a), y + rng.uniform(-0.12, 0.12), r * np.cos(a)), (size,) * 3, tuple(rng.uniform(0, 90, 3)), 0.008), ('glow', 'line', 'armour')[i % 3], bone)


# ---------- moves ----------
def spin(t, turns=1.0, drop=0.0):
    a = 360 * turns * t
    # past half a turn a quaternion goes the short way; the steps between two keys are small enough
    return {'orbit': (0, a, 0), 'orbit2': (0, -a, 0), 'orbit@': (0, 0.05 * wave(t) - drop, 0), 'orbit2@': (0, -0.05 * wave(t), 0)}


def idle(t):
    b, late = wave(t), wave(t, -0.18)
    return {'hips@': (0, 0.05 + 0.045 * b, 0), 'hips': (3 * late, 0, 0), 'chest': (-2 * late, 4 * wave(t, 0.2), 0), 'head': (2 * b, 8 * wave(t, 0.1), 0), **both('arm', 3 * b, 0, 4 + 3 * late), 'hand.l@': (0, 0.03 * wave(t, 0.4), 0), 'hand.r@': (0, 0.03 * wave(t, 0.6), 0),
            **both('hand', -12, 0, 0), **both('fin', 0, 5 * b, 4 * late), **spin(t)}


def attack(t):
    # Draws the right hand back while the data gathers (to 0.4), thrusts it out and holds (to 0.7).
    k = lambda *p: float(keys(t, *p))
    draw, shot = k((0, 0), (0.34, 1), (0.42, 0), (1, 0)), k((0, 0), (0.34, 0), (0.43, 1), (0.7, 1), (1, 0))
    kick = k((0, 0), (0.43, 0), (0.47, 1), (0.6, 0), (1, 0))
    return {'hips@': (0, 0.05 + 0.06 * draw, 0.08 * shot - 0.08 * draw - 0.05 * kick), 'hips': (-4 * draw + 10 * shot, 0, 0), 'chest': (0, -34 * draw + 26 * shot, 0), 'head': (0, 28 * draw - 22 * shot, 0),
            'arm.r': (30 * draw - 84 * shot + 10 * kick, -8 * shot, -10), 'hand.r': (-86 * draw + 16 * shot, 0, 0), 'hand.r@': (0, 0, 0.12 * shot), 'arm.l': (-30 * draw + 26 * shot, 0, 14), 'hand.l': (-30, 0, 0),
            **both('fin', 0, 20 * draw - 22 * shot, 16 * draw), **spin(t, 1.0)}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    jolt = 0.03 * wave(t * 8) * k
    return {'hips@': (jolt, 0.05, -0.12 * k), 'hips': (-14 * k, 0, 0), 'chest': (-8 * k, 12 * k, 0), 'chest@': (jolt * 2, 0, 0), 'head': (-10 * k, 14 * k, 8 * k), 'head@': (-jolt * 3, 0.05 * k, 0), **both('arm', -14 * k, 0, 4 + 22 * k), **both('hand', -12, 0, 0), **both('fin', 0, 0, -14 * k), **spin(0)}


def defend(t):
    # Hands crossed before the chest, the data in a wall.
    b = wave(t)
    return {'hips@': (0, 0.02 + 0.02 * b, 0), 'hips': (4, 0, 0), 'chest': (6 + b, 0, 0), 'head': (4, 0, 0), **both('arm', -50 + 2 * b, -20, 0), **both('hand', -64, -34, -10), **both('fin', 0, -46 + 3 * b, -8), **spin(t)}


m.clip('idle', 4.0, idle, loop=True)
m.clip('attack', 1.3, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 3.0, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/cyber.glb', triangles=700)
