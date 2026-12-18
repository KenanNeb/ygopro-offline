// The iPhone app (xr/ios) runs this same page inside a WKWebView. iPhones have no WebXR, so the
// app runs ARKit itself, draws the camera picture behind a see-through page, and sends the page
// each frame where the phone's camera is, its lens, the spot on a level surface in the middle of
// the screen, and where the table's anchor is. The page draws the duel on top with those.
//
// Messages from the app (window.ygoNative.frame(msg)):
//   { c: camera-to-world 4x4, p: projection 4x4, h: level surface 4x4 or null,
//     a: table anchor 4x4 or null, t: 'normal' | 'limited' | 'off' }
// Messages to the app (webkit.messageHandlers.ygoNative.postMessage):
//   { type: 'start' } open the camera, { type: 'stop' } close it,
//   { type: 'place', m: 4x4 } anchor the table there, { type: 'ready', rules, cards } page loaded,
//   { type: 'error', message } a script error, so the app's tests can say what broke.
// Every 4x4 is 16 numbers, column by column, as three.js Matrix4.fromArray takes them.

export function nativeBridge(win = globalThis) {
  const handler = win?.webkit?.messageHandlers?.ygoNative;
  if (!handler) return null;
  const info = win.ygoNativeInfo ?? {};
  const bridge = {
    ar: !!info.ar,
    active: false,
    frame: null,
    post(msg) { try { handler.postMessage(msg); } catch { /* the app went away */ } },
    start() { bridge.active = true; bridge.frame = null; bridge.post({ type: 'start' }); },
    stop() { bridge.active = false; bridge.frame = null; bridge.post({ type: 'stop' }); },
    place(matrix) { bridge.post({ type: 'place', m: Array.from(matrix) }); },
    ready(details) { bridge.post({ type: 'ready', ...details }); },
  };
  win.ygoNative = { frame: msg => { if (bridge.active) bridge.frame = readFrame(msg); } };
  win.addEventListener?.('error', e => bridge.post({ type: 'error', message: String(e.message ?? e) }));
  win.addEventListener?.('unhandledrejection', e => bridge.post({ type: 'error', message: String(e.reason?.message ?? e.reason) }));
  return bridge;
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
