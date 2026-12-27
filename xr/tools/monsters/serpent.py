"""Our own sea serpent: a long neck rising out of a ring of its own body, a fan of fins round its
head and a finned back. It rears up and breathes water.

    python serpent.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, cone, curve, ellipsoid, eyes, feather, keys, tube, wave

m = Monster('serpent', {
    'skin': ('#0f4a5a', '#3fb8b0'), 'belly': ('#8a9a6a', '#f4f6c8'), 'fin': ('#2a3a9a', '#8aa8ff'), 'horn': ('#6a6250', '#f6efd8'), 'spot': ('#0a3040', '#1f7a88'),
    'eye': ('#e8b01a', '#fff6a0'), 'dark': ('#08121a', '#24363e'), 'mouth': ('#5a1030', '#d0587a'), 'white': ('#cfc8bd', '#ffffff'),
})

# The body: a ring on the ground, then up through the middle.
ground = [(0.62 * np.sin(a) * (1 - 0.12 * q), 0.215 - 0.06 * (1 - q), -0.62 * np.cos(a) * (1 - 0.12 * q)) for q in np.linspace(0, 1, 9) for a in [np.radians(150 - 390 * q)]]
neck = [(0, 0.34, -0.34), (0, 0.72, -0.4), (0, 1.12, -0.26), (0, 1.5, -0.04), (0, 1.86, 0.1)]
m.bone('root', None, (0, 0, 0))
m.bone('coil', 'root', (0, 0.17, 0), (0.6, 0.17, 0))
m.bone('tip', 'coil', ground[0], np.array(ground[0]) + [0.1, 0.3, 0.3])
for i in range(4):
    m.bone(f'neck{i + 1}', f'neck{i}' if i else 'root', neck[i], neck[i + 1])
m.bone('head', 'neck4', (0, 1.88, 0.12), (0, 2.0, 0.6))
m.bone('jaw', 'head', (0, 1.83, 0.2), (0, 1.74, 0.62))
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'fan.{k}', 'head', (0.2 * s, 1.92, 0.06), (0.6 * s, 2.1, -0.1))
    m.bone(f'arm.{k}', 'neck3', (0.2 * s, 1.12, -0.2), (0.6 * s, 0.9, 0.0))

m.skin(tube(ground, [0.05, 0.11, 0.155, 0.18, 0.2, 0.215, 0.225, 0.235, 0.24], 12, 34), 'skin', 'coil')
m.skin(tube([ground[-1], (0.1, 0.24, -0.44)] + neck, [0.24, 0.24, 0.24, 0.225, 0.21, 0.175, 0.15], 12, 24), 'skin', 'coil', 'neck1', 'neck2', 'neck3', 'neck4')
m.skin(tube([ground[0], (0.36, 0.3, 0.72), (0.42, 0.52, 0.78)], [0.06, 0.05, 0.035], n=7), 'skin', 'tip', 'coil')
m.skin(ellipsoid((0, 1.98, 0.18), (0.25, 0.22, 0.28)), 'skin', 'head')
m.skin(ellipsoid((0, 1.95, 0.44), (0.17, 0.115, 0.27)), 'skin', 'head')
m.skin(ellipsoid((0, 2.02, 0.62), (0.115, 0.07, 0.1)), 'skin', 'head')
for s in (1, -1):
    m.skin(ellipsoid((0.13 * s, 2.13, 0.32), (0.09, 0.05, 0.14), (10, 0, -16 * s)), 'skin', 'head')
m.plates([(y, y + 0.17, 0.15 - 0.012 * i, 0.145 - 0.012 * i) for i, y in enumerate((0.52, 0.67, 0.82, 0.97, 1.12, 1.27, 1.42, 1.57, 1.7))], 'belly', 0.02)

eyes(m, (0.165, 2.06, 0.38), (0.062, 0.066, 0.05), (0, 48, 8), pupil=(0.3, 0.85))
m.add(ellipsoid((0, 1.835, 0.42), (0.145, 0.05, 0.25), (6, 0, 0), 12, 6), 'belly', 'jaw', True)
m.add(ellipsoid((0, 1.86, 0.43), (0.115, 0.034, 0.21), (6, 0, 0), 10, 5), 'mouth', 'jaw', True)
for s in (1, -1):
    for z, l in ((0.62, 0.13), (0.52, 0.08), (0.42, 0.07)):
        cone(m, (0.115 * s * (1 if z < 0.6 else 0.8), 1.89, z), (0.12 * s * (1 if z < 0.6 else 0.8), 1.89 - l, z + 0.02), 0.024, 'white', 'head', sides=5, n=3)
    m.add(ellipsoid((0.05 * s, 2.06, 0.69), (0.018, 0.014, 0.014), seg=6, rings=4), 'dark', 'head')
    m.add(tube([(0.14 * s, 2.15, 0.1), (0.2 * s, 2.36, -0.04), (0.18 * s, 2.52, -0.26)], [0.06, 0.045, 0], 6, 6), 'horn', 'head', True)
    m.add(tube([(0.1 * s, 1.93, 0.64), (0.26 * s, 1.84, 0.74), (0.36 * s, 1.92, 0.7), (0.46 * s, 2.0, 0.58)], [0.022, 0.018, 0.014, 0], 5, 8), 'fin', 'head')   # whiskers

def sail(points, tips, bones, r=0.022, slot='fin', ray='spot'):
    """Rays with thin skin between them; bones: one for each ray."""
    points, tips = [np.array(p, float) for p in points], [np.array(p, float) for p in tips]
    for p, q, b in zip(points, tips, bones):
        m.add(tube([p, (p + q) / 2, q], [r, r * 0.8, 0], 5, 4), ray, b)
    for i in range(len(points) - 1):
        p0, p1, q0, q1 = points[i], points[i + 1], tips[i] * 0.95 + points[i] * 0.05, tips[i + 1] * 0.95 + points[i + 1] * 0.05
        low = (q0 + q1) / 2 * 0.76 + (p0 + p1) / 2 * 0.24
        side = np.cross(q0 - p0, p1 - p0)
        side = side / max(np.linalg.norm(side), 1e-6) * 0.005
        v = np.array([p0, p1, q1, low, q0])
        first = {tuple(np.round(x, 5)) for y in (p0, q0) for x in (y + side, y - side)}
        def follow(p, a=bones[i], b=bones[i + 1], first=first):
            return {a: 1.0} if a == b or tuple(np.round(p, 5)) in first else {b: 1.0}
        m.add((np.vstack([v + side, v - side]), [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5), (0, 4, 9, 5), (4, 3, 8, 9), (3, 2, 7, 8), (2, 1, 6, 7)]), slot, follow)

for s, k in ((1, 'l'), (-1, 'r')):
    c = np.array([0.2 * s, 1.95, 0.08])
    sail([c + [0.02 * s, 0.06, 0], c + [0.02 * s, 0.03, 0], c, c + [0.0, -0.05, 0], c + [-0.02 * s, -0.09, 0]],
         [c + np.array(d) * [s, 1, 1] for d in ((0.22, 0.46, -0.2), (0.42, 0.3, -0.18), (0.5, 0.06, -0.16), (0.42, -0.18, -0.14), (0.24, -0.34, -0.1))], [f'fan.{k}'] * 5, 0.026)
    # two fins like arms
    a = np.array([0.17 * s, 1.16, -0.2])
    m.add(tube([a, a + [0.16 * s, -0.08, 0.06], a + [0.28 * s, -0.12, 0.14]], [0.09, 0.07, 0.05], 7, 5), 'skin', f'arm.{k}', True)
    w = a + [0.27 * s, -0.12, 0.13]
    sail([w, w, w, w], [w + np.array(d) * [s, 1, 1] for d in ((0.38, 0.16, 0.04), (0.44, -0.08, 0.1), (0.34, -0.3, 0.12), (0.12, -0.38, 0.1))], [f'arm.{k}'] * 4, 0.026)
# the fin down the back of the neck: it follows the neck's bones
line = curve([(p[0], p[1], p[2]) for p in neck], 9)
rays, ends, bones = [], [], []
for i, p in enumerate(line):
    d = line[min(i + 1, 8)] - line[max(i - 1, 0)]
    d /= np.linalg.norm(d)
    back = np.cross(d, [1, 0, 0]) * -1
    back = back if back[2] < 0 else -back
    r = (0.2, 0.2, 0.2, 0.19, 0.18, 0.17, 0.15, 0.14, 0.13)[i]
    rays.append(p + back * r * 0.86)
    ends.append(p + back * (r + (0.12, 0.2, 0.28, 0.32, 0.32, 0.3, 0.26, 0.2, 0.14)[i]) + d * 0.12)
    bones.append(f'neck{min(4, 1 + i // 2)}')
sail(rays, ends, bones, 0.026)
# spots and small fins on the coil, a leaf at the tail's end
c = curve(ground, 40)
for i in range(6, 39, 4):
    p = c[i]
    out = p * [1, 0, 1] / np.linalg.norm(p * [1, 0, 1])
    r = 0.12 + 0.11 * i / 40
    m.add(ellipsoid(p + out * r * 0.72 + [0, r * 0.62, 0], (0.075, 0.05, 0.075), seg=8, rings=5), 'spot', 'coil', True)
    if i % 8 == 2:
        cone(m, p + [0, r * 0.8, 0], p + [0, r + 0.17, 0] + out * 0.02, 0.07, 'fin', 'coil', sides=5, n=4, flat=0.35)
t = np.array([0.42, 0.5, 0.78])
for d in ((0.18, 0.3, 0.02), (0.0, 0.4, 0.1), (-0.16, 0.28, 0.08)):
    feather(m, t, t + d, 0.075, 'fin', 'tip', 0, 0.25, 6, 5)


# ---------- moves ----------
def necks(t, a, w, much=5.0):
    """The neck: a bend for each bone, with a slow swing on top."""
    return {f'neck{i + 1}': (a[i] + 0.4 * much * wave(t, -0.1 * i), much * 0.7 * wave(t, 0.2 - 0.12 * i) * w, much * wave(t, -0.12 * i) * w) for i in range(4)}


def idle(t):
    b, late = wave(t), wave(t, -0.4)
    return {**necks(t, (0, 0, 0, 0), 1), 'head': (3 * late, 7 * wave(t, 0.1), -6 * wave(t, -0.3)), 'jaw': (3 + 3 * b, 0, 0), **both('fan', 0, 10 * b, 5 * late), **both('arm', 0, 10 * wave(t, 0.1), 12 * late), 'coil': (0, 3 * wave(t, 0.3), 0), 'tip': (10 * wave(t, 0.2), 0, 16 * b)}


def attack(t):
    # Draws back into an S (to 0.38), throws the head forward and breathes (0.46 to 0.8).
    k = lambda *p: float(keys(t, *p))
    back, out = k((0, 0), (0.36, 1), (0.46, 0), (1, 0)), k((0, 0), (0.37, 0), (0.47, 1), (0.78, 0.95), (1, 0))
    shake = 1.6 * wave(t * 9) * k((0, 0), (0.44, 0), (0.5, 1), (0.76, 1), (0.84, 0), (1, 0))
    return {'neck1': (-14 * back + 10 * out, 0, 0), 'neck2': (-22 * back + 12 * out, 0, 0), 'neck3': (12 * back + 8 * out, 0, 0), 'neck4': (24 * back - 6 * out + shake, 0, 0), 'head': (6 * back - 14 * out, shake, 0), 'jaw': (3 + 8 * back + 32 * out, 0, 0),
            **both('fan', 0, -34 * back + 20 * out, 10 * back), **both('arm', 0, -24 * back + 26 * out, 30 * back - 10 * out), 'tip': (0, 0, 26 * wave(t * 2))}


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'neck1': (-6 * k, 0, 5 * k), 'neck2': (-10 * k, 0, 6 * k), 'neck3': (-12 * k, 8 * k, 6 * k), 'neck4': (-10 * k, 8 * k, 0), 'head': (-8 * k, 14 * k, 14 * k), 'jaw': (3 + 24 * k, 0, 0), **both('fan', 0, 24 * k, -14 * k), **both('arm', 0, 0, 26 * k), 'tip': (0, 0, 30 * k)}


def defend(t):
    # Sinks down behind its arm fins and the spread fan.
    b = wave(t)
    return {'neck1': (-20, 0, 0), 'neck2': (-18, 0, 3 * b), 'neck3': (40 + b, 0, 0), 'neck4': (30, 0, 0), 'head': (-34 - b, 0, 0), 'jaw': (2, 0, 0), **both('fan', 0, -30 + 4 * b, 0), **both('arm', -10, -64 + 3 * b, 6), 'tip': (0, 0, 14 * b)}


m.clip('idle', 3.6, idle, loop=True)
m.clip('attack', 1.6, attack)
m.clip('hit', 0.6, hit)
m.clip('defend', 3.0, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/serpent.glb', triangles=2500)
