import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import * as THREE from 'three';
import * as SkeletonUtils from 'three/addons/utils/SkeletonUtils.js';
import { GEAR_FILE, KEY_MONSTERS, MODELS, MONSTER_CHOICES, MOVES, PALETTES, RACE, VANISH, MonsterStage, attackTimes, heightFor, modelFor, monsterPreview, paletteStripes, paletteTexture, readMonsters, vanished, vanishing } from '../src/monsters.js';
import { readAttack } from '../src/core.js';
import { CARRY, PLACE, gearFor, gearForName, placesFor } from '../src/gear.js';
import { MENU_LANGUAGES, menuStrings } from '../src/menutext.js';
import { LANGUAGES, strings } from '../src/i18n.js';

const card = (race, more = {}) => ({ code: 1, type: 0x11, race, attribute: 0x04, level: 4, ...more });

test('a card\'s type picks the model, a type without one or a spell gets none', () => {
  assert.equal(modelFor(card(RACE.DRAGON)), 'dragon');
  assert.equal(modelFor(card(RACE.WYRM)), 'dragon');
  assert.equal(modelFor(card(RACE.WARRIOR)), 'knight');
  assert.equal(modelFor(card(RACE.BEAST_WARRIOR)), 'barbarian');
  assert.equal(modelFor(card(RACE.SPELLCASTER)), 'mage');
  assert.equal(modelFor(card(RACE.ZOMBIE)), 'skeleton');
  assert.equal(modelFor(card(RACE.MACHINE)), 'robot');
  assert.equal(modelFor(card(RACE.FIEND)), 'fiend');
  assert.equal(modelFor(card(RACE.FAIRY)), 'fairy');
  const rest = { BEAST: 'beast', WINGED_BEAST: 'bird', CYBERSE: 'cyber', AQUA: 'toad', INSECT: 'beetle', ROCK: 'golem', PLANT: 'plant', REPTILE: 'lizard', PSYCHIC: 'psychic', PYRO: 'flame',
    DINOSAUR: 'dino', FISH: 'fish', THUNDER: 'thunder', SEA_SERPENT: 'serpent', ILLUSION: 'phantom', DIVINE: 'titan', CREATOR: 'titan' };
  for (const [race, model] of Object.entries(rest)) assert.equal(modelFor(card(RACE[race])), model);
  for (const race of Object.values(RACE)) assert.ok(modelFor(card(race)), 'every type has a model');
  assert.equal(modelFor(card(0)), null);
  assert.equal(modelFor({ ...card(RACE.DRAGON), type: 0x2 }), null);
  assert.equal(modelFor({ ...card(RACE.DRAGON), type: 0x4 }), null); // a trap, also when it stands as a monster
  assert.equal(modelFor(undefined), null);
});

test('the choice is 3D monsters unless cards only is saved, with a small picture and words for each', () => {
  const saved = v => readMonsters({ getItem: k => (k === KEY_MONSTERS ? v : null) });
  assert.deepEqual([null, 'junk', '3d', 'cards'].map(saved), ['3d', '3d', '3d', 'cards']);
  for (const c of MONSTER_CHOICES) {
    assert.ok(statSync(new URL(`../public/${monsterPreview(c)}`, import.meta.url)).size < 8e4, c);
    for (const l of MENU_LANGUAGES) assert.ok(menuStrings(l).monsters.names[c], `${l} ${c}`);
  }
  for (const l of LANGUAGES) for (const k of ['monsters3d', 'monstersCards']) assert.ok(strings(l)[k], `${l} ${k}`);
});

test('no type is given to two models', () => {
  let seen = 0;
  for (const m of Object.values(MODELS)) { assert.equal(seen & m.races, 0); seen |= m.races; }
});

test('a higher level stands taller, and a link rating counts double', () => {
  const m = MODELS.knight;
  assert.ok(heightFor(card(1, { level: 1 }), m) < heightFor(card(1, { level: 8 }), m));
  assert.equal(heightFor(card(1, { level: 3, type: 0x4000001 }), m), heightFor(card(1, { level: 6 }), m));
  assert.equal(heightFor(card(1, { level: 0x01010004 }), m), heightFor(card(1), m)); // pendulum scales above the level
});

// The model files as the app reads them: small, one skinned mesh, every move, sound weights.
const dir = new URL('../public/monsters/', import.meta.url);
function openGlb(file) {
  const b = readFileSync(new URL(file, dir));
  const n = b.readUInt32LE(12);
  return { size: b.length, j: JSON.parse(b.subarray(20, 20 + n).toString()), bin: b.subarray(20 + n + 8) };
}
for (const [key, m] of Object.entries(MODELS)) {
  test(`${m.file} is small and has the moves the stage plays`, () => {
    const { size, j, bin } = openGlb(m.file);
    assert.ok(size < 420 * 1024, `${size} bytes`);
    const names = j.animations.map(a => a.name);
    for (const move of [...MOVES, ...(m.fight === 'melee' ? ['run'] : [])]) assert.ok(names.includes(move), move);
    assert.equal(j.skins.length, 1);
    assert.ok(j.skins[0].joints.length <= 40);
    assert.equal(j.meshes.length, 1);
    if (m.mouth) assert.ok(j.nodes.some(n => n.name === m.mouth));
    assert.ok(m.strike > 0.2 && m.strike < 0.7);
    let triangles = 0;
    for (const p of j.meshes[0].primitives) {
      triangles += j.accessors[p.indices].count / 3;
      const pos = j.accessors[p.attributes.POSITION];
      assert.ok(pos.min[1] > -0.05 && pos.min[1] < 0.1, `feet at ${pos.min[1]}`);
      assert.ok(pos.max[1] > 1.8 && pos.max[1] < 3.2, `head at ${pos.max[1]}`);
      const w = j.accessors[p.attributes.WEIGHTS_0], v = j.bufferViews[w.bufferView], at = v.byteOffset + (w.byteOffset ?? 0);
      for (let i = 0; i < w.count; i++) {
        let sum = 0;
        for (let k = 0; k < 4; k++) sum += bin[at + i * v.byteStride + k];
        assert.equal(sum, 255);
      }
    }
    assert.ok(triangles < 8000, `${triangles} triangles`);
  });
}

test('every model file is listed with its maker and licence', () => {
  const readme = readFileSync(new URL('README.md', dir), 'utf8');
  const files = readdirSync(dir).filter(f => f.endsWith('.glb')).sort();
  assert.deepEqual(files, [GEAR_FILE, ...Object.values(MODELS).map(m => m.file)].sort());
  for (const f of files) assert.match(readme, new RegExp(`\`${f}\` \\|.*\\| CC0 1\\.0 \\|`));
  assert.ok(files.reduce((n, f) => n + statSync(new URL(f, dir)).size, 0) < 12 * 1024 * 1024);
});

test('palettes give every slot a colour for every attribute', () => {
  for (const name of Object.keys(PALETTES)) for (const attribute of [0, 1, 2, 4, 8, 16, 32, 64]) {
    const stripes = paletteStripes(name, attribute);
    assert.equal(stripes.length, PALETTES[name].slots.length);
    for (const s of stripes) for (const c of [...s.dark, ...s.light]) assert.ok(c >= 0 && c <= 255);
  }
  // The attributes' common colours: on the slots a palette names, and not for its own attribute.
  const fur = a => paletteStripes('beast', a)[0].light;
  assert.deepEqual(fur(1), [0xe2, 0xa0, 0x4c]);
  assert.deepEqual(fur(2), [0x4a, 0x9a, 0xe0]);
  for (const p of Object.values(PALETTES)) for (const s of [...p.tint ?? [], ...p.accent ?? []]) assert.ok(p.slots.includes(s), s);
  const t = paletteTexture(THREE, paletteStripes('dragon', 2));
  assert.deepEqual([...t.image.data.slice(0, 3)], [0x3f, 0x8f, 0xe0]); // the light end is on top
});

test('our own files have the stripes of their palette, so a card\'s attribute can change them', () => {
  for (const m of Object.values(MODELS).filter(m => m.palette)) {
    const { j, bin } = openGlb(m.file);
    assert.equal(j.samplers[0].minFilter, 9729);
    const png = bin.subarray(j.bufferViews[j.images[0].bufferView].byteOffset ?? 0);
    assert.equal(png.readUInt32BE(16), PALETTES[m.palette].slots.length * 4, `${m.file}: the width of its colour picture`);
    // The model's script has the same colours in the same order.
    const script = readFileSync(new URL(`../tools/monsters/${m.palette}.py`, import.meta.url), 'utf8');
    const named = [...script.matchAll(/'(\w+)': \('(#[0-9a-f]{6})', '(#[0-9a-f]{6})'\)/g)].map(x => [x[1], [x[2], x[3]]]);
    assert.deepEqual(named, PALETTES[m.palette].slots.map(s => [s, PALETTES[m.palette].base[s]]));
  }
});

test('the engine\'s attack message: who attacks whom, or nobody', () => {
  const msg = [110, 0, 4, 2, 1, 1, 4, 3, 1, 99];
  assert.deepEqual(readAttack(msg), { from: { player: 0, sequence: 2 }, target: { player: 1, sequence: 3 } });
  assert.deepEqual(readAttack([110, 1, 4, 5, 1, 0, 0, 0, 0]), { from: { player: 1, sequence: 5 }, target: null });
  assert.equal(readAttack([111, 0, 4, 2, 1, 1, 4, 3, 1]), null);
  assert.equal(readAttack([110]), null);
});

test('waiting attacks are played faster, and none lasts long', () => {
  const one = attackTimes('melee', 0.3, 1), five = attackTimes('melee', 0.3, 1, 4);
  assert.ok(five.run + five.move + five.back < one.run + one.move + one.back);
  for (const f of ['melee', 'breath', 'bolt']) { const t = attackTimes(f, 1, 3); assert.ok(t.run + t.move + t.back < 2.7); }
});

// ---------- the stage, with a stick figure in place of the files ----------
function fakeGltf(seconds = 1) {
  const bone = new THREE.Bone();
  bone.name = 'jaw';
  const geo = new THREE.BoxGeometry(1, 2, 1).translate(0, 1, 0);
  const n = geo.attributes.position.count;
  geo.setAttribute('skinIndex', new THREE.Uint16BufferAttribute(new Uint16Array(n * 4), 4));
  geo.setAttribute('skinWeight', new THREE.Float32BufferAttribute(Array.from({ length: n * 4 }, (_, i) => (i % 4 ? 0 : 1)), 4));
  const mesh = new THREE.SkinnedMesh(geo, new THREE.MeshStandardMaterial());
  mesh.add(bone);
  mesh.bind(new THREE.Skeleton([bone]));
  const scene = new THREE.Group();
  scene.add(mesh);
  const clip = name => new THREE.AnimationClip(name, seconds, [new THREE.VectorKeyframeTrack('jaw.position', [0, seconds], [0, 0, 0, 0, 0.1, 0])]);
  return { scene, animations: [...MOVES, 'run'].map(clip) };
}
async function stageWith(list) {
  const heard = [];
  const stage = new MonsterStage({ THREE, load: async () => fakeGltf(), clone: SkeletonUtils.clone, onStrike: k => heard.push(k) });
  stage.sync(list);
  await new Promise(r => setTimeout(r));
  return { stage, heard, run: (s, each) => { for (let t = 0; t < s; t += 1 / 60) { stage.update(1 / 60); each?.(t); } } };
}
const on = (uid, race, x, z, more = {}) => ({ uid, card: card(race, { code: uid }), owner: z > 0 ? 0 : 1, x, z, rot: z > 0 ? 0 : Math.PI, defense: false, ...more });

test('a monster appears when its file has come, grows and faces the other side', async () => {
  const { stage, run } = await stageWith([on(1, RACE.WARRIOR, 0.1, 0.12), on(2, RACE.WARRIOR, 0.1, -0.12), on(3, 0, 0, 0.12)]);
  assert.ok(stage.has(1) && stage.has(2) && !stage.has(3));
  run(1);
  const [a, b] = [stage.monsters.get(1), stage.monsters.get(2)];
  assert.ok(Math.cos(a.holder.rotation.y - Math.PI) > 0.999); // player 0 sits at +z, so its monster looks to -z
  assert.ok(Math.cos(b.holder.rotation.y) > 0.999);
  assert.ok(Math.abs(a.body.scale.x * 2 - a.height) < 1e-6);
  assert.deepEqual(stage.targets().map(t => t.userData.uid), [1, 2]);
});

test('a fighter runs to its target, strikes it and comes back', async () => {
  const { stage, heard, run } = await stageWith([on(1, RACE.WARRIOR, 0, 0.12), on(2, RACE.ZOMBIE, 0.1, -0.12)]);
  run(1);
  stage.attack({ uid: 1, target: 2, at: { x: 0.1, z: -0.12 } });
  let nearest = 1, reacted = false;
  const [a, b] = [stage.monsters.get(1), stage.monsters.get(2)];
  run(3, () => { nearest = Math.min(nearest, a.holder.position.distanceTo(b.holder.position)); reacted ||= b.react > 0; });
  assert.ok(nearest > 0.05 && nearest < 0.06, String(nearest));
  assert.ok(reacted);
  assert.deepEqual(heard, ['hit']);
  assert.ok(!stage.busy);
  assert.ok(a.holder.position.distanceTo(new THREE.Vector3(0, 0, 0.12)) < 0.002);
});

test('a dragon stays on its card and its fire lands later', async () => {
  const { stage, heard, run } = await stageWith([on(1, RACE.DRAGON, 0, 0.12)]);
  run(1);
  stage.attack({ uid: 1, target: null, at: { x: 0, z: -0.3 } });
  let sparks = 0;
  const m = stage.monsters.get(1);
  run(3, () => { sparks = Math.max(sparks, stage.sparks.items.length); assert.ok(Math.abs(m.holder.position.z - 0.12) < 1e-6); });
  assert.deepEqual(heard, ['shot', 'hit']);
  assert.ok(sparks > 10);
  assert.equal(stage.sparks.items.length, 0);
});

test('a monster that lost stays until its fight was shown, then vanishes', async () => {
  const both = [on(1, RACE.WARRIOR, 0, 0.12), on(2, RACE.ZOMBIE, 0, -0.12)];
  const { stage, run } = await stageWith(both);
  run(1);
  stage.attack({ uid: 1, target: 2, at: { x: 0, z: -0.12 } });
  stage.sync([both[0]]);
  run(0.3);
  assert.ok(stage.has(2) && !stage.monsters.get(2).gone);
  assert.deepEqual(stage.targets().map(t => t.userData.uid), [1]); // but it can't be tapped any more
  run(4);
  assert.ok(stage.has(1) && !stage.has(2));
});

test('an attacker that lost its fight still attacks, then vanishes', async () => {
  const both = [on(1, RACE.WARRIOR, 0, 0.12), on(2, RACE.ZOMBIE, 0, -0.12)];
  const { stage, heard, run } = await stageWith(both);
  run(1);
  stage.attack({ uid: 1, target: 2, at: { x: 0, z: -0.12 } });
  stage.sync([both[1]]);
  run(5);
  assert.deepEqual(heard, ['hit']);
  assert.ok(!stage.has(1) && stage.has(2) && !stage.busy);
});

test('attacks wait in line; one by a monster that was never seen is left out', async () => {
  const both = [on(1, RACE.WARRIOR, 0, 0.12), on(2, RACE.ZOMBIE, 0, -0.12)];
  const { stage, heard, run } = await stageWith(both);
  run(1);
  stage.attack({ uid: 1, target: 2, at: { x: 0, z: -0.12 } });
  stage.attack({ uid: 77, target: 2, at: { x: 0, z: -0.12 } });
  stage.attack({ uid: 2, target: null, at: { x: 0, z: 0.3 } });
  stage.sync(both);
  let most = 0;
  run(6, () => { most = Math.max(most, [...stage.monsters.values()].filter(m => m.fighting).length); });
  assert.equal(most, 1);
  assert.deepEqual(heard, ['hit', 'hit']);
  assert.ok(!stage.busy);
});

test('a monster back on the field before it was gone stands up again', async () => {
  const one = [on(1, RACE.WARRIOR, 0, 0.12)];
  const { stage, run } = await stageWith(one);
  run(1);
  stage.sync([]);
  run(0.5);
  stage.sync(one);
  run(3);
  const m = stage.monsters.get(1);
  assert.ok(m && !m.leaving && Math.abs(m.body.scale.x - m.scale) < 1e-9);
  assert.equal(m.body.position.y, 0);
  m.model.traverse(o => { if (o.isMesh) assert.equal(o.material, stage.materials.get('knight')); });
});

test('every monster vanishes the same way: from the feet up, in the same time, with specks of its colour', async () => {
  const every = Object.values(MODELS).map((m, i) => on(i + 1, m.races & -m.races, i * 0.09 - 0.4, 0.12));
  const { stage, run } = await stageWith(every);
  run(1);
  stage.sync([]);
  const seen = new Map();
  let specks = 0, t = 0;
  run(VANISH + 0.1, () => {
    t += 1 / 60;
    specks = Math.max(specks, stage.sparks.items.length);
    const now = [...stage.monsters.values()].map(m => { let g; m.model.traverse(o => { if (o.isMesh) g = o.material.uniforms.uGone.value; }); return g; });
    assert.ok(now.every(g => g === now[0]), 'all alike');
    for (const m of stage.monsters.values()) { assert.equal(m.playing.getClip().name, 'hit'); seen.set(m.uid, t); }
  });
  assert.equal(stage.monsters.size, 0);
  assert.equal(seen.size, Object.keys(MODELS).length);
  assert.ok([...seen.values()].every(x => Math.abs(x - VANISH) < 0.05));
  assert.ok(specks > 40);
  // The materials that stay with the stage are whole, for the next monster of that kind.
  for (const m of stage.materials.values()) assert.equal(m.uniforms.uGone.value, 0);
});

test('vanishing starts whole, ends with nothing and never goes back', () => {
  assert.equal(vanished(0), 0);
  assert.equal(vanished(VANISH), 1);
  for (let t = 0; t < VANISH; t += 0.05) assert.ok(vanished(t + 0.05) > vanished(t));
});

test('the parts of three.js\'s shader that the vanishing hooks into are there', () => {
  const lib = THREE.ShaderLib.standard;
  const shader = { uniforms: {}, vertexShader: lib.vertexShader, fragmentShader: lib.fragmentShader };
  const m = vanishing(new THREE.MeshStandardMaterial(), { gone: 0.5 });
  m.onBeforeCompile(shader);
  assert.equal(shader.uniforms.uGone.value, 0.5);
  assert.match(shader.vertexShader, /vBody = transformed;/);
  for (const part of [/float grain/, /discard;\n}/, /uLight \* 1\.3/]) assert.match(shader.fragmentShader, part);
});

test('defence position takes the defend move, attack position goes back', async () => {
  const { stage, run } = await stageWith([on(1, RACE.WARRIOR, 0, 0.12, { defense: true })]);
  run(1);
  const m = stage.monsters.get(1);
  assert.equal(m.playing.getClip().name, 'defend');
  stage.sync([on(1, RACE.WARRIOR, 0, 0.12)]);
  run(0.5);
  assert.equal(m.playing.getClip().name, 'idle');
});

test('a file that does not load leaves the plain card, and clear() empties the stage', async () => {
  const warned = [];
  const stage = new MonsterStage({ THREE, load: async () => { throw new Error('404'); }, clone: SkeletonUtils.clone, warn: e => warned.push(e.message) });
  stage.sync([on(1, RACE.WARRIOR, 0, 0.12)]);
  stage.attack({ uid: 1, at: { x: 0, z: 0 } });
  await new Promise(r => setTimeout(r));
  for (let i = 0; i < 60; i++) stage.update(1 / 60);
  assert.deepEqual(warned, ['404']);
  assert.ok(!stage.has(1) && !stage.busy);
  const full = await stageWith([on(1, RACE.WARRIOR, 0, 0.12)]);
  full.stage.clear();
  assert.equal(full.stage.monsters.size, 0);
  assert.equal(full.stage.targets().length, 0);
});

// ---------- equipment ----------
test('an equip card\'s name tells what it gives; a power or a bond gives nothing', () => {
  const kinds = {
    'Legendary Sword': 'sword', 'Lightning Blade': 'sword', 'Noble Arms - Caliburn': 'sword', 'Axe of Despair': 'axe', 'Burning Spear': 'spear', 'Dragunity Divine Lance': 'spear', 'Phalanx Pike': 'spear',
    'Reaper Scythe - Dreadscythe': 'scythe', 'Butterfly Dagger - Elma': 'dagger', 'Silver Bow and Arrow': 'bow', 'Hydro Pressure Cannon': 'gun', 'Laser Cannon Armor': 'armour', 'Raregold Armor': 'armour',
    'Metalmorph': 'armour', 'Magnum Shield': 'shield', 'Spikeshield with Chain': 'shield', 'Wonder Wand': 'staff', 'Electro-Whip': 'whip', 'Raptor\'s Ultimate Mace': 'mace', 'Fuhma Shuriken': 'star',
    'Dragon Nails': 'claws', 'Mask of Brutality': 'mask', 'Horn of the Unicorn': 'horn', 'Black Pendant': 'necklace', 'Silver Wing': 'wings', 'Book of Secret Arts': 'book', 'Violet Crystal': 'orb',
    'Megamorph': null, 'United We Stand': null, 'Mage Power': null, 'Premature Burial': null, 'Snatch Steal': null, 'Sword of Dark Rites': null,
  };
  for (const [name, kind] of Object.entries(kinds)) assert.equal(gearForName(name), kind, name);
  assert.equal(gearFor({ code: 7, type: 0x40002, name: 'Legendary Sword' }), 'sword');
  assert.equal(gearFor({ code: 8, type: 0x11, name: 'Sword Hunter' }), null); // a monster is no equipment
  assert.equal(gearFor(undefined), null);
});

test('every model has a place on a bone of its own for every piece, and the file has every piece', () => {
  const { size, j } = openGlb(GEAR_FILE);
  assert.ok(size < 450 * 1024, `${size} bytes`);
  assert.deepEqual(j.nodes.map(n => n.name).sort(), Object.keys(PLACE).sort());
  for (const m of j.meshes) assert.ok(j.accessors[m.primitives[0].indices].count / 3 < 2600, m.name);
  assert.deepEqual(Object.keys(CARRY).sort(), Object.keys(MODELS).sort());
  for (const [key, m] of Object.entries(MODELS)) {
    const bones = new Set(openGlb(m.file).j.nodes.map(n => n.name));
    for (const piece of Object.keys(PLACE)) {
      const places = placesFor(key, piece);
      assert.equal(places.length, piece === 'claws' ? 2 : 1, `${key} ${piece}`);
      for (const p of [...places, ...placesFor(key, piece, 1)]) {
        assert.ok(bones.has(p.bone), `${key} ${piece}: ${p.bone}`);
        assert.ok([...p.at, ...p.up, ...p.front, ...p.size].every(Number.isFinite) && p.size.every(s => s > 0.1 && s < 1.5), `${key} ${piece}`);
      }
    }
  }
  assert.equal(placesFor('knight', 'sword', 1)[0].bone, 'handslot.l'); // a second sword: the other hand
  assert.deepEqual(placesFor('knight', 'sword', 2), []);
  assert.deepEqual(placesFor('beast', 'sword', 1), []); // it holds the first in its mouth
  assert.deepEqual(placesFor('knight', 'armour', 1), []);
});

// A figure with the bones of a KayKit one, and the pieces as plain boxes.
async function armed(gear) {
  const figure = () => {
    const names = ['root', 'chest', 'head', 'hand.r', 'handslot.r', 'hand.l', 'handslot.l'].map(n => n.replace('.', ''));
    const bones = names.map(n => Object.assign(new THREE.Bone(), { name: n }));
    for (const b of bones.slice(1)) bones[0].add(b);
    bones[3].add(bones[4]);
    bones[5].add(bones[6]);
    bones[3].position.set(-0.9, 1, 0);
    bones[5].position.set(0.9, 1, 0);
    const geo = new THREE.BoxGeometry(1, 2, 1).translate(0, 1, 0);
    const n = geo.attributes.position.count;
    geo.setAttribute('skinIndex', new THREE.Uint16BufferAttribute(new Uint16Array(n * 4), 4));
    geo.setAttribute('skinWeight', new THREE.Float32BufferAttribute(Array.from({ length: n * 4 }, (_, i) => (i % 4 ? 0 : 1)), 4));
    const mesh = new THREE.SkinnedMesh(geo, new THREE.MeshStandardMaterial());
    mesh.add(bones[0]);
    mesh.updateMatrixWorld(true);
    mesh.bind(new THREE.Skeleton(bones));
    const scene = new THREE.Group();
    scene.add(mesh);
    return { scene, animations: [...MOVES, 'run'].map(name => new THREE.AnimationClip(name, 1, [new THREE.VectorKeyframeTrack('handslotr.position', [0, 1], [0, 0, 0, 0, 0.1, 0])])) };
  };
  const pieces = new THREE.Group();
  for (const name of Object.keys(PLACE)) pieces.add(Object.assign(new THREE.Mesh(new THREE.BoxGeometry(0.1, 1, 0.1), new THREE.MeshStandardMaterial()), { name }));
  const asked = [];
  const stage = new MonsterStage({ THREE, load: async f => { asked.push(f); return f === GEAR_FILE ? { scene: pieces, animations: [] } : figure(); }, clone: SkeletonUtils.clone });
  const sync = list => stage.sync([on(1, RACE.WARRIOR, 0, 0.12, { gear: list })]);
  sync(gear);
  await new Promise(r => setTimeout(r));
  await new Promise(r => setTimeout(r));
  const m = () => stage.monsters.get(1);
  const seen = () => { const out = []; m().model.traverse(o => { if (o.isMesh && !o.isSkinnedMesh) out.push(o); }); return out; };
  return { stage, asked, sync, m, seen, run: s => { for (let t = 0; t < s; t += 1 / 60) stage.update(1 / 60); } };
}

test('a sword card puts a sword in the hand in place of the figure\'s own weapon; it goes with the card', async () => {
  const { asked, sync, m, seen, run } = await armed([{ uid: 50, piece: 'sword' }, { uid: 51, piece: 'armour' }]);
  run(1);
  assert.deepEqual(asked, ['knight.glb', GEAR_FILE]);
  assert.equal(seen().length, 2);
  const slot = m().model.getObjectByName('handslotr');
  assert.ok(slot.scale.x < 0.01);
  const [sword] = m().gear.get(50).meshes;
  assert.equal(sword.parent.parent.parent, slot.parent);
  assert.ok(sword.parent.parent.position.distanceTo(slot.position) < 1e-9); // it moves as the weapon did
  assert.ok(Math.abs(sword.scale.x - 1) < 1e-9);
  // The place as gear.js has it, in the model's own space.
  m().mixer.stopAllAction();
  m().model.updateMatrixWorld(true);
  const at = m().model.worldToLocal(sword.getWorldPosition(new THREE.Vector3()));
  assert.ok(at.distanceTo(new THREE.Vector3(-0.88, 1.05, 0)) < 0.11, at.toArray().join());
  sync([{ uid: 51, piece: 'armour' }]);
  run(0.3);
  assert.ok(sword.material.uniforms.uGone.value > 0.3);
  run(0.5);
  assert.equal(seen().length, 1);
  assert.equal(slot.scale.x, 1);
  assert.equal(m().grips.size, 0);
});

test('a card that comes back before its piece was gone keeps it; two swords take both hands', async () => {
  const { sync, m, seen, run } = await armed([{ uid: 50, piece: 'sword' }]);
  run(1);
  sync([]);
  run(0.2);
  sync([{ uid: 50, piece: 'sword' }, { uid: 52, piece: 'axe' }, { uid: 53, piece: 'spear' }]);
  run(1);
  assert.equal(m().gear.get(50).meshes[0].material.uniforms.uGone.value, 0);
  assert.equal(seen().length, 2); // the third weapon has no hand left
  assert.equal(m().grips.size, 2);
});

test('a monster vanishes with all it carries', async () => {
  const { stage, seen, run } = await armed([{ uid: 50, piece: 'sword' }, { uid: 51, piece: 'claws' }]);
  run(1);
  const parts = seen();
  assert.equal(parts.length, 3);
  stage.sync([]);
  run(VANISH / 2);
  assert.ok(parts.every(o => o.material.uniforms.uGone.value > 0.2));
  run(VANISH);
  assert.equal(stage.monsters.size, 0);
});
