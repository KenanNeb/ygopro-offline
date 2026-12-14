// Duel field layout in metres, taken from the zone rectangles of the desktop client
// (gframe/materials.cpp). One field unit there is one card width / 0.7, so a scale of
// 0.085 m per unit gives cards of real size (about 59.5 x 85 mm).
//
// Table space: x to the right of player 0, z towards player 0 (player 0 sits at +z),
// y up from the table top.

export const UNIT = 0.085;
export const CARD_W = 0.7 * UNIT;
export const CARD_H = 1.0 * UNIT;
export const CARD_T = 0.0004;
const CENTRE_X = 3.95; // the field is symmetric around x = 3.95 in client units

// Zone centres for player 0 in client units (x, y). Player 1 is the mirror image.
const P0 = {
  mzone: [0, 1, 2, 3, 4].map(i => [1.75 + i * 1.1, 1.4]),
  szone: [0, 1, 2, 3, 4].map(i => [1.75 + i * 1.1, 2.6]),
  field: [[0.6, 0.7]],
  extra: [[0.6, 3.3]],
  deck: [[7.3, 3.3]],
  grave: [[7.3, 0.7]],
  banished: [[8.3, 0.7]],
};
// The two Extra Monster Zones are shared; index 0 is the left one as player 0 sees it.
const EMZ = [[2.85, 0], [5.05, 0]];

export const ZONE_KINDS = ['mzone', 'szone', 'field', 'extra', 'deck', 'grave', 'banished'];
export const PILE_ZONES = new Set(['extra', 'deck', 'grave', 'banished']);

function toTable(x, y) {
  return { x: (x - CENTRE_X) * UNIT, z: y * UNIT };
}

// Centre of a zone on the table, { x, z, rot } where rot is the yaw of a card placed there
// (player 1's cards face the other way).
export function zonePosition(player, zone, index = 0) {
  if (zone === 'emz') {
    const [x, y] = EMZ[index];
    return { ...toTable(x, y), rot: player === 0 ? 0 : Math.PI };
  }
  const list = P0[zone];
  if (!list) throw new Error(`unknown zone ${zone}`);
  const [x, y] = list[index] ?? list[0];
  if (player === 0) return { ...toTable(x, y), rot: 0 };
  return { ...toTable(2 * CENTRE_X - x, -y), rot: Math.PI };
}

export function zoneCount(zone) {
  if (zone === 'emz') return EMZ.length;
  return P0[zone].length;
}

// Every place a card can be dropped, for drawing the mat and for picking.
export function allZones() {
  const out = [];
  for (const player of [0, 1]) {
    for (const zone of ZONE_KINDS) {
      for (let i = 0; i < zoneCount(zone); i++) out.push({ player, zone, index: i, ...zonePosition(player, zone, i) });
    }
  }
  for (let i = 0; i < EMZ.length; i++) out.push({ player: -1, zone: 'emz', index: i, ...zonePosition(0, 'emz', i) });
  return out;
}

// Size of the mat that holds every zone, with a margin of half a card.
export function matSize() {
  let minX = Infinity, maxX = -Infinity, minZ = Infinity, maxZ = -Infinity;
  for (const z of allZones()) {
    minX = Math.min(minX, z.x); maxX = Math.max(maxX, z.x);
    minZ = Math.min(minZ, z.z); maxZ = Math.max(maxZ, z.z);
  }
  return { width: maxX - minX + CARD_H * 1.5, depth: maxZ - minZ + CARD_H * 1.5 };
}

// Fan of cards in hand, in front of the player, slightly raised. Returns one transform per card.
export function handPositions(player, count) {
  const out = [];
  const spread = Math.min(CARD_W * 1.05, 0.42 / Math.max(count, 1));
  const baseZ = 4.75 * UNIT;
  for (let i = 0; i < count; i++) {
    const t = count === 1 ? 0 : i / (count - 1) - 0.5;
    const x = (i - (count - 1) / 2) * spread;
    const lift = 0.04 + Math.abs(t) * -0.01;
    const z = baseZ + Math.abs(t) * 0.01;
    if (player === 0) out.push({ x, y: lift, z, rot: 0, tilt: 0.9, spin: -t * 0.25 });
    else out.push({ x: -x, y: lift, z: -z, rot: Math.PI, tilt: 0.9, spin: -t * 0.25 });
  }
  return out;
}
