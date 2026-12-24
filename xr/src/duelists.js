// The two 3D duelists who stand beside the mat in VR (made with Higgsfield: models by Tripo,
// skeletons and moves by Meshy). Whoever plays a card acts it out: drawing a card plays the
// "draw" move, summoning, setting or activating plays the "place" move, and between moves they
// stand in the "idle" move. The player whose turn it is has a glowing ring under their feet.
//
// public/duelists/duelists.json says which files hold the two characters and the moves:
//   { "height": 0.32,
//     "characters": ["duelist-a.glb", "duelist-b.glb"],
//     "clips": [{ "name": "draw", "file": "duelist-a.glb", "match": "Collect" }, ...] }
// Both characters have the same skeleton (same bone names), so a move made on one plays on the
// other. The parts without three.js (which move a cue starts, which tracks of a move carry over)
// are kept apart so they can be tested in node.

export const CLIP_NAMES = ['idle', 'draw', 'place'];

// Cue kinds (fx.js) and the move they start. Placing wins over drawing when both happen at once.
const CUE_CLIP = { draw: 'draw', summon: 'place', spsummon: 'place', set: 'place', activate: 'place' };
const PRIORITY = { place: 2, draw: 1 };

// The moves to play for one batch of cues: at most one per player.
export function movesFor(cues) {
  const best = new Map();
  for (const c of cues) {
    const clip = CUE_CLIP[c.kind];
    if (!clip || (c.player !== 0 && c.player !== 1)) continue;
    const had = best.get(c.player);
    if (!had || PRIORITY[clip] > PRIORITY[had]) best.set(c.player, clip);
  }
  return [...best].sort((a, b) => a[0] - b[0]).map(([player, clip]) => ({ player, clip }));
}

// Checks duelists.json and returns it with defaults, or null when it is unusable.
export function parseManifest(json) {
  if (!json || !Array.isArray(json.characters) || json.characters.length !== 2) return null;
  if (!json.characters.every(f => typeof f === 'string' && /^[\w.-]+\.glb$/.test(f))) return null;
  const clips = (Array.isArray(json.clips) ? json.clips : [])
    .filter(c => c && CLIP_NAMES.includes(c.name) && typeof c.file === 'string' && /^[\w.-]+\.glb$/.test(c.file))
    .map(c => ({ name: c.name, file: c.file, match: typeof c.match === 'string' ? c.match : '' }));
  const height = Number(json.height);
  return { characters: json.characters, clips, height: height > 0.05 && height < 3 ? height : 0.32 };
}

// Which of a file's animations is the wanted move: the one whose name holds `match`, otherwise
// the longest one that is not a walk or run (Meshy adds those to every rig).
export function pickAnimation(animations, match) {
  if (!animations?.length) return null;
  if (match) {
    const m = animations.find(a => a.name?.toLowerCase().includes(match.toLowerCase()));
    if (m) return m;
  }
  const rest = animations.filter(a => !/walk|run/i.test(a.name ?? ''));
  const pool = rest.length ? rest : animations;
  return pool.reduce((a, b) => ((b.duration ?? 0) > (a.duration ?? 0) ? b : a));
}

// A track name is "node.property" (three.js names, e.g. "Hips.quaternion"). A move made on the
// other character keeps only the turns of bones this character has, and the hips' movement:
// moving other bones would stretch a body of other proportions.
export function keepTrack(trackName, boneNames) {
  const dot = trackName.lastIndexOf('.');
  if (dot < 0) return false;
  const node = trackName.slice(0, dot), prop = trackName.slice(dot + 1);
  if (!boneNames.has(node)) return false;
  if (prop === 'quaternion') return true;
  if (prop === 'position') return /hips/i.test(node);
  return false;
}

// How fast to play a move so it lasts at most `most` seconds (never slower than as made).
export function moveSpeed(duration, most = 2.5) {
  return duration > most ? duration / most : 1;
}

// ---------- three.js part ----------
// Loads the duelists and returns { group, play(player, clip), setTurn(player), update(dt) },
// or null when the files are missing (then the flat figures stay).
export async function loadDuelists({ THREE, GLTFLoader, SkeletonUtils, base = 'duelists/', fetchImpl = fetch }) {
  let manifest;
  try {
    const r = await fetchImpl(`${base}duelists.json`);
    if (!r.ok) return null;
    manifest = parseManifest(await r.json());
  } catch { return null; }
  if (!manifest) return null;

  const loader = new GLTFLoader();
  const files = new Map();
  const load = f => {
    if (!files.has(f)) files.set(f, loader.loadAsync(`${base}${f}`));
    return files.get(f);
  };
  let chars;
  try { chars = await Promise.all(manifest.characters.map(load)); } catch { return null; }
  const sources = new Map();
  for (const c of manifest.clips) {
    try {
      const g = await load(c.file);
      const a = pickAnimation(g.animations, c.match);
      if (a) sources.set(c.name, a);
    } catch { /* a missing move only leaves that move out */ }
  }

  const group = new THREE.Group();
  const people = chars.map((gltf, p) => {
    const model = SkeletonUtils.clone(gltf.scene);
    // Stand on the table and be `height` tall, whatever size the file has.
    const box = new THREE.Box3().setFromObject(model);
    const size = box.getSize(new THREE.Vector3());
    const s = size.y > 0 ? manifest.height / size.y : 1;
    model.scale.setScalar(s);
    model.position.y = -box.min.y * s;
    model.traverse(o => { if (o.isMesh) { o.frustumCulled = false; } });
    const holder = new THREE.Group();
    holder.add(model);
    const ring = new THREE.Mesh(
      new THREE.RingGeometry(0.045, 0.06, 40).rotateX(-Math.PI / 2),
      new THREE.MeshBasicMaterial({ color: p === 0 ? 0x4da3ff : 0xff6a4d, transparent: true, opacity: 0.85, side: THREE.DoubleSide, depthWrite: false }),
    );
    ring.position.y = 0.002;
    ring.visible = false;
    holder.add(ring);
    group.add(holder);

    const bones = new Set();
    model.traverse(o => { if (o.isBone || o.type === 'Bone') bones.add(o.name); });
    const mixer = new THREE.AnimationMixer(model);
    const actions = {};
    for (const [name, clip] of sources) {
      const own = gltf.animations.includes(clip);
      const c = own ? clip : new THREE.AnimationClip(name, clip.duration, clip.tracks.filter(t => keepTrack(t.name, bones)));
      if (!c.tracks.length) continue;
      const action = mixer.clipAction(c);
      if (name !== 'idle') {
        action.setLoop(THREE.LoopOnce, 1);
        action.clampWhenFinished = true;
        action.timeScale = moveSpeed(c.duration); // a long move is sped up to keep the duel moving
      }
      actions[name] = action;
    }
    actions.idle?.play();
    let current = actions.idle ?? null;
    mixer.addEventListener('finished', e => {
      if (e.action !== current || !actions.idle) return;
      actions.idle.reset().fadeIn(0.3).play();
      current.fadeOut(0.3);
      current = actions.idle;
    });
    return { holder, ring, mixer, actions, get current() { return current; }, set current(a) { current = a; } };
  });

  let turnT = 0;
  return {
    group,
    people: people.map(p => p.holder),
    clips: [...sources.keys()],
    play(player, name) {
      const who = people[player];
      const action = who?.actions[name];
      if (!action) return false;
      action.reset().setEffectiveWeight(1).fadeIn(0.15).play();
      if (who.current && who.current !== action) who.current.fadeOut(0.15);
      who.current = action;
      return true;
    },
    setTurn(player) { people.forEach((p, i) => { p.ring.visible = i === player; }); },
    update(dt) {
      turnT += dt;
      for (const p of people) {
        p.mixer.update(dt);
        if (p.ring.visible) p.ring.material.opacity = 0.55 + 0.3 * Math.sin(turnT * 4);
      }
    },
  };
}

// The arena picture (a 4:1 strip that wraps all the way round) on the inside of a cylinder
// around the room, with the sky colour above and the floor below. The wall is as high as the
// picture's own shape asks for, so nothing is stretched, and the picture's horizon (its share of
// the height, from the bottom) sits at eye level.
export function arenaBackdrop(THREE, texture, { radius = 6, horizon = 0.42, eyeLevel = 1.3 } = {}) {
  texture.colorSpace = THREE.SRGBColorSpace;
  const { width, height: pixels } = texture.image;
  const height = 2 * Math.PI * radius * pixels / width;
  const geo = new THREE.CylinderGeometry(radius, radius, height, 64, 1, true);
  const mesh = new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ map: texture, side: THREE.BackSide, depthWrite: false, fog: false }));
  mesh.position.y = eyeLevel + height * (0.5 - horizon);
  mesh.renderOrder = -1;
  return mesh;
}
