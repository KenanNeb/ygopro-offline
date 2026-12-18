// Card type bits from ocgcore/common.h.
export const TYPE = {
  MONSTER: 0x1, SPELL: 0x2, TRAP: 0x4, NORMAL: 0x10, EFFECT: 0x20, FUSION: 0x40, RITUAL: 0x80,
  SPIRIT: 0x200, TOKEN: 0x4000, FIELD: 0x80000, SYNCHRO: 0x2000, XYZ: 0x800000, PENDULUM: 0x1000000,
  LINK: 0x4000000,
};
const EXTRA = TYPE.FUSION | TYPE.SYNCHRO | TYPE.XYZ | TYPE.LINK;

export const isMonster = c => (c.type & TYPE.MONSTER) !== 0;
export const isSpell = c => (c.type & TYPE.SPELL) !== 0;
export const isTrap = c => (c.type & TYPE.TRAP) !== 0;
export const isFieldSpell = c => isSpell(c) && (c.type & TYPE.FIELD) !== 0;
export const isExtraDeck = c => isMonster(c) && (c.type & EXTRA) !== 0;
export const isLink = c => (c.type & TYPE.LINK) !== 0;

// Frame colour of a card face, by its kind.
export function frameColour(c) {
  if (isSpell(c)) return '#1d9a7a';
  if (isTrap(c)) return '#b23a85';
  if (c.type & TYPE.LINK) return '#1f5fae';
  if (c.type & TYPE.XYZ) return '#2a2a2e';
  if (c.type & TYPE.SYNCHRO) return '#d9d9d9';
  if (c.type & TYPE.FUSION) return '#7d4ea8';
  if (c.type & TYPE.RITUAL) return '#5a8fd6';
  if (c.type & TYPE.TOKEN) return '#9a9a9a';
  if (c.type & TYPE.EFFECT) return '#c8742c';
  return '#d6b04a';
}

const ATTRIBUTES = { 0x01: 'EARTH', 0x02: 'WATER', 0x04: 'FIRE', 0x08: 'WIND', 0x10: 'LIGHT', 0x20: 'DARK', 0x40: 'DIVINE' };
export const attributeName = a => ATTRIBUTES[a] ?? '';
// Level, rank or link rating sits in the low byte of `level` (pendulum scales above it).
export const levelOf = c => c.level & 0xff;
