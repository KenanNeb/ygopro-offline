"""Builds our own monsters out of simple shapes: soft parts are melted into one skin, hard parts
(eyes, horns, claws, wings) stay as they are. Everything is in the app's space: x to the monster's
left, y up, z to the front, feet at y = 0, about 2.4 units tall like the KayKit characters.

Needs the official bpy package from PyPI (Blender as a Python module) for the melting, and numpy
and Pillow.
"""
import io
import math

import bpy  # before bmesh and mathutils, which come with it
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image

from glb import write_model

FPS = 20


def rot(x=0, y=0, z=0):
    """Turn in degrees about x, then y, then z, as a 3x3 matrix."""
    a, b, c = np.radians([x, y, z])
    rx = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    ry = np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
    rz = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
    return rz @ ry @ rx


def quat(m):
    w = math.sqrt(max(0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    x = math.sqrt(max(0, 1 + m[0, 0] - m[1, 1] - m[2, 2])) / 2
    y = math.sqrt(max(0, 1 - m[0, 0] + m[1, 1] - m[2, 2])) / 2
    z = math.sqrt(max(0, 1 - m[0, 0] - m[1, 1] + m[2, 2])) / 2
    q = np.array([math.copysign(x, m[2, 1] - m[1, 2]), math.copysign(y, m[0, 2] - m[2, 0]), math.copysign(z, m[1, 0] - m[0, 1]), w])
    return q / np.linalg.norm(q)


def ellipsoid(centre, radii, turn=(0, 0, 0), seg=16, rings=10):
    v, f = [(0, 1, 0)], []
    for i in range(1, rings):
        a = math.pi * i / rings
        for k in range(seg):
            b = 2 * math.pi * k / seg
            v.append((math.sin(a) * math.cos(b), math.cos(a), math.sin(a) * math.sin(b)))
    v.append((0, -1, 0))
    at = lambda i, k: 1 + (i - 1) * seg + k % seg
    for k in range(seg):
        f.append((0, at(1, k + 1), at(1, k)))
        for i in range(1, rings - 1):
            f.append((at(i, k), at(i, k + 1), at(i + 1, k + 1), at(i + 1, k)))
        f.append((at(rings - 1, k), at(rings - 1, k + 1), len(v) - 1))
    return np.array(v) * radii @ rot(*turn).T + centre, f


def outward(v, f):
    """The faces of a closed shape, all turned to look out of it."""
    v = np.asarray(v, float)
    c = v.mean(0)
    volume = sum(np.dot(v[a[0]] - c, np.cross(v[a[k]] - c, v[a[k + 1]] - c)) for a in f for k in range(1, len(a) - 1))
    return v, [tuple(reversed(a)) for a in f] if volume < 0 else f


def curve(points, n):
    """n points on a smooth line through the given ones (Catmull-Rom)."""
    p = np.array(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for s in np.linspace(0, len(p) - 3 - 1e-9, n):
        i, t = int(s), s - int(s)
        a, b, c, d = p[i:i + 4]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)


def tube(points, radii, seg=10, n=None, flat=1.0):
    """A closed tube along a smooth line; flat < 1 squeezes it across. A last radius of 0 is a point."""
    n = n or len(points) * 3
    line = curve(points, n)
    r = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(radii)), radii)
    v, f = [], []
    side = None
    for i in range(n):
        d = line[min(i + 1, n - 1)] - line[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        if side is None:
            side = np.cross(d, [0, 1, 0] if abs(d[1]) < 0.9 else [0, 0, 1])
        side = side - d * side.dot(d)
        side /= np.linalg.norm(side)
        up = np.cross(side, d)
        for k in range(seg):
            a = 2 * math.pi * k / seg
            v.append(line[i] + max(r[i], 0.002) * (side * math.cos(a) * flat + up * math.sin(a)))
    for i in range(n - 1):
        for k in range(seg):
            a, b = i * seg + k, i * seg + (k + 1) % seg
            f.append((a, b, b + seg, a + seg))
    v += [line[0], line[-1]]
    for k in range(seg):
        f.append((len(v) - 2, (k + 1) % seg, k))
        f.append((len(v) - 1, (n - 1) * seg + k, (n - 1) * seg + (k + 1) % seg))
    return np.array(v), f


def lathe(profile, centre=(0, 0, 0), turn=(0, 0, 0), seg=20, loop=False, wave=(0, 0)):
    """A shape turned on the y axis from (radius, height) points; closed when it starts and ends at
    radius 0, or with loop=True, which joins the last point to the first (a ring). wave: (how many,
    how deep) folds of its outer edge, strongest at the first point."""
    v, f, rows = [], [], []
    for i, (r, y) in enumerate(profile):
        if r < 1e-6:
            rows.append([len(v)] * seg)
            v.append((0, y, 0))
            continue
        rows.append(list(range(len(v), len(v) + seg)))
        for k in range(seg):
            a = 2 * math.pi * k / seg
            rr = r * (1 + wave[1] * math.cos(wave[0] * a) * (1 - i / len(profile)) ** 2)
            v.append((rr * math.cos(a), y, rr * math.sin(a)))
    for a, b in zip(rows, rows[1:] + ([rows[0]] if loop else [])):
        for k in range(seg):
            n = (k + 1) % seg
            face = [a[k], b[k], b[n], a[n]]
            face = [x for i, x in enumerate(face) if x != face[i - 1]]
            if len(face) > 2:
                f.append(tuple(face))
    return np.array(v, float) @ rot(*turn).T + centre, f


def ring(radius, thick, centre=(0, 0, 0), turn=(0, 0, 0), seg=20, sides=6):
    """A ring round the y axis."""
    at = [2 * math.pi * i / sides for i in range(sides)]
    return lathe([(radius + thick * math.cos(a), thick * math.sin(a)) for a in at], centre, turn, seg, loop=True)


def both(name, x, y, z):
    """The same turn for a left and a right bone, mirrored."""
    return {f'{name}.l': (x, y, z), f'{name}.r': (x, -y, -z)}


def box(centre, size, turn=(0, 0, 0), bevel=0.0, taper=1.0):
    """A box with cut edges; taper scales its top."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        k = taper if v.co.y > 0 else 1
        v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1], v.co.z * size[2] * k))
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect='EDGES')
    bm.verts.index_update()
    out = np.array([v.co for v in bm.verts]) @ rot(*turn).T + centre, [tuple(v.index for v in f.verts) for f in bm.faces]
    bm.free()
    return out


def inside(tree, p):
    """Whether a point is inside a closed shape: a ray from it meets the shape an odd number of times."""
    d, at, met = Vector((0.36, 0.48, 0.8)), Vector(p), 0
    while met < 50:
        hit = tree.ray_cast(at, d)[0]
        if hit is None:
            break
        at = hit + d * 1e-5
        met += 1
    return met % 2 == 1


class Monster:
    def __init__(self, name, slots):
        self.name = name
        self.slots = list(slots)      # colour names, in palette order
        self.colours = slots          # name -> (dark, light)
        self.bones = {}               # name -> (parent, joint position)
        self.order = []
        self.soft, self.hard = [], []
        self.rows = []
        self.clips = {}

    def bone(self, name, parent, at, tip=None):
        """tip: the other end of the bone, for spreading the skin's weights."""
        self.bones[name] = dict(parent=parent, at=np.array(at, float), tip=np.array(tip if tip is not None else at, float))
        self.order.append(name)

    def skin(self, shape, slot, *bones):
        self.soft.append((*outward(*shape), slot, bones))

    def add(self, shape, slot, bone, smooth=False, sheet=False):
        """A hard part (sheet: a thin one with two sides, like a wing). bone: one bone's name, or a function of a point giving {bone: weight}."""
        self.hard.append((*(shape if sheet else outward(*shape)), slot, bone, smooth))

    def plates(self, rows, slot, thick=0.022):
        """Overlapping belly plates laid on the front of the skin. rows: (y of the lower edge, y of
        the upper edge, half the width at the lower edge, half the width at the upper edge)."""
        self.rows += [(r, slot, thick) for r in rows]

    def _lay_plates(self, pos, tri, w):
        tree = BVHTree.FromPolygons([Vector(p) for p in pos], [tuple(int(i) for i in t) for t in tri])
        from_skin = lambda p: {self.order[b]: w[i, b] for i in [np.linalg.norm(pos - p, axis=1).argmin()] for b in np.nonzero(w[i] > 0.01)[0]}
        for (y0, y1, half0, half1), slot, thick in self.rows:
            n, v, f = 8, [], []
            for y, half, out in ((y1, half1, 0.004), (y0 + (y1 - y0) * 0.3, half0, thick), (y0, half0 * 0.94, thick), (y0 - 0.004, half0 * 0.92, -0.01)):
                for i in range(n + 1):
                    x = half * (2 * i / n - 1)
                    # rounded ends: the plate's lower edge curves up towards its sides
                    yy = y + (y1 - y0) * 0.35 * (x / half) ** 2 * (y < y1)
                    hit, normal, *_ = tree.ray_cast(Vector((x, yy, 2)), Vector((0, 0, -1)))
                    edge = 1 - (abs(x) / half) ** 6
                    v.append(np.array(hit) + np.array(normal) * (out * edge - 0.012 * (1 - edge)))
            for r in range(3):
                for i in range(n):
                    a = r * (n + 1) + i
                    f.append((a, a + n + 1, a + n + 2, a + 1))
            self.hard.append((np.array(v), f, slot, from_skin, True))

    def clip(self, name, seconds, pose, loop=False):
        """pose(t from 0 to 1) gives {bone: (x, y, z degrees)} and {'bone@': (x, y, z) shift}."""
        n = max(2, round(seconds * FPS))
        times = np.linspace(0, seconds, n + 1)
        tracks = {}
        for i, t in enumerate(times):
            p = pose(0.0 if loop and i == n else i / n)
            for key, v in p.items():
                move = key.endswith('@')
                b = self.order.index(key.rstrip('@'))
                kind = 'translation' if move else 'rotation'
                value = self._local(b) + v if move else quat(rot(*v))
                rest = self._local(b) if move else np.array([0, 0, 0, 1.0])
                tracks.setdefault(b, {}).setdefault(kind, np.tile(rest, (n + 1, 1)))[i] = value
        self.clips[name] = {b: {k: (times, v) for k, v in tr.items()} for b, tr in tracks.items()}

    def _local(self, i):
        b = self.bones[self.order[i]]
        return b['at'] - (self.bones[b['parent']]['at'] if b['parent'] else 0)

    # ---- the skin ----
    def _melt(self, voxel, triangles, smooth):
        bm = bmesh.new()
        for v, f, *_ in self.soft:
            vs = [bm.verts.new(x) for x in v]
            for face in f:
                bm.faces.new([vs[i] for i in face])
        me = bpy.data.meshes.new('soft')
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new('soft', me)
        bpy.context.scene.collection.objects.link(ob)
        def apply(kind, **opts):
            m = ob.modifiers.new('m', kind)
            for k, x in opts.items():
                setattr(m, k, x)
            new = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
            ob.modifiers.clear()
            ob.data = new
        apply('REMESH', mode='VOXEL', voxel_size=voxel)
        apply('SMOOTH', factor=0.5, iterations=smooth)
        ob.data.calc_loop_triangles()
        apply('DECIMATE', ratio=min(1, triangles / len(ob.data.loop_triangles)), use_symmetry=True, symmetry_axis='X')
        ob.data.calc_loop_triangles()
        pos = np.array([v.co for v in ob.data.vertices])
        nrm = np.array([v.normal for v in ob.data.vertices])
        tri = np.array([t.vertices for t in ob.data.loop_triangles])
        bpy.data.objects.remove(ob)
        return pos, nrm, tri

    def _weights(self, pos, tri):
        """Each skin point follows the bones of the part it came from, blended with its neighbours."""
        trees = [BVHTree.FromPolygons([Vector(x) for x in v], f) for v, f, *_ in self.soft]
        w = np.zeros((len(pos), len(self.order)))
        part = np.zeros(len(pos), int)
        for i, p in enumerate(pos):
            best = 1e9
            for k, t in enumerate(trees):
                hit, n, _, d = t.find_nearest(Vector(p))
                # (the nearest point may be on an edge, where the normal alone does not tell)
                if (Vector(p) - hit).dot(n) < 0 and inside(t, p):
                    d = -d
                if d < best:
                    best, part[i] = d, k
            names = self.soft[part[i]][3]
            dist = []
            for b in names:
                a, c = self.bones[b]['at'], self.bones[b]['tip']
                ac = c - a
                t = np.clip((p - a).dot(ac) / max(ac.dot(ac), 1e-9), 0, 1)
                dist.append(np.linalg.norm(p - a - t * ac))
            d = np.array(dist)
            k = np.exp(-((d - d.min()) / 0.09) ** 2)
            for b, x in zip(names, k / k.sum()):
                w[i, self.order.index(b)] += x
        edges = np.unique(np.sort(np.vstack([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), 1), axis=0)
        for _ in range(4):
            total, count = w.copy(), np.ones(len(pos))
            np.add.at(total, edges[:, 0], w[edges[:, 1]])
            np.add.at(total, edges[:, 1], w[edges[:, 0]])
            np.add.at(count, edges[:, 0], 1)
            np.add.at(count, edges[:, 1], 1)
            w = total / count[:, None]
        return w, part

    def build(self, path, voxel=0.045, triangles=2600, smooth=5):
        pos, nrm, tri = self._melt(voxel, triangles, smooth)
        w, part = self._weights(pos, tri)
        self._lay_plates(pos, tri, w)
        P, N, S, W, I = [], [], [], [], []
        # The skin: a point is shared by faces of one colour only.
        known = {}
        for t in tri:
            slot = self.soft[np.bincount(part[t]).argmax()][2]
            for i in t:
                if (i, slot) not in known:
                    known[i, slot] = len(P)
                    P.append(pos[i]); N.append(nrm[i]); S.append(slot); W.append(w[i])
                I.append(known[i, slot])
        for v, f, slot, bone, smooth_part in self.hard:
            v = np.asarray(v, float)
            weights = []
            for p in v:
                row = np.zeros(len(self.order))
                for b, x in ({bone: 1.0} if isinstance(bone, str) else bone(p)).items():
                    row[self.order.index(b)] = x
                weights.append(row)
            normals = np.zeros_like(v)
            faces = [(a[0], a[k], a[k + 1]) for a in f for k in range(1, len(a) - 1)]
            for a, b, c in faces:
                normals[[a, b, c]] += np.cross(v[b] - v[a], v[c] - v[a])
            if smooth_part:
                base = len(P)
                P += list(v); W += weights; S += [slot] * len(v)
                N += list(normals / np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9))
                I += [base + i for t in faces for i in t]
            else:
                for a, b, c in faces:
                    n = np.cross(v[b] - v[a], v[c] - v[a])
                    n /= max(np.linalg.norm(n), 1e-9)
                    for i in (a, b, c):
                        I.append(len(P)); P.append(v[i]); N.append(n); S.append(slot); W.append(weights[i])
        P, N, W, I = np.array(P), np.array(N), np.array(W), np.array(I)
        shade = self._shade(P, N, I.reshape(-1, 3))
        # Softer on the skin, so a horn or a spike leaves no dark spot on it.
        t = I.reshape(-1, 3)[:len(tri)]
        for _ in range(3):
            total, count = shade * 1.0, np.ones(len(P))
            for a, b in ((0, 1), (1, 2), (2, 0)):
                np.add.at(total, t[:, a], shade[t[:, b]])
                np.add.at(total, t[:, b], shade[t[:, a]])
                np.add.at(count, t[:, a], 1)
                np.add.at(count, t[:, b], 1)
            shade = total / count
        uv = np.stack([[(self.slots.index(s) + 0.5) / len(self.slots) for s in S], 1 - shade], 1)
        top = np.argsort(-W, 1)[:, :4]
        weights = np.take_along_axis(W, top, 1)
        weights /= weights.sum(1, keepdims=True)
        joints = np.where(weights > 0.002, top, 0)
        bones = []
        for i, name in enumerate(self.order):
            inv = np.eye(4)
            inv[:3, 3] = -self.bones[name]['at']
            parent = self.bones[name]['parent']
            bones.append(dict(name=name, parent=self.order.index(parent) if parent else -1,
                              translation=self._local(i), rotation=[0, 0, 0, 1], inverse=inv))
        write_model(path, self.name, bones, [dict(pos=P, nrm=N, uv=uv, joints=joints, weights=weights, idx=I)],
                    self.clips, self.palette_png(), {'source': 'made for this game with xr/tools/monsters, CC0 1.0'}, palette=True)
        print(self.name, len(I) // 3, 'triangles', len(P), 'vertices', len(bones), 'bones')

    def _shade(self, P, N, tri):
        """0 dark to 1 light: how open each point is to the sky and the sides."""
        tree = BVHTree.FromPolygons([Vector(p) for p in P], [tuple(int(i) for i in t) for t in tri])
        rng = np.random.default_rng(7)
        rays = rng.normal(size=(40, 3))
        rays /= np.linalg.norm(rays, axis=1, keepdims=True)
        out = np.zeros(len(P))
        for i, (p, n) in enumerate(zip(P, N)):
            dirs = rays * np.sign(rays @ n)[:, None]
            start = Vector(p + n * 0.02)
            open_ = sum(tree.ray_cast(start, Vector(d), 0.7)[0] is None for d in dirs) / len(dirs)
            out[i] = 0.55 * open_ + 0.25 * (n[1] * 0.5 + 0.5) + 0.2 * np.clip(p[1] / 2.2, 0, 1)
        lo, hi = np.percentile(out, [3, 97])
        return np.clip((out - lo) / (hi - lo), 0.02, 0.98)

    def palette_png(self):
        h, wide = 32, 4
        img = np.zeros((h, wide * len(self.slots), 3))
        for i, s in enumerate(self.slots):
            dark, light = [np.array([int(c[k:k + 2], 16) for k in (1, 3, 5)], float) for c in self.colours[s]]
            for y in range(h):
                img[y, i * wide:(i + 1) * wide] = light + (dark - light) * y / (h - 1)
        out = io.BytesIO()
        Image.fromarray(img.round().astype(np.uint8)).save(out, 'PNG', optimize=True)
        return out.getvalue()


# ---------- parts that many monsters have ----------
def eyes(m, at, size, turn=(0, 0, 0), bone='head', slot='eye', pupil=(0.3, 0.75), shine=True):
    """A pair of eyes; at, size and turn are those of the left one."""
    out = rot(*turn) @ np.array([0, 0, 1.0])
    for s in (1, -1):
        flip = np.array([s, 1, 1])
        t = (turn[0], turn[1] * s, turn[2] * s)
        m.add(ellipsoid(np.array(at) * flip, size, t, 14, 8), slot, bone, True)
        front = (np.array(at) + out * size[2] * 0.72) * flip
        m.add(ellipsoid(front, (size[0] * pupil[0], size[1] * pupil[1], size[2] * 0.45), t, 10, 6), 'dark', bone, True)
        if shine:
            m.add(ellipsoid(front + out * flip * size[2] * 0.36 + [0, size[1] * 0.38, 0], (size[0] * 0.17, size[1] * 0.17, size[2] * 0.14), t, 6, 4), 'white', bone, True)


def cone(m, a, b, r, slot, bone, bend=(0, 0, 0), sides=6, n=4, flat=1.0, smooth=False):
    """A tooth, claw, spike or horn from a to its point b."""
    a, b = np.array(a, float), np.array(b, float)
    m.add(tube([a, (a + b) / 2 + bend, b], [r, r * 0.72, 0], sides, n, flat), slot, bone, smooth)


def claws(m, at, s, bone, spread=0.09, long=0.13, r=0.042, slot='horn', count=3):
    """Toes' claws in front of a foot at `at` (x of the left foot), pointing forward and down."""
    x, y, z = at
    for i in range(count):
        dx = (i - (count - 1) / 2) * spread
        m.add(tube([(x * s + dx, y, z), (x * s + dx * 1.15, y - 0.01, z + long * 0.6), (x * s + dx * 1.2, max(0.01, y - 0.06), z + long)], [r, r * 0.76, 0], 5, 4), slot, bone)


def stone(centre, radii, seed, turn=(0, 0, 0), seg=8, rings=5, rough=0.13):
    """An uneven boulder with flat faces."""
    rng = np.random.default_rng(seed)
    v, f = ellipsoid((0, 0, 0), (1, 1, 1), (0, 0, 0), seg, rings)
    # squarer than a ball, and every corner a little off
    v = np.sign(v) * np.abs(v) ** 0.72 * (1 + rng.uniform(-rough, rough, (len(v), 1)))
    return v * radii @ rot(*turn).T + centre, f


def feather(m, a, b, wide, slot, bone, sag=0.0, flat=0.16, sides=6, n=5):
    """A flat leaf from a to b, widest a little past its middle."""
    a, b = np.array(a, float), np.array(b, float)
    m.add(tube([a, a + (b - a) * 0.35 - [0, sag * 0.7, 0], a + (b - a) * 0.72 - [0, sag, 0], b], [wide * 0.45, wide * 0.9, wide, 0], sides, n, flat), slot, bone, True)


def wave(t, phase=0.0):
    return math.sin(2 * math.pi * (t + phase))


def keys(t, *points):
    """A smooth value through (time, value) points; values may be numbers or tuples."""
    for (a, x), (b, y) in zip(points, points[1:]):
        if t <= b:
            s = np.clip((t - a) / (b - a), 0, 1)
            s = s * s * (3 - 2 * s)
            return np.array(x, float) + (np.array(y, float) - np.array(x, float)) * s
    return np.array(points[-1][1], float)
