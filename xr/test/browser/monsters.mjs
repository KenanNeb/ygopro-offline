// Opens the built page (dist/) in Chrome as the VR app and as the AR app and checks the 3D monsters
// there: they load, stand on their cards, attack, and a real duel sets them going. And the player's
// other choice, cards only: from the menu and from the button during a duel, kept for the next start.
//
//   npm run build && npm run test:browser
//
// CHROME: the browser to use (default google-chrome). PICTURES=1 prints each picture as a line
// "PICTURE <name> <base64 JPEG>", so it can be read from a CI log; PICTURE_DIR=<folder> saves them.
import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { extname, join, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';
import puppeteer from 'puppeteer-core';

const DIST = fileURLToPath(new URL('../../dist/', import.meta.url));
const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png', '.jpg': 'image/jpeg', '.glb': 'model/gltf-binary' };
const server = createServer((req, res) => {
  if (req.url === '/favicon.ico') { res.writeHead(204).end(); return; }
  const path = normalize(decodeURIComponent(new URL(req.url, 'http://x').pathname)).replace(/^([/\\]|\.\.)+/, '') || 'index.html';
  try {
    const body = readFileSync(join(DIST, path));
    res.writeHead(200, { 'content-type': MIME[extname(path)] ?? 'application/octet-stream' }).end(body);
  } catch { res.writeHead(404).end(); }
});
await new Promise(r => server.listen(0, '127.0.0.1', r));
const base = `http://127.0.0.1:${server.address().port}/`;

const browser = await puppeteer.launch({
  executablePath: process.env.CHROME ?? '/usr/bin/google-chrome', headless: true, protocolTimeout: 240000,
  args: ['--no-sandbox', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--mute-audio'],
});

async function open(app, query) {
  const page = await browser.newPage();
  await page.setViewport({ width: 1280, height: 640 });
  const errors = [], models = []; // models: the monster files the page asked for
  page.on('request', r => { if (r.url().endsWith('.glb') && r.url().includes('/monsters/')) models.push(r.url()); });
  page.on('pageerror', e => errors.push(String(e.stack ?? e)));
  page.on('console', m => { if (/monster/.test(m.text()) || (m.type() === 'error' && !/Failed to load resource/.test(m.text()))) errors.push(m.text()); });
  page.on('response', r => {
    if (r.status() < 400) return;
    console.log(`${app}: ${r.status()} ${new URL(r.url()).pathname}`);
    if (/monsters\//.test(r.url())) errors.push(`${r.status()} ${r.url()}`);
  });
  // What the Android app would give the page (src/native.js).
  await page.evaluateOnNewDocument(app => {
    window.ygoAndroid = { postMessage() {}, info: () => JSON.stringify({ app, ar: app === 'ar' }) };
  }, app);
  await page.goto(`${base}?inspect&lang=az&${query}`);
  await page.waitForFunction(() => window.ygo && (window.ygo.game || document.body.dataset.menu === 'ready'), { timeout: 60000 });
  return { page, errors, models };
}

async function picture(page, name) {
  const jpg = await page.screenshot({ type: 'jpeg', quality: 80 });
  assert.ok(jpg.length > 8000, `${name}: the picture is empty`);
  if (process.env.PICTURE_DIR) { mkdirSync(process.env.PICTURE_DIR, { recursive: true }); writeFileSync(join(process.env.PICTURE_DIR, `${name}.jpg`), jpg); }
  if (process.env.PICTURES) console.log(`PICTURE ${name} ${Buffer.from(jpg).toString('base64')}`);
}

// One card of each type that has a model, and dragons of every attribute, face up on both sides.
const MINE = [98234196, 69140098, 11091375, 14575467, 14898066];
const THEIRS = [95788410, 87564352, 39111158, 56649609, 23923758];
// Robots, fiends and fairies of different attributes.
const MINE_2 = [32541773, 44203504, 7459013, 2971090, 50176820];
const THEIRS_2 = [4035199, 40196604, 16972957, 2311603, 46533533];
// One card of each other type, twice for some, in different attributes.
const MINE_3 = [1371589, 1287123, 1861629, 612115, 1799464];
const THEIRS_3 = [176392, 4192696, 652362, 1697104, 373085];
const MINE_4 = [2671330, 613013, 402568, 706925, 1528054];
const THEIRS_4 = [10000000, 2992467, 2009101, 218704, 4472318];
// Tables with equip cards: the monsters of both sides, and [side, zone, equip card] for each card.
const ARMED = [
  [MINE, THEIRS, 'vr-avadanliq-1', [[0, 0, 61854111], [0, 0, 7625614], [0, 1, 40619825], [0, 2, 60004971], [0, 2, 65169794], [0, 3, 12174035], [0, 4, 84877802], [1, 1, 95638658], [1, 2, 25231813], [1, 3, 81954378]]],
  [MINE_3, THEIRS_3, 'vr-avadanliq-2', [[0, 0, 61854111], [0, 1, 76076738], [0, 2, 7625614], [0, 3, 40619825], [0, 4, 67775894], [1, 0, 84877802], [1, 1, 18937875], [1, 2, 82432018], [1, 3, 64047146], [1, 4, 7625614]]],
];
async function layTable(page, mine = MINE, theirs = THEIRS) {
  await page.evaluate((mine, theirs) => {
    const fill = codes => ({ main: [...codes, ...Array(20).fill(codes[0])] });
    const game = ygo.table([fill(mine), fill(theirs)]);
    [mine, theirs].forEach((codes, player) => codes.forEach((code, index) => {
      const uid = [...game.instances.values()].find(c => c.owner === player && c.code === code).uid;
      const r = game.move(uid, { player, zone: 'mzone', index }, { faceUp: true });
      if (!r.ok) throw new Error(`${code}: ${r.error}`);
    }));
    ygo.refresh();
  }, mine, theirs);
  await page.waitForFunction(() => ygo.monsters.monsters.size === 10 && [...ygo.monsters.monsters.values()].every(m => m.age > 0.6), { timeout: 120000 });
}

// Starts an attack by the card on my zone `from` and stops the monsters in the middle of it.
async function attackAndHold(page, from, to, share) {
  await page.evaluate(async (from, to, share) => {
    const { game, monsters } = ygo;
    ygo.showAttack({ uid: game.side(0).mzone[from], target: to === null ? null : game.side(1).mzone[to], player: 0 });
    const update = monsters.update.bind(monsters);
    await new Promise((done, fail) => {
      const giveUp = setTimeout(() => fail(new Error('the attack did not get there')), 60000);
      monsters.update = (dt, camera) => {
        const a = monsters.current;
        if (a?.phase === 'move' && a.t / a.times.move >= share) { clearTimeout(giveUp); monsters.update = () => {}; done(); return; }
        update(Math.min(dt, 1 / 40), camera);
      };
    });
    window.release = () => { delete monsters.update; };
  }, from, to, share);
  await page.evaluate(() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))));
}
async function letGo(page) {
  await page.evaluate(() => window.release());
  await page.waitForFunction(() => !ygo.monsters.busy, { timeout: 60000 });
}

// Presses the button in the duel that changes between 3D monsters and cards only, by its label (in
// phone VR it is on the panel, which draws the same buttons), and checks that the choice is saved.
async function change(page, label, saved) {
  await page.evaluate(label => {
    const b = [...document.querySelectorAll('#buttons button')].find(b => b.textContent === label);
    if (!b) throw new Error(`no button ${label}: ${[...document.querySelectorAll('#buttons button')].map(b => b.textContent)}`);
    b.click();
  }, label);
  assert.equal(await page.evaluate(() => localStorage.getItem('ygo-monsters')), saved);
}
const TO_CARDS = 'Canavarlar: 3D', TO_3D = 'Canavarlar: kart'; // the labels tell what is on now

// Cards only on a table where the monsters stood: none is left, and an attacking card leans forward.
async function cardsOnly(page, name) {
  await change(page, TO_CARDS, 'cards');
  assert.deepEqual(await page.evaluate(() => [ygo.monsters.monsters.size, ygo.monsters.group.visible]), [0, false]);
  await page.evaluate(() => new Promise(r => setTimeout(r, 400)));
  await picture(page, name);
  assert.deepEqual(await page.evaluate(() => {
    const [uid, target] = [0, 1].map(p => ygo.game.side(p).mzone[2]);
    ygo.showAttack({ uid, target, player: 0 });
    return [ygo.monsters.busy, ygo.leans(uid)];
  }), [false, true]);
  await change(page, TO_3D, '3d');
  await page.waitForFunction(() => ygo.monsters.group.visible && ygo.monsters.monsters.size === 10, { timeout: 60000 });
}

const look = (page, beta) => page.evaluate(beta => { dispatchEvent(new DeviceOrientationEvent('deviceorientation', { alpha: 0, beta, gamma: 0 })); }, beta);

try {
  // ---------- VR ----------
  {
    const { page, errors } = await open('vr', 'mode=free&arena=volcano');
    assert.equal(await page.evaluate(() => ygo.monsters), null, 'nothing is loaded before VR starts');
    await page.click('#enter-vr');
    await page.waitForFunction(() => ygo.monsters !== null);
    await look(page, 52);
    await layTable(page);
    await picture(page, 'vr-masa');
    const sizes = await page.evaluate(() => [...ygo.monsters.monsters.values()].map(m => ({ key: m.key, height: m.height, scale: m.body.scale.x / m.scale })));
    assert.deepEqual([...new Set(sizes.map(s => s.key))].sort(), ['barbarian', 'dragon', 'knight', 'mage', 'skeleton']);
    for (const s of sizes) assert.ok(Math.abs(s.scale - 1) < 0.01 && s.height > 0.08 && s.height < 0.15, JSON.stringify(s));
    // Nearer, as when leaning over the table.
    await page.evaluate(() => { ygo.camera.position.set(0, 0.98, -0.3); });
    await look(page, 55);
    await picture(page, 'vr-yaxindan');
    await attackAndHold(page, 2, 2, 0.66);
    await picture(page, 'vr-ejdaha-hucum');
    await letGo(page);
    await attackAndHold(page, 0, 1, 0.45);
    await picture(page, 'vr-cengaver-hucum');
    await letGo(page);
    await attackAndHold(page, 1, 3, 0.5);
    await picture(page, 'vr-sehrbaz-hucum');
    await letGo(page);
    await cardsOnly(page, 'vr-yalniz-kartlar');
    // The second set: machines, fiends and fairies.
    await layTable(page, MINE_2, THEIRS_2);
    await picture(page, 'vr-yeni-uclu');
    assert.deepEqual(await page.evaluate(() => [...new Set([...ygo.monsters.monsters.values()].map(m => m.key))].sort()), ['fairy', 'fiend', 'robot']);
    for (const [from, to, share, name] of [[1, 1, 0.5, 'robot'], [2, 2, 0.45, 'iblis'], [3, 3, 0.52, 'peri']]) {
      await attackAndHold(page, from, to, share);
      await picture(page, `vr-${name}-hucum`);
      await letGo(page);
    }
    // The other types: laid out, and one attack by each on my side.
    for (const [mine, theirs, name, keys, fights] of [
      [MINE_3, THEIRS_3, 'vr-novler-1', ['beast', 'beetle', 'bird', 'cyber', 'flame', 'golem', 'lizard', 'plant', 'psychic', 'toad'], [0.47, 0.44, 0.52, 0.52, 0.45]],
      [MINE_4, THEIRS_4, 'vr-novler-2', ['beast', 'bird', 'dino', 'fish', 'phantom', 'serpent', 'thunder', 'titan'], [0.5, 0.46, 0.52, 0.62, 0.52]],
    ]) {
      await layTable(page, mine, theirs);
      await picture(page, name);
      assert.deepEqual(await page.evaluate(() => [...new Set([...ygo.monsters.monsters.values()].map(m => m.key))].sort()), keys);
      for (const [i, share] of fights.entries()) {
        await attackAndHold(page, i, i, share);
        await picture(page, `${name}-hucum-${i + 1}`);
        await letGo(page);
      }
    }
    // Equip cards arm them: a sword, an axe, a bow, armour... and it goes when the card goes.
    for (const [mine, theirs, name, cards] of ARMED) {
      await layTable(page, mine, theirs);
      const uids = await page.evaluate(cards => {
        const { game } = ygo;
        const out = [];
        game.equips = [];
        for (const [i, [player, on, code]] of cards.entries()) {
          const uid = 100000 + i, target = game.side(player).mzone[on];
          game.instances.set(uid, { uid, code, owner: player, faceUp: true, defense: false }); // as if it lay on the field
          game.equips.push({ uid, target });
          out.push([uid, target]);
        }
        ygo.refresh();
        return out;
      }, cards);
      await page.waitForFunction(uids => uids.every(([uid, on]) => { const g = ygo.monsters.monsters.get(on)?.gear.get(uid); return g?.meshes.length && g.age > 0.5; }), { timeout: 60000 }, uids);
      await picture(page, name);
      if (name === 'vr-avadanliq-1') {
        await attackAndHold(page, 0, 1, 0.45);
        await picture(page, 'vr-avadanliq-hucum');
        await letGo(page);
        // The first card leaves the field: its piece dissolves, the rest stays.
        await page.evaluate(() => {
          const { game, monsters } = ygo;
          const { uid, target } = game.equips.shift();
          const update = monsters.update.bind(monsters);
          monsters.update = (dt, camera) => { if (monsters.monsters.get(target).gear.get(uid)?.out >= 0.28) return; update(Math.min(dt, 1 / 40), camera); };
          ygo.refresh();
        });
        await page.waitForFunction(([uid, on]) => ygo.monsters.monsters.get(on).gear.get(uid)?.out >= 0.28, { timeout: 60000 }, uids[0]);
        await page.evaluate(() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))));
        await picture(page, 'vr-avadanliq-yoxolur');
        await page.evaluate(() => { delete ygo.monsters.update; });
        await page.waitForFunction(([uid, on]) => !ygo.monsters.monsters.get(on).gear.has(uid), { timeout: 60000 }, uids[0]);
        await picture(page, 'vr-avadanliq-getdi');
        assert.ok(await page.evaluate(uids => uids.every(([uid, on]) => ygo.monsters.monsters.get(on).gear.has(uid)), uids.slice(1)));
      }
      await page.evaluate(() => { ygo.game.equips = []; ygo.refresh(); });
      await page.waitForFunction(() => [...ygo.monsters.monsters.values()].every(m => !m.gear.size && !m.grips.size), { timeout: 60000 });
    }
    // They all vanish alike: held at some moments, then gone, with the shader's program compiled before.
    const programs = await page.evaluate(() => ygo.renderer.info.programs.length);
    await page.evaluate(() => {
      const { game, monsters } = ygo;
      const update = monsters.update.bind(monsters);
      window.hold = Infinity;
      monsters.update = (dt, camera) => { if ([...monsters.monsters.values()].some(m => m.gone >= window.hold)) return; update(Math.min(dt, 1 / 40), camera); };
      window.hold = 0.12;
      for (const p of [0, 1]) for (const uid of game.side(p).mzone.filter(u => u !== null).slice(0, 5)) game.move(uid, { player: p, zone: 'grave' });
      ygo.refresh();
    });
    const moments = process.env.PICTURES || process.env.PICTURE_DIR ? [0.12, 0.24, 0.36, 0.48, 0.6, 0.72, 0.84, 0.96, 1.06] : [0.12, 0.6, 1.06];
    for (const [i, at] of moments.entries()) {
      await page.waitForFunction(at => [...ygo.monsters.monsters.values()].every(m => m.gone >= at), { timeout: 60000 }, at);
      await page.evaluate(() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))));
      await picture(page, `vr-yoxolma-${i + 1}`);
      await page.evaluate(next => { window.hold = next; }, moments[i + 1] ?? 1e9);
    }
    await page.waitForFunction(() => ygo.monsters.monsters.size === 0, { timeout: 60000 });
    assert.equal(await page.evaluate(() => ygo.renderer.info.programs.length), programs, 'nothing is compiled when monsters vanish');
    await page.evaluate(() => { delete ygo.monsters.update; });
    assert.deepEqual(errors, []);
    await page.close();
  }

  // ---------- a real duel in VR: the engine's own attacks reach the monsters ----------
  {
    const { page, errors } = await open('vr', 'arena=ice');
    const hasCore = await page.evaluate(() => !!ygo.core);
    if (!hasCore) { assert.ok(!process.env.XR_REQUIRE_CORE, 'the rules engine is missing'); console.log('no rules engine: the duel part is left out'); }
    else {
      await page.evaluate(() => ygo.startDuel({ decks: [{ main: Array(40).fill(11091375) }, { main: Array(40).fill(32864) }], level: 1, story: null }));
      await page.evaluate(() => { document.getElementById('menu').hidden = true; });
      await page.evaluate(() => document.getElementById('enter-vr').click());
      await page.waitForFunction(() => ygo.monsters !== null);
      await look(page, 52);
      const told = await page.evaluate(async () => {
        const told = [];
        const attack = ygo.monsters.attack.bind(ygo.monsters);
        ygo.monsters.attack = a => { told.push({ ...a, stood: ygo.monsters.has(a.uid) }); attack(a); };
        for (let i = 0; i < 400 && told.length < 3 && !ygo.game.ended; i++) {
          const g = ygo.game;
          if (g.prompt) ygo.answer(ygo.defaultPicks(g.prompt));
          else {
            const acts = [...g.activeCards()].flatMap(uid => g.cardActions(uid));
            const act = acts.find(a => a.key === 'attack') ?? acts.find(a => a.key === 'summon');
            const phase = g.phaseActions();
            const next = act ?? phase.find(a => a.key === 'toBattle') ?? phase.find(a => a.key === 'endTurn') ?? phase[0];
            if (!next) break;
            ygo.act(next.response);
          }
          ygo.refresh();
          await new Promise(r => setTimeout(r, 60));
        }
        return told;
      });
      assert.ok(told.length >= 3, `the duel told of ${told.length} attacks`);
      assert.ok(told.every(a => Number.isFinite(a.at.x) && Number.isFinite(a.at.z)));
      await page.waitForFunction(() => !ygo.monsters.busy, { timeout: 120000 });
      const state = await page.evaluate(() => ({
        field: ygo.game.placements().filter(p => p.zone === 'mzone' && ygo.game.card(p.uid).faceUp).map(p => p.uid).sort(),
        stage: [...ygo.monsters.monsters.values()].filter(m => !m.leaving).map(m => m.uid).sort(),
      }));
      assert.deepEqual(state.stage, state.field);
      assert.ok(state.field.length > 0);
      await picture(page, 'vr-esl-duel');
    }
    assert.deepEqual(errors, []);
    await page.close();
  }

  // ---------- AR ----------
  {
    const { page, errors } = await open('ar', 'mode=free');
    await page.setViewport({ width: 720, height: 1280 });
    await page.addStyleTag({ content: 'html { background: linear-gradient(#cfd6dc 0 24%, #9b7350 24% 24.4%, #b98a61 24.4%, #8f6540) !important; }' });
    await page.click('#enter-ar');
    // A phone held 45 cm over a table and 50 cm back, looking down at it.
    await page.evaluate(() => {
      const c = ygo.camera.clone();
      c.matrixAutoUpdate = true;
      c.position.set(0, 0.5, 0.52);
      c.fov = 60; c.aspect = innerWidth / innerHeight; c.updateProjectionMatrix();
      c.lookAt(0, 0, -0.02);
      c.updateMatrixWorld(true);
      const table = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
      window.frame = { c: [...c.matrixWorld.elements], p: [...c.projectionMatrix.elements], h: table, a: null, t: 'normal' };
      ygoNative.frame(window.frame);
    });
    await page.evaluate(() => new Promise(r => setTimeout(r, 500)));
    await page.mouse.click(360, 700);
    await page.waitForFunction(() => ygo.tableRoot.visible, { timeout: 10000 });
    assert.equal(await page.evaluate(() => getComputedStyle(document.getElementById('start')).display), 'none', 'the start button is gone');
    await layTable(page);
    await picture(page, 'ar-masa');
    await attackAndHold(page, 2, 3, 0.66);
    await picture(page, 'ar-ejdaha-hucum');
    await letGo(page);
    await cardsOnly(page, 'ar-yalniz-kartlar');
    assert.deepEqual(errors, []);
    await page.close();
  }

  // ---------- the choice in the menu, in the VR and the AR app; the game app has none ----------
  for (const app of ['vr', 'ar', 'game']) {
    const { page, errors, models } = await open(app, '');
    if (!await page.evaluate(() => !!ygo.core)) { console.log('no rules engine: the menu part is left out'); await page.close(); break; }
    await page.setViewport({ width: 420, height: 860 });
    const press = action => page.click(`#menu [data-action="${action}"]`);
    if (app === 'game') {
      assert.equal(await page.$('#menu [data-action="monsters"]'), null);
      assert.deepEqual(errors, []);
      await page.close();
      continue;
    }
    if (app === 'vr') await picture(page, 'menyu');
    await page.evaluate(() => localStorage.removeItem('ygo-monsters')); // the pages of one run share it
    await press('monsters');
    await page.waitForFunction(() => (i => i.length === 2 && i.every(x => x.complete && x.naturalWidth > 0))([...document.querySelectorAll('#menu .arenas img')]), { timeout: 20000 });
    const on = () => page.$eval('#menu .arenas button.on', b => b.dataset.action);
    assert.equal(await on(), 'monsters-3d');
    await press('monsters-cards');
    assert.equal(await on(), 'monsters-cards');
    if (app === 'vr') await picture(page, 'menyu-canavarlar');
    // The next start of the app still has it, and a duel then shows cards and loads no monster.
    await page.reload();
    await page.waitForFunction(() => window.ygo && document.body.dataset.menu === 'ready', { timeout: 60000 });
    await press('monsters');
    assert.equal(await on(), 'monsters-cards');
    await page.evaluate(() => ygo.startDuel({ decks: [{ main: Array(40).fill(11091375) }, { main: Array(40).fill(32864) }], level: 1, story: null }));
    await page.evaluate(() => { document.getElementById('menu').hidden = true; });
    await page.evaluate(app => document.getElementById(`enter-${app}`).click(), app);
    await page.waitForFunction(() => ygo.monsters !== null);
    const summoned = await page.evaluate(async () => {
      const mine = () => ygo.game.placements().some(p => p.zone === 'mzone' && ygo.game.card(p.uid).faceUp);
      for (let i = 0; i < 200 && !mine() && !ygo.game.ended; i++) {
        const g = ygo.game;
        if (g.prompt) ygo.answer(ygo.defaultPicks(g.prompt));
        else {
          const acts = [...g.activeCards()].flatMap(uid => g.cardActions(uid));
          const next = acts.find(a => a.key === 'summon') ?? g.phaseActions().find(a => a.key === 'endTurn') ?? g.phaseActions()[0];
          if (!next) break;
          ygo.act(next.response);
        }
        ygo.refresh();
        await new Promise(r => setTimeout(r, 30));
      }
      return mine();
    });
    assert.ok(summoned, `${app}: a monster was summoned`);
    assert.equal(await page.evaluate(() => ygo.monsters.monsters.size), 0, `${app}: cards only`);
    assert.deepEqual(models, [], `${app}: no model is loaded for cards only`);
    await page.evaluate(() => localStorage.removeItem('ygo-monsters'));
    assert.deepEqual(errors, []);
    await page.close();
  }
  console.log('3D monsters: VR, a real duel, AR and the choice of cards only are fine');
} finally {
  await browser.close();
  server.close();
}
