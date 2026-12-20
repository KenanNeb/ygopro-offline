import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as THREE from 'three';
import { deviceQuaternion, heading, HeadTracker, screenAngle } from '../src/phonevr.js';

const forward = q => new THREE.Vector3(0, 0, -1).applyQuaternion(q);
const up = q => new THREE.Vector3(0, 1, 0).applyQuaternion(q);
const near = (v, x, y, z) => {
  assert.ok(Math.abs(v.x - x) < 1e-6 && Math.abs(v.y - y) < 1e-6 && Math.abs(v.z - z) < 1e-6, `${v.toArray()} is not ${[x, y, z]}`);
};

test('a phone lying flat looks at the floor', () => {
  near(forward(deviceQuaternion(0, 0, 0, 0)), 0, -1, 0);
});

test('an upright phone looks straight ahead with its top up', () => {
  const q = deviceQuaternion(0, 90, 0, 0);
  near(forward(q), 0, 0, -1);
  near(up(q), 0, 1, 0);
});

test('a phone on its side in a headset looks level with the head up', () => {
  // Landscape with the screen turned 90°, phone upright in front of the eyes.
  const q = deviceQuaternion(0, 0, -90, 90);
  const f = forward(q);
  assert.ok(Math.abs(f.y) < 1e-6, 'looks level, not up or down');
  near(up(q), 0, 1, 0);
  const other = deviceQuaternion(0, 0, 90, -90);
  assert.ok(Math.abs(forward(other).y) < 1e-6);
  near(up(other), 0, 1, 0);
});

test('turning the head turns the view', () => {
  const a = heading(deviceQuaternion(0, 90, 0, 0));
  const b = heading(deviceQuaternion(30, 90, 0, 0));
  assert.ok(Math.abs(b - a - Math.PI / 6) < 1e-6, 'alpha turns about the vertical axis');
});

test('the first reading becomes straight ahead, wherever the player sits', () => {
  const listeners = {};
  const win = { addEventListener: (n, f) => { listeners[n] = f; }, removeEventListener: n => { delete listeners[n]; }, screen: { orientation: { angle: 90 } } };
  const t = new HeadTracker(win);
  return t.start().then(() => {
    listeners.deviceorientation({ alpha: 137, beta: 0, gamma: -90 });
    near(forward(t.quaternion), 0, 0, -1);
    near(up(t.quaternion), 0, 1, 0);
    listeners.deviceorientation({ alpha: 167, beta: 0, gamma: -90 });
    assert.ok(Math.abs(heading(t.quaternion) - Math.PI / 6) < 1e-6, 'then turns with the head');
    listeners.deviceorientation({ alpha: null, beta: 0, gamma: 0 });
    assert.equal(t.readings, 2, 'readings with no angles are skipped');
    t.recenter();
    listeners.deviceorientation({ alpha: 10, beta: 0, gamma: -90 });
    near(forward(t.quaternion), 0, 0, -1);
    t.stop();
    assert.equal(listeners.deviceorientation, undefined);
  });
});

test('on iPhones the sensor is asked for first, and a no stops VR', async () => {
  const win = { addEventListener() {}, removeEventListener() {}, DeviceOrientationEvent: { requestPermission: async () => 'denied' } };
  await assert.rejects(new HeadTracker(win).start(), /motion-denied/);
  win.DeviceOrientationEvent.requestPermission = async () => 'granted';
  await new HeadTracker(win).start();
});

test('screen angle from either browser property', () => {
  assert.equal(screenAngle({ screen: { orientation: { angle: -90 } } }), -90);
  assert.equal(screenAngle({ orientation: 90 }), 90);
  assert.equal(screenAngle({}), 0);
});
