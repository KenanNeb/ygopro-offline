"""Volcano: a floor of basalt slabs with lava under it, in a crater lake of fire."""
import math
import random

from common import *

LOOK = {'look': 'Medium High Contrast', 'exposure': 0.6, 'bloom': 0.4}


def build():
    rnd = random.Random(11)
    reset(fog=hexcol('#5a1a10'), start=18, length=110)
    hot, orange, deep = hexcol('#ffa21c'), hexcol('#ff4a06'), hexcol('#8a1202')

    def lava_nodes(n, p, scale, power):
        warp = n.vec('ADD', p, n.scale(n.add('ShaderNodeTexNoise', {'Vector': p, 'Scale': scale * 1.3, 'Detail': 3}, out=1), 1.6 / scale))
        edge = n.voronoi(warp, scale, 'DISTANCE_TO_EDGE')
        crust = n.math('MULTIPLY', edge, n.span(n.noise(p, scale * 0.5, 3), 0.35, 0.65, 0.5, 1.8))
        color = n.ramp(n.span(crust, 0, 0.42), [(0, hot), (0.16, orange), (0.42, deep), (0.8, hexcol('#1c0503'))])
        heat = n.span(crust, 0, 0.3, power, 0.12)
        return n.emission(color, heat)

    lake = material('lava', lambda n: lava_nodes(n, n.position(), 0.42, 2.6), fog=0.5)
    under = material('under', lambda n: n.emission(n.mix(n.noise(n.position(), 1.4, 3), orange, hot), n.span(n.noise(n.position(), 0.9, 2), 0.42, 0.62, 0.25, 2.6)))
    basalt = stone('basalt', hexcol('#17120f'), hexcol('#4a3f3a'), 1.3, 0.62, 0.55)
    slab = stone('slab', hexcol('#23232a'), hexcol('#6d6a70'), 1.6, 0.5, 0.35)
    trim = stone('trim', hexcol('#3b2417'), hexcol('#a0653a'), 2.0, 0.35, 0.25, metal=0.8)

    def obsidian_nodes(n):
        p = n.position()
        crack = n.voronoi(n.vec('ADD', p, n.scale(n.add('ShaderNodeTexNoise', {'Vector': p, 'Scale': 1.5}, out=1), 0.7)), 0.9, 'DISTANCE_TO_EDGE')
        x, y, z = n.split(p)
        g = n.math('MULTIPLY', n.span(crack, 0.0, 0.035, 1, 0), n.span(z, 0.0, 4.5, 1, 0.1))
        return n.surface(hexcol('#0d0b10'), 0.22, 0, n.bump(n.noise(p, 3, 4), 0.35), orange, n.math('MULTIPLY', g, 3.2))
    obsidian = material('obsidian', obsidian_nodes)

    # The floor: hexagonal slabs of slightly different heights, fire in the joints.
    size = 0.46
    hexagon = lathe('slab', [(size * 0.955, -0.4), (size * 0.955, -0.02), (size * 0.92, 0.0)], 6)
    put(ring('fire', 0.0001, 6.9, -0.14, -0.1), under)
    w = math.sqrt(3) * size
    for i in range(-18, 19):
        for j in range(-18, 19):
            x, y = w * (i + (j % 2) / 2), 1.5 * size * j
            r = math.hypot(x, y)
            if r > 6.6 or 3.62 < r < 4.38:
                continue
            put(hexagon, slab if r < 3.6 else basalt, (x, y, rnd.uniform(-0.035, 0.0)))
    put(ring('band', 3.42, 3.62, -0.3, 0.03), trim)
    put(ring('band', 4.38, 4.58, -0.3, 0.03), trim)
    put(ring('band', 3.6, 4.4, -0.3, -0.01), basalt)
    diamond = box('diamond', 0.22, 0.22, 0.03)
    for i in range(24):
        put(diamond, glow('gem', orange, 3.5) if i == 0 else bpy.data.materials['gem'], polar(4.0, i * 15, -0.01), (0, 0, 45 - i * 15))
    put(ring('rim', 6.55, 7.3, -1.6, 0.32), basalt)
    put(ring('rim top', 6.5, 7.35, 0.32, 0.42), trim)
    put(lathe('under rock', [(6.9, 0.1), (7.2, 0.1), (7.8, -1.2), (8.6, -2.4), (6.9, -2.4)], 48, closed=True), basalt)

    put(shape('lake', 60, 120, lambda u, v: polar(6 + 134 * u * u, v * 360, -1.5), wrap=True), lake)

    # Horns of black glass leaning over the floor.
    for i in range(8):
        a = 22.5 + 45 * i
        h = 5.0 + rnd.uniform(-0.5, 0.5)
        pts = [polar(9.6 + 0.9 * math.sin(t * 2.6) - 3.6 * t * t, a + 9 * t * t * (1 if i % 2 else -1), -1.8 + (h + 1.8) * t) for t in [k / 12 for k in range(13)]]
        put(tube('horn', pts, [1.25 * (1 - (k / 12) ** 1.4) + 0.02 for k in range(13)], 7), obsidian)
        put(rock('foot', i, 0.3, 1.5, 3, squash=(1.8, 1.8, 0.9)), basalt, polar(9.7, a, -1.5))

    # Basalt columns standing in the lake, as cooled lava breaks.
    col = lathe('column', [(0.5, -6), (0.5, 0), (0.46, 0.04)], 6)
    for c in range(16):
        a = c * 22.5 + rnd.uniform(-5, 5)
        r = rnd.choice([13.5, 16, 20, 26])
        centre, tall, wide = polar(r, a), rnd.uniform(2.0, 0.34 * r), rnd.randint(3, 5)
        for i in range(-wide, wide + 1):
            for j in range(-wide, wide + 1):
                x, y = 0.88 * (i + (j % 2) / 2), 0.762 * j
                d = math.hypot(x, y) / (0.88 * wide)
                if d > 1:
                    continue
                put(col, basalt, centre + Vector((x, y, (tall + 1.6) * (1 - d ** 1.6) - 1.6 + rnd.uniform(-0.4, 0.5))))

    # The crater wall with lava falling from it.
    falls = [18, 63, 118, 171, 224, 262, 322]
    wall_h = lambda a: 15 + 4 * math.sin(math.radians(a * 3 + 20)) + 3 * math.sin(math.radians(a * 7))
    put(ridge('crater', 52, wall_h, 3, 480, depth=0.22, base=-3, detail=5), basalt)

    def fall_nodes(n):
        x, y, z = n.split(n.position())
        s = n.noise(n.join(n.math('MULTIPLY', x, 1.4), n.math('MULTIPLY', y, 1.4), n.math('MULTIPLY', z, 0.12)), 1.0, 4)
        return n.emission(n.ramp(s, [(0.3, deep), (0.5, orange), (0.68, hot)]), n.span(s, 0.3, 0.7, 0.7, 3.0))
    fall = material('fall', fall_nodes, fog=0.6)
    for k, a in enumerate(falls):
        wide = rnd.uniform(1.6, 3.6)
        top = wall_h(a) * 0.62

        def at(u, v, a=a, wide=wide, top=top):
            w = wide * (0.55 + 0.45 * (1 - u) ** 2) * (1 + 0.25 * noise.noise(Vector((u * 4, k, v))))
            p = polar(50.5 + 4.5 * u ** 2, a + math.degrees((v - 0.5) * w * 2 / 50), -1.5 + (top + 1.5) * u)
            return p
        put(shape('fall', 20, 6, at), fall)

    # Volcanoes beyond.
    def cone_nodes(n):
        p = n.add('ShaderNodeTexCoord', out='Object')
        x, y, z = n.split(p)
        a = n.math('ARCTAN2', x, y)
        ribs = n.noise(n.join(n.math('MULTIPLY', n.math('SINE', a), 3.2), n.math('MULTIPLY', n.math('COSINE', a), 3.2), n.math('MULTIPLY', z, 0.02)), 1.6, 5, 0.6, 0.6)
        stream = n.math('MULTIPLY', n.span(n.math('ABSOLUTE', n.math('SUBTRACT', ribs, 0.5)), 0.0, 0.022, 1, 0), n.span(z, 18, 70, 0.1, 1))
        rock_ = n.mix(ribs, hexcol('#1d1210'), hexcol('#4b3029'))
        return n.surface(rock_, 0.9, glow=orange, power=n.math('MULTIPLY', stream, 4.0))
    cone = material('volcano', cone_nodes, fog=0.45)
    for a, r, h, w in ((8, 210, 104, 105), (128, 230, 88, 100), (238, 200, 80, 92)):
        def at(u, v, h=h, w=w, a=a):
            k = polar(1, v * 360)
            rr = w * (1 - u) ** 1.7 + 13
            wob = 1 + 0.12 * noise.fractal(Vector((k.x * 2.5 + a, k.y * 2.5, u * 3)), 0.9, 2.1, 5)
            return Vector((k.x * rr * wob, k.y * rr * wob, h * u + 3 * noise.noise(k * 3 + Vector((a, 0, 0))) * u))
        put(shape('volcano', 40, 160, at, wrap=True), cone, polar(r, a, -4))
        put(rock('crater glow', 1, 0.1, 1, 3), glow(f'crater{a}', hot, 7, 0.4), polar(r, a, h - 7), scale=(13, 13, 7))

    ember = rock('ember', 2, 0.2, 1, 1)
    spark = glow('ember', orange, 14, 0)
    for _ in range(420):
        r = rnd.uniform(6.5, 34)
        put(ember, spark, polar(r, rnd.uniform(0, 360), rnd.uniform(-1, 0.5 * r)), scale=rnd.uniform(0.0012, 0.003) * r)

    def heaven(n, d, h):
        x, y, z = n.split(d)
        flat = n.vec('DIVIDE', d, n.join(*[n.math('ADD', n.math('MAXIMUM', z, 0.0), 0.22)] * 3))
        smoke = n.noise(flat, 1.15, 7, 0.6, 0.5)
        base = n.ramp(n.span(h, 0, 0.62), [(0, hexcol('#ff7a30')), (0.2, hexcol('#c8431f')), (0.55, hexcol('#6e2220')), (1, hexcol('#371620'))])
        lit = n.ramp(n.span(h, 0, 0.62), [(0, hexcol('#8a2c18')), (0.4, hexcol('#471a1a')), (1, hexcol('#25121a'))])
        return n.mix(n.span(smoke, 0.42, 0.62, smooth=True), base, lit)
    sky(heaven, light=2.6)
    lamp('SUN', (-3, 5, 7), hexcol('#ffd2b4'), 4.0, 6)
    for a in (45, 135, 225, 315):
        lamp('AREA', polar(10, a, 0.4), hexcol('#ff6a20'), 260, 3, (0, 0, 2))
    lamp('AREA', (0, 0, 9), hexcol('#ffe2cc'), 420, 7)
