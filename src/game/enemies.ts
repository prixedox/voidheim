// Hostile fauna: night-time skitters, wastes brutes, and the Hive Queen boss.
import * as THREE from 'three';
import { zoneAt } from '../sim/terrain';
import type { Item } from '../sim/items';
import { makeCreature, type CreatureKind } from './models';
import type { World } from './world';

export const CREATURE_DEFS: Record<
  CreatureKind,
  { name: string; hp: number; damage: number; speed: number; radius: number; reach: number; drops: [Item, number][] }
> = {
  skitter: { name: 'Skitter', hp: 22, damage: 6, speed: 5.4, radius: 0.5, reach: 1.5, drops: [['chitin', 1]] },
  brute: { name: 'Brute', hp: 90, damage: 16, speed: 3.6, radius: 1.0, reach: 2.4, drops: [['chitin', 3]] },
  queen: {
    name: 'Hive Queen',
    hp: 700,
    damage: 26,
    speed: 4.3,
    radius: 2.6,
    reach: 4.5,
    drops: [['hive_core', 1], ['chitin', 10]],
  },
};

const ATTACK_COOLDOWN = 1.3;
const AGGRO_RANGE = 28;
const DESPAWN_RANGE = 85;
const QUEEN_TRIGGER_RANGE = 35;
const QUEEN_LEASH_RANGE = 75;
const QUEEN_SUMMON_EVERY = 12;

export interface Enemy {
  kind: CreatureKind;
  obj: THREE.Group;
  hp: number;
  x: number;
  z: number;
  attackCd: number;
  hitPulse: number;
  wander: number;
}

export interface EnemyContext {
  dt: number;
  time: number;
  player: THREE.Vector3;
  playerAlive: boolean;
  queenDefeated: boolean;
  isBreathable: (x: number, z: number) => boolean;
  resolveCollision: (x: number, z: number, radius: number) => { x: number; z: number };
  hitPlayer: (damage: number, by: string) => void;
}

export class Enemies {
  readonly list: Enemy[] = [];
  private spawnTimer = 0;
  private summonTimer = 0;

  constructor(private readonly world: World) {}

  get queen(): Enemy | undefined {
    return this.list.find((e) => e.kind === 'queen');
  }

  update(ctx: EnemyContext): void {
    this.spawn(ctx);
    for (const e of this.list) this.step(e, ctx);
    for (const e of [...this.list]) {
      const far = Math.hypot(e.x - ctx.player.x, e.z - ctx.player.z) > (e.kind === 'queen' ? QUEEN_LEASH_RANGE : DESPAWN_RANGE);
      if (far) this.remove(e);
    }
  }

  /** Returns drops when the creature dies. */
  damage(e: Enemy, amount: number, from: THREE.Vector3): [Item, number][] | null {
    e.hp -= amount;
    e.hitPulse = 0.18;
    if (e.kind !== 'queen') {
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

  private remove(e: Enemy): void {
    this.world.scene.remove(e.obj);
    this.list.splice(this.list.indexOf(e), 1);
  }

  private add(kind: CreatureKind, x: number, z: number): Enemy {
    const obj = makeCreature(kind);
    this.world.scene.add(obj);
    const e: Enemy = { kind, obj, hp: CREATURE_DEFS[kind].hp, x, z, attackCd: ATTACK_COOLDOWN, hitPulse: 0, wander: Math.random() * Math.PI * 2 };
    this.list.push(e);
    this.place(e);
    return e;
  }

  private spawn(ctx: EnemyContext): void {
    const { player } = ctx;
    const hive = this.world.hive;
    const nearHive = Math.hypot(player.x - hive.x, player.z - hive.z);
    if (!ctx.queenDefeated && ctx.playerAlive && nearHive < QUEEN_TRIGGER_RANGE && !this.queen) {
      this.add('queen', hive.x, hive.z);
      this.summonTimer = QUEEN_SUMMON_EVERY / 2;
    }
    const queen = this.queen;
    if (queen) {
      this.summonTimer -= ctx.dt;
      if (this.summonTimer <= 0) {
        this.summonTimer = QUEEN_SUMMON_EVERY;
        for (let i = 0; i < 2; i++) this.add('skitter', queen.x + (Math.random() - 0.5) * 6, queen.z + (Math.random() - 0.5) * 6);
      }
    }

    this.spawnTimer -= ctx.dt;
    if (this.spawnTimer > 0 || !ctx.playerAlive) return;
    this.spawnTimer = 4;
    const wastes = zoneAt(player.x, player.z) === 'wastes';
    const night = this.world.isNight(ctx.time);
    const cap = (night ? 6 : 1) + (wastes ? 4 : 0);
    if (this.list.filter((e) => e.kind !== 'queen').length >= cap || Math.random() < 0.35) return;
    const a = Math.random() * Math.PI * 2;
    const d = 26 + Math.random() * 12;
    const x = player.x + Math.cos(a) * d;
    const z = player.z + Math.sin(a) * d;
    if (ctx.isBreathable(x, z) || Math.abs(x) > 235 || Math.abs(z) > 235) return;
    this.add(wastes && Math.random() < 0.45 ? 'brute' : 'skitter', x, z);
  }

  private step(e: Enemy, ctx: EnemyContext): void {
    const def = CREATURE_DEFS[e.kind];
    const dx = ctx.player.x - e.x;
    const dz = ctx.player.z - e.z;
    const dist = Math.hypot(dx, dz);
    let dirX: number;
    let dirZ: number;
    let speed = def.speed;
    if (ctx.playerAlive && dist < AGGRO_RANGE) {
      dirX = dx / (dist || 1);
      dirZ = dz / (dist || 1);
      if (dist < def.reach + 0.6) speed = 0;
    } else {
      e.wander += (Math.random() - 0.5) * ctx.dt * 2;
      dirX = Math.cos(e.wander);
      dirZ = Math.sin(e.wander);
      speed *= 0.35;
    }
    const moved = ctx.resolveCollision(e.x + dirX * speed * ctx.dt, e.z + dirZ * speed * ctx.dt, def.radius);
    e.x = moved.x;
    e.z = moved.z;
    e.obj.rotation.y = Math.atan2(dirX, dirZ);

    e.attackCd -= ctx.dt;
    if (ctx.playerAlive && dist < def.reach + 0.6 && e.attackCd <= 0) {
      e.attackCd = ATTACK_COOLDOWN;
      e.hitPulse = 0.12;
      ctx.hitPlayer(def.damage, def.name);
    }
    e.hitPulse = Math.max(0, e.hitPulse - ctx.dt);
    this.place(e, ctx.time);
  }

  private place(e: Enemy, time = 0): void {
    const bob = Math.abs(Math.sin(time * 10 + e.wander)) * 0.08;
    e.obj.position.set(e.x, this.world.height(e.x, e.z) + bob, e.z);
    e.obj.scale.setScalar(1 + e.hitPulse);
  }
}
