"""Neon: a rooftop above a city of light, at night."""
import math
import random

from common import *

LOOK = {'look': 'Medium High Contrast', 'exposure': 0.4, 'bloom': 0.6}


def build():
    rnd = random.Random(8)
    reset(fog=hexcol('#3a1560'), start=20, length=170)
    pink, cyan, violet, amber = hexcol('#ff2fa0'), hexcol('#1fd8ff'), hexcol('#7a3cff'), hexcol('#ffb24a')
    lights = {k: glow(k, c, 6.0, 0.35) for k, c in (('pink', pink), ('cyan', cyan), ('violet', violet), ('amber', amber))}
    steel = stone('steel', hexcol('#14161f'), hexcol('#3b4054'), 2.0, 0.35, 0.15, metal=0.7)
    dark = stone('dark', hexcol('#0b0c14'), hexcol('#20222f'), 1.0, 0.4, 0.2, metal=0.3)

    def deck(n):
        p = n.position()
        x, y, z = n.split(p)
        r = n.vec('LENGTH', n.join(x, y, 0.0))
        a = n.math('ARCTAN2', x, y)
        gx = n.math('ABSOLUTE', n.math('SUBTRACT', n.math('FRACT', n.math('DIVIDE', x, 0.5)), 0.5))
        gy = n.math('ABSOLUTE', n.math('SUBTRACT', n.math('FRACT', n.math('DIVIDE', y, 0.5)), 0.5))
        grid = n.span(n.math('MAXIMUM', gx, gy), 0.478, 0.49)
        cell = n.white(n.join(n.math('FLOOR', n.math('DIVIDE', x, 0.5)), n.math('FLOOR', n.math('DIVIDE', y, 0.5)), 1.0))
        c = n.mix(cell, hexcol('#0c0e18'), hexcol('#1d2133'))
        blue = n.math('MULTIPLY', grid, n.span(r, 0.5, 3.4, 0.05, 0.4))
        rose = 0.0
        # Circuit rings, broken into dashes.
        for rr, wd, dashes, fill in ((1.0, 0.03, 1, 1.0), (1.35, 0.05, 12, 0.7), (2.35, 0.03, 1, 1.0), (2.95, 0.09, 36, 0.55), (3.55, 0.035, 1, 1.0)):
            band = n.span(n.math('ABSOLUTE', n.math('SUBTRACT', r, rr)), wd * 0.7, wd, 1, 0)
            dash = n.math('LESS_THAN', n.math('FRACT', n.math('ADD', n.math('MULTIPLY', a, dashes / (2 * math.pi)), 0.5 * fill + 0.5)), fill) if fill < 1 else 1.0
            on = n.math('MULTIPLY', band, dash)
            if rr in (1.35, 2.35, 3.55):
                rose = n.math('MAXIMUM', rose, on)
            else:
                blue = n.math('MAXIMUM', blue, on)
        ray = n.math('MULTIPLY', n.math('ABSOLUTE', n.math('SINE', n.math('MULTIPLY', a, 3.0))), r)
        ray = n.math('MULTIPLY', n.span(ray, 0.05, 0.075, 1, 0), n.math('MULTIPLY', n.span(r, 1.42, 1.44), n.span(r, 2.31, 2.33, 1, 0)))
        blue = n.math('MAXIMUM', blue, ray)
        light = n.mix(1.0, n.mix(blue, (0, 0, 0), cyan), n.mix(rose, (0, 0, 0), pink), 'ADD')
        wet = n.span(n.noise(p, 0.8, 5), 0.42, 0.62, 0.08, 0.42)
        return n.surface(c, wet, 0.1, n.bump(n.math('ADD', n.math('MULTIPLY', grid, -1.0), n.math('MULTIPLY', n.noise(p, 6, 4), 0.2)), 0.25, 0.01), light, 2.4, coat=0.5)
    put(lathe('deck', [(7.4, -1.0), (7.4, 0.0)], 128), material('deck', deck))
    put(ring('edge light', 4.02, 4.09, -0.02, 0.012), lights['violet'])
    put(ring('kerb', 6.7, 7.5, -0.5, 0.3), steel)
    put(ring('kerb light', 6.66, 6.7, 0.17, 0.23), lights['cyan'])
    put(lathe('tower under', [(7.5, -0.6), (7.5, -2.0), (6.6, -3.0), (6.6, -90)], 24), dark)

    # Glass rail with light on its edge, and eight pylons.
    glass = material('glass', lambda n: n.add('ShaderNodeMixShader', {0: 0.16, 1: n.add('ShaderNodeBsdfTransparent'), 2: n.surface(hexcol('#a6c8ff'), 0.05, 0.2, glow=violet, power=0.35)}))
    for i in range(8):
        a = i * 45 + 22.5
        put(arc('glass', 7.08, 7.12, 0.3, 1.0, a - 19, a + 19), glass)
        put(arc('rail', 7.05, 7.15, 1.0, 1.05, a - 19.3, a + 19.3), lights['pink' if i % 2 else 'cyan'])
    for i in range(8):
        a = i * 45
        turned = (0, 0, -a)
        b = polar(7.9, a)
        put(mesh('pylon', [Vector(v) for v in ((-.45, -.3, -1), (.45, -.3, -1), (.45, .6, -1), (-.45, .6, -1), (-.2, -.75, 4.6), (.2, -.75, 4.6), (.2, -.4, 4.6), (-.2, -.4, 4.6))],
                 [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]), steel, b, turned)
        lm = lights['cyan' if i % 2 else 'pink']
        inner = polar(1, a)
        put(tube('strip', [polar(7.55, a, 0.35), polar(7.11, a, 4.5)], 0.045, 6), lm)
        put(rock('lamp', 3, 0.0, 1, 2), lm, polar(7.3, a, 4.85), scale=0.2)
    # Rings of light over the roof.
    for i in range(24):
        put(arc('halo dash', 9.3, 9.42, 5.24, 5.3, i * 15 + 2, i * 15 + (11 if i % 3 else 5), 6), lights['cyan' if i % 3 else 'pink'])

    # The city: blocks on a street grid, so windows can be drawn from the position alone.
    def windows(tint, seed, lit):
        def nodes(n):
            p = n.position()
            nx, ny, nz = n.split(n.add('ShaderNodeNewGeometry', out='Normal'))
            x, y, z = n.split(p)
            side = n.math('GREATER_THAN', n.math('ABSOLUTE', nx), 0.5)
            u = n.math('ADD', n.math('MULTIPLY', side, y), n.math('MULTIPLY', n.math('SUBTRACT', 1.0, side), x))
            cu, cz = n.math('DIVIDE', u, 0.95), n.math('DIVIDE', z, 1.5)
            iu, iz = n.math('FLOOR', cu), n.math('FLOOR', cz)
            fu, fz = n.math('FRACT', cu), n.math('FRACT', cz)
            pane = n.math('MULTIPLY', n.math('MULTIPLY', n.span(fu, 0.14, 0.17), n.span(fu, 0.83, 0.86, 1, 0)), n.math('MULTIPLY', n.span(fz, 0.25, 0.28), n.span(fz, 0.8, 0.83, 1, 0)))
            key = n.join(iu, iz, n.math('ADD', n.math('MULTIPLY', side, 17.0), seed))
            on = n.span(n.white(key), 1 - lit, 1.0, 0.0, 1.0)
            floor_ = n.math('GREATER_THAN', n.white(n.join(iz, seed, 2.0)), 0.9)
            on = n.math('MAXIMUM', on, n.math('MULTIPLY', floor_, 0.55))
            wall = n.math('LESS_THAN', n.math('ABSOLUTE', nz), 0.5)
            hue = n.white(n.vec('ADD', key, (31.0, 7.0, 3.0)))
            c = n.ramp(hue, [(0.0, tint), (0.45, hexcol('#ffd9a0')), (0.7, hexcol('#8fd8ff')), (0.9, hexcol('#ff7ac8'))])
            return n.surface(hexcol('#10111c'), 0.25, 0.3, None, c, n.math('MULTIPLY', n.math('MULTIPLY', pane, on), n.math('MULTIPLY', wall, 2.4)))
        return nodes
    skins = [material(f'tower{k}', windows(t, k * 5.0, l)) for k, (t, l) in enumerate(((cyan, 0.4), (pink, 0.32), (violet, 0.45), (amber, 0.38)))]
    cube = box('block', 1, 1, 1)
    used = []
    towers = 0
    for gx in range(-13, 14):
        for gy in range(-13, 14):
            x, y = gx * 17 + rnd.uniform(-2, 2), gy * 17 + rnd.uniform(-2, 2)
            r = math.hypot(x, y)
            if r < 24 or r > 215 or rnd.random() < 0.08:
                continue
            w, d = rnd.uniform(8, 13), rnd.uniform(8, 13)
            limit = 0.52 * (r - 7) + 1.3
            h = min(limit, rnd.choice((0.18, 0.3, 0.42, 0.6)) * r * rnd.uniform(0.55, 1.1) + rnd.uniform(-9, 6))
            if r < 45:
                h = min(h, rnd.uniform(-4, 14))
            skin = rnd.choice(skins)
            put(cube, skin, (x, y, -70), scale=(w, d, h + 70))
            towers += 1
            if rnd.random() < 0.5:
                k = rnd.uniform(0.45, 0.75)
                put(cube, skin, (x, y, h), scale=(w * k, d * k, max(2, 0.12 * (h + 10))))
                top = h + max(2, 0.12 * (h + 10))
            else:
                top = h
            if rnd.random() < 0.45:
                put(tube('mast', [(x, y, top), (x, y, top + rnd.uniform(3, 9))], 0.12 + r * 0.0006, 5), steel)
            t = 0.05 + r * 0.0022
            lm = lights[rnd.choice(('pink', 'cyan', 'violet', 'pink', 'cyan', 'amber'))]
            style = rnd.random()
            if style < 0.45:  # lit corners
                for sx in (-1, 1):
                    for sy in (-1, 1):
                        put(cube, lm, (x + sx * w / 2, y + sy * d / 2, h - rnd.choice((12, 30))), scale=(t, t, 30 if h > 10 else 12))
            if style < 0.7:  # a lit crown
                for sx, sy, ww, dd in ((0, -1, w, t), (0, 1, w, t), (-1, 0, t, d), (1, 0, t, d)):
                    put(cube, lm, (x + sx * w / 2, y + sy * d / 2, h - t), scale=(ww + t, dd + t, 2 * t))

    # Signs: plain shapes of light hung in front of towers, facing the roof.
    def sign(a, r, z, s, kind, m1, m2):
        c = polar(r, a, z)
        turned = (90, 0, -a)
        put(box('board', s * 1.1, s * 0.1, s * 1.5), dark, c + polar(0.25, a, -s * 0.75), (0, 0, -a))
        if kind == 0:
            put(ring('sign', s * 0.32, s * 0.40, 0, s * 0.05, 40), m1, c, turned)
            put(lathe('sign', [(s * 0.17, 0), (s * 0.17, s * 0.05)], 4), m2, c, turned)
        elif kind == 1:
            for k in range(5):
                put(box('sign', s * (0.85 - 0.13 * k), s * 0.05, s * 0.09), (m1, m2)[k % 2], c + Vector((0, 0, s * (0.5 - 0.24 * k))) + polar(-0.1, a), (0, 0, -a))
        elif kind == 2:
            for k in range(3):
                put(ring('sign', s * (0.42 - 0.13 * k), s * (0.46 - 0.13 * k), 0, s * 0.05, 3), (m1, m2)[k % 2], c, turned)
        else:
            put(ring('sign', s * 0.38, s * 0.44, 0, s * 0.05, 6), m1, c + Vector((0, 0, s * 0.2)), turned)
            put(ring('sign', s * 0.2, s * 0.26, 0, s * 0.05, 6), m2, c + Vector((0, 0, s * 0.2)), turned)
            put(box('sign', s * 0.8, s * 0.05, s * 0.07), m2, c + Vector((0, 0, -s * 0.5)) + polar(-0.1, a), (0, 0, -a))
    names = ('pink', 'cyan', 'violet', 'amber')
    for i in range(14):
        sign(i * 25.7 + rnd.uniform(-5, 5), rnd.uniform(22, 34), rnd.uniform(0, 7.5), rnd.uniform(3.2, 5.4), i % 4, lights[names[i % 4]], lights[names[(i + 1) % 4]])

    # Traffic in the air: streaks along two flight lanes.
    for lane, (r, z, m) in enumerate(((19, 1.0, 'amber'), (40, 10, 'pink'), (43, 11.5, 'cyan'), (75, 7, 'amber'), (78, 25, 'violet'))):
        for k in range(16):
            a = k * 22.5 + rnd.uniform(-9, 9)
            put(arc('car', r, r + r * 0.003, z + rnd.uniform(-0.4, 0.4), z + r * 0.0035 + 0.42, a, a + rnd.uniform(0.8, 3.2), 4), lights[m])

    def heaven(n, d, h):
        x, y, z = n.split(d)
        base = n.ramp(n.span(h, -0.15, 0.62), [(0, hexcol('#ff4fa0')), (0.22, hexcol('#b02a9a')), (0.45, hexcol('#4a1c86')), (0.75, hexcol('#1c1050')), (1, hexcol('#0f0a30'))])
        flat = n.vec('DIVIDE', d, n.join(*[n.math('ADD', n.math('MAXIMUM', z, 0.0), 0.2)] * 3))
        cl = n.span(n.noise(n.scale(flat, (1.0, 0.7, 1.0)), 1.0, 7, 0.6, 0.4), 0.45, 0.72, 0, 0.6, smooth=True)
        out = n.mix(n.math('MULTIPLY', cl, n.span(h, 0.42, 0.58, 1, 0)), base, hexcol('#8a3ab0'))
        star = n.math('MULTIPLY', n.span(n.voronoi(d, 80.0, 'F1'), 0.02, 0.08, 1, 0), n.span(n.white(n.voronoi(d, 80.0, 'F1', out=2)), 0.8, 1.0, 0, 1.5))
        out = n.mix(1.0, out, n.mix(n.math('MULTIPLY', star, n.span(h, 0.2, 0.4)), (0, 0, 0), (1, 1, 1.3)), 'ADD')
        # A large pale moon behind the towers, to the front left.
        m = polar(1, -24, 0.52).normalized()
        off = n.vec('DISTANCE', d, tuple(m))
        face = n.mix(n.span(n.noise(d, 9, 5), 0.4, 0.62), hexcol('#c9a6ff'), hexcol('#ffe3ff'))
        out = n.mix(n.span(off, 0.15, 0.30, 0.35, 0, smooth=True), out, hexcol('#d070ff'))
        return n.mix(n.span(off, 0.148, 0.152, 1, 0), out, face)
    sky(heaven, light=1.2)
    lamp('SUN', polar(6, -24, 5), hexcol('#d6b8ff'), 0.7, 2)
    lamp('AREA', (0, 0, 9), hexcol('#a78bff'), 260, 7)
    lamp('AREA', polar(9, 60, 3), pink, 200, 2)
    lamp('AREA', polar(9, 240, 3), cyan, 200, 2)
