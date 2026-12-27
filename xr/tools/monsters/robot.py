"""Our own machine: a stout workshop guardian with a round boiler, two lens eyes, a clamp for a left
hand and a cannon for a right one. It raises the cannon and shoots.

    python robot.py <output folder>      (see body.py for what it needs)
"""
import sys

from body import Monster, both, box, ellipsoid, keys, lathe, ring, rot, tube, wave

m = Monster('robot', {
    'paint': ('#7a3a12', '#f0913a'), 'metal': ('#4a5058', '#d5dbe2'), 'dark': ('#14171c', '#3b424c'), 'glow': ('#1fb5d8', '#c9fbff'), 'trim': ('#6b5a2a', '#ffe08a'),
})

m.bone('root', None, (0, 0, 0))
m.bone('hips', 'root', (0, 0.62, 0), (0, 0.8, 0))
m.bone('chest', 'hips', (0, 0.82, 0), (0, 1.5, 0))
m.bone('head', 'chest', (0, 1.72, 0), (0, 2.1, 0))
m.bone('jaw', 'head', (0, 1.86, 0.1), (0, 1.84, 0.34))
for s, k in ((1, 'l'), (-1, 'r')):
    m.bone(f'leg.{k}', 'hips', (0.27 * s, 0.6, 0), (0.29 * s, 0.34, 0.02))
    m.bone(f'foot.{k}', f'leg.{k}', (0.3 * s, 0.24, 0), (0.3 * s, 0.08, 0.2))
    m.bone(f'arm.{k}', 'chest', (0.6 * s, 1.5, 0), (0.78 * s, 1.18, 0))
    m.bone(f'hand.{k}', f'arm.{k}', (0.79 * s, 1.14, 0), (0.82 * s, 0.75, 0.02))
m.bone('claw1', 'hand.l', (0.75, 0.72, 0.02))
m.bone('claw2', 'hand.l', (0.89, 0.72, 0.02))
m.bone('muzzle', 'hand.r', (-0.82, 0.52, 0.02))

# rubber joints, one skin
m.skin(tube([(0, 0.5, 0), (0, 0.7, 0), (0, 0.95, 0)], [0.3, 0.27, 0.3], n=8), 'dark', 'hips', 'chest')
m.skin(tube([(0, 1.6, 0), (0, 1.85, 0)], [0.2, 0.2], n=5), 'dark', 'chest', 'head')
for s, k in ((1, 'l'), (-1, 'r')):
    m.skin(tube([(0.2 * s, 0.64, 0), (0.28 * s, 0.45, 0.02), (0.3 * s, 0.2, 0)], [0.15, 0.12, 0.13], n=8), 'dark', 'hips', f'leg.{k}', f'foot.{k}')
    m.skin(tube([(0.4 * s, 1.48, 0), (0.64 * s, 1.47, 0), (0.79 * s, 1.18, 0), (0.81 * s, 1.0, 0.01)], [0.14, 0.14, 0.11, 0.12], n=10), 'dark', 'chest', f'arm.{k}', f'hand.{k}')

# the boiler
m.add(lathe([(0, 0.76), (0.36, 0.76), (0.5, 0.9), (0.57, 1.12), (0.56, 1.36), (0.46, 1.56), (0.28, 1.66), (0, 1.68)], seg=24), 'paint', 'chest', True)
m.add(ring(0.575, 0.035, (0, 1.2, 0), seg=24, sides=5), 'metal', 'chest', True)
m.add(ring(0.505, 0.03, (0, 0.91, 0), seg=24, sides=5), 'metal', 'chest', True)
m.add(ring(0.25, 0.05, (0, 1.24, 0.53), (90, 0, 0), 20), 'trim', 'chest', True)
m.add(ellipsoid((0, 1.24, 0.5), (0.215, 0.215, 0.08), seg=18, rings=8), 'glow', 'chest', True)
for a in (0, 45, 90, 135):   # bars over the furnace window
    d = rot(z=a) @ [0.215, 0, 0]
    m.add(tube([(-d[0], 1.24 - d[1], 0.58), (0, 1.24, 0.605), (d[0], 1.24 + d[1], 0.58)], [0.014, 0.018, 0.014], 5, 5), 'dark', 'chest')
for x in (-0.33, -0.2, 0.2, 0.33):
    m.add(ellipsoid((x, 1.02, 0.47 - abs(x) * 0.42), (0.03, 0.03, 0.025), seg=8, rings=5), 'trim', 'chest', True)
m.add(box((0, 0.6, 0.02), (0.62, 0.17, 0.46), bevel=0.05), 'metal', 'hips')
m.add(box((0, 0.58, 0.27), (0.2, 0.2, 0.06), bevel=0.02, taper=1.25), 'trim', 'hips')
# the back: a pack and two chimneys
m.add(box((0, 1.26, -0.5), (0.56, 0.5, 0.24), bevel=0.05), 'metal', 'chest')
for s, top in ((1, 2.1), (-1, 1.92)):
    m.add(tube([(0.18 * s, 1.4, -0.56), (0.2 * s, 1.7, -0.6), (0.22 * s, top, -0.6)], [0.075, 0.075, 0.075], 9, 5), 'dark', 'chest', True)
    m.add(ring(0.075, 0.032, (0.22 * s, top, -0.6), seg=10), 'trim', 'chest', True)

# the head: a bucket with two lenses of different size
m.add(lathe([(0, 1.76), (0.33, 1.76), (0.36, 1.82), (0.36, 2.05), (0.31, 2.2), (0.18, 2.3), (0, 2.33)], seg=22), 'paint', 'head', True)
m.add(ring(0.365, 0.028, (0, 2.08, 0), seg=22), 'metal', 'head', True)
m.add(box((0, 2.02, 0.29), (0.6, 0.25, 0.2), bevel=0.05), 'dark', 'head')
for x, r in ((0.145, 0.115), (-0.15, 0.09)):
    m.add(ring(r, 0.03, (x, 2.02, 0.4), (90, 0, 0), 16), 'trim', 'head', True)
    m.add(ellipsoid((x, 2.02, 0.39), (r, r, 0.05), seg=14, rings=7), 'glow', 'head', True)
m.add(box((0, 1.82, 0.25), (0.42, 0.1, 0.26), bevel=0.03), 'metal', 'jaw')
for x in (-0.13, -0.045, 0.045, 0.13):
    m.add(box((x, 1.82, 0.385), (0.035, 0.07, 0.012)), 'dark', 'jaw')
for s in (1, -1):
    m.add(lathe([(0, 0), (0.12, 0), (0.12, 0.05), (0.07, 0.1), (0, 0.1)], (0.34 * s, 2.0, 0), (0, 0, -90 * s), 14), 'metal', 'head', True)
m.add(tube([(-0.42, 2.03, 0), (-0.46, 2.3, -0.04), (-0.44, 2.52, -0.06)], [0.022, 0.016, 0.014], 6, 6), 'metal', 'head', True)
m.add(ellipsoid((-0.44, 2.55, -0.06), (0.05, 0.05, 0.05), seg=10, rings=7), 'glow', 'head', True)

for s, k in ((1, 'l'), (-1, 'r')):
    # shoulders, knees and boots
    m.add(ellipsoid((0.66 * s, 1.53, 0), (0.24, 0.22, 0.27), (0, 0, -22 * s), 16, 9), 'paint', f'arm.{k}', True)
    m.add(ring(0.215, 0.032, (0.7 * s, 1.44, 0), (0, 0, -22 * s), 16, 5), 'metal', f'arm.{k}', True)
    m.add(ellipsoid((0.29 * s, 0.42, 0.12), (0.11, 0.11, 0.07), seg=12, rings=7), 'metal', f'leg.{k}', True)
    m.add(lathe([(0, 0.12), (0.2, 0.12), (0.185, 0.24), (0.155, 0.32), (0, 0.33)], (0.3 * s, 0, 0), seg=16), 'paint', f'foot.{k}', True)
    m.add(box((0.31 * s, 0.09, 0.1), (0.34, 0.17, 0.56), bevel=0.05, taper=0.82), 'paint', f'foot.{k}')
    m.add(box((0.31 * s, 0.09, 0.36), (0.3, 0.12, 0.08), bevel=0.03), 'metal', f'foot.{k}')
# the left hand: a cuff and a clamp of three fingers
m.add(lathe([(0, 0.72), (0.18, 0.72), (0.2, 0.82), (0.165, 1.06), (0, 1.08)], (0.82, 0, 0.01), seg=16), 'paint', 'hand.l', True)
m.add(ring(0.185, 0.03, (0.82, 0.76, 0.01), seg=16), 'trim', 'hand.l', True)
m.add(tube([(0.75, 0.74, 0.02), (0.66, 0.62, 0.04), (0.72, 0.47, 0.05), (0.79, 0.44, 0.05)], [0.055, 0.065, 0.05, 0.02], 6, 8), 'metal', 'claw1')
for z in (-0.08, 0.1):
    m.add(tube([(0.89, 0.74, z), (0.99, 0.62, z), (0.93, 0.47, z), (0.86, 0.44, z)], [0.05, 0.058, 0.045, 0.02], 6, 8), 'metal', 'claw2')
# the right hand: the cannon
m.add(lathe([(0, 1.1), (0.15, 1.08), (0.22, 0.98), (0.225, 0.78), (0.19, 0.72), (0.15, 0.7), (0.15, 0.6), (0.21, 0.52), (0.21, 0.47), (0.14, 0.47), (0.12, 0.6), (0, 0.6)], (-0.82, 0, 0.02), seg=18), 'metal', 'hand.r', True)
m.add(ring(0.225, 0.035, (-0.82, 0.92, 0.02), seg=18), 'paint', 'hand.r', True)
m.add(ring(0.225, 0.035, (-0.82, 0.8, 0.02), seg=18), 'paint', 'hand.r', True)
m.add(ellipsoid((-0.82, 0.56, 0.02), (0.125, 0.06, 0.125), seg=12, rings=6), 'glow', 'hand.r', True)
m.add(box((-1.03, 0.9, 0.02), (0.08, 0.2, 0.12), bevel=0.02), 'trim', 'hand.r')


# ---------- moves ----------
def idle(t):
    b, late = wave(t), wave(t, -0.15)
    return {
        'hips@': (0, 0.012 * b, 0), 'chest': (0, 3 * wave(t), 0), 'head': (2 * late, 14 * wave(t, 0.2), 0), 'jaw': (2 + 2 * late, 0, 0),
        'arm.l': (4 * b, 0, 5 + 2 * late), 'arm.r': (-4 * b, 0, -5 - 2 * late), **both('hand', -14 - 3 * late, 0, 0),
        'claw1': (0, 0, -8 * max(0, wave(t * 2))), 'claw2': (0, 0, 8 * max(0, wave(t * 2))),
    }


def attack(t):
    # Leans back and lifts the cannon (to 0.4), shoots (0.45), the blow pushes it back.
    k = lambda *p: float(keys(t, *p))
    kick = k((0, 0), (0.44, 0), (0.5, 1), (0.72, 0.15), (1, 0))
    aim = k((0, 0), (0.32, 1), (0.78, 1), (1, 0))
    hum = 1.2 * wave(t * 14) * k((0, 0), (0.25, 0), (0.42, 1), (0.45, 0), (1, 0))
    return {
        'hips@': (0, -0.05 * aim, -0.12 * kick), 'chest': (-3 * aim - 12 * kick, 16 * aim, hum), 'head': (3 * aim + 8 * kick, -14 * aim, 0), 'jaw': (2 + 14 * kick, 0, 0),
        'arm.r': (-52 * aim - 14 * kick, -8 * aim, -5), 'hand.r': (-14 - 22 * aim, 0, 0), 'arm.l': (16 * aim, 0, 5 + 14 * aim), 'hand.l': (-14 - 40 * aim, 0, 0),
        'claw1': (0, 0, -14 * aim), 'claw2': (0, 0, 14 * aim),
        'leg.l': (-14 * aim, 0, 0), 'foot.l': (14 * aim, 0, 0), 'leg.r': (14 * aim, 0, 0), 'foot.r': (-14 * aim, 0, 0),
    }


def hit(t):
    k = float(keys(t, (0, 0), (0.22, 1), (1, 0)))
    r = wave(t * 5) * (1 - t)
    return {'hips@': (0, 0, -0.12 * k), 'chest': (-16 * k, 8 * k, 4 * r), 'head': (-14 * k, 22 * r, 8 * r), 'jaw': (2 + 18 * k, 0, 0), **both('arm', -22 * k, 0, 5 + 16 * k), **both('hand', -14 - 20 * k, 0, 0)}


def death(t):
    # The knees give, it sits down, the head drops and it tips over on its back.
    k = float(keys(t, (0, 0), (0.45, 1), (1, 1)))
    f = float(keys(t, (0, 0), (0.42, 0), (0.78, 1), (0.87, 0.95), (1, 1)))
    return {'root': (-80 * f, 0, 0), 'root@': (0, 0.38 * f, -0.1 * f), 'hips@': (0, -0.12 * k * (1 - f), 0), 'chest': (8 * k, 0, 0), 'head': (22 * k * (1 - f) - 12 * f, 18 * k, 14 * k), 'jaw': (2 + 24 * k, 0, 0),
            **both('arm', -10 * k, 0, 5 + 42 * f), **both('hand', -14, 0, 0), **both('leg', -34 * k, 0, 6 * k), **both('foot', 34 * k, 0, 0)}


def defend(t):
    b = wave(t)
    return {'hips@': (0, -0.06 + 0.006 * b, 0), 'chest': (10 + b, 0, 0), 'head': (10 - b, 0, 0), 'jaw': (1, 0, 0),
            **both('arm', -64 + b, -34, 6), **both('hand', -30, -46, 0),
            **both('leg', -16, 0, 4), **both('foot', 16, 0, 0)}


m.clip('idle', 2.6, idle, loop=True)
m.clip('attack', 1.4, attack)
m.clip('hit', 0.6, hit)
m.clip('death', 1.2, death)
m.clip('defend', 2.4, defend, loop=True)

if __name__ == '__main__':
    m.build(f'{sys.argv[1]}/robot.glb', voxel=0.05, triangles=900)
