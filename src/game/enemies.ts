// Fauna: per-biome rosters with behaviours and star levels, projectiles, toxic clouds, POI guards,
// spore nests, taming, raids, and the five scripted bosses.
import * as THREE from 'three';
import { blocksClimb } from '../sim/terraform';
import type { CreatureAnimator } from './creaturekit';
import { inPocket } from '../sim/dungeon';
import { P } from './palette';
import { ACID_LEVEL } from '../sim/terrain';
import type { Item } from '../sim/items';
import { APEX_TERRITORY, type BossId } from '../sim/bosses';
import { totalDamage, type Damage } from '../sim/gear';
import { resistedDamage, staggerAmount } from '../sim/combat';
import { spawnCap } from '../sim/reclaim';
import {
  BOSS_CREATURE, CREATURES, pickSpawn, rollCreatureDrops, rollStars, SITE_WILDNESS, SPAWNS, starDamage, starHp,
  type CreatureDef, type CreatureKind,
} from '../sim/creatures';
import type { Poi } from '../sim/poi';
import type { TamedAnimal } from '../sim/save';
import { disposeAll, makeCloud, makeCreature, makeProjectile, makeStars, makeWarningRing, type ProjectileKind } from './models';
import type { World } from './world';
import type { BuiltPiece } from './base';

/** Raid waves start this far from what they come for. */
export const RAID_DISTANCE = 34;
const ATTACK_COOLDOWN = 1.4;
/** Visible lunge before a normal bite lands — the dodge/block window. */
const WINDUP = 0.45;
const AGGRO_RANGE = 28;
/** How close you can come, unseen, before a creature hears you (scaled down by crouching). */
const HEARING = 6;
const SLEEP_HEARING = 3;
/** What each ranged creature spits or throws (default: spores). */
const PROJECTILE_OF: Partial<Record<CreatureKind, ProjectileKind>> = {
  scavenger: 'rock', dart_wasp: 'bolt', bog_spitter: 'acid', frost_wasp: 'ice', shard_wasp: 'bolt',
};
/** A miniboss stops calling help once this many of its summons are around it. */
const MAX_SUMMONED = 6;
const SLAM_INK: Partial<Record<CreatureKind, number>> = { warden: P.magenta, sentinel: P.acid, matriarch: P.ice, tyrant: P.crystal };
const DESPAWN_RANGE = 90;
const BOSS_LEASH_RANGE = 80;
/** Companions go for hostiles this close to them. */
const GUARD_RANGE = 14;
/** A fed companion forages this often. */
const FORAGE_EVERY = 90;
/** Seconds of being walled off before a creature starts tearing at the wall. */
const FRUSTRATION = 0.8;
const STAGGER_TIME = 2;
const STAGGERED_DAMAGE_MULT = 2;
const GUARD_TRIGGER = 35;
const GUARD_COOLDOWN = 240;
const NEST_RANGE = 35;
const NEST_EVERY = 18;
const BREED_EVERY = 600;
const MAX_TAMED = 12;

type Special =
  | { kind: 'rings'; t: number; windup: number; rings: { x: number; z: number; r: number; mesh: THREE.Mesh }[]; damage: Damage; label: string }
  | { kind: 'charge'; t: number; dirX: number; dirZ: number; hit: boolean }
  | { kind: 'cloud'; t: number; ring: THREE.Mesh };

/** Creatures that have noticed a player turn their head to them within this range (metres). */
const LOOK_RANGE = 25;
/** Creatures at least this tall (metres) shake the ground as they walk. */
const HEAVY_TREAD = 2.2;
const FLASH = new THREE.Color(1, 0.95, 0.9);

export interface Enemy {
  /** Unique within a session; in co-op, the host's id, so every player names a creature the same way. */
  id: number;
  /** Metres walked since its last heavy footfall (big creatures only). */
  stride: number;
  /** Its materials and their own colours, to flash pale when hit. */
  tints: { mat: THREE.MeshStandardMaterial; base: THREE.Color }[];
  kind: CreatureKind;
  def: CreatureDef;
  boss: BossId | null;
  stars: number;
  obj: THREE.Group;
  hp: number;
  maxHp: number;
  x: number;
  z: number;
  /** Extra height above the ground (the wyrm flies). */
  lift: number;
  attackCd: number;
  rangedCd: number;
  /** Seconds left in a bite wind-up; null when not attacking. */
  windup: number | null;
  windupTarget: BuiltPiece | null;
  hitPulse: number;
  wander: number;
  blockedFor: number;
  /** Raiders head here until they spot the player. */
  raidTarget: { x: number; z: number } | null;
  special: Special | null;
  specialCd: number;
  summonCd: number;
  stagger: number;
  staggered: number;
  fleeing: number;
  /** Wyrm: seconds left in the current flight or ground phase. */
  phase: number;
  flying: boolean;
  tamed: boolean;
  tameness: number;
  /** Seconds left of being fed (tamed animals breed while fed). */
  fed: number;
  breedCd: number;
  /** A tamed creature's guard duty: the intruder it's after, its next bite, and its next forage. */
  guarding: Enemy | null;
  guardCd: number;
  forageCd: number;
  nestId: number | null;
  /** Dungeon guards carry "poiId:room:index"; they stay put while you are underground. */
  dungeonGuard: string | null;
  /** Rigged creatures animate; the blob is a plain mesh. */
  animator: CreatureAnimator | null;
  /** Ground speed last step (m/s), for picking walk, run or idle. */
  moved: number;
  /** Has noticed the player. Unaware creatures take backstab damage. */
  alert: boolean;
  /** Dozing guards stand still until something wakes them. */
  asleep: boolean;
  /** A tamed mount wearing a saddle can be ridden. */
  saddled: boolean;
  ridden: boolean;
  /** World time of the last animation update. */
  lastTime?: number;
}

interface Corpse {
  obj: THREE.Group;
  animator: CreatureAnimator | null;
  t: number;
}

/** Seconds a body lies before it sinks away. */
const CORPSE_SECONDS = 3;

export type EnemyEvent = 'bite' | 'slam' | 'charge' | 'boss_spawn' | 'shoot' | 'burst' | 'roar' | 'tamed' | 'born';

/** A player creatures can hunt, hit and poison. */
export interface PlayerTarget {
  pos: THREE.Vector3;
  alive: boolean;
  calm: boolean;
  stealth: number;
  hit: (damage: Damage, by: string, attacker: Enemy | null) => void;
  poison: (seconds: number) => void;
}

export interface EnemyContext {
  dt: number;
  time: number;
  player: THREE.Vector3;
  playerAlive: boolean;
  /** Player is sneaking/still; taming only progresses when calm. */
  playerCalm: boolean;
  /** Co-op guests, also hunted: each creature goes for the nearest player. */
  others: PlayerTarget[];
  /** Multiplies the distance creatures notice the player from: 1 normally, much less crouched. */
  stealth: number;
  isBreathable: (x: number, z: number) => boolean;
  /** Held ground (reclaimed, or the pod's patch): nothing wild spawns there. */
  isHeld: (x: number, z: number) => boolean;
  /** 0 on held ground … 1 far from it: sets how strong creatures come. */
  wildness: (x: number, z: number) => number;
  resolveCollision: (x: number, z: number, radius: number, feetY: number) => { x: number; z: number };
  pieceNear: (x: number, z: number, range: number) => BuiltPiece | null;
  hitPiece: (p: BuiltPiece, damage: number, attacker: Enemy) => void;
  hitPlayer: (damage: Damage, by: string, attacker: Enemy | null) => void;
  poisonPlayer: (seconds: number) => void;
  event: (e: EnemyEvent, at: { x: number; z: number }) => void;
  /** A fed companion brings in what it found; the game puts it in a nearby crate (or loses it). */
  forage: (e: Enemy, items: Partial<Record<Item, number>>) => void;
}

interface Projectile {
  kind: ProjectileKind;
  mesh: THREE.Mesh;
  pos: THREE.Vector3;
  vel: THREE.Vector3;
  damage: Damage;
  fromPlayer: boolean;
  by: string;
  life: number;
  gravity: number;
  homing: boolean;
  /** Burst into a toxic cloud on impact. */
  cloud: boolean;
  /** Pierce through to the skill that fired it (player bolts). */
  onHit?: (e: Enemy) => void;
  /** Wherever it stops — a creature, the ground, or the end of its flight (thrown spears land here). */
  onEnd?: (at: THREE.Vector3) => void;
}

interface Cloud {
  x: number;
  z: number;
  r: number;
  t: number;
  mesh: THREE.Mesh;
}

export class Enemies {
  readonly list: Enemy[] = [];
  private readonly projectiles: Projectile[] = [];
  private readonly clouds: Cloud[] = [];
  private readonly corpses: Corpse[] = [];
  private spawnTimer = 0;
  /** Boss HP survives leashing and player deaths, so a fight can't be reset by walking away. */
  private readonly bossHp = new Map<BossId, number>();
  private readonly guardTimes = new Map<number, number>();
  private readonly nestTimers = new Map<number, number>();
  private nextId = 1;
  /** A big creature's foot came down at (x, z); `size` is its height. */
  onFootfall: ((x: number, z: number, size: number) => void) | null = null;
  /** Told of every creature that dies (co-op hosts pass it on to guests). */
  onDied: ((e: Enemy) => void) | null = null;
  /** Guests: the host's creatures shown here, by id, moving toward where the host last put them. */
  private readonly mirrored = new Map<number, { e: Enemy; x: number; z: number; rot: number; moving: boolean }>();

  constructor(private readonly world: World) {}

  /** The boss or dungeon miniboss whose health bar the HUD shows. */
  boss(): Enemy | undefined {
    return this.list.find((e) => e.boss !== null || e.def.behaviour === 'miniboss');
  }

  /** A dungeon guard: spawned when you enter, never wanders off or despawns while you are inside. */
  spawnGuard(kind: CreatureKind, x: number, z: number, stars: number, key: string): Enemy {
    const e = this.add(kind, x, z, null, stars);
    e.dungeonGuard = key;
    // Guards doze at their posts: sneak in for a backstab.
    e.asleep = kind !== 'blob';
    return e;
  }

  /** Remove every dungeon guard (you left, died, or the dungeon is being rebuilt). */
  /** Remove the guards of dungeon `site` (its entrance's POI id): nobody is down there any more. */
  clearGuards(site: number): void {
    for (const e of this.list.filter((x) => x.dungeonGuard?.startsWith(`${site}:`))) this.remove(e);
  }

  tamed(): Enemy[] {
    return this.list.filter((e) => e.tamed);
  }

  update(ctx: EnemyContext, pois: { poi: Poi; alive: boolean }[]): void {
    // One context per player, each with that player as "the player"; the first is the host's own.
    const views = [ctx, ...ctx.others.map((t): EnemyContext => ({
      ...ctx, player: t.pos, playerAlive: t.alive, playerCalm: t.calm, stealth: t.stealth, hitPlayer: t.hit, poisonPlayer: t.poison,
    }))];
    const nearest = (x: number, z: number) => {
      let best = views[0];
      for (const v of views) if (v.playerAlive && Math.hypot(v.player.x - x, v.player.z - z) < Math.hypot(best.player.x - x, best.player.z - z)) best = v;
      return best;
    };
    // Spawning runs around every player, so more players nearby bring more creatures.
    for (const v of views) {
      this.spawn(v);
      this.spawnAtPois(v, pois);
    }
    // A ridden mount goes where the rider steers it (Game.updateMount), not where it would wander.
    for (const e of [...this.list]) if (!e.ridden) this.step(e, nearest(e.x, e.z));
    for (const e of this.list) {
      const p = nearest(e.x, e.z).player;
      this.follow(e, e.alert && !e.tamed ? p : null);
    }
    for (const e of [...this.list]) {
      if (e.tamed) continue;
      const far = views.every((v) => {
        if (e.dungeonGuard !== null && inPocket(v.player.x)) return false;
        return Math.hypot(e.x - v.player.x, e.z - v.player.z) > (e.boss ? BOSS_LEASH_RANGE : DESPAWN_RANGE);
      });
      if (far) this.remove(e);
    }
    this.stepProjectiles(ctx, nearest);
    for (const v of views) this.stepClouds(v);
    this.removeExpiredClouds(ctx.dt);
    this.stepCorpses(ctx.dt);
  }

  /**
   * Guests: show the host's creatures as the latest snapshot has them. New ones appear, ones that `died`
   * fall, and ones simply gone (out of the host's range) vanish.
   */
  mirror(views: { id: number; kind: string; x: number; y: number; z: number; rot: number; hp: number; maxHp: number; moving: boolean }[], died: number[]): void {
    const seen = new Set<number>();
    for (const v of views) {
      if (!(v.kind in CREATURES)) throw new Error(`The host sent an unknown creature "${v.kind}"; host and guest run different versions`);
      seen.add(v.id);
      let m = this.mirrored.get(v.id);
      if (!m) {
        const e = this.add(v.kind as CreatureKind, v.x, v.z, null, 0);
        e.id = v.id;
        m = { e, x: v.x, z: v.z, rot: v.rot, moving: v.moving };
        this.mirrored.set(v.id, m);
      }
      Object.assign(m, { x: v.x, z: v.z, rot: v.rot, moving: v.moving });
      m.e.hp = v.hp;
      m.e.maxHp = v.maxHp;
      m.e.lift = Math.max(0, v.y - this.world.height(v.x, v.z));
    }
    for (const [id, m] of this.mirrored) {
      if (seen.has(id)) continue;
      this.mirrored.delete(id);
      if (died.includes(id)) this.die(m.e);
      else this.remove(m.e);
    }
  }

  /** Turn `e`'s head toward `at` while it's close, else let it glance about. */
  private follow(e: Enemy, at: { x: number; z: number } | null): void {
    if (!e.animator?.look) return;
    if (!at || Math.hypot(at.x - e.x, at.z - e.z) > LOOK_RANGE) return e.animator.look(null);
    const yaw = Math.atan2(at.x - e.x, at.z - e.z) - e.obj.rotation.y;
    e.animator.look(Math.atan2(Math.sin(yaw), Math.cos(yaw)));
  }

  /** Guests: ease mirrored creatures toward the host's positions and animate them; heads follow `you`. */
  stepMirrors(dt: number, time: number, you?: { x: number; z: number }): void {
    const k = Math.min(1, dt * 10);
    for (const { e, x, z, rot, moving } of this.mirrored.values()) {
      const moved = Math.hypot(x - e.x, z - e.z);
      e.x += (x - e.x) * k;
      e.z += (z - e.z) * k;
      e.obj.rotation.y += Math.atan2(Math.sin(rot - e.obj.rotation.y), Math.cos(rot - e.obj.rotation.y)) * k;
      e.moved = moving ? Math.max(moved / Math.max(dt, 1e-3), 1) : 0;
      e.hitPulse = Math.max(0, e.hitPulse - dt);
      this.follow(e, moving && you ? you : null);
      this.place(e, time);
    }
    this.stepCorpses(dt);
  }

  /** An Apex appears in its territory, somewhere near its lair. */
  spawnApex(boss: BossId, ctx: Pick<EnemyContext, 'event'>): Enemy {
    const lair = this.world.lairs[boss];
    const a = Math.random() * Math.PI * 2;
    const r = Math.random() * APEX_TERRITORY * 0.5;
    const e = this.add(BOSS_CREATURE[boss], lair.x + Math.cos(a) * r, lair.z + Math.sin(a) * r, boss, 0);
    ctx.event('boss_spawn', lair);
    return e;
  }

  /**
   * Apply typed damage. Returns drops if it died, plus the damage actually dealt (after resistances
   * and stagger) so callers can pick hit sounds and messages.
   */
  damage(e: Enemy, raw: Damage, from: THREE.Vector3, stagger = 1): { dealt: number; drops: [Item, number][] | null } {
    let dealt = resistedDamage(raw, e.def.resist);
    if (e.staggered > 0) dealt *= STAGGERED_DAMAGE_MULT;
    if (e.flying && from.y < this.world.height(e.x, e.z) + e.lift - 6 && stagger > 0) {
      // Melee can't reach a wyrm in the air; only projectiles (stagger 0) do.
      return { dealt: 0, drops: null };
    }
    e.hp -= dealt;
    e.hitPulse = 0.18;
    e.alert = true;
    e.asleep = false;
    if (e.hp > 0 && e.windup === null) e.animator?.play('hit');
    if (e.kind === 'drifter' && !e.tamed) e.fleeing = 6;
    e.stagger += staggerAmount(raw) * stagger;
    if (e.stagger > e.maxHp * (e.boss ? 0.12 : 0.35)) this.staggerNow(e);
    if (!e.boss && e.hp > 0) {
      const dx = e.x - from.x;
      const dz = e.z - from.z;
      const d = Math.hypot(dx, dz) || 1;
      e.x += (dx / d) * 0.6;
      e.z += (dz / d) * 0.6;
    }
    if (e.hp > 0) return { dealt, drops: null };
    if (e.kind === 'blob') this.addCloud(e.x, e.z, 4, 6);
    this.die(e);
    return { dealt, drops: rollCreatureDrops(e.def, e.stars, Math.random) };
  }

  /** Parries and heavy hits knock a creature off balance: no attacks, double damage taken. */
  staggerNow(e: Enemy): void {
    e.stagger = 0;
    e.staggered = STAGGER_TIME;
    e.windup = null;
    e.windupTarget = null;
    if (e.special?.kind === 'charge') e.special = null;
  }

  clear(): void {
    for (const e of [...this.list]) if (!e.tamed) this.remove(e);
    for (const p of [...this.projectiles]) this.removeProjectile(p);
  }

  /** A raid wave converging on a base centre from one direction, starting `distance` metres out. */
  spawnRaid(center: { x: number; z: number }, count: number, roster: CreatureKind[], distance = RAID_DISTANCE): void {
    const a = Math.random() * Math.PI * 2;
    for (let i = 0; i < count; i++) {
      const spread = a + (Math.random() - 0.5) * 0.8;
      const d = distance + Math.random() * 6;
      const e = this.add(roster[i % roster.length], center.x + Math.cos(spread) * d, center.z + Math.sin(spread) * d, null, rollStars(Math.random, true, SITE_WILDNESS));
      e.raidTarget = { ...center };
      e.alert = true;
    }
  }

  /** Fire a player projectile. */
  fire(kind: ProjectileKind, from: THREE.Vector3, dir: THREE.Vector3, speed: number, damage: Damage, onHit: (e: Enemy) => void, onEnd?: (at: THREE.Vector3) => void): void {
    this.addProjectile({ kind, pos: from.clone(), vel: dir.clone().normalize().multiplyScalar(speed), damage, fromPlayer: true, by: 'you', life: 3, gravity: 4, homing: false, cloud: false, onHit, onEnd });
  }

  /** Feed a tameable creature its food. Returns 'tamed' when this feeding finished the job. */
  feed(e: Enemy, ctx: Pick<EnemyContext, 'event'>): 'fed' | 'tamed' | 'scared' | 'full' {
    const tame = e.def.tame;
    if (!tame) throw new Error(`feed: ${e.kind} can't be tamed`);
    if (e.fleeing > 0) return 'scared';
    if (e.tamed) {
      if (e.fed > BREED_EVERY / 2) return 'full';
      e.fed = BREED_EVERY;
      return 'fed';
    }
    e.tameness += 1;
    e.fed = BREED_EVERY;
    if (e.tameness < tame.feeds) return 'fed';
    e.tamed = true;
    ctx.event('tamed', e);
    return 'tamed';
  }

  restoreTamed(list: TamedAnimal[]): void {
    for (const t of list) {
      const e = this.add(t.kind, t.x, t.z, null, t.stars);
      e.tamed = true;
      e.tameness = e.def.tame?.feeds ?? 0;
      e.fed = t.fed;
      e.saddled = t.saddled;
    }
  }

  saveTamed(): TamedAnimal[] {
    return this.tamed().map((e) => ({ kind: e.kind, x: e.x, z: e.z, saddled: e.saddled, stars: e.stars, fed: Math.max(0, e.fed) }));
  }

  // ---------- spawning ----------

  /** Killed: the body leaves the fight at once but plays its death and lingers a moment before vanishing. */
  byId(id: number): Enemy | undefined {
    return this.list.find((e) => e.id === id);
  }

  private die(e: Enemy): void {
    const i = this.list.indexOf(e);
    if (i < 0) return;
    this.list.splice(i, 1);
    this.onDied?.(e);
    if (e.boss) this.bossHp.delete(e.boss);
    this.clearSpecial(e);
    if (!e.animator) {
      this.world.scene.remove(e.obj);
      disposeAll(e.obj);
      return;
    }
    e.obj.scale.setScalar(1);
    e.animator.play('death');
    this.corpses.push({ obj: e.obj, animator: e.animator, t: CORPSE_SECONDS });
  }

  private stepCorpses(dt: number): void {
    for (const c of [...this.corpses]) {
      c.t -= dt;
      c.animator?.update(dt);
      if (c.t < 1) c.obj.position.y -= dt * 1.5;
      if (c.t > 0) continue;
      this.corpses.splice(this.corpses.indexOf(c), 1);
      this.world.scene.remove(c.obj);
      disposeAll(c.obj);
    }
  }

  private remove(e: Enemy): void {
    const i = this.list.indexOf(e);
    if (i < 0) return;
    this.list.splice(i, 1);
    if (e.boss) {
      if (e.hp > 0) this.bossHp.set(e.boss, e.hp);
      else this.bossHp.delete(e.boss);
    }
    this.clearSpecial(e);
    this.world.scene.remove(e.obj);
    disposeAll(e.obj);
  }

  private clearSpecial(e: Enemy): void {
    const sp = e.special;
    if (sp?.kind === 'rings') for (const r of sp.rings) this.dropMesh(r.mesh);
    if (sp?.kind === 'cloud') this.dropMesh(sp.ring);
    e.special = null;
  }

  private dropMesh(m: THREE.Mesh): void {
    this.world.scene.remove(m);
    disposeAll(m);
  }

  private add(kind: CreatureKind, x: number, z: number, boss: BossId | null, stars: number): Enemy {
    const def = CREATURES[kind];
    const { obj, animator } = makeCreature(kind);
    if (stars > 0) obj.add(makeStars(stars, def.height));
    this.world.scene.add(obj);
    const maxHp = starHp(def, stars);
    const tints: Enemy['tints'] = [];
    obj.traverse((o) => {
      if (!(o instanceof THREE.Mesh) || !(o.material instanceof THREE.MeshStandardMaterial)) return;
      if (!tints.some((t) => t.mat === o.material)) tints.push({ mat: o.material, base: o.material.color.clone() });
    });
    const e: Enemy = {
      id: this.nextId++, tints, stride: 0, kind, def, boss, stars, obj, hp: (boss && this.bossHp.get(boss)) || maxHp, maxHp, x, z, lift: 0,
      attackCd: ATTACK_COOLDOWN, rangedCd: 1 + Math.random() * 2, windup: null, windupTarget: null, hitPulse: 0,
      wander: Math.random() * Math.PI * 2, blockedFor: 0, raidTarget: null, special: null, specialCd: 6, summonCd: 10,
      stagger: 0, staggered: 0, fleeing: 0, phase: 20, flying: false, tamed: false, tameness: 0, fed: 0, breedCd: BREED_EVERY, guarding: null, guardCd: 0, forageCd: FORAGE_EVERY, nestId: null, dungeonGuard: null, animator, moved: 0,
      alert: boss !== null, asleep: false, saddled: false, ridden: false,
    };
    this.list.push(e);
    this.place(e, 0);
    return e;
  }

  private spawn(ctx: EnemyContext): void {
    this.spawnTimer -= ctx.dt;
    if (this.spawnTimer > 0 || !ctx.playerAlive) return;
    this.spawnTimer = 4;
    const { player } = ctx;
    const biome = this.world.biome(player.x, player.z);
    const night = this.world.isNight(ctx.time);
    const table = SPAWNS[biome];
    const cap = spawnCap(table.cap[night ? 1 : 0], ctx.wildness(player.x, player.z));
    const roaming = this.list.filter((e) => !e.boss && !e.tamed && e.nestId === null && e.dungeonGuard === null).length;
    if (roaming >= cap || Math.random() < 0.35) return;
    const a = Math.random() * Math.PI * 2;
    const d = 28 + Math.random() * 14;
    const x = player.x + Math.cos(a) * d;
    const z = player.z + Math.sin(a) * d;
    if (ctx.isBreathable(x, z) || ctx.isHeld(x, z) || Math.hypot(x, z) > 410) return;
    const kind = pickSpawn(night ? table.night : table.day, Math.random());
    if (!kind) return;
    const def = CREATURES[kind];
    if (def.aquatic !== undefined && !this.world.inAcid(x, z)) return;
    if (def.aquatic === undefined && this.world.inAcid(x, z)) return;
    const n = def.pack ?? 1;
    const wild = ctx.wildness(x, z);
    for (let i = 0; i < n; i++) this.add(kind, x + (Math.random() - 0.5) * 4, z + (Math.random() - 0.5) * 4, null, rollStars(Math.random, night, wild));
  }

  /** Ruins, vaults and camps get guards when you come near; nests keep breeding sporelings. */
  private spawnAtPois(ctx: EnemyContext, pois: { poi: Poi; alive: boolean }[]): void {
    if (!ctx.playerAlive) return;
    for (const { poi, alive } of pois) {
      const d = Math.hypot(poi.x - ctx.player.x, poi.z - ctx.player.z);
      if (poi.kind === 'nest') {
        if (!alive || d > NEST_RANGE) continue;
        const t = (this.nestTimers.get(poi.id) ?? 3) - ctx.dt;
        this.nestTimers.set(poi.id, t);
        if (t > 0) continue;
        this.nestTimers.set(poi.id, NEST_EVERY);
        if (this.list.filter((e) => e.nestId === poi.id).length >= 3) continue;
        const e = this.add('sporeling', poi.x + (Math.random() - 0.5) * 4, poi.z + (Math.random() - 0.5) * 4, null, 0);
        e.nestId = poi.id;
        continue;
      }
      if (poi.kind === 'spire' || d > GUARD_TRIGGER) continue;
      const last = this.guardTimes.get(poi.id);
      if (last !== undefined && ctx.time - last < GUARD_COOLDOWN) continue;
      this.guardTimes.set(poi.id, ctx.time);
      const roster: Record<string, CreatureKind[]> = {
        vault: ['husk', 'husk'],
        camp: ['scavenger', 'scavenger', 'scavenger', 'shardback'],
        ruin_plains: ['skitter', 'skitter'],
        ruin_forest: ['stalker', 'sporeling'],
        ruin_frost: ['ice_stalker', 'ice_stalker'],
        ruin_wastes: ['scavenger', 'brute'],
      };
      const key = poi.kind === 'ruin' ? `ruin_${poi.biome}` : poi.kind;
      for (const kind of roster[key] ?? []) {
        const guard = this.add(kind, poi.x + (Math.random() - 0.5) * 5, poi.z + (Math.random() - 0.5) * 5, null, rollStars(Math.random, this.world.isNight(ctx.time), ctx.wildness(poi.x, poi.z)));
        guard.asleep = true;
      }
    }
  }

  // ---------- per-creature step ----------

  private step(e: Enemy, ctx: EnemyContext): void {
    const def = e.def;
    const dx = ctx.player.x - e.x;
    const dz = ctx.player.z - e.z;
    const dist = Math.hypot(dx, dz);
    const inReach = dist < def.reach + 0.6 && !e.flying;
    e.hitPulse = Math.max(0, e.hitPulse - ctx.dt);
    e.fleeing = Math.max(0, e.fleeing - ctx.dt);

    if (e.staggered > 0) {
      e.staggered -= ctx.dt;
      this.place(e, ctx.time);
      return;
    }
    if ((e.boss || def.slam) && ctx.playerAlive && this.bossBehaviour(e, ctx, dist)) {
      this.place(e, ctx.time);
      return;
    }

    let dirX = 0;
    let dirZ = 0;
    let speed = def.speed;
    const hostile = def.behaviour !== 'passive' && !e.tamed;
    // Noticing: crouching shrinks the distance a creature notices you from; a dozing one only wakes up close.
    const aggro = AGGRO_RANGE * (1 + e.stars * 0.2);
    // Awake creatures see you in front of them; behind them they only hear you.
    const facing = e.obj.rotation.y;
    const behind = Math.cos(Math.atan2(dx, dz) - facing) < 0.5;
    const notice = (e.asleep ? SLEEP_HEARING : behind ? HEARING : aggro) * ctx.stealth;
    if (hostile && ctx.playerAlive && dist < notice) {
      e.alert = true;
      e.asleep = false;
    }
    if (e.alert && e.boss === null && dist > aggro * 1.5) e.alert = false;
    const chasing = hostile && ctx.playerAlive && e.alert && (dist < aggro || (e.boss !== null && dist < BOSS_LEASH_RANGE));
    const guard = e.tamed ? this.guardTarget(e) : null;
    if (guard) {
      // A companion goes for anything hostile near it.
      const gx = guard.x - e.x;
      const gz = guard.z - e.z;
      const gd = Math.hypot(gx, gz) || 1;
      dirX = gx / gd;
      dirZ = gz / gd;
      e.guardCd -= ctx.dt;
      if (gd < def.reach + guard.def.radius + e.def.radius) {
        speed = 0;
        if (e.guardCd <= 0) {
          e.guardCd = 1.2;
          e.animator?.play('attack');
          const r = this.damage(guard, { blunt: Math.max(8, Math.round(def.hp / 15)) }, new THREE.Vector3(e.x, 0, e.z), 1);
          if (r.drops) e.guarding = null;
        }
      }
      if (e.tamed) this.stepTamed(e, ctx);
    } else if (def.behaviour === 'passive' || e.tamed) {
      if (e.fleeing > 0) {
        dirX = -dx / (dist || 1);
        dirZ = -dz / (dist || 1);
      } else {
        e.wander += (Math.random() - 0.5) * ctx.dt * 2;
        dirX = Math.cos(e.wander);
        dirZ = Math.sin(e.wander);
        speed *= 0.25;
      }
      if (e.tamed) this.stepTamed(e, ctx);
    } else if (chasing) {
      e.raidTarget = null;
      dirX = dx / (dist || 1);
      dirZ = dz / (dist || 1);
      if (def.behaviour === 'ranged' && def.ranged) {
        const keep = def.ranged.keepAway;
        if (dist < keep * 0.6) {
          dirX = -dirX;
          dirZ = -dirZ;
        } else if (dist < keep * 1.2) {
          // Strafe around the player.
          [dirX, dirZ] = [-dirZ, dirX];
          speed *= 0.5;
        }
        e.rangedCd -= ctx.dt;
        if (e.rangedCd <= 0 && dist < 32) {
          e.rangedCd = def.ranged.every;
          const shot = PROJECTILE_OF[e.kind] ?? 'spore';
          this.shootAt(e, ctx, def.ranged.damage, def.ranged.speed, shot, shot === 'rock' ? 6 : 2);
        }
      }
      if (inReach) speed = 0;
    } else if (e.raidTarget) {
      const tx = e.raidTarget.x - e.x;
      const tz = e.raidTarget.z - e.z;
      const td = Math.hypot(tx, tz) || 1;
      dirX = tx / td;
      dirZ = tz / td;
      if (td < 2) e.raidTarget = null;
    } else {
      e.wander += (Math.random() - 0.5) * ctx.dt * 2;
      // An Apex prowls its territory and turns back at its edge.
      if (e.boss) {
        const lair = this.world.lairs[e.boss];
        if (Math.hypot(e.x - lair.x, e.z - lair.z) > APEX_TERRITORY) e.wander = Math.atan2(lair.z - e.z, lair.x - e.x);
      }
      dirX = Math.cos(e.wander);
      dirZ = Math.sin(e.wander);
      speed *= 0.35;
    }
    if (e.windup !== null || e.special || e.asleep) speed = 0;
    if (this.world.inAcid(e.x, e.z) && def.aquatic === undefined) speed *= 0.6;

    const wantX = e.x + dirX * speed * ctx.dt;
    const wantZ = e.z + dirZ * speed * ctx.dt;
    // Leeches stay in the acid.
    if (def.aquatic === undefined || this.world.inAcid(wantX, wantZ)) {
      const feet = this.world.height(e.x, e.z);
      let moved = ctx.resolveCollision(wantX, wantZ, def.radius, feet);
      // Creatures can't climb walls dug or raised into the terrain: moats work.
      const run = Math.hypot(moved.x - e.x, moved.z - e.z);
      if (!e.flying && blocksClimb(feet, this.world.height(moved.x, moved.z), run, this.world.edited(e.x, e.z) || this.world.edited(moved.x, moved.z))) moved = { x: e.x, z: e.z };
      const intended = speed * ctx.dt;
      const progress = Math.hypot(moved.x - e.x, moved.z - e.z);
      e.blockedFor = intended > 0 && progress < intended * 0.3 && (chasing || e.raidTarget) ? e.blockedFor + ctx.dt : 0;
      e.moved = progress / Math.max(ctx.dt, 1e-3);
      e.x = moved.x;
      e.z = moved.z;
    } else {
      e.wander += Math.PI;
    }
    if (dirX !== 0 || dirZ !== 0) e.obj.rotation.y = Math.atan2(dirX, dirZ);

    if (hostile) this.stepAttack(e, ctx, dist, inReach);
    this.place(e, ctx.time);
  }

  private stepAttack(e: Enemy, ctx: EnemyContext, dist: number, inReach: boolean): void {
    const def = e.def;
    e.attackCd -= ctx.dt;
    if (e.windup !== null) {
      e.windup -= ctx.dt;
      if (e.windup > 0) return;
      e.windup = null;
      if (e.windupTarget) {
        if (e.windupTarget.hp > 0) ctx.hitPiece(e.windupTarget, totalDamage(starDamage(def.damage, e.stars)), e);
        e.windupTarget = null;
      } else if (def.behaviour === 'exploder') {
        if (dist < 4) ctx.poisonPlayer(8);
        this.addCloud(e.x, e.z, 4, 6);
        ctx.event('burst', e);
        e.hp = 0;
        this.remove(e);
      } else if (ctx.playerAlive && dist < def.reach + 1) {
        ctx.hitPlayer(starDamage(def.damage, e.stars), def.name, e);
        if (def.damage.toxin) ctx.poisonPlayer(4);
      }
      return;
    }
    if (e.special || e.attackCd > 0) return;
    if (ctx.playerAlive && inReach) {
      this.startBite(e, null, ctx, def.behaviour === 'exploder' ? 0.9 : WINDUP);
    } else if (e.blockedFor > FRUSTRATION) {
      const piece = ctx.pieceNear(e.x, e.z, def.reach + def.radius + 1);
      if (piece) this.startBite(e, piece, ctx, WINDUP);
    }
  }

  private startBite(e: Enemy, target: BuiltPiece | null, ctx: EnemyContext, windup: number): void {
    e.attackCd = ATTACK_COOLDOWN;
    e.windup = windup;
    e.windupTarget = target;
    // Time the clip so the blow lands as the wind-up ends.
    e.animator?.play('attack', 0.9 / Math.max(0.3, windup));
    ctx.event('bite', e);
  }

  /** The hostile a companion is after: anything wild within GUARD_RANGE of it. Re-picked when that one is gone. */
  private guardTarget(e: Enemy): Enemy | null {
    if (e.guarding && this.list.includes(e.guarding) && Math.hypot(e.guarding.x - e.x, e.guarding.z - e.z) < GUARD_RANGE * 1.5) return e.guarding;
    e.guarding = this.list.find((o) => !o.tamed && o.def.behaviour !== 'passive' && Math.hypot(o.x - e.x, o.z - e.z) < GUARD_RANGE) ?? null;
    return e.guarding;
  }

  private stepTamed(e: Enemy, ctx: EnemyContext): void {
    e.fed -= ctx.dt;
    if (e.fed <= 0) return;
    e.forageCd -= ctx.dt;
    const forage = e.def.tame?.forage;
    if (e.forageCd <= 0 && forage) {
      e.forageCd = FORAGE_EVERY;
      ctx.forage(e, forage);
    }
    e.breedCd -= ctx.dt;
    if (e.breedCd > 0 || this.tamed().length >= MAX_TAMED) return;
    const mate = this.tamed().find((o) => o !== e && o.kind === e.kind && o.fed > 0 && Math.hypot(o.x - e.x, o.z - e.z) < 8);
    if (!mate) return;
    e.breedCd = BREED_EVERY;
    mate.breedCd = BREED_EVERY;
    const baby = this.add(e.kind, e.x + 1, e.z + 1, null, 0);
    baby.tamed = true;
    baby.tameness = e.def.tame?.feeds ?? 0;
    ctx.event('born', baby);
  }

  // ---------- projectiles & clouds ----------

  private shootAt(e: Enemy, ctx: EnemyContext, damage: Damage, speed: number, kind: ProjectileKind, gravity: number, homing = false, cloud = false): void {
    const from = new THREE.Vector3(e.x, this.world.height(e.x, e.z) + e.lift + e.def.height * 0.6, e.z);
    const to = new THREE.Vector3(ctx.player.x, ctx.player.y + 1.1, ctx.player.z);
    const flight = from.distanceTo(to) / speed;
    // Aim high enough that gravity drops it onto the target.
    const vel = to.sub(from).divideScalar(flight);
    vel.y += 0.5 * gravity * flight;
    this.addProjectile({ kind, pos: from, vel, damage: starDamage(damage, e.stars), fromPlayer: false, by: e.def.name, life: 4, gravity, homing, cloud });
    ctx.event('shoot', e);
  }

  private addProjectile(p: Omit<Projectile, 'mesh'>): void {
    const mesh = makeProjectile(p.kind);
    mesh.position.copy(p.pos);
    this.world.scene.add(mesh);
    this.projectiles.push({ ...p, mesh });
  }

  private removeProjectile(p: Projectile): void {
    const i = this.projectiles.indexOf(p);
    if (i >= 0) this.projectiles.splice(i, 1);
    this.dropMesh(p.mesh);
  }

  private stepProjectiles(all: EnemyContext, nearest: (x: number, z: number) => EnemyContext): void {
    for (const p of [...this.projectiles]) {
      // A creature's shot homes on, and hurts, whoever it is nearest.
      const ctx = p.fromPlayer ? all : nearest(p.pos.x, p.pos.z);
      p.life -= ctx.dt;
      if (p.homing && !p.fromPlayer) {
        const want = new THREE.Vector3(ctx.player.x, ctx.player.y + 1, ctx.player.z).sub(p.pos).normalize().multiplyScalar(p.vel.length());
        p.vel.lerp(want, Math.min(1, ctx.dt * 1.5));
      }
      p.vel.y -= p.gravity * ctx.dt;
      p.pos.addScaledVector(p.vel, ctx.dt);
      p.mesh.position.copy(p.pos);
      if (p.kind === 'bolt') p.mesh.lookAt(p.pos.clone().add(p.vel));
      const ground = this.world.height(p.pos.x, p.pos.z);
      if (p.fromPlayer) {
        const hit = this.list.find((e) => !e.tamed && Math.hypot(e.x - p.pos.x, e.z - p.pos.z) < e.def.radius + 0.4 &&
          p.pos.y > this.world.height(e.x, e.z) + e.lift - 0.3 && p.pos.y < this.world.height(e.x, e.z) + e.lift + e.def.height + 0.5);
        if (hit) {
          p.onHit?.(hit);
          p.onEnd?.(p.pos);
          this.removeProjectile(p);
          continue;
        }
      } else if (ctx.playerAlive && p.pos.distanceTo(new THREE.Vector3(ctx.player.x, ctx.player.y + 1, ctx.player.z)) < 0.9) {
        ctx.hitPlayer(p.damage, p.by, null);
        if (p.damage.toxin) ctx.poisonPlayer(4);
        this.removeProjectile(p);
        continue;
      }
      if (p.pos.y < ground || p.life <= 0) {
        if (p.cloud) this.addCloud(p.pos.x, p.pos.z, 3, 5);
        p.onEnd?.(p.pos);
        this.removeProjectile(p);
      }
    }
  }

  addCloud(x: number, z: number, r: number, seconds: number): void {
    const mesh = makeCloud(r);
    mesh.position.set(x, this.world.height(x, z), z);
    this.world.scene.add(mesh);
    this.clouds.push({ x, z, r, t: seconds, mesh });
  }

  /** Poison `ctx`'s player if they stand in a cloud. */
  private stepClouds(ctx: EnemyContext): void {
    for (const c of this.clouds) if (ctx.playerAlive && Math.hypot(ctx.player.x - c.x, ctx.player.z - c.z) < c.r) ctx.poisonPlayer(3);
  }

  private removeExpiredClouds(dt: number): void {
    for (const c of [...this.clouds]) {
      c.t -= dt;
      if (c.t > 0) continue;
      this.clouds.splice(this.clouds.indexOf(c), 1);
      this.dropMesh(c.mesh);
    }
  }

  // ---------- bosses ----------

  /** Telegraphed ground rings that hurt whoever is inside when they fill. */
  private startRings(e: Enemy, spots: { x: number; z: number; r: number }[], windup: number, damage: Damage, label: string, color: number): void {
    const rings = spots.map((s) => {
      const mesh = makeWarningRing(s.r, color);
      mesh.position.set(s.x, this.world.height(s.x, s.z) + 0.15, s.z);
      mesh.scale.setScalar(0.05);
      this.world.scene.add(mesh);
      return { ...s, mesh };
    });
    e.special = { kind: 'rings', t: 0, windup, rings, damage, label };
  }

  private summonAround(e: Enemy, kind: CreatureKind, n: number): void {
    for (let i = 0; i < n; i++) this.add(kind, e.x + (Math.random() - 0.5) * 8, e.z + (Math.random() - 0.5) * 8, null, 0);
  }

  /** Minibosses fight like melee creatures, plus a telegraphed slam every few seconds. */
  private minibossSlam(e: Enemy, ctx: EnemyContext, dist: number): boolean {
    const slam = e.def.slam;
    if (!slam) throw new Error(`${e.def.name} has no slam`);
    e.specialCd -= ctx.dt;
    if (e.specialCd > 0 || e.windup !== null || dist > AGGRO_RANGE) return false;
    e.specialCd = slam.every;
    const at = slam.atTarget ? ctx.player : e;
    this.startRings(e, [{ x: at.x, z: at.z, r: slam.radius }], 1.2, slam.damage, `${e.def.name}'s slam`, SLAM_INK[e.kind] ?? P.alarm);
    const crowd = this.list.filter((x) => x.kind === slam.summon && Math.hypot(x.x - e.x, x.z - e.z) < 20).length;
    if (slam.summon && crowd < MAX_SUMMONED) this.summonAround(e, slam.summon, 2);
    return false;
  }

  /** Runs specials; returns true when the special owns this frame (no normal movement). */
  private bossBehaviour(e: Enemy, ctx: EnemyContext, dist: number): boolean {
    const sp = e.special;
    if (sp?.kind === 'rings') {
      sp.t += ctx.dt;
      for (const r of sp.rings) r.mesh.scale.setScalar(Math.max(0.05, Math.min(1, sp.t / sp.windup)));
      if (sp.t < sp.windup) return false;
      const hit = sp.rings.some((r) => Math.hypot(ctx.player.x - r.x, ctx.player.z - r.z) < r.r);
      this.clearSpecial(e);
      ctx.event('slam', e);
      if (hit) ctx.hitPlayer(starDamage(sp.damage, e.stars), sp.label, e);
      return false;
    }
    if (sp?.kind === 'charge') {
      sp.t += ctx.dt;
      if (sp.t < 0) {
        const d = dist || 1;
        sp.dirX = (ctx.player.x - e.x) / d;
        sp.dirZ = (ctx.player.z - e.z) / d;
        e.obj.rotation.y = Math.atan2(sp.dirX, sp.dirZ);
        return true;
      }
      if (sp.t > 0.7) {
        e.special = null;
        return false;
      }
      const moved = ctx.resolveCollision(e.x + sp.dirX * 17 * ctx.dt, e.z + sp.dirZ * 17 * ctx.dt, e.def.radius, this.world.height(e.x, e.z));
      e.x = moved.x;
      e.z = moved.z;
      if (!sp.hit && Math.hypot(ctx.player.x - e.x, ctx.player.z - e.z) < e.def.radius + 1.2) {
        sp.hit = true;
        ctx.hitPlayer({ pierce: 45 }, `${e.def.name}'s charge`, e);
      }
      return true;
    }
    if (sp?.kind === 'cloud') {
      sp.t += ctx.dt;
      sp.ring.scale.setScalar(Math.min(1, sp.t / 1.5));
      sp.ring.position.set(e.x, this.world.height(e.x, e.z) + 0.15, e.z);
      if (sp.t < 1.5) return true;
      this.clearSpecial(e);
      this.addCloud(e.x, e.z, 10, 8);
      ctx.event('burst', e);
      return false;
    }

    if (!e.boss) return this.minibossSlam(e, ctx, dist);
    if (e.kind === 'wyrm') this.wyrmPhase(e, ctx);
    e.summonCd -= ctx.dt;
    e.specialCd -= ctx.dt;
    const p = { x: ctx.player.x, z: ctx.player.z };
    if (e.summonCd <= 0) {
      e.summonCd = { mother: 16, elder: 18, leviathan: 16, wyrm: 30, queen: 14 }[e.kind as 'mother'] ?? 16;
      const roster: Partial<Record<CreatureKind, [CreatureKind, number]>> = {
        mother: ['skitter', 2], elder: ['sporeling', 2], leviathan: ['blob', 2], wyrm: ['ice_stalker', 2], queen: [Math.random() < 0.5 ? 'brute' : 'shardback', 2],
      };
      const r = roster[e.kind];
      if (r) this.summonAround(e, r[0], r[1]);
    }
    if (e.specialCd > 0 || e.windup !== null) return false;
    e.specialCd = { mother: 8, elder: 6, leviathan: 7, wyrm: 4, queen: 8 }[e.kind as 'mother'] ?? 8;
    const roll = Math.random();
    switch (e.kind) {
      case 'mother':
        if (dist < 8) this.startRings(e, [{ x: e.x, z: e.z, r: 5 }], 1, { blunt: 28 }, "Brood Mother's slam", P.alarm);
        break;
      case 'elder':
        if (roll < 0.5) {
          // Roots erupt under you and around you.
          const spots = [p, { x: p.x + 4, z: p.z }, { x: p.x - 3, z: p.z + 3 }, { x: p.x, z: p.z - 4 }].map((s) => ({ ...s, r: 2.5 }));
          this.startRings(e, spots, 1.3, { pierce: 40 }, "Elder's roots", P.acid);
        } else {
          // A fan of slow homing spores: sidestep late or block.
          for (let i = 0; i < 4; i++) {
            const a = Math.atan2(ctx.player.x - e.x, ctx.player.z - e.z) + (i - 1.5) * 0.5;
            const aim = new THREE.Vector3(e.x + Math.sin(a) * dist, ctx.player.y, e.z + Math.cos(a) * dist);
            this.shootAt(e, { ...ctx, player: aim }, { toxin: 14 }, 9, 'spore', 0, true);
          }
          ctx.event('roar', e);
        }
        break;
      case 'leviathan':
        if (roll < 0.35 && dist < 12) {
          const ring = makeWarningRing(10, P.acid);
          this.world.scene.add(ring);
          e.special = { kind: 'cloud', t: 0, ring };
        } else if (roll < 0.7) {
          for (let i = 0; i < 3; i++) this.shootAt(e, ctx, { toxin: 20 }, 12 + i * 2, 'acid', 9, false, true);
        } else if (dist < 9) {
          this.startRings(e, [{ x: e.x, z: e.z, r: 7 }], 1.1, { blunt: 55 }, "Leviathan's slam", P.alarm);
        }
        break;
      case 'wyrm':
        if (e.flying) {
          const spots = Array.from({ length: 6 }, () => ({ x: p.x + (Math.random() - 0.5) * 14, z: p.z + (Math.random() - 0.5) * 14, r: 2.5 }));
          spots[0] = { ...p, r: 2.5 };
          this.startRings(e, spots, 1.4, { pierce: 35, frost: 25 }, 'Ice shards', P.ice);
          this.shootAt(e, ctx, { frost: 30 }, 22, 'ice', 3);
        } else if (dist < 10) {
          this.startRings(e, [{ x: e.x, z: e.z, r: 6.5 }], 1.0, { slash: 50 }, "Wyrm's tail", P.alarm);
        } else {
          this.shootAt(e, ctx, { frost: 35 }, 22, 'ice', 3);
        }
        break;
      case 'queen':
        if (roll < 0.45 && dist > 5 && dist < 25) {
          e.special = { kind: 'charge', t: -0.8, dirX: 0, dirZ: 1, hit: false };
          ctx.event('charge', e);
        } else {
          for (let i = -1; i <= 1; i++) {
            const a = Math.atan2(ctx.player.x - e.x, ctx.player.z - e.z) + i * 0.25;
            const to = { x: e.x + Math.sin(a) * dist, z: e.z + Math.cos(a) * dist };
            this.shootAt(e, { ...ctx, player: new THREE.Vector3(to.x, ctx.player.y, to.z) }, { toxin: 25 }, 16, 'acid', 6, false, true);
          }
        }
        break;
    }
    return false;
  }

  /** The wyrm alternates: 20 s on the ground, 14 s circling overhead where only bolts reach it. */
  private wyrmPhase(e: Enemy, ctx: EnemyContext): void {
    e.phase -= ctx.dt;
    if (e.phase <= 0) {
      e.flying = !e.flying;
      e.phase = e.flying ? 14 : 20;
      ctx.event('roar', e);
    }
    const target = e.flying ? 14 : 0;
    e.lift += (target - e.lift) * Math.min(1, ctx.dt * 1.5);
    if (e.flying) {
      // Circle the player.
      const a = Math.atan2(e.x - ctx.player.x, e.z - ctx.player.z) + ctx.dt * 0.5;
      e.x = ctx.player.x + Math.sin(a) * 12;
      e.z = ctx.player.z + Math.cos(a) * 12;
      e.obj.rotation.y = a + Math.PI / 2;
      const flap = Math.sin(ctx.time * 6) * 0.4;
      e.obj.getObjectByName('wingL')?.rotation.set(0, 0, flap);
      e.obj.getObjectByName('wingR')?.rotation.set(0, 0, -flap);
    }
  }

  private place(e: Enemy, time: number): void {
    // A blow flashes it pale for an instant.
    const flash = Math.min(1, e.hitPulse * 5);
    for (const t of e.tints) t.mat.color.copy(t.base).lerp(FLASH, flash * 0.7);
    const charging = e.special?.kind === 'charge' && e.special.t < 0;
    const ground = e.def.aquatic !== undefined ? ACID_LEVEL - 0.2 : this.world.height(e.x, e.z);
    const wobble = e.staggered > 0 ? Math.sin(time * 25) * 0.15 : 0;
    e.obj.rotation.z = wobble;
    if (e.animator) {
      // Speed picks the loop; clips play a touch faster for fast movers so feet don't skate.
      const speed = e.moved;
      e.animator.setLoop(e.flying ? 'move' : speed > e.def.speed * 0.7 ? 'run' : speed > 0.3 ? 'move' : 'idle', speed > 0.3 ? Math.min(1.6, 0.6 + speed / Math.max(1, e.def.speed)) : 1);
      const dt = time - (e.lastTime ?? time);
      e.animator.update(dt);
      e.lastTime = time;
      // Big creatures land each step heavily: dust, and a tremor if you're close.
      if (e.def.height >= HEAVY_TREAD && !e.flying && speed > 0.3 && !e.animator.dead) {
        e.stride += speed * dt;
        if (e.stride > e.def.height * 0.7) {
          e.stride = 0;
          this.onFootfall?.(e.x, e.z, e.def.height);
        }
      }
      e.obj.position.set(e.x, ground + e.lift, e.z);
      e.obj.scale.setScalar(1 + e.hitPulse * 0.3 + (charging ? 0.05 : 0));
      return;
    }
    const bob = Math.abs(Math.sin(time * 10 + e.wander)) * 0.08;
    const crouch = charging || e.special?.kind === 'rings' ? 0.85 : 1;
    e.obj.position.set(e.x, ground + bob + e.lift, e.z);
    e.obj.scale.set(1 + e.hitPulse, (1 + e.hitPulse) * crouch, 1 + e.hitPulse + (e.windup !== null ? 0.25 : 0));
  }

}
