// Service worker for the offline package. tools/pwa.js fills in VERSION and FILES at build time,
// so every build that changes a file gets a new cache and the old one is removed on activation.
const VERSION = '__VERSION__';
const FILES = __FILES__;
const PREFIX = 'ygopro-xr-';
const CACHE = PREFIX + VERSION;

function scoped(path) { return new URL(path, self.registration.scope).href; }

self.addEventListener('install', event => {
  // Wait for the page to ask before taking over, so a duel in progress is never swapped mid-game.
  event.waitUntil(caches.open(CACHE).then(cache => cache.addAll(FILES.map(scoped))));
});

self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) {
      if (key.startsWith(PREFIX) && key !== CACHE) await caches.delete(key);
    }
    await self.clients.claim();
  })());
});

self.addEventListener('message', event => {
  if (event.data === 'skip-waiting') self.skipWaiting();
});

self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;
  event.respondWith((async () => {
    const cache = await caches.open(CACHE);
    if (request.mode === 'navigate') {
      // The game is one page: any address inside the scope opens it, also with ?lang= or ?seed=.
      const page = await cache.match(scoped('index.html'));
      if (page) return page;
      return fetch(request);
    }
    const hit = await cache.match(request, { ignoreSearch: true });
    if (hit) return hit;
    const response = await fetch(request);
    if (response && response.ok) cache.put(request, response.clone());
    return response;
  })());
});
