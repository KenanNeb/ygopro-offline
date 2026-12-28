// The 3D monsters that stand on face-up monster cards in VR and AR. A card's type picks the model
// (a dragon card gets our dragon, a warrior card the knight ...); every type has one. They are our own or open (CC0) models for a type, not copies of the
// monsters on the cards; public/monsters/README.md says where each one is from.
//
// The duel moves faster than the monsters: the computer's whole turn reaches the table at once.
// So the stage keeps the attacks in a queue and plays them one by one, and a monster that is
// already in the Graveyard stays until the fight it lost has been shown.
//
// Every monster leaves the field the same way, so no model needs a move for it: it dissolves into
// light from its feet up (vanishing() below).
//
// A monster also carries what its equip cards give it (gear.js): a sword in its hand, armour on its
// chest. It appears with the card and dissolves when the card leaves the field.
//
//   stage.attack({ uid, target, at })   from the duel's events, before the table is drawn
//   stage.sync(list)                    what stands on the field now; starts the queue
//   stage.update(dt, camera)            every frame; the camera turns the glows to the viewer

import { placesFor, PLACE } from './gear.js';

// The player's choice, made in the menu or during a duel and kept: our 3D monsters come out of the
// cards, or the cards lie there alone. Until one is picked the monsters come.
export const KEY_MONSTERS = 'ygo-monsters';
export const MONSTER_CHOICES = ['3d', 'cards'];
export const monsterPreview = choice => `monsters/choice-${choice}.jpg`;
export const readMonsters = storage => (storage.getItem(KEY_MONSTERS) === 'cards' ? 'cards' : '3d');

export const RACE = {
  WARRIOR: 0x1, SPELLCASTER: 0x2, FAIRY: 0x4, FIEND: 0x8, ZOMBIE: 0x10, MACHINE: 0x20, AQUA: 0x40, PYRO: 0x80,
  ROCK: 0x100, WINGED_BEAST: 0x200, PLANT: 0x400, INSECT: 0x800, THUNDER: 0x1000, DRAGON: 0x2000, BEAST: 0x4000,
  BEAST_WARRIOR: 0x8000, DINOSAUR: 0x10000, FISH: 0x20000, SEA_SERPENT: 0x40000, REPTILE: 0x80000, PSYCHIC: 0x100000,
  DIVINE: 0x200000, CREATOR: 0x400000, WYRM: 0x800000, CYBERSE: 0x1000000, ILLUSION: 0x2000000,
};

// Every model file has the moves idle, attack, hit and defend; those that fight hand to hand also
// run. (The first eight files hold a death move too, which is not used.)
// height: in metres, for a level 4 monster. fight: 'melee' runs to the target,
// 'breath' and 'bolt' shoot from where they stand (from the bone `mouth`). strike: the share of the
// attack move when the blow lands or the shot leaves.
export const MODELS = {
  knight: { file: 'knight.glb', races: RACE.WARRIOR, height: 0.095, fight: 'melee', strike: 0.42 },
  barbarian: { file: 'barbarian.glb', races: RACE.BEAST_WARRIOR, height: 0.1, fight: 'melee', strike: 0.45 },
  mage: { file: 'mage.glb', races: RACE.SPELLCASTER, height: 0.105, fight: 'bolt', strike: 0.45, mouth: 'handslot.r' },
  skeleton: { file: 'skeleton.glb', races: RACE.ZOMBIE, height: 0.095, fight: 'melee', strike: 0.55 },
  robot: { file: 'robot.glb', races: RACE.MACHINE, height: 0.1, fight: 'bolt', strike: 0.45, mouth: 'muzzle', palette: 'robot' },
  fiend: { file: 'fiend.glb', races: RACE.FIEND, height: 0.095, fight: 'melee', strike: 0.42, palette: 'fiend' },
  fairy: { file: 'fairy.glb', races: RACE.FAIRY, height: 0.108, fight: 'bolt', strike: 0.44, mouth: 'star', palette: 'fairy' },
  dragon: { file: 'dragon.glb', races: RACE.DRAGON | RACE.WYRM, height: 0.105, fight: 'breath', strike: 0.46, mouth: 'jaw', palette: 'dragon' },
  beast: { file: 'beast.glb', races: RACE.BEAST, height: 0.093, fight: 'melee', strike: 0.46, palette: 'beast' },
  bird: { file: 'bird.glb', races: RACE.WINGED_BEAST, height: 0.106, fight: 'melee', strike: 0.44, palette: 'bird' },
  cyber: { file: 'cyber.glb', races: RACE.CYBERSE, height: 0.108, fight: 'bolt', strike: 0.44, mouth: 'palm', palette: 'cyber' },
  toad: { file: 'toad.glb', races: RACE.AQUA, height: 0.088, fight: 'bolt', strike: 0.46, mouth: 'jaw', palette: 'toad' },
  beetle: { file: 'beetle.glb', races: RACE.INSECT, height: 0.098, fight: 'melee', strike: 0.44, palette: 'beetle' },
  golem: { file: 'golem.glb', races: RACE.ROCK, height: 0.108, fight: 'melee', strike: 0.47, palette: 'golem' },
  plant: { file: 'plant.glb', races: RACE.PLANT, height: 0.095, fight: 'bolt', strike: 0.45, mouth: 'jaw', palette: 'plant' },
  lizard: { file: 'lizard.glb', races: RACE.REPTILE, height: 0.1, fight: 'melee', strike: 0.44, palette: 'lizard' },
  psychic: { file: 'psychic.glb', races: RACE.PSYCHIC, height: 0.106, fight: 'bolt', strike: 0.46, mouth: 'brain', palette: 'psychic' },
  flame: { file: 'flame.glb', races: RACE.PYRO, height: 0.105, fight: 'breath', strike: 0.47, mouth: 'jaw', palette: 'flame' },
  dino: { file: 'dino.glb', races: RACE.DINOSAUR, height: 0.104, fight: 'melee', strike: 0.45, palette: 'dino' },
  fish: { file: 'fish.glb', races: RACE.FISH, height: 0.095, fight: 'melee', strike: 0.46, palette: 'fish' },
  thunder: { file: 'thunder.glb', races: RACE.THUNDER, height: 0.102, fight: 'bolt', strike: 0.46, mouth: 'spark', palette: 'thunder' },
  serpent: { file: 'serpent.glb', races: RACE.SEA_SERPENT, height: 0.115, fight: 'breath', strike: 0.47, mouth: 'jaw', palette: 'serpent' },
  phantom: { file: 'phantom.glb', races: RACE.ILLUSION, height: 0.112, fight: 'bolt', strike: 0.45, mouth: 'finger', palette: 'phantom' },
  titan: { file: 'titan.glb', races: RACE.DIVINE | RACE.CREATOR, height: 0.13, fight: 'bolt', strike: 0.48, mouth: 'palm', palette: 'titan' },
};
export const MOVES = ['idle', 'attack', 'hit', 'defend'];
export const VANISH = 1.1; // seconds
export const GEAR_FILE = 'gear.glb';
const GEAR_OUT = 0.6; // seconds a piece of equipment takes to dissolve

// Attribute bits as on the cards; the colour of the ring under the monster and of its shots.
export const ATTRIBUTE_COLOUR = { 0x01: 0xc08a4a, 0x02: 0x3f9bff, 0x04: 0xff5a2a, 0x08: 0x4fd77a, 0x10: 0xffe27a, 0x20: 0xa45cff, 0x40: 0xffc23d };

// Our own models take their colours from a small picture of stripes, one for each part, dark at
// the bottom and light at the top. These replace the ones in the file, which are `base`. For the
// other attributes a palette either lists its colours, or it names the slots that take the
// attribute's common colours below (tint and accent), except for the attributes in `own`, which
// keep the file's.
const TINTS = {
  0x01: { tint: ['#4a3018', '#bd8a4c'], accent: ['#5a4a16', '#d8b44a'] },
  0x02: { tint: ['#123a66', '#4a9ae0'], accent: ['#146a78', '#7af0ec'] },
  0x04: { tint: ['#6a1612', '#e2502e'], accent: ['#8a4a0e', '#ffb638'] },
  0x08: { tint: ['#1c4e2a', '#66bc58'], accent: ['#5a7a1a', '#d4f07a'] },
  0x10: { tint: ['#8a8070', '#fbf2de'], accent: ['#8a6418', '#ffe184'] },
  0x20: { tint: ['#241a3e', '#7460a8'], accent: ['#6a1a5a', '#e070c0'] },
  0x40: { tint: ['#8a5610', '#ffc648'], accent: ['#7a1c1c', '#ff7a4a'] },
};
export const PALETTES = {
  dragon: {
    slots: ['skin', 'belly', 'wing', 'horn', 'eye', 'dark', 'mouth', 'white'],
    base: {
      skin: ['#6e1420', '#e2543b'], belly: ['#a8622c', '#ffd98a'], wing: ['#7a2416', '#f7a14a'], horn: ['#7d6a55', '#fff3d6'],
      eye: ['#f2b200', '#fff27a'], dark: ['#17090c', '#3a1a1f'], mouth: ['#5c0f1d', '#c4384a'], white: ['#cfc8bd', '#ffffff'],
    },
    0x01: { skin: ['#3d2a1a', '#b0804a'], belly: ['#8a7350', '#f0dfb4'], wing: ['#4a3a1c', '#c9a54a'] },
    0x02: { skin: ['#12305e', '#3f8fe0'], belly: ['#6f9fb5', '#e3fbff'], wing: ['#135a72', '#5fe0e6'] },
    0x08: { skin: ['#154a2c', '#4cbf62'], belly: ['#8c9a3e', '#f3f7b0'], wing: ['#1f5f3a', '#b5e86a'] },
    0x10: { skin: ['#9a6a1a', '#ffd45e'], belly: ['#b9a98c', '#fffaf0'], wing: ['#a8782a', '#fff0b0'], eye: ['#2f7fd0', '#9fe0ff'] },
    0x20: { skin: ['#1c1230', '#5f438f'], belly: ['#4d4460', '#b9a9d0'], wing: ['#4a1048', '#c24ab0'], eye: ['#d02030', '#ff8a7a'] },
    0x40: { skin: ['#8a4a10', '#ffb52e'], belly: ['#b98a4a', '#fff0c4'], wing: ['#8a1c1c', '#ff6a3a'] },
  },
  robot: {
    slots: ['paint', 'metal', 'dark', 'glow', 'trim'],
    base: { paint: ['#7a3a12', '#f0913a'], metal: ['#4a5058', '#d5dbe2'], dark: ['#14171c', '#3b424c'], glow: ['#1fb5d8', '#c9fbff'], trim: ['#6b5a2a', '#ffe08a'] },
    0x01: { paint: ['#46371c', '#b0904e'], glow: ['#e08a1a', '#ffe9a8'] },
    0x02: { paint: ['#123a6a', '#4a97e0'] },
    0x04: { paint: ['#6e1a14', '#e0523a'], glow: ['#ffa21f', '#fff0b0'] },
    0x08: { paint: ['#1c5a34', '#5fc27a'], glow: ['#8ae03a', '#f0ffc8'] },
    0x10: { paint: ['#958a74', '#fff6e2'], glow: ['#2f9fe8', '#d0f4ff'] },
    0x20: { paint: ['#2a2140', '#6f5b9e'], glow: ['#e0306a', '#ffb4d0'] },
    0x40: { paint: ['#8a5a10', '#ffcb4e'], trim: ['#7a1c1c', '#ff7a5a'] },
  },
  fiend: {
    slots: ['skin', 'belly', 'wing', 'horn', 'eye', 'dark', 'mouth', 'white', 'gold'],
    base: {
      skin: ['#3a1450', '#a04fc8'], belly: ['#5a3466', '#e0a8dc'], wing: ['#2a0f3a', '#6e3a94'], horn: ['#5a4636', '#f0dcb8'], eye: ['#ff9a1a', '#fff08a'],
      dark: ['#120714', '#33203c'], mouth: ['#4a0a1c', '#a82440'], white: ['#cfc8bd', '#ffffff'], gold: ['#7a5216', '#ffd566'],
    },
    0x01: { skin: ['#3e2814', '#a8743e'], belly: ['#7a5a36', '#ecd0a0'], wing: ['#2c1c0e', '#7a5228'] },
    0x02: { skin: ['#103a52', '#3fa3bd'], belly: ['#4a7c80', '#c8f2ea'], wing: ['#0c2a40', '#2f7396'] },
    0x04: { skin: ['#5c1212', '#d8452e'], belly: ['#8a4a26', '#ffc486'], wing: ['#3e0c10', '#96282c'] },
    0x08: { skin: ['#1c4a24', '#66b04a'], belly: ['#6a7a34', '#e2eea0'], wing: ['#12341c', '#3f7a3a'] },
    0x10: { skin: ['#7a7468', '#efe6d2'], belly: ['#9a8a6a', '#fff8e4'], wing: ['#8a7a52', '#e8d6a0'], eye: ['#2f7fd0', '#a8e6ff'] },
    0x40: { skin: ['#7a4a10', '#f2b23a'], belly: ['#a8763a', '#ffeab8'], wing: ['#6a1a1a', '#d84a34'] },
  },
  fairy: {
    slots: ['robe', 'trim', 'wing', 'tip', 'skin', 'hair', 'dark', 'glow'],
    base: {
      robe: ['#8a8fb8', '#ffffff'], trim: ['#8a5f16', '#ffdb70'], wing: ['#a9b8dc', '#ffffff'], tip: ['#3f7fd0', '#a8e4ff'], skin: ['#c98f78', '#ffe3cf'],
      hair: ['#a86a2a', '#ffd48a'], dark: ['#2a2340', '#54487a'], glow: ['#ffd23f', '#fffbe0'],
    },
    0x01: { tip: ['#7a4c22', '#e2b070'], hair: ['#4a2c18', '#a8703e'] },
    0x02: { tip: ['#1a55a8', '#6cc4ff'], hair: ['#2a5a8a', '#8fd4f0'] },
    0x04: { tip: ['#b8341a', '#ffa262'], hair: ['#8a2a14', '#f07a3c'] },
    0x08: { tip: ['#2a8a4a', '#a4eca0'], hair: ['#3f7a3a', '#bce48c'] },
    0x20: { robe: ['#352a56', '#8f80bc'], wing: ['#2f2648', '#7d6cac'], tip: ['#7a1f5a', '#e06ab0'], hair: ['#5a5472', '#d6d0ec'] },
    0x40: { robe: ['#a8863a', '#fff3c8'], tip: ['#a02a1c', '#ff8a5a'] },
  },
  beast: {
    slots: ['fur', 'belly', 'mane', 'horn', 'eye', 'dark', 'mouth', 'white'],
    base: {
      fur: ['#6a3d18', '#e2a04c'], belly: ['#a8814e', '#fff0cc'], mane: ['#3c1712', '#b04a26'], horn: ['#6b5b48', '#f6ead0'],
      eye: ['#2f9a4a', '#c8ff8a'], dark: ['#140c0a', '#3a2620'], mouth: ['#5c0f1d', '#c4485a'], white: ['#cfc8bd', '#ffffff'],
    },
    own: 0x01, tint: ['fur'], accent: ['mane'],
  },
  bird: {
    slots: ['body', 'belly', 'wing', 'tip', 'beak', 'horn', 'eye', 'dark', 'mouth', 'white'],
    base: {
      body: ['#2c4a6e', '#7fb4e0'], belly: ['#a8a08c', '#fffaf0'], wing: ['#1d3454', '#5a92c8'], tip: ['#8a5a14', '#ffd05e'],
      beak: ['#a8641a', '#ffc24a'], horn: ['#3a332c', '#a89a86'], eye: ['#e0641a', '#ffe07a'], dark: ['#10141c', '#333c4c'],
      mouth: ['#5c0f1d', '#c4485a'], white: ['#cfc8bd', '#ffffff'],
    },
    own: 0x08, tint: ['wing', 'body'], accent: ['tip'],
  },
  cyber: {
    slots: ['armour', 'white', 'dark', 'glow', 'line'],
    base: {
      armour: ['#2b3a6e', '#8fa8f0'], white: ['#8f98b4', '#ffffff'], dark: ['#0c1020', '#2e3854'], glow: ['#12c8b8', '#b8fff2'],
      line: ['#d02a9a', '#ffa8e6'],
    },
    own: 0x20, tint: ['armour'], accent: ['glow'],
  },
  toad: {
    slots: ['skin', 'belly', 'spot', 'coral', 'water', 'eye', 'dark', 'mouth', 'white'],
    base: {
      skin: ['#145a72', '#4cc4cc'], belly: ['#8aa06a', '#f6f8c8'], spot: ['#0f3a5a', '#2f8ab8'], coral: ['#b8402e', '#ff9a7a'],
      water: ['#3fa0e8', '#e0faff'], eye: ['#e8a21a', '#fff08a'], dark: ['#0e1418', '#2c3c44'], mouth: ['#6a1a3a', '#e0708a'],
      white: ['#cfc8bd', '#ffffff'],
    },
    own: 0x02, tint: ['skin', 'spot'], accent: ['coral'],
  },
  beetle: {
    slots: ['shell', 'body', 'belly', 'horn', 'blade', 'wing', 'eye', 'dark', 'white'],
    base: {
      shell: ['#164a2a', '#58c46a'], body: ['#1c2430', '#59687e'], belly: ['#6e6a34', '#e6dfa0'], horn: ['#5a3a14', '#f0b84a'],
      blade: ['#7a8a94', '#f2fbff'], wing: ['#5fa8b8', '#d8fbff'], eye: ['#b81f2e', '#ff8a6a'], dark: ['#120c10', '#33262e'],
      white: ['#cfc8bd', '#ffffff'],
    },
    own: 0x01 | 0x08, tint: ['shell'], accent: ['horn'],
  },
  golem: {
    slots: ['stone', 'pale', 'moss', 'crystal', 'glow', 'dark'],
    base: {
      stone: ['#3f3c3a', '#a8a29a'], pale: ['#5e564c', '#d2c6b2'], moss: ['#2c4a1c', '#8fbf4a'], crystal: ['#1f7fb0', '#a8f2ff'],
      glow: ['#ff8a1a', '#ffe98a'], dark: ['#14110f', '#38302a'],
    },
    own: 0x01, tint: ['pale'], accent: ['crystal'],
  },
  plant: {
    slots: ['stem', 'leaf', 'petal', 'heart', 'root', 'mouth', 'eye', 'dark', 'white'],
    base: {
      stem: ['#255a22', '#7ecb4a'], leaf: ['#1a4a28', '#58b04c'], petal: ['#a81f5a', '#ff8ac0'], heart: ['#b8781a', '#ffe27a'],
      root: ['#4a3018', '#b0834a'], mouth: ['#4a0a24', '#b83058'], eye: ['#ffb02a', '#fff6a8'], dark: ['#1a0c12', '#40252e'],
      white: ['#cfc8bd', '#ffffff'],
    },
    own: 0x01 | 0x08, tint: ['petal'], accent: ['heart'],
  },
  lizard: {
    slots: ['skin', 'belly', 'hood', 'gold', 'spot', 'horn', 'eye', 'dark', 'mouth', 'white'],
    base: {
      skin: ['#2c5a1e', '#8cc84a'], belly: ['#a08a3a', '#fbeea0'], hood: ['#6a1f1a', '#e0683a'], gold: ['#7a4a16', '#f2b85a'],
      spot: ['#1a3a16', '#4a8a34'], horn: ['#5a4a38', '#f0e0c0'], eye: ['#e8c01a', '#fff6a0'], dark: ['#120c08', '#362a20'],
      mouth: ['#5c0f1d', '#d0506a'], white: ['#cfc8bd', '#ffffff'],
    },
    own: 0x01 | 0x08, tint: ['skin', 'spot'], accent: ['hood'],
  },
  psychic: {
    slots: ['skin', 'suit', 'trim', 'brain', 'glass', 'gold', 'crystal', 'eye', 'dark', 'white'],
    base: {
      skin: ['#4a5a8a', '#b8c8f0'], suit: ['#2a1a4a', '#7a5ac0'], trim: ['#8a2a7a', '#ff8ae0'], brain: ['#c83a8a', '#ffb0dc'],
      glass: ['#5aa8c8', '#d8fbff'], gold: ['#7a5216', '#ffd566'], crystal: ['#1fa8a0', '#b0fff0'], eye: ['#3ae0c8', '#e0fff8'],
      dark: ['#100a1c', '#332a4a'], white: ['#cfc8bd', '#ffffff'],
    },
    own: 0x01 | 0x20, tint: ['suit'], accent: ['crystal', 'eye'],
  },
  flame: {
    slots: ['fire', 'core', 'tip', 'coal', 'glow', 'iron', 'gold', 'eye', 'dark'],
    base: {
      fire: ['#d8341a', '#ffb02e'], core: ['#ff9a1a', '#fff6a8'], tip: ['#a81a1a', '#ff6a2a'], coal: ['#1c1614', '#5c4c46'],
      glow: ['#ff7a1a', '#ffe07a'], iron: ['#33302e', '#8a827c'], gold: ['#7a5216', '#ffd566'], eye: ['#fff0a0', '#ffffff'],
      dark: ['#140c0a', '#3a2620'],
    },
    own: 0x04, tint: ['coal'], accent: ['fire', 'tip'],
  },
  dino: {
    slots: ['skin', 'belly', 'stripe', 'plate', 'horn', 'eye', 'dark', 'mouth', 'white'],
    base: {
      skin: ['#4a4a1c', '#a8b04e'], belly: ['#8a7a4a', '#f2e6b4'], stripe: ['#2e3414', '#6a7a34'], plate: ['#8a3a1a', '#f0884a'],
      horn: ['#5a4a38', '#f0e0c0'], eye: ['#e8641a', '#ffe06a'], dark: ['#14100a', '#3c3222'], mouth: ['#5c0f1d', '#c4485a'],
      white: ['#cfc8bd', '#ffffff'],
    },
    own: 0x01, tint: ['skin', 'stripe'], accent: ['plate'],
  },
  fish: {
    slots: ['skin', 'belly', 'fin', 'stripe', 'glow', 'eye', 'dark', 'mouth', 'white'],
    base: {
      skin: ['#1a3a6a', '#4f94d8'], belly: ['#7a94a0', '#eef8f4'], fin: ['#a83a1a', '#ff9a4a'], stripe: ['#0f2448', '#2f5ea0'],
      glow: ['#f0d23a', '#fffde0'], eye: ['#d8c81a', '#fffbb0'], dark: ['#0a1018', '#283444'], mouth: ['#4a0f24', '#b83a5a'],
      white: ['#cfc8bd', '#ffffff'],
    },
    own: 0x02, tint: ['skin', 'stripe'], accent: ['fin'],
  },
  thunder: {
    slots: ['cloud', 'pale', 'skin', 'bolt', 'gold', 'drum', 'eye', 'dark', 'white'],
    base: {
      cloud: ['#3a4064', '#b8c2e4'], pale: ['#6a7296', '#f2f5ff'], skin: ['#2a4a8a', '#6fa8f0'], bolt: ['#e8a81a', '#fffbc0'],
      gold: ['#7a5216', '#ffd566'], drum: ['#7a1f1f', '#e06a4a'], eye: ['#fff0a0', '#ffffff'], dark: ['#0e1020', '#2c3250'],
      white: ['#cfc8bd', '#ffffff'],
    },
    own: 0x10, tint: ['skin'], accent: ['drum'],
  },
  serpent: {
    slots: ['skin', 'belly', 'fin', 'horn', 'spot', 'eye', 'dark', 'mouth', 'white'],
    base: {
      skin: ['#0f4a5a', '#3fb8b0'], belly: ['#8a9a6a', '#f4f6c8'], fin: ['#2a3a9a', '#8aa8ff'], horn: ['#6a6250', '#f6efd8'],
      spot: ['#0a3040', '#1f7a88'], eye: ['#e8b01a', '#fff6a0'], dark: ['#08121a', '#24363e'], mouth: ['#5a1030', '#d0587a'],
      white: ['#cfc8bd', '#ffffff'],
    },
    own: 0x02, tint: ['skin', 'spot'], accent: ['fin'],
  },
  phantom: {
    slots: ['cloak', 'lining', 'mask', 'gold', 'dark', 'glow', 'glove', 'red', 'blue'],
    base: {
      cloak: ['#1c1236', '#6a4aa8'], lining: ['#7a1440', '#f0507a'], mask: ['#a89e98', '#ffffff'], gold: ['#7a5216', '#ffd566'],
      dark: ['#08050e', '#241c38'], glow: ['#a83af0', '#f4c8ff'], glove: ['#a8a4b8', '#ffffff'], red: ['#8a1424', '#ff5a5a'],
      blue: ['#1a4a9a', '#7ac0ff'],
    },
    own: 0x20, tint: ['cloak'], accent: ['lining'],
  },
  titan: {
    slots: ['stone', 'gold', 'light', 'blue', 'dark', 'ray'],
    base: {
      stone: ['#7a7468', '#fbf4e4'], gold: ['#8a5a12', '#ffdc6a'], light: ['#ffc23a', '#fffce0'], blue: ['#1a3a8a', '#6aa8ff'],
      dark: ['#2a2018', '#6a5640'], ray: ['#f0a01a', '#fff3b0'],
    },
    own: 0x40 | 0x10, tint: ['blue'], accent: ['gold'],
  },
};

const TYPE_MONSTER = 0x1;

// The model for a card, or null when its type has none.
export function modelFor(card) {
  if (!card || !(card.type & TYPE_MONSTER)) return null;
  for (const [key, m] of Object.entries(MODELS)) if (m.races & card.race) return key;
  return null;
}

// How tall the card's monster stands: a level 1 a little smaller, a level 12 a good deal bigger.
// Link monsters have a rating of 1 to 6 there, which counts double.
export function heightFor(card, model) {
  const TYPE_LINK = 0x4000000;
  const stars = (card.level & 0xff) * (card.type & TYPE_LINK ? 2 : 1);
  return model.height * (0.88 + 0.03 * Math.min(12, Math.max(1, stars)));
}

// The stripes of a palette for an attribute: [{ dark: [r, g, b], light: [r, g, b] }].
export function paletteStripes(name, attribute) {
  const p = PALETTES[name];
  const own = { ...p[attribute] };
  if (p.tint && TINTS[attribute] && !(p.own & attribute)) for (const kind of ['tint', 'accent']) for (const slot of p[kind]) own[slot] = TINTS[attribute][kind];
  const rgb = c => [1, 3, 5].map(i => parseInt(c.slice(i, i + 2), 16));
  return p.slots.map(s => { const [dark, light] = own[s] ?? p.base[s]; return { dark: rgb(dark), light: rgb(light) }; });
}

// The times (seconds) of one attack: how long the run there, the move, and the way back take.
// More attacks waiting makes it all quicker.
export function attackTimes(fight, distance, clipSeconds, waiting = 0) {
  const hurry = 1 + Math.min(waiting, 4) * 0.25;
  const run = fight === 'melee' ? Math.min(0.55, Math.max(0.2, distance / 0.6)) / hurry : 0.15 / hurry;
  const move = Math.min(clipSeconds, 1.7) / hurry;
  const back = fight === 'melee' ? 0.32 / hurry : 0.12;
  return { run, move, back, speed: clipSeconds / move };
}

const ease = t => t * t * (3 - 2 * t);
const turnTo = (from, to, k) => from + Math.atan2(Math.sin(to - from), Math.cos(to - from)) * k;

// How far the light has eaten up a monster that is on its way out: 0 none, 1 all of it.
export const vanished = t => { const k = Math.min(1, Math.max(0, t / VANISH)); return k * k * (3 - 2 * k) * 0.35 + k * 0.65; };

// ---------- three.js part ----------
// A model's material that can dissolve: gone (0 to 1) eats the monster up from its feet to its head
// in grains, with a glowing edge. All of them are one shader program, compiled with the first
// monster, so nothing stutters when one is beaten.
export function vanishing(source, { gone = 0, colour = null, tall = 2 } = {}) {
  const m = source.clone();
  m.uniforms = { uGone: { value: gone }, uTall: { value: tall }, uLight: { value: colour ?? source.color.clone() } };
  m.onBeforeCompile = shader => {
    Object.assign(shader.uniforms, m.uniforms);
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nvarying vec3 vBody;')
      .replace('#include <skinning_vertex>', '#include <skinning_vertex>\nvBody = transformed;');
    shader.fragmentShader = shader.fragmentShader
      .replace('#include <common>', `#include <common>
varying vec3 vBody;
uniform float uGone, uTall;
uniform vec3 uLight;
float grain(vec3 p) { return fract(sin(dot(floor(p), vec3(12.9898, 78.233, 37.719))) * 43758.5453); }`)
      .replace('#include <clipping_planes_fragment>', `#include <clipping_planes_fragment>
float edge = 1.0;
if (uGone > 0.0) {
  edge = vBody.y / uTall + 0.34 * (0.65 * grain(vBody * 24.0) + 0.35 * grain(vBody * 9.0) - 0.5) - (uGone * 1.4 - 0.2);
  if (edge < 0.0) discard;
}`)
      .replace('#include <tonemapping_fragment>', `gl_FragColor.rgb = mix(gl_FragColor.rgb, uLight * 1.3 + 0.35, (1.0 - smoothstep(0.0, 0.16, edge)) * step(0.0001, uGone));
#include <tonemapping_fragment>`);
  };
  m.customProgramCacheKey = () => 'vanishing';
  return m;
}

export class MonsterStage {
  // load(key) resolves to a model file as GLTFLoader gives it; clone copies a skinned model
  // (SkeletonUtils.clone); onStrike(kind) is told when a blow lands ('hit') or a shot leaves ('shot').
  constructor({ THREE, load, clone, onStrike = () => {}, warn = () => {} }) {
    this.THREE = THREE;
    this.load = load;
    this.clone = clone;
    this.onStrike = onStrike;
    this.warn = warn;
    this.group = new THREE.Group();
    this.monsters = new Map();
    this.files = new Map(); // key -> gltf once loaded, a promise before, null when it failed
    this.materials = new Map();
    this.heights = new Map();
    this.queue = [];
    this.current = null;
    this.list = [];
    this.sparks = new Sparks(THREE, this.group);
    this.shadowMat = new THREE.MeshBasicMaterial({ map: shadowTexture(THREE), transparent: true, depthWrite: false });
    this.shadowGeo = new THREE.PlaneGeometry(1, 1).rotateX(-Math.PI / 2);
    this.ringGeo = new THREE.RingGeometry(0.0275, 0.03, 40).rotateX(-Math.PI / 2);
    this.boxGeo = new THREE.BoxGeometry(1, 1, 1);
  }

  has(uid) { return this.monsters.has(uid); }
  get busy() { return this.current !== null || this.queue.length > 0; }

  // The invisible boxes round the monsters, so a tap on a monster counts as a tap on its card.
  targets() {
    const out = [];
    for (const m of this.monsters.values()) if (!m.leaving) out.push(m.box);
    return out;
  }

  // An attack from the duel: at is where the target is on the table ({ x, z }).
  attack({ uid, target = null, at }) { this.queue.push({ uid, target, at }); }

  // list: [{ uid, card, owner, x, z, rot, defense, gear }] for each face-up monster with a model;
  // gear: [{ uid, piece }], the equip cards on it that give it something.
  sync(list) {
    this.list = list;
    const now = new Set();
    for (const e of list) {
      const key = modelFor(e.card);
      if (!key) continue;
      now.add(e.uid);
      const had = this.monsters.get(e.uid);
      if (had && had.key === key && had.code === e.card.code) {
        this._place(had, e);
        if (had.leaving) this._stay(had);
        continue;
      }
      if (had) this._remove(had);
      const file = this.files.get(key);
      if (file === undefined) this._fetch(key);
      else if (file && !file.then) this._add(e, key, file);
    }
    for (const m of this.monsters.values()) if (!now.has(m.uid) && !m.leaving) m.leaving = true;
    // An attack by a monster that is not on the stage (it came and went at once) can't be shown.
    this.queue = this.queue.filter(a => this.monsters.has(a.uid) || this._coming(a.uid));
  }

  clear() {
    for (const m of [...this.monsters.values()]) this._remove(m);
    this.queue.length = 0;
    this.current = null;
    this.list = [];
    this.sparks.clear();
  }

  _coming(uid) {
    const e = this.list.find(x => x.uid === uid);
    return !!e && !!this.files.get(modelFor(e.card))?.then;
  }

  _fetch(key) {
    const p = this.load(MODELS[key].file).then(gltf => {
      this.files.set(key, gltf);
      for (const e of this.list) if (modelFor(e.card) === key && !this.monsters.has(e.uid)) this._add(e, key, gltf);
    }, err => { this.files.set(key, null); this.warn(err); });
    this.files.set(key, p);
  }

  _material(key, source, attribute) {
    const name = MODELS[key].palette;
    const id = name ? `${key}:${attribute}` : key;
    if (!this.materials.has(id)) {
      const m = vanishing(source);
      if (name) {
        m.map = paletteTexture(this.THREE, paletteStripes(name, attribute));
      }
      this.materials.set(id, m);
    }
    return this.materials.get(id);
  }

  _add(e, key, gltf) {
    const { THREE } = this;
    const spec = MODELS[key];
    const model = this.clone(gltf.scene);
    const colour = new THREE.Color(ATTRIBUTE_COLOUR[e.card.attribute] ?? 0xffffff);
    // The file's height without its pose: the points as they are stored.
    if (!this.heights.has(key)) {
      const box = new THREE.Box3();
      gltf.scene.traverse(o => { if (o.isMesh) { o.geometry.computeBoundingBox(); box.union(o.geometry.boundingBox); } });
      this.heights.set(key, Math.max(box.max.y, 1e-3));
    }
    const height = heightFor(e.card, spec);
    const holder = new THREE.Group(); // stands on the card, turns and runs
    const body = new THREE.Group();   // grows when summoned
    body.scale.setScalar(height / this.heights.get(key));
    body.add(model);
    model.traverse(o => {
      if (!o.isMesh) return;
      o.frustumCulled = false; // the bones move it out of its own box
      o.material = this._material(key, o.material, e.card.attribute);
      o.raycast = () => {};    // the box below is what taps meet
    });
    const shadow = new THREE.Mesh(this.shadowGeo, this.shadowMat);
    shadow.scale.setScalar(height * 0.95);
    shadow.position.y = 0.0016;
    const ring = new THREE.Mesh(this.ringGeo, new THREE.MeshBasicMaterial({ color: colour, transparent: true, opacity: 0.8, depthWrite: false }));
    ring.position.y = 0.0014;
    const box = new THREE.Mesh(this.boxGeo, this.shadowMat);
    box.scale.set(height * 0.55, height * 0.85, height * 0.55);
    box.position.y = height * 0.46;
    box.visible = false;
    box.userData.uid = e.uid;
    holder.add(body, shadow, ring, box);
    this.group.add(holder);

    const mixer = new THREE.AnimationMixer(model);
    const actions = {};
    for (const clip of gltf.animations) {
      const a = actions[clip.name] = mixer.clipAction(clip);
      if (!['idle', 'defend', 'run'].includes(clip.name)) { a.setLoop(THREE.LoopOnce, 1); a.clampWhenFinished = true; }
    }
    const mouth = spec.mouth ? model.getObjectByName(THREE.PropertyBinding.sanitizeNodeName(spec.mouth)) : null;
    const m = {
      uid: e.uid, key, code: e.card.code, spec, colour, height, holder, body, model, shadow, ring, box, mixer, actions, mouth,
      scale: body.scale.x, age: 0, home: { x: e.x, z: e.z }, yaw: 0, playing: null, leaving: false, gone: 0, fumes: 0, defense: false, fighting: false, react: 0,
      gear: new Map(), grips: new Map(), // equip card -> its pieces; own weapon's bone -> what takes its place
    };
    this.monsters.set(e.uid, m);
    this._place(m, e);
    holder.position.set(e.x, 0, e.z);
    holder.rotation.y = m.yaw;
    body.scale.setScalar(m.scale * 0.01);
    this._rest(m, 0);
    // Not all in step: each starts its idle at another point.
    if (m.playing) m.playing.time = ((e.uid * 0.37) % 1) * m.playing.getClip().duration;
  }

  _place(m, e) {
    m.home.x = e.x;
    m.home.z = e.z;
    m.yaw = e.rot + Math.PI; // the models face +z, a player's cards point away from them
    if (e.gear?.length || m.gear.size) this._equip(m, e.gear ?? []);
    const changed = m.defense !== !!e.defense;
    m.defense = !!e.defense;
    if (changed && !m.fighting && !m.react) this._rest(m, 0.2);
  }

  // ---------- equipment ----------
  _equip(m, list) {
    if (m.leaving) return; // it goes with all it carries
    const worn = new Set(list.map(g => g.uid));
    for (const [uid, g] of m.gear) if (!worn.has(uid)) g.out = Math.max(g.out, 1e-6);
    if (!list.length) return;
    const file = this.files.get(GEAR_FILE);
    if (file === undefined) {
      this.files.set(GEAR_FILE, this.load(GEAR_FILE).then(gltf => {
        this.files.set(GEAR_FILE, gltf);
        for (const e of this.list) if (e.gear?.length && this.monsters.has(e.uid)) this._equip(this.monsters.get(e.uid), e.gear);
      }, err => { this.files.set(GEAR_FILE, null); this.warn(err); }));
      return;
    }
    if (!file || file.then) return;
    const taken = {};
    for (const { uid, piece } of list) {
      const place = PLACE[piece], nth = taken[place] = (taken[place] ?? -1) + 1;
      const had = m.gear.get(uid);
      if (had?.piece === piece && had.nth === nth) { if (had.out) { had.out = 0; for (const o of had.meshes) o.material.uniforms.uGone.value = 0; } continue; }
      if (had) this._drop(m, uid);
      this._give(m, uid, piece, nth, file);
    }
  }

  _give(m, uid, piece, nth, file) {
    const { THREE } = this;
    const source = file.scene.getObjectByName(piece);
    let skeleton = null;
    m.model.traverse(o => { if (o.isSkinnedMesh) skeleton ??= o.skeleton; });
    const g = { piece, nth, age: 0, out: 0, meshes: [], holders: [], bones: [] };
    m.gear.set(uid, g);
    if (!source || !skeleton) return;
    const X = new THREE.Vector3(), Y = new THREE.Vector3(), Z = new THREE.Vector3();
    for (const p of placesFor(m.key, piece, nth)) {
      const name = THREE.PropertyBinding.sanitizeNodeName(p.bone);
      const i = skeleton.bones.findIndex(b => b.name === name);
      if (i < 0) continue;
      Y.fromArray(p.up).normalize();
      Z.fromArray(p.front);
      Z.addScaledVector(Y, -Z.dot(Y)).normalize();
      X.crossVectors(Y, Z);
      const holder = new THREE.Group(); // where the piece is on the bone, as the model stands in its file
      new THREE.Matrix4().makeBasis(X, Y, Z).setPosition(...p.at).premultiply(skeleton.boneInverses[i]).decompose(holder.position, holder.quaternion, holder.scale);
      holder.scale.multiply(X.fromArray(p.size));
      const mesh = new THREE.Mesh(source.geometry, vanishing(source.material, { colour: m.colour, tall: 1.4 }));
      mesh.raycast = () => {};
      mesh.scale.setScalar(0.01);
      holder.add(mesh);
      this._grip(m, skeleton.bones[i]).add(holder);
      g.meshes.push(mesh);
      g.holders.push(holder);
      g.bones.push(skeleton.bones[i]);
    }
  }

  // What a piece hangs on: the bone itself, or, for a figure that has its own weapon there (its file
  // has it on the bone handslot), a stand-in that moves like the bone, while the weapon is put away.
  _grip(m, bone) {
    if (!bone.name.startsWith('handslot')) return bone;
    let grip = m.grips.get(bone);
    if (!grip) {
      grip = new this.THREE.Group();
      grip.position.copy(bone.position);
      grip.quaternion.copy(bone.quaternion);
      bone.parent.add(grip);
      m.grips.set(bone, grip);
      bone.scale.setScalar(1e-3);
    }
    return grip;
  }

  _drop(m, uid) {
    const g = m.gear.get(uid);
    m.gear.delete(uid);
    for (const o of g.meshes) { o.material.dispose(); o.userData.whole?.dispose(); }
    for (const h of g.holders) h.removeFromParent();
    for (const bone of g.bones) {
      const grip = m.grips.get(bone);
      if (grip && !grip.children.length) { grip.removeFromParent(); m.grips.delete(bone); bone.scale.setScalar(1); }
    }
  }

  _stepGear(m, dt) {
    for (const [bone, grip] of m.grips) { grip.position.copy(bone.position); grip.quaternion.copy(bone.quaternion); }
    if (m.gone) return; // the monster dissolves, and what it carries with it
    for (const [uid, g] of m.gear) {
      g.age += dt;
      const t = Math.min(1, g.age / 0.35);
      for (const o of g.meshes) o.scale.setScalar(t >= 1 ? 1 : Math.max(0.01, 1 + 2.2 * (t - 1) ** 3 + 1.2 * (t - 1) ** 2));
      if (!g.out) continue;
      g.out += dt;
      if (g.out >= GEAR_OUT) { this._drop(m, uid); continue; }
      for (const o of g.meshes) o.material.uniforms.uGone.value = g.out / GEAR_OUT;
    }
  }

  // It starts to vanish: a last flinch, and its own materials, which dissolve.
  _vanish(m) {
    m.gone = 1e-6;
    this._play(m, 'hit', 0.05);
    m.model.traverse(o => {
      if (!o.isMesh) return;
      o.userData.whole = o.material;
      o.material = vanishing(o.material, { colour: m.colour, tall: m.height / m.scale });
    });
  }

  // Back on the field before it was gone: whole again.
  _stay(m) {
    m.leaving = false;
    if (m.gone) this._mend(m);
    m.gone = 0;
    m.body.position.y = 0;
    m.ring.scale.setScalar(1);
    this._rest(m, 0);
  }

  _mend(m) {
    m.model.traverse(o => {
      if (!o.userData.whole) return;
      o.material.dispose();
      o.material = o.userData.whole;
      delete o.userData.whole;
    });
  }

  _remove(m) {
    if (m.gone) this._mend(m);
    for (const uid of [...m.gear.keys()]) this._drop(m, uid);
    m.mixer.stopAllAction();
    m.mixer.uncacheRoot(m.model);
    m.ring.material.dispose();
    m.model.traverse(o => { if (o.isSkinnedMesh) o.skeleton.dispose(); });
    this.group.remove(m.holder);
    this.monsters.delete(m.uid);
  }

  _play(m, name, fade = 0.12, speed = 1) {
    const a = m.actions[name];
    if (!a) return 0;
    if (m.playing !== a || a.loop === this.THREE.LoopOnce) {
      a.reset().setEffectiveWeight(1).play();
      if (m.playing && m.playing !== a) { if (fade) { a.fadeIn(fade); m.playing.fadeOut(fade); } else m.playing.stop(); }
      m.playing = a;
    }
    a.timeScale = speed;
    return a.getClip().duration / speed;
  }

  _rest(m, fade = 0.2) { this._play(m, m.defense && m.actions.defend ? 'defend' : 'idle', fade); }

  update(dt, camera = null) {
    if (!this.current && this.queue.length) this._startAttack();
    if (this.current) this._stepAttack(dt);
    const waited = uid => this.current?.m.uid === uid || this.current?.target?.uid === uid || this.queue.some(a => a.uid === uid || a.target === uid);
    for (const m of [...this.monsters.values()]) {
      m.age += dt;
      m.mixer.update(dt);
      if (m.gear.size) this._stepGear(m, dt);
      if (m.react > 0) { m.react -= dt; if (m.react <= 0) { m.react = 0; if (!m.fighting && !m.leaving) this._rest(m); } }
      if (!m.fighting && !m.leaving) { // one that lost its fight goes where it stands
        const k = 1 - Math.exp(-dt * 12);
        m.holder.position.x += (m.home.x - m.holder.position.x) * k;
        m.holder.position.z += (m.home.z - m.holder.position.z) * k;
        m.holder.position.y += (0 - m.holder.position.y) * k;
        m.holder.rotation.y = turnTo(m.holder.rotation.y, m.yaw, k);
      }
      // Grows out of the card, a little past its size and back.
      const t = Math.min(1, m.age / 0.45);
      const grow = t >= 1 ? 1 : Math.max(0.01, 1 + 2.2 * (t - 1) ** 3 + 1.2 * (t - 1) ** 2);
      m.body.scale.setScalar(m.scale * grow);
      if (m.leaving && !waited(m.uid)) {
        if (!m.gone) this._vanish(m);
        m.gone += dt;
        if (m.gone >= VANISH) { this._remove(m); continue; }
        const k = vanished(m.gone);
        m.model.traverse(o => { if (o.isMesh) o.material.uniforms.uGone.value = k; });
        m.body.position.y = m.height * 0.12 * k * k;
        m.shadow.scale.setScalar(m.height * 0.95 * Math.max(1 - k, 0.01));
        m.ring.scale.setScalar(1 + 0.5 * k);
        m.ring.material.opacity = 0.8 * (1 - k);
        // Specks of light come off where the light eats.
        for (m.fumes += dt * 90; m.fumes >= 1; m.fumes--) this.sparks.fume(m.holder.position, m.body.position.y + m.height * Math.min(1, k * 1.1), m.height, m.colour);
      } else {
        m.shadow.scale.setScalar(m.height * 0.95 * grow);
        m.ring.visible = true;
        m.ring.material.opacity = 0.55 + 0.25 * Math.sin(m.age * 3);
      }
    }
    this.sparks.update(dt, camera);
  }

  // ---------- one attack ----------
  _startAttack() {
    const next = this.queue[0];
    const m = this.monsters.get(next.uid);
    if (!m) {
      if (this._coming(next.uid)) return; // its file is still on the way
      this.queue.shift();
      return;
    }
    if (m.age < 0.45) return; // let it finish growing out of its card
    this.queue.shift();
    const target = next.target !== null ? this.monsters.get(next.target) ?? null : null;
    const to = target ? { x: target.holder.position.x, z: target.holder.position.z } : next.at ?? { x: m.home.x, z: 0 };
    const from = { x: m.holder.position.x, z: m.holder.position.z };
    const dx = to.x - from.x, dz = to.z - from.z, d = Math.hypot(dx, dz) || 1e-6;
    const { spec } = m;
    const reach = spec.fight === 'melee' ? Math.max(0, d - (target ? 0.055 : 0.03)) : 0;
    const clip = m.actions.attack?.getClip().duration ?? 0.8;
    m.fighting = true;
    m.react = 0;
    this.current = {
      m, target, t: 0, from, to, yaw: Math.atan2(dx, dz), startYaw: m.holder.rotation.y,
      stop: { x: from.x + dx / d * reach, z: from.z + dz / d * reach },
      times: attackTimes(spec.fight, reach, clip, this.queue.length), phase: 'run', struck: false, shot: 0,
    };
    if (spec.fight === 'melee' && m.actions.run) this._play(m, 'run', 0.08, 1.4);
  }

  _stepAttack(dt) {
    const a = this.current, { m, times } = a, p = m.holder.position;
    if (!this.monsters.has(m.uid)) { this.current = null; return; }
    a.t += dt;
    if (a.phase === 'run') {
      const k = Math.min(1, a.t / times.run);
      p.x = a.from.x + (a.stop.x - a.from.x) * ease(k);
      p.z = a.from.z + (a.stop.z - a.from.z) * ease(k);
      m.holder.rotation.y = turnTo(a.startYaw, a.yaw, Math.min(1, k * 2));
      if (k >= 1) { a.phase = 'move'; a.t = 0; this._play(m, 'attack', 0.08, times.speed); }
    } else if (a.phase === 'move') {
      const share = a.t / times.move;
      if (!a.struck && share >= m.spec.strike) this._strike(a);
      if (m.spec.fight === 'breath' && a.struck && share < m.spec.strike + 0.32) this._breathe(a, dt);
      if (share >= 1 && !a.flying) {
        a.phase = 'back';
        a.t = 0;
        a.stop = { x: p.x, z: p.z };
        if (!m.leaving) this._rest(m, 0.15);
      }
    } else {
      const k = m.leaving ? 1 : Math.min(1, a.t / times.back); // a monster that lost falls where it is
      if (!m.leaving) {
        p.x = a.stop.x + (m.home.x - a.stop.x) * ease(k);
        p.z = a.stop.z + (m.home.z - a.stop.z) * ease(k);
        if (m.spec.fight === 'melee') p.y = Math.sin(Math.PI * k) * 0.02;
        m.holder.rotation.y = turnTo(a.yaw, m.yaw, ease(k));
      }
      if (k >= 1) { m.fighting = false; this.current = null; }
    }
  }

  // Where the shots of a monster leave from, on the table.
  _mouth(m, out) {
    this.group.updateWorldMatrix(true, false);
    if (m.mouth) {
      m.mouth.updateWorldMatrix(true, false);
      this.group.worldToLocal(m.mouth.getWorldPosition(out));
      const ahead = m.spec.fight === 'breath' ? m.height * 0.17 : 0;
      out.x += Math.sin(m.holder.rotation.y) * ahead;
      out.z += Math.cos(m.holder.rotation.y) * ahead;
    } else out.set(m.holder.position.x, m.height * 0.6, m.holder.position.z);
    return out;
  }

  _aim(a, out) { return out.set(a.to.x, a.target ? a.target.height * 0.45 : 0.03, a.to.z); }

  _strike(a) {
    a.struck = true;
    const { m } = a, V = this.THREE.Vector3;
    if (m.spec.fight === 'melee') { this._land(a, 14); return; }
    this.onStrike('shot');
    a.flying = true;
    const from = this._mouth(m, new V()), to = this._aim(a, new V());
    const time = Math.max(0.12, from.distanceTo(to) / 1.1);
    const land = () => { a.flying = false; this._land(a, m.spec.fight === 'breath' ? 10 : 22); };
    if (m.spec.fight === 'bolt') this.sparks.bolt(from, to, m.colour, time, land);
    else this.sparks.later(time, land);
  }

  // A stream of small flames from the mouth to the target.
  _breathe(a, dt) {
    const V = this.THREE.Vector3;
    a.shot += dt * 150;
    const from = this._mouth(a.m, new V()), to = this._aim(a, new V());
    const time = Math.max(0.12, from.distanceTo(to) / 1.1);
    for (; a.shot >= 1; a.shot--) this.sparks.flame(from, to, a.m.colour, time);
  }

  _land(a, count) {
    const at = this._aim(a, new this.THREE.Vector3());
    this.onStrike('hit');
    this.sparks.burst(at, a.m.colour, count);
    const t = a.target;
    if (!t || !this.monsters.has(t.uid) || t.leaving) return; // one that lost falls when its fights are over
    t.react = this._play(t, 'hit', 0.05, 1.2);
  }
}

// Soft glows for blows, bolts and flames, turned to the viewer: one instanced mesh, so one draw
// call for all.
class Sparks {
  constructor(THREE, group, count = 260) {
    this.THREE = THREE;
    this.count = count;
    const mat = new THREE.MeshBasicMaterial({ map: glowTexture(THREE), transparent: true, blending: THREE.AdditiveBlending, depthWrite: false });
    this.mesh = new THREE.InstancedMesh(new THREE.PlaneGeometry(2, 2), mat, count);
    this.mesh.frustumCulled = false;
    this.mesh.raycast = () => {};
    this.mesh.count = 0;
    this.mesh.setColorAt(0, new THREE.Color(1, 1, 1)); // makes room for the colours
    this.items = [];
    this.timers = [];
    this.dummy = new THREE.Object3D();
    this.turn = new THREE.Quaternion();
    this.white = new THREE.Color(1, 1, 1);
    this.tint = new THREE.Color();
    this.group = group;
    group.add(this.mesh);
  }

  clear() { this.items.length = 0; this.timers.length = 0; this.mesh.count = 0; }

  _put(item) { if (this.items.length < this.count) this.items.push({ t: 0, fall: 0, ...item }); }

  later(time, run) { this.timers.push({ time, run }); }

  burst(at, colour, n) {
    const { THREE } = this;
    for (let i = 0; i < n; i++) {
      const v = new THREE.Vector3(Math.random() - 0.5, Math.random() * 0.8, Math.random() - 0.5).normalize().multiplyScalar(0.08 + Math.random() * 0.14);
      this._put({ pos: at.clone(), vel: v, life: 0.25 + Math.random() * 0.3, size: 0.005 + Math.random() * 0.005, colour, fall: 0.35, hot: 0.5 });
    }
    this._put({ pos: at.clone(), vel: new THREE.Vector3(), life: 0.18, size: 0.06, colour, hot: 0.4 });
  }

  // A speck that rises from a vanishing monster of this height, at the given height of it.
  fume(at, y, height, colour) {
    const { THREE } = this;
    const a = Math.random() * Math.PI * 2, r = Math.sqrt(Math.random()) * height * 0.32;
    const pos = new THREE.Vector3(at.x + Math.cos(a) * r, at.y + Math.max(0.004, y + (Math.random() - 0.6) * height * 0.2), at.z + Math.sin(a) * r);
    const vel = new THREE.Vector3(Math.cos(a) * 0.015, 0.05 + Math.random() * 0.09, Math.sin(a) * 0.015);
    this._put({ pos, vel, life: 0.45 + Math.random() * 0.45, size: 0.0022 + Math.random() * 0.0045, colour, hot: 0.6 });
  }

  flame(from, to, colour, time) {
    const { THREE } = this;
    const spread = 0.028;
    const vel = to.clone().add(new THREE.Vector3((Math.random() - 0.5) * spread, (Math.random() - 0.5) * spread, (Math.random() - 0.5) * spread)).sub(from).divideScalar(time);
    this._put({ pos: from.clone(), vel, life: time * (0.9 + Math.random() * 0.25), size: 0.011 + Math.random() * 0.012, grow: 1.9, colour, hot: 0.3, glow: 0.6 });
  }

  bolt(from, to, colour, time, land) {
    const vel = to.clone().sub(from).divideScalar(time);
    this._put({ pos: from.clone(), vel, life: time, size: 0.026, colour, trail: 0, steady: true, hot: 0.35 });
    this.later(time, land);
  }

  update(dt, camera) {
    for (let i = this.timers.length - 1; i >= 0; i--) {
      const x = this.timers[i];
      x.time -= dt;
      if (x.time <= 0) { this.timers.splice(i, 1); x.run(); }
    }
    for (let i = this.items.length - 1; i >= 0; i--) {
      const s = this.items[i];
      s.t += dt;
      if (s.t >= s.life) { this.items.splice(i, 1); continue; }
      s.vel.y -= s.fall * dt;
      s.pos.addScaledVector(s.vel, dt);
      if (s.trail !== undefined) {
        for (s.trail += dt * 90; s.trail >= 1; s.trail--) this._put({ pos: s.pos.clone(), vel: s.vel.clone().multiplyScalar(0.1), life: 0.22, size: 0.014, colour: s.colour });
      }
    }
    const n = this.mesh.count = this.items.length;
    if (!n) return;
    if (camera) {
      this.group.getWorldQuaternion(this.turn).invert();
      this.dummy.quaternion.copy(this.turn).multiply(camera.getWorldQuaternion(this.turn.clone()));
    }
    this.items.forEach((s, i) => {
      const k = s.t / s.life;
      this.dummy.position.copy(s.pos);
      this.dummy.scale.setScalar(Math.max(1e-4, s.size * (s.steady ? 1 : s.grow ? (0.5 + s.grow * k) * (1 - k * k) : 1 - k)));
      this.dummy.updateMatrix();
      this.mesh.setMatrixAt(i, this.dummy.matrix);
      // White-hot when it starts, then the monster's own colour, dark at the end.
      this.tint.copy(s.colour).lerp(this.white, (s.hot ?? 0) * Math.max(0, 1 - k * 2.5)).multiplyScalar((s.glow ?? 1) * (s.steady ? 1 : 1 - k * k));
      this.mesh.setColorAt(i, this.tint);
    });
    this.mesh.instanceMatrix.needsUpdate = true;
    this.mesh.instanceColor.needsUpdate = true;
  }
}

function glowTexture(THREE, size = 32) {
  const data = new Uint8Array(size * size * 4);
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    const v = Math.round(255 * Math.max(0, 1 - Math.hypot(x - size / 2 + 0.5, y - size / 2 + 0.5) / (size / 2)) ** 1.6);
    data.fill(v, (y * size + x) * 4, (y * size + x) * 4 + 3);
    data[(y * size + x) * 4 + 3] = 255;
  }
  const t = new THREE.DataTexture(data, size, size);
  t.magFilter = t.minFilter = THREE.LinearFilter;
  t.needsUpdate = true;
  return t;
}

function shadowTexture(THREE, size = 32) {
  const data = new Uint8Array(size * size * 4);
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    const r = Math.hypot(x - size / 2 + 0.5, y - size / 2 + 0.5) / (size / 2);
    data[(y * size + x) * 4 + 3] = Math.round(150 * Math.max(0, 1 - r) ** 1.4);
  }
  const t = new THREE.DataTexture(data, size, size);
  t.magFilter = t.minFilter = THREE.LinearFilter;
  t.needsUpdate = true;
  return t;
}

// The palette picture (see PALETTES), as the model files have it: row 0 is the light end.
export function paletteTexture(THREE, stripes, rows = 32, wide = 4) {
  const width = stripes.length * wide;
  const data = new Uint8Array(width * rows * 4);
  for (let y = 0; y < rows; y++) for (let x = 0; x < width; x++) {
    const { dark, light } = stripes[Math.floor(x / wide)], k = y / (rows - 1), at = (y * width + x) * 4;
    for (let c = 0; c < 3; c++) data[at + c] = Math.round(light[c] + (dark[c] - light[c]) * k);
    data[at + 3] = 255;
  }
  const t = new THREE.DataTexture(data, width, rows);
  t.colorSpace = THREE.SRGBColorSpace;
  t.magFilter = t.minFilter = THREE.LinearFilter;
  t.flipY = false;
  t.needsUpdate = true;
  return t;
}
