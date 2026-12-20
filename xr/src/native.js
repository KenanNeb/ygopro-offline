// The phone apps (xr/ios, xr/android) run this same page inside the system web view. Phones have
// no WebXR there, so the AR app runs ARKit (iPhone) or ARCore (Android) itself, draws the camera
// picture behind a see-through page, and sends the page each frame where the phone's camera is,
// its lens, the spot on a level surface in the middle of the screen, and where the table's anchor
// is. The page draws the duel on top with those.
//
// The same page is three apps: info.app says which one opened it.
//   'game' the duel on the 3D table, no camera or headset
//   'vr'   phone VR: the screen split in two for a phone headset (see phonevr.js)
//   'ar'   the duel on a real table through the camera (the iPhone app before it had a name for this)
//
// Messages from the app (window.ygoNative.frame(msg)):
//   { c: camera-to-world 4x4, p: projection 4x4, h: level surface 4x4 or null,
//     a: table anchor 4x4 or null, t: 'normal' | 'limited' | 'off' }
// window.ygoNative.back() is the phone's Back button: true when the page used it (left VR or
//   the camera), false when the app should close.
// Messages to the app (iPhone: webkit.messageHandlers.ygoNative.postMessage(msg),
//   Android: ygoAndroid.postMessage(JSON text); Android's ygoAndroid.info() returns the info):
//   { type: 'start' } open the camera, { type: 'stop' } close it,
//   { type: 'place', m: 4x4 } anchor the table there, { type: 'ready', rules, cards } page loaded,
//   { type: 'error', message } a script error, so the app's tests can say what broke.
// Every 4x4 is 16 numbers, column by column, as three.js Matrix4.fromArray takes them.

export const APPS = ['game', 'vr', 'ar'];

export function nativeBridge(win = globalThis) {
  const ios = win?.webkit?.messageHandlers?.ygoNative;
  const android = win?.ygoAndroid;
  let send;
  if (ios && typeof ios.postMessage === 'function') send = msg => ios.postMessage(msg);
  else if (android && typeof android.postMessage === 'function') send = msg => android.postMessage(JSON.stringify(msg));
  else return null;
  const info = readInfo(win, android);
  const bridge = {
    platform: ios ? 'ios' : 'android',
    app: info.app,
    ar: info.app === 'ar' && info.ar,
    active: false,
    frame: null,
    onBack: null,
    post(msg) { try { send(msg); } catch { /* the app went away */ } },
    start() { bridge.active = true; bridge.frame = null; bridge.post({ type: 'start' }); },
    stop() { bridge.active = false; bridge.frame = null; bridge.post({ type: 'stop' }); },
    place(matrix) { bridge.post({ type: 'place', m: Array.from(matrix) }); },
    ready(details) { bridge.post({ type: 'ready', ...details }); },
  };
  win.ygoNative = {
    frame: msg => { if (bridge.active) bridge.frame = readFrame(msg); },
    back: () => { try { return bridge.onBack?.() === true; } catch { return false; } },
  };
  win.addEventListener?.('error', e => bridge.post({ type: 'error', message: String(e.message ?? e) }));
  win.addEventListener?.('unhandledrejection', e => bridge.post({ type: 'error', message: String(e.reason?.message ?? e.reason) }));
  return bridge;
}

// What the app says about itself. The iPhone app sets window.ygoNativeInfo before the page runs;
// the Android app answers ygoAndroid.info() with the same thing as JSON text.
export function readInfo(win, android) {
  let info = win.ygoNativeInfo;
  if (!info && android && typeof android.info === 'function') {
    try { info = JSON.parse(android.info()); } catch { info = null; }
  }
  if (!info || typeof info !== 'object') info = {};
  return { app: APPS.includes(info.app) ? info.app : 'ar', ar: info.ar === true };
}

// Checks one frame from the app; anything malformed is dropped rather than drawn.
export function readFrame(msg) {
  if (!msg || !isMatrix(msg.c) || !isMatrix(msg.p)) return null;
  return {
    camera: msg.c,
    projection: msg.p,
    hit: isMatrix(msg.h) && isLevel(msg.h) ? msg.h : null,
    anchor: isMatrix(msg.a) ? msg.a : null,
    tracking: ['normal', 'limited', 'off'].includes(msg.t) ? msg.t : 'off',
  };
}

const isMatrix = m => Array.isArray(m) && m.length === 16 && m.every(Number.isFinite);

// A surface is level when its up axis (the second column) points nearly straight up.
export function isLevel(m) {
  return m[5] > 0.9;
}
