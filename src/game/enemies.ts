// Hostile fauna: skitters, brutes, raids, and the two bosses.
import * as THREE from 'three';
import { zoneAt } from '../sim/terrain';
import type { Item } from '../sim/items';
import type { BossId } from '../sim/bosses';
import { disposeAll, makeCreature, makeWarningRing, type CreatureKind } from './models';
import type { World } from './world';
import type { BuiltPiece } from './base';

interface CreatureDef {
  name: string;
  hp: number;
  damage: number;
  speed: number;
  radius: number;
  reach: number;
  drops: [Item, number][];
}

export const CREATURE_DEFS: Record<CreatureKind, CreatureDef> = {
  skitter: { name: 'Skitter', hp: 22, damage: 6, speed: 5.4, radius: 0.5, reach: 1.5, drops: [['chitin', 1], ['protein', 1]] },
  brute: { name: 'Brute', hp: 90, damage: 15, speed: 3.6, radius: 1.0, reach: 2.4, drops: [['chitin', 3], ['protein', 2]] },
  mother: { name: 'Brood Mother', hp: 320, damage: 12, speed: 3.4, radius: 2.0, reach: 3.2, drops: [['mandible', 1], ['chitin', 6], ['protein', 4]] },
  queen: { name: 'Hive Queen', hp: 750, damage: 22, speed: 4.3, radius: 2.6, reach: 4.5, drops: [['hive_core', 1], ['chitin', 10]] },
};

export const BOSSES: Record<BossId, { creature: CreatureKind; summonEvery: number; specialEvery: number }> = {
  brood_mother: { creature: 'mother', summonEvery: 16, specialEvery: 8 },
  queen: { creature: 'queen', summonEvery: 12, specialEvery: 9 },
};

const ATTACK_COOLDOWN = 1.4;
/** Visible lunge before a normal bite lands — the dodge/block window. */
const WINDUP = 0.4;
const AGGRO_RANGE = 28;
const DESPAWN_RANGE = 85;
const BOSS_TRIGGER_RANGE = 32;
const BOSS_LEASH_RANGE = 75;
const SLAM_RADIUS = 5;
const SLAM_WINDUP = 1.0;
const SLAM_DAMAGE = 22;
const CHARGE_WINDUP = 0.8;
const CHARGE_TIME = 0.7;
const CHARGE_SPEED = 17;
const CHARGE_DAMAGE = 32;
/** Seconds of being walled off before a creature starts tearing at the wall. */
const FRUSTRATION = 0.8;

type Special = { kind: 'slam'; t: number; ring: THREE.Mesh } | { kind: 'charge'; t: number; dirX: number; dirZ: number; hit: boolean };

export interface Enemy {
  kind: CreatureKind;
  boss: BossId | null;
  obj: THREE.Group;
  hp: number;
  x: number;
  z: number;
  attackCd: number;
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
}

export type EnemyEvent = 'bite' | 'slam' | 'charge' | 'boss_spawn';

export interface EnemyContext {
  dt: number;
  time: number;
  player: THREE.Vector3;
  playerAlive: boolean;
  /** Bosses that may currently spawn (not defeated, prerequisites met). */
  awakeBosses: BossId[];
  isBreathable: (x: number, z: number) => boolean;
  resolveCollision: (x: number, z: number, radius: number, feetY: number) => { x: number; z: number };
  pieceNear: (x: number, z: number, range: number) => BuiltPiece | null;
  hitPiece: (p: BuiltPiece, damage: number) => void;
  hitPlayer: (damage: number, by: string) => void;
  event: (e: EnemyEvent) => void;
}

export class Enemies {
  readonly list: Enemy[] = [];
  private spawnTimer = 0;
  /** Boss HP survives leashing and player deaths, so a fight can't be reset by walking away. */
  private readonly bossHp = new Map<BossId, number>();

  constructor(private readonly world: World) {}

  boss(): Enemy | undefined {
    return this.list.find((e) => e.boss !== null);
  }

  update(ctx: EnemyContext): void {
    this.spawn(ctx);
    for (const e of [...this.list]) this.step(e, ctx);
    for (const e of [...this.list]) {
      const d = Math.hypot(e.x - ctx.player.x, e.z - ctx.player.z);
      if (d > (e.boss ? BOSS_LEASH_RANGE : DESPAWN_RANGE)) this.remove(e);
    }
  }

  /** Returns drops when the creature dies. */
  damage(e: Enemy, amount: number, from: THREE.Vector3): [Item, number][] | null {
    e.hp -= amount;
    e.hitPulse = 0.18;
    if (!e.boss) {
      const dx = e.x - from.x;
      const dz = e.z - from.z;
      const d = Math.hypot(dx, dz) || 1;
      e.x += (dx / d) * 0.8;
      e.z += (dz / d) * 0.8;
    }
    if (e.hp > 0) return null;
    this.remove(e);
    return CREATURE_DEFS[e.kind].drops;
  }

  clear(): void {
    for (const e of [...this.list]) this.remove(e);
  }

  /** A raid wave converging on a base centre from one direction. */
  spawnRaid(center: { x: number; z: number }, count: number, brutes: boolean): void {
    const a = Math.random() * Math.PI * 2;
    for (let i = 0; i < count; i++) {
      const spread = a + (Math.random() - 0.5) * 0.8;
      const d = 34 + Math.random() * 6;
      const kind = brutes && i % 3 === 0 ? 'brute' : 'skitter';
      const e = this.add(kind, center.x + Math.cos(spread) * d, center.z + Math.sin(spread) * d, null);
      e.raidTarget = { ...center };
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
    if (e.special?.kind === 'slam') {
      this.world.scene.remove(e.special.ring);
      disposeAll(e.special.ring);
    }
    this.world.scene.remove(e.obj);
    disposeAll(e.obj);
  }

  private add(kind: CreatureKind, x: number, z: number, boss: BossId | null): Enemy {
    const obj = makeCreature(kind);
    this.world.scene.add(obj);
    const e: Enemy = {
      kind, boss, obj, hp: (boss && this.bossHp.get(boss)) || CREATURE_DEFS[kind].hp, x, z,
      attackCd: ATTACK_COOLDOWN, windup: null, windupTarget: null, hitPulse: 0, wander: Math.random() * Math.PI * 2,
      blockedFor: 0, raidTarget: null, special: null,
      specialCd: boss ? BOSSES[boss].specialEvery : 0, summonCd: boss ? BOSSES[boss].summonEvery / 2 : 0,
    };
    this.list.push(e);
    this.place(e, 0);
    return e;
  }

  private spawn(ctx: EnemyContext): void {
    const { player } = ctx;
    if (ctx.playerAlive && !this.boss()) {
      for (const id of ctx.awakeBosses) {
        const lair = this.world.lairs[id];
        if (Math.hypot(player.x - lair.x, player.z - lair.z) < BOSS_TRIGGER_RANGE) {
          this.add(BOSSES[id].creature, lair.x, lair.z, id);
          ctx.event('boss_spawn');
          break;
        }
      }
    }

    this.spawnTimer -= ctx.dt;
    if (this.spawnTimer > 0 || !ctx.playerAlive) return;
    this.spawnTimer = 4;
    const wastes = zoneAt(player.x, player.z) === 'wastes';
    const night = this.world.isNight(ctx.time);
    const cap = (night ? 6 : 1) + (wastes ? 4 : 0);
    if (this.list.filter((e) => !e.boss).length >= cap || Math.random() < 0.35) return;
    const a = Math.random() * Math.PI * 2;
    const d = 26 + Math.random() * 12;
    const x = player.x + Math.cos(a) * d;
    const z = player.z + Math.sin(a) * d;
    if (ctx.isBreathable(x, z) || Math.abs(x) > 235 || Math.abs(z) > 235) return;
    this.add(wastes && Math.random() < 0.45 ? 'brute' : 'skitter', x, z, null);
  }

  private step(e: Enemy, ctx: EnemyContext): void {
    const def = CREATURE_DEFS[e.kind];
    const dx = ctx.player.x - e.x;
    const dz = ctx.player.z - e.z;
    const dist = Math.hypot(dx, dz);
    const inReach = dist < def.reach + 0.6;

    if (e.boss && ctx.playerAlive) this.bossBehaviour(e, ctx, dist);
    if (e.special?.kind === 'charge' && e.special.t <= CHARGE_TIME) {
      this.place(e, ctx.time);
      return;
    }

    let dirX: number;
    let dirZ: number;
    let speed = def.speed;
    const chasing = ctx.playerAlive && (dist < AGGRO_RANGE || (e.boss !== null && dist < BOSS_LEASH_RANGE));
    if (chasing) {
      e.raidTarget = null;
      dirX = dx / (dist || 1);
      dirZ = dz / (dist || 1);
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
      dirX = Math.cos(e.wander);
      dirZ = Math.sin(e.wander);
      speed *= 0.35;
    }
    if (e.windup !== null || e.special) speed = 0;

    const wantX = e.x + dirX * speed * ctx.dt;
    const wantZ = e.z + dirZ * speed * ctx.dt;
    const feet = this.world.height(e.x, e.z);
    const moved = ctx.resolveCollision(wantX, wantZ, def.radius, feet);
    const intended = speed * ctx.dt;
    const progress = Math.hypot(moved.x - e.x, moved.z - e.z);
    e.blockedFor = intended > 0 && progress < intended * 0.3 && (chasing || e.raidTarget) ? e.blockedFor + ctx.dt : 0;
    e.x = moved.x;
    e.z = moved.z;
    e.obj.rotation.y = Math.atan2(dirX, dirZ);

    e.attackCd -= ctx.dt;
    if (e.windup !== null) {
      e.windup -= ctx.dt;
      if (e.windup <= 0) {
        e.windup = null;
        if (e.windupTarget) {
          if (e.windupTarget.hp > 0) ctx.hitPiece(e.windupTarget, def.damage);
          e.windupTarget = null;
        } else if (ctx.playerAlive && dist < def.reach + 1) {
          ctx.hitPlayer(def.damage, def.name);
        }
      }
    } else if (!e.special && e.attackCd <= 0) {
      if (ctx.playerAlive && inReach) {
        this.startBite(e, null, ctx);
      } else if (e.blockedFor > FRUSTRATION) {
        const piece = ctx.pieceNear(e.x, e.z, def.reach + def.radius + 1);
        if (piece) this.startBite(e, piece, ctx);
      }
    }
    e.hitPulse = Math.max(0, e.hitPulse - ctx.dt);
    this.place(e, ctx.time);
  }

  private startBite(e: Enemy, target: BuiltPiece | null, ctx: EnemyContext): void {
    e.attackCd = ATTACK_COOLDOWN;
    e.windup = WINDUP;
    e.windupTarget = target;
    ctx.event('bite');
  }

  private bossBehaviour(e: Enemy, ctx: EnemyContext, dist: number): void {
    const cfg = BOSSES[e.boss as BossId];
    e.summonCd -= ctx.dt;
    if (e.summonCd <= 0) {
      e.summonCd = cfg.summonEvery;
      for (let i = 0; i < 2; i++) this.add('skitter', e.x + (Math.random() - 0.5) * 6, e.z + (Math.random() - 0.5) * 6, null);
    }

    const sp = e.special;
    if (sp?.kind === 'slam') {
      sp.t += ctx.dt;
      sp.ring.position.set(e.x, this.world.height(e.x, e.z) + 0.15, e.z);
      sp.ring.scale.setScalar(Math.min(1, sp.t / SLAM_WINDUP));
      if (sp.t >= SLAM_WINDUP) {
        this.world.scene.remove(sp.ring);
        disposeAll(sp.ring);
        e.special = null;
        ctx.event('slam');
        if (dist < SLAM_RADIUS) ctx.hitPlayer(SLAM_DAMAGE, `${CREATURE_DEFS[e.kind].name}'s slam`);
      }
      return;
    }
    if (sp?.kind === 'charge') {
      sp.t += ctx.dt;
      if (sp.t < 0) {
        // Wind-up: crouch and track the player.
        const dx = ctx.player.x - e.x;
        const dz = ctx.player.z - e.z;
        const d = Math.hypot(dx, dz) || 1;
        sp.dirX = dx / d;
        sp.dirZ = dz / d;
        e.obj.rotation.y = Math.atan2(sp.dirX, sp.dirZ);
        return;
      }
      if (sp.t > CHARGE_TIME) {
        e.special = null;
        return;
      }
      const def = CREATURE_DEFS[e.kind];
      const moved = ctx.resolveCollision(e.x + sp.dirX * CHARGE_SPEED * ctx.dt, e.z + sp.dirZ * CHARGE_SPEED * ctx.dt, def.radius, this.world.height(e.x, e.z));
      e.x = moved.x;
      e.z = moved.z;
      if (!sp.hit && Math.hypot(ctx.player.x - e.x, ctx.player.z - e.z) < def.radius + 1.2) {
        sp.hit = true;
        ctx.hitPlayer(CHARGE_DAMAGE, `${def.name}'s charge`);
      }
      return;
    }

    e.specialCd -= ctx.dt;
    if (e.specialCd > 0 || e.windup !== null) return;
    e.specialCd = cfg.specialEvery;
    if (e.kind === 'mother') {
      if (dist > SLAM_RADIUS + 3) return;
      const ring = makeWarningRing(SLAM_RADIUS);
      this.world.scene.add(ring);
      e.special = { kind: 'slam', t: 0, ring };
    } else {
      if (dist < 5 || dist > 25) return;
      e.special = { kind: 'charge', t: -CHARGE_WINDUP, dirX: 0, dirZ: 1, hit: false };
      ctx.event('charge');
    }
  }

  private place(e: Enemy, time: number): void {
    const bob = Math.abs(Math.sin(time * 10 + e.wander)) * 0.08;
    const crouch = (e.special?.kind === 'charge' && e.special.t < 0) || e.special?.kind === 'slam' ? 0.85 : 1;
    e.obj.position.set(e.x, this.world.height(e.x, e.z) + bob, e.z);
    e.obj.scale.set(1 + e.hitPulse, (1 + e.hitPulse) * crouch, 1 + e.hitPulse + (e.windup !== null ? 0.25 : 0));
  }
}
