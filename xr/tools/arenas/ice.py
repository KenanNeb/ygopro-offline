"""Ice: a frozen lake under the northern lights, ringed with crystals and broken arches."""
import math
import random

from common import *

LOOK = {'look': 'Medium High Contrast', 'exposure': 0.45, 'bloom': 0.35}


def build():
    rnd = random.Random(5)
    reset(fog=hexcol('#2a5f8c'), start=20, length=190)
    pale, blue, navy = hexcol('#dff4ff'), hexcol('#58b8e8'), hexcol('#0f3d6b')

    snow = stone('snow', hexcol('#b9d3ea'), hexcol('#f2f8ff'), 0.7, 0.9, 0.5)

    def ice_nodes(n, body, deepc, rough=0.12, power=0.35, trans=0.35):
        p = n.position()
        veins = n.voronoi(n.vec('ADD', p, n.scale(n.add('ShaderNodeTexNoise', {'Vector': p, 'Scale': 1.2}, out=1), 0.8)), 0.8, 'DISTANCE_TO_EDGE')
        t = n.noise(p, 0.9, 5, 0.6, 0.4)
        c = n.mix(n.span(t, 0.35, 0.65), deepc, body)
        c = n.mix(n.span(veins, 0, 0.05, 0.75, 0), c, pale)
        return n.surface(c, rough, 0, n.bump(n.noise(p, 2.5, 5), 0.3), c, power, coat=0.3, transmission=trans, ior=1.31)
    crystal = material('crystal', lambda n: ice_nodes(n, hexcol('#8fe0ff'), hexcol('#1b6fb5')))
    violet = material('violet crystal', lambda n: ice_nodes(n, hexcol('#b9b4ff'), hexcol('#4b46b8')))
    block = material('ice block', lambda n: ice_nodes(n, hexcol('#a9d6ee'), hexcol('#4f93c4'), 0.35, 0.10, 0.0))

    def lake_nodes(n):
        p = n.position()
        x, y, z = n.split(p)
        r = n.vec('LENGTH', n.join(x, y, 0.0))
        warp = n.vec('ADD', n.join(x, y, 0.0), n.scale(n.add('ShaderNodeTexNoise', {'Vector': p, 'Scale': 0.9, 'Detail': 5}, out=1), 0.5))
        big = n.voronoi(warp, 0.55, 'DISTANCE_TO_EDGE')
        small = n.voronoi(warp, 1.7, 'DISTANCE_TO_EDGE')
        c = n.mix(n.span(n.noise(p, 0.5, 6), 0.35, 0.68), hexcol('#0d4a78'), hexcol('#4fa6cf'))
        c = n.mix(n.span(small, 0, 0.02, 0.45, 0), c, pale)
        c = n.mix(n.span(big, 0, 0.022, 0.95, 0), c, pale)
        frost = n.span(n.noise(p, 1.3, 7, 0.65), 0.52, 0.7, 0, 0.65)
        c = n.mix(frost, c, hexcol('#cfe8f7'))
        # A star of light frozen into the middle: three rings and twelve rays.
        a = n.math('ARCTAN2', x, y)
        line = 0.0
        for rr, w in ((1.1, 0.03), (2.6, 0.035), (3.35, 0.05), (3.6, 0.02)):
            line = n.math('MAXIMUM', line, n.span(n.math('ABSOLUTE', n.math('SUBTRACT', r, rr)), w * 0.6, w, 1, 0))
        ray = n.math('MULTIPLY', n.math('ABSOLUTE', n.math('SINE', n.math('MULTIPLY', a, 6.0))), r)
        long = n.math('ABSOLUTE', n.math('SINE', n.math('MULTIPLY', a, 3.0)))
        tip = n.math('MULTIPLY', n.span(ray, 0.05, 0.14, 1, 0), n.math('MULTIPLY', n.span(r, 1.1, 1.14), n.span(r, 2.56, 2.6, 1, 0)))
        spear = n.span(n.math('SUBTRACT', n.math('MULTIPLY', long, 3.0), n.math('SUBTRACT', 2.6, r)), 0.0, 0.05, 1, 0)
        spear = n.math('MULTIPLY', spear, n.span(r, 0.4, 0.45))
        edge = n.math('ABSOLUTE', n.math('SUBTRACT', n.math('MULTIPLY', long, 3.0), n.math('SUBTRACT', 2.6, r)))
        line = n.math('MAXIMUM', line, n.math('MULTIPLY', n.span(edge, 0.03, 0.07, 1, 0), n.math('MULTIPLY', n.span(r, 0.4, 0.45), n.span(r, 2.56, 2.6, 1, 0))))
        line = n.math('MAXIMUM', line, n.math('MULTIPLY', tip, 0.5))
        c = n.mix(n.math('MULTIPLY', spear, 0.45), c, hexcol('#c4ecff'))
        rough = n.math('ADD', n.math('MULTIPLY', frost, 0.6), 0.12)
        return n.surface(c, rough, 0, n.bump(n.noise(p, 3, 6), 0.12), hexcol('#7fe3ff'), n.math('ADD', n.math('MULTIPLY', line, 1.7), 0.05), coat=0.4)
    put(ring('lake', 0.0001, 7.2, -0.5, 0.0), material('lake', lake_nodes))

    # A rim of cut ice blocks, open to the four sides.
    for i in range(36):
        if i % 9 == 0:
            continue
        put(arc('block', 7.0, 7.9, -0.4, rnd.uniform(0.35, 0.6), i * 10 - 4.8, i * 10 + 4.8, 4), block)

    def ground(u, v):
        p = polar(7.6 + 150 * u ** 2.2, v * 360)
        d = noise.fractal(p * 0.09, 0.9, 2.0, 5) * min(1.0, 5 * u) * (1.4 + 5 * u)
        return Vector((p.x, p.y, -0.15 + d + 6 * u * u))
    put(shape('snowfield', 70, 300, ground, wrap=True), snow)

    # Crystals: six-sided, with a slanted point, in clusters.
    def crystal_mesh(k):
        r = random.Random(k)
        v = [(math.cos(math.radians(60 * i)) * f, math.sin(math.radians(60 * i)) * f, z) for f, z in ((0.8, -0.2), (1.0, 1.0)) for i in range(6)]
        v = [(x, y, z + (r.uniform(-0.12, 0.12) if i >= 6 else 0)) for i, (x, y, z) in enumerate(v)]
        v.append((r.uniform(-0.25, 0.25), r.uniform(-0.25, 0.25), 1.42))
        return mesh('crystal', v, [(i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i) for i in range(6)] + [(6 + i, 6 + (i + 1) % 6, 12) for i in range(6)])
    shards = [crystal_mesh(k) for k in range(5)]

    def cluster(r, a, tall, count, mat, seed):
        q = random.Random(seed)
        for k in range(count):
            far = 0 if k == 0 else q.uniform(0.3, 1.0)
            turn = q.uniform(0, 360)
            lean = 6 if k == 0 else 14 + 34 * far
            h = tall * (1 if k == 0 else q.uniform(0.3, 0.75) * (1.15 - 0.5 * far))
            w = h * q.uniform(0.11, 0.16)
            off = polar(tall * 0.24 * far, turn)
            put(q.choice(shards), mat if q.random() > 0.2 else violet, polar(r, a, -0.3) + off,
                (-lean * math.cos(math.radians(turn)), lean * math.sin(math.radians(turn)), q.uniform(0, 60)), (w, w, h * 0.72))
        put(rock('drift', seed, 0.25, 1.2, 3, True, (1, 1, 0.35)), snow, polar(r, a, -0.25), scale=tall * 0.42)
    for i in range(8):
        cluster(10.4 + (i % 2) * 1.2, 22.5 + 45 * i, 5.2 + 0.9 * (i % 3), 9, crystal, 20 + i)
    for i in range(16):
        cluster(rnd.uniform(15, 30), i * 22.5 + 11 + rnd.uniform(-7, 7), rnd.uniform(3, 7), 7, crystal if i % 3 else violet, 60 + i)
    for i in range(20):
        cluster(rnd.uniform(8.6, 9.6), i * 18 + rnd.uniform(-4, 4), rnd.uniform(0.7, 1.5), 6, crystal, 90 + i)

    # Broken pointed arches between the crystals, at the four openings.
    for q in range(4):
        a = 90 * q
        gone = q in (1, 3)
        for side in (-1, 1):
            pts = []
            for k in range(15):
                t = k / 14
                if gone and side == 1 and t > 0.62:
                    break
                x = 2.35 * math.cos(t * math.pi / 2) ** 0.8 if t < 1 else 0
                z = 2.3 + 2.9 * math.sin(t * math.pi / 2)
                pts.append((x, z))
            f, s = polar(1, a), polar(1, a + 90)
            base = polar(11.2, a)
            verts, faces = [], []
            path = [(2.35, -0.6), (2.35, 1.2)] + pts
            for x, z in path:
                for dx, dy in ((-0.34, -0.42), (0.34, -0.42), (0.34, 0.42), (-0.34, 0.42)):
                    up = dx * (0.2 + 0.8 * (x / 2.35))
                    v = base + s * (side * (x + up)) + f * dy
                    verts.append((v.x, v.y, z + dx * (1 - x / 2.35)))
            for i in range(len(path) - 1):
                for k in range(4):
                    l = (k + 1) % 4
                    faces.append((i * 4 + k, i * 4 + l, i * 4 + 4 + l, i * 4 + 4 + k))
            faces += [(0, 1, 2, 3), tuple(len(verts) - 4 + k for k in range(4))]
            put(mesh('arch', verts, faces), block)
            foot = base + s * side * 2.35
            put(box('foot', 1.25, 1.25, 0.5), block, foot + Vector((0, 0, -0.2)), (0, 0, -a))

    # Snowy firs.
    tiers = []
    for k in range(3):
        parts = []
        for t in range(6):
            z, r = 0.13 + 0.14 * t, 0.27 * (1 - t / 6.6)
            parts.append((r, z))
            parts.append((r * 0.42, z + 0.15))
        parts.append((0.0, 1.02))
        m = lathe('fir', [(0.03, 0.0), (0.03, 0.12)] + parts, 11)
        q = random.Random(k)
        for v in m.vertices:
            v.co = v.co + Vector((q.uniform(-1, 1), q.uniform(-1, 1), q.uniform(-1, 1))) * 0.018
        tiers.append(m)

    def fir_nodes(n):
        up = n.split(n.add('ShaderNodeNewGeometry', out='Normal'))[2]
        p = n.position()
        s = n.span(n.math('ADD', up, n.math('MULTIPLY', n.noise(p, 2.0, 4), 0.7)), 0.62, 0.9)
        return n.surface(n.mix(s, hexcol('#123c42'), hexcol('#e4f1fb')), 0.85)
    fir = material('fir', fir_nodes)
    for i in range(330):
        r = rnd.uniform(26, 95)
        a = rnd.uniform(11, 349)
        u = ((r - 7.6) / 150) ** (1 / 2.2)
        put(rnd.choice(tiers), fir, ground(u, a / 360) + Vector((0, 0, -0.3)), (0, 0, rnd.uniform(0, 360)), rnd.uniform(5, 11))

    # A palace of ice spires at the front, mountains round everything.
    for k in range(26):
        d = rnd.gauss(0, 1)
        h = 54 * math.exp(-d * d * 0.9) * rnd.uniform(0.6, 1.0) + 6
        w = 1.0 + h * 0.055
        put(shards[k % 5], crystal, polar(100 + rnd.uniform(-8, 8), d * 5.5, 5), (0, 0, rnd.uniform(0, 60)), (w, w, h * 0.72))

    def mountain_nodes(n):
        p = n.position()
        up = n.split(n.add('ShaderNodeNewGeometry', out='Normal'))[2]
        s = n.span(n.math('ADD', up, n.math('MULTIPLY', n.math('SUBTRACT', n.noise(p, 0.12, 6), 0.5), 0.9)), 0.3, 0.55)
        return n.surface(n.mix(s, hexcol('#1d3a5c'), hexcol('#d5e7f8')), 0.9)
    mountain = material('mountain', mountain_nodes, fog=0.85)
    put(ridge('mountains', 170, lambda a: 62 + 20 * math.sin(math.radians(a * 2 + 90)) + 14 * math.sin(math.radians(a * 5)), 8, 640, depth=0.5, detail=4), mountain)

    def heaven(n, d, h):
        x, y, z = n.split(d)
        base = n.ramp(n.span(h, 0, 0.66), [(0, hexcol('#3c7fa8')), (0.25, hexcol('#1b4a7c')), (0.6, hexcol('#0d2450')), (1, hexcol('#0a1838'))])
        star = n.voronoi(d, 95.0, 'F1')
        bright = n.white(n.voronoi(d, 95.0, 'F1', out=2))
        stars = n.math('MULTIPLY', n.span(star, 0.02, 0.10, 1, 0), n.span(bright, 0.72, 1.0, 0, 2.2))
        out = n.mix(1.0, base, n.mix(stars, (0, 0, 0), (1.6, 1.8, 2.0)), 'ADD')
        side = n.vec('NORMALIZE', n.join(x, y, 0.0))
        for seed, low, power, c0, c1 in ((3.0, 0.24, 1.5, '#2dffa0', '#3a6bff'), (9.0, 0.36, 1.05, '#25e8c8', '#a04bff'), (21.0, 0.15, 0.7, '#4dffb5', '#1f8fff')):
            s = n.vec('ADD', side, (seed, seed * 0.7, seed * 1.9))
            wave = n.noise(s, 1.7, 3, 0.5, 0.8)
            foot = n.math('ADD', low, n.math('MULTIPLY', n.math('SUBTRACT', wave, 0.5), 0.55))
            up = n.math('SUBTRACT', h, foot)
            rays = n.span(n.noise(s, 26.0, 3, 0.6), 0.3, 0.75, 0.25, 1.2)
            band = n.span(n.noise(n.vec('ADD', s, (4, 4, 4)), 1.3, 2), 0.38, 0.6, smooth=True)
            veil = n.math('MULTIPLY', n.span(up, -0.012, 0.03, smooth=True), n.math('EXPONENT', n.math('MULTIPLY', up, -6.5)))
            veil = n.math('MULTIPLY', n.math('MULTIPLY', veil, rays), n.math('MULTIPLY', band, n.span(h, 0.48, 0.62, power, 0)))
            tint = n.mix(n.span(up, 0, 0.26), hexcol(c0), hexcol(c1))
            out = n.mix(1.0, out, n.mix(1.0, tint, n.join(veil, veil, veil), 'MULTIPLY'), 'ADD')
        return out
    sky(heaven, light=1.9)
    lamp('SUN', (6, -4, 7), hexcol('#cfe2ff'), 1.7, 2)
    lamp('AREA', (0, 0, 10), hexcol('#8fe8ff'), 330, 8)
    lamp('POINT', polar(80, 0, 14), hexcol('#8fe8ff'), 60000, 4)
