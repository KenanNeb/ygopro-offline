// The character from the desktop client's character editor (gframe/avatar.cpp), drawn from the
// same layered pictures. The parsing part has no DOM so it can be tested in node.

export const CATEGORIES = ['outfit', 'head', 'face', 'eyes', 'glasses', 'extras', 'disk', 'skin'];
const HAS_NONE = new Set(['glasses', 'extras', 'disk']);
// Back to front, as kAvatarLayers in gframe/avatar.cpp.
export const LAYERS = [
  ['extras', true], ['head', true], ['skin', false], ['outfit', false], ['face', false],
  ['eyes', false], ['head', false], ['glasses', false], ['extras', false], ['disk', false],
];

// textures/avatar/parts.conf: "key = value" lines.
export function parseParts(text) {
  const counts = {};
  let canvas = null;
  for (const raw of text.split(/\r?\n/)) {
    const line = raw.replace(/#.*/, '').trim();
    const m = line.match(/^(\w+)\s*=\s*(.+)$/);
    if (!m) continue;
    if (m[1] === 'canvas') {
      const [w, h] = m[2].trim().split(/\s+/).map(Number);
      if (w > 0 && h > 0) canvas = { w, h };
    } else if (CATEGORIES.includes(m[1])) {
      const n = parseInt(m[2], 10);
      if (n >= 0 && n <= 15) counts[m[1]] = n;
    }
  }
  if (!canvas || CATEGORIES.some(c => counts[c] === undefined)) return null;
  return { counts, canvas };
}

// system.conf "avatar = o,h,f,e,g,x,d,s". Null when malformed.
export function parseAvatar(text) {
  const parts = String(text ?? '').split(',').map(s => s.trim());
  if (parts.length !== CATEGORIES.length || parts.some(p => !/^\d+$/.test(p))) return null;
  const out = {};
  CATEGORIES.forEach((c, i) => { out[c] = Math.min(15, parseInt(parts[i], 10)); });
  return out;
}

export function clampAvatar(avatar, parts) {
  const out = {};
  for (const c of CATEGORIES) {
    const n = parts.counts[c];
    const v = avatar[c] ?? 0;
    out[c] = n > 0 && v >= 0 && v < n ? v : 0;
  }
  return out;
}

export function randomAvatar(parts, seed) {
  let s = (seed >>> 0) || 1;
  const next = () => { s = (Math.imul(s, 1103515245) + 12345) >>> 0; return s >>> 8; };
  const out = {};
  for (const c of CATEGORIES) {
    const n = parts.counts[c];
    out[c] = n > 0 ? next() % n : 0;
  }
  return out;
}

// Picture paths, back to front, for one look. Option 0 of glasses, extras and disk is none.
export function layerFiles(avatar) {
  const out = [];
  for (const [cat, back] of LAYERS) {
    const v = avatar[cat];
    if (HAS_NONE.has(cat) && v === 0) continue;
    out.push(`${cat}/${v}${back ? '_back' : ''}.png`);
  }
  return out;
}

// Browser only: draws the look onto a canvas. Missing pictures (most "_back" ones) are skipped.
export async function drawAvatar(base, avatar, parts) {
  const canvas = document.createElement('canvas');
  canvas.width = parts.canvas.w;
  canvas.height = parts.canvas.h;
  const ctx = canvas.getContext('2d');
  const images = await Promise.all(layerFiles(avatar).map(file => new Promise(resolve => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = () => resolve(null);
    img.src = `${base}${file}`;
  })));
  for (const img of images) if (img) ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
  return canvas;
}
