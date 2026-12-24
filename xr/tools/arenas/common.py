"""Shared parts of the arena scripts: meshes, materials, sky, lights, and the two pictures an
arena is made of (the wall round the room and the floor under the table).

Directions: +Y is the front (behind the opponent), +X the right, Z up; one unit is one metre and
the player's eyes are at (0, 0, EYE). Angles are in degrees, clockwise from the front.
"""
import math
import os
import random

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector, noise

# The same numbers as arenaBackdrop in src/duelists.js, so the picture fits its cylinder exactly.
RADIUS, HORIZON, EYE = 6.0, 0.42, 1.3
FLOOR_RADIUS = 4.0
WALL_SIZE = (4096, 1024)
FLOOR_SIZE = 1024

FOG = {'color': (0, 0, 0), 'start': 10.0, 'length': 0.0}


def reset(fog=None, start=10.0, length=0.0):
    """An empty file with the fog that every material of the arena shares (length 0: none)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    FOG.update(color=fog or (0, 0, 0), start=start, length=length)


def hexcol(text):
    """'#rrggbb' as linear RGB."""
    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    t = text.lstrip('#')
    return tuple(lin(int(t[i:i + 2], 16) / 255) for i in (0, 2, 4))


def polar(r, deg, z=0.0):
    a = math.radians(deg)
    return Vector((r * math.sin(a), r * math.cos(a), z))


# ---------- node helpers ----------
class Nodes:
    """Writes a node tree as nested calls: every method returns an output socket."""

    def __init__(self, tree):
        self.tree = tree
        tree.nodes.clear()

    def add(self, kind, inputs=None, out=0, **props):
        n = self.tree.nodes.new(kind)
        for k, v in props.items():
            setattr(n, k, v)
        for k, v in (inputs or {}).items():
            self.put(n.inputs[k], v)
        return n.outputs[out] if out is not None else n

    def put(self, socket, v):
        if isinstance(v, bpy.types.NodeSocket):
            self.tree.links.new(v, socket)
        elif isinstance(v, (tuple, list)) and socket.type == 'RGBA' and len(v) == 3:
            socket.default_value = (*v, 1)
        else:
            socket.default_value = v

    def math(self, op, a, b=0.0, c=0.0, clamp=False):
        return self.add('ShaderNodeMath', {0: a, 1: b, 2: c}, operation=op, use_clamp=clamp)

    def vec(self, op, a, b=(0, 0, 0)):
        out = 1 if op in ('LENGTH', 'DOT_PRODUCT', 'DISTANCE') else 0
        n = self.add('ShaderNodeVectorMath', {0: a, 1: b}, out=None, operation=op)
        return n.outputs[out]

    def scale(self, v, s):
        s = s if isinstance(s, (tuple, list)) else (s, s, s)
        return self.vec('MULTIPLY', v, s)

    def position(self):
        return self.add('ShaderNodeNewGeometry', out='Position')

    def split(self, v):
        n = self.add('ShaderNodeSeparateXYZ', {0: v}, out=None)
        return n.outputs[0], n.outputs[1], n.outputs[2]

    def join(self, x, y, z):
        return self.add('ShaderNodeCombineXYZ', {0: x, 1: y, 2: z})

    def noise(self, v, scale=1.0, detail=4.0, rough=0.55, distort=0.0):
        return self.add('ShaderNodeTexNoise', {'Vector': v, 'Scale': scale, 'Detail': detail, 'Roughness': rough, 'Distortion': distort})

    def voronoi(self, v, scale=1.0, feature='F1', out=0):
        return self.add('ShaderNodeTexVoronoi', {'Vector': v, 'Scale': scale}, out=out, feature=feature)

    def white(self, v):
        return self.add('ShaderNodeTexWhiteNoise', {'Vector': v}, out=0, noise_dimensions='3D')

    def span(self, v, a, b, c=0.0, d=1.0, smooth=False):
        return self.add('ShaderNodeMapRange', {0: v, 1: a, 2: b, 3: c, 4: d}, clamp=True,
                        interpolation_type='SMOOTHSTEP' if smooth else 'LINEAR')

    def ramp(self, v, stops):
        n = self.add('ShaderNodeValToRGB', {0: v}, out=None)
        els = n.color_ramp.elements
        while len(els) < len(stops):
            els.new(0.5)
        for e, (at, c) in zip(els, stops):
            e.position = at
            e.color = (*c, 1)
        return n.outputs[0]

    def mix(self, f, a, b, blend='MIX'):
        n = self.add('ShaderNodeMix', out=None, data_type='RGBA', blend_type=blend, clamp_factor=True)
        self.put(n.inputs[0], f)
        self.put(n.inputs[6], a)
        self.put(n.inputs[7], b)
        return n.outputs[2]

    def bump(self, height, strength=0.4, distance=0.05):
        return self.add('ShaderNodeBump', {'Strength': strength, 'Distance': distance, 'Height': height})

    def surface(self, color, rough=0.7, metal=0.0, normal=None, glow=None, power=0.0, coat=0.0, transmission=0.0, ior=1.45):
        i = {'Base Color': color, 'Roughness': rough, 'Metallic': metal, 'Coat Weight': coat,
             'Transmission Weight': transmission, 'IOR': ior}
        if normal is not None:
            i['Normal'] = normal
        if glow is not None:
            i['Emission Color'] = glow
            i['Emission Strength'] = power
        return self.add('ShaderNodeBsdfPrincipled', i)

    def emission(self, color, power=1.0):
        return self.add('ShaderNodeEmission', {0: color, 1: power})


def material(name, build, fog=1.0):
    """A material from build(nodes) -> shader, with the arena's fog over it (distance from the eye)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n = Nodes(m.node_tree)
    shader = build(n)
    if FOG['length'] > 0 and fog > 0:
        dist = n.vec('DISTANCE', n.position(), (0, 0, EYE))
        depth = n.math('MAXIMUM', n.math('SUBTRACT', dist, FOG['start']), 0.0)
        f = n.math('SUBTRACT', 1.0, n.math('EXPONENT', n.math('DIVIDE', depth, -FOG['length'] / fog)))
        seen = n.add('ShaderNodeLightPath', out='Is Camera Ray')
        shader = n.add('ShaderNodeMixShader', {0: n.math('MULTIPLY', f, seen), 1: shader, 2: n.emission(FOG['color'])})
    n.add('ShaderNodeOutputMaterial', {0: shader}, out=None)
    return m


def glow(name, color, power, fog=1.0):
    return material(name, lambda n: n.emission(color, power), fog)


def stone(name, dark, light, scale=1.0, rough=0.8, bump=0.5, metal=0.0, coat=0.0, fog=1.0, joints=None):
    """Rock or masonry: two colours mixed by noise, a rough surface; joints = (width, height) of blocks."""
    def build(n):
        p = n.position()
        big, fine = n.noise(p, 0.6 * scale, 5), n.noise(p, 7 * scale, 6, 0.65)
        t = n.math('ADD', n.math('MULTIPLY', big, 0.65), n.math('MULTIPLY', fine, 0.35))
        color = n.mix(n.span(t, 0.35, 0.65), dark, light)
        height = n.math('ADD', fine, n.math('MULTIPLY', big, 0.6))
        if joints:
            x, y, z = n.split(p)
            around = n.math('MULTIPLY', n.math('ARCTAN2', x, y), n.vec('LENGTH', n.join(x, y, 0.0)))
            brick = n.add('ShaderNodeTexBrick', {'Vector': n.join(around, z, 0.0), 'Scale': 1.0, 'Mortar Size': 0.012,
                                                 'Mortar Smooth': 0.3, 'Brick Width': joints[0], 'Row Height': joints[1]}, out='Fac')
            color = n.mix(n.math('MULTIPLY', brick, 0.75), color, tuple(c * 0.25 for c in dark))
            height = n.math('SUBTRACT', height, n.math('MULTIPLY', brick, 1.2))
        return n.surface(color, rough, metal, n.bump(height, bump, 0.04), coat=coat)
    return material(name, build, fog)


# ---------- meshes ----------
def mesh(name, verts, faces, smooth=False):
    m = bpy.data.meshes.new(name)
    m.from_pydata([tuple(v) for v in verts], [], faces)
    m.validate()
    bm = bmesh.new()
    bm.from_mesh(m)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(m)
    bm.free()
    if smooth:
        for p in m.polygons:
            p.use_smooth = True
    return m


def put(data, mat=None, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    """Places a mesh; rot in degrees. The same mesh can stand in many places."""
    o = bpy.data.objects.new(data.name, data)
    if mat and not data.materials:
        data.materials.append(mat)
    elif mat and data.materials[0] != mat:
        o.material_slots[0].link = 'OBJECT'
        o.material_slots[0].material = mat
    o.location = loc
    o.rotation_euler = Euler([math.radians(a) for a in rot])
    o.scale = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    bpy.context.scene.collection.objects.link(o)
    return o


def lathe(name, profile, seg=48, closed=False, smooth=False, twist=0.0):
    """A profile [(radius, z), ...] turned round the Z axis; closed joins its ends (a ring)."""
    verts, faces = [], []
    n = len(profile)
    for i in range(seg):
        a = 2 * math.pi * i / seg + twist
        verts += [(r * math.sin(a), r * math.cos(a), z) for r, z in profile]
    for i in range(seg):
        j = (i + 1) % seg
        for k in range(n if closed else n - 1):
            l = (k + 1) % n
            faces.append((i * n + k, j * n + k, j * n + l, i * n + l))
    if not closed:
        for k, up in ((0, False), (n - 1, True)):
            if profile[k][0] > 1e-6:
                faces.append([i * n + k for i in range(seg)])
    return mesh(name, verts, faces, smooth)


def ring(name, r0, r1, z0, z1, seg=96):
    return lathe(name, [(r0, z0), (r1, z0), (r1, z1), (r0, z1)], seg, closed=True)


def arc(name, r0, r1, z0, z1, a0, a1, seg=24):
    """A piece of a ring between two angles."""
    verts, faces = [], []
    for i in range(seg + 1):
        a = a0 + (a1 - a0) * i / seg
        verts += [polar(r0, a, z0), polar(r1, a, z0), polar(r1, a, z1), polar(r0, a, z1)]
    for i in range(seg):
        for k in range(4):
            l = (k + 1) % 4
            faces.append((i * 4 + k, i * 4 + l, i * 4 + 4 + l, i * 4 + 4 + k))
    faces += [(0, 1, 2, 3), tuple(seg * 4 + k for k in range(4))]
    return mesh(name, verts, faces)


def box(name, x, y, z):
    """x wide, y deep, z high, standing on the ground."""
    v = [(sx * x / 2, sy * y / 2, h) for h in (0, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    return mesh(name, v, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])


def tube(name, points, radius, seg=8):
    """A pipe along points; radius is a number or one per point."""
    pts = [Vector(p) for p in points]
    rad = radius if isinstance(radius, (list, tuple)) else [radius] * len(pts)
    verts, faces = [], []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, 1, 0))).normalized()
        up = side.cross(d)
        for k in range(seg):
            a = 2 * math.pi * k / seg
            verts.append(p + (side * math.cos(a) + up * math.sin(a)) * rad[i])
    for i in range(len(pts) - 1):
        for k in range(seg):
            l = (k + 1) % seg
            faces.append((i * seg + k, i * seg + l, i * seg + seg + l, i * seg + seg + k))
    faces += [list(range(seg)), [len(verts) - seg + k for k in range(seg)]]
    return mesh(name, verts, faces, smooth=True)


def shape(name, rows, cols, at, smooth=True, wrap=False):
    """A grid of rows x cols points at(u, v) with u, v from 0 to 1 (wrap joins the columns' ends)."""
    verts = [at(i / rows, j / cols) for i in range(rows + 1) for j in range(cols + (0 if wrap else 1))]
    w = cols if wrap else cols + 1
    faces = [(i * w + j, i * w + (j + 1) % w, (i + 1) * w + (j + 1) % w, (i + 1) * w + j)
             for i in range(rows) for j in range(cols)]
    return mesh(name, verts, faces, smooth)


def rock(name, seed, amount=0.35, detail=1.6, sub=4, smooth=False, squash=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
    off = Vector((seed * 13.7, seed * 5.1, seed * 9.3))
    for v in bm.verts:
        d = noise.fractal(v.co * detail + off, 0.9, 2.1, 5)
        v.co = v.co * (1 + amount * d)
        v.co = Vector((v.co.x * squash[0], v.co.y * squash[1], v.co.z * squash[2]))
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    for p in m.polygons:
        p.use_smooth = smooth
    return m


def ridge(name, r, height, seed, seg=360, rough=1.0, depth=0.5, base=-3.0, detail=5.0, rows=14):
    """Mountains all the way round at distance r: height(angle) is their height there."""
    off = Vector((seed * 7.7, seed * 3.3, 0))

    def at(u, v):
        a = v * 360
        p = polar(1, a)
        top = height(a) * (0.62 + 0.75 * rough * noise.fractal(p * detail + off, 0.8, 2.2, 6))
        crag = noise.fractal(p * detail * 3 + off + Vector((0, 0, u * 4)), 0.9, 2.1, 5)
        z = base + (max(top, 0) - base) * u ** 1.15
        return polar(r * (1 + depth * u + 0.05 * crag), a, z + crag * r * 0.012 * (1 - abs(2 * u - 1)))
    return shape(name, rows, seg, at, smooth=False, wrap=True)


# ---------- light and sky ----------
def sky(build, light=1.0):
    """build(nodes, direction, height) -> colour; height is the sine of the angle above the horizon."""
    w = bpy.data.worlds.new('sky')
    bpy.context.scene.world = w
    w.use_nodes = True
    n = Nodes(w.node_tree)
    d = n.vec('NORMALIZE', n.add('ShaderNodeTexCoord', out='Generated'))
    color = build(n, d, n.split(d)[2])
    seen = n.add('ShaderNodeLightPath', out='Is Camera Ray')
    power = n.math('ADD', n.math('MULTIPLY', seen, 1.0 - light), light)
    n.add('ShaderNodeOutputWorld', {0: n.add('ShaderNodeBackground', {0: color, 1: power})}, out=None)


def lamp(kind, loc, color, power, size=1.0, target=(0, 0, 0)):
    l = bpy.data.lights.new(kind, kind)
    l.color = color
    l.energy = power
    if kind == 'SUN':
        l.angle = math.radians(size)
    elif kind == 'AREA':
        l.size = size
    else:
        l.shadow_soft_size = size
    o = bpy.data.objects.new(kind, l)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    o.visible_camera = False
    if kind != 'SUN':
        o.visible_glossy = False  # no bright squares mirrored in a wet or icy floor
    bpy.context.scene.collection.objects.link(o)
    return o


# ---------- pictures ----------
def _render(path, samples):
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    s.cycles.samples = samples
    s.cycles.use_adaptive_sampling = True
    s.cycles.adaptive_threshold = 0.02
    s.cycles.use_denoising = True
    s.cycles.denoiser = 'OPENIMAGEDENOISE'
    s.cycles.max_bounces = 6
    s.cycles.transparent_max_bounces = 24
    s.cycles.sample_clamp_indirect = 6
    s.cycles.caustics_reflective = s.cycles.caustics_refractive = False
    s.cycles.seed = 7
    s.render.use_persistent_data = True
    s.render.resolution_percentage = 100
    s.render.image_settings.file_format = 'OPEN_EXR'
    s.render.image_settings.color_depth = '32'
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    os.remove(path)
    return px.reshape(h, w, 4)[:, :, :3]  # rows from the bottom up


def _blur(px, sigma, wrap):
    """A Gaussian blur; the wall's ends meet, so there it goes round across them."""
    def line(a, axis, around):
        r = max(1, int(sigma * 3))
        k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2).astype(np.float32)
        k /= k.sum()
        pad = [(0, 0)] * 3
        pad[axis] = (r, r)
        a = np.pad(a, pad, mode='wrap' if around else 'edge')
        n = a.shape[axis] + len(k) - 1
        n = 1 << (n - 1).bit_length()
        shape_ = [1, 1, 1]
        shape_[axis] = -1
        f = np.fft.rfft(a, n, axis=axis) * np.fft.rfft(k, n).reshape(shape_)
        out = np.fft.irfft(f, n, axis=axis).astype(np.float32)
        return out[tuple(slice(2 * r, 2 * r + px.shape[axis]) if i == axis else slice(None) for i in range(3))]
    return line(line(px, 1, wrap), 0, False)


def _bloom(px, amount, wrap):
    """Light spreading round bright places, as in a camera."""
    if amount <= 0:
        return px
    bright = np.minimum(np.maximum(px - 0.9, 0), 12)
    unit = px.shape[1] / 4096 if wrap else px.shape[1] / 1024
    return px + amount * (0.5 * _blur(bright, 5 * unit, wrap) + 0.3 * _blur(bright, 18 * unit, wrap) + 0.2 * _blur(bright, 60 * unit, wrap))


def _save(px, path, look, exposure, quality=88):
    """Saves linear colours as a JPEG through Blender's own colour management."""
    s = bpy.context.scene
    s.view_settings.view_transform = 'AgX'
    s.view_settings.look = f'AgX - {look}'
    s.view_settings.exposure = exposure
    h, w = px.shape[:2]
    img = bpy.data.images.new('out', w, h, float_buffer=True)
    img.colorspace_settings.name = 'Linear Rec.709'
    img.pixels.foreach_set(np.dstack([px, np.ones((h, w), np.float32)]).astype(np.float32).ravel())
    s.render.image_settings.file_format = 'JPEG'
    s.render.image_settings.quality = quality
    img.save_render(path, scene=s)
    bpy.data.images.remove(img)


def _top_colour(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    return '0x' + ''.join(f'{round(float(c) * 255):02x}' for c in px.reshape(h, w, 4)[-4:, :, :3].mean((0, 1)))


def _camera():
    s = bpy.context.scene
    c = bpy.data.objects.new('camera', bpy.data.cameras.new('camera'))
    s.collection.objects.link(c)
    s.camera = c
    c.data.clip_end = 5000
    return c


def _shrink(px, f):
    h, w = px.shape[0] // f * f, px.shape[1] // f * f
    return px[:h, :w].reshape(h // f, f, w // f, f, 3).mean((1, 3))


def picture(out, name, look='Medium High Contrast', exposure=0.0, bloom=0.4, samples=96, size=1.0):
    """Renders <name>.jpg (the wall), <name>-floor.jpg and <name>-small.jpg (for the menu)."""
    s = bpy.context.scene
    c = _camera()
    tmp = os.path.join(out, f'.{name}.exr')

    # The wall: the inside of a cylinder seen from the player's eyes, as arenaBackdrop shows it.
    height = 2 * math.pi * RADIUS * WALL_SIZE[1] / WALL_SIZE[0]
    c.location = (0, 0, EYE)
    c.rotation_euler = (math.pi / 2, 0, 0)
    c.data.type = 'PANO'
    c.data.panorama_type = 'CENTRAL_CYLINDRICAL'
    c.data.central_cylindrical_radius = 1.0
    c.data.central_cylindrical_range_u_min = -math.pi
    c.data.central_cylindrical_range_u_max = math.pi
    c.data.central_cylindrical_range_v_min = -HORIZON * height / RADIUS
    c.data.central_cylindrical_range_v_max = (1 - HORIZON) * height / RADIUS
    s.render.resolution_x, s.render.resolution_y = (int(v * size) for v in WALL_SIZE)
    wall = _bloom(_render(tmp, samples), bloom, True)
    # Above the wall the room shows one flat colour: the picture's top fades into it.
    rows = wall.shape[0]
    top = wall[-max(2, rows // 100):].mean((0, 1))
    f = np.clip((np.arange(rows) / rows - 0.86) / 0.13, 0, 1)
    f = (f * f * (3 - 2 * f)).astype(np.float32)[:, None, None]
    wall = wall * (1 - f) + top * f
    _save(wall, os.path.join(out, f'{name}.jpg'), look, exposure)
    print(f'{name}: sky {_top_colour(os.path.join(out, name + ".jpg"))} (for src/arenas.js)', flush=True)
    _save(_shrink(wall, max(1, int(8 * size))), os.path.join(out, f'{name}-small.jpg'), look, exposure, 80)

    # The floor: straight down, the top of the picture is the front.
    c.data.type = 'ORTHO'
    c.data.ortho_scale = 2 * FLOOR_RADIUS
    c.location = (0, 0, 3)
    c.rotation_euler = (0, 0, 0)
    s.render.resolution_x = s.render.resolution_y = int(FLOOR_SIZE * size)
    _save(_bloom(_render(tmp, samples), bloom, False), os.path.join(out, f'{name}-floor.jpg'), look, exposure)
