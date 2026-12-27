"""Our own pyro monster: a spirit of fire that steps out of a cracked brazier, with a mask of black
stone and arms of flame. It breathes fire.

    python flame.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, box, cone, ellipsoid, keys, lathe, ring, stone, tube, wave

m = Monster('flame', {
    'fire': ('#d8341a', '#ffb02e'), 'core': ('#ff9a1a', '#fff6a8'), 'tip': ('#a81a1a', '#ff6a2a'), 'coal': ('#1c1614', '#5c4c46'), 'glow': ('#ff7a1a', '#ffe07a'),
    'iron': ('#33302e', '#8a827c'), 'gold': ('#7a5216', '#ffd566'), 'eye': ('#fff0a0', '#ffffff'), 'dark': ('#140c0a', '#3a2620'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.5, 0), (0, 0.8, 0))
m.bone('chest', 'hips', (0, 0.94, 0), (0, 1.3, 0.02))
m.bone('head', 'chest', (0, 1.46, 0.04), (0, 1.75, 0.1))
m.bone('jaw', 'head', (0, 1.56, 0.16), (0, 1.48, 0.4))
flames = [(0, 1.84, -0.02), (0.02, 2.06, -0.1), (-0.03, 2.28, -0.14)]
for i in range(2):
    m.bone(f'hair{i + 1}', f'hair{i}' if i else 'head', flames[i], flames[i + 1])
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'arm.{k}', 'chest', (0.36 * s, 1.26, 0), (0.6 * s, 1.0, 0.04))
    m.bone(f'hand.{k}', f'arm.{k}', (0.62 * s, 0.98, 0.05), (0.7 * s, 0.86, 0.34))
    m.bone(f'side.{k}', 'chest', (0.3 * s, 1.36, -0.16), (0.5 * s, 1.8, -0.3))

# fire: one melted body with licking tongues
m.skin(tube([(0, 0.34, 0), (0, 0.56, 0), (0, 0.8, 0), (0, 1.02, 0)], [0.3, 0.27, 0.2, 0.25], 12, 9), 'fire', 'hips', 'chest')
m.skin(ellipsoid((0, 1.18, 0), (0.36, 0.28, 0.25)), 'fire', 'chest')
m.skin(ellipsoid((0, 1.14, 0.13), (0.22, 0.22, 0.17)), 'core', 'chest')
m.skin(tube([(0, 1.3, 0.0), (0, 1.6, 0.05)], [0.18, 0.17], n=5), 'fire', 'chest', 'head')
m.skin(ellipsoid((0, 1.7, 0.08), (0.28, 0.27, 0.27)), 'fire', 'head')
m.skin(tube([(0, 1.78, 0.0), flames[1], flames[2], (0.05, 2.5, -0.1)], [0.24, 0.16, 0.09, 0], 10, 12), 'tip', 'head', 'hair1', 'hair2')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(tube([(0.17 * s, 1.82, 0.0), (0.28 * s, 2.02, -0.06), (0.25 * s, 2.22, -0.12)], [0.13, 0.085, 0], 8, 8), 'tip', 'head', 'hair1')
    m.skin(tube([(0.3 * s, 1.24, 0.0), (0.5 * s, 1.1, 0.02), (0.63 * s, 0.97, 0.06), (0.7 * s, 0.88, 0.28)], [0.17, 0.13, 0.115, 0.13], n=11), 'fire', 'chest', f'arm.{k}', f'hand.{k}')
    m.skin(ellipsoid((0.71 * s, 0.87, 0.36), (0.14, 0.13, 0.14)), 'core', f'hand.{k}')
    m.skin(tube([(0.32 * s, 1.28, -0.08), (0.46 * s, 1.52, -0.16), (0.44 * s, 1.76, -0.22), (0.54 * s, 1.92, -0.24)], [0.13, 0.1, 0.055, 0], 8, 10), 'tip', f'side.{k}', 'chest')
    for d in ((0.1, 0.17, 0.1), (-0.1, 0.15, 0.12), (0.02, 0.2, -0.04)):   # tongues on the fists
        p = np.array([0.71 * s, 0.93, 0.36])
        m.skin(tube([p, p + np.array(d) * [s, 0.7, 1], p + np.array(d) * [s, 1.5, 0.8]], [0.075, 0.05, 0], 6, 6), 'tip', f'hand.{k}')
for a in np.radians((20, 80, 145, 215, 280, 340)):    # and out of the brazier
    d = np.array([np.sin(a), 0, np.cos(a)])
    m.skin(tube([d * 0.22 + [0, 0.42, 0], d * 0.33 + [0, 0.6, 0], d * 0.3 + [0, 0.8, 0]], [0.12, 0.075, 0], 7, 7), 'tip', 'hips')

# the brazier: a cracked iron bowl on three claws
m.add(lathe([(0, 0.13), (0.16, 0.13), (0.33, 0.22), (0.43, 0.38), (0.45, 0.46), (0.39, 0.47), (0.34, 0.38), (0, 0.36)], seg=18), 'iron', 'root')
m.add(ring(0.43, 0.036, (0, 0.46, 0), seg=18, sides=6), 'gold', 'root', True)
m.add(ring(0.3, 0.026, (0, 0.2, 0), seg=18, sides=5), 'gold', 'root', True)
for a in np.radians((0, 120, 240)):
    d = np.array([np.sin(a), 0, np.cos(a)])
    m.add(tube([d * 0.28 + [0, 0.24, 0], d * 0.44 + [0, 0.2, 0], d * 0.5 + [0, 0.07, 0]], [0.06, 0.06, 0.045], 6, 6), 'iron', 'root', True)
    m.add(ellipsoid(d * 0.52 + [0, 0.05, 0], (0.075, 0.05, 0.085), (0, np.degrees(a), 0), 8, 5), 'gold', 'root', True)
for a, h in ((60, 0.13), (180, 0.15), (300, 0.12), (30, 0.08), (210, 0.09)):   # glowing cracks
    a = np.radians(a)
    d, side = np.array([np.sin(a), 0, np.cos(a)]), np.array([np.cos(a), 0, -np.sin(a)])
    p = d * 0.4 + [0, 0.32, 0]
    m.add(tube([p + d * 0.02 + [0, h * 0.7, 0], p + side * 0.03 + [0, 0.02, 0], p - d * 0.05 - side * 0.01 + [0, -h * 0.7, 0]], [0.02, 0.026, 0.006], 4, 4), 'glow', 'root')
for i, a in enumerate(np.radians(np.arange(0, 360, 40))):
    m.add(stone((0.3 * np.sin(a), 0.47, 0.3 * np.cos(a)), (0.09, 0.065, 0.08), i, (0, 40 * i, 0), 6, 4), 'coal', 'root')
# the mask
m.add(stone((0, 1.78, 0.25), (0.255, 0.115, 0.13), 40, (-6, 0, 0), 10, 6, 0.05), 'coal', 'head')
m.add(stone((0, 1.66, 0.33), (0.06, 0.1, 0.07), 41, (0, 0, 0), 6, 4), 'coal', 'head')
m.add(stone((0, 1.51, 0.23), (0.2, 0.065, 0.15), 42, (8, 0, 0), 9, 5, 0.06), 'coal', 'jaw')
for s, k in ((1, 'l'), (-1, 'r')):
    m.add(stone((0.21 * s, 1.63, 0.2), (0.085, 0.125, 0.12), 43 + s, (0, 20 * s, -8 * s), 7, 5, 0.08), 'coal', 'head')
    m.add(ellipsoid((0.105 * s, 1.705, 0.33), (0.065, 0.034, 0.04), (0, 18 * s, 20 * s), 10, 6), 'eye', 'head', True)
    m.add(tube([(0.18 * s, 1.85, 0.2), (0.36 * s, 1.98, 0.16), (0.44 * s, 2.18, 0.22)], [0.075, 0.055, 0], 6, 6), 'coal', 'head')
    for i in range(3):
        cone(m, ((0.045 + 0.055 * i) * s, 1.54, 0.355 - 0.02 * i), ((0.045 + 0.055 * i) * s, 1.61, 0.36 - 0.02 * i), 0.022, 'glow', 'jaw', sides=4, n=3)
    # stone bracers and shoulders
    m.add(lathe([(0.125, -0.09), (0.15, -0.07), (0.145, 0.07), (0.115, 0.09)], (0.665 * s, 0.925, 0.17), (-68, 0, 0), 9, loop=True), 'coal', f'hand.{k}')
    m.add(stone((0.4 * s, 1.34, 0.0), (0.18, 0.1, 0.18), 50 + s, (0, 0, -24 * s), 9, 5), 'coal', f'arm.{k}')
    cone(m, (0.44 * s, 1.4, 0.0), (0.58 * s, 1.58, 0.02), 0.055, 'coal', f'arm.{k}', sides=5, n=3)
m.add(ring(0.24, 0.045, (0, 0.88, 0), (0, 0, 0), 14, 5), 'coal', 'hips')
m.add(ellipsoid((0, 0.885, 0.24), (0.075, 0.075, 0.04), seg=8, rings=5), 'glow', 'hips')


# ---------- moves ----------
def flicker(t, much=1.0):
    return {'hair1': (4 * wave(t * 2) * much, 0, 9 * wave(t * 2, 0.2) * much), 'hair2': (6 * wave(t * 2, -0.15) * much, 0, 16 * wave(t * 2, 0.02) * much), 'side.l': (6 * wave(t * 2, 0.4) * much, 0, 8 * wave(t * 2, 0.6) * much), 'side.r': (6 * wave(t * 2, 0.1) * much, 0, 8 * wave(t * 2, 0.3) * much)}


def idle(t):
    b, late = wave(t), wave(t, -0.15)
    return {'hips@': (0, 0.02 * b, 0), 'hips': (2 * late, 5 * wave(t, 0.2), 3 * wave(t, 0.1)), 'chest': (2 * b, 0, -3 * wave(t, -0.05)), 'head': (-2 * late, 7 * wave(t, 0.1), 0), 'jaw': (3 + 3 * late, 0, 0), **both('arm', 4 * b, 0, 6 * late), **both('hand', -8 * late, 0, 0), **flicker(t)}


def attack(t):
    # Leans back and draws the fire in (to 0.38), throws the arms open and breathes (0.46 to 0.8).
    k = lambda *p: float(keys(t, *p))
    back, out = k((0, 0), (0.36, 1), (0.46, 0), (1, 0)), k((0, 0), (0.37, 0), (0.47, 1), (0.78, 0.95), (1, 0))
    shake = 1.6 * wave(t * 9) * k((0, 0), (0.44, 0), (0.5, 1), (0.76, 1), (0.84, 0), (1, 0))
    return {'hips@': (0, 0.05 * back + 0.04 * out, 0), 'hips': (-10 * back + 12 * out, 0, 0), 'chest': (-18 * back + 14 * out, 0, 0), 'head': (-4 * back - 18 * out + shake, shake, 0), 'jaw': (3 + 6 * back + 26 * out, 0, 0),
            **both('arm', -40 * back + 20 * out, 30 * back + 10 * out, 6 * back + 34 * out), **both('hand', -50 * back + 10 * out, 0, 0), **flicker(t, 1.6), 'hair1': (-20 * back - 16 * out, 0, 8 * wave(t * 4))}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips': (-10 * k, 0, 6 * k), 'chest': (-14 * k, 10 * k, 0), 'head': (-10 * k, 14 * k, 12 * k), 'jaw': (3 + 22 * k, 0, 0), **both('arm', -22 * k, 0, 24 * k), 'hair1': (34 * k, 0, 20 * k), 'hair2': (30 * k, 0, 10 * k), 'side.l': (24 * k, 0, 0), 'side.r': (24 * k, 0, 0)}


def defend(t):
    b = wave(t)
    return {'hips@': (0, -0.08 + 0.01 * b, 0), 'hips': (8, 0, 0), 'chest': (8 + b, 0, 0), 'head': (6, 0, 0), 'jaw': (0, 0, 0), **both('arm', -46 + b, -26, -4), **both('hand', -56, -44, 0), **flicker(t, 0.8)}


m.clip('idle', 2.8, idle, loop=True)
m.clip('attack', 1.6, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 2.4, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/flame.glb', triangles=2500)
