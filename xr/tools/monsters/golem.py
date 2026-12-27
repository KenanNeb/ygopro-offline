"""Our own rock monster: a golem of boulders with moss on its shoulders, crystals on its back and a
fire inside. It stomps to its target and drops both fists on it.

    python golem.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, cone, ellipsoid, feather, keys, stone, tube, wave

m = Monster('golem', {
    'stone': ('#3f3c3a', '#a8a29a'), 'pale': ('#5e564c', '#d2c6b2'), 'moss': ('#2c4a1c', '#8fbf4a'), 'crystal': ('#1f7fb0', '#a8f2ff'),
    'glow': ('#ff8a1a', '#ffe98a'), 'dark': ('#14110f', '#38302a'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.66, 0), (0, 0.8, 0))
m.bone('chest', 'hips', (0, 0.92, 0), (0, 1.4, 0.02))
m.bone('head', 'chest', (0, 1.62, 0.16), (0, 1.86, 0.24))
m.bone('jaw', 'head', (0, 1.7, 0.2), (0, 1.62, 0.44))
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'arm.{k}', 'chest', (0.6 * s, 1.48, 0.02), (0.78 * s, 1.1, 0.04))
    m.bone(f'hand.{k}', f'arm.{k}', (0.79 * s, 0.98, 0.05), (0.82 * s, 0.5, 0.12))
    m.bone(f'leg.{k}', 'hips', (0.27 * s, 0.6, 0), (0.3 * s, 0.35, 0.02))
    m.bone(f'foot.{k}', f'leg.{k}', (0.31 * s, 0.24, 0), (0.32 * s, 0.08, 0.16))

# the fire inside shows in the gaps between the stones
m.skin(tube([(0, 0.62, 0), (0, 0.95, 0), (0, 1.3, 0.02), (0, 1.72, 0.16)], [0.24, 0.24, 0.36, 0.17], n=10), 'glow', 'hips', 'chest', 'head')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(tube([(0.3 * s, 1.42, 0.02), (0.64 * s, 1.44, 0.02), (0.78 * s, 1.02, 0.04), (0.81 * s, 0.7, 0.08)], [0.16, 0.15, 0.13, 0.13], n=10), 'glow', 'chest', f'arm.{k}', f'hand.{k}')
    m.skin(tube([(0.2 * s, 0.68, 0), (0.29 * s, 0.4, 0.02), (0.31 * s, 0.12, 0.03)], [0.17, 0.14, 0.13], n=7), 'glow', 'hips', f'leg.{k}', f'foot.{k}')

def rock(c, r, seed, bone, slot='stone', turn=(0, 0, 0), seg=9, rings=6):
    m.add(stone(c, r, seed, turn, seg, rings), slot, bone)

rock((0, 0.7, 0.0), (0.33, 0.17, 0.27), 1, 'hips')
rock((0, 0.98, 0.1), (0.25, 0.14, 0.22), 2, 'chest', 'pale')
rock((0, 1.06, -0.14), (0.3, 0.2, 0.2), 3, 'chest')
for s in (1, -1):
    rock((0.235 * s, 1.34, 0.15), (0.27, 0.25, 0.24), 4 + s, 'chest', turn=(0, 14 * s, 8 * s))
    rock((0.24 * s, 1.42, -0.19), (0.3, 0.33, 0.22), 14 + s, 'chest', turn=(0, -12 * s, 0))
rock((0, 1.2, 0.26), (0.12, 0.12, 0.09), 9, 'chest', 'pale', (0, 0, 45), 7, 5)
# the head: a block with a heavy brow, and a jaw of its own
rock((0, 1.9, 0.16), (0.29, 0.2, 0.25), 21, 'head', turn=(4, 0, 0))
rock((0, 1.945, 0.36), (0.27, 0.075, 0.1), 22, 'head', 'pale', (10, 0, 0))
rock((0, 1.8, 0.4), (0.075, 0.09, 0.07), 23, 'head', 'pale', seg=6, rings=4)
rock((0, 1.655, 0.27), (0.25, 0.09, 0.2), 24, 'jaw', 'pale', (6, 0, 0))
m.add(ellipsoid((0, 1.835, 0.33), (0.235, 0.075, 0.07), seg=12, rings=5), 'dark', 'head')
for s in (1, -1):
    m.add(ellipsoid((0.125 * s, 1.838, 0.392), (0.062, 0.038, 0.03), (0, 14 * s, -12 * s), 10, 6), 'glow', 'head', True)
    rock((0.16 * s, 1.75, 0.42), (0.035, 0.06, 0.035), 26 + s, 'jaw', 'stone', seg=5, rings=3)
for i, (x, z, a) in enumerate(((0.05, 0.1, 8), (-0.12, 0.02, 20), (0.16, 0.0, -16))):   # moss on its head
    m.add(ellipsoid((x, 2.075 - abs(x) * 0.2, z), (0.15, 0.045, 0.14), (0, 0, a - 8), 9, 5), 'moss', 'head', True)
for s, k in ((1, 'l'), (-1, 'r')):
    rock((0.66 * s, 1.5, 0.0), (0.25, 0.23, 0.26), 30 + s, f'arm.{k}', turn=(0, 0, -14 * s))
    rock((0.78 * s, 1.16, 0.04), (0.17, 0.17, 0.17), 34 + s, f'arm.{k}', 'pale')
    rock((0.815 * s, 0.82, 0.07), (0.22, 0.2, 0.22), 38 + s, f'hand.{k}', turn=(0, 0, 5 * s))
    rock((0.82 * s, 0.52, 0.12), (0.235, 0.2, 0.25), 42 + s, f'hand.{k}')
    for i in range(3):   # knuckles
        rock((0.82 * s + (i - 1) * 0.15, 0.46, 0.34), (0.072, 0.09, 0.08), 50 + i + 5 * s, f'hand.{k}', 'pale', seg=6, rings=4)
    rock((0.61 * s, 0.56, 0.24), (0.07, 0.11, 0.08), 60 + s, f'hand.{k}', 'pale', (0, 0, 20 * s), 6, 4)
    rock((0.285 * s, 0.46, 0.02), (0.18, 0.15, 0.18), 70 + s, f'leg.{k}')
    rock((0.32 * s, 0.14, 0.06), (0.21, 0.135, 0.25), 74 + s, f'foot.{k}')
    for i in range(3):
        rock((0.32 * s + (i - 1) * 0.13, 0.07, 0.3), (0.06, 0.065, 0.07), 80 + i + 5 * s, f'foot.{k}', 'pale', seg=6, rings=4)
    for x, y, z, r in ((0.62, 1.71, 0.02, 0.19), (0.76, 1.66, 0.1, 0.13), (0.56, 1.68, -0.14, 0.13)):   # and on its shoulders
        m.add(ellipsoid((x * s, y, z), (r, 0.055, r * 0.9), (0, 0, -16 * s), 10, 5), 'moss', f'arm.{k}', True)
    for i in range(4):
        a = i * 1.7
        p = np.array([(0.64 + 0.1 * np.cos(a)) * s, 1.74, 0.02 + 0.1 * np.sin(a)])
        feather(m, p, p + [0.07 * np.cos(a) * s, 0.13, 0.07 * np.sin(a)], 0.035, 'moss', f'arm.{k}', -0.01, 0.3, 4, 3)
# crystals out of its back
for i, (x, y, l, dx, dz) in enumerate(((0, 1.62, 0.52, 0, -0.34), (0.2, 1.52, 0.4, 0.22, -0.3), (-0.21, 1.5, 0.44, -0.24, -0.3), (0.1, 1.3, 0.3, 0.1, -0.42), (-0.12, 1.28, 0.26, -0.12, -0.42))):
    a, b = np.array([x, y, -0.26]), np.array([x + dx, y + l * 0.8, -0.26 + dz])
    m.add(tube([a, a + (b - a) * 0.72, b], [0.085, 0.1, 0], 6, 4), 'crystal', 'chest')


# ---------- moves ----------
def idle(t):
    b, late = wave(t), wave(t, -0.15)
    return {'hips@': (0, 0.008 * b, 0), 'hips': (3, 0, 0), 'chest': (5 + 1.6 * b, 0, 0), 'head': (-6 - 1.5 * late, 7 * wave(t, 0.2), 0), 'jaw': (2 + 2 * late, 0, 0), **both('arm', -4 + 2 * b, 0, 5 + 1.5 * late), **both('hand', -10, 0, -4), **both('leg', -3, 0, 0)}


def run(t):
    # A heavy stomp from foot to foot.
    a = wave(t)
    return {'root@': (0, 0.05 * abs(a), 0), 'hips': (12, 8 * a, 5 * a), 'chest': (10, -14 * a, -5 * a), 'head': (-16, 6 * a, 0), 'jaw': (6, 0, 0),
            'arm.l': (30 * a, 0, 10), 'arm.r': (-30 * a, 0, -10), **both('hand', -24, 0, 0), 'leg.l': (-14 - 34 * a, 0, 0), 'leg.r': (-14 + 34 * a, 0, 0), 'foot.l': (10 + 14 * a, 0, 0), 'foot.r': (10 - 14 * a, 0, 0)}


def attack(t):
    # Lifts both fists over its head (to 0.36) and brings them down.
    k = lambda *p: float(keys(t, *p))
    up, down = k((0, 0), (0.32, 1), (0.36, 1), (0.47, 0), (1, 0)), k((0, 0), (0.36, 0), (0.47, 1), (0.7, 1), (1, 0))
    shake = 2.5 * wave(t * 10) * k((0, 0), (0.46, 0), (0.48, 1), (0.62, 0), (1, 0))
    return {'hips@': (0, 0.04 * up - 0.1 * down, 0.08 * down - 0.04 * up), 'hips': (3 - 8 * up + 18 * down, 0, 0), 'chest': (5 - 20 * up + 26 * down, 0, shake), 'head': (-6 + 8 * up - 26 * down, 0, shake), 'jaw': (3 + 16 * max(up, down), 0, 0),
            **both('arm', -4 - 158 * up - 58 * down, 0, 5 - 14 * up - 12 * down), **both('hand', -10 - 34 * up - 8 * down, 0, -4 - 10 * (up + down)), **both('leg', -3 - 34 * down, 0, 4 * down), **both('foot', 16 * down, 0, 0)}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips@': (0, 0, -0.08 * k), 'hips': (3 - 8 * k, 0, 0), 'chest': (5 - 16 * k, 10 * k, 0), 'head': (-6 - 10 * k, 12 * k, 8 * k), 'jaw': (2 + 16 * k, 0, 0), **both('arm', -4 - 18 * k, 0, 5 + 14 * k), **both('hand', -10 - 10 * k, 0, 0), **both('leg', -3 + 8 * k, 0, 0)}


def defend(t):
    # The forearms closed like a gate.
    b = wave(t)
    return {'hips@': (0, -0.04 + 0.006 * b, 0), 'hips': (8, 0, 0), 'chest': (10 + b, 0, 0), 'head': (4 - b, 0, 0), 'jaw': (1, 0, 0), **both('arm', -58 + b, -24, -4), **both('hand', -82, -14, -4), **both('leg', -20, 0, 5), **both('foot', 12, 0, 0)}


m.clip('idle', 3.0, idle, loop=True)
m.clip('run', 0.8, run, loop=True)
m.clip('attack', 1.4, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 2.6, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/golem.glb', triangles=1100)
