"""Our own dragon: a stout young one that rears up and breathes fire. Colours change with the card's
attribute in the app (PALETTES in src/monsters.js).

    python dragon.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, box, ellipsoid, keys, tube, wave

m = Monster('dragon', {
    'skin': ('#6e1420', '#e2543b'), 'belly': ('#a8622c', '#ffd98a'), 'wing': ('#7a2416', '#f7a14a'), 'horn': ('#7d6a55', '#fff3d6'),
    'eye': ('#f2b200', '#fff27a'), 'dark': ('#17090c', '#3a1a1f'), 'mouth': ('#5c0f1d', '#c4384a'), 'white': ('#cfc8bd', '#ffffff'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.62, 0), (0, 0.85, 0))
m.bone('chest', 'hips', (0, 0.95, 0), (0, 1.25, 0.03))
m.bone('neck', 'chest', (0, 1.32, 0.03), (0, 1.6, 0.12))
m.bone('head', 'neck', (0, 1.66, 0.14), (0, 1.9, 0.4))
m.bone('jaw', 'head', (0, 1.74, 0.3), (0, 1.68, 0.75))
tail = [(0, 0.55, -0.25), (0, 0.36, -0.62), (0.06, 0.2, -0.95), (0.26, 0.15, -1.2), (0.5, 0.24, -1.32)]
for i in range(4):
    m.bone(f'tail{i + 1}', f'tail{i}' if i else 'hips', tail[i], tail[i + 1])
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'leg.{k}', 'hips', (0.3 * s, 0.58, 0.02), (0.36 * s, 0.3, 0.06))
    m.bone(f'foot.{k}', f'leg.{k}', (0.36 * s, 0.2, 0.0), (0.38 * s, 0.08, 0.25))
    m.bone(f'arm.{k}', 'chest', (0.3 * s, 1.2, 0.1), (0.46 * s, 1.0, 0.22))
    m.bone(f'hand.{k}', f'arm.{k}', (0.46 * s, 1.0, 0.22), (0.4 * s, 0.98, 0.46))
    m.bone(f'wing.{k}', 'chest', (0.16 * s, 1.3, -0.2), (0.7 * s, 1.95, -0.34))
    m.bone(f'fan.{k}', f'wing.{k}', (0.7 * s, 1.95, -0.34), (1.3 * s, 1.8, -0.4))

# the body, melted into one skin
m.skin(ellipsoid((0, 0.74, 0), (0.42, 0.44, 0.38)), 'skin', 'hips', 'chest')
m.skin(ellipsoid((0, 1.14, 0.02), (0.33, 0.36, 0.29)), 'skin', 'chest', 'hips')
m.skin(tube([(0, 1.25, 0.0), (0, 1.45, 0.05), (0, 1.7, 0.14)], [0.24, 0.19, 0.2]), 'skin', 'chest', 'neck', 'head')
m.skin(ellipsoid((0, 1.94, 0.2), (0.4, 0.35, 0.37)), 'skin', 'head')
m.skin(ellipsoid((0, 1.88, 0.56), (0.26, 0.15, 0.3)), 'skin', 'head')
m.skin(ellipsoid((0, 1.98, 0.74), (0.17, 0.08, 0.11)), 'skin', 'head')
m.skin(tube([tail[0]] + tail[1:], [0.3, 0.21, 0.14, 0.09, 0.05], n=16), 'skin', 'tail1', 'tail2', 'tail3', 'tail4')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(ellipsoid((0.17 * s, 2.13, 0.38), (0.13, 0.07, 0.14), (15, 0, -18 * s)), 'skin', 'head')          # brow
    m.skin(ellipsoid((0.31 * s, 0.46, 0.05), (0.2, 0.28, 0.27)), 'skin', f'leg.{k}')
    m.skin(tube([(0.36 * s, 0.4, 0.0), (0.37 * s, 0.12, 0.02)], [0.15, 0.12], n=5), 'skin', f'leg.{k}', f'foot.{k}')
    m.skin(ellipsoid((0.38 * s, 0.09, 0.14), (0.16, 0.09, 0.25)), 'skin', f'foot.{k}')
    m.skin(tube([(0.24 * s, 1.24, 0.08), (0.46 * s, 1.0, 0.2), (0.4 * s, 0.98, 0.46)], [0.13, 0.1, 0.085], n=9), 'skin', f'arm.{k}', f'hand.{k}')
    m.skin(ellipsoid((0.39 * s, 0.98, 0.48), (0.1, 0.085, 0.1)), 'skin', f'hand.{k}')


m.plates([(0.44, 0.6, 0.2, 0.22), (0.58, 0.75, 0.25, 0.25), (0.73, 0.9, 0.265, 0.25), (0.88, 1.04, 0.25, 0.22),
          (1.02, 1.17, 0.21, 0.18), (1.15, 1.3, 0.17, 0.15), (1.28, 1.43, 0.14, 0.12), (1.41, 1.56, 0.12, 0.1)], 'belly')

# the lower jaw, the mouth and the teeth
m.add(ellipsoid((0, 1.72, 0.52), (0.22, 0.065, 0.3), (4, 0, 0), 12, 6), 'skin', 'jaw', True)
m.add(ellipsoid((0, 1.755, 0.53), (0.18, 0.045, 0.25), (4, 0, 0), 10, 5), 'mouth', 'jaw', True)
for s in (1, -1):
    m.add(tube([(0.13 * s, 1.8, 0.72), (0.135 * s, 1.69, 0.74)], [0.03, 0], 5, 3), 'white', 'head')
    m.add(tube([(0.2 * s, 1.8, 0.55), (0.21 * s, 1.71, 0.56)], [0.026, 0], 5, 3), 'white', 'head')
    # eyes, nostrils, cheek fins, horns
    m.add(ellipsoid((0.235 * s, 1.99, 0.45), (0.1, 0.12, 0.085), (0, 32 * s, 0), 14, 9), 'eye', 'head', True)
    m.add(ellipsoid((0.268 * s, 1.985, 0.505), (0.032, 0.085, 0.045), (0, 32 * s, 0), 10, 7), 'dark', 'head', True)
    m.add(ellipsoid((0.268 * s, 2.035, 0.535), (0.018, 0.02, 0.018), (0, 0, 0), 8, 5), 'white', 'head', True)
    m.add(ellipsoid((0.085 * s, 2.02, 0.835), (0.026, 0.018, 0.02), (0, 0, 0), 8, 5), 'dark', 'head', True)
    m.add(tube([(0.19 * s, 2.18, 0.1), (0.29 * s, 2.36, -0.04), (0.34 * s, 2.46, -0.26), (0.32 * s, 2.5, -0.42)], [0.085, 0.07, 0.045, 0], 7, 9), 'horn', 'head')
    for y, l in ((1.96, 0.26), (1.84, 0.2)):
        m.add(tube([(0.34 * s, y, 0.14), (0.46 * s, y + 0.02, 0.0), (0.4 * s + l * 0.6 * s, y + 0.05, -0.06 - l * 0.4)], [0.07, 0.05, 0], 5, 5, 0.45), 'wing', 'head')

# spikes from the head to the tail
def spike(at, size, back, bone):
    x, y, z = at
    m.add(tube([(x, y - size * 0.3, z), (x, y + size * 0.5, z - back * size * 0.4), (x, y + size, z - back * size)], [size * 0.42, size * 0.26, 0], 5, 4, 0.4), 'wing', bone)
for y, z, size, bone in ((2.27, 0.16, 0.2, 'head'), (2.2, -0.08, 0.2, 'head'), (1.98, -0.17, 0.18, 'head'), (1.66, -0.1, 0.16, 'neck'),
                         (1.42, -0.2, 0.17, 'chest'), (1.12, -0.29, 0.18, 'chest'), (0.82, -0.4, 0.18, 'hips')):
    m.add(tube([(0, y, z + 0.05), (0, y + size * 0.35, z - size * 0.7), (0, y + size * 0.3, z - size * 1.3)], [size * 0.5, size * 0.28, 0], 5, 4, 0.4), 'wing', bone)
spike((0, 0.62, -0.5), 0.17, 0.9, 'tail1')
spike((0.02, 0.45, -0.78), 0.14, 0.9, 'tail2')
spike((0.12, 0.3, -1.03), 0.11, 0.9, 'tail3')
m.add(tube([(0.46, 0.22, -1.31), (0.6, 0.31, -1.35), (0.8, 0.46, -1.36)], [0.03, 0.15, 0], 6, 7, 0.35), 'wing', 'tail4')  # tip

# claws
for s, k in ((1, 'l'), (-1, 'r')):
    for dx in (-0.09, 0.0, 0.09):
        m.add(tube([(0.38 * s + dx, 0.07, 0.35), (0.385 * s + dx * 1.15, 0.055, 0.43), (0.385 * s + dx * 1.2, 0.012, 0.48)], [0.042, 0.032, 0], 5, 4), 'horn', f'foot.{k}')
    for dx in (-0.05, 0.0, 0.05):
        m.add(tube([(0.39 * s + dx, 0.96, 0.55), (0.39 * s + dx, 0.93, 0.62), (0.39 * s + dx, 0.87, 0.64)], [0.03, 0.022, 0], 5, 4), 'horn', f'hand.{k}')

# wings: an arm, three fingers and skin between them
def wing(s, k):
    shoulder, wrist = np.array([0.16 * s, 1.3, -0.2]), np.array([0.7 * s, 1.95, -0.34])
    tips = [np.array(p) * [s, 1, 1] for p in ((1.42, 1.98, -0.4), (1.3, 1.36, -0.42), (0.82, 1.02, -0.4))]
    root = np.array([0.18 * s, 0.98, -0.3])
    m.add(tube([shoulder, (shoulder + wrist) / 2 + [0, 0.05, 0], wrist], [0.085, 0.06, 0.055], 6, 6), 'skin', f'wing.{k}', True)
    m.add(tube([wrist, wrist + [0.0, 0.1, 0.02], wrist + [-0.02 * s, 0.2, 0.06]], [0.05, 0.035, 0], 5, 4), 'horn', f'wing.{k}')
    for tip in tips:
        m.add(tube([wrist, (wrist + tip) / 2 + [0, 0.06, 0], tip], [0.045, 0.03, 0.008], 5, 7), 'skin', f'fan.{k}', True)
    v, f = [], []
    ends = [np.array(t) for t in tips] + [root]
    for a, b in zip(ends, ends[1:]):
        # a fan of triangles from the wrist to a hanging edge between two fingers
        n, base = 5, len(v)
        v.append(wrist)
        middle = (a + b) / 2
        dip = middle + (wrist - middle) * 0.26
        for i in range(n + 1):
            t = i / n
            v.append((1 - t) ** 2 * a + 2 * t * (1 - t) * dip + t * t * b)
        for i in range(n):
            f.append((base, base + 1 + i, base + 2 + i) if s > 0 else (base, base + 2 + i, base + 1 + i))
    v.append(shoulder)
    f.append((len(v) - 1, 0, len(v) - 2) if s < 0 else (len(v) - 1, len(v) - 2, 0))
    near = np.linalg.norm(root - wrist)
    def follow(p):
        if np.allclose(p, root) or np.allclose(p, shoulder):
            return {'chest': 1.0}
        t = np.clip(np.linalg.norm(p - root) / near, 0, 1)
        return {f'fan.{k}': t, 'chest': 1 - t} if p[1] < 1.1 and abs(p[0]) < 0.6 else {f'fan.{k}': 1.0}
    v = np.array(v)
    m.add((v, f), 'wing', follow, True, sheet=True)
wing(1, 'l')
wing(-1, 'r')


# ---------- moves ----------
def both(name, x, y, z):
    return {f'{name}.l': (x, y, z), f'{name}.r': (x, -y, -z)}


def idle(t):
    b = wave(t)
    late = wave(t, -0.12)
    return {
        'hips@': (0, 0.012 * b, 0), 'chest': (2 * b, 0, 0), 'neck': (-3 * late, 0, 0), 'head': (2.5 * late, 4 * wave(t, 0.25), 0), 'jaw': (3 + 2 * b, 0, 0),
        'tail1': (0, 9 * wave(t), 0), 'tail2': (0, 11 * wave(t, -0.12), 0), 'tail3': (0, 13 * wave(t, -0.24), 0), 'tail4': (0, 14 * wave(t, -0.36), 0),
        **both('wing', 0, 28, -10 + 9 * b), **both('fan', 0, 24, -14 + 9 * late), **both('arm', 5 * b, 0, 0), **both('hand', -6 * late, 0, 0),
    }


def attack(t):
    # Rears up and spreads the wings (to 0.4), throws the head forward and breathes (0.45 to 0.8).
    k = lambda *p: keys(t, *p)
    shake = 1.6 * wave(t * 9) * float(k((0, 0), (0.42, 0), (0.48, 1), (0.75, 1), (0.85, 0), (1, 0)))
    chest = k((0, 0), (0.36, -20), (0.48, 24), (0.78, 22), (1, 0))
    return {
        'hips@': (0, float(k((0, 0), (0.36, 0.05), (0.48, -0.06), (0.78, -0.06), (1, 0))), float(k((0, 0), (0.36, -0.1), (0.48, 0.16), (0.78, 0.16), (1, 0)))),
        'chest': (chest, 0, 0), 'neck': (float(k((0, 0), (0.36, -26), (0.48, 20), (0.78, 16), (1, 0))) + shake, 0, 0),
        'head': (float(k((0, 0), (0.36, 14), (0.48, -34), (0.78, -30), (1, 0))), shake, 0),
        'jaw': (float(k((0, 3), (0.3, 6), (0.46, 34), (0.78, 32), (0.9, 3), (1, 3))) + shake, 0, 0),
        'tail1': (float(k((0, 0), (0.36, 14), (0.48, -14), (0.78, -12), (1, 0))), 0, 0), 'tail2': (0, 10 * wave(t), 0),
        'tail3': (0, 14 * wave(t, -0.1), 0), 'tail4': (0, 16 * wave(t, -0.2), 0),
        **both('wing', 0, float(k((0, 28), (0.36, -8), (0.48, 34), (0.78, 30), (1, 28))), float(k((0, -10), (0.36, 24), (0.48, -26), (0.78, -20), (1, -10)))),
        **both('fan', 0, float(k((0, 24), (0.36, -4), (0.48, 16), (1, 24))), float(k((0, -14), (0.36, 10), (0.48, -10), (1, -14)))),
        **both('arm', float(k((0, 0), (0.36, -40), (0.48, 26), (0.78, 22), (1, 0))), 0, 0), **both('hand', float(k((0, 0), (0.36, -24), (0.48, 10), (1, 0))), 0, 0),
        **both('leg', -chest * 0.25, 0, 0), **both('foot', chest * 0.25, 0, 0),
    }


def hit(t):
    k = float(keys(t, (0, 0), (0.25, 1), (1, 0)))
    return {'hips@': (0, 0, -0.1 * k), 'chest': (-20 * k, 10 * k, 0), 'neck': (-14 * k, 0, 0), 'head': (-12 * k, 12 * k, 8 * k), 'jaw': (3 + 16 * k, 0, 0),
            **both('wing', 0, 28 - 22 * k, -10 + 24 * k), **both('fan', 0, 24, -14), **both('arm', -36 * k, 0, 0), 'tail1': (12 * k, 0, 0)}


def death(t):
    k = float(keys(t, (0, 0), (0.7, 1), (0.82, 0.96), (1, 1)))
    j = float(keys(t, (0, 0), (0.35, 1), (1, 1)))
    return {'root': (0, 0, 82 * k), 'root@': (0.1 * k, 0.32 * k, 0), 'chest': (14 * j, 0, 0), 'neck': (-30 * j, 0, 14 * k), 'head': (-14 * j, 0, 16 * k), 'jaw': (3 + 20 * j, 0, 0),
            'wing.l': (0, 28 + 40 * k, -10 - 60 * k), 'wing.r': (0, -28 - 10 * k, 10 + 20 * k), **both('fan', 0, 24 + 30 * k, -14),
            **both('arm', 30 * j, 0, 0), **both('leg', -28 * j, 0, 0), 'tail1': (0, 20 * j, 0), 'tail2': (0, 20 * j, 0)}


def defend(t):
    b = wave(t)
    return {'hips@': (0, -0.05 + 0.008 * b, -0.04), 'chest': (16 + 1.5 * b, 0, 0), 'neck': (8, 0, 0), 'head': (6 - 1.5 * b, 0, 0), 'jaw': (3, 0, 0),
            **both('wing', 0, -70 + 2 * b, -58), **both('fan', 0, -48 + 2 * b, 24), **both('arm', -30, 0, 0), **both('leg', -8, 0, 0), **both('foot', 8, 0, 0),
            'tail1': (0, 6 * b, 0), 'tail2': (0, 8 * b, 0), 'tail3': (0, 10 * b, 0)}


m.clip('idle', 2.4, idle, loop=True)
m.clip('attack', 1.7, attack)
m.clip('hit', 0.6, hit)
m.clip('death', 1.1, death)
m.clip('defend', 2.4, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/dragon.glb', triangles=2800)
