// Co-op sessions. The host's game owns the world: the clock, weather, creatures, pieces and harvested nodes.
// Each guest runs the same game on a copy of that world with their own character (vitals, inventory, gear,
// research), shows the host's creatures as mirrors, and asks the host to change anything shared. The host
// checks every request (see net/protocol.ts) and tells everyone what changed.
import * as THREE from 'three';
import { acceptJoin, type Link } from '../net/link';
import {
  BadMessage, MAX_PLAYERS, parseGuestMessage, parseHostMessage, PROTOCOL_VERSION,
  stateHash, type CreatureView, type GuestMessage, type HostMessage, type PieceStatus, type PlayerPose, type RemotePlayer, type Stroke,
} from '../net/protocol';
import { PIECES, type PlacedPiece } from '../sim/build';
import { ITEMS, type Item } from '../sim/items';
import type { Damage } from '../sim/gear';
import type { BuiltPiece } from './base';
import type { PlayerTarget } from './enemies';
import type { Game } from './game';
import { RemotePlayers } from './remote';
import type { WeatherKind } from './weather';

/** Snapshots per second. */
const SNAP_RATE = 15;
/** Station states and power go out this often, only what changed (seconds). */
const STATES_EVERY = 0.5;
/** How far from where a guest stands they may build, dismantle or harvest (metres). */
const REACH = 24;
/** How far a guest's hits and shots may land from them (metres). */
const HIT_REACH = 60;
/** Creatures further than this from a guest aren't in their snapshot (metres). */
const VIEW = 160;
const WEATHERS: WeatherKind[] = ['clear', 'dust', 'spores', 'acid_rain', 'blizzard', 'shard_storm'];

const samePiece = (a: PlacedPiece, b: PlacedPiece) => a.kind === b.kind && a.rot === b.rot && Math.abs(a.x - b.x) < 0.01 && Math.abs(a.z - b.z) < 0.01;

/** The player's own pose, as others should see it. */
function poseOf(g: Game): PlayerPose {
  const clip = g.avatar.animator.clip;
  return { x: g.pos.x, y: g.pos.y, z: g.pos.z, facing: g.facing, clip, alive: g.deadFor === null };
}

interface Guest {
  id: number;
  name: string;
  link: Link;
  pose: PlayerPose;
  pos: THREE.Vector3;
  target: PlayerTarget;
}

export class HostSession {
  readonly role = 'host';
  private readonly guests = new Map<number, Guest>();
  /** Where each guest was when they left, by name, so rejoining puts them back. */
  private readonly lastSeen = new Map<string, PlayerPose>();
  private readonly remotes: RemotePlayers;
  private snapTimer = 0;
  private statesTimer = 0;
  /** What each piece's state and power looked like when last sent. */
  private sentStates = new Map<BuiltPiece, number>();
  private died: number[] = [];
  /** Which guest last drove each rover, and when (ms). */
  private readonly drivers = new Map<BuiltPiece, { guest: Guest; at: number }>();
  /** Set while handling a guest's request, so the change is reported to them as theirs. */
  private requester: Guest | null = null;

  constructor(private readonly g: Game) {
    this.remotes = new RemotePlayers(g.world.scene);
    g.base.onChange = (change, p) => this.pieceChanged(change, p);
    g.world.onDeplete = (node, respawnAt) => this.broadcast({ t: 'node', node, respawnAt });
    g.enemies.onDied = (e) => this.died.push(e.id);
  }

  players(): string[] {
    return [...this.guests.values()].map((x) => x.name);
  }

  /** Turn a guest's join code into the reply code they need; they're in once it connects and says hello. */
  async accept(joinCode: string): Promise<string> {
    const { code, link } = await acceptJoin(joinCode);
    void link.then((l) => this.greet(l), (err: Error) => this.g.hud.message(`A guest couldn't connect: ${err.message}`));
    return code;
  }

  private greet(link: Link): void {
    let guest: Guest | null = null;
    link.onClose = () => {
      if (guest) this.leave(guest);
    };
    link.onMessage = (raw) => {
      let msg: GuestMessage;
      try {
        msg = parseGuestMessage(raw);
      } catch (err) {
        if (!(err instanceof BadMessage)) throw err;
        // A broken or hostile client: say why, and let it go.
        this.g.hud.message(`${guest?.name ?? 'A guest'} sent a bad message (${err.message}) and was disconnected.`);
        this.refuse(link, `Your game sent a bad message: ${err.message}`);
        return;
      }
      if (!guest) {
        guest = this.admit(link, msg);
        return;
      }
      this.handle(guest, msg);
    };
  }

  private refuse(link: Link, reason: string): void {
    this.send(link, { t: 'refuse', reason });
    // Let the refusal arrive before the channel goes.
    setTimeout(() => link.close(), 500);
  }

  private admit(link: Link, msg: GuestMessage): Guest | null {
    if (msg.t !== 'hello') {
      this.refuse(link, 'Say hello first.');
      return null;
    }
    if (msg.version !== PROTOCOL_VERSION) {
      this.refuse(link, `The host runs co-op version ${PROTOCOL_VERSION}, you run ${msg.version}. Update both games.`);
      return null;
    }
    if (this.guests.size >= MAX_PLAYERS - 1) {
      this.refuse(link, `The world is full (${MAX_PLAYERS} of ${MAX_PLAYERS} players).`);
      return null;
    }
    if ([...this.guests.values()].some((x) => x.name === msg.name)) {
      this.refuse(link, `Someone called ${msg.name} is already here. Pick another name.`);
      return null;
    }
    let id = 1;
    while (this.guests.has(id)) id++;
    const g = this.g;
    const at = this.lastSeen.get(msg.name) ?? { x: g.pos.x + 2, y: g.pos.y, z: g.pos.z + 2, facing: 0, clip: 'idle' as const, alive: true };
    const pos = new THREE.Vector3(at.x, at.y, at.z);
    const guest: Guest = {
      id, name: msg.name, link, pose: { ...at }, pos,
      target: {
        pos, alive: true, calm: true, stealth: 1,
        hit: (damage: Damage, by: string) => this.send(link, { t: 'hurt', damage, by }),
        poison: (seconds: number) => this.send(link, { t: 'poison', seconds }),
      },
    };
    this.guests.set(id, guest);
    this.send(link, { t: 'welcome', id, world: JSON.stringify(g.saveData()), at: { x: at.x, y: at.y, z: at.z } });
    this.send(link, { t: 'states', pieces: g.base.pieces.filter(hasStatus).map((p) => statusOf(p, g)) });
    g.hud.message(`${msg.name} joined (${this.guests.size + 1} of ${MAX_PLAYERS}).`);
    return guest;
  }

  private leave(guest: Guest): void {
    if (this.guests.get(guest.id) !== guest) return;
    this.guests.delete(guest.id);
    this.lastSeen.set(guest.name, guest.pose);
    this.remotes.drop(guest.id);
    this.broadcast({ t: 'left', id: guest.id });
    this.g.hud.message(`${guest.name} left.`);
  }

  private handle(guest: Guest, msg: GuestMessage): void {
    const g = this.g;
    const near = (x: number, z: number, reach: number) => Math.hypot(x - guest.pos.x, z - guest.pos.z) <= reach;
    switch (msg.t) {
      case 'hello':
        return;
      case 'pose':
        guest.pose = msg;
        guest.pos.set(msg.x, msg.y, msg.z);
        guest.target.alive = msg.alive;
        return;
      case 'place': {
        if (!near(msg.piece.x, msg.piece.z, REACH) || g.base.occupied(msg.piece, msg.y)) return;
        this.requester = guest;
        g.base.add(msg.piece, PIECES[msg.piece.kind].maxHp, msg.y);
        g.base.settle();
        g.grass.invalidate(msg.piece.x, msg.piece.z, 3);
        this.requester = null;
        return;
      }
      case 'dismantle': {
        const p = g.base.pieces.find((b) => samePiece(b.data, msg.piece) && Math.abs(b.obj.position.y - msg.y) < 0.3);
        // A piece holding things is the host's to empty: guests can't open containers yet.
        if (!p || !near(p.data.x, p.data.z, REACH) || p === g.riding || p.state?.kind === 'chest') return;
        this.requester = guest;
        g.base.remove(p);
        g.base.settle();
        this.requester = null;
        return;
      }
      case 'deplete': {
        const node = g.world.nodes[msg.node];
        if (!node || node.respawnAt !== null || !near(node.x, node.z, REACH)) return;
        g.world.depleteAt(msg.node, g.time + node.def.respawn);
        return;
      }
      case 'door': {
        const p = g.base.pieces.find((b) => samePiece(b.data, msg.piece) && Math.abs(b.obj.position.y - msg.y) < 0.3);
        if (!p || p.open === msg.open || !near(p.data.x, p.data.z, REACH)) return;
        this.requester = guest;
        g.base.toggleDoor(p);
        this.requester = null;
        return;
      }
      case 'brush': {
        if (!near(msg.x, msg.z, REACH)) return;
        this.requester = guest;
        g.shapeGround(msg);
        this.requester = null;
        return;
      }
      case 'chest': {
        const site = g.world.dungeons.find((d) => d.poi.id === msg.site);
        if (!site || !site.layout.rooms[msg.room]?.chest || g.world.siteAt(guest.pos.x, guest.pos.z) !== site) return;
        this.requester = guest;
        g.dungeons.chestOpened(msg.site, msg.room);
        this.chestOpened(msg.site, msg.room);
        this.requester = null;
        return;
      }
      case 'drive': {
        const p = g.base.rovers()[msg.rover];
        // Rovers move fast, so the reach is from where it was, not where the driver last said they stood.
        if (!p || p === g.riding || Math.hypot(msg.x - p.data.x, msg.z - p.data.z) > 8) return;
        const driver = this.driverOf(p);
        if (driver !== -1 && driver !== guest.id) return;
        g.base.moveRover(p, msg.x, msg.z, msg.heading);
        this.drivers.set(p, { guest, at: performance.now() });
        return;
      }
      case 'state': {
        const p = g.base.pieces.find((b) => samePiece(b.data, msg.piece) && Math.abs(b.obj.position.y - msg.y) < 0.3);
        if (!p || !near(p.data.x, p.data.z, REACH)) return;
        // Made against the state as it is: take it. Otherwise someone got there first; resend what's real.
        if (stateHash(p.state) === msg.base) p.state = msg.state ?? undefined;
        this.sentStates.delete(p);
        return;
      }
      case 'hit': {
        const e = g.enemies.byId(msg.enemy);
        if (!e || e.tamed || !near(e.x, e.z, HIT_REACH)) return;
        const r = g.enemies.damage(e, msg.damage, guest.pos, msg.stagger);
        if (!r.drops) return;
        this.send(guest.link, { t: 'kill', enemy: e.id, drops: r.drops });
        g.worldKill(e);
        return;
      }
    }
  }

  private pieceChanged(change: 'added' | 'removed' | 'door', p: BuiltPiece): void {
    const y = p.obj.position.y;
    for (const guest of this.guests.values()) {
      const yours = guest === this.requester;
      if (change === 'door') this.send(guest.link, { t: 'door', piece: p.data, y, open: p.open });
      else this.send(guest.link, change === 'added' ? { t: 'built', piece: p.data, y, hp: p.hp, yours } : { t: 'removed', piece: p.data, y, yours });
    }
  }

  /** A dungeon chest was opened: everyone else's copy empties too. */
  chestOpened(site: number, room: number): void {
    for (const guest of this.guests.values()) if (guest !== this.requester) this.send(guest.link, { t: 'chest', site, room });
  }

  /** A terraformer stroke was applied here: every guest applies it too, in this order. */
  stroke(s: Stroke): void {
    for (const guest of this.guests.values()) this.send(guest.link, { t: 'brush', ...s, yours: guest === this.requester });
  }

  private sendStates(): void {
    const changed: PieceStatus[] = [];
    const next = new Map<BuiltPiece, number>();
    for (const p of this.g.base.pieces) {
      if (!hasStatus(p)) continue;
      const s = statusOf(p, this.g);
      // Totals rounded, so a battery's charge creeping up doesn't resend the network every half second.
      const h = stateHash({ state: s.state, powered: s.powered, network: s.network && Object.values(s.network).map(Math.round) });
      next.set(p, h);
      if (this.sentStates.get(p) !== h) changed.push(s);
    }
    this.sentStates = next;
    if (changed.length) this.broadcast({ t: 'states', pieces: changed });
  }

  /** Who is driving `p`: 0 for the host, a guest's id, or -1 (a guest counts for a second after their last word). */
  driverOf(p: BuiltPiece): number {
    if (this.g.riding === p) return 0;
    const d = this.drivers.get(p);
    return d && this.guests.get(d.guest.id) === d.guest && performance.now() - d.at < 1000 ? d.guest.id : -1;
  }

  /** The guests, for creatures to hunt. */
  targets(): PlayerTarget[] {
    return [...this.guests.values()].map((x) => x.target);
  }

  update(dt: number): void {
    const g = this.g;
    const everyone: RemotePlayer[] = [{ id: 0, name: 'Host', ...poseOf(g) }, ...[...this.guests.values()].map((x) => ({ id: x.id, name: x.name, ...x.pose }))];
    this.remotes.set(everyone.filter((p) => p.id !== 0));
    this.remotes.update(dt);
    this.statesTimer -= dt;
    if (this.statesTimer <= 0) {
      this.statesTimer = STATES_EVERY;
      this.sendStates();
    }
    this.snapTimer -= dt;
    if (this.snapTimer > 0) return;
    this.snapTimer = 1 / SNAP_RATE;
    const died = this.died;
    this.died = [];
    for (const guest of this.guests.values()) {
      const creatures: CreatureView[] = g.enemies.list
        .filter((e) => Math.hypot(e.x - guest.pos.x, e.z - guest.pos.z) < VIEW)
        .map((e) => ({ id: e.id, kind: e.kind, x: e.x, y: e.obj.position.y, z: e.z, rot: e.obj.rotation.y, hp: e.hp, maxHp: e.maxHp, moving: e.moved > 0.3 }));
      this.send(guest.link, {
        t: 'snap', time: g.time, weather: g.weather.kind,
        players: everyone.filter((p) => p.id !== guest.id), creatures, died, apexes: g.bossesDefeated,
        rovers: g.base.rovers().map((p) => ({ x: p.data.x, z: p.data.z, heading: p.obj.rotation.y, driver: this.driverOf(p) })),
      });
    }
  }

  private send(link: Link, msg: HostMessage): void {
    link.send(JSON.stringify(msg));
  }

  private broadcast(msg: HostMessage): void {
    for (const guest of this.guests.values()) this.send(guest.link, msg);
  }

  close(): void {
    for (const guest of [...this.guests.values()]) guest.link.close();
    this.remotes.clear();
    this.g.base.onChange = null;
    this.g.world.onDeplete = null;
    this.g.enemies.onDied = null;
  }
}

export class GuestSession {
  readonly role = 'guest';
  private readonly remotes: RemotePlayers;
  private poseTimer = 0;
  /** Each station's state as the host last told it, by fingerprint: a difference is this player's edit. */
  private readonly synced = new Map<BuiltPiece, number>();
  /** Who drives each rover, as of the last snapshot. */
  private readonly driverIds = new Map<BuiltPiece, number>();
  /** A refusal or lost connection, to show once the game notices. */
  ended: string | null = null;

  constructor(
    private readonly g: Game,
    private readonly link: Link,
    readonly id: number,
  ) {
    this.remotes = new RemotePlayers(g.world.scene);
    link.onMessage = (raw) => this.handle(parseHostMessage(raw));
    link.onClose = () => {
      this.ended ??= 'The connection to the host was lost.';
      g.hud.message(this.ended);
    };
  }

  private handle(msg: HostMessage): void {
    const g = this.g;
    switch (msg.t) {
      case 'welcome':
        return;
      case 'refuse':
        this.ended = msg.reason;
        g.hud.message(msg.reason);
        return;
      case 'snap': {
        if (!(WEATHERS as string[]).includes(msg.weather)) throw new Error(`The host sent unknown weather "${msg.weather}"`);
        // The host's clock and weather are the world's; small drifts ease out, big ones jump.
        const drift = msg.time - g.time;
        g.time += Math.abs(drift) > 2 ? drift : drift * 0.2;
        g.weather.follow(msg.weather as WeatherKind);
        this.remotes.set(msg.players);
        g.enemies.mirror(msg.creatures, msg.died);
        g.base.rovers().forEach((p, i) => {
          const r = msg.rovers[i];
          if (!r) return;
          this.driverIds.set(p, r.driver);
          if (p !== g.riding) g.base.moveRover(p, r.x, r.z, r.heading);
        });
        if (msg.apexes.length !== g.bossesDefeated.length) {
          g.bossesDefeated = msg.apexes;
          g.updateBeacons();
        }
        return;
      }
      case 'door': {
        const p = g.base.pieces.find((b) => samePiece(b.data, msg.piece) && Math.abs(b.obj.position.y - msg.y) < 0.3);
        if (p && p.open !== msg.open) g.base.toggleDoor(p);
        return;
      }
      case 'brush': {
        const changed = g.shapeGround(msg);
        if (msg.yours && changed) g.strokePaid(msg.mode);
        if (msg.yours && !changed) g.hud.message(g.world.inAcid(msg.x, msg.z) ? 'Acid eats anything you shape here.' : 'Nothing to shape here.');
        return;
      }
      case 'built': {
        if (msg.yours) g.building.payFor(msg.piece.kind);
        g.base.add(msg.piece, msg.hp, msg.y);
        g.grass.invalidate(msg.piece.x, msg.piece.z, 3);
        return;
      }
      case 'removed': {
        const p = g.base.pieces.find((b) => samePiece(b.data, msg.piece) && Math.abs(b.obj.position.y - msg.y) < 0.3);
        if (!p) return;
        if (msg.yours) g.building.refundFor(p);
        if (p === g.riding) g.dismount();
        g.base.remove(p);
        g.grass.invalidate(msg.piece.x, msg.piece.z, 3);
        return;
      }
      case 'node':
        g.world.depleteAt(msg.node, msg.respawnAt ?? g.time);
        return;
      case 'chest':
        g.dungeons.chestOpened(msg.site, msg.room);
        return;
      case 'states':
        for (const s of msg.pieces) {
          const p = g.base.pieces.find((b) => samePiece(b.data, s.piece) && Math.abs(b.obj.position.y - s.y) < 0.3);
          if (!p) continue;
          p.state = s.state ?? undefined;
          p.powered = s.powered;
          g.base.showNetwork(p, s.network);
          this.synced.set(p, stateHash(p.state));
          g.base.refreshVisuals(p);
        }
        return;
      case 'kill': {
        const drops = msg.drops.map(([item, n]): [Item, number] => {
          if (!(item in ITEMS)) throw new Error(`The host sent an unknown item "${item}"`);
          return [item as Item, n];
        });
        g.personalKill(g.enemies.byId(msg.enemy) ?? null, drops);
        return;
      }
      case 'hurt':
        g.hitPlayer(msg.damage, msg.by, null);
        return;
      case 'poison':
        g.poison(msg.seconds, true);
        return;
      case 'left':
        this.remotes.drop(msg.id);
        return;
    }
  }

  private send(msg: GuestMessage): void {
    this.link.send(JSON.stringify(msg));
  }

  /** Ask the host to build; the piece (and its cost) arrives when the host agrees. */
  requestPlace(piece: PlacedPiece, y: number): void {
    this.send({ t: 'place', piece, y });
  }

  requestDismantle(p: BuiltPiece): void {
    this.send({ t: 'dismantle', piece: p.data, y: p.obj.position.y });
  }

  chestOpened(site: number, room: number): void {
    this.send({ t: 'chest', site, room });
  }

  /** Who is driving `p` (a player id), or -1. */
  driverOf(p: BuiltPiece): number {
    if (this.g.riding === p) return this.id;
    return this.driverIds.get(p) ?? -1;
  }

  requestDoor(p: BuiltPiece, open: boolean): void {
    this.send({ t: 'door', piece: p.data, y: p.obj.position.y, open });
  }

  requestStroke(s: Stroke): void {
    this.send({ t: 'brush', ...s });
  }

  tookNode(index: number): void {
    this.send({ t: 'deplete', node: index });
  }

  hit(enemy: number, damage: Damage, stagger: number): void {
    this.send({ t: 'hit', enemy, damage, stagger });
  }

  update(dt: number): void {
    this.remotes.update(dt);
    this.g.enemies.stepMirrors(dt, this.g.time, this.g.pos);
    // A station open here whose state no longer matches the host's was just changed by this player.
    const p = this.g.openStation;
    const base = p ? this.synced.get(p) : undefined;
    if (p && base !== undefined && stateHash(p.state) !== base) {
      this.send({ t: 'state', piece: p.data, y: p.obj.position.y, base, state: p.state ?? null });
      this.synced.set(p, stateHash(p.state));
    }
    this.poseTimer -= dt;
    if (this.poseTimer > 0 || this.link === null) return;
    this.poseTimer = 1 / SNAP_RATE;
    this.send({ t: 'pose', ...poseOf(this.g) });
    const riding = this.g.riding;
    if (riding) this.send({ t: 'drive', rover: this.g.base.rovers().indexOf(riding), x: riding.data.x, z: riding.data.z, heading: riding.obj.rotation.y });
  }

  close(): void {
    this.link.close();
    this.remotes.clear();
  }
}

export type CoopSession = HostSession | GuestSession;

/** Pieces whose contents or power others need to see. */
function hasStatus(p: BuiltPiece): boolean {
  return p.state !== undefined || PIECES[p.data.kind].power !== undefined;
}

function statusOf(p: BuiltPiece, g: Game): PieceStatus {
  return { piece: p.data, y: p.obj.position.y, state: p.state ?? null, powered: p.powered, network: g.base.networkOf(p) };
}

/** Guest side, after the codes are traded: say hello and wait for the host's welcome (or refusal). */
export function hello(link: Link, name: string): Promise<{ id: number; world: string; at: { x: number; y: number; z: number } }> {
  return new Promise((resolve, reject) => {
    link.onMessage = (raw) => {
      const msg = parseHostMessage(raw);
      if (msg.t === 'welcome') resolve(msg);
      else if (msg.t === 'refuse') reject(new Error(msg.reason));
    };
    link.onClose = () => reject(new Error('The host closed the connection.'));
    link.send(JSON.stringify({ t: 'hello', version: PROTOCOL_VERSION, name } satisfies GuestMessage));
  });
}
