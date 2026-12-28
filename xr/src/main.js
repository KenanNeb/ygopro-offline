// VR / phone AR / desktop front end for the duel table (prototype).
// It opens on a menu (menu.js): a duel against the computer opponent at the chosen level, story
// mode, the deck editor and the character editor. Duels are run by the real rules engine (ocgcore
// in WebAssembly) and the desktop client's computer opponent built into it; ?opp=human lets two
// people take turns on one device with the first two decks, and ?mode=free opens the rules-free
// table where cards are moved by hand.
// The same scene runs three ways:
//   - desktop browser: mouse, orbit camera (for testing without a headset)
//   - immersive-vr (Meta Quest browser, PC VR): table in front of you, controller or pinch to pick
//   - immersive-ar (Android Chrome, Quest passthrough): tap a real table to place the field on it

import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { XRHandModelFactory } from 'three/addons/webxr/XRHandModelFactory.js';
import { StereoEffect } from 'three/addons/effects/StereoEffect.js';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import * as SkeletonUtils from 'three/addons/utils/SkeletonUtils.js';
import { Sandbox, PHASES } from './sandbox.js';
import { loadCore } from './core.js';
import { RulesGame } from './rules.js';
import { RemoteGame } from './remote.js';
import { Connection, serverUrl, parseYdk } from './net.js';
import { defaultPicks } from './prompt.js';
import { layoutPanel } from './panel.js';
import { PromptView, describeText, promptStrs } from './promptui.js';
import { allZones, zonePosition, handPositions, matSize, CARD_W, CARD_H, CARD_T, PILE_ZONES } from './layout.js';
import { drawFace, drawBack } from './cardface.js';
import { parseParts, parseAvatar, clampAvatar, randomAvatar, drawAvatar } from './avatar.js';
import { registerOffline, watchInstall } from './offline.js';
import { pickLanguage, strings } from './i18n.js';
import { isMonster, isTrap } from './cardtypes.js';
import { snapshot, changes, soundsFor, dropIntent, dropAnswer } from './fx.js';
import { createSound } from './sound.js';
import { nativeBridge } from './native.js';
import { HeadTracker } from './phonevr.js';
import { loadDuelists, movesFor } from './duelists.js';
import { createArenaRoom, nextArena, readArena } from './arenas.js';
import { KEY_MONSTERS, MonsterStage, modelFor, readMonsters } from './monsters.js';
import { gearFor } from './gear.js';
import { CardLibrary, promptCode } from './cards.js';
import { openStory } from './story.js';
import { createMenu, readStand } from './menu.js';
import { menuStrings } from './menutext.js';

const params = new URLSearchParams(location.search);
const lang = pickLanguage(location.search, navigator.language);
const freeTable = params.get('mode') === 'free';
const hotseat = params.get('opp') === 'human';
// Online: a duel against another person on the game's server (?online, or ?server=host:port).
const online = params.has('online') || params.has('server');
let rules = false;
const T = strings(lang);
const M = menuStrings(lang);
// Inside the phone apps (xr/ios, xr/android): the game, VR or AR app, with ARKit or ARCore from
// the app instead of WebXR (see native.js).
const native = nativeBridge();
document.documentElement.lang = lang;

const TABLE_HEIGHT = 0.74;
const TABLE_Z = -0.55;
const AXIS_Y = new THREE.Vector3(0, 1, 0);
const AXIS_X = new THREE.Vector3(1, 0, 0);
const AXIS_Z = new THREE.Vector3(0, 0, 1);

// ---------- renderer and scene ----------
const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
// The built game does not read the shader compiler's log: a phone (or the iPhone simulator) that
// loses the WebGL context while shaders compile answers null there, and three.js would throw on it
// instead of waiting for the context to come back.
renderer.debug.checkShaderErrors = !import.meta.env.PROD;
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.setSize(innerWidth, innerHeight);
renderer.xr.enabled = true;
document.body.prepend(renderer.domElement);

const scene = new THREE.Scene();
const roomBackground = new THREE.Color(0x14161d);
scene.background = roomBackground;
const camera = new THREE.PerspectiveCamera(55, innerWidth / innerHeight, 0.01, 50);
camera.position.set(0, 1.28, 0.2);

scene.add(new THREE.HemisphereLight(0xffffff, 0x404050, 1.6));
const sun = new THREE.DirectionalLight(0xffffff, 1.4);
sun.position.set(0.5, 2, 1);
scene.add(sun);

const controls = new OrbitControls(camera, renderer.domElement);
controls.target.set(0, TABLE_HEIGHT, TABLE_Z);
controls.maxPolarAngle = Math.PI * 0.47;
controls.minDistance = 0.3;
controls.maxDistance = 3;
controls.update();

// Room: floor and table, hidden in AR where the real table takes their place.
const room = new THREE.Group();
scene.add(room);
const floor = new THREE.Mesh(new THREE.CircleGeometry(4, 48), new THREE.MeshStandardMaterial({ color: 0x23262f, roughness: 0.95 }));
floor.rotation.x = -Math.PI / 2;
room.add(floor);

// Everything on the table lives in tableRoot, whose origin is the centre of the mat.
const tableRoot = new THREE.Group();
tableRoot.position.set(0, TABLE_HEIGHT, TABLE_Z);
scene.add(tableRoot);
const mat = matSize();
const slab = new THREE.Mesh(new THREE.BoxGeometry(mat.width + 0.25, 0.04, mat.depth + 0.25), new THREE.MeshStandardMaterial({ color: 0x5b3b24, roughness: 0.7 }));
slab.position.y = -0.0205;
tableRoot.add(slab);
const legGeo = new THREE.BoxGeometry(0.05, TABLE_HEIGHT - 0.04, 0.05);
for (const sx of [-1, 1]) for (const sz of [-1, 1]) {
  const leg = new THREE.Mesh(legGeo, slab.material);
  leg.position.set(sx * (mat.width / 2), -TABLE_HEIGHT / 2, sz * (mat.depth / 2));
  slab.add(leg);
}

// ---------- mat with the zones drawn on it ----------
const ZONE_LABELS = {
  az: { mzone: 'CANAVAR', szone: 'SEHR/TƏLƏ', field: 'SAHƏ', extra: 'ƏLAVƏ', deck: 'DESTƏ', grave: 'QƏBİR', banished: 'SÜRGÜN', emz: 'ƏLAVƏ C.' },
  ru: { mzone: 'МОНСТР', szone: 'ЗАКЛ./ЛОВ.', field: 'ПОЛЕ', extra: 'ДОП.', deck: 'КОЛОДА', grave: 'КЛАДБ.', banished: 'ИЗГН.', emz: 'ДОП. М.' },
  tr: { mzone: 'CANAVAR', szone: 'BÜYÜ/TUZAK', field: 'ALAN', extra: 'EKSTRA', deck: 'DESTE', grave: 'MEZAR', banished: 'SÜRGÜN', emz: 'EKSTRA C.' },
  en: { mzone: 'MONSTER', szone: 'SPELL/TRAP', field: 'FIELD', extra: 'EXTRA', deck: 'DECK', grave: 'GY', banished: 'BANISHED', emz: 'EXTRA M.' },
}[lang];

function drawMat() {
  const ppm = 1400; // pixels per metre
  const c = document.createElement('canvas');
  c.width = Math.round(mat.width * ppm);
  c.height = Math.round(mat.depth * ppm);
  const ctx = c.getContext('2d');
  const g = ctx.createLinearGradient(0, 0, 0, c.height);
  g.addColorStop(0, '#1b2440');
  g.addColorStop(0.5, '#0f1426');
  g.addColorStop(1, '#1b2440');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, c.width, c.height);
  ctx.strokeStyle = 'rgba(201,155,59,.5)';
  ctx.lineWidth = 3;
  ctx.beginPath(); ctx.moveTo(0, c.height / 2); ctx.lineTo(c.width, c.height / 2); ctx.stroke();
  for (const z of allZones()) {
    const cx = (z.x + mat.width / 2) * ppm, cy = (z.z + mat.depth / 2) * ppm;
    const w = CARD_W * 1.08 * ppm, h = CARD_H * 1.08 * ppm;
    ctx.save();
    ctx.translate(cx, cy);
    if (z.rot) ctx.rotate(Math.PI);
    ctx.fillStyle = z.zone === 'mzone' || z.zone === 'emz' ? 'rgba(200,120,60,.16)' : 'rgba(60,160,140,.14)';
    ctx.strokeStyle = 'rgba(220,200,150,.75)';
    ctx.lineWidth = 3;
    ctx.fillRect(-w / 2, -h / 2, w, h);
    ctx.strokeRect(-w / 2, -h / 2, w, h);
    ctx.fillStyle = 'rgba(230,215,170,.75)';
    ctx.font = `bold ${Math.round(w / 7.5)}px sans-serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(ZONE_LABELS[z.zone], 0, 0);
    ctx.restore();
  }
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 8;
  return tex;
}
const matMesh = new THREE.Mesh(new THREE.PlaneGeometry(mat.width, mat.depth), new THREE.MeshStandardMaterial({ map: drawMat(), roughness: 0.9 }));
matMesh.rotation.x = -Math.PI / 2;
tableRoot.add(matMesh);

// Invisible pick targets, one per zone, slightly above the mat.
const zoneTargets = [];
const zoneGeo = new THREE.PlaneGeometry(CARD_H * 1.05, CARD_H * 1.05);
for (const z of allZones()) {
  const m = new THREE.Mesh(zoneGeo, new THREE.MeshBasicMaterial({ color: 0x55ff88, transparent: true, opacity: 0, depthWrite: false }));
  m.rotation.x = -Math.PI / 2;
  m.position.set(z.x, 0.0003, z.z);
  m.userData.zone = { player: z.player, zone: z.zone, index: z.index };
  tableRoot.add(m);
  zoneTargets.push(m);
}

// ---------- cards ----------
const cardGeo = new THREE.BoxGeometry(CARD_W, CARD_T, CARD_H);
const edgeMat = new THREE.MeshStandardMaterial({ color: 0xe9e4d6, roughness: 0.8 });
function canvasMaterial(canvas) {
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 8;
  return new THREE.MeshStandardMaterial({ map: tex, roughness: 0.55 });
}
const backMat = canvasMaterial(drawBack());
const faceMats = new Map();
const cardMeshes = new Map();
const highlight = new THREE.Mesh(new THREE.PlaneGeometry(CARD_W * 1.18, CARD_H * 1.14), new THREE.MeshBasicMaterial({ color: 0xffd34d, transparent: true, opacity: 0.85, depthWrite: false, side: THREE.DoubleSide }));
highlight.rotation.x = -Math.PI / 2;
highlight.visible = false;

let game, cardInfo, systemStrings = {};

function cardText(code) {
  const c = cardInfo.get(code);
  const t = c?.texts?.[lang];
  return { ...c, name: t?.name || c?.name || '?', desc: t?.desc || c?.desc || '' };
}

// An effect or hint description in words (see describeText in promptui.js).
function describe(desc, args = []) {
  return describeText(desc, {
    cardCode: code => promptCode(cardInfo, code),
    system: d => systemStrings[lang]?.[d] ?? systemStrings.en?.[d],
    fallback: d => `#${d}`,
    cardName: code => cardText(code).name,
    cardStrs: code => promptStrs(cardInfo.get(code), lang),
  }, args);
}

// The screen for the choice the rules engine asks the player now, if any.
let view = null;
function promptView() {
  if (!rules || !game?.prompt) { view = null; return null; }
  if (!view || view.p !== game.prompt) {
    view = new PromptView(game.prompt, { T, viewer: viewSide, cardName: code => cardText(code).name, describe });
    panelPage = 0;
  }
  return view;
}

function faceMaterial(code) {
  if (!faceMats.has(code)) faceMats.set(code, canvasMaterial(drawFace(cardText(code))));
  return faceMats.get(code);
}

function meshFor(uid) {
  let m = cardMeshes.get(uid);
  if (!m) {
    const inst = game.card(uid);
    // BoxGeometry face order: +x, -x, +y (front), -y (back), +z, -z
    m = new THREE.Mesh(cardGeo, [edgeMat, edgeMat, faceMaterial(inst.code), backMat, edgeMat, edgeMat]);
    m.userData.uid = uid;
    m.userData.code = inst.code;
    m.userData.target = { pos: new THREE.Vector3(), quat: new THREE.Quaternion() };
    const start = zonePosition(inst.owner, 'deck');
    m.position.set(start.x, 0.02, start.z);
    m.userData.base = m.position.clone(); // where the card rests; effects add to it
    tableRoot.add(m);
    cardMeshes.set(uid, m);
  }
  return m;
}

const tmpQ = new THREE.Quaternion();
function orientation({ rot = 0, tilt = 0, spin = 0, faceDown = false }, out) {
  out.setFromAxisAngle(AXIS_Y, rot);
  out.multiply(tmpQ.setFromAxisAngle(AXIS_X, tilt));
  out.multiply(tmpQ.setFromAxisAngle(AXIS_Y, spin));
  if (faceDown) out.multiply(tmpQ.setFromAxisAngle(AXIS_Z, Math.PI));
  return out;
}

let viewSide = 0;
let selected = null;
let setMode = false;

// Puts every card's target where the game state says it is.
function layoutCards() {
  const cues = tableCues();
  const placed = new Set();
  for (const p of game.placements()) {
    placed.add(p.uid);
    const inst = game.card(p.uid);
    const m = meshFor(p.uid);
    // Online, a card's name is learned only when it is shown (drawn, revealed, played).
    if (m.userData.code !== inst.code) {
      m.userData.code = inst.code;
      m.material[2] = faceMaterial(inst.code);
    }
    const t = m.userData.target;
    if (p.zone === 'hand') {
      const h = handPositions(p.player, p.count)[p.index];
      t.pos.set(h.x, h.y + p.index * 0.0006, h.z);
      m.userData.faceDown = p.player !== viewSide;
      orientation({ rot: h.rot, tilt: h.tilt, spin: h.spin, faceDown: m.userData.faceDown }, t.quat);
    } else {
      const z = zonePosition(p.zone === 'emz' ? inst.owner : p.player, p.zone, p.index);
      const stack = PILE_ZONES.has(p.zone) ? p.index * CARD_T * 0.9 : 0;
      t.pos.set(z.x, CARD_T / 2 + 0.0006 + stack, z.z);
      m.userData.faceDown = !inst.faceUp;
      orientation({ rot: z.rot, spin: inst.defense ? Math.PI / 2 : 0, faceDown: m.userData.faceDown }, t.quat);
    }
    m.visible = true;
  }
  for (const [uid, m] of cardMeshes) if (!placed.has(uid)) m.visible = false;
  if (selected !== null && !placed.has(selected)) selected = null;
  showMarks(placed);
  if (selected !== null) {
    const m = cardMeshes.get(selected);
    m.add(highlight);
    // Behind the side that shows: below the front, or above it when the back shows.
    highlight.position.y = (m.userData.faceDown ? 1 : -1) * CARD_T * 0.6;
    highlight.visible = true;
  } else highlight.visible = false;
  showLegalZones();
  playCues(cues);
  syncMonsters();
}

function showLegalZones() {
  const v = promptView();
  const open = v ? v.zones().map(z => z.spot) : [];
  for (const zt of zoneTargets) {
    const z = zt.userData.zone;
    const ok = rules
      ? open.some(o => o.player === z.player && o.zone === z.zone && (o.index ?? 0) === (z.index ?? 0))
      : selected !== null && game.canMove(selected, zoneOf(z)) === null;
    zt.material.opacity = ok ? (rules ? 0.4 : 0.28) : 0;
  }
}

// Cards the player can pick to answer a choice get a green frame, picked ones a yellow one.
const markGeo = new THREE.PlaneGeometry(CARD_W * 1.14, CARD_H * 1.1);
const markMats = {
  can: new THREE.MeshBasicMaterial({ color: 0x55ff88, transparent: true, opacity: 0.75, depthWrite: false, side: THREE.DoubleSide }),
  picked: new THREE.MeshBasicMaterial({ color: 0xffd34d, transparent: true, opacity: 0.9, depthWrite: false, side: THREE.DoubleSide }),
};
const markPool = [];
function showMarks(placed) {
  const v = promptView();
  const { can, picked } = v ? v.marks() : { can: new Set(), picked: new Set() };
  let n = 0;
  for (const id of new Set([...can, ...picked])) {
    const m = cardMeshes.get(id);
    if (!m || !placed.has(id)) continue;
    let mark = markPool[n];
    if (!mark) {
      mark = new THREE.Mesh(markGeo, markMats.can);
      mark.rotation.x = -Math.PI / 2;
      markPool.push(mark);
    }
    mark.material = picked.has(id) ? markMats.picked : markMats.can;
    m.add(mark);
    mark.position.y = (m.userData.faceDown ? 1 : -1) * CARD_T * 0.6;
    mark.visible = true;
    ++n;
  }
  for (let i = n; i < markPool.length; ++i) markPool[i].visible = false;
}

// The EMZ pick targets carry player -1; the game stores them the same way.
const zoneOf = z => ({ player: z.player, zone: z.zone, index: z.index });

// ---------- characters beside the table ----------
// Your character stands on the companion stand picked in the character editor; the computer's
// is a random look (in story mode, the same one for each chapter).
const figures = [];
const figureParts = [];
let avatarParts = null;
const loadParts = fetch('avatar/parts.conf').then(r => r.text()).then(parseParts).catch(() => null);
let figureTicket = 0;
async function addFigures(opponentSeed = 77) {
  const parts = avatarParts = await loadParts;
  if (!parts) return;
  const ticket = ++figureTicket;
  const params = new URLSearchParams(location.search);
  const own = parseAvatar(params.get('avatar') ?? localStorage.getItem('ygo-avatar'));
  if (params.get('avatar') && own) localStorage.setItem('ygo-avatar', params.get('avatar'));
  const looks = [own ? clampAvatar(own, parts) : randomAvatar(parts, 1), randomAvatar(parts, opponentSeed)];
  const canvases = await Promise.all(looks.map(l => drawAvatar('avatar/', l, parts)));
  const stand = readStand(localStorage, story);
  const standTex = await new THREE.TextureLoader().loadAsync(`avatar/pedestal_${stand}.png`).catch(() => null);
  if (ticket !== figureTicket) return;
  for (const m of figureParts) { tableRoot.remove(m); m.geometry.dispose(); m.material.map?.dispose(); m.material.dispose(); }
  figureParts.length = 0;
  figures.length = 0;
  for (let p = 0; p < 2; p++) {
    const tex = new THREE.CanvasTexture(canvases[p]);
    tex.colorSpace = THREE.SRGBColorSpace;
    const h = 0.3, w = h * parts.canvas.w / parts.canvas.h;
    const fig = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ map: tex, transparent: true, alphaTest: 0.05, side: THREE.DoubleSide }));
    const side = p === 0 ? 1 : -1;
    fig.position.set(-side * (mat.width / 2 + 0.07), h / 2, side * mat.depth * 0.25);
    let base;
    if (p === 0 && standTex) {
      // The stand picture (256 x 128) faces the camera like the figure, which stands on its top.
      standTex.colorSpace = THREE.SRGBColorSpace;
      const sw = 0.13, sh = sw / 2;
      base = new THREE.Mesh(new THREE.PlaneGeometry(sw, sh), new THREE.MeshBasicMaterial({ map: standTex, transparent: true, alphaTest: 0.05, side: THREE.DoubleSide }));
      base.position.set(fig.position.x, sh / 2, fig.position.z + 0.002);
      fig.position.y += sh * 0.55;
      figures.push(base);
    } else {
      base = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.055, 0.008, 32), new THREE.MeshStandardMaterial({ color: p === 0 ? 0x2d5fb8 : 0xb83a3a }));
      base.position.set(fig.position.x, 0.004, fig.position.z);
    }
    tableRoot.add(fig, base);
    figureParts.push(fig, base);
    figures.push(fig);
  }
}

// The 3D duelists (duelists.js) take the flat figures' places in VR, when their files are there.
// They are loaded the first time VR starts, so the game and AR apps never load them.
let duelists = null, duelistsLoading = false;
function ensureDuelists() {
  arenas?.show(arenaId ??= nextArena(arenaChoice()));
  if (duelistsLoading) return;
  duelistsLoading = true;
  loadDuelists({ THREE, GLTFLoader, SkeletonUtils }).then(placeDuelists).catch(() => {});
}
function placeDuelists(d) {
  if (!d) return;
  duelists = d;
  d.people.forEach((h, p) => {
    const side = p === 0 ? 1 : -1;
    h.position.set(-side * (mat.width / 2 + 0.07), 0, side * mat.depth * 0.25);
    h.rotation.y = Math.atan2(-h.position.x, -h.position.z); // facing the middle of the mat
  });
  d.group.visible = false;
  tableRoot.add(d.group);
  if (game) d.setTurn(turnPlayerOf(game));
}
function turnPlayerOf(g) { return g?.turnPlayer ?? g?.state?.turnPlayer ?? null; }
function showDuelists() {
  const on = !!duelists && mode === 'vr';
  if (duelists) duelists.group.visible = on;
  arenas?.setVisible(mode === 'vr');
  for (const f of figureParts) f.visible = !on;
  for (const f of figures) f.visible = !on;
}

// The arena around the table in VR (arenas.js): the one picked in the menu, or another one for
// every duel. Its pictures are loaded when VR starts, so the game and AR apps never load them.
const arenas = native && native.app !== 'vr' ? null : createArenaRoom({ THREE, room, floor, background: roomBackground });
let arenaId = null;
const arenaChoice = () => new URLSearchParams(location.search).get('arena') ?? readArena(localStorage);
function pickArena() {
  arenaId = nextArena(arenaChoice(), arenaId);
  if (mode === 'vr') arenas?.show(arenaId);
}

// The 3D monsters on the monster cards in VR and AR (monsters.js). Their files are loaded when a
// card first needs them, so the game app never loads any, and neither does "cards only", the
// player's other choice (in the menu, and on a button during a duel).
let monsters = null;
let monsterChoice = readMonsters(localStorage);
function chooseMonsters(choice) {
  localStorage.setItem(KEY_MONSTERS, choice);
  monsterChoice = choice;
}
function ensureMonsters() {
  if (monsters) return;
  const loader = new GLTFLoader();
  monsters = new MonsterStage({
    THREE, clone: SkeletonUtils.clone, load: file => loader.loadAsync(`monsters/${file}`),
    onStrike: kind => { if (kind === 'hit') sound.play('attack'); }, warn: err => console.warn('monster', err),
  });
  tableRoot.add(monsters.group);
}
const monstersOn = () => monsters !== null && mode !== 'desktop' && monsterChoice === '3d';
function syncMonsters() {
  if (!monsters) return;
  monsters.group.visible = monstersOn();
  if (!monstersOn()) { monsters.clear(); return; }
  // What the equip cards on each monster give it to hold or wear.
  const gear = new Map();
  for (const { uid, target } of game.equips ?? []) {
    const inst = game.card(uid), piece = inst?.faceUp ? gearFor(cardInfo.get(inst.code)) : null;
    if (piece) gear.set(target, [...gear.get(target) ?? [], { uid, piece }]);
  }
  const list = [];
  for (const p of game.placements()) {
    if (p.zone !== 'mzone' && p.zone !== 'emz') continue;
    const inst = game.card(p.uid), card = cardInfo.get(inst.code);
    if (!inst.faceUp || !modelFor(card)) continue;
    const owner = p.zone === 'emz' ? inst.owner : p.player;
    list.push({ uid: p.uid, card, owner, defense: !!inst.defense, gear: gear.get(p.uid) ?? [], ...zonePosition(owner, p.zone, p.index) });
  }
  monsters.sync(list);
}
// An attack the duel tells of ({ uid, target, player }): the 3D monster goes for the target (or for
// the other player's side), or the card leans forward when it has no monster.
function showAttack({ uid, target, player }) {
  const code = game.card(uid)?.code;
  if (!monstersOn() || !modelFor(cardInfo.get(code))) { lunge(uid); return; }
  const card = target !== null ? cardMeshes.get(target)?.userData.base : null;
  const at = card ? { x: card.x, z: card.z } : { x: 0, z: (player === 0 ? -1 : 1) * mat.depth * 0.46 };
  monsters.attack({ uid, target, at });
}

const camWorld = new THREE.Vector3();
const figWorld = new THREE.Vector3();
function faceFiguresToCamera() {
  const cam = renderer.xr.isPresenting ? renderer.xr.getCamera() : camera;
  cam.getWorldPosition(camWorld);
  for (const f of figures) {
    f.getWorldPosition(figWorld);
    const yaw = Math.atan2(camWorld.x - figWorld.x, camWorld.z - figWorld.z);
    f.rotation.set(0, yaw - tableRoot.rotation.y, 0);
  }
}

// ---------- buttons, shown in HTML (desktop, AR) and on a panel in VR ----------
// ---------- animations and sounds ----------
// Each refresh compares the table with the one before and turns the difference into cues
// (fx.js): a card that changes zone flies there in an arc, a summoned monster pops up with a
// ring, life point changes float up as numbers, and each cue has its short sound (sound.js).
const sound = createSound();
let lastSnap = null, lastGame = null, endSounded = false;
function tableCues() {
  if (game !== lastGame) { lastGame = game; lastSnap = null; endSounded = false; }
  if (online && game.lobby.stage !== 'duel') return [];
  const snap = snapshot(game);
  const cues = changes(lastSnap, snap);
  lastSnap = snap;
  return cues;
}

const effects = [];
function addEffect(dur, update, done) { effects.push({ t: 0, dur, update, done }); }
const ARC_DUR = 0.45;
function playCues(cues) {
  for (const c of cues) {
    const m = c.uid !== undefined ? cardMeshes.get(c.uid) : null;
    if (m && ['summon', 'spsummon', 'set', 'activate', 'destroy', 'banish', 'draw', 'tohand', 'todeck'].includes(c.kind)) {
      m.userData.arc = { from: m.userData.base.clone(), t: 0 };
    }
    if (m && (c.kind === 'summon' || c.kind === 'spsummon')) summonRing(m.userData.target.pos, c.kind === 'spsummon');
    if (m && (c.kind === 'summon' || c.kind === 'spsummon' || c.kind === 'flip')) pop(m);
    if (c.kind === 'damage' || c.kind === 'gain') floatNumber(c.player, c.kind === 'damage' ? `−${c.amount}` : `+${c.amount}`, c.kind === 'damage' ? '#ff5a4d' : '#5dff8f');
  }
  for (const name of soundsFor(cues)) sound.play(name);
  if (duelists) {
    for (const m of movesFor(cues)) duelists.play(m.player, m.clip);
    duelists.setTurn(turnPlayerOf(game));
  }
  if (game.ended && !endSounded) {
    endSounded = true;
    const w = game.winner();
    if (w !== null) sound.play(w === (online ? 0 : viewSide) ? 'win' : 'lose');
  }
}

function pop(m) {
  addEffect(0.35, t => m.scale.setScalar(1 + 0.25 * Math.sin(Math.PI * t)), () => m.scale.setScalar(1));
}

const ringGeo = new THREE.RingGeometry(0.03, 0.04, 40).rotateX(-Math.PI / 2);
function summonRing(pos, special) {
  const ring = new THREE.Mesh(ringGeo, new THREE.MeshBasicMaterial({ color: special ? 0x7fd8ff : 0xffd34d, transparent: true, depthWrite: false }));
  ring.position.set(pos.x, 0.002, pos.z);
  tableRoot.add(ring);
  addEffect(0.6, t => { ring.scale.setScalar(1 + t * 2.5); ring.material.opacity = 1 - t; }, () => { tableRoot.remove(ring); ring.material.dispose(); });
}

function floatNumber(player, text, color) {
  const canvas = document.createElement('canvas');
  canvas.width = 256; canvas.height = 96;
  const ctx = canvas.getContext('2d');
  ctx.font = 'bold 72px system-ui, sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.lineWidth = 8;
  ctx.strokeStyle = 'rgba(0,0,0,0.7)';
  ctx.strokeText(text, 128, 48);
  ctx.fillStyle = color;
  ctx.fillText(text, 128, 48);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, transparent: true, depthTest: false }));
  sprite.scale.set(0.16, 0.06, 1);
  const z = zonePosition(player, 'mzone', 2);
  sprite.position.set(z.x, 0.08, z.z);
  tableRoot.add(sprite);
  addEffect(1.3, t => { sprite.position.y = 0.08 + t * 0.1; sprite.material.opacity = t < 0.7 ? 1 : (1 - t) / 0.3; },
    () => { tableRoot.remove(sprite); tex.dispose(); sprite.material.dispose(); });
}

// An attacking card leans toward the other side and back.
function lunge(uid) {
  const m = cardMeshes.get(uid);
  const at = game.locate(uid);
  if (!m || (at?.zone !== 'mzone' && at?.zone !== 'emz')) return;
  const owner = at.zone === 'emz' ? game.card(uid).owner : at.player;
  const dir = owner === 0 ? -1 : 1; // player 0 sits at +z
  m.userData.lunge = { t: 0, dir };
  sound.play('attack');
}

function stepEffects(dt, k) {
  for (const m of cardMeshes.values()) {
    const d = m.userData;
    if (d.dragging) {
      d.base.copy(m.position);
      d.arc = null;
    } else if (d.arc) {
      d.arc.t = Math.min(1, d.arc.t + dt / ARC_DUR);
      const e = d.arc.t < 0.5 ? 2 * d.arc.t * d.arc.t : 1 - (-2 * d.arc.t + 2) ** 2 / 2;
      d.base.lerpVectors(d.arc.from, d.target.pos, e);
      if (d.arc.t >= 1) d.arc = null;
    } else d.base.lerp(d.target.pos, k);
    if (!d.dragging) m.position.copy(d.base);
    if (d.arc) m.position.y += Math.sin(Math.PI * d.arc.t) * 0.07;
    if (d.lunge) {
      d.lunge.t = Math.min(1, d.lunge.t + dt / 0.45);
      m.position.z += d.lunge.dir * Math.sin(Math.PI * d.lunge.t) * 0.1;
      m.position.y += Math.sin(Math.PI * d.lunge.t) * 0.03;
      if (d.lunge.t >= 1) d.lunge = null;
    }
    m.quaternion.slerp(d.target.quat, k);
  }
  for (let i = effects.length - 1; i >= 0; i--) {
    const f = effects[i];
    f.t = Math.min(1, f.t + dt / f.dur);
    f.update(f.t);
    if (f.t >= 1) { effects.splice(i, 1); f.done?.(); }
  }
}

const hud = document.getElementById('hud');
const statusEl = document.getElementById('status');
const messageEl = document.getElementById('message');
const infoEl = document.getElementById('info');
const buttonsEl = document.getElementById('buttons');
const promptEl = document.getElementById('prompt');
let messageTimer = 0;
let mode = 'desktop'; // desktop | vr | ar
let phoneVR = null; // the VR app's split screen, see enterPhoneVR
let arPlaced = false;

function say(text) {
  messageEl.textContent = text;
  messageEl.hidden = !text;
  clearTimeout(messageTimer);
  if (text) messageTimer = setTimeout(() => { messageEl.hidden = true; drawPanel(); }, 2500);
  drawPanel();
}

function report(result) {
  if (!result.ok) say(T.errors[result.error] ?? result.error);
  return result.ok;
}

function moveSelected(to, opts) {
  if (selected === null) return;
  if (report(game.move(selected, to, opts))) selected = null;
}

// What a rules-engine duel lets the player do now: the selected card's actions, or the phase
// moves when no card is selected.
function rulesButtons() {
  const out = [];
  const v = promptView();
  if (v) {
    for (const b of v.buttons()) out.push({ ...b, run: () => { const r = b.run(); if (r) answer(r.picks); } });
    if (!game.prompt.forced) out.push({ id: 'auto', label: T.prompt.chooseForMe, run: () => answer(defaultPicks(game.prompt)) });
    return out;
  }
  if (selected !== null) {
    for (const a of game.cardActions(selected)) {
      const label = T.actions[a.key] + (a.n ? ` ${a.n + 1}` : '');
      out.push({ id: a.key, label, action: true, run: () => act(a.response) });
    }
    out.push({ id: 'cancel', label: T.cancel, action: true, run: () => { selected = null; } });
  } else {
    for (const a of game.phaseActions()) out.push({ id: a.key, label: T.actions[a.key], run: () => act(a.response) });
    if (online && game.lobby.stage === 'duel' && !game.ended) out.push({ id: 'surrender', label: T.online.surrender, run: () => game.surrender() });
    out.push({ id: 'swap', label: T.swap, run: () => { viewSide = 1 - viewSide; tableRoot.rotation.y += Math.PI; } });
  }
  return out;
}

function act(response) {
  selected = null;
  after(game.perform(response));
}

function answer(picks) {
  selected = null;
  after(game.answer(picks));
}

function after(events) {
  for (const e of events) if (e.type === 'attack') showAttack(e);
  announce(events);
  dropFollowUp();
  if (game.rejected && game.prompt) say(T.prompt.notAccepted);
  // Two people on one device: turn the table to whoever chooses next.
  if (hotseat && game.waitingFor >= 0 && game.waitingFor !== viewSide) {
    viewSide = game.waitingFor;
    tableRoot.rotation.y += Math.PI;
    view = null;
  }
}

// Tells the player what the engine did without asking: the computer's moves and the choices
// answered with a default.
function announce(events) {
  if (game.stuck) { say(T.stuck); return; }
  if (game.ended) {
    const w = game.winner();
    if (game.surrendered >= 0) say(`${T.duelOver}: ${M.surrendered}`);
    else say(w === null ? T.duelOver : `${T.duelOver}: ${w === viewSide ? T.youWin : T.youLose}`);
    return;
  }
  const lines = [];
  for (const e of events) {
    if (e.type === 'bot') lines.push(`${T.opponent}: ${T.actions[e.kind] ?? e.kind} — ${cardText(e.code).name}`);
  }
  if (events.some(e => e.type === 'auto')) lines.push(T.autoChose);
  say(lines.slice(-2).join(' · '));
}

function buttons() {
  const out = [];
  if (mode === 'ar' && !arPlaced) return out;
  if (rules) out.push(...rulesButtons());
  else if (selected !== null) {
    const uid = selected, owner = game.card(uid).owner, at = game.locate(uid);
    const onField = ['mzone', 'szone', 'field', 'emz'].includes(at?.zone);
    if (at?.zone === 'hand') out.push({ id: 'set', label: T.set, on: setMode, run: () => { setMode = !setMode; } });
    if (onField || at?.zone === 'banished') out.push({ id: 'flip', label: T.flip, run: () => report(game.flip(uid)) });
    if (at?.zone === 'mzone' || at?.zone === 'emz') out.push({ id: 'position', label: T.position, run: () => report(game.changePosition(uid)) });
    if (at?.zone !== 'grave') out.push({ id: 'grave', label: T.toGrave, run: () => moveSelected({ player: owner, zone: 'grave' }) });
    if (at?.zone !== 'banished') out.push({ id: 'banish', label: T.banish, run: () => moveSelected({ player: owner, zone: 'banished' }) });
    if (at?.zone !== 'hand') out.push({ id: 'hand', label: T.toHand, run: () => moveSelected({ player: owner, zone: 'hand' }) });
    out.push({ id: 'deck', label: T.toDeck, run: () => moveSelected({ player: owner, zone: game.canMove(uid, { player: owner, zone: 'deck' }) ? 'extra' : 'deck' }, { faceUp: false }) });
    out.push({ id: 'cancel', label: T.cancel, run: () => { selected = null; } });
    out.forEach(b => { b.action = true; });
  } else if (!rules) {
    out.push({ id: 'draw', label: T.draw, run: () => report(game.draw(viewSide)) });
    out.push({ id: 'phase', label: T.phase, run: () => report(game.nextPhase()) });
    out.push({ id: 'swap', label: T.swap, run: () => { viewSide = 1 - viewSide; tableRoot.rotation.y += Math.PI; } });
    out.push({ id: 'lp-me', label: T.lpMe, run: () => report(game.changeLp(viewSide, -500)) });
    out.push({ id: 'lp-opp', label: T.lpOpp, run: () => report(game.changeLp(1 - viewSide, -500)) });
    out.push({ id: 'lp-up', label: T.lpUp, run: () => report(game.changeLp(viewSide, 500)) });
  }
  if (rules && !online && game.ended && currentSetup) {
    out.push({ id: 'result', label: currentSetup.story !== null ? M.toStory : M.toMenu, action: true, run: finishDuel });
    if (currentSetup.story === null) out.push({ id: 'again', label: M.again, run: () => { exitImmersive(); menu.again(); } });
  } else if (rules && !online && game.ended) out.push({ id: 'again', label: T.newDuel, action: true, run: () => location.reload() });
  if (rules && !online && !game.ended && currentSetup && selected === null && !promptView()) out.push({ id: 'menu', label: M.menu, run: leaveDuel });
  if (phoneVR && selected === null && !promptView()) out.push({ id: 'recenter', label: T.recenter, run: () => phoneVR.tracker.recenter() });
  if (selected === null && !promptView()) out.push({ id: 'sound', label: sound.muted ? T.soundOff : T.soundOn, on: !sound.muted, run: () => sound.setMuted(!sound.muted) });
  if (mode !== 'desktop' && selected === null && !promptView()) {
    const on = monsterChoice === '3d';
    out.push({ id: 'monsters', label: on ? T.monsters3d : T.monstersCards, on, run: () => chooseMonsters(on ? 'cards' : '3d') });
  }
  if (mode === 'ar' && native?.active) out.push({ id: 'exit-ar', label: T.exitAR, run: leaveNativeAR });
  if (phoneVR) out.push({ id: 'exit-vr', label: T.exitVR, run: leavePhoneVR });
  if (mode === 'ar') {
    out.push({ id: 'replace', label: T.replace, run: () => { arPlaced = false; tableRoot.visible = false; dropAnchor(); } });
    out.push({ id: 'smaller', label: T.smaller, run: () => tableRoot.scale.multiplyScalar(0.8) });
    out.push({ id: 'bigger', label: T.bigger, run: () => tableRoot.scale.multiplyScalar(1.25) });
  }
  return out;
}

function press(button) {
  if (button.disabled) return;
  button.run();
  refresh();
}

function statusText() {
  if (online) {
    const l = game.lobby;
    if (l.stage !== 'duel') {
      if (l.stage === 'connecting' || l.stage === 'joining') return T.online.connecting;
      return l.opponent === null ? T.online.waitingOpponent : `${T.online.opponent}: ${l.opponent}`;
    }
  }
  const s0 = game.side(viewSide), s1 = game.side(1 - viewSide);
  const phase = T.phases[game.phase] ?? PHASES[game.phase];
  const turn = online ? (game.turnPlayer === 0 ? T.online.yourTurn : T.online.theirTurn) : `${T.player} ${game.turnPlayer + 1}`;
  return `${T.turn} ${game.turn} · ${turn} · ${phase} — LP ${s0.lp} / ${s1.lp}`;
}

function refresh() {
  if (!game) {
    statusEl.textContent = online ? T.online.title : '';
    buttonsEl.replaceChildren();
    return;
  }
  layoutCards();
  statusEl.textContent = mode === 'ar' && !arPlaced ? T.place : statusText();
  const v = promptView();
  promptEl.textContent = v ? v.title() : '';
  promptEl.hidden = !v || (mode === 'ar' && !arPlaced);
  buttonsEl.replaceChildren(...buttons().map(b => {
    const el = document.createElement('button');
    el.textContent = b.label;
    if (b.action) el.classList.add('action');
    if (b.on) el.classList.add('on');
    if (b.disabled) el.disabled = true;
    el.addEventListener('click', e => { e.stopPropagation(); press(b); });
    return el;
  }));
  if (selected !== null) {
    const c = cardText(game.card(selected).code);
    const stats = isMonster(c) ? ` — ATK ${c.atk < 0 ? '?' : c.atk} / DEF ${c.def < 0 ? '?' : c.def}` : '';
    infoEl.innerHTML = '';
    const b = document.createElement('b');
    b.textContent = c.name;
    infoEl.append(b, document.createTextNode(stats), document.createElement('br'), document.createTextNode(c.desc));
    infoEl.hidden = false;
  } else infoEl.hidden = true;
  drawPanel();
}

// VR panel: the same buttons drawn on a canvas floating behind the far edge of the table.
const PANEL_W = 0.56, PANEL_H = 0.3, PANEL_PX = 1000;
const panelCanvas = document.createElement('canvas');
panelCanvas.width = PANEL_PX;
panelCanvas.height = Math.round(PANEL_PX * PANEL_H / PANEL_W);
const panelTex = new THREE.CanvasTexture(panelCanvas);
panelTex.colorSpace = THREE.SRGBColorSpace;
const panel = new THREE.Mesh(new THREE.PlaneGeometry(PANEL_W, PANEL_H), new THREE.MeshBasicMaterial({ map: panelTex, transparent: true }));
panel.visible = false;
scene.add(panel);
let panelButtons = [];
let panelPage = 0;
const PANEL_SLOTS = 15;

function drawPanel() {
  if (!panel.visible || !game) return;
  const ctx = panelCanvas.getContext('2d');
  const W = panelCanvas.width, H = panelCanvas.height;
  ctx.clearRect(0, 0, W, H);
  ctx.fillStyle = 'rgba(10,12,20,.82)';
  ctx.beginPath(); ctx.roundRect(0, 0, W, H, 28); ctx.fill();
  ctx.fillStyle = '#fff';
  ctx.font = 'bold 30px sans-serif';
  ctx.textBaseline = 'top';
  ctx.fillText(statusText(), 28, 22);
  ctx.font = '26px sans-serif';
  let line2 = messageEl.hidden ? '' : messageEl.textContent;
  const v = promptView();
  if (!line2 && v) line2 = v.title();
  if (!line2 && selected !== null) {
    const c = cardText(game.card(selected).code);
    line2 = isMonster(c) ? `${c.name} — ATK ${c.atk} / DEF ${c.def}` : c.name;
  }
  panelButtons = [];
  let list = buttons();
  // Long lists (cards to choose from, card names) go page by page.
  if (list.length > PANEL_SLOTS) {
    const per = PANEL_SLOTS - 2;
    const pages = Math.ceil(list.length / per);
    panelPage = Math.min(panelPage, pages - 1);
    const pageList = list.slice(panelPage * per, panelPage * per + per);
    if (panelPage > 0) pageList.push({ id: 'back', label: T.prompt.back, run: () => { panelPage--; } });
    if (panelPage < pages - 1) pageList.push({ id: 'more', label: `${T.prompt.more} (${panelPage + 1}/${pages})`, run: () => { panelPage++; } });
    list = pageList;
  }
  const font = size => `bold ${size}px sans-serif`;
  const measure = (text, size) => { ctx.font = font(size); return ctx.measureText(text).width; };
  const at = layoutPanel({ title: line2, labels: list.map(b => b.label), width: W, height: H, measure });
  ctx.fillStyle = messageEl.hidden ? '#ffd34d' : '#ff8080';
  ctx.font = `${at.title.size}px sans-serif`;
  at.title.lines.forEach((l, n) => ctx.fillText(l, at.title.x, at.title.y + n * at.title.size * 1.2));
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  list.forEach((b, i) => {
    const { x, y, w, h, size, lines } = at.buttons[i];
    ctx.fillStyle = b.disabled ? '#1c1f28' : b.on ? '#c98a1b' : b.action ? '#2d5fb8' : '#2c3140';
    ctx.beginPath(); ctx.roundRect(x, y, w, h, 14); ctx.fill();
    ctx.font = font(size);
    ctx.fillStyle = b.disabled ? '#777' : '#fff';
    lines.forEach((l, n) => ctx.fillText(l, x + w / 2, y + h / 2 + (n - (lines.length - 1) / 2) * size * 1.2));
    panelButtons.push({ ...b, x: x / W, y: y / H, w: w / W, h: h / H });
  });
  ctx.textAlign = 'left';
  ctx.textBaseline = 'top';
  panelTex.needsUpdate = true;
}

function pressPanel(uv) {
  const x = uv.x, y = 1 - uv.y;
  const b = panelButtons.find(b => x >= b.x && x <= b.x + b.w && y >= b.y && y <= b.y + b.h);
  if (b) press(b);
}

// ---------- picking ----------
const raycaster = new THREE.Raycaster();
// A tap on a 3D monster is a tap on its card, unless a choice is open that the card is no answer
// to: then the monster lets the tap through to what is behind it.
function monsterTargets() {
  if (!monstersOn()) return [];
  const v = promptView();
  const can = v ? v.marks().can : null;
  return monsters.targets().filter(b => !can || can.has(b.userData.uid));
}
function pick() {
  const targets = [...cardMeshes.values(), ...zoneTargets, ...monsterTargets()];
  if (panel.visible) targets.push(panel);
  const hits = raycaster.intersectObjects(targets, false);
  return hits.find(h => h.object !== highlight);
}

function handleHit(hit) {
  if (!hit) return;
  if (hit.object === panel) { pressPanel(hit.uv); return; }
  const uid = hit.object.userData.uid;
  const at = uid !== undefined ? game.locate(uid) : hit.object.userData.zone;
  if (uid !== undefined && uid === selected) { selected = null; refresh(); return; }

  if (rules) {
    // A choice is open: taps on the cards and zones it offers answer it.
    const v = promptView();
    if (v) {
      let r = null;
      if (v.p.kind === 'place') r = v.tapZone(uid !== undefined ? at : hit.object.userData.zone);
      else if (uid !== undefined && v.marks().can.has(uid)) r = v.tapCard(uid);
      else if (uid === undefined) return;
      if (r) answer(r.picks);
      if (r || v.p.kind === 'place' || v.marks().can.has(uid)) { refresh(); return; }
    }
    // The engine moves the cards; tapping one only selects it to show its actions and text.
    if (uid === undefined) return;
    if (at.zone === 'hand' && at.player !== viewSide) return;
    if (at.zone === 'deck') return;
    if (PILE_ZONES.has(at.zone)) {
      const pile = game.side(at.player)[at.zone];
      selected = pile[pile.length - 1];
    } else selected = uid;
    refresh();
    return;
  }

  if (selected !== null) {
    // A card or zone was chosen as the destination.
    const to = at.zone === 'hand' ? { player: at.player, zone: 'hand' } : { player: at.player, zone: at.zone, index: at.index };
    const single = !PILE_ZONES.has(to.zone) && to.zone !== 'hand';
    const occupiedBy = uid !== undefined && single ? uid : null;
    const bothInHand = to.zone === 'hand' && game.locate(selected)?.zone === 'hand';
    if (uid !== undefined && (bothInHand || (occupiedBy !== null && game.canMove(selected, to) === 'occupied'))) {
      selected = uid; // tapping another card in the hand or on the field selects it instead
    } else {
      const c = game.data(selected);
      const fromHand = game.locate(selected)?.zone === 'hand';
      const opts = {};
      if (fromHand && setMode) { opts.faceUp = false; opts.defense = isMonster(c); }
      if (fromHand && !setMode && isTrap(c)) opts.faceUp = false;
      moveSelected(to, opts);
      setMode = false;
    }
    refresh();
    return;
  }

  if (uid === undefined) return;
  if (at.zone === 'deck') { if (at.player === viewSide) report(game.draw(viewSide)); refresh(); return; }
  if (at.zone === 'hand' && at.player !== viewSide) return; // the opponent's hand stays hidden
  if (PILE_ZONES.has(at.zone)) {
    const pile = game.side(at.player)[at.zone];
    selected = pile[pile.length - 1];
  } else selected = uid;
  setMode = false;
  refresh();
}

// ---------- dragging a card onto a zone ----------
// Mouse, finger, controller trigger or hand pinch: press on one of your cards, move it, let go
// over a zone or a card. In a rules duel that summons, sets, activates or attacks (fx.js
// dropIntent), and answers the engine's follow-up "which zone" or "which target" from where
// the card was dropped. On the free table it moves the card there.
let pendingDrop = null;
const tablePlane = new THREE.Plane();
const planeHit = new THREE.Vector3();

function canDrag(uid) {
  if (uid === undefined || !game || (mode === 'ar' && !arPlaced)) return false;
  const at = game.locate(uid);
  if (!at || at.zone === 'deck' || PILE_ZONES.has(at.zone)) return false;
  const owner = at.zone === 'emz' ? game.card(uid).owner : at.player;
  if (owner !== viewSide) return false;
  if (rules) return !game.prompt && game.cardActions(uid).length > 0;
  return true;
}

function startDrag(hit) {
  const uid = hit?.object.userData.uid;
  if (!canDrag(uid)) return null;
  const m = cardMeshes.get(uid);
  return { uid, mesh: m, moved: false, start: hit.point.clone() };
}

// Keeps the dragged card under the ray, a little above the mat.
function followRay(drag) {
  tableRoot.updateMatrixWorld();
  const up = new THREE.Vector3(0, 1, 0).applyQuaternion(tableRoot.getWorldQuaternion(new THREE.Quaternion()));
  const origin = new THREE.Vector3(0, CARD_T, 0).applyMatrix4(tableRoot.matrixWorld);
  tablePlane.setFromNormalAndCoplanarPoint(up, origin);
  if (!raycaster.ray.intersectPlane(tablePlane, planeHit)) return;
  if (!drag.moved && planeHit.distanceTo(drag.start) < 0.02 * tableRoot.scale.x) return;
  drag.moved = true;
  drag.mesh.userData.dragging = true;
  const local = tableRoot.worldToLocal(planeHit.clone());
  drag.mesh.position.set(local.x, 0.03, local.z);
}

function pickBelow(drag) {
  // The other side's monsters can be attacked by dropping a card on them; your own don't get in the way.
  const theirs = monsterTargets().filter(b => { const at = game.locate(b.userData.uid); return (at?.zone === 'emz' ? game.card(b.userData.uid).owner : at?.player) !== viewSide; });
  const targets = [...cardMeshes.values(), ...zoneTargets, ...theirs].filter(o => o !== drag.mesh);
  return raycaster.intersectObjects(targets, false).find(h => h.object !== highlight);
}

function endDrag(drag, hit) {
  drag.mesh.userData.dragging = false;
  if (!drag.moved) return false;
  if (hit && hit.object !== panel) dropOn(drag.uid, hit);
  refresh();
  return true;
}

function dropOn(uid, hit) {
  const toUid = hit.object.userData.uid;
  const to = toUid !== undefined ? { ...game.locate(toUid), uid: toUid } : { ...hit.object.userData.zone };
  if (toUid !== undefined && to.zone === 'emz') to.player = game.card(toUid).owner;
  if (!rules) {
    selected = uid;
    handleHit(hit);
    selected = null;
    return;
  }
  const intent = dropIntent(game.cardActions(uid), to, viewSide, { setFirst: setMode });
  if (!intent) { say(T.dropNo); return; }
  setMode = false;
  pendingDrop = intent;
  act(intent.action.response);
}

// Answers the engine's next question from the drop, once, if it is the one the drop meant.
function dropFollowUp() {
  if (!pendingDrop || !game) return;
  if (!game.prompt) { if (game.waitingFor < 0 || game.ended) return; pendingDrop = null; return; }
  const picks = dropAnswer(game.prompt, pendingDrop);
  pendingDrop = null;
  if (picks) answer(picks);
}

// Desktop and phone screen: a click that did not drag the camera, or a card dragged.
let downAt = null, mouseDrag = null;
const SCREEN_CENTRE = new THREE.Vector2(0, 0);
function pointerRay(e) {
  raycaster.setFromCamera(new THREE.Vector2((e.clientX / innerWidth) * 2 - 1, -(e.clientY / innerHeight) * 2 + 1), camera);
}
// Capture phase, so a press on a card stops the camera from turning before OrbitControls sees it.
// Browsers let a page make sound only after a tap or click.
addEventListener('pointerdown', () => sound.unlock(), { capture: true });
renderer.domElement.addEventListener('pointerdown', e => {
  downAt = [e.clientX, e.clientY];
  mouseDrag = null;
  if (renderer.xr.isPresenting || phoneVR || !game) return;
  pointerRay(e);
  mouseDrag = startDrag(pick());
  if (mouseDrag) controls.enabled = false;
}, { capture: true });
renderer.domElement.addEventListener('pointermove', e => {
  if (!mouseDrag) return;
  pointerRay(e);
  followRay(mouseDrag);
});
renderer.domElement.addEventListener('pointerup', e => {
  const drag = mouseDrag;
  mouseDrag = null;
  if (drag) controls.enabled = true;
  // Phone VR: a tap anywhere (or the headset's button) picks what the ring in the middle points at.
  if (phoneVR) { if (game) { raycaster.setFromCamera(SCREEN_CENTRE, camera); handleHit(pick()); } return; }
  if (renderer.xr.isPresenting || !downAt || !game) return;
  if (mode === 'ar' && !arPlaced) { if (Math.hypot(e.clientX - downAt[0], e.clientY - downAt[1]) <= 6) placeTable(); return; }
  pointerRay(e);
  if (drag && endDrag(drag, pickBelow(drag))) return;
  if (Math.hypot(e.clientX - downAt[0], e.clientY - downAt[1]) > 6) return;
  handleHit(pick());
});

// XR: controllers, hands (pinch) and phone screen taps all arrive as "select" on a controller.
const rayLine = new THREE.Line(new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(), new THREE.Vector3(0, 0, -1)]), new THREE.LineBasicMaterial({ color: 0xffd34d }));
rayLine.scale.z = 2;
const tmpMatrix = new THREE.Matrix4();
const dragControllers = [];
const handFactory = new XRHandModelFactory();
for (let i = 0; i < 2; i++) {
  const controller = renderer.xr.getController(i);
  scene.add(controller);
  const line = rayLine.clone();
  line.visible = false;
  controller.add(line);
  controller.userData.line = line;
  controller.addEventListener('selectstart', () => onSelectStart(controller));
  controller.addEventListener('selectend', () => onSelectEnd(controller));
  controller.addEventListener('select', () => onSelect(controller));
  dragControllers.push(controller);
  // Quest hand tracking: simple spheres on the finger joints, nothing to download.
  const hand = renderer.xr.getHand(i);
  hand.add(handFactory.createHandModel(hand, 'spheres'));
  scene.add(hand);
}

function controllerRay(controller) {
  tmpMatrix.identity().extractRotation(controller.matrixWorld);
  raycaster.ray.origin.setFromMatrixPosition(controller.matrixWorld);
  raycaster.ray.direction.set(0, 0, -1).applyMatrix4(tmpMatrix);
}

function onSelectStart(controller) {
  sound.unlock();
  controller.userData.drag = null;
  if (!game || (mode === 'ar' && !arPlaced)) return;
  controllerRay(controller);
  controller.userData.drag = startDrag(pick());
}

function dragAlongRay(controller) {
  controllerRay(controller);
  followRay(controller.userData.drag);
}

// WebXR sends "select" before "selectend": a real drag ends in "select" and makes no tap.
function onSelectEnd(controller) {
  const drag = controller.userData.drag;
  controller.userData.drag = null;
  if (drag) drag.mesh.userData.dragging = false; // let go without a select (hand lost)
}

function onSelect(controller) {
  if (!game) return;
  const drag = controller.userData.drag;
  controller.userData.drag = null;
  if (drag) {
    controllerRay(controller);
    if (endDrag(drag, pickBelow(drag))) return;
  }
  if (mode === 'ar' && !arPlaced) { placeTable(); return; }
  controllerRay(controller);
  handleHit(pick());
}

// ---------- AR: find a real table and put the mat on it ----------
const reticle = new THREE.Mesh(new THREE.RingGeometry(0.06, 0.075, 40).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ color: 0xffd34d }));
reticle.matrixAutoUpdate = false;
reticle.visible = false;
scene.add(reticle);
let hitTestSource = null;
let lastHit = null, tableAnchor = null;
function dropAnchor() {
  try { tableAnchor?.delete(); } catch { /* already gone */ }
  tableAnchor = null;
}

function placeTable() {
  if (!reticle.visible) return;
  const pos = new THREE.Vector3().setFromMatrixPosition(reticle.matrix);
  (renderer.xr.isPresenting ? renderer.xr.getCamera() : camera).getWorldPosition(camWorld);
  tableRoot.position.copy(pos);
  // Player 0's side (+z) faces the phone.
  tableRoot.rotation.set(0, Math.atan2(camWorld.x - pos.x, camWorld.z - pos.z) + viewSide * Math.PI, 0);
  tableRoot.visible = true;
  arPlaced = true;
  reticle.visible = false;
  dropAnchor();
  if (native?.active) native.place(reticle.matrix.elements);
  else if (lastHit?.createAnchor) {
    lastHit.createAnchor().then(a => {
      if (arPlaced && !tableAnchor) tableAnchor = a; else a.delete();
    }).catch(() => { /* no anchors here: the mat stays where it was put */ });
  }
  if (arPanel) {
    const far = new THREE.Vector3(0, 0.3, -mat.depth / 2 - 0.08).applyMatrix4(tableRoot.matrixWorld.compose(tableRoot.position, tableRoot.quaternion, tableRoot.scale));
    showPanel(far);
    panel.lookAt(camWorld);
  }
  refresh();
}

// ---------- entering VR / AR ----------
const vrButton = document.getElementById('enter-vr');
const arButton = document.getElementById('enter-ar');
const noXr = document.getElementById('no-xr');
vrButton.textContent = T.enterVR;
arButton.textContent = T.enterAR;

async function setupXrButtons() {
  const xr = navigator.xr;
  if (native) {
    // The game app has neither; the VR app splits the phone's screen; the AR app opens the camera.
    vrButton.hidden = native.app !== 'vr';
    arButton.hidden = !native.ar;
    if (native.app === 'ar' && !native.ar) { noXr.textContent = T.noXR; noXr.hidden = false; setTimeout(() => { noXr.hidden = true; }, 4000); }
    return;
  }
  const [vr, ar] = xr ? await Promise.all([
    xr.isSessionSupported('immersive-vr').catch(() => false),
    xr.isSessionSupported('immersive-ar').catch(() => false),
  ]) : [false, false];
  vrButton.hidden = !vr;
  arButton.hidden = !ar;
  if (!vr && !ar) {
    noXr.textContent = T.noXR;
    noXr.hidden = false;
    setTimeout(() => { noXr.hidden = true; }, 4000);
  }
}

// Stops taps on the HTML buttons from also counting as taps on the 3D scene in AR.
hud.addEventListener('beforexrselect', e => e.preventDefault());

vrButton.addEventListener('click', () => (native?.app === 'vr' ? enterPhoneVR() : enterVR()).catch(err => say(String(err.message ?? err))));
arButton.addEventListener('click', () => (native ? enterNativeAR() : enterAR()).catch(err => say(String(err.message ?? err))));

function showPanel(position) {
  panel.visible = true;
  panel.position.copy(position);
  for (let i = 0; i < 2; i++) renderer.xr.getController(i).userData.line.visible = true;
}

async function enterVR() {
  const session = await navigator.xr.requestSession('immersive-vr', { optionalFeatures: ['local-floor', 'hand-tracking'] });
  renderer.xr.setReferenceSpaceType('local-floor');
  await renderer.xr.setSession(session);
  mode = 'vr';
  ensureDuelists();
  ensureMonsters();
  startSession(session);
  showPanel(new THREE.Vector3(0, TABLE_HEIGHT + 0.32, TABLE_Z - mat.depth / 2 - 0.08));
  panel.lookAt(0, 1.3, 0);
  refresh();
}

async function enterAR() {
  const session = await navigator.xr.requestSession('immersive-ar', {
    requiredFeatures: ['hit-test'],
    optionalFeatures: ['dom-overlay', 'anchors'],
    domOverlay: { root: hud },
  });
  renderer.xr.setReferenceSpaceType('local');
  await renderer.xr.setSession(session);
  mode = 'ar';
  ensureMonsters();
  arPlaced = false;
  startSession(session);
  scene.background = null;
  room.visible = false;
  slab.visible = false;
  tableRoot.visible = false;
  tableRoot.scale.setScalar(1);
  const viewer = await session.requestReferenceSpace('viewer');
  hitTestSource = await session.requestHitTestSource({ space: viewer });
  // Headsets (Quest passthrough) have no HTML overlay: use the floating panel there instead.
  if (!session.domOverlayState) arPanel = true;
  refresh();
}
let arPanel = false;

function startSession(session) {
  document.getElementById('start').hidden = true;
  document.getElementById('offline').style.visibility = 'hidden';
  controls.enabled = false;
  session.addEventListener('end', backToDesktop);
}

// Back to the room after VR, AR or the iPhone app's camera.
function backToDesktop() {
  mode = 'desktop';
  hitTestSource = null;
  dropAnchor();
  lastHit = null;
  arPanel = false;
  arPlaced = false;
  panel.visible = false;
  for (let i = 0; i < 2; i++) renderer.xr.getController(i).userData.line.visible = false;
  scene.background = roomBackground;
  room.visible = true;
  slab.visible = true;
  reticle.visible = false;
  tableRoot.visible = true;
  tableRoot.scale.setScalar(1);
  tableRoot.position.set(0, TABLE_HEIGHT, TABLE_Z);
  tableRoot.rotation.set(0, viewSide * Math.PI, 0);
  controls.enabled = true;
  document.getElementById('start').hidden = false;
  document.getElementById('offline').style.visibility = '';
  document.body.classList.remove('native-ar');
  camera.matrixAutoUpdate = true;
  camera.position.set(0, 1.28, 0.2);
  camera.aspect = innerWidth / innerHeight;
  camera.updateProjectionMatrix();
  controls.update();
  refresh();
}

// iPhone app: the app opens the camera and ARKit; the page turns see-through over it.
async function enterNativeAR() {
  native.start();
  mode = 'ar';
  ensureMonsters();
  arPlaced = false;
  document.getElementById('start').hidden = true;
  document.getElementById('offline').style.visibility = 'hidden';
  document.body.classList.add('native-ar');
  controls.enabled = false;
  camera.matrixAutoUpdate = false;
  scene.background = null;
  room.visible = false;
  slab.visible = false;
  tableRoot.visible = false;
  tableRoot.scale.setScalar(1);
  refresh();
}

function leaveNativeAR() {
  native.stop();
  backToDesktop();
}

// Puts the page's camera where the phone is and shows where the mat would go.
function followNativeFrame() {
  const f = native.frame;
  if (!f) { reticle.visible = false; return; }
  camera.matrix.fromArray(f.camera);
  camera.matrix.decompose(camera.position, camera.quaternion, camera.scale);
  camera.matrixWorldNeedsUpdate = true;
  camera.projectionMatrix.fromArray(f.projection);
  camera.projectionMatrixInverse.copy(camera.projectionMatrix).invert();
  if (!arPlaced) {
    reticle.visible = !!f.hit;
    if (f.hit) reticle.matrix.fromArray(f.hit);
  } else if (f.anchor) {
    tableRoot.position.set(f.anchor[12], f.anchor[13], f.anchor[14]);
  }
}

// ---------- phone VR (the VR app on a phone in a headset) ----------
// The screen is split into one picture per eye, the view follows the head (phonevr.js), the
// buttons are on the floating panel as in VR, and the ring in the middle is the pointer.
const pointer = new THREE.Mesh(
  new THREE.RingGeometry(0.004, 0.0065, 32),
  new THREE.MeshBasicMaterial({ color: 0xffd34d, depthTest: false, transparent: true }),
);
pointer.position.set(0, 0, -0.5);
pointer.renderOrder = 10;
pointer.visible = false;
camera.add(pointer);
scene.add(camera);

async function enterPhoneVR() {
  const tracker = new HeadTracker(window);
  try { await tracker.start(); } catch { say(T.noMotion); return; }
  const stereo = new StereoEffect(renderer);
  stereo.setSize(innerWidth, innerHeight);
  phoneVR = { tracker, stereo };
  mode = 'vr';
  ensureDuelists();
  ensureMonsters();
  selected = null;
  document.getElementById('start').hidden = true;
  document.getElementById('offline').style.visibility = 'hidden';
  document.body.classList.add('phone-vr');
  controls.enabled = false;
  camera.position.set(0, 1.25, 0.12);
  pointer.visible = true;
  panel.visible = true;
  panel.position.set(0, TABLE_HEIGHT + 0.32, TABLE_Z - mat.depth / 2 - 0.08);
  panel.lookAt(camera.position);
  setTimeout(() => { if (phoneVR?.tracker === tracker && !tracker.readings) say(T.noMotion); }, 2500);
  refresh();
}

function leavePhoneVR() {
  if (!phoneVR) return;
  phoneVR.tracker.stop();
  phoneVR = null;
  pointer.visible = false;
  document.body.classList.remove('phone-vr');
  renderer.setScissorTest(false);
  renderer.setViewport(0, 0, innerWidth, innerHeight);
  backToDesktop();
}

// The phone's Back button leaves VR or the camera before it closes the app.
if (native) {
  native.onBack = () => {
    if (phoneVR) { leavePhoneVR(); return true; }
    if (mode === 'ar' && native.active) { leaveNativeAR(); return true; }
    // Then a menu screen goes back to the main menu, and a duel asks before it ends.
    if (menu?.visible && menu.screen !== 'main') { menu.show('main'); return true; }
    if (menu && !menu.visible && game && currentSetup) {
      if (game.ended) finishDuel(); else leaveDuel();
      return true;
    }
    return false;
  };
}

// ---------- loop ----------
addEventListener('resize', () => {
  camera.aspect = innerWidth / innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(innerWidth, innerHeight);
  phoneVR?.stereo.setSize(innerWidth, innerHeight);
});

let last = performance.now();
renderer.setAnimationLoop((time, frame) => {
  const dt = Math.min(0.1, (time - last) / 1000);
  last = time;
  const k = 1 - Math.exp(-dt * 12);
  stepEffects(dt, k);
  if (native?.active) followNativeFrame();
  for (const c of dragControllers) if (c.userData.drag) dragAlongRay(c);
  if (frame && hitTestSource && !arPlaced) {
    // Only level surfaces (a table top or the floor) take the mat, not walls.
    const results = frame.getHitTestResults(hitTestSource);
    lastHit = null;
    for (const r of results) {
      const pose = r.getPose(renderer.xr.getReferenceSpace());
      if (!pose) continue;
      reticle.matrix.fromArray(pose.transform.matrix);
      if (reticle.matrix.elements[5] > 0.9) { lastHit = r; break; }
    }
    reticle.visible = !!lastHit;
  }
  if (frame && tableAnchor && arPlaced && frame.trackedAnchors?.has(tableAnchor)) {
    // The anchor keeps the mat where it was put while the phone learns the room better.
    const pose = frame.getPose(tableAnchor.anchorSpace, renderer.xr.getReferenceSpace());
    if (pose) tableRoot.position.set(pose.transform.position.x, pose.transform.position.y, pose.transform.position.z);
  }
  if (phoneVR) camera.quaternion.copy(phoneVR.tracker.quaternion);
  faceFiguresToCamera();
  showDuelists();
  duelists?.update(dt);
  if (monstersOn() && tableRoot.visible) monsters.update(dt, renderer.xr.isPresenting ? renderer.xr.getCamera() : camera);
  if (phoneVR) phoneVR.stereo.render(scene, camera);
  else renderer.render(scene, camera);
});

// ---------- start ----------
let library = null, core = null, story = null, menu = null, currentSetup = null, readySent = false;

function sendReady() {
  if (readySent || !game) return;
  readySent = true;
  native?.ready({ rules, cards: cardInfo.size, placed: game.placements().length });
}

// Leaves VR, the camera or a headset session, so the menu (HTML) can be seen.
function exitImmersive() {
  if (phoneVR) leavePhoneVR();
  if (mode === 'ar' && native?.active) leaveNativeAR();
  const session = renderer.xr.getSession?.();
  if (session) session.end().catch(() => {});
}

// Takes every card of the last duel off the table.
function clearTable() {
  for (const m of cardMeshes.values()) tableRoot.remove(m);
  cardMeshes.clear();
  monsters?.clear();
  selected = null;
  setMode = false;
  view = null;
  if (viewSide !== 0) { tableRoot.rotation.y += Math.PI; viewSide = 0; }
}

function endCurrentDuel() {
  if (game?.duel) game.duel.end();
  game?.opponent?.free();
  game = null;
  rules = false;
  currentSetup = null;
  clearTable();
  refresh();
}

// A duel from the menu: setup = { decks: [yours, theirs], level, story (chapter index or null) }.
async function startDuel(setup) {
  if (!core) throw new Error(T.noRules);
  await library.prepareDuel(setup.decks);
  endCurrentDuel();
  const seed = (Date.now() ^ (Math.random() * 0x7fffffff)) >>> 0;
  const decks = setup.decks.map(d => ({ main: d.main, extra: d.extra ?? [] }));
  const opponent = core.newOpponent(setup.level, seed ^ 0x9e3779b9);
  game = new RulesGame(core, decks, cardInfo, { seed, bot: true, opponent });
  rules = true;
  currentSetup = setup;
  pickArena();
  addFigures(setup.story !== null ? 1000 + setup.story : (seed % 9973) + 2);
  announce(game.events);
  refresh();
  sendReady();
}

// The duel is over and the player looked at the table: the result in the menu.
function finishDuel() {
  if (!game || !currentSetup) return;
  exitImmersive();
  const setup = currentSetup;
  const w = game.winner();
  const text = game.surrendered >= 0 ? `${T.duelOver}: ${M.surrendered}` : (w === null ? T.duelOver : `${T.duelOver}: ${w === 0 ? T.youWin : T.youLose}`);
  menu.finished(setup, w === 0, text);
}

// The Menu button during a duel: ask, then end it.
function leaveDuel() {
  exitImmersive();
  menu.confirmLeave(() => { endCurrentDuel(); menu.show('main'); }, () => menu.hide());
}

async function main() {
  const fetchJson = async path => {
    const r = await fetch(`data/${path}`);
    if (!r.ok) throw new Error(`data/${path}: ${r.status}`);
    return r.json();
  };
  const data = await fetchJson('game.json');
  systemStrings = data.strings ?? {};
  const [catalog, coreData, bundled] = await Promise.all([
    fetchJson('cards.json').catch(() => null),
    freeTable || online ? null : fetchJson('core.json').catch(() => null),
    fetchJson('decks.json').catch(() => ({ folders: [], decks: [] })),
  ]);
  library = new CardLibrary(data, catalog, coreData ?? { cards: {}, scripts: {} }, fetchJson);
  library.game.bundled = bundled;
  cardInfo = library.info;
  story = openStory(data.story, lang);
  const decks = data.decks.slice(0, 2);
  const seed = Number(params.get('seed')) || Date.now();
  if (online) {
    setupOnline(decks);
    refresh();
    setupXrButtons();
    addFigures();
    return;
  }
  if (!freeTable && coreData) {
    try {
      const url = new URL('core/ocgcore.mjs', location.href).href;
      const { default: createOcgcore } = await import(/* @vite-ignore */ url);
      core = await loadCore(createOcgcore, library.core);
    } catch (err) {
      console.error(err);
      core = null;
    }
  }
  if (core && !hotseat) {
    // The menu; the first duel starts from it.
    menu = createMenu({
      root: menuEl, M, lang, library, storage: localStorage, story, parts: await loadParts, avatarBase: 'avatar/',
      sys: id => systemStrings[lang]?.[id] ?? systemStrings.en?.[id] ?? `#${id}`,
      onDuel: startDuel, onLook: () => addFigures(), onArena: arenas ? pickArena : null, say,
      onMonsters: native?.app === 'game' ? null : () => { monsterChoice = readMonsters(localStorage); refresh(); },
    });
    menu.show('main');
    document.body.dataset.menu = 'ready';
    refresh();
    setupXrButtons();
    addFigures();
    return;
  }
  if (core) {
    game = new RulesGame(core, decks, cardInfo, { seed, bot: !hotseat, opponent: hotseat ? null : core.newOpponent(1, seed) });
    rules = true;
  }
  if (!game) {
    game = new Sandbox(decks, cardInfo, seed);
    game.onChange(() => {});
    if (!freeTable) say(T.noRules);
  }
  refresh();
  setupXrButtons();
  addFigures();
  sendReady();
}
// ?inspect: a handle on the running page for the browser test (test/browser/).
if (params.has('inspect')) {
  window.ygo = {
    get game() { return game; }, get monsters() { return monsters; }, get core() { return core; }, get cards() { return cardInfo; },
    leans: uid => !!cardMeshes.get(uid)?.userData.lunge,
    camera, tableRoot, renderer, act, answer, defaultPicks, refresh, startDuel, showAttack,
    table(decks) { endCurrentDuel(); menu?.hide(); game = new Sandbox(decks, cardInfo, 1); refresh(); return game; },
  };
}
const menuEl = document.getElementById('menu');
main().catch(err => { say(String(err)); native?.ready({ rules: false, error: String(err) }); });

// ---------- online duel ----------
function setupOnline(decks) {
  const form = document.getElementById('online');
  const O = T.online;
  form.querySelector('h2').textContent = O.title;
  const field = (name, label, value) => {
    const input = form.elements[name];
    input.closest('label').firstChild.textContent = label;
    if (value !== undefined) input.value = value;
    return input;
  };
  const server = field('server', O.server, params.get('server') ?? localStorage.getItem('ygo-server') ?? `${location.hostname || 'localhost'}:7911`);
  const name = field('name', O.name, params.get('name') ?? localStorage.getItem('ygo-name') ?? '');
  const password = field('password', O.password);
  const deckSelect = field('deck', O.deck);
  const file = form.elements.ydk;
  deckSelect.replaceChildren(...decks.map((d, i) => new Option(d.name ?? `${O.deck} ${i + 1}`, String(i))), new Option(O.fromFile, 'file'));
  deckSelect.onchange = () => { file.hidden = deckSelect.value !== 'file'; };
  file.hidden = true;
  form.querySelector('button').textContent = O.join;
  form.hidden = false;
  form.onsubmit = async e => {
    e.preventDefault();
    let deck = decks[Number(deckSelect.value)];
    if (deckSelect.value === 'file') {
      if (!file.files[0]) { say(O.pickFile); return; }
      deck = parseYdk(await file.files[0].text());
      if (!deck.main.length) { say(O.badFile); return; }
    }
    const who = name.value.trim() || 'Duelist';
    localStorage.setItem('ygo-server', server.value.trim());
    localStorage.setItem('ygo-name', who);
    form.hidden = true;
    joinOnline(serverUrl(server.value, location.protocol === 'https:'), who, deck, password.value, () => { form.hidden = false; });
  };
}

// Joins the room on the server. back() shows the form again when the room turns the player
// away before the duel (full room, refused deck, no server).
function joinOnline(url, name, deck, password, back) {
  let conn = null;
  let ended = false;
  // The words on this deck's buttons and questions; until they are here a card's name stands in.
  library.prepareDuel([{ main: deck.main, extra: deck.extra ?? [] }]).catch(() => {});
  game = new RemoteGame(cardInfo, { name, deck: { main: deck.main, extra: deck.extra ?? [] }, password, send: b => conn?.send(b) });
  rules = true;
  game.listen(events => {
    view = null;
    const O = T.online;
    const lines = [];
    for (const e of events) {
      if (e.type === 'hands') lines.push(`${O.hands}: ${T.prompt.hands[e.mine - 1] ?? '?'} / ${T.prompt.hands[e.theirs - 1] ?? '?'}`);
      if (e.type === 'bot') lines.push(`${T.opponent}: ${T.actions[e.kind] ?? e.kind} — ${cardText(e.code).name}`);
      if (e.type === 'attack' && game) showAttack(e);
    }
    dropFollowUp();
    if (!game) return;
    if (game.lobby.error && (lines.length || game.ended || game.lobby.stage !== 'duel')) {
      const err = O.errors[game.lobby.error] ?? O.errors.other;
      say(game.lobby.error === 'deck' && game.lobby.errorCode ? `${err} (${game.lobby.errorCode})` : err);
      game.lobby.error = null;
      if (game.lobby.stage !== 'duel') {
        conn.close();
        game = null;
        rules = false;
        back();
      }
    } else if (game.ended && !ended) {
      ended = true;
      const w = game.winner();
      say(w === null ? T.duelOver : `${T.duelOver}: ${w === 0 ? T.youWin : T.youLose}`);
    } else if (game.rejected && game.prompt) say(T.prompt.notAccepted);
    else if (lines.length) say(lines.slice(-2).join(' · '));
    refresh();
  });
  conn = new Connection(url, {
    onOpen: () => game.start(),
    onPacket: (type, data) => game.receive(type, data),
    onClose: () => game.disconnected(),
  });
  refresh();
}

// ---------- offline package (built version only; the dev server has no service worker) ----------
const offlineEl = document.getElementById('offline');
const offlineText = offlineEl.querySelector('span');
const offlineAction = document.getElementById('offline-action');
const installButton = document.getElementById('install');
let offlineTimer = 0;
function showOffline(text, action) {
  clearTimeout(offlineTimer);
  offlineText.textContent = text;
  offlineText.hidden = !text;
  offlineAction.hidden = !action;
  offlineAction.onclick = action ?? null;
  offlineEl.hidden = !text && installButton.hidden;
  if (text && !action) offlineTimer = setTimeout(() => showOffline('', null), 6000);
}
offlineAction.textContent = T.offline.reload;
installButton.textContent = T.offline.install;
// The phone apps carry every file already; the service worker is for the web version.
if (import.meta.env.PROD && !native) {
  registerOffline({
    onReady: () => showOffline(T.offline.ready, null),
    onUpdate: apply => showOffline(T.offline.update, () => { offlineAction.disabled = true; apply(); }),
  });
  watchInstall(window, run => {
    installButton.hidden = !run;
    installButton.onclick = run ? async () => { await run(); installButton.hidden = true; showOffline('', null); } : null;
    offlineEl.hidden = offlineText.hidden && installButton.hidden;
  });
}
