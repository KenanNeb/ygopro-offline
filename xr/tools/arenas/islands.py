"""Sky: a white marble terrace above the clouds, with floating islands around it, at midday."""
import math
import random

from common import *

LOOK = {'look': 'High Contrast', 'exposure': 0.2, 'bloom': 0.15}


def build():
    rnd = random.Random(21)
    reset(fog=hexcol('#bfe0fb'), start=25, length=330)
    marble = stone('marble', hexcol('#cfc6b8'), hexcol('#fbf7ef'), 0.9, 0.35, 0.12)
    gold = stone('gold', hexcol('#b57a1c'), hexcol('#ffd46a'), 2.0, 0.25, 0.08, metal=1.0)
    cliff = stone('cliff', hexcol('#6b5542'), hexcol('#c2a585'), 0.5, 0.9, 0.9)

    def tiles(n):
        p = n.position()
        x, y, z = n.split(p)
        r = n.vec('LENGTH', n.join(x, y, 0.0))
        turn = n.math('ADD', n.math('DIVIDE', n.math('ARCTAN2', x, y), 2 * math.pi), 0.5)
        k = n.math('DIVIDE', r, 0.72)
        row = n.math('FLOOR', k)
        count = n.math('MULTIPLY', n.math('ADD', row, 1.0), 8.0)
        t = n.math('ADD', n.math('MULTIPLY', turn, count), n.math('MULTIPLY', row, 0.5))
        cell = n.math('MODULO', n.math('FLOOR', t), count)
        tone = n.white(n.join(row, cell, 3.0))
        gap = n.math('MULTIPLY', n.math('SUBTRACT', 0.5, n.math('ABSOLUTE', n.math('SUBTRACT', n.math('FRACT', t), 0.5))), n.math('DIVIDE', n.math('MULTIPLY', r, 2 * math.pi), count))
        gapr = n.math('MULTIPLY', n.math('SUBTRACT', 0.5, n.math('ABSOLUTE', n.math('SUBTRACT', n.math('FRACT', k), 0.5))), 0.72)
        joint = n.span(n.math('MINIMUM', gap, gapr), 0.006, 0.014, 1, 0)
        vein = n.span(n.math('ABSOLUTE', n.math('SUBTRACT', n.noise(p, 1.6, 8, 0.6, 1.2), 0.5)), 0, 0.05, 0.4, 0)
        c = n.ramp(tone, [(0.0, hexcol('#f1e6d2')), (0.5, hexcol('#dcc7a4')), (0.8, hexcol('#7fb0c8')), (0.86, hexcol('#c4a878'))])
        c = n.mix(vein, c, hexcol('#8f8a86'))
        c = n.mix(n.math('MULTIPLY', joint, 0.7), c, hexcol('#7a6a55'))
        line = 0.0
        for rr, w in ((0.72, 0.035), (2.16, 0.05), (3.6, 0.06), (5.76, 0.05)):
            line = n.math('MAXIMUM', line, n.span(n.math('ABSOLUTE', n.math('SUBTRACT', r, rr)), w * 0.8, w, 1, 0))
        # An eight-pointed compass star in the middle.
        a = n.math('ARCTAN2', x, y)
        for turns, reach in ((0.0, 2.1), (math.pi / 4, 1.55)):
            q = n.math('ABSOLUTE', n.math('SINE', n.math('MULTIPLY', n.math('ADD', a, turns), 2.0)))
            star = n.math('SUBTRACT', n.math('MULTIPLY', q, 3.2), n.math('SUBTRACT', reach, r))
            c = n.mix(n.math('MULTIPLY', n.span(star, -0.02, 0.0, 1, 0), n.span(r, 0.74, 0.76)), c, hexcol('#2f6f9f') if turns == 0 else hexcol('#d9b45a'))
        c = n.mix(line, c, hexcol('#e0a63a'))
        return n.surface(c, n.math('SUBTRACT', 0.38, n.math('MULTIPLY', line, 0.1)), n.math('MULTIPLY', line, 0.7), n.bump(n.math('MULTIPLY', joint, -1.0), 0.3, 0.01), coat=0.15)
    put(lathe('terrace', [(9.2, -0.7), (9.2, 0.0)], 128), material('tiles', tiles))
    put(ring('step', 9.2, 9.7, -1.2, -0.25, 128), marble)
    put(ring('gold edge', 9.18, 9.3, -0.12, 0.02, 128), gold)
    put(shape('terrace rock', 24, 120, lambda u, v: polar((9.7 * (1 - u) ** 0.8 + 0.3) * (1 + 0.16 * noise.fractal(polar(2.2, v * 360, u * 5), 0.9, 2.1, 5)), v * 360, -1.0 - 12 * u), smooth=False, wrap=True), cliff)

    # Balustrade with four gates.
    post = lathe('baluster', [(0.085, 0), (0.085, 0.07), (0.045, 0.12), (0.085, 0.3), (0.05, 0.5), (0.045, 0.6), (0.08, 0.66), (0.08, 0.72)], 12, smooth=True)
    for q in range(4):
        a0, a1 = q * 90 + 11, q * 90 + 79
        put(arc('rail', 8.55, 8.95, 0.72, 0.86, a0, a1), marble)
        put(arc('plinth', 8.55, 8.95, 0.0, 0.12, a0, a1), marble)
        for k in range(38):
            put(post, marble, polar(8.75, a0 + 0.9 + k * (a1 - a0 - 1.8) / 37, 0.06), scale=(1, 1, 0.95))

    # Columns in pairs, carrying a round architrave with gold bands.
    n_f = 20
    verts, faces = [], []
    prof = [(0.36, 0.0), (0.355, 1.2), (0.335, 2.6), (0.30, 3.9)]
    for r, z in prof:
        for i in range(n_f * 2):
            f = r * (1.0 if i % 2 else 0.9)
            verts.append((f * math.cos(math.pi * i / n_f), f * math.sin(math.pi * i / n_f), z))
    w = n_f * 2
    for j in range(len(prof) - 1):
        for i in range(w):
            faces.append((j * w + i, j * w + (i + 1) % w, (j + 1) * w + (i + 1) % w, (j + 1) * w + i))
    shaft = mesh('shaft', verts, faces)
    foot = lathe('foot', [(0.52, 0), (0.52, 0.12), (0.47, 0.16), (0.49, 0.24), (0.42, 0.32), (0.38, 0.36)], 32)
    head = lathe('head', [(0.31, 0), (0.36, 0.05), (0.33, 0.1), (0.40, 0.24), (0.52, 0.34)], 32)
    slab = box('abacus', 1.1, 1.1, 0.12)
    for i in range(16):
        a = (i // 2) * 45 + 22.5 + (-7.5 if i % 2 else 7.5)
        b = polar(10.3, a)
        put(box('pedestal', 1.15, 1.15, 0.7), marble, b + Vector((0, 0, -0.45)), (0, 0, -a))
        put(foot, gold, b + Vector((0, 0, 0.25)))
        put(shaft, marble, b + Vector((0, 0, 0.58)))
        put(head, gold, b + Vector((0, 0, 4.46)))
        put(slab, marble, b + Vector((0, 0, 4.8)), (0, 0, -a))
    put(lathe('column base', [(9.6, -1.2), (11.1, -1.2), (11.1, -0.42), (9.6, -0.42)], 128, closed=True), marble)
    for i in range(8):
        a = i * 45 + 22.5
        put(arc('architrave', 9.85, 10.75, 4.92, 5.35, a - 12, a + 12), marble)
        put(arc('band', 9.8, 10.8, 5.35, 5.43, a - 12.3, a + 12.3), gold)
        put(arc('cornice', 9.7, 10.9, 5.43, 5.62, a - 12.8, a + 12.8), marble)
        urn = lathe('urn', [(0.16, 0), (0.1, 0.1), (0.3, 0.35), (0.33, 0.5), (0.2, 0.62), (0.26, 0.7)], 24, smooth=True)
        put(urn, gold, polar(10.3, a, 5.62))

    # Floating islands: a grassy top over a broken cone of rock.
    def grass_nodes(n):
        p = n.position()
        up = n.split(n.add('ShaderNodeNewGeometry', out='Normal'))[2]
        g = n.mix(n.span(n.noise(p, 0.5, 6), 0.35, 0.65), hexcol('#2f7a26'), hexcol('#9ccb45'))
        rock_ = n.mix(n.span(n.noise(p, 0.6, 7, 0.65), 0.35, 0.65), hexcol('#5d4a3a'), hexcol('#bd9f7f'))
        return n.surface(n.mix(n.span(n.math('ADD', up, n.math('MULTIPLY', n.noise(p, 1.0, 4), 0.4)), 0.72, 0.86), rock_, g), 0.9, 0, n.bump(n.noise(p, 1.5, 7, 0.65), 0.8, 0.3))
    land = material('land', grass_nodes)
    leaf = [stone(f'leaf{k}', hexcol(a), hexcol(b), 2.0, 0.9, 1.0) for k, (a, b) in enumerate((('#1f6b25', '#7dbb3a'), ('#2c7f3f', '#a6d65a'), ('#d86f9a', '#ffc7dc')))]
    bark = stone('bark', hexcol('#4a3020'), hexcol('#8a6242'), 3, 0.9, 0.6)
    crowns = [rock('crown', 40 + k, 0.35, 2.2, 4) for k in range(4)]
    water = material('water', lambda n: n.add('ShaderNodeMixShader', {
        0: n.span(n.noise(n.scale(n.position(), (1.6, 1.6, 0.1)), 1.0, 4), 0.32, 0.6),
        1: n.add('ShaderNodeBsdfTransparent'), 2: n.emission(hexcol('#e8f7ff'), 0.95)}))

    def island(r, a, z, size, seed, trees=6, fall=True, tall=1.5, bare=0.0):
        q = random.Random(seed)
        c = polar(r, a, z)

        def at(u, v):
            k = polar(1, v * 360)
            edge = 1 + 0.35 * noise.fractal(k * 1.3 + Vector((seed, 0, 0)), 0.8, 2.0, 4)
            if u < 0.35:
                t = u / 0.35
                return Vector((k.x * t * edge * size, k.y * t * edge * size, size * 0.2 * (1 - t * t) * (1 + 0.8 * noise.noise(k * t * 2 + Vector((seed, 3, 0))))))
            t = (u - 0.35) / 0.65
            crag = 1 + 0.45 * noise.fractal(Vector((k.x * 2, k.y * 2, t * 3 + seed)), 0.8, 2.1, 5)
            rr = edge * (1 - t) ** 0.75 * (crag if t > 0.02 else 1)
            return Vector((k.x * rr * size, k.y * rr * size, -size * tall * t * (1 + 0.25 * noise.noise(k * 2 + Vector((seed, 0, 0))))))
        put(shape('island', 44, 90, at, smooth=False, wrap=True), land, c)
        for _ in range(trees):
            tr, ta = size * (bare + (0.76 - bare) * math.sqrt(q.random())), q.uniform(0, 360)
            t = tr / size
            p = c + polar(tr, ta, size * 0.17 * (1 - t * t))
            h = size * q.uniform(0.2, 0.36) * (0.7 if bare else 1)
            put(tube('trunk', [p, p + Vector((q.uniform(-.1, .1) * h, q.uniform(-.1, .1) * h, h * 0.7))], [h * 0.07, h * 0.04], 6), bark)
            m = leaf[2] if q.random() < 0.22 else q.choice(leaf[:2])
            for _ in range(5):
                put(q.choice(crowns), m, p + Vector((q.uniform(-.28, .28) * h, q.uniform(-.28, .28) * h, h * q.uniform(0.62, 1.05))), (0, 0, q.uniform(0, 360)), h * q.uniform(0.22, 0.36))
        if fall:
            fa = a + 180 + q.uniform(-45, 45)
            edge = 1 + 0.35 * noise.fractal(polar(1, fa) * 1.3 + Vector((seed, 0, 0)), 0.8, 2.0, 4)
            wide = size * 0.13

            def drop(u, v):
                side = polar(1, fa + 90) * (v - 0.5) * 2 * wide * (1 + 0.9 * u)
                return c + polar(size * edge * (0.93 + 0.16 * min(1, u * 4) ** 0.5), fa, size * (0.05 - 0.05 * min(1, u * 8) - 2.6 * u * u)) + side
            put(shape('waterfall', 30, 8, drop), water)
        return c

    big = island(74, 0, 6, 17, 2, 22, True, 1.25, bare=0.5)
    # A small round temple on the island in front.
    t0 = big + Vector((0, 0, 3.4))
    big_ = 1.35
    put(lathe('temple base', [(5, -0.6), (5, 0.5), (4.4, 0.5), (4.4, 1.0), (0, 1.0)], 40), marble, t0, scale=big_)
    for i in range(10):
        put(lathe('temple column', [(0.36, 1.0), (0.3, 6.2), (0.45, 6.5)], 14), marble, t0 + polar(3.7 * big_, i * 36), scale=big_)
    put(ring('temple ring', 3.0, 4.3, 6.5, 7.3, 40), marble, t0, scale=big_)
    put(lathe('dome', [(4.2 * math.cos(k * math.pi / 24), 7.3 + 3.6 * math.sin(k * math.pi / 24)) for k in range(13)], 40, smooth=True), gold, t0, scale=big_)
    put(lathe('spire', [(0.3, 10.8), (0.12, 11.6), (0.0, 13.4)], 12), gold, t0, scale=big_)
    for r, a, z, size, seed, tr, fl in ((38, 48, 4, 6.5, 5, 9, True), (60, 92, 13, 9, 7, 10, True), (34, 131, -2, 5, 9, 7, False), (92, 160, 16, 16, 12, 14, True),
                                        (46, 203, 7, 7, 15, 9, True), (70, 244, 2, 11, 18, 12, True), (32, 285, 7, 4.2, 23, 5, True), (88, 318, 22, 12, 27, 10, True),
                                        (120, 27, 34, 11, 31, 8, True), (150, 72, 24, 20, 35, 10, False), (140, 222, 45, 14, 38, 8, True), (170, 338, 40, 15, 41, 8, False)):
        island(r, a, z, size, seed, tr, fl)
    for k in range(26):
        r = rnd.uniform(16, 60)
        put(rock('stone', k, 0.4, 1.4, 3), cliff, polar(r, rnd.uniform(0, 360), rnd.uniform(-5, 0.25 * r)), (rnd.uniform(0, 360),) * 3, rnd.uniform(0.012, 0.03) * r)

    # The sea of clouds below, and heaps of cloud standing in it.
    cloud = material('cloud', lambda n: n.surface(hexcol('#ffffff'), 1.0, glow=hexcol('#cfe3ff'), power=0.28), fog=0.8)

    def sea(u, v):
        p = polar(10 + 900 * u ** 2.4, v * 360)
        d = noise.fractal(p * 0.035, 0.8, 2.1, 6)
        lump = 1 - abs(noise.noise(p * 0.07 + Vector((9, 0, 0))))
        return Vector((p.x, p.y, -17 + 5.5 * d + 5 * lump ** 2))
    put(shape('cloud sea', 150, 500, sea, wrap=True), cloud)
    puffs = [rock('puff', 70 + k, 0.28, 1.7, 5, True) for k in range(5)]
    for h in range(34):
        a = h * 360 / 34 + rnd.uniform(-5, 5)
        r = rnd.uniform(120, 380)
        s = r * rnd.uniform(0.05, 0.11)
        c = polar(r, a, -14)
        for k in range(16):
            d = abs(rnd.gauss(0, 1))
            side = polar(1, a + 90) * rnd.choice((-1, 1)) * d * s * 1.25
            put(rnd.choice(puffs), cloud, c + side + polar(rnd.uniform(-1, 1) * s * 0.4, a, rnd.uniform(0, 1.9) * s * math.exp(-d * d * 0.7)), (0, 0, rnd.uniform(0, 360)), s * rnd.uniform(0.4, 0.85) * (1.1 - 0.25 * min(d, 2)))

    def heaven(n, d, h):
        x, y, z = n.split(d)
        base = n.ramp(n.span(h, -0.05, 0.66), [(0, hexcol('#e6f4ff')), (0.12, hexcol('#b9dffb')), (0.45, hexcol('#5aaaf0')), (1, hexcol('#2f7fdc'))])
        flat = n.vec('DIVIDE', d, n.join(*[n.math('ADD', n.math('MAXIMUM', z, 0.0), 0.16)] * 3))
        veil = n.span(n.noise(n.scale(flat, (0.7, 1.6, 1.0)), 1.0, 8, 0.62, 0.7), 0.5, 0.78, 0, 0.7, smooth=True)
        return n.mix(n.math('MULTIPLY', veil, n.span(h, 0.42, 0.6, 1, 0)), base, (1, 1, 1))
    sky(heaven, light=1.15)
    lamp('SUN', (-6, -5, 8.5), hexcol('#fff0d2'), 5.2, 0.8)
