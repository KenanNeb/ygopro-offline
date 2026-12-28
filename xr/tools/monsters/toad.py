"""Our own water monster: a huge toad with coral on its head, fins on its arms and a drop of water
on its back. It puffs up its throat and spits a ball of water.

    python toad.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, cone, ellipsoid, eyes, feather, keys, tube, wave

m = Monster('toad', {
    'skin': ('#145a72', '#4cc4cc'), 'belly': ('#8aa06a', '#f6f8c8'), 'spot': ('#0f3a5a', '#2f8ab8'), 'coral': ('#b8402e', '#ff9a7a'), 'water': ('#3fa0e8', '#e0faff'),
    'eye': ('#e8a21a', '#fff08a'), 'dark': ('#0e1418', '#2c3c44'), 'mouth': ('#6a1a3a', '#e0708a'), 'white': ('#cfc8bd', '#ffffff'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.5, -0.2), (0, 0.6, -0.1))
m.bone('chest', 'hips', (0, 0.72, -0.04), (0, 1.05, 0.12))
m.bone('head', 'chest', (0, 1.2, 0.08), (0, 1.45, 0.3))
m.bone('jaw', 'head', (0, 1.24, 0.1), (0, 1.16, 0.6))
m.bone('throat', 'chest', (0, 1.02, 0.36), (0, 1.0, 0.6))
m.bone('drop', 'chest', (0, 1.16, -0.42), (0, 1.6, -0.5))
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'lid.{k}', 'head', (0.3 * s, 1.74, 0.16))
    m.bone(f'arm.{k}', 'chest', (0.42 * s, 0.86, 0.2), (0.54 * s, 0.5, 0.36))
    m.bone(f'hand.{k}', f'arm.{k}', (0.56 * s, 0.44, 0.36), (0.58 * s, 0.08, 0.46))
    m.bone(f'leg.{k}', 'hips', (0.4 * s, 0.5, -0.24), (0.68 * s, 0.56, 0.08))
    m.bone(f'shin.{k}', f'leg.{k}', (0.7 * s, 0.54, 0.08), (0.62 * s, 0.14, -0.26))
    m.bone(f'foot.{k}', f'shin.{k}', (0.62 * s, 0.1, -0.26), (0.72 * s, 0.05, 0.2))

m.skin(ellipsoid((0, 0.72, -0.1), (0.5, 0.42, 0.48), (-24, 0, 0)), 'skin', 'hips', 'chest')
m.skin(ellipsoid((0, 1.0, 0.04), (0.5, 0.4, 0.44)), 'skin', 'chest')
m.skin(ellipsoid((0, 0.84, 0.2), (0.41, 0.42, 0.36)), 'belly', 'chest', 'hips')
m.skin(ellipsoid((0, 1.4, 0.16), (0.52, 0.3, 0.44)), 'skin', 'head')
m.skin(ellipsoid((0, 1.4, 0.42), (0.4, 0.19, 0.24)), 'skin', 'head')
m.skin(tube([(0, 1.0, 0.02), (0, 1.35, 0.1)], [0.42, 0.4], n=5), 'skin', 'chest', 'head')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(ellipsoid((0.29 * s, 1.68, 0.16), (0.2, 0.18, 0.19)), 'skin', 'head')
    m.skin(tube([(0.36 * s, 0.94, 0.16), (0.54 * s, 0.7, 0.24), (0.57 * s, 0.42, 0.36), (0.58 * s, 0.1, 0.42)], [0.17, 0.13, 0.1, 0.1], n=10), 'skin', 'chest', f'arm.{k}', f'hand.{k}')
    m.skin(ellipsoid((0.58 * s, 0.085, 0.46), (0.12, 0.075, 0.12)), 'skin', f'hand.{k}')
    m.skin(ellipsoid((0.74 * s, 0.07, 0.2), (0.11, 0.065, 0.13)), 'skin', f'foot.{k}')
    m.skin(ellipsoid((0.54 * s, 0.52, -0.08), (0.25, 0.25, 0.36), (0, 22 * s, 0)), 'skin', f'leg.{k}', 'hips')
    m.skin(tube([(0.7 * s, 0.5, 0.12), (0.66 * s, 0.26, -0.1), (0.62 * s, 0.1, -0.26)], [0.13, 0.1, 0.08], n=7), 'skin', f'shin.{k}')
    m.skin(tube([(0.62 * s, 0.09, -0.26), (0.68 * s, 0.075, 0.02), (0.74 * s, 0.055, 0.24)], [0.08, 0.075, 0.07], n=6), 'skin', f'foot.{k}')

eyes(m, (0.315, 1.71, 0.27), (0.125, 0.13, 0.1), (-4, 20, 0), pupil=(0.72, 0.28))
for s, k in ((1, 'l'), (-1, 'r')):
    m.add(ellipsoid((0.31 * s, 1.745, 0.235), (0.165, 0.13, 0.145), (-26, 18 * s, 10 * s), 12, 7), 'spot', f'lid.{k}', True)
    m.add(ellipsoid((0.07 * s, 1.5, 0.645), (0.022, 0.017, 0.016), seg=7, rings=4), 'dark', 'head')
# a very wide mouth
m.add(ellipsoid((0, 1.265, 0.2), (0.485, 0.05, 0.455), (3, 0, 0), 20, 6), 'mouth', 'head', True)
m.add(ellipsoid((0, 1.225, 0.2), (0.5, 0.095, 0.465), (3, 0, 0), 20, 7), 'belly', 'jaw', True)
m.add(tube([(0, 1.275, 0.1), (0, 1.29, 0.36), (0, 1.27, 0.54)], [0.12, 0.13, 0.07], 8, 6, 2.0), 'mouth', 'jaw', True)
m.add(ellipsoid((0, 1.04, 0.38), (0.33, 0.2, 0.22), seg=16, rings=8), 'belly', 'throat', True)
# coral on its head, warts and spots, fins
for x, z, l, lean in ((0, 0.02, 0.44, 0), (0.12, -0.08, 0.32, 0.12), (-0.13, -0.08, 0.34, -0.14)):
    top = np.array([x + lean, 1.64 + l, z - 0.1])
    m.add(tube([(x, 1.6, z), (x + lean * 0.4, 1.64 + l * 0.5, z - 0.03), top], [0.065, 0.048, 0.04], 6, 5), 'coral', 'head', True)
    m.add(ellipsoid(top, (0.055, 0.05, 0.055), seg=7, rings=5), 'coral', 'head', True)
    for d, q in (((0.13, 0.14, 0.03), 0.4), ((-0.12, 0.13, 0.05), 0.62)):
        p = np.array([x + lean * q, 1.64 + l * q, z - 0.05 * q])
        m.add(tube([p, p + np.array(d) * 0.6, p + d], [0.04, 0.035, 0.03], 5, 4), 'coral', 'head', True)
        m.add(ellipsoid(p + d, (0.042, 0.04, 0.042), seg=6, rings=4), 'coral', 'head', True)
for x, y, z, r, b in ((0.42, 1.1, -0.12, 0.09, 'chest'), (-0.44, 1.02, -0.06, 0.1, 'chest'), (0.3, 1.02, -0.36, 0.1, 'chest'), (-0.24, 0.86, -0.5, 0.09, 'hips'), (0.2, 0.68, -0.55, 0.08, 'hips'), (-0.42, 0.78, -0.3, 0.07, 'hips'), (0.46, 1.42, 0.06, 0.07, 'head'), (-0.46, 1.44, 0.02, 0.08, 'head')):
    m.add(ellipsoid((x, y, z), (r, r, r), seg=9, rings=6), 'spot', b, True)
m.add(tube([(0, 1.1, -0.44), (0, 1.28, -0.5), (0, 1.48, -0.52), (0, 1.8, -0.5)], [0.1, 0.2, 0.18, 0], 12, 12), 'water', 'drop', True)
m.add(ellipsoid((0, 1.22, -0.5), (0.19, 0.18, 0.19), seg=12, rings=8), 'water', 'drop', True)
for s, k in ((1, 'l'), (-1, 'r')):
    for i in range(3):   # fins on the arms and behind the head
        feather(m, (0.58 * s, 0.66 - 0.12 * i, 0.26 + 0.04 * i), (0.8 * s, 0.76 - 0.14 * i, 0.06 + 0.02 * i), 0.06, 'coral', f'arm.{k}' if i == 0 else f'hand.{k}', 0, 0.25, 5, 4)
        feather(m, (0.46 * s, 1.42 + 0.07 * (i - 1), 0.04), (0.78 * s, 1.44 + 0.2 * (i - 1), -0.12), 0.07, 'coral', 'head', 0, 0.2, 5, 4)
    for i in range(3):   # webbed fingers and toes with round tips
        a = np.radians((i - 1) * 34 + 10 * s)
        p = np.array([0.58 * s, 0.07, 0.46]); q = p + [np.sin(a) * 0.2, -0.025, np.cos(a) * 0.2]
        m.add(tube([p, (p + q) / 2 + [0, 0.012, 0], q], [0.05, 0.034, 0.03], 5, 4), 'skin', f'hand.{k}', True)
        m.add(ellipsoid(q, (0.05, 0.035, 0.05), seg=7, rings=5), 'coral', f'hand.{k}', True)
        p = np.array([0.74 * s, 0.055, 0.22]); q = p + [np.sin(a) * 0.28, -0.02, np.cos(a) * 0.28]
        m.add(tube([p, (p + q) / 2 + [0, 0.012, 0], q], [0.055, 0.036, 0.03], 5, 4), 'skin', f'foot.{k}', True)
        m.add(ellipsoid(q, (0.052, 0.035, 0.052), seg=7, rings=5), 'coral', f'foot.{k}', True)


# ---------- moves ----------
def idle(t):
    b, late = wave(t), wave(t, -0.15)
    puff = max(0, wave(t * 2, 0.1))
    blink = float(keys(t, (0, 0), (0.7, 0), (0.74, 1), (0.8, 0), (1, 0)))
    return {'hips@': (0, 0.01 * b, 0), 'chest': (1.5 * b, 0, 0), 'head': (-2 * late, 6 * wave(t, 0.2), 0), 'jaw': (1, 0, 0), 'throat@': (0, -0.035 * puff, 0.05 * puff), **both('lid', 58 * blink, 0, 0), 'drop': (5 * wave(t, 0.3), 0, 7 * wave(t * 2)), 'drop@': (0, 0.02 * wave(t * 2, 0.2), 0),
            **both('arm', -1.5 * b, 0, 0)}


def attack(t):
    # Sinks and swells (to 0.38), springs up on its arms and spits.
    k = lambda *p: float(keys(t, *p))
    down, out = k((0, 0), (0.36, 1), (0.44, 0), (1, 0)), k((0, 0), (0.37, 0), (0.45, 1), (0.62, 0.9), (1, 0))
    return {'hips@': (0, -0.02 * down + 0.04 * out, -0.08 * down + 0.06 * out), 'hips': (8 * down - 12 * out, 0, 0), 'chest': (-14 * down + 10 * out, 0, 0), 'head': (-12 * down - 26 * out, 0, 0), 'jaw': (1 + 36 * out, 0, 0),
            'throat@': (0, -0.06 * down - 0.08 * out, 0.2 * down - 0.2 * out), **both('lid', 26 * down, 0, 0), 'drop': (-14 * down + 24 * out, 0, 0), **both('arm', 14 * down - 6 * out, 0, 8 * down), **both('hand', -14 * down + 4 * out, 0, 0),
            **both('leg', -6 * down + 14 * out, 0, 0), **both('shin', 4 * down - 6 * out, 0, 0)}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips@': (0, -0.04 * k, -0.1 * k), 'chest': (-12 * k, 8 * k, 0), 'head': (-12 * k, 10 * k, 12 * k), 'jaw': (1 + 20 * k, 0, 0), **both('lid', 58 * k, 0, 0), 'drop': (26 * k, 0, 14 * k), **both('arm', -16 * k, 0, 10 * k)}


def defend(t):
    # Flat on the ground, eyes half shut, the throat full.
    b = wave(t)
    return {'hips@': (0, -0.05 + 0.006 * b, 0), 'hips': (6, 0, 0), 'chest': (4 + b, 0, 0), 'head': (-4, 0, 0), 'jaw': (0, 0, 0), 'throat@': (0, -0.02, 0.09 + 0.02 * b), **both('lid', 34, 0, 0), 'drop': (4 * b, 0, 0), **both('arm', -26, 0, 26), **both('hand', 12, 0, -14), **both('leg', 0, 0, 6), **both('shin', 6, 0, -4)}


m.clip('idle', 3.4, idle, loop=True)
m.clip('attack', 1.25, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 2.6, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/toad.glb', triangles=2200)
