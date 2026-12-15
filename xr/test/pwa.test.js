import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, writeFileSync, readFileSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { collectFiles, versionOf, renderServiceWorker, writeServiceWorker } from '../tools/pwa.js';
import { registerOffline, watchInstall } from '../src/offline.js';

const SCOPE = 'https://game.example/xr/';

function fakeDist() {
  const dir = mkdtempSync(join(tmpdir(), 'xr-pwa-'));
  for (const [path, text] of Object.entries({
    'index.html': '<html>game</html>',
    'assets/app.js': 'console.log(1)',
    'assets/app.js.map': '{}',
    'data/game.json': '{"cards":{}}',
    'core/ocgcore.wasm': 'wasm',
    '.DS_Store': 'x',
    'sw.js': 'old',
  })) {
    mkdirSync(join(dir, path, '..'), { recursive: true });
    writeFileSync(join(dir, path), text);
  }
  return dir;
}

// A small stand-in for the browser's cache storage, keyed by full address.
function fakeCaches() {
  const stores = new Map();
  const open = async name => {
    if (!stores.has(name)) stores.set(name, new Map());
    const m = stores.get(name);
    return {
      addAll: async urls => { for (const u of urls) m.set(u, new Response('cached ' + u)); },
      put: async (req, res) => { m.set(typeof req === 'string' ? req : req.url, res); },
      match: async (req, opts = {}) => {
        let url = typeof req === 'string' ? req : req.url;
        if (opts.ignoreSearch) url = url.split('?')[0];
        return m.get(url)?.clone();
      },
    };
  };
  return { stores, open, keys: async () => [...stores.keys()], delete: async n => stores.delete(n) };
}

function loadWorker(source, { online = true } = {}) {
  const handlers = {};
  const self = {
    registration: { scope: SCOPE },
    location: { origin: 'https://game.example' },
    clients: { claim: async () => {} },
    skipped: false,
    skipWaiting() { this.skipped = true; },
    addEventListener: (type, fn) => { handlers[type] = fn; },
  };
  const caches = fakeCaches();
  const net = { online, calls: [] };
  const fetch = async req => {
    net.calls.push(typeof req === 'string' ? req : req.url);
    if (!net.online) throw new TypeError('offline');
    return new Response('network');
  };
  new Function('self', 'caches', 'fetch', source)(self, caches, fetch);
  const run = async (type, extra) => {
    let done = null;
    const event = { ...extra, waitUntil: p => { done = p; }, respondWith: p => { done = p; } };
    handlers[type](event);
    return done && await done;
  };
  return { self, caches, net, run };
}

test('the offline package lists every built file but source maps, hidden files and itself', () => {
  const dir = fakeDist();
  assert.deepEqual(collectFiles(dir), ['assets/app.js', 'core/ocgcore.wasm', 'data/game.json', 'index.html']);
});

test('the version changes only when a file changes', () => {
  const dir = fakeDist();
  const files = collectFiles(dir);
  const v1 = versionOf(dir, files);
  assert.equal(versionOf(dir, files), v1);
  writeFileSync(join(dir, 'data/game.json'), '{"cards":{"1":{}}}');
  assert.notEqual(versionOf(dir, files), v1);
});

test('a build writes sw.js with the files and version filled in', () => {
  const dir = fakeDist();
  const { version, files } = writeServiceWorker(dir);
  const sw = readFileSync(join(dir, 'sw.js'), 'utf8');
  assert.ok(existsSync(join(dir, 'sw.js')));
  assert.match(sw, new RegExp(`const VERSION = '${version}'`));
  for (const f of files) assert.ok(sw.includes(JSON.stringify(f)), f);
  assert.ok(sw.includes('"./"'));
  assert.ok(!sw.includes('__FILES__') && !sw.includes('__VERSION__'));
});

test('once installed, the game opens and loads its files with no network', async () => {
  const w = loadWorker(renderServiceWorker('v1', ['assets/app.js', 'data/game.json', 'index.html']));
  await w.run('install');
  assert.deepEqual([...w.caches.stores.get('ygopro-xr-v1').keys()].sort(),
    [SCOPE, SCOPE + 'assets/app.js', SCOPE + 'data/game.json', SCOPE + 'index.html'].sort());
  w.net.online = false;
  const page = await w.run('fetch', { request: { method: 'GET', mode: 'navigate', url: SCOPE + '?lang=ru&seed=4' } });
  assert.equal(await page.text(), 'cached ' + SCOPE + 'index.html');
  const data = await w.run('fetch', { request: { method: 'GET', mode: 'cors', url: SCOPE + 'data/game.json?x=1' } });
  assert.equal(await data.text(), 'cached ' + SCOPE + 'data/game.json');
  assert.deepEqual(w.net.calls, []);
});

test('files the list missed are fetched once and kept; other sites and POSTs are left alone', async () => {
  const w = loadWorker(renderServiceWorker('v1', ['index.html']));
  await w.run('install');
  const first = await w.run('fetch', { request: { method: 'GET', mode: 'cors', url: SCOPE + 'extra.png' } });
  assert.equal(await first.text(), 'network');
  w.net.online = false;
  const again = await w.run('fetch', { request: { method: 'GET', mode: 'cors', url: SCOPE + 'extra.png' } });
  assert.equal(await again.text(), 'network');
  assert.equal(await w.run('fetch', { request: { method: 'GET', mode: 'cors', url: 'https://other.example/a.js' } }), null);
  assert.equal(await w.run('fetch', { request: { method: 'POST', mode: 'cors', url: SCOPE + 'x' } }), null);
});

test('a new version removes the old cache and waits for the page before taking over', async () => {
  const w = loadWorker(renderServiceWorker('v2', ['index.html']));
  await (await w.caches.open('ygopro-xr-v1')).put(SCOPE + 'index.html', new Response('old'));
  await (await w.caches.open('someone-else')).put(SCOPE + 'x', new Response('keep'));
  await w.run('install');
  assert.equal(w.self.skipped, false);
  await w.run('message', { data: 'skip-waiting' });
  assert.equal(w.self.skipped, true);
  await w.run('activate');
  assert.deepEqual((await w.caches.keys()).sort(), ['someone-else', 'ygopro-xr-v2']);
});

function fakeTarget() {
  const handlers = {};
  return {
    handlers,
    addEventListener: (type, fn) => { (handlers[type] ??= []).push(fn); },
    fire(type, ev = {}) { for (const fn of handlers[type] ?? []) fn(ev); },
  };
}

function fakeWorker(state) {
  const w = { ...fakeTarget(), state, posted: [] };
  w.postMessage = m => w.posted.push(m);
  return w;
}

function fakeSw(reg, controller) {
  const sw = { ...fakeTarget(), controller, register: async url => { sw.url = url; return reg; } };
  return sw;
}

test('the page says when the game is stored on the device for the first time', async () => {
  const installing = fakeWorker('installing');
  const reg = { ...fakeTarget(), installing, waiting: null, active: null };
  const sw = fakeSw(reg, null);
  const events = [];
  await registerOffline({ nav: { serviceWorker: sw }, onReady: () => events.push('ready'), onUpdate: () => events.push('update') });
  assert.equal(sw.url, './sw.js');
  assert.deepEqual(events, []);
  installing.state = 'installed';
  installing.fire('statechange');
  assert.deepEqual(events, ['ready']);
});

test('a newer version found while playing is offered, and switching reloads the page once', async () => {
  const reg = { ...fakeTarget(), installing: null, waiting: null, active: {} };
  const sw = fakeSw(reg, {});
  let apply = null;
  let reloads = 0;
  const events = [];
  await registerOffline({ nav: { serviceWorker: sw }, reload: () => reloads++, onReady: () => events.push('ready'), onUpdate: fn => { apply = fn; events.push('update'); } });
  assert.deepEqual(events, [], 'a later visit says nothing');
  const next = fakeWorker('installing');
  reg.installing = next;
  reg.fire('updatefound');
  next.state = 'installed';
  next.fire('statechange');
  assert.deepEqual(events, ['update']);
  apply();
  assert.deepEqual(next.posted, ['skip-waiting']);
  sw.fire('controllerchange');
  sw.fire('controllerchange');
  assert.equal(reloads, 1);
});

test('a version that was already waiting is offered as soon as the page opens', async () => {
  const waiting = fakeWorker('installed');
  const sw = fakeSw({ ...fakeTarget(), installing: null, waiting, active: {} }, {});
  let apply = null;
  await registerOffline({ nav: { serviceWorker: sw }, onUpdate: fn => { apply = fn; } });
  apply();
  assert.deepEqual(waiting.posted, ['skip-waiting']);
});

test('without service workers nothing is registered', async () => {
  assert.equal(await registerOffline({ nav: {} }), null);
});

test('the install button appears only when the browser offers it, and uses it once', async () => {
  const win = fakeTarget();
  let run = 'unset';
  watchInstall(win, fn => { run = fn; });
  assert.equal(run, 'unset');
  let prompted = 0;
  let prevented = false;
  win.fire('beforeinstallprompt', { preventDefault: () => { prevented = true; }, prompt: () => prompted++, userChoice: Promise.resolve({ outcome: 'accepted' }) });
  assert.ok(prevented);
  assert.equal(await run(), true);
  assert.equal(await run(), false);
  assert.equal(prompted, 1);
  win.fire('appinstalled');
  assert.equal(run, null);
});
