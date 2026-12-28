"""Small reader and writer for binary glTF files, enough for the monster models."""
import json
import struct

import numpy as np

TYPES = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
DTYPES = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
CODES = {np.dtype(v).str: k for k, v in DTYPES.items()}


class Glb:
    """A .glb, or a .gltf with its .bin beside it: self.j is the JSON, read(i) an accessor as an array."""

    def __init__(self, path):
        data = open(path, 'rb').read()
        if data[:4] == b'glTF':
            n = struct.unpack('<I', data[12:16])[0]
            self.j = json.loads(data[20:20 + n])
            self.bin = data[20 + n + 8:]
        else:
            self.j = json.loads(data)
            uri = self.j['buffers'][0]['uri']
            assert '/' not in uri and '\\' not in uri and ':' not in uri, uri
            self.bin = open(path.rsplit('/', 1)[0] + '/' + uri, 'rb').read()

    def read(self, i):
        a = self.j['accessors'][i]
        v = self.j['bufferViews'][a['bufferView']]
        dt = np.dtype(DTYPES[a['componentType']])
        n = TYPES[a['type']]
        at = v.get('byteOffset', 0) + a.get('byteOffset', 0)
        stride = v.get('byteStride', dt.itemsize * n)
        rows = np.lib.stride_tricks.as_strided(
            np.frombuffer(self.bin, np.uint8, offset=at, count=stride * (a['count'] - 1) + dt.itemsize * n),
            (a['count'], dt.itemsize * n), (stride, 1))
        out = np.frombuffer(rows.tobytes(), dt).reshape(a['count'], n)
        if a.get('normalized'):
            out = np.maximum(out / np.iinfo(dt).max, -1).astype(np.float32)
        return out

    def image(self, i):
        v = self.j['bufferViews'][self.j['images'][i]['bufferView']]
        at = v.get('byteOffset', 0)
        return self.bin[at:at + v['byteLength']]


class Writer:
    def __init__(self):
        self.bin = bytearray()
        self.views, self.accessors = [], []

    def view(self, data, stride=None, target=None):
        while len(self.bin) % 4:
            self.bin.append(0)
        v = {'buffer': 0, 'byteOffset': len(self.bin), 'byteLength': len(data)}
        if stride:
            v['byteStride'] = stride
        if target:
            v['target'] = target
        self.bin += data
        self.views.append(v)
        return len(self.views) - 1

    def accessor(self, arr, kind, normalized=False, target=None, bounds=False):
        """arr: 2D array. Rows are padded to 4 bytes, as vertex data must be."""
        arr = np.ascontiguousarray(arr)
        width = arr.dtype.itemsize * arr.shape[1]
        pad = -width % 4 if target == 34962 else 0
        raw = arr.tobytes() if not pad else b''.join(r.tobytes() + b'\0' * pad for r in arr)
        a = {'bufferView': self.view(raw, width + pad if target == 34962 else None, target),
             'componentType': CODES[arr.dtype.str], 'count': len(arr), 'type': kind}
        if normalized:
            a['normalized'] = True
        if bounds:
            a['min'] = [float(x) for x in arr.min(0)]
            a['max'] = [float(x) for x in arr.max(0)]
        self.accessors.append(a)
        return len(self.accessors) - 1

    def save(self, path, j):
        while len(self.bin) % 4:
            self.bin.append(0)
        j = {**j, 'bufferViews': self.views, 'accessors': self.accessors, 'buffers': [{'byteLength': len(self.bin)}]}
        text = json.dumps(j, separators=(',', ':')).encode()
        text += b' ' * (-len(text) % 4)
        with open(path, 'wb') as f:
            f.write(b'glTF' + struct.pack('<II', 2, 12 + 8 + len(text) + 8 + len(self.bin)))
            f.write(struct.pack('<I', len(text)) + b'JSON' + text)
            f.write(struct.pack('<I', len(self.bin)) + b'BIN\0' + self.bin)


def quat_matrix(q):
    x, y, z, w = q
    return np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def local_matrix(node):
    if 'matrix' in node:
        return np.array(node['matrix'], float).reshape(4, 4).T
    m = np.eye(4)
    m[:3, :3] = quat_matrix(node.get('rotation', [0, 0, 0, 1])) * np.array(node.get('scale', [1, 1, 1]))
    m[:3, 3] = node.get('translation', [0, 0, 0])
    return m


def thin(times, values, tol):
    """Leaves out keys that lie on the line between their neighbours (within tol)."""
    keep = [0]
    last = len(times) - 1
    while keep[-1] < last:
        a = keep[-1]
        b = a + 1
        while b < last:
            n = b + 1
            t = (times[a + 1:n] - times[a]) / (times[n] - times[a])
            line = values[a] + t[:, None] * (values[n] - values[a])
            if np.abs(line - values[a + 1:n]).max() > tol:
                break
            b = n
        keep.append(b)
    if len(keep) == 2 and np.abs(values[0] - values[last]).max() <= tol:
        keep = keep[:1]
    return times[keep], values[keep]


def write_model(path, name, bones, prims, clips, image, extras=None, palette=False):
    """One skinned mesh with its moves.

    bones: [{name, parent (index or -1), local (translation, rotation), inverse (4x4)}], parents first
    prims: [{pos, nrm, uv, joints, weights, idx, material}]
    clips: {move: {bone index: {'rotation'|'translation': (times, values)}}}
    image: PNG bytes of the colours; palette: they are stripes of plain colour, so never blend far ones
    """
    w = Writer()
    nodes = []
    for b in bones:
        nodes.append({'name': b['name'], 'translation': [round(float(x), 6) for x in b['translation']],
                      'rotation': [round(float(x), 6) for x in b['rotation']]})
    for i, b in enumerate(bones):
        if b['parent'] >= 0:
            nodes[b['parent']].setdefault('children', []).append(i)
    primitives = []
    for p in prims:
        uv = np.clip(p['uv'], 0, 1)
        attrs = {
            'POSITION': w.accessor(p['pos'].astype(np.float32), 'VEC3', target=34962, bounds=True),
            'NORMAL': w.accessor(np.round(p['nrm'] * 127).astype(np.int8), 'VEC3', True, 34962),
            'TEXCOORD_0': w.accessor(np.round(uv * 65535).astype(np.uint16), 'VEC2', True, 34962),
            'JOINTS_0': w.accessor(p['joints'].astype(np.uint8), 'VEC4', target=34962),
            'WEIGHTS_0': w.accessor(weights8(p['weights']), 'VEC4', True, 34962),
        }
        idx = p['idx'].reshape(-1, 1)
        idx = idx.astype(np.uint16 if len(p['pos']) < 65535 else np.uint32)
        primitives.append({'attributes': attrs, 'indices': w.accessor(idx, 'SCALAR', target=34963), 'material': p.get('material', 0)})
    inverse = np.array([b['inverse'].T.reshape(16) for b in bones], np.float32)
    skin = {'joints': list(range(len(bones))), 'inverseBindMatrices': w.accessor(inverse, 'MAT4'), 'skeleton': 0}
    animations = []
    for move, tracks in clips.items():
        samplers, channels, shared = [], [], {}
        for bone, props in sorted(tracks.items()):
            for prop, (t, v) in props.items():
                t, v = thin(t, v, 0.0008 if prop == 'rotation' else 0.001)
                key = t.astype(np.float32).tobytes()
                if key not in shared:
                    shared[key] = w.accessor(t.astype(np.float32).reshape(-1, 1), 'SCALAR', bounds=True)
                if prop == 'rotation':
                    out = w.accessor(np.round(v * 32767).astype(np.int16), 'VEC4', True)
                else:
                    out = w.accessor(v.astype(np.float32), 'VEC3')
                samplers.append({'input': shared[key], 'output': out, 'interpolation': 'LINEAR'})
                channels.append({'sampler': len(samplers) - 1, 'target': {'node': bone, 'path': prop}})
        animations.append({'name': move, 'samplers': samplers, 'channels': channels})
    mesh_node = len(nodes)
    nodes.append({'name': name, 'mesh': 0, 'skin': 0})
    j = {
        'asset': {'version': '2.0', 'generator': 'ygopro xr/tools/monsters', **({'extras': extras} if extras else {})},
        'extensionsUsed': ['KHR_mesh_quantization'], 'extensionsRequired': ['KHR_mesh_quantization'],
        'scene': 0, 'scenes': [{'nodes': [i for i, b in enumerate(bones) if b['parent'] < 0] + [mesh_node]}],
        'nodes': nodes, 'meshes': [{'name': name, 'primitives': primitives}], 'skins': [skin], 'animations': animations,
        'images': [{'mimeType': 'image/png', 'bufferView': w.view(image)}],
        'samplers': [{'magFilter': 9729, 'minFilter': 9729 if palette else 9987, 'wrapS': 33071, 'wrapT': 33071}],
        'textures': [{'source': 0, 'sampler': 0}],
        'materials': [{'name': 'body', 'doubleSided': True, 'pbrMetallicRoughness': {
            'baseColorTexture': {'index': 0}, 'metallicFactor': 0, 'roughnessFactor': 0.7}}],
    }
    w.save(path, j)


def write_pieces(path, pieces, image, extras=None):
    """Plain meshes that share one picture of colour stripes. pieces: {name: dict(pos, nrm, uv, idx)}"""
    w = Writer()
    meshes = []
    for name, p in pieces.items():
        uv = np.clip(p['uv'], 0, 1)
        meshes.append({'name': name, 'primitives': [{'material': 0, 'indices': w.accessor(p['idx'].reshape(-1, 1).astype(np.uint16), 'SCALAR', target=34963), 'attributes': {
            'POSITION': w.accessor(p['pos'].astype(np.float32), 'VEC3', target=34962, bounds=True),
            'NORMAL': w.accessor(np.round(p['nrm'] * 127).astype(np.int8), 'VEC3', True, 34962),
            'TEXCOORD_0': w.accessor(np.round(uv * 65535).astype(np.uint16), 'VEC2', True, 34962)}}]})
    w.save(path, {
        'asset': {'version': '2.0', 'generator': 'ygopro xr/tools/monsters', **({'extras': extras} if extras else {})},
        'extensionsUsed': ['KHR_mesh_quantization'], 'extensionsRequired': ['KHR_mesh_quantization'],
        'scene': 0, 'scenes': [{'nodes': list(range(len(meshes)))}], 'nodes': [{'name': n, 'mesh': i} for i, n in enumerate(pieces)], 'meshes': meshes,
        'images': [{'mimeType': 'image/png', 'bufferView': w.view(image)}],
        'samplers': [{'magFilter': 9729, 'minFilter': 9729, 'wrapS': 33071, 'wrapT': 33071}], 'textures': [{'source': 0, 'sampler': 0}],
        'materials': [{'name': 'gear', 'doubleSided': True, 'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}, 'metallicFactor': 0, 'roughnessFactor': 0.5}}],
    })


def weights8(weights):
    out = np.floor(weights * 255 + 0.5).astype(int)
    out[np.arange(len(out)), weights.argmax(1)] += 255 - out.sum(1)
    return out.astype(np.uint8)
