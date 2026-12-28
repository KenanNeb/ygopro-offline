// What an equip card gives a 3D monster in VR and AR: a card with a sword puts a sword in the
// monster's hand, one with armour puts armour on it, and so on. The pieces are shared, one for
// each kind (public/monsters/gear.glb, made by tools/monsters/gear.py), not copies of the cards'
// pictures. A card that is no thing to hold or wear (a spirit, a bond, a power) gives none.
//
//   gearFor(card)      the piece's name for a spell or trap card, or null
//   placesFor(key, piece)   where the model `key` carries that piece

const TYPE_SPELL = 0x2, TYPE_TRAP = 0x4;

// By the card's English name; the first line that fits counts.
const KINDS = [
  // no thing to hold or wear, though the name sounds like one
  [null, /instant neo space|at one with the sword|sword of dark rites|strident blaze|feets|glass slippers|follow wind|gusto|gust fan|autonomous action|beacon of|repair unit|ebon steed|black belt|big red|laurel/i],
  ['armour', /cannon armor|armor with/i],
  ['shield', /shield|mirror of yata/i],
  ['claws', /claw|\bfangs?\b|gauntlet|fist|cestus|manica|\bnails\b|(rocket|comic) hand/i],
  ['dagger', /dagger|gladius|kunai|knife|cursed bill|flint/i],
  ['scythe', /scythe/i],
  ['axe', /\baxe|pickaxe|tomahawk|iron digger/i],
  ['spear', /spear|\blance|\bpike\b|triaina|halberd|\btrident|tokkosho|harpoon|thorn of malice/i],
  ['star', /shuriken|boomerang|cyclone blade/i],
  ['whip', /whip|\bchain\b|\bcord\b|shackles/i],
  ['bow', /\bbow\b|crossbow|ballista|equip shot|ritual weapon/i],
  ['gun', /cannon|blaster|laser|buster rancher|big bang shot|panzer|gear tank|barrage|gearblade|mecharmory|cracking storm|pilder/i],
  ['sword', /sword|blade|sabre|saber|noble arms|flamberge|fleuret|katana|reverse breaker|mordschlag|rising sun slash|infernoble/i],
  ['mace', /\bmace\b|hammer|\bclub\b|\bmop\b/i],
  ['staff', /staff|\brod\b|\bwand\b|scepter|sceptre/i],
  ['armour', /armou?r|armory|armaments|\bmail\b|jersey|steel shell|metalmorph|power frame|fully armed|abyss-scale|camouflage/i],
  ['mask', /\bmask\b|goggles|family faces|helmet|\bcrown\b|evil eye/i],
  ['horn', /\bhorn\b/i],
  ['wings', /\bwings?\b|papillon|butterflyoke|dracoback/i],
  ['necklace', /pendant|necklace|amulet|\bring\b|draupnir|jewel|emblem|heirloom|symbols? of|orb of yasaka|ribbon of/i],
  ['book', /\bbook\b|spellbook|scroll|tablet|formula|contract/i],
  ['orb', /\borb\b|crystal|amplifier|\bunit\b|vylon|charging cell|wattcube/i],
];

const cache = new Map();
export function gearFor(card) {
  if (!card || !(card.type & (TYPE_SPELL | TYPE_TRAP))) return null;
  if (!cache.has(card.code)) cache.set(card.code, gearForName(card.name ?? ''));
  return cache.get(card.code);
}
export function gearForName(name) {
  for (const [kind, words] of KINDS) if (words.test(name)) return kind;
  return null;
}

// Which place on a model takes which piece.
export const PLACE = {
  sword: 'hold', dagger: 'hold', axe: 'hold', spear: 'hold', scythe: 'hold', mace: 'hold', staff: 'hold', whip: 'hold', star: 'hold', bow: 'hold', gun: 'hold',
  shield: 'off', claws: 'claws', armour: 'chest', mask: 'face', horn: 'top', necklace: 'neck', wings: 'back', book: 'beside', orb: 'beside',
};

// Where each model carries things, in its file's own space (feet at 0, front to +z, its left hand
// at +x) as it stands there without a move. at: the place. up and front: which way the piece's top and
// front look. size: a number, or half the width, height and depth of the body under it.
const HAND = { up: [-0.12, 0.72, 0.68], front: [0, -0.68, 0.72] };
const OUT = { up: [0, 1, 0], front: [0.55, 0, 0.83] };
const AIM = { up: [0, 1, 0], front: [0, 0.12, 1] };
const MOUTH = { up: [-1, 0.1, 0.12], front: [0, 0.1, 1] };
const FRONT = { up: [0, 1, 0], front: [0, 0, 1] };
const mirror = ([bone, [x, y, z], pose, size]) => [bone.replace(/\.r$/, '.l'), [-x, y, z], { up: [-pose.up[0], pose.up[1], pose.up[2]], front: [-pose.front[0], pose.front[1], pose.front[2]] }, size];
const pair = place => [place, mirror(place)];
// A KayKit figure: its own weapons are in the bones handslot.l and .r, and go away while it holds a card's.
const kaykit = {
  hold: ['handslot.r', [-0.88, 1.05, 0], { up: [0, 0, 1], front: [0, -1, 0] }, 1.05], aim: { up: [1, 0, 0], front: [0, 0, 1] }, off: ['handslot.l', [0.9, 1.12, 0.06], { up: [-1, 0, 0], front: [0, 0.82, 0.57] }, 0.95],
  claws: pair(['hand.r', [-0.9, 1.1, 0], { up: [0, 1, 0], front: [-1, 0, 0] }, 1]),
  chest: ['chest', [0, 0.9, 0], [0.34, 0.32, 0.3]], neck: ['chest', [0, 1.18, 0], [0.24, 0.24, 0.26]], face: ['head', [0, 1.66, 0.3], [0.38, 0.4, 0.4]], top: ['head', [0, 2.2, 0.1], [0.3, 0.3, 0.3]],
  back: ['chest', [0, 0.98, -0.34], [0.5, 0.5, 0.5]], beside: ['root', [0.95, 1.7, 0.1], FRONT, 1.1],
};
const arms = (x, y, z, size = 1, out = 0.13) => ({
  hold: ['hand.r', [-x, y, z], HAND, size], aim: AIM, off: ['hand.l', [x + out, y + 0.12, z], OUT, 0.9 * size], claws: pair(['hand.r', [-x, y, z], { up: [0, 0.8, 0.6], front: [0, -0.6, 0.8] }, 0.95 * size]),
});
export const CARRY = {
  knight: { ...kaykit }, barbarian: { ...kaykit }, mage: { ...kaykit, top: ['head', [0, 2.35, 0.05], [0.3, 0.3, 0.3]] }, skeleton: { ...kaykit },
  robot: { ...arms(0.84, 0.62, 0.06), chest: ['chest', [0, 1.38, 0], [0.5, 0.42, 0.55]], neck: ['chest', [0, 1.72, 0], [0.26, 0.26, 0.3]], face: ['head', [0, 2.05, 0.28], [0.27, 0.27, 0.27]], top: ['head', [0, 2.34, 0.05], [0.24, 0.24, 0.24]], back: ['chest', [0, 1.4, -0.42], [0.5, 0.5, 0.5]], beside: ['root', [1.0, 1.9, 0.1], FRONT, 1.1] },
  fiend: { ...arms(0.68, 0.5, 0.2, 0.95), chest: ['chest', [0, 0.98, 0.03], [0.4, 0.27, 0.36]], neck: ['chest', [0, 1.3, 0.04], [0.26, 0.24, 0.28]], face: ['head', [0, 1.76, 0.44], [0.34, 0.27, 0.3]], top: ['head', [0, 2.06, 0.12], [0.24, 0.24, 0.24]], back: ['chest', [0, 1.1, -0.34], [0.5, 0.5, 0.5]], beside: ['root', [1.0, 1.75, 0.15], FRONT, 1.1] },
  fairy: { ...arms(0.34, 1.02, 0.42, 0.95), chest: ['chest', [0, 1.26, 0], [0.24, 0.24, 0.2]], neck: ['chest', [0, 1.46, 0.02], [0.17, 0.17, 0.18]], face: ['head', [0, 1.76, 0.2], [0.23, 0.24, 0.24]], top: ['head', [0, 2.08, 0.02], [0.2, 0.2, 0.2]], back: ['chest', [0, 1.3, -0.24], [0.5, 0.5, 0.5]], beside: ['root', [0.95, 1.9, 0.15], FRONT, 1] },
  dragon: { ...arms(0.4, 0.95, 0.54, 0.95), chest: ['chest', [0, 1.12, 0.03], [0.38, 0.3, 0.35]], neck: ['neck', [0, 1.5, 0.07], [0.23, 0.23, 0.24]], face: ['head', [0, 2.02, 0.52], [0.33, 0.28, 0.4]], top: ['head', [0, 2.26, 0.24], [0.24, 0.24, 0.24]], back: ['chest', [0, 1.2, -0.32], [0.5, 0.5, 0.5]], beside: ['root', [0.95, 2.1, 0.4], FRONT, 1.1] },
  beast: {
    hold: ['head', [0, 1.385, 1.05], MOUTH, 1], off: ['arm.l', [0.5, 0.88, 0.34], { up: [0, 1, 0], front: [1, 0, 0.15] }, 0.85], claws: pair(['hand.r', [-0.32, 0.12, 0.4], FRONT, 1.05]),
    chest: ['chest', [0, 1.0, 0.16], [0.42, 0.36, 0.46]], neck: ['neck', [0, 1.26, 0.52], [0.34, 0.3, 0.3]], face: ['head', [0, 1.62, 0.86], [0.32, 0.27, 0.36]], top: ['head', [0, 1.84, 0.74], [0.22, 0.22, 0.22]], back: ['chest', [0, 1.36, 0.0], [0.5, 0.5, 0.5]], beside: ['root', [0.95, 1.7, 0.4], FRONT, 1.1],
  },
  bird: {
    hold: ['head', [0, 1.8, 0.64], MOUTH, 1], off: ['chest', [0.0, 1.12, 0.58], FRONT, 0.85], claws: pair(['foot.r', [-0.28, 0.1, 0.1], FRONT, 1.0]),
    chest: ['chest', [0, 1.2, 0.09], [0.4, 0.34, 0.4]], neck: ['neck', [0, 1.52, 0.14], [0.34, 0.34, 0.34]], face: ['head', [0, 1.95, 0.36], [0.28, 0.26, 0.28]], top: ['head', [0, 2.18, 0.24], [0.22, 0.22, 0.22]], back: ['chest', [0, 1.36, -0.28], [0.5, 0.5, 0.5]], beside: ['root', [1.0, 2.1, 0.3], FRONT, 1.1],
  },
  cyber: { ...arms(0.72, 0.74, 0.2, 1), chest: ['chest', [0, 1.36, 0.0], [0.4, 0.26, 0.28]], neck: ['chest', [0, 1.64, 0.02], [0.24, 0.24, 0.26]], face: ['head', [0, 1.92, 0.24], [0.23, 0.22, 0.24]], top: ['head', [0, 2.12, 0.04], [0.22, 0.22, 0.22]], back: ['chest', [0, 1.4, -0.3], [0.5, 0.5, 0.5]], beside: ['root', [1.05, 1.9, 0.2], FRONT, 1.1] },
  toad: {
    hold: ['head', [0, 1.265, 0.62], MOUTH, 1], off: ['arm.l', [0.72, 0.78, 0.26], { up: [0, 1, 0], front: [1, 0, 0.35] }, 0.8], claws: pair(['hand.r', [-0.58, 0.12, 0.44], FRONT, 1]),
    chest: ['chest', [0, 0.9, 0.06], [0.5, 0.34, 0.47]], neck: ['chest', [0, 1.16, 0.14], [0.47, 0.32, 0.42]], face: ['head', [0, 1.52, 0.42], [0.44, 0.3, 0.42]], top: ['head', [0, 1.72, 0.18], [0.24, 0.24, 0.24]], back: ['chest', [0, 1.1, -0.42], [0.5, 0.5, 0.5]], beside: ['root', [0.95, 1.9, 0.3], FRONT, 1.1],
  },
  beetle: {
    hold: ['arm.r', [-0.62, 1.08, 0.46], { up: [-0.45, 0.35, 0.82], front: [0, -0.9, 0.4] }, 1], off: ['arm.l', [0.72, 1.06, 0.4], { up: [0, 1, 0], front: [0.8, 0, 0.6] }, 0.85], claws: pair(['hand.r', [-0.56, 1.5, 0.66], { up: [0, 0.9, -0.4], front: [0, 0.4, 0.9] }, 0.9]),
    chest: ['chest', [0, 1.14, 0.18], [0.33, 0.27, 0.28]], neck: ['chest', [0, 1.36, 0.23], [0.25, 0.25, 0.25]], face: ['head', [0, 1.62, 0.44], [0.28, 0.24, 0.26]], top: ['head', [0, 1.84, 0.26], [0.2, 0.2, 0.2]], back: ['chest', [0, 1.34, -0.1], [0.5, 0.5, 0.5]], beside: ['root', [1.0, 1.95, 0.3], FRONT, 1.1],
  },
  golem: { ...arms(0.82, 0.52, 0.22, 1.2, 0.26), chest: ['chest', [0, 1.3, 0], [0.5, 0.36, 0.38]], neck: ['chest', [0, 1.62, 0.1], [0.32, 0.3, 0.34]], face: ['head', [0, 1.84, 0.34], [0.28, 0.26, 0.26]], top: ['head', [0, 2.08, 0.16], [0.24, 0.24, 0.24]], back: ['chest', [0, 1.46, -0.36], [0.5, 0.5, 0.5]], beside: ['root', [1.1, 1.95, 0.2], FRONT, 1.1] },
  plant: { ...arms(0.66, 1.05, 0.28, 0.95), chest: ['stalk', [0, 0.92, 0.03], [0.24, 0.22, 0.22]], neck: ['neck', [0, 1.24, 0.02], [0.2, 0.2, 0.2]], face: ['head', [0, 1.62, 0.36], [0.36, 0.33, 0.26]], top: ['head', [0, 1.98, 0.06], [0.24, 0.24, 0.24]], back: ['neck', [0, 1.15, -0.16], [0.5, 0.5, 0.5]], beside: ['root', [0.95, 2.0, 0.3], FRONT, 1.1] },
  lizard: { ...arms(0.6, 0.67, 0.35, 1), chest: ['chest', [0, 1.1, 0.0], [0.35, 0.27, 0.27]], neck: ['neck', [0, 1.5, 0.02], [0.18, 0.18, 0.2]], face: ['head', [0, 1.88, 0.34], [0.26, 0.21, 0.3]], top: ['head', [0, 2.02, 0.2], [0.2, 0.2, 0.2]], back: ['chest', [0, 1.16, -0.26], [0.5, 0.5, 0.5]], beside: ['root', [0.95, 1.9, 0.2], FRONT, 1.1] },
  psychic: { ...arms(0.51, 0.92, 0.4, 0.95), chest: ['chest', [0, 1.0, 0], [0.24, 0.2, 0.22]], neck: ['chest', [0, 1.22, 0.02], [0.17, 0.17, 0.18]], face: ['head', [0, 1.52, 0.24], [0.3, 0.26, 0.28]], top: ['head', [0, 2.28, 0], [0.18, 0.18, 0.18]], back: ['chest', [0, 1.08, -0.26], [0.5, 0.5, 0.5]], beside: ['root', [0.95, 1.6, 0.3], FRONT, 1] },
  flame: { ...arms(0.71, 0.9, 0.38, 0.95), chest: ['chest', [0, 1.16, 0.02], [0.36, 0.25, 0.28]], neck: ['chest', [0, 1.44, 0.04], [0.21, 0.21, 0.22]], face: ['head', [0, 1.68, 0.28], [0.29, 0.26, 0.26]], top: ['head', [0, 1.92, 0.14], [0.22, 0.22, 0.22]], back: ['chest', [0, 1.24, -0.28], [0.5, 0.5, 0.5]], beside: ['root', [0.95, 1.9, 0.25], FRONT, 1.1] },
  dino: {
    hold: ['head', [0, 1.57, 1.04], MOUTH, 1], off: ['chest', [0.42, 1.16, 0.3], { up: [0, 1, 0], front: [1, 0, 0.25] }, 0.8], claws: pair(['foot.r', [-0.35, 0.12, 0.08], FRONT, 1.1]),
    chest: ['chest', [0, 1.12, 0.18], [0.37, 0.34, 0.38]], neck: ['neck', [0, 1.42, 0.45], [0.27, 0.27, 0.27]], face: ['head', [0, 1.8, 0.86], [0.28, 0.25, 0.42]], top: ['head', [0, 1.96, 0.62], [0.22, 0.22, 0.22]], back: ['chest', [0, 1.38, -0.06], [0.5, 0.5, 0.5]], beside: ['root', [0.95, 1.95, 0.4], FRONT, 1.1],
  },
  fish: {
    hold: ['head', [0, 1.02, 0.78], MOUTH, 1], off: ['hips', [0.53, 1.12, -0.1], { up: [0, 1, 0], front: [1, 0, 0] }, 0.8], claws: pair(['foot.r', [-0.55, 0.12, 0.08], FRONT, 1.05]),
    chest: ['hips', [0, 1.0, -0.24], [0.44, 0.42, 0.46]], neck: ['head', [0, 1.06, 0.16], [0.54, 0.5, 0.5]], face: ['head', [0, 1.36, 0.5], [0.42, 0.24, 0.36]], top: ['head', [0, 1.6, 0.42], [0.22, 0.22, 0.22]], back: ['hips', [0, 1.4, -0.2], [0.5, 0.5, 0.5]], beside: ['root', [1.0, 1.9, 0.4], FRONT, 1.1],
  },
  thunder: { ...arms(0.89, 1.0, 0.43, 1, 0.16), chest: ['chest', [0, 1.18, 0.02], [0.42, 0.27, 0.32]], neck: ['chest', [0, 1.46, 0.04], [0.27, 0.25, 0.3]], face: ['head', [0, 1.8, 0.28], [0.28, 0.24, 0.26]], top: ['head', [0, 2.12, 0.04], [0.26, 0.26, 0.26]], back: ['chest', [0, 1.24, -0.32], [0.5, 0.5, 0.5]], beside: ['root', [1.1, 1.8, 0.3], FRONT, 1.1] },
  serpent: {
    hold: ['head', [0, 1.875, 0.56], MOUTH, 1], off: ['neck2', [0, 0.98, 0.0], FRONT, 0.8], claws: pair(['arm.r', [-0.46, 1.04, -0.06], { up: [0, 1, 0], front: [-0.6, -0.2, 0.78] }, 0.9]),
    chest: ['neck2', [0, 0.98, -0.32], [0.26, 0.3, 0.26]], neck: ['neck4', [0, 1.62, 0.02], [0.2, 0.2, 0.2]], face: ['head', [0, 2.0, 0.42], [0.25, 0.2, 0.3]], top: ['head', [0, 2.18, 0.2], [0.18, 0.18, 0.18]], back: ['neck3', [0, 1.26, -0.4], [0.5, 0.5, 0.5]], beside: ['root', [0.95, 1.9, 0.3], FRONT, 1.1],
  },
  phantom: { ...arms(0.785, 1.0, 0.34, 1), chest: ['chest', [0, 1.18, 0], [0.38, 0.25, 0.3]], neck: ['chest', [0, 1.42, 0.02], [0.25, 0.25, 0.26]], face: ['head', [0, 1.75, 0.18], [0.27, 0.34, 0.24]], top: ['head', [0, 2.0, 0.2], [0.2, 0.2, 0.2]], back: ['chest', [0, 1.24, -0.32], [0.5, 0.5, 0.5]], beside: ['root', [1.05, 1.3, 0.45], FRONT, 1] },
  titan: { ...arms(0.67, 0.82, 0.18, 1.05), chest: ['chest', [0, 1.42, 0.0], [0.38, 0.27, 0.28]], neck: ['chest', [0, 1.74, 0.02], [0.2, 0.2, 0.22]], face: ['head', [0, 2.02, 0.18], [0.22, 0.24, 0.24]], top: ['head', [0, 2.24, 0.06], [0.22, 0.22, 0.22]], back: ['chest', [0, 1.5, -0.32], [0.5, 0.5, 0.5]], beside: ['root', [1.0, 2.1, 0.3], FRONT, 1.1] },
};

// [{ bone, at, up, front, size: [x, y, z] }] for a piece on a model: one place, or two for claws.
// nth: how many pieces its place already has. A second weapon goes to the other hand; more than
// that, or a second piece worn at one place, is not shown.
export function placesFor(key, piece, nth = 0) {
  const place = PLACE[piece], carry = CARRY[key];
  let spot = carry?.[place];
  if (!spot || nth > 1 || (nth && place !== 'hold')) return [];
  if (place === 'hold') {
    if (carry.aim && (piece === 'gun' || piece === 'bow')) spot = [spot[0], spot[1], carry.aim, spot[3]];
    if (nth && !spot[0].endsWith('.r')) return [];
    if (nth) spot = mirror(spot);
  }
  return (place === 'claws' ? spot : [spot]).map(([bone, at, a, b]) => {
    const worn = Array.isArray(a);
    const size = worn ? a : b;
    return { bone, at, ...(worn ? FRONT : a), size: Array.isArray(size) ? size : [size, size, size] };
  });
}
