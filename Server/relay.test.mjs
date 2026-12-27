import { test } from 'node:test';
import assert from 'node:assert/strict';
import { once, on } from 'node:events';
import { WebSocket } from 'ws';
import { startRelay } from './relay.mjs';

async function fixture(t, maxRooms, grace) {
  const server = startRelay({ port: 0, maxRooms, grace });
  await once(server, 'listening');
  t.after(async () => {
    for (const ws of server.clients) ws.terminate();
    await new Promise(resolve => server.close(resolve));
  });

  return async function client(mode = 'host', code = '', version = 4, resume) {
    const socket = new WebSocket('ws://127.0.0.1:' + server.address().port);
    const incoming = on(socket, 'message');
    async function next() {
      const { value: [bytes, binary] } = await incoming.next();
      return binary ? [...bytes] : JSON.parse(bytes.toString());
    }
    const send = packet => socket.send(Array.isArray(packet) ? Buffer.from(packet) : JSON.stringify(packet));
    await once(socket, 'open');
    send(resume || { op: 'open', mode, code, version });
    const room = await next();
    return { socket, room, next, send };
  };
}

test('rooms are independent, the host controls broadcast and unicast', { timeout: 5000 }, async t => {
  const client = await fixture(t);
  const a = await client(), b = await client();
  assert.match(a.room.code, /^[0-9]{6}$/);
  assert.notEqual(a.room.code, b.room.code);
  const playerA = await client('join', a.room.code), playerB = await client('join', b.room.code);
  assert.deepEqual(await a.next(), { op: 'join', id: 1 });
  assert.deepEqual(await b.next(), { op: 'join', id: 1 });
  a.send([255, 0, 7, 8]);
  b.send([1, 0, 3, 4]);
  assert.deepEqual(await playerA.next(), [0, 0, 7, 8]);
  assert.deepEqual(await playerB.next(), [0, 0, 3, 4]);
  a.socket.close();
  assert.deepEqual(await playerA.next(), { op: 'closed' });
  playerB.send([0, 3]);
  assert.deepEqual(await b.next(), [1, 3]);
});

test('quick queue fills eight seats, reuses free seats and skips locked rooms', { timeout: 5000 }, async t => {
  const client = await fixture(t);
  const host = await client('match');
  const peers = [];
  for (let id = 1; id <= 7; id++) {
    const player = await client('match');
    assert.equal(player.room.code, host.room.code);
    assert.equal(player.room.id, id);
    assert.deepEqual(await host.next(), { op: 'join', id });
    peers.push(player);
  }
  assert.equal((await client('join', host.room.code)).room.reason, 'full');
  const other = await client('match');
  assert.equal(other.room.id, 0);
  assert.notEqual(other.room.code, host.room.code);
  peers[1].socket.close();
  assert.deepEqual(await host.next(), { op: 'left', id: 2 });
  const late = await client('match');
  assert.equal(late.room.id, 2);
  assert.deepEqual(await host.next(), { op: 'join', id: 2 });
  host.send({ op: 'lock', ids: [1, 3, 4, 5, 6, 7] });
  assert.equal((await late.next()).reason, 'locked');
  assert.equal((await client('join', host.room.code)).room.reason, 'locked');
  assert.equal((await client('match')).room.code, other.room.code);
});

test('unknown room, incompatible protocol and non-host routing are rejected', { timeout: 5000 }, async t => {
  const client = await fixture(t, 1);
  assert.equal((await client('join', '999999')).room.reason, 'missing');
  assert.equal((await client('host', '', 1)).room.reason, 'version');
  const host = await client();
  assert.equal((await client()).room.reason, 'busy');
  const guest = await client('join', host.room.code);
  assert.equal((await host.next()).op, 'join');
  guest.send([255, 17]);
  assert.equal((await guest.next()).reason, 'bad_request');
  assert.deepEqual(await host.next(), { op: 'left', id: 1 });
  const replacement = await client('join', host.room.code);
  assert.equal((await host.next()).id, 1);
  replacement.send({ op: 'lock', ids: [] });
  assert.equal((await replacement.next()).reason, 'bad_request');
});

test('oversized game packet disconnects only its sender', { timeout: 5000 }, async t => {
  const client = await fixture(t);
  const host = await client();
  const guest = await client('join', host.room.code);
  assert.equal((await host.next()).op, 'join');
  guest.socket.send(Buffer.alloc(256 * 1024 + 7));
  assert.deepEqual(await host.next(), { op: 'left', id: 1 });
  const replacement = await client('join', host.room.code);
  assert.equal(replacement.room.id, 1);
});

test('a lost seat requires its original ticket, then expires', { timeout: 5000 }, async t => {
  const client = await fixture(t, 4, 350);
  const host = await client();
  const guest = await client('join', host.room.code);
  assert.equal((await host.next()).op, 'join');
  host.send({ op:'lock', ids:[1] });
  host.send([1,6]);
  assert.deepEqual(await guest.next(), [0,6]);
  guest.socket.terminate();
  assert.deepEqual(await host.next(), { op:'away', id:1 });
  const resume = token => client('', '', 4,
    {op:'resume', version:4, code:host.room.code, id:1, token});
  assert.equal((await resume(host.room.token)).room.reason, 'expired');
  const back = await resume(guest.room.token);
  assert.equal(back.room.op, 'resumed');
  assert.equal(back.room.id, 1);
  assert.deepEqual(await host.next(), { op:'back', id:1 });
  back.socket.terminate();
  assert.deepEqual(await host.next(), { op:'away', id:1 });
  assert.deepEqual(await host.next(), { op:'left', id:1 });
  assert.equal((await resume(guest.room.token)).room.reason, 'expired');
});

test('guests cannot set inventory, award items, report a hit or send impossible controls', { timeout: 5000 }, async t => {
  const client = await fixture(t);
  const host = await client();
  for (const item of [{cargo:{_0:1}}, {acquired:{}}, {hit:{}}, {lost:{}}, {start:{_0:1}},
                      {control:{tilt:[0,0], impulse:[2.3,1]}}, {pause:{_0:true}, frame:{}}]) {
    const guest = await client('join', host.room.code);
    assert.equal((await host.next()).op, 'join');
    guest.send([0,0,...Buffer.from(JSON.stringify(item))]);
    assert.equal((await guest.next()).reason,'bad_request');
    assert.equal((await host.next()).op, 'left');
  }
});
