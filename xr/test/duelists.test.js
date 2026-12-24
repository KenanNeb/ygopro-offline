import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as THREE from 'three';
import { movesFor, parseManifest, pickAnimation, keepTrack, moveSpeed, arenaBackdrop } from '../src/duelists.js';

test('a draw plays the draw move, a summon, set or activation the place move', () => {
  assert.deepEqual(movesFor([{ kind: 'draw', uid: 1, player: 0 }]), [{ player: 0, clip: 'draw' }]);
  for (const kind of ['summon', 'spsummon', 'set', 'activate']) {
    assert.deepEqual(movesFor([{ kind, uid: 2, player: 1 }]), [{ player: 1, clip: 'place' }]);
  }
});

test('one move per player per batch, placing wins over drawing', () => {
  const cues = [
    { kind: 'draw', uid: 1, player: 0 }, { kind: 'summon', uid: 2, player: 0 }, { kind: 'draw', uid: 3, player: 0 },
    { kind: 'draw', uid: 4, player: 1 }, { kind: 'damage', player: 1, amount: 100 }, { kind: 'turn' },
  ];
  assert.deepEqual(movesFor(cues), [{ player: 0, clip: 'place' }, { player: 1, clip: 'draw' }]);
  assert.deepEqual(movesFor([{ kind: 'destroy', uid: 1, player: 0 }, { kind: 'phase' }]), []);
});

test('the manifest needs two characters and keeps only known moves and plain file names', () => {
  assert.equal(parseManifest(null), null);
  assert.equal(parseManifest({ characters: ['a.glb'] }), null);
  assert.equal(parseManifest({ characters: ['a.glb', '../b.glb'] }), null);
  const m = parseManifest({
    characters: ['duelist-a.glb', 'duelist-b.glb'],
    clips: [{ name: 'draw', file: 'duelist-a.glb', match: 'Collect' }, { name: 'dance', file: 'x.glb' }, { name: 'idle', file: 'http://x/y.glb' }],
  });
  assert.deepEqual(m, { characters: ['duelist-a.glb', 'duelist-b.glb'], clips: [{ name: 'draw', file: 'duelist-a.glb', match: 'Collect' }], height: 0.32 });
  assert.equal(parseManifest({ characters: ['a.glb', 'b.glb'], height: 0.5 }).height, 0.5);
});

test('the wanted animation is found by name, otherwise the longest that is not a walk or run', () => {
  const anims = [{ name: 'Armature|Walking', duration: 9 }, { name: 'Armature|Running', duration: 8 }, { name: 'Armature|Collect_Object', duration: 3 }, { name: 'Other', duration: 2 }];
  assert.equal(pickAnimation(anims, 'collect').name, 'Armature|Collect_Object');
  assert.equal(pickAnimation(anims, 'nothing').name, 'Armature|Collect_Object');
  assert.equal(pickAnimation([{ name: 'Walking', duration: 1 }], '').name, 'Walking');
  assert.equal(pickAnimation([], 'x'), null);
});

test('a move from the other character keeps bone turns and the hips movement only', () => {
  const bones = new Set(['Hips', 'Spine', 'LeftArm']);
  assert.equal(keepTrack('Spine.quaternion', bones), true);
  assert.equal(keepTrack('Hips.position', bones), true);
  assert.equal(keepTrack('LeftArm.position', bones), false);
  assert.equal(keepTrack('LeftArm.scale', bones), false);
  assert.equal(keepTrack('Tail.quaternion', bones), false);
  assert.equal(keepTrack('nodot', bones), false);
});

test('a long move is sped up to last at most 2.5 seconds, a short one plays as made', () => {
  assert.equal(moveSpeed(6), 2.4);
  assert.equal(moveSpeed(2.7).toFixed(2), '1.08');
  assert.equal(moveSpeed(1.5), 1);
});

test('the arena picture keeps its shape and has its horizon at eye level', () => {
  for (const [width, height] of [[4096, 1024], [2048, 1024]]) {
    const mesh = arenaBackdrop(THREE, new THREE.Texture({ width, height }), { horizon: 0.4, eyeLevel: 1.5 });
    const wall = mesh.geometry.parameters;
    assert.ok(Math.abs(2 * Math.PI * wall.radiusTop / wall.height - width / height) < 1e-9);
    assert.ok(Math.abs(mesh.position.y - wall.height / 2 + 0.4 * wall.height - 1.5) < 1e-9);
  }
});
