"""Our own fiend: a pot-bellied imp with ram's horns, bat ears, a wide grin and arms down to its
knees. It hops to its target and claws it.

    python fiend.py <output folder>      (see body.py for what it needs)
"""
import sys

import numpy as np

from body import Monster, both, box, ellipsoid, keys, ring, tube, wave

m = Monster('fiend', {
    'skin': ('#3a1450', '#a04fc8'), 'belly': ('#5a3466', '#e0a8dc'), 'wing': ('#2a0f3a', '#6e3a94'), 'horn': ('#5a4636', '#f0dcb8'),
    'eye': ('#ff9a1a', '#fff08a'), 'dark': ('#120714', '#33203c'), 'mouth': ('#4a0a1c', '#a82440'), 'white': ('#cfc8bd', '#ffffff'), 'gold': ('#7a5216', '#ffd566'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.55, 0), (0, 0.75, 0.02))
m.bone('chest', 'hips', (0, 0.88, 0), (0, 1.2, 0.02))
m.bone('head', 'chest', (0, 1.36, 0.06), (0, 1.75, 0.12))
m.bone('jaw', 'head', (0, 1.5, 0.12), (0, 1.44, 0.45))
tail = [(0, 0.5, -0.3), (0.05, 0.3, -0.62), (0.22, 0.28, -0.92), (0.4, 0.5, -1.08), (0.42, 0.78, -1.04)]
for i in range(4):
    m.bone(f'tail{i + 1}', f'tail{i}' if i else 'hips', tail[i], tail[i + 1])
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'ear.{k}', 'head', (0.44 * s, 1.74, 0.06), (0.9 * s, 1.94, -0.06))
    m.bone(f'leg.{k}', 'hips', (0.24 * s, 0.5, 0.02), (0.32 * s, 0.3, 0.1))
    m.bone(f'foot.{k}', f'leg.{k}', (0.33 * s, 0.22, 0.02), (0.36 * s, 0.07, 0.24))
    m.bone(f'arm.{k}', 'chest', (0.36 * s, 1.14, 0.02), (0.62 * s, 0.86, 0.06))
    m.bone(f'hand.{k}', f'arm.{k}', (0.63 * s, 0.84, 0.06), (0.68 * s, 0.5, 0.18))
    m.bone(f'wing.{k}', 'chest', (0.14 * s, 1.18, -0.28), (0.6 * s, 1.5, -0.44))

# the body, melted into one skin
m.skin(ellipsoid((0, 0.72, 0.04), (0.42, 0.37, 0.39)), 'skin', 'hips', 'chest')
m.skin(ellipsoid((0, 1.08, 0), (0.36, 0.28, 0.28)), 'skin', 'chest')
m.skin(ellipsoid((0, 1.72, 0.1), (0.5, 0.38, 0.4)), 'skin', 'head')
m.skin(ellipsoid((0, 1.6, 0.3), (0.38, 0.18, 0.26)), 'skin', 'head')
m.skin(tube([(0, 1.2, 0.0), (0, 1.5, 0.06)], [0.2, 0.2], n=5), 'skin', 'chest', 'head')
m.skin(tube(tail, [0.14, 0.085, 0.06, 0.045, 0.035], n=16), 'skin', 'tail1', 'tail2', 'tail3', 'tail4')
m.skin(ellipsoid((0, 1.72, 0.52), (0.09, 0.07, 0.1)), 'skin', 'head')   # nose
m.skin(ellipsoid((0, 1.88, 0.42), (0.13, 0.09, 0.1)), 'skin', 'head')   # between the brows
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(ellipsoid((0.21 * s, 1.93, 0.36), (0.19, 0.075, 0.12), (10, 0, 20 * s)), 'skin', 'head')   # angry brow
    m.skin(tube([(0.2 * s, 0.56, 0.02), (0.33 * s, 0.4, 0.12), (0.33 * s, 0.2, 0.0), (0.34 * s, 0.1, 0.06)], [0.2, 0.16, 0.1, 0.1], n=10), 'skin', 'hips', f'leg.{k}', f'foot.{k}')
    m.skin(ellipsoid((0.36 * s, 0.075, 0.17), (0.15, 0.075, 0.23), (0, 10 * s, 0)), 'skin', f'foot.{k}')
    m.skin(tube([(0.28 * s, 1.16, 0.02), (0.5 * s, 1.04, 0.02), (0.63 * s, 0.84, 0.05), (0.68 * s, 0.6, 0.14)], [0.15, 0.115, 0.09, 0.11], n=12), 'skin', 'chest', f'arm.{k}', f'hand.{k}')
    m.skin(ellipsoid((0.68 * s, 0.52, 0.17), (0.13, 0.14, 0.12)), 'skin', f'hand.{k}')

m.plates([(0.64, 0.8, 0.26, 0.27), (0.78, 0.94, 0.27, 0.24), (0.92, 1.08, 0.24, 0.18)], 'belly', 0.016)

# the grin: a dark wide mouth, the lower jaw and two rows of teeth
m.add(ellipsoid((0, 1.485, 0.235), (0.405, 0.095, 0.37), seg=16, rings=6), 'skin', 'jaw', True)
m.add(ellipsoid((0, 1.55, 0.25), (0.37, 0.05, 0.345), seg=16, rings=5), 'mouth', 'jaw', True)
def on_lip(a, r, z0=0.255):
    return np.array([np.sin(a) * r[0], 0, z0 + np.cos(a) * r[1]])
for i, a in enumerate(np.radians([-62, -42, -22, 0, 22, 42, 62])):
    x, _, z = on_lip(a, (0.392, 0.345))
    long = 0.17 if abs(i - 3) == 2 else 0.07
    m.add(tube([(x, 1.52, z), (x * 1.01, 1.52 + long * 0.6, z + 0.008), (x, 1.52 + long, z)], [0.035, 0.028, 0], 6, 4), 'white', 'jaw')
for a in np.radians([-52, -32, -11, 11, 32, 52]):
    x, _, z = on_lip(a, (0.352, 0.3))
    m.add(tube([(x, 1.59, z), (x, 1.52, z + 0.01)], [0.04, 0], 6, 3), 'white', 'head')

for s, k in ((1, 'l'), (-1, 'r')):
    # eyes
    m.add(ellipsoid((0.2 * s, 1.81, 0.42), (0.115, 0.1, 0.075), (0, 22 * s, 14 * s), 16, 9), 'eye', 'head', True)
    m.add(ellipsoid((0.195 * s, 1.805, 0.485), (0.024, 0.062, 0.022), (0, 22 * s, 0), 8, 7), 'dark', 'head', True)
    m.add(ellipsoid((0.04 * s, 1.735, 0.612), (0.02, 0.016, 0.014), seg=8, rings=5), 'dark', 'head', True)
    # ram's horns, curling back and round to the front
    m.add(tube([(0.2 * s, 2.02, 0.1), (0.34 * s, 2.24, 0.02), (0.56 * s, 2.28, -0.12), (0.72 * s, 2.1, -0.2), (0.72 * s, 1.9, -0.08), (0.64 * s, 1.86, 0.08), (0.6 * s, 1.93, 0.2)],
               [0.115, 0.11, 0.1, 0.085, 0.065, 0.045, 0], 8, 17), 'horn', 'head', True)
    m.add(ring(0.112, 0.022, (0.262 * s, 2.13, 0.065), (0, 0, -32 * s), 12, 4), 'gold', 'head', True)
    # ears: a leaf with a darker inside
    m.add(tube([(0.42 * s, 1.72, 0.08), (0.62 * s, 1.72, 0.04), (0.8 * s, 1.63, -0.02), (0.98 * s, 1.46, -0.08)], [0.07, 0.15, 0.1, 0], 8, 9, 0.35), 'skin', f'ear.{k}', True)
    m.add(tube([(0.5 * s, 1.72, 0.115), (0.64 * s, 1.71, 0.095), (0.8 * s, 1.625, 0.03), (0.9 * s, 1.54, -0.02)], [0.03, 0.09, 0.055, 0], 6, 7, 0.35), 'belly', f'ear.{k}', True)
    m.add(ring(0.05, 0.014, (0.8 * s, 1.52, -0.03), (90, 0, 0), 12, 5), 'gold', f'ear.{k}', True)
    # claws on hands and feet
    for i, dx in enumerate((-0.085, 0.0, 0.085)):
        m.add(tube([(0.68 * s + dx, 0.46, 0.2), (0.68 * s + dx * 1.25, 0.33, 0.26), (0.68 * s + dx * 1.2, 0.2, 0.22)], [0.045, 0.036, 0], 5, 4), 'horn', f'hand.{k}')
        m.add(tube([(0.37 * s + dx * 1.2, 0.07, 0.34), (0.375 * s + dx * 1.35, 0.06, 0.42), (0.38 * s + dx * 1.35, 0.01, 0.47)], [0.042, 0.032, 0], 5, 4), 'horn', f'foot.{k}')
    m.add(tube([(0.57 * s, 0.56, 0.22), (0.5 * s, 0.46, 0.29), (0.5 * s, 0.36, 0.28)], [0.04, 0.03, 0], 6, 5), 'horn', f'hand.{k}')
    m.add(ring(0.11, 0.03, (0.665 * s, 0.7, 0.115), (-20, 0, -10 * s), 12, 5), 'gold', f'hand.{k}', True)
    for y, z in ((1.24, 0.02), (1.14, -0.08)):   # shoulder spikes
        m.add(tube([(0.4 * s, y - 0.04, z), (0.5 * s, y + 0.1, z - 0.04), (0.53 * s, y + 0.2, z - 0.06)], [0.05, 0.034, 0], 6, 4), 'horn', f'arm.{k}')
# a belt with a gold plate
m.add(ring(0.385, 0.04, (0, 0.56, 0.035), (6, 0, 0), 20, 5), 'dark', 'hips', True)
m.add(ellipsoid((0, 0.545, 0.44), (0.12, 0.095, 0.035), (6, 0, 0), 14, 7), 'gold', 'hips', True)
m.add(box((0, 0.4, 0.395), (0.3, 0.3, 0.03), (12, 0, 0), 0.01, 1.2), 'wing', 'hips')
m.add(tube([(0.42, 0.74, -1.04), (0.41, 0.86, -1.02), (0.38, 1.06, -0.98)], [0.03, 0.13, 0], 6, 7, 0.35), 'horn', 'tail4')

# small torn wings
def wing(s, k):
    root, wrist, low = np.array([0.14 * s, 1.22, -0.26]), np.array([0.56 * s, 1.56, -0.44]), np.array([0.16 * s, 0.9, -0.36])
    tips = [np.array(p) * [s, 1, 1] for p in ((1.0, 1.5, -0.5), (0.92, 1.12, -0.52), (0.6, 0.86, -0.48))]
    m.add(tube([root, (root + wrist) / 2 + [0, 0.05, 0], wrist], [0.06, 0.045, 0.04], 6, 5), 'skin', f'wing.{k}', True)
    m.add(tube([wrist, wrist + [0.02 * s, 0.09, 0], wrist + [0.0, 0.17, 0.04]], [0.035, 0.026, 0], 5, 4), 'horn', f'wing.{k}')
    v, f = [], []
    ends = tips + [low]
    for tip in tips:
        m.add(tube([wrist, (wrist + tip) / 2 + [0, 0.03, 0], tip], [0.03, 0.02, 0.006], 5, 5), 'skin', f'wing.{k}', True)
    for a, b in zip(ends, ends[1:]):
        n, base = 5, len(v)
        v.append(wrist)
        dip = (a + b) / 2 + (wrist - (a + b) / 2) * 0.34
        for i in range(n + 1):
            t = i / n
            v.append((1 - t) ** 2 * a + 2 * t * (1 - t) * dip + t * t * b)
        for i in range(n):
            f.append((base, base + 1 + i, base + 2 + i) if s > 0 else (base, base + 2 + i, base + 1 + i))
    m.add((np.array(v), f), 'wing', f'wing.{k}', True, sheet=True)
wing(1, 'l')
wing(-1, 'r')


# ---------- moves ----------
def tail_sway(t, much=1.0):
    return {f'tail{i + 1}': (0, much * (8 + 4 * i) * wave(t, -0.12 * i), 0) for i in range(4)}


def idle(t):
    b, late = wave(t), wave(t, -0.15)
    fidget = max(0, wave(t * 2, 0.1)) ** 2
    return {
        'hips@': (0, 0.012 * b, 0), 'hips': (6, 0, 0), 'chest': (6 + 2 * b, 0, 0), 'head': (-10 - 2 * late, 5 * wave(t, 0.25), 6 * wave(t, 0.1)), 'jaw': (4 + 4 * late, 0, 0),
        **both('ear', 0, 0, 7 * late), **both('arm', -12 + 3 * b, 0, 4 + 2 * b), **both('hand', -18 - 12 * fidget, 0, 0), **both('leg', -6, 0, 0),
        **both('wing', 0, 16 * b, 6 * b), **tail_sway(t),
    }


def run(t):
    # Bounding on all fours: arms and legs swing in turn.
    a = wave(t)
    return {
        'root@': (0, 0.1 * abs(wave(t / 2 * 2)), 0), 'hips': (30, 0, 0), 'chest': (14, 8 * a, 0), 'head': (-44, -6 * a, 0), 'jaw': (12, 0, 0),
        'arm.l': (-40 + 48 * a, 0, 8), 'arm.r': (-40 - 48 * a, 0, -8), **both('hand', -26, 0, 0),
        'leg.l': (-34 - 38 * a, 0, 0), 'leg.r': (-34 + 38 * a, 0, 0), 'foot.l': (10 + 16 * a, 0, 0), 'foot.r': (10 - 16 * a, 0, 0),
        **both('ear', 0, 26, 12), **both('wing', 0, 26, 0), **tail_sway(t, 0.6),
    }


def attack(t):
    # Crouches with both claws up (to 0.34), tears down with one and then the other.
    k = lambda *p: float(keys(t, *p))
    r = k((0, 0), (0.32, -1), (0.45, 1), (0.6, 0.7), (1, 0))
    l = k((0, 0), (0.34, -0.7), (0.5, -1), (0.63, 1), (0.8, 0.5), (1, 0))
    jump = k((0, 0), (0.3, 0), (0.42, 1), (0.52, 0), (1, 0))
    crouch = k((0, 0), (0.28, 1), (0.42, 0), (0.54, 0.7), (1, 0))
    arm = lambda v: -12 + (-150 * -v if v < 0 else -28 * v)
    return {
        'root@': (0, 0.16 * jump + 0.05 * k((0, 0), (0.42, 0), (0.54, 1), (0.8, 1), (1, 0)), 0.1 * k((0, 0), (0.45, 1), (0.75, 1), (1, 0))), 'hips@': (0, -0.08 * crouch, 0), 'hips': (6 + 12 * max(r, 0), 0, 0),
        'chest': (6 + 16 * max(r, l, 0) - 10 * max(-r, 0), 22 * (r - l) * 0.6, 0), 'head': (-10 - 10 * max(r, l, 0), -12 * (r - l) * 0.6, 0), 'jaw': (6 + 24 * k((0, 0), (0.3, 0.4), (0.45, 1), (0.7, 1), (1, 0)), 0, 0),
        'arm.r': (arm(r), 26 * max(r, 0), -10 + 6 * max(-r, 0)), 'arm.l': (arm(l), -26 * max(l, 0), 10 - 6 * max(-l, 0)),
        'hand.r': (-18 + 8 * r, 0, 0), 'hand.l': (-18 + 8 * l, 0, 0),
        **both('leg', -6 - 26 * crouch, 0, 0), **both('foot', 26 * crouch, 0, 0), **both('ear', 0, 20 * max(r, l, 0), 8), **both('wing', 0, -30 * jump, 24 * jump), **tail_sway(t, 1.6),
    }


def hit(t):
    k = float(keys(t, (0, 0), (0.24, 1), (1, 0)))
    return {'hips@': (0, 0, -0.1 * k), 'hips': (6 - 14 * k, 0, 0), 'chest': (6 - 16 * k, 10 * k, 0), 'head': (-10 - 14 * k, 12 * k, 10 * k), 'jaw': (4 + 22 * k, 0, 0),
            **both('arm', -12 - 30 * k, 0, 4 + 26 * k), **both('hand', -18, 0, 0), **both('ear', 0, 0, -24 * k), **both('leg', -6, 0, 0), **both('wing', 0, 0, 20 * k)}


def death(t):
    # Spins once on its heels and falls flat on its face.
    f = float(keys(t, (0, 0), (0.35, 0.12), (0.72, 1), (0.82, 0.94), (1, 1)))
    d = float(keys(t, (0, 0), (0.45, 1), (1, 1)))
    return {'root': (84 * f, 0, 0), 'root@': (0, 0.42 * f, -0.2 * f), 'hips': (6, 0, 14 * d * (1 - f)), 'chest': (6 - 6 * f, 0, 0), 'head': (-10 - 26 * f, 26 * f, 16 * d * (1 - f)), 'jaw': (4 + 18 * d, 0, 0),
            **both('arm', -12 - 120 * f, 0, 4 + 34 * f), **both('hand', -18 + 10 * f, 0, 0), **both('ear', 0, 0, -20 * d), **both('leg', -6 + 6 * f, 0, 4 * f), **both('foot', 30 * f, 0, 0),
            **both('wing', 0, 30 * f, -20 * f), 'tail1': (-40 * f, 0, 0), 'tail2': (0, 16 * d, 0)}


def defend(t):
    b = wave(t)
    return {'hips@': (0, -0.07 + 0.008 * b, 0), 'hips': (10, 0, 0), 'chest': (14 + b, 0, 0), 'head': (-8 - b, 0, 0), 'jaw': (2, 0, 0),
            **both('arm', -96 + 2 * b, -20, 4), **both('hand', -34, -34, 0), **both('ear', 0, 14, -14 + 3 * b), **both('leg', -24, 0, 0), **both('foot', 14, 0, 0),
            **both('wing', 0, -24 + 4 * b, 0), **tail_sway(t, 0.7)}


m.clip('idle', 2.4, idle, loop=True)
m.clip('run', 0.6, run, loop=True)
m.clip('attack', 1.2, attack)
m.clip('hit', 0.6, hit)
m.clip('death', 1.1, death)
m.clip('defend', 2.4, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/fiend.glb', triangles=2400)
