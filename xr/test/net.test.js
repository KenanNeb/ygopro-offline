// The packet format shared with the game's server: framing, text fields and addresses.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { encodePacket, PacketSplitter, utf16, readUtf16, packets, serverUrl, parseYdk, Connection, CTOS, PRO_VERSION } from '../src/net.js';

test('a packet is its length, its type and its data', () => {
  assert.deepEqual([...encodePacket(0x12, Uint8Array.of(7, 8))], [3, 0, 0x12, 7, 8]);
  assert.deepEqual([...packets.simple(CTOS.HS_READY)], [1, 0, CTOS.HS_READY]);
});

test('the splitter joins packets cut across messages and splits ones sent together', () => {
  const a = encodePacket(1, Uint8Array.of(1, 2, 3));
  const b = encodePacket(2, Uint8Array.of(9));
  const both = new Uint8Array([...a, ...b]);
  const s = new PacketSplitter();
  assert.deepEqual(s.push(both.slice(0, 1)), []);
  assert.deepEqual(s.push(both.slice(1, 4)), []);
  const out = s.push(both.slice(4));
  assert.equal(out.length, 2);
  assert.deepEqual([out[0].type, [...out[0].data]], [1, [1, 2, 3]]);
  assert.deepEqual([out[1].type, [...out[1].data]], [2, [9]]);
  assert.deepEqual(s.push(new Uint8Array(0)), []);
});

test('names are UTF-16 in 20 units and come back the same', () => {
  const bytes = utf16('Kənan');
  assert.equal(bytes.length, 40);
  assert.equal(readUtf16(bytes), 'Kənan');
  assert.equal(readUtf16(utf16('x'.repeat(30))).length, 19);
});

test('joining sends the protocol version and the room password', () => {
  const p = packets.joinGame('abc');
  assert.equal(p[2], CTOS.JOIN_GAME);
  assert.equal(p[3] | (p[4] << 8), PRO_VERSION);
  assert.equal(readUtf16(p, 3 + 8), 'abc');
});

test('the deck goes as Main and Extra together, then the Side Deck', () => {
  const p = packets.updateDeck({ main: [1, 2], extra: [3], side: [4] });
  const v = new DataView(p.buffer, 3);
  assert.deepEqual([0, 1, 2, 3, 4, 5].map(i => v.getUint32(i * 4, true)), [3, 1, 1, 2, 3, 4]);
});

test('answers go as 4 bytes, little-endian', () => {
  assert.deepEqual([...packets.responseInt(0x10002)], [5, 0, CTOS.RESPONSE, 2, 0, 1, 0]);
  assert.deepEqual([...packets.responseInt(-1)].slice(3), [255, 255, 255, 255]);
  assert.deepEqual([...packets.tpResult(true)], [2, 0, CTOS.TP_RESULT, 1]);
});

test('a typed address gets the default port and the right scheme', () => {
  assert.equal(serverUrl('example.org'), 'ws://example.org:7911');
  assert.equal(serverUrl(' example.org:9000 ', true), 'wss://example.org:9000');
  assert.equal(serverUrl('wss://x.y/duel'), 'wss://x.y/duel');
});

test('a connection hands over whole packets and reports its end once', () => {
  let sock;
  class FakeSocket { constructor(url) { this.url = url; this.readyState = 0; this.sent = []; sock = this; } send(b) { this.sent.push(b); } close() { this.onclose?.(); } }
  const got = [], ends = [];
  const c = new Connection('ws://h:1', { WebSocketImpl: FakeSocket, onPacket: (t, d) => got.push([t, [...d]]), onClose: r => ends.push(r) });
  c.send(Uint8Array.of(1));
  assert.equal(sock.sent.length, 0, 'nothing is sent before the socket opens');
  sock.readyState = 1;
  c.send(Uint8Array.of(1));
  assert.equal(sock.sent.length, 1);
  sock.onmessage({ data: encodePacket(5, Uint8Array.of(1, 2)).buffer });
  assert.deepEqual(got, [[5, [1, 2]]]);
  sock.onerror();
  sock.onclose();
  assert.deepEqual(ends, ['error']);
});

test('a .ydk deck file gives its Main, Extra and Side Decks', () => {
  const d = parseYdk('#created by player\r\n#main\r\n100\r\n100\r\n#extra\r\n200\r\n!side\r\n300\r\n');
  assert.deepEqual(d, { main: [100, 100], extra: [200], side: [300] });
  assert.deepEqual(parseYdk('nothing').main, []);
});
