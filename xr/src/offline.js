// Page side of the offline package: register the service worker, tell the page when the game is
// stored on the device, and when a newer version is ready to switch to.
export function registerOffline({ nav = globalThis.navigator, url = './sw.js', reload = () => location.reload(), onReady = () => {}, onUpdate = () => {} } = {}) {
  if (!nav || !('serviceWorker' in nav)) return Promise.resolve(null);
  const sw = nav.serviceWorker;
  let reloading = false;
  sw.addEventListener('controllerchange', () => {
    if (reloading) return;
    reloading = true;
    reload();
  });
  const watch = (reg, worker) => {
    const settle = () => {
      if (worker.state !== 'installed') return;
      if (sw.controller) onUpdate(() => worker.postMessage('skip-waiting'));
      else onReady();
    };
    worker.addEventListener('statechange', settle);
    settle();
  };
  return sw.register(url).then(reg => {
    // "Stored on the device" is said once, when the first install finishes; later visits stay quiet.
    if (reg.waiting && sw.controller) onUpdate(() => reg.waiting.postMessage('skip-waiting'));
    if (reg.installing) watch(reg, reg.installing);
    reg.addEventListener('updatefound', () => { if (reg.installing) watch(reg, reg.installing); });
    return reg;
  }).catch(() => null);
}

// Chrome on Android offers "install" through this event; keep it until the player presses the button.
export function watchInstall(target, onCan) {
  let pending = null;
  target.addEventListener('beforeinstallprompt', event => {
    event.preventDefault();
    pending = event;
    onCan(async () => {
      const ev = pending;
      pending = null;
      if (!ev) return false;
      ev.prompt();
      const choice = await ev.userChoice;
      return choice?.outcome === 'accepted';
    });
  });
  target.addEventListener('appinstalled', () => { pending = null; onCan(null); });
}
