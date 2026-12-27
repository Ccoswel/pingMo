import { randomInt, randomUUID } from 'node:crypto';
import { pathToFileURL } from 'node:url';
import { WebSocket, WebSocketServer } from 'ws';

const VERSION = 4;
const PLAYERS = 8;
const MAX_PACKET = 256 * 1024 + 6;
const MAX_QUEUE = 2 * 1024 * 1024;
const actions = new Set(['hello', 'ready', 'control', 'dig', 'requestDig', 'proof', 'acceptedOre', 'receipt', 'pause', 'end']);

// A guest can submit input and receipts, never a frame, an award, a score or a hit.
function validInput(bytes) {
  if (!bytes.length || bytes.length > 112 * 1024) return false;
  let decoded;
  try { decoded = JSON.parse(bytes.toString('utf8')); } catch { return false; }
  if (!decoded || typeof decoded !== 'object' || Array.isArray(decoded)) return false;
  const keys = Object.keys(decoded);
  if (keys.length !== 1 || !actions.has(keys[0])) return false;
  const action = keys[0], args = decoded[action];
  if (action !== 'proof' && bytes.length > 4096) return false;
  if (!args || typeof args !== 'object' || Array.isArray(args)) return false;
  if (action === 'end') return args._0 === 'leave';
  if (action === 'control') {
    const vector = a => Array.isArray(a) && a.length === 2 && a.every(Number.isFinite)
      && Math.hypot(a[0], a[1]) < 1.05;
    return vector(args.tilt) && vector(args.impulse);
  }
  if (action === 'proof') return Array.isArray(args.samples) && args.samples.length <= 1800;
  return true;
}

export function startRelay({ host = '127.0.0.1', port = 8787, maxRooms = 256, grace = 11000 } = {}) {
  const rooms = new Map();
  const server = new WebSocketServer({
    host, port, maxPayload: MAX_PACKET, perMessageDeflate: false,
    verifyClient: ({ origin }) => !origin,
  });

  function send(socket, message) {
    if (!socket || socket.readyState !== WebSocket.OPEN) return;
    if (socket.bufferedAmount > MAX_QUEUE) return socket.terminate();
    socket.send(Buffer.isBuffer(message) ? message : JSON.stringify(message));
  }
  function reject(socket, reason) {
    socket.rejected = true;
    send(socket, { op: 'error', reason });
    socket.close(1008);
  }
  function counterparts(seat) {
    return seat.id === 0 ? seat.room.seats.slice(1).filter(Boolean) : [seat.room.seats[0]];
  }
  function notify(seat, op) {
    for (const peer of counterparts(seat)) send(peer?.socket, { op, id: seat.id });
  }
  function leave(seat) {
    const room = seat.room;
    clearTimeout(seat.timer);
    if (room.seats[seat.id] !== seat) return;
    room.seats[seat.id] = null;
    if (seat.id !== 0) return notify(seat, 'left');
    rooms.delete(room.code);
    for (const guest of room.seats) {
      if (!guest) continue;
      clearTimeout(guest.timer);
      room.seats[guest.id] = null;
      send(guest.socket, { op: 'closed' });
      guest.socket?.close(1000);
    }
  }

  function disconnect(socket, code) {
    const seat = socket.seat;
    if (!seat || seat.socket !== socket || seat.room.seats[seat.id] !== seat) return;
    seat.socket = null;
    if (!seat.room.locked || code === 1000 || socket.rejected) return leave(seat);
    notify(seat, 'away');
    seat.timer = setTimeout(() => leave(seat), grace);
    seat.timer.unref();
  }

  function resume(socket, request) {
    const room = rooms.get(request.code);
    const seat = Number.isInteger(request.id) && room?.locked && room.seats[request.id];
    if (!seat || typeof request.token !== 'string' || request.token !== seat.token) {
      return reject(socket, 'expired');
    }
    clearTimeout(seat.timer);
    const old = seat.socket;
    socket.seat = seat;
    seat.socket = socket;
    old?.terminate();
    const peers = counterparts(seat);
    send(socket, { op:'resumed', version:VERSION, id:seat.id, ids:peers.map(p => p.id),
      away:peers.filter(p => !p.socket).map(p => p.id) });
    notify(seat, 'back');
  }

  function open(socket, request) {
    if (request.version !== VERSION) return reject(socket, 'version');
    if (request.op === 'resume') return resume(socket, request);
    if (request.op !== 'open') return reject(socket, 'bad_request');
    const quick = request.mode === 'match';
    let room;
    if (request.mode === 'join') {
      if (typeof request.code !== 'string') return reject(socket, 'missing');
      room = rooms.get(request.code);
      if (!room) return reject(socket, 'missing');
    } else if (quick) {
      room = [...rooms.values()].find(r => r.quick && !r.locked && r.seats.includes(null));
    } else if (request.mode !== 'host') return reject(socket, 'bad_request');
    if (!room) {
      if (rooms.size >= maxRooms) return reject(socket, 'busy');
      let code;
      do { code = String(randomInt(100000, 1000000)); } while (rooms.has(code));
      room = { code, quick, seats: Array(PLAYERS).fill(null), locked: false };
      rooms.set(code, room);
    }
    if (room.locked) return reject(socket, 'locked');
    const id = room.seats.indexOf(null);
    if (id === -1) return reject(socket, 'full');
    const seat = { room, id, socket, token:randomUUID() };
    room.seats[id] = seat;
    socket.seat = seat;
    send(socket, { op:'room', code:room.code, version:VERSION, id, token:seat.token });
    if (id !== 0) notify(seat, 'join');
  }

  function control(socket, bytes) {
    if (bytes.length > 1024) return reject(socket, 'bad_request');
    let request;
    try { request = JSON.parse(bytes.toString('utf8')); }
    catch { return reject(socket, 'bad_request'); }
    if (!request || typeof request !== 'object') return reject(socket, 'bad_request');
    if (!socket.seat) return open(socket, request);
    const { id, room } = socket.seat;
    if (id !== 0 || request.op !== 'lock' || !Array.isArray(request.ids) || request.ids.length > 7 ||
        !request.ids.every(i => Number.isInteger(i) && i > 0 && i < PLAYERS)) return reject(socket, 'bad_request');
    room.locked = true;
    for (const peer of room.seats.slice(1)) {
      if (peer && !request.ids.includes(peer.id)) {
        leave(peer);
        if (peer.socket) reject(peer.socket, 'locked');
      }
    }
  }

  function forward(socket, packet) {
    const seat = socket.seat;
    if (!seat || packet.length < 2 || seat.socket !== socket) return reject(socket, 'bad_request');
    const { id, room } = seat;
    const target = packet[0], kind = packet[1];
    if ((kind === 1 && packet.length < 6) || (kind === 2 && packet.length !== 6) ||
        (kind >= 3 && packet.length !== 2) || kind > 6) return reject(socket, 'bad_request');
    if (id !== 0) {
      if (target !== 0 || kind > 4 || (kind < 2 && !validInput(packet.subarray(kind === 1 ? 6 : 2)))) {
        return reject(socket, 'bad_request');
      }
    }
    // Replace destination by the actual sender. The token never goes to another player.
    packet[0] = id;
    if (id !== 0) send(room.seats[0]?.socket, packet);
    else if (target === 255) {
      for (const peer of room.seats.slice(1)) send(peer?.socket, packet);
    } else if (target > 0 && target < PLAYERS) send(room.seats[target]?.socket, packet);
    else reject(socket, 'bad_request');
  }

  server.on('connection', socket => {
    const hello = setTimeout(() => { if (!socket.seat) socket.terminate(); }, 12000);
    let since = Date.now(), count = 0, bytes = 0;
    socket.alive = true;
    socket.on('pong', () => { socket.alive = true; });
    socket.on('message', (packet, binary) => {
      if (socket.readyState !== WebSocket.OPEN) return;
      const now = Date.now();
      if (now - since >= 1000) { since = now; count = 0; bytes = 0; }
      bytes += packet.length;
      const factor = socket.seat?.id === 0 ? 7 : 1;
      if (++count > 200 * factor || bytes > 2 * 1024 * 1024 * factor) return reject(socket, 'busy');
      if (binary) forward(socket, packet);
      else control(socket, packet);
    });
    socket.on('close', code => { clearTimeout(hello); disconnect(socket, code); });
    socket.on('error', () => socket.terminate());
  });

  const pulse = setInterval(() => {
    for (const socket of server.clients) {
      if (!socket.alive) { socket.terminate(); continue; }
      socket.alive = false;
      if (socket.readyState === WebSocket.OPEN) socket.ping();
    }
  }, 3500);
  server.on('close', () => {
    clearInterval(pulse);
    for (const room of rooms.values()) for (const seat of room.seats) clearTimeout(seat?.timer);
    rooms.clear();
  });
  return server;
}

if (process.argv[1] && pathToFileURL(process.argv[1]).href === import.meta.url) {
  const host = process.env.HOST || '127.0.0.1';
  const port = Number(process.env.PORT || 8787);
  const server = startRelay({ host, port });
  server.on('listening', () => console.log('pingMo relay listening on ' + host + ':' + server.address().port));
  function shutdown() {
    for (const socket of server.clients) socket.close(1001);
    server.close();
  }
  process.once('SIGINT', shutdown);
  process.once('SIGTERM', shutdown);
}
