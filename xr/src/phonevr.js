// Phone VR: the VR app on a phone in a phone headset (a cardboard-style viewer). The screen is
// split into two pictures, one for each eye (three.js StereoEffect in main.js), and the view
// turns with the head from the phone's motion sensor (the browser's deviceorientation event).
// A small ring in the middle of the view is the pointer: look at a card or a panel button and
// tap the screen (or the headset's button, which taps the screen) to pick it.

import * as THREE from 'three';

const DEG = Math.PI / 180;
const X_AXIS = new THREE.Vector3(1, 0, 0);
const Z_AXIS = new THREE.Vector3(0, 0, 1);
// The sensor's angles describe the phone lying flat; the camera looks out of the back of the
// screen, so turn it a quarter round about x.
const SCREEN_TO_CAMERA = new THREE.Quaternion().setFromAxisAngle(X_AXIS, -Math.PI / 2);

// The camera's rotation for the phone's angles: alpha, beta, gamma in degrees as the
// deviceorientation event gives them, screen the screen's turn in degrees (0 upright,
// 90 or -90 on its side).
export function deviceQuaternion(alpha, beta, gamma, screen = 0, out = new THREE.Quaternion()) {
  const euler = new THREE.Euler(beta * DEG, alpha * DEG, -gamma * DEG, 'YXZ');
  out.setFromEuler(euler);
  out.multiply(SCREEN_TO_CAMERA);
  out.multiply(new THREE.Quaternion().setFromAxisAngle(Z_AXIS, -screen * DEG));
  return out;
}

// Which way the camera faces round the vertical axis, in radians (0 looks along -z).
export function heading(q) {
  const f = new THREE.Vector3(0, 0, -1).applyQuaternion(q);
  return Math.atan2(-f.x, -f.z);
}

// Follows the phone's sensor. The first reading after start() (and after recenter()) becomes
// "straight ahead", so the duel table is in front of the player whichever way they sat down.
export class HeadTracker {
  constructor(win = globalThis) {
    this.win = win;
    this.quaternion = new THREE.Quaternion();
    this.readings = 0;
    this.offset = null;
    this.raw = new THREE.Quaternion();
    this.listener = e => this.read(e.alpha, e.beta, e.gamma, screenAngle(this.win));
  }

  // On iPhones the sensor needs the player's permission, asked for from a tap.
  async start() {
    const ask = this.win.DeviceOrientationEvent?.requestPermission;
    if (typeof ask === 'function') {
      const answer = await ask.call(this.win.DeviceOrientationEvent);
      if (answer !== 'granted') throw new Error('motion-denied');
    }
    this.readings = 0;
    this.offset = null;
    this.win.addEventListener?.('deviceorientation', this.listener);
  }

  stop() {
    this.win.removeEventListener?.('deviceorientation', this.listener);
  }

  recenter() {
    this.offset = null;
  }

  read(alpha, beta, gamma, screen) {
    if (![alpha, beta, gamma].every(Number.isFinite)) return;
    deviceQuaternion(alpha, beta, gamma, screen, this.raw);
    if (!this.offset) this.offset = new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 1, 0), -heading(this.raw));
    this.quaternion.copy(this.offset).multiply(this.raw);
    this.readings++;
  }
}

export function screenAngle(win) {
  const a = win.screen?.orientation?.angle ?? win.orientation ?? 0;
  return Number.isFinite(a) ? a : 0;
}
