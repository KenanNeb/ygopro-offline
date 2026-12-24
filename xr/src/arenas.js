// The arenas a duel can take place in: a picture all the way round the room (arenaBackdrop in
// duelists.js) and, for the ones built in Blender (tools/arenas), a picture of the floor under
// the table that goes on where the wall's picture ends. `sky` is the wall picture's colour at its
// top edge, for everything above it; build.py prints it.
//
// The player picks an arena in the menu, or "random": then every duel is in another one. Only
// the arena in use is kept in memory: these are large pictures for a phone.
import { arenaBackdrop } from './duelists.js';

export const ARENAS = [
  { id: 'colosseum', wall: 'duelists/arena.jpg' },
  { id: 'volcano', wall: 'arenas/volcano.jpg', floor: 'arenas/volcano-floor.jpg', sky: 0x2d0d18 },
  { id: 'ice', wall: 'arenas/ice.jpg', floor: 'arenas/ice-floor.jpg', sky: 0x001331 },
  { id: 'islands', wall: 'arenas/islands.jpg', floor: 'arenas/islands-floor.jpg', sky: 0x4392d7 },
  { id: 'neon', wall: 'arenas/neon.jpg', floor: 'arenas/neon-floor.jpg', sky: 0x050829 },
];
export const RANDOM_ARENA = 'random';
export const KEY_ARENA = 'ygo-arena';

export const arenaPreview = id => `arenas/${id}-small.jpg`;
export const arenaById = id => ARENAS.find(a => a.id === id) ?? null;

// The player's choice: an arena's id, or "random" (also when nothing usable is saved).
export function readArena(storage) {
  const id = storage.getItem(KEY_ARENA);
  return arenaById(id) ? id : RANDOM_ARENA;
}

// The arena for the next duel: the chosen one, or a random one other than the last.
export function nextArena(choice, last = null, random = Math.random) {
  if (arenaById(choice)) return choice;
  const pool = ARENAS.filter(a => a.id !== last);
  return pool[Math.min(pool.length - 1, Math.floor(random() * pool.length))].id;
}

// Shows arenas in the room: { show(id), setVisible(on), current }. `floor` is the room's plain floor, used when an
// arena has no floor picture; `background` is the scene's background colour. An arena replaces the
// one before it once its pictures are loaded, and stays when the next one can't be loaded. Hidden
// (outside VR), the room is the plain one.
export function createArenaRoom({ THREE, room, floor, background, load = url => new THREE.TextureLoader().loadAsync(url), anisotropy = 4 }) {
  const plain = background.getHex();
  let shown = null;
  let wanted = null;
  let ticket = 0;
  let visible = true;

  const drop = parts => {
    for (const mesh of parts) {
      room.remove(mesh);
      mesh.geometry.dispose();
      mesh.material.map?.dispose();
      mesh.material.dispose();
    }
  };

  function dress() {
    const on = visible && !!shown;
    for (const mesh of shown?.parts ?? []) mesh.visible = on;
    floor.visible = !(on && shown.parts.length > 1);
    background.setHex(on ? arenaById(shown.id).sky ?? plain : plain);
  }

  async function show(id) {
    const arena = arenaById(id);
    if (!arena || id === wanted) return;
    wanted = id;
    const mine = ++ticket;
    const files = [arena.wall, arena.floor].filter(Boolean);
    const loaded = await Promise.allSettled(files.map(f => load(f)));
    const [wall, ground] = loaded.map(r => (r.status === 'fulfilled' ? r.value : null));
    if (mine !== ticket || !wall) {
      wall?.dispose();
      ground?.dispose();
      if (mine === ticket) wanted = shown?.id ?? null;
      return;
    }
    // Seen from inside, the cylinder would show the picture mirrored; turned over, its left is
    // the player's left and it meets the floor's picture.
    wall.wrapS = THREE.RepeatWrapping;
    wall.repeat.x = -1;
    wall.anisotropy = anisotropy;
    const parts = [arenaBackdrop(THREE, wall)];
    if (ground) {
      ground.colorSpace = THREE.SRGBColorSpace;
      ground.anisotropy = anisotropy;
      const disc = new THREE.Mesh(new THREE.CircleGeometry(4, 64), new THREE.MeshBasicMaterial({ map: ground, fog: false }));
      disc.rotation.x = -Math.PI / 2; // the top of the picture is the front
      parts.push(disc);
    }
    if (shown) drop(shown.parts);
    room.add(...parts);
    shown = { id, parts };
    dress();
  }

  const setVisible = on => { visible = on; dress(); };

  return { show, setVisible, get current() { return shown?.id ?? null; } };
}
