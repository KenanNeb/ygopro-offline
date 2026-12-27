"""Makes the small monster files out of the KayKit character packs (Kay Lousberg, CC0).

    git clone https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0
    git clone https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0
    python3 kaykit.py <folder with both clones> <output folder>

Each pack file holds 76 to 95 moves and every weapon of the character: 3.6 to 4.9 MB. Here one
weapon set and six moves stay, the parts become one mesh (one draw call) and the colour picture
shrinks to 256 pixels. Needs numpy and Pillow.
"""
import glob
import io
import sys

import numpy as np
from PIL import Image

from glb import Glb, local_matrix, write_model

ALWAYS = {'run': 'Running_A', 'hit': 'Hit_A', 'death': 'Death_A', 'defend': 'Blocking'}
MODELS = {
    'knight': dict(file='Knight', drop=['1H_Sword_Offhand', 'Rectangle_Shield', 'Round_Shield', 'Spike_Shield', '2H_Sword'],
                   moves={'idle': 'Idle', 'attack': '1H_Melee_Attack_Slice_Diagonal'}),
    'mage': dict(file='Mage', drop=['Spellbook', '2H_Staff'],
                 moves={'idle': 'Idle', 'attack': 'Spellcast_Shoot'}),
    'barbarian': dict(file='Barbarian', drop=['1H_Axe_Offhand', 'Barbarian_Round_Shield', '1H_Axe', 'Mug'],
                      moves={'idle': '2H_Melee_Idle', 'attack': '2H_Melee_Attack_Chop'}),
    'skeleton': dict(file='Skeleton_Warrior', drop=[], add={'handslot.r': 'Skeleton_Blade', 'handslot.l': 'Skeleton_Shield_Small_A'},
                     moves={'idle': 'Idle_Combat', 'attack': '1H_Melee_Attack_Jump_Chop'}),
}
HELPERS = ('IK', 'control-')  # bones the artist animated with; the exported moves don't need them


def find(root, name):
    hits = [p for p in glob.glob(f'{root}/**/{name}', recursive=True) if '/fbx/' not in p]
    assert hits, f'{name} is not under {root}'
    return sorted(hits)[0]


def convert(root, out, key, spec):
    g = Glb(find(root, f'{spec["file"]}.glb'))
    nodes = g.j['nodes']
    parent = {c: i for i, n in enumerate(nodes) for c in n.get('children', [])}
    skin = g.j['skins'][0]
    inverse = {j: m.reshape(4, 4).T.astype(float) for j, m in zip(skin['joints'], g.read(skin['inverseBindMatrices']))}

    # The skeleton: every joint but the helpers, parents first.
    order = []
    def walk(i):
        n = nodes[i]
        if 'mesh' in n or any(h in n['name'] for h in HELPERS):
            return
        if i in inverse:
            order.append(i)
        for c in n.get('children', []):
            walk(c)
    walk(next(i for i, n in enumerate(nodes) if n['name'] == 'root'))
    index = {n: i for i, n in enumerate(order)}
    bones = [dict(name=nodes[n]['name'], parent=index.get(parent.get(n), -1),
                  translation=nodes[n].get('translation', [0, 0, 0]), rotation=nodes[n].get('rotation', [0, 0, 0, 1]),
                  inverse=inverse[n]) for n in order]
    for b, n in zip(bones, order):
        assert np.allclose(nodes[n].get('scale', [1, 1, 1]), 1, atol=1e-3), b['name']

    parts = []
    def add(src, mesh, matrix, joint, remap=None):
        for p in src.j['meshes'][mesh]['primitives']:
            a = p['attributes']
            pos = src.read(a['POSITION']).astype(float) @ matrix[:3, :3].T + matrix[:3, 3]
            nrm = src.read(a['NORMAL']).astype(float) @ np.linalg.inv(matrix[:3, :3])
            nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
            n = len(pos)
            if joint is None:
                joints, weights = remap[src.read(a['JOINTS_0']).astype(int)], src.read(a['WEIGHTS_0']).astype(float)
                assert (joints[weights > 0.001] >= 0).all()
                joints = np.where(weights > 0.001, joints, 0)
            else:
                joints, weights = np.zeros((n, 4), int), np.tile([1.0, 0, 0, 0], (n, 1))
                joints[:, 0] = joint
            weights = weights / weights.sum(1, keepdims=True)
            parts.append(dict(pos=pos, nrm=nrm, uv=src.read(a['TEXCOORD_0']), joints=joints, weights=weights,
                              idx=src.read(p['indices']).ravel().astype(int)))

    for i, n in enumerate(nodes):
        if 'mesh' not in n or n['name'] in spec['drop']:
            continue
        if 'skin' in n:
            assert n['skin'] == 0 or g.j['skins'][n['skin']]['joints'] == skin['joints']
            add(g, n['mesh'], np.eye(4), None, np.array([index.get(j, -1) for j in skin['joints']]))
        else:  # a hat, cape or weapon that hangs on a bone: moved to where it is in the bind pose
            m, at = local_matrix(n), parent[i]
            while at not in index:
                m, at = local_matrix(nodes[at]) @ m, parent[at]
            add(g, n['mesh'], np.linalg.inv(inverse[at]) @ m, index[at])
    for slot, asset in spec.get('add', {}).items():
        extra = Glb(find(root, f'{asset}.gltf'))
        at = next(n for n in order if nodes[n]['name'] == slot)
        for n in extra.j['nodes']:
            if 'mesh' in n:
                add(extra, n['mesh'], np.linalg.inv(inverse[at]) @ local_matrix(n), index[at])

    start = np.cumsum([0] + [len(p['pos']) for p in parts])
    body = {k: np.concatenate([p[k] for p in parts]) for k in ('pos', 'nrm', 'uv', 'joints', 'weights')}
    body['idx'] = np.concatenate([p['idx'] + s for p, s in zip(parts, start)])

    clips = {}
    anims = {a['name']: a for a in g.j['animations']}
    for move, source in {**ALWAYS, **spec['moves']}.items():
        a, tracks = anims[source], {}
        for c in a['channels']:
            bone, path = index.get(c['target'].get('node')), c['target']['path']
            if bone is None or path == 'scale':
                continue
            s = a['samplers'][c['sampler']]
            assert s.get('interpolation', 'LINEAR') in ('LINEAR', 'STEP')
            v = g.read(s['output']).astype(float)
            rest = np.array(bones[bone][path], float)
            if path == 'translation' and np.abs(v - rest).max() < 1e-3:
                continue  # it stays where the skeleton already has it
            tracks.setdefault(bone, {})[path] = (g.read(s['input']).ravel().astype(float), v)
        clips[move] = tracks

    picture = Image.open(io.BytesIO(g.image(0))).convert('RGB').resize((256, 256), Image.LANCZOS)
    png = io.BytesIO()
    picture.quantize(200, dither=Image.Dither.NONE).save(png, 'PNG', optimize=True)
    write_model(f'{out}/{key}.glb', key, bones, [body], clips, png.getvalue(),
                {'source': f'KayKit {spec["file"]} by Kay Lousberg, CC0 1.0'})
    print(key, len(body['idx']) // 3, 'triangles', len(body['pos']), 'vertices', len(bones), 'bones')


if __name__ == '__main__':
    for key, spec in MODELS.items():
        convert(sys.argv[1], sys.argv[2], key, spec)
