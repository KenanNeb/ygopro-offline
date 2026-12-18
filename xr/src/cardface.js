// Card faces and the card back, drawn in code (our own design, no card pictures needed).
import { attributeName, frameColour, isLink, isMonster, isSpell, isTrap, levelOf, TYPE } from './cardtypes.js';

export const FACE_W = 256;
export const FACE_H = 366;

function hash(n) {
  let h = n >>> 0;
  h = Math.imul(h ^ (h >>> 16), 0x45d9f3b);
  h = Math.imul(h ^ (h >>> 16), 0x45d9f3b);
  return (h ^ (h >>> 16)) >>> 0;
}

function wrap(ctx, text, x, y, width, lineHeight, maxLines) {
  const words = String(text ?? '').replace(/\s+/g, ' ').split(' ');
  let line = '', lines = 0;
  for (const w of words) {
    const test = line ? `${line} ${w}` : w;
    if (ctx.measureText(test).width > width && line) {
      if (lines === maxLines - 1) { ctx.fillText(`${line}…`, x, y + lines * lineHeight); return; }
      ctx.fillText(line, x, y + lines * lineHeight);
      lines++;
      line = w;
    } else line = test;
  }
  if (line) ctx.fillText(line, x, y + lines * lineHeight);
}

function fitText(ctx, text, maxWidth, size, weight = 'bold') {
  let s = size;
  do { ctx.font = `${weight} ${s}px sans-serif`; s--; } while (ctx.measureText(text).width > maxWidth && s > 8);
}

// Abstract art for the picture box, different for each card code.
function drawArt(ctx, code, x, y, w, h, colour) {
  const h0 = hash(code);
  const hue = h0 % 360;
  const g = ctx.createLinearGradient(x, y, x + w, y + h);
  g.addColorStop(0, `hsl(${hue}, 55%, 35%)`);
  g.addColorStop(1, `hsl(${(hue + 60) % 360}, 60%, 18%)`);
  ctx.fillStyle = g;
  ctx.fillRect(x, y, w, h);
  ctx.save();
  ctx.beginPath(); ctx.rect(x, y, w, h); ctx.clip();
  for (let i = 0; i < 7; i++) {
    const r = hash(code * 31 + i);
    ctx.globalAlpha = 0.25 + (r % 40) / 100;
    ctx.fillStyle = `hsl(${(hue + (r % 120)) % 360}, 70%, ${40 + (r % 30)}%)`;
    ctx.beginPath();
    const cx = x + (r % w), cy = y + ((r >>> 8) % h), rad = 12 + ((r >>> 16) % 50);
    if (i % 2) ctx.arc(cx, cy, rad, 0, Math.PI * 2);
    else { ctx.moveTo(cx, cy - rad); ctx.lineTo(cx + rad, cy + rad); ctx.lineTo(cx - rad, cy + rad); ctx.closePath(); }
    ctx.fill();
  }
  ctx.restore();
  ctx.globalAlpha = 1;
  ctx.strokeStyle = colour;
  ctx.lineWidth = 3;
  ctx.strokeRect(x, y, w, h);
}

// card: { code, type, atk, def, level, attribute, name, desc }
export function drawFace(card) {
  const c = document.createElement('canvas');
  c.width = FACE_W; c.height = FACE_H;
  const ctx = c.getContext('2d');
  const colour = frameColour(card);
  ctx.fillStyle = '#111';
  ctx.fillRect(0, 0, FACE_W, FACE_H);
  ctx.fillStyle = colour;
  ctx.fillRect(6, 6, FACE_W - 12, FACE_H - 12);
  const dark = (card.type & (TYPE.XYZ | TYPE.LINK)) || isSpell(card) || isTrap(card);
  const ink = dark ? '#fff' : '#111';

  // name bar
  ctx.fillStyle = 'rgba(255,255,255,0.18)';
  ctx.fillRect(14, 14, FACE_W - 28, 34);
  ctx.fillStyle = ink;
  fitText(ctx, card.name, FACE_W - 70, 20);
  ctx.textBaseline = 'middle';
  ctx.fillText(card.name, 20, 32);
  // attribute disc
  ctx.fillStyle = '#222';
  ctx.beginPath(); ctx.arc(FACE_W - 32, 31, 14, 0, Math.PI * 2); ctx.fill();
  ctx.fillStyle = '#fff';
  ctx.font = 'bold 9px sans-serif';
  ctx.textAlign = 'center';
  const attr = isMonster(card) ? attributeName(card.attribute).slice(0, 4) : isSpell(card) ? 'SPEL' : 'TRAP';
  ctx.fillText(attr, FACE_W - 32, 31);
  ctx.textAlign = 'left';

  // level stars or link rating
  if (isMonster(card)) {
    const lv = levelOf(card);
    ctx.fillStyle = card.type & TYPE.XYZ ? '#222' : '#e8a521';
    const label = isLink(card) ? `LINK-${lv}` : '★'.repeat(Math.min(lv, 12));
    ctx.font = 'bold 15px sans-serif';
    ctx.textAlign = 'right';
    ctx.fillText(label, FACE_W - 18, 60);
    ctx.textAlign = 'left';
  }

  drawArt(ctx, card.code, 26, 72, FACE_W - 52, 170, '#222');

  // text box
  ctx.fillStyle = 'rgba(255,255,255,0.88)';
  ctx.fillRect(16, 250, FACE_W - 32, 100);
  ctx.fillStyle = '#111';
  ctx.textBaseline = 'top';
  ctx.font = '10px sans-serif';
  wrap(ctx, card.desc, 22, 255, FACE_W - 44, 12, isMonster(card) ? 6 : 7);
  if (isMonster(card)) {
    ctx.font = 'bold 12px sans-serif';
    ctx.textAlign = 'right';
    const stats = isLink(card) ? `ATK ${fmt(card.atk)}` : `ATK ${fmt(card.atk)}  DEF ${fmt(card.def)}`;
    ctx.fillText(stats, FACE_W - 22, 334);
  }
  return c;
}

const fmt = v => (v < 0 ? '?' : String(v));

export function drawBack() {
  const c = document.createElement('canvas');
  c.width = FACE_W; c.height = FACE_H;
  const ctx = c.getContext('2d');
  ctx.fillStyle = '#1a1208';
  ctx.fillRect(0, 0, FACE_W, FACE_H);
  const g = ctx.createRadialGradient(FACE_W / 2, FACE_H / 2, 10, FACE_W / 2, FACE_H / 2, 200);
  g.addColorStop(0, '#3a5bd9');
  g.addColorStop(0.5, '#1c2a6b');
  g.addColorStop(1, '#0b0f26');
  ctx.fillStyle = g;
  ctx.fillRect(10, 10, FACE_W - 20, FACE_H - 20);
  ctx.strokeStyle = '#c99b3b';
  ctx.lineWidth = 4;
  ctx.strokeRect(18, 18, FACE_W - 36, FACE_H - 36);
  ctx.save();
  ctx.translate(FACE_W / 2, FACE_H / 2);
  for (let i = 0; i < 3; i++) {
    ctx.beginPath();
    ctx.ellipse(0, 0, 90 - i * 22, 130 - i * 32, 0, 0, Math.PI * 2);
    ctx.stroke();
  }
  ctx.fillStyle = '#c99b3b';
  ctx.beginPath();
  for (let i = 0; i < 10; i++) {
    const r = i % 2 ? 14 : 34, a = (i / 10) * Math.PI * 2 - Math.PI / 2;
    ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r);
  }
  ctx.closePath();
  ctx.fill();
  ctx.restore();
  return c;
}
