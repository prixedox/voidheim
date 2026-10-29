// Co-op messages between the host (who owns the world) and up to four guests (who bring a character). Every
// message travels as JSON over a WebRTC data channel and is checked on arrival: a guest is a trust boundary,
// so the host rejects anything malformed, out of range or too large, with the reason, before it acts on it.
import { DAMAGE_TYPES, type Damage } from '../sim/gear';
import { pieceState, placed } from '../sim/save';
import type { PieceState } from '../sim/stations';
import type { NetworkSummary } from '../sim/power';
import type { PlacedPiece } from '../sim/build';
import { BOSS_IDS, type BossId } from '../sim/bosses';
import { TERRAFORM_MODES, type TerraformMode } from '../sim/terraform';

export const PROTOCOL_VERSION = 1;
/** The host and four guests. */
export const MAX_PLAYERS = 5;
/** Larger messages from a guest are refused unread. */
export const MAX_GUEST_MESSAGE = 4096;
/** The pilot's animation loops a guest may report. */
export const PLAYER_CLIPS = ['idle', 'move', 'run', 'idle_armed', 'idle_gun', 'run_back', 'run_left', 'run_right'] as const;
export type PlayerClip = (typeof PLAYER_CLIPS)[number];

/** Where a player stands and what they're doing, as others see it. */
export interface PlayerPose {
  x: number;
  y: number;
  z: number;
  facing: number;
  clip: PlayerClip;
  alive: boolean;
}

export type GuestMessage =
  | { t: 'hello'; version: number; name: string }
  | ({ t: 'pose' } & PlayerPose)
  | { t: 'place'; piece: PlacedPiece; y: number }
  | { t: 'dismantle'; piece: PlacedPiece; y: number }
  | { t: 'deplete'; node: number }
  | { t: 'hit'; enemy: number; damage: Damage; stagger: number }
  | { t: 'door'; piece: PlacedPiece; y: number; open: boolean }
  | ({ t: 'brush' } & Stroke)
  /** A guest driving rover number `rover` (in base order) has it here. */
  | ({ t: 'drive'; rover: number } & RoverPose)
  | { t: 'chest'; site: number; room: number }
  /** A guest changed a station's contents; `base` is stateHash of the state the change started from. */
  | { t: 'state'; piece: PlacedPiece; y: number; base: number; state: PieceState | null };

/** A short fingerprint of a piece's state (or anything else), so an edit can say which state it was made against. */
export function stateHash(state: unknown): number {
  const s = JSON.stringify(state ?? null);
  let h = 2166136261;
  for (let i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 16777619);
  return h >>> 0;
}

export interface RoverPose {
  x: number;
  z: number;
  heading: number;
}

/** In snapshots: who is driving it (a player id), or -1. */
export interface RoverView extends RoverPose {
  driver: number;
}

export interface PieceStatus {
  piece: PlacedPiece;
  y: number;
  state: PieceState | null;
  powered: boolean;
  /** Power pieces: their network's totals, for the station panel. */
  network: NetworkSummary | null;
}

/** One stroke of the terraformer; every player applies the same strokes in the host's order. */
export interface Stroke {
  mode: TerraformMode;
  x: number;
  z: number;
  target: number;
}

export interface RemotePlayer extends PlayerPose {
  id: number;
  name: string;
}

export interface CreatureView {
  id: number;
  kind: string;
  x: number;
  y: number;
  z: number;
  rot: number;
  hp: number;
  maxHp: number;
  moving: boolean;
}

export type HostMessage =
  /** `world` is the host's save as JSON, read with parseSave like any save. */
  | { t: 'welcome'; id: number; world: string; at: { x: number; y: number; z: number } }
  | { t: 'refuse'; reason: string }
  | { t: 'snap'; time: number; weather: string; players: RemotePlayer[]; creatures: CreatureView[]; died: number[]; apexes: BossId[]; rovers: RoverView[] }
  | { t: 'door'; piece: PlacedPiece; y: number; open: boolean }
  | ({ t: 'brush'; yours: boolean } & Stroke)
  | { t: 'states'; pieces: PieceStatus[] }
  | { t: 'chest'; site: number; room: number }
  /** `yours`: this player asked for it, so they pay (or get the refund). */
  | { t: 'built'; piece: PlacedPiece; y: number; hp: number; yours: boolean }
  | { t: 'removed'; piece: PlacedPiece; y: number; yours: boolean }
  | { t: 'node'; node: number; respawnAt: number | null }
  | { t: 'kill'; enemy: number; drops: [string, number][] }
  | { t: 'hurt'; damage: Damage; by: string }
  | { t: 'poison'; seconds: number }
  | { t: 'left'; id: number };

/** Thrown for any message that fails its checks; the text says which field and why. */
export class BadMessage extends Error {}

function bad(path: string, expected: string): never {
  throw new BadMessage(`${path} should be ${expected}`);
}

function record(v: unknown, path: string): Record<string, unknown> {
  if (typeof v !== 'object' || v === null || Array.isArray(v)) bad(path, 'an object');
  return v as Record<string, unknown>;
}

/** A finite number within ±`limit`. */
function num(v: unknown, path: string, limit = 1e6): number {
  if (typeof v !== 'number' || !Number.isFinite(v) || Math.abs(v) > limit) bad(path, `a number within ±${limit}`);
  return v;
}

function int(v: unknown, path: string, max: number): number {
  if (typeof v !== 'number' || !Number.isInteger(v) || v < 0 || v > max) bad(path, `a whole number in 0..${max}`);
  return v;
}

function bool(v: unknown, path: string): boolean {
  if (typeof v !== 'boolean') bad(path, 'true or false');
  return v;
}

function text(v: unknown, path: string, max: number): string {
  // eslint-disable-next-line no-control-regex
  if (typeof v !== 'string' || v.length === 0 || v.length > max || /[\u0000-\u001f]/.test(v)) bad(path, `1..${max} printable characters`);
  return v;
}

function network(v: unknown, path: string): NetworkSummary {
  const o = record(v, path);
  const n = (k: string) => num(o[k], `${path}.${k}`, 1e9);
  return { supply: n('supply'), demand: n('demand'), served: n('served'), stored: n('stored'), capacity: n('capacity') };
}

/** A station state checked like a save's, for the piece kind it belongs to. */
function state(v: unknown, path: string, p: PlacedPiece): PieceState | null {
  if (v === null) return null;
  try {
    return pieceState(v, path, p.kind) ?? null;
  } catch (err) {
    throw new BadMessage((err as Error).message.replace(/^Invalid save: /, ''));
  }
}

/** A save-style piece placement, with its errors reported as message errors. */
function piece(v: unknown, path: string): PlacedPiece {
  let p: PlacedPiece;
  try {
    p = placed(v, path);
  } catch (err) {
    throw new BadMessage((err as Error).message.replace(/^Invalid save: /, ''));
  }
  num(p.x, `${path}.x`);
  num(p.z, `${path}.z`);
  return p;
}

function damage(v: unknown, path: string): Damage {
  const o = record(v, path);
  const out: Damage = {};
  for (const [k, n] of Object.entries(o)) {
    if (!(DAMAGE_TYPES as string[]).includes(k)) bad(`${path}.${k}`, `one of ${DAMAGE_TYPES.join(', ')}`);
    const d = num(n, `${path}.${k}`, 10000);
    if (d < 0) bad(`${path}.${k}`, 'not negative');
    out[k as keyof Damage] = d;
  }
  return out;
}

function stroke(o: Record<string, unknown>): Stroke {
  if (!(TERRAFORM_MODES as unknown[]).includes(o.mode)) bad('mode', `one of ${TERRAFORM_MODES.join(', ')}`);
  return { mode: o.mode as TerraformMode, x: num(o.x, 'x'), z: num(o.z, 'z'), target: num(o.target, 'target', 10000) };
}

function pose(o: Record<string, unknown>, path = ''): PlayerPose {
  const clip = o.clip;
  if (typeof clip !== 'string' || !(PLAYER_CLIPS as readonly string[]).includes(clip)) bad(`${path}clip`, `one of ${PLAYER_CLIPS.join(', ')}`);
  return {
    x: num(o.x, `${path}x`), y: num(o.y, `${path}y`), z: num(o.z, `${path}z`), facing: num(o.facing, `${path}facing`, 100),
    clip: clip as PlayerClip, alive: bool(o.alive, `${path}alive`),
  };
}

function parse(raw: string): Record<string, unknown> {
  let v: unknown;
  try {
    v = JSON.parse(raw);
  } catch (err) {
    throw new BadMessage(`not JSON (${(err as Error).message})`);
  }
  return record(v, 'message');
}

function list(v: unknown, path: string): unknown[] {
  if (!Array.isArray(v)) bad(path, 'a list');
  return v;
}

/** Check a guest's message on the host. Throws BadMessage with the reason when it fails. */
export function parseGuestMessage(raw: string): GuestMessage {
  if (raw.length > MAX_GUEST_MESSAGE) bad('message', `at most ${MAX_GUEST_MESSAGE} characters`);
  const o = parse(raw);
  switch (o.t) {
    case 'hello':
      return { t: 'hello', version: int(o.version, 'version', 1000), name: text(o.name, 'name', 24) };
    case 'pose':
      return { t: 'pose', ...pose(o) };
    case 'place':
      return { t: 'place', piece: piece(o.piece, 'piece'), y: num(o.y, 'y') };
    case 'dismantle':
      return { t: 'dismantle', piece: piece(o.piece, 'piece'), y: num(o.y, 'y') };
    case 'deplete':
      return { t: 'deplete', node: int(o.node, 'node', 1e6) };
    case 'hit':
      return { t: 'hit', enemy: int(o.enemy, 'enemy', 1e9), damage: damage(o.damage, 'damage'), stagger: num(o.stagger, 'stagger', 10) };
    case 'door':
      return { t: 'door', piece: piece(o.piece, 'piece'), y: num(o.y, 'y'), open: bool(o.open, 'open') };
    case 'brush':
      return { t: 'brush', ...stroke(o) };
    case 'chest':
      return { t: 'chest', site: int(o.site, 'site', 1e6), room: int(o.room, 'room', 1000) };
    case 'drive':
      return { t: 'drive', rover: int(o.rover, 'rover', 1000), x: num(o.x, 'x'), z: num(o.z, 'z'), heading: num(o.heading, 'heading', 1e4) };
    case 'state': {
      const p = piece(o.piece, 'piece');
      return { t: 'state', piece: p, y: num(o.y, 'y'), base: int(o.base, 'base', 0xffffffff), state: state(o.state, 'state', p) };
    }
    default:
      return bad('t', 'hello, pose, place, dismantle, deplete, hit, door or brush');
  }
}

/**
 * Check the host's message on a guest. The host is trusted with the world, but a broken or mismatched host
 * should fail loudly here rather than deep in the game.
 */
export function parseHostMessage(raw: string): HostMessage {
  const o = parse(raw);
  switch (o.t) {
    case 'welcome': {
      if (typeof o.world !== 'string') bad('world', 'a save as JSON text');
      const at = record(o.at, 'at');
      return { t: 'welcome', id: int(o.id, 'id', MAX_PLAYERS), world: o.world, at: { x: num(at.x, 'at.x'), y: num(at.y, 'at.y'), z: num(at.z, 'at.z') } };
    }
    case 'refuse':
      return { t: 'refuse', reason: text(o.reason, 'reason', 200) };
    case 'snap':
      return {
        t: 'snap', time: num(o.time, 'time', 1e9), weather: text(o.weather, 'weather', 24),
        players: list(o.players, 'players').map((p, i) => {
          const r = record(p, `players[${i}]`);
          return { id: int(r.id, `players[${i}].id`, MAX_PLAYERS), name: text(r.name, `players[${i}].name`, 24), ...pose(r, `players[${i}].`) };
        }),
        creatures: list(o.creatures, 'creatures').map((c, i) => {
          const r = record(c, `creatures[${i}]`);
          const p = `creatures[${i}].`;
          return {
            id: int(r.id, `${p}id`, 1e9), kind: text(r.kind, `${p}kind`, 40),
            x: num(r.x, `${p}x`), y: num(r.y, `${p}y`), z: num(r.z, `${p}z`), rot: num(r.rot, `${p}rot`, 100),
            hp: num(r.hp, `${p}hp`), maxHp: num(r.maxHp, `${p}maxHp`), moving: bool(r.moving, `${p}moving`),
          };
        }),
        died: list(o.died, 'died').map((d, i) => int(d, `died[${i}]`, 1e9)),
        apexes: list(o.apexes, 'apexes').map((b, i) => {
          if (!(BOSS_IDS as readonly unknown[]).includes(b)) bad(`apexes[${i}]`, `one of ${BOSS_IDS.join(', ')}`);
          return b as BossId;
        }),
        rovers: list(o.rovers, 'rovers').map((v, i) => {
          const r = record(v, `rovers[${i}]`);
          return {
            x: num(r.x, `rovers[${i}].x`), z: num(r.z, `rovers[${i}].z`), heading: num(r.heading, `rovers[${i}].heading`, 1e4),
            driver: r.driver === -1 ? -1 : int(r.driver, `rovers[${i}].driver`, MAX_PLAYERS),
          };
        }),
      };
    case 'door':
      return { t: 'door', piece: piece(o.piece, 'piece'), y: num(o.y, 'y'), open: bool(o.open, 'open') };
    case 'brush':
      return { t: 'brush', yours: bool(o.yours, 'yours'), ...stroke(o) };
    case 'chest':
      return { t: 'chest', site: int(o.site, 'site', 1e6), room: int(o.room, 'room', 1000) };
    case 'states':
      return {
        t: 'states',
        pieces: list(o.pieces, 'pieces').map((v, i) => {
          const r = record(v, `pieces[${i}]`);
          const p = piece(r.piece, `pieces[${i}].piece`);
          return {
            piece: p, y: num(r.y, `pieces[${i}].y`), state: state(r.state, `pieces[${i}].state`, p), powered: bool(r.powered, `pieces[${i}].powered`),
            network: r.network === null ? null : network(r.network, `pieces[${i}].network`),
          };
        }),
      };
    case 'built':
      return { t: 'built', piece: piece(o.piece, 'piece'), y: num(o.y, 'y'), hp: num(o.hp, 'hp'), yours: bool(o.yours, 'yours') };
    case 'removed':
      return { t: 'removed', piece: piece(o.piece, 'piece'), y: num(o.y, 'y'), yours: bool(o.yours, 'yours') };
    case 'node':
      return { t: 'node', node: int(o.node, 'node', 1e6), respawnAt: o.respawnAt === null ? null : num(o.respawnAt, 'respawnAt', 1e9) };
    case 'kill':
      return {
        t: 'kill', enemy: int(o.enemy, 'enemy', 1e9),
        drops: list(o.drops, 'drops').map((d, i) => {
          const pair = list(d, `drops[${i}]`);
          return [text(pair[0], `drops[${i}][0]`, 40), int(pair[1], `drops[${i}][1]`, 1e6)] as [string, number];
        }),
      };
    case 'hurt':
      return { t: 'hurt', damage: damage(o.damage, 'damage'), by: text(o.by, 'by', 60) };
    case 'poison':
      return { t: 'poison', seconds: num(o.seconds, 'seconds', 600) };
    case 'left':
      return { t: 'left', id: int(o.id, 'id', MAX_PLAYERS) };
    default:
      return bad('t', 'a known host message');
  }
}
