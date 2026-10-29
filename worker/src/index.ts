// Outhold co-op signalling: lets a host share a six-letter room code instead of trading long codes by hand.
// It only relays the two WebRTC setup codes between a host and a guest; game traffic never passes through
// it. Each room is a Durable Object holding a few pending joins in memory, and is forgotten after an hour.
//
//   POST /rooms                       host opens a room           → { room, key }
//   POST /rooms/:room/joins           guest posts its join code   → { ticket }
//   GET  /rooms/:room/joins?key=      host collects join codes    → { joins: [{ ticket, code }] }
//   PUT  /rooms/:room/joins/:ticket?key=  host posts the reply     → 204
//   GET  /rooms/:room/joins/:ticket   guest collects the reply     → { reply } or 204 while waiting
//
// Only the host holds the room key, so only the host reads join codes and posts replies.

export interface Env {
  ROOMS: DurableObjectNamespace;
  /** The game's own origin, the only page allowed to call this worker (for example https://outhold.pages.dev). */
  ALLOWED_ORIGIN: string;
}

/** A WebRTC setup code is about 1 KB; anything much larger isn't one. */
const MAX_CODE = 8 * 1024;
/** Joins waiting for the host at once; more are refused until the host catches up. */
const MAX_PENDING = 8;
const ROOM_TTL_MS = 60 * 60 * 1000;
/** No I, O, 0 or 1: room codes are read aloud and typed. */
const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

function cors(env: Env): Record<string, string> {
  return { 'Access-Control-Allow-Origin': env.ALLOWED_ORIGIN, 'Access-Control-Allow-Methods': 'GET, POST, PUT', 'Access-Control-Allow-Headers': 'Content-Type' };
}

function json(env: Env, body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json', ...cors(env) } });
}

function error(env: Env, status: number, message: string): Response {
  return json(env, { error: message }, status);
}

function randomCode(n: number): string {
  const bytes = crypto.getRandomValues(new Uint8Array(n));
  return [...bytes].map((b) => ALPHABET[b % ALPHABET.length]).join('');
}

/** The body as a setup code, or null if it isn't one. */
async function readCode(req: Request): Promise<string | null> {
  const text = await req.text();
  if (text.length === 0 || text.length > MAX_CODE || !/^[A-Za-z0-9_-]+$/.test(text)) return null;
  return text;
}

export default {
  async fetch(req: Request, env: Env): Promise<Response> {
    if (req.headers.get('Origin') !== env.ALLOWED_ORIGIN) return new Response('Forbidden', { status: 403 });
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors(env) });
    const url = new URL(req.url);
    const parts = url.pathname.split('/').filter(Boolean);
    if (parts[0] !== 'rooms') return error(env, 404, 'Not found');
    if (parts.length === 1 && req.method === 'POST') {
      const room = randomCode(6);
      const stub = env.ROOMS.get(env.ROOMS.idFromName(room));
      return stub.fetch(new Request(`https://room/${room}/open`, { method: 'POST' }));
    }
    const room = parts[1];
    if (!room || !/^[A-HJ-NP-Z2-9]{6}$/.test(room)) return error(env, 400, 'That is not a room code.');
    const stub = env.ROOMS.get(env.ROOMS.idFromName(room));
    return stub.fetch(new Request(`https://room/${parts.slice(1).join('/')}${url.search}`, req));
  },
};

interface Join {
  code: string;
  reply: string | null;
  collected: boolean;
}

export class Room {
  private key: string | null = null;
  private readonly joins = new Map<string, Join>();
  private touched = Date.now();

  constructor(
    private readonly state: DurableObjectState,
    private readonly env: Env,
  ) {}

  async fetch(req: Request): Promise<Response> {
    const env = this.env;
    if (Date.now() - this.touched > ROOM_TTL_MS) {
      this.key = null;
      this.joins.clear();
    }
    this.touched = Date.now();
    const url = new URL(req.url);
    const [, action, ticket] = url.pathname.split('/').filter(Boolean);
    const isHost = this.key !== null && url.searchParams.get('key') === this.key;

    if (action === 'open' && req.method === 'POST') {
      if (this.key !== null) return error(env, 409, 'Room code clash; try again.');
      this.key = randomCode(24);
      return json(env, { room: url.pathname.split('/')[1], key: this.key }, 201);
    }
    if (this.key === null) return error(env, 404, 'No room with that code. Check it with the host.');
    if (action !== 'joins') return error(env, 404, 'Not found');

    if (!ticket && req.method === 'POST') {
      if ([...this.joins.values()].filter((j) => !j.collected).length >= MAX_PENDING) return error(env, 429, 'The host has too many joins waiting; try again in a minute.');
      const code = await readCode(req);
      if (!code) return error(env, 400, 'That is not a join code.');
      const t = randomCode(12);
      this.joins.set(t, { code, reply: null, collected: false });
      return json(env, { ticket: t }, 201);
    }
    if (!ticket && req.method === 'GET') {
      if (!isHost) return error(env, 403, 'Only the host reads join codes.');
      const waiting = [...this.joins.entries()].filter(([, j]) => !j.collected);
      for (const [, j] of waiting) j.collected = true;
      return json(env, { joins: waiting.map(([t, j]) => ({ ticket: t, code: j.code })) });
    }
    const join = ticket ? this.joins.get(ticket) : undefined;
    if (!join) return error(env, 404, 'No such join.');
    if (req.method === 'PUT') {
      if (!isHost) return error(env, 403, 'Only the host replies.');
      const reply = await readCode(req);
      if (!reply) return error(env, 400, 'That is not a reply code.');
      join.reply = reply;
      return new Response(null, { status: 204, headers: cors(env) });
    }
    if (req.method === 'GET') {
      if (join.reply === null) return new Response(null, { status: 204, headers: cors(env) });
      this.joins.delete(ticket as string);
      return json(env, { reply: join.reply });
    }
    return error(env, 405, 'Method not allowed');
  }
}
