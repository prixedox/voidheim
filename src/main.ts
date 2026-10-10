import * as THREE from 'three';
import './style.css';
import { World, NODE_DEFS, DAY_LENGTH, type ResourceNode } from './game/world';
import { Enemies, CREATURE_DEFS, type Enemy, type EnemyEvent } from './game/enemies';
import { disposeAll, disposeGeometry, makeAstronaut, makeCache, makePiece, makeToolMesh } from './game/models';
import { Base, type BuiltPiece } from './game/base';
import { Sfx, type SfxName } from './game/audio';
import { Hud } from './ui/hud';
import { MapView, type Marker } from './ui/map';
import { WORLD_HALF, zoneAt } from './sim/terrain';
import {
  add, canAfford, count, craft, formatCost, ITEMS, MEDKIT_HEAL, newProgress, O2_PER_TANK, pay, refund,
  TOOL_ORDER, TOOLS, type Item, type Progress,
} from './sim/items';
import { PIECE_ORDER, PIECES, pieceHalfExtents, snapPiece, type PieceKind, type PlacedPiece } from './sim/build';
import { BASE_O2, newVitals, spendStamina, stepVitals, type Vitals } from './sim/vitals';
import { parseSave, SAVE_VERSION, type SaveData, type Stats } from './sim/save';
import { eat, foodBonus, isFood, stepFoods, type ActiveFood } from './sim/food';
import { incomingDamage } from './sim/combat';
import { dropOnDeath, recoverCache, type DeathCache } from './sim/death';
import { BOSS_IDS, type BossId } from './sim/bosses';
import { decodeExplored, encodeExplored, markExplored } from './sim/explore';
import { parseSettings, type Settings } from './sim/settings';

/** Key kept from v0.1 so prototype saves are migrated in place. */
const SAVE_KEY = 'voidheim.save.v1';
const SETTINGS_KEY = 'voidheim.settings.v1';
const WALK_SPEED = 5;
const SPRINT_SPEED = 8.5;
const JUMP_VELOCITY = 6.5;
const GRAVITY = 18;
const PLAYER_RADIUS = 0.45;
const ATTACK_STAMINA = 6;
const JUMP_STAMINA = 10;
const DODGE_STAMINA = 20;
const DODGE_TIME = 0.4;
const DODGE_SPEED = 9;
const ATTACK_COOLDOWN = 0.5;
const ATTACK_ARC = 1.1;
const AUTOSAVE_SECONDS = 15;
const RESPAWN_SECONDS = 3;
const BUILD_REACH = 3.5;
const INTERACT_RANGE = 2.5;
const EXPLORE_RADIUS = 40;
const RAID_EVERY_NIGHTS = 3;
const MOUSE_SCALE = 0.0025;
/** Far enough from the pod that the chase camera behind you never ends up inside the hull. */
const SPAWN_Z = 8;

const BOSS_NAMES: Record<BossId, string> = { brood_mother: 'Brood Mother', queen: 'Hive Queen' };

function newSave(): SaveData {
  return {
    version: SAVE_VERSION,
    seed: Math.floor(Math.random() * 1e9),
    player: { x: 0, y: null, z: SPAWN_Z },
    progress: newProgress(),
    pieces: [],
    time: DAY_LENGTH * 0.3,
    bossesDefeated: [],
    caches: [],
    foods: [],
    explored: '',
    stats: { deaths: 0, kills: 0, crafted: 0 },
  };
}

function angleDiff(a: number, b: number): number {
  return Math.abs(Math.atan2(Math.sin(a - b), Math.cos(a - b)));
}

function el<T extends HTMLElement = HTMLElement>(id: string): T {
  const node = document.getElementById(id);
  if (!node) throw new Error(`Element #${id} missing from index.html`);
  return node as T;
}

type InteractTarget =
  | { kind: 'cache'; cache: DeathCache }
  | { kind: 'door'; piece: BuiltPiece }
  | { kind: 'fabricator' };

class Game {
  private readonly renderer: THREE.WebGLRenderer;
  private readonly camera = new THREE.PerspectiveCamera(65, 1, 0.1, 2500);
  private readonly world: World;
  private readonly enemies: Enemies;
  private readonly base: Base;
  private readonly hud = new Hud();
  private readonly map: MapView;
  private progress: Progress;
  private vitals: Vitals;
  private foods: ActiveFood[];
  private caches: DeathCache[];
  private readonly cacheMeshes = new Map<number, THREE.Group>();
  private bossesDefeated: BossId[];
  private stats: Stats;
  private readonly explored: Uint8Array;
  private time: number;

  private readonly pos = new THREE.Vector3();
  private velY = 0;
  private grounded = true;
  private facing = Math.PI;
  /** Camera starts behind the player, looking at the pod (camera behind on +z, clear of the hull). */
  private camYaw = 0;
  private camPitch = 0.35;
  private readonly model: THREE.Group;
  private readonly toolHolder: THREE.Group;
  private attackCd = 0;
  private swing = 0;
  private walkCycle = 0;
  private blocking = false;
  private dodgeT = 0;
  private readonly dodgeDir = new THREE.Vector3();

  private readonly keys = new Set<string>();
  private mouseDown = false;
  private buildMode = false;
  private buildPiece: PieceKind = 'floor';
  private buildRot = 0;
  private ghost: THREE.Group | null = null;
  private ghostTarget: { piece: PlacedPiece; y: number } | null = null;
  private readonly ghostOk = new THREE.MeshBasicMaterial({ color: 0x52f2c6, transparent: true, opacity: 0.45, depthWrite: false });
  private readonly ghostBad = new THREE.MeshBasicMaterial({ color: 0xe5484d, transparent: true, opacity: 0.45, depthWrite: false });

  private deadFor: number | null = null;
  private lastHitBy = 'suffocation';
  private saveTimer = AUTOSAVE_SECONDS;
  private exploreTimer = 0;
  private exhaustedMsgAt = -10;
  private sealedMsgAt = -100;
  private wasNight: boolean;
  paused = false;
  /** Set when we release pointer lock ourselves (panels), so the async unlock event doesn't pause. */
  intentionalUnlock = false;

  constructor(
    private readonly canvas: HTMLCanvasElement,
    save: SaveData,
    private settings: Settings,
    private readonly sfx: Sfx,
    private readonly onVictory: (stats: Stats, days: number) => void,
  ) {
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
    this.renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;

    this.world = new World(save.seed);
    this.enemies = new Enemies(this.world);
    this.base = new Base(this.world);
    this.map = new MapView((x, z) => this.world.height(x, z));
    this.progress = save.progress;
    this.time = save.time;
    this.bossesDefeated = [...save.bossesDefeated];
    this.stats = { ...save.stats };
    this.foods = save.foods;
    this.caches = [];
    for (const c of save.caches) this.addCache(c);
    this.explored = decodeExplored(save.explored);
    this.vitals = newVitals(this.maxOxygen());
    this.wasNight = this.world.isNight(this.time);

    const astro = makeAstronaut();
    this.model = astro.root;
    this.toolHolder = astro.tool;
    this.world.scene.add(this.model);
    this.equip(this.progress.equipped, false);

    for (const p of save.pieces) this.base.add(p, p.hp, p.y);
    const { x, y, z } = save.player;
    this.pos.set(x, 0, z);
    this.pos.y = this.base.groundHeight(x, z, y ?? this.world.height(x, z) + 0.5);
    this.updateBeacons();
    this.applySettings(settings);

    this.bindInput();
    this.resize();
    addEventListener('resize', () => this.resize());
    addEventListener('beforeunload', () => this.save());
    this.hud.show();
    this.hud.message('Pod systems online. Oxygen bubble active.');
  }

  start(): void {
    const clock = new THREE.Clock();
    const frame = () => {
      const dt = Math.min(clock.getDelta(), 0.05);
      if (!this.paused) this.update(dt);
      this.renderer.render(this.world.scene, this.camera);
      requestAnimationFrame(frame);
    };
    frame();
  }

  lockPointer(): void {
    // Pointer lock can be refused (no user gesture, headless); the game still runs without it.
    this.canvas.requestPointerLock()?.catch?.(() => undefined);
  }

  private releasePointer(): void {
    if (document.pointerLockElement !== this.canvas) return;
    this.intentionalUnlock = true;
    document.exitPointerLock();
  }

  pause(): void {
    this.paused = true;
    this.keys.clear();
    this.mouseDown = false;
    this.blocking = false;
    this.save();
  }

  resume(): void {
    this.paused = false;
    this.keys.clear();
    this.mouseDown = false;
    this.blocking = false;
    this.lockPointer();
  }

  applySettings(s: Settings): void {
    this.settings = s;
    this.camera.fov = s.fov;
    this.camera.updateProjectionMatrix();
    this.sfx.setVolume(s.volume);
  }

  private play(name: SfxName): void {
    this.sfx.play(name);
  }

  // ---------- frame update ----------

  private update(dt: number): void {
    this.time += dt;
    const alive = this.deadFor === null;
    if (!alive) {
      this.deadFor = (this.deadFor as number) - dt;
      if (this.deadFor <= 0) this.respawn();
    } else {
      this.updatePlayer(dt);
    }

    const breathable = this.base.isBreathable(this.pos.x, this.pos.z);
    if (this.deadFor === null) {
      this.foods = stepFoods(this.foods, dt);
      const bonus = foodBonus(this.foods);
      const maxHealth = 100 + bonus.health;
      const maxStamina = 100 + bonus.stamina;
      this.vitals = {
        ...this.vitals,
        maxHealth,
        maxStamina,
        health: Math.min(this.vitals.health, maxHealth),
        stamina: Math.min(this.vitals.stamina, maxStamina),
      };
      this.vitals = stepVitals(this.vitals, { dt, breathable, sprinting: this.isSprinting() });
      if (this.vitals.oxygen <= 0) this.lastHitBy = 'suffocation';
      if (this.vitals.health <= 0) this.die();
    }

    this.enemies.update({
      dt,
      time: this.time,
      player: this.pos,
      playerAlive: this.deadFor === null,
      awakeBosses: this.awakeBosses(),
      isBreathable: (x, z) => this.base.isBreathable(x, z),
      resolveCollision: (x, z, r, feet) => this.base.resolveCollision(x, z, r, feet),
      pieceNear: (x, z, range) => this.base.nearest(x, z, range, (p) => !p.open && pieceHalfExtents(p.data) !== null),
      hitPiece: (p, dmg) => this.hitPiece(p, dmg),
      hitPlayer: (dmg, by) => this.hitPlayer(dmg, by),
      event: (e) => this.onEnemyEvent(e),
    });
    this.world.update(this.time, this.pos);
    this.updateNight();
    this.updateGhost();
    this.updateCamera();

    this.exploreTimer -= dt;
    if (this.exploreTimer <= 0) {
      this.exploreTimer = 0.5;
      markExplored(this.explored, this.pos.x, this.pos.z, EXPLORE_RADIUS);
    }
    this.updateHud(breathable);

    this.saveTimer -= dt;
    if (this.saveTimer <= 0) {
      this.saveTimer = AUTOSAVE_SECONDS;
      this.save();
    }
  }

  private isSprinting(): boolean {
    const moving = ['KeyW', 'KeyA', 'KeyS', 'KeyD'].some((k) => this.keys.has(k));
    return this.deadFor === null && !this.hud.panelOpen && !this.blocking && moving && this.keys.has('ShiftLeft') && this.vitals.stamina > 1;
  }

  private updatePlayer(dt: number): void {
    const fwd = new THREE.Vector3(-Math.sin(this.camYaw), 0, -Math.cos(this.camYaw));
    const right = new THREE.Vector3(Math.cos(this.camYaw), 0, -Math.sin(this.camYaw));
    const move = new THREE.Vector3();
    if (!this.hud.panelOpen) {
      if (this.keys.has('KeyW')) move.add(fwd);
      if (this.keys.has('KeyS')) move.sub(fwd);
      if (this.keys.has('KeyD')) move.add(right);
      if (this.keys.has('KeyA')) move.sub(right);
    }
    let moving = move.lengthSq() > 0;
    let speed = this.isSprinting() ? SPRINT_SPEED : this.blocking ? WALK_SPEED * 0.5 : WALK_SPEED;
    if (this.dodgeT > 0) {
      this.dodgeT -= dt;
      move.copy(this.dodgeDir);
      speed = DODGE_SPEED;
      moving = true;
    }
    if (moving) {
      move.normalize();
      const lim = WORLD_HALF - 2;
      const next = this.base.resolveCollision(this.pos.x + move.x * speed * dt, this.pos.z + move.z * speed * dt, PLAYER_RADIUS, this.pos.y);
      this.pos.x = THREE.MathUtils.clamp(next.x, -lim, lim);
      this.pos.z = THREE.MathUtils.clamp(next.z, -lim, lim);
      if (this.dodgeT <= 0) {
        const target = this.blocking ? this.camYaw + Math.PI : Math.atan2(move.x, move.z);
        this.facing += Math.atan2(Math.sin(target - this.facing), Math.cos(target - this.facing)) * Math.min(1, dt * 12);
      }
      this.walkCycle += dt * speed * 1.6;
    } else if (this.blocking) {
      this.facing = this.camYaw + Math.PI;
    }

    this.velY -= GRAVITY * dt;
    this.pos.y += this.velY * dt;
    const ground = this.base.groundHeight(this.pos.x, this.pos.z, this.pos.y);
    this.grounded = this.pos.y <= ground;
    if (this.grounded) {
      this.pos.y = ground;
      this.velY = 0;
    }

    this.attackCd -= dt;
    this.swing = Math.max(0, this.swing - dt);
    if (this.mouseDown && !this.buildMode && !this.hud.panelOpen && !this.blocking && this.attackCd <= 0) this.attack();

    const bob = moving && this.grounded ? Math.abs(Math.sin(this.walkCycle)) * 0.06 : 0;
    this.model.position.set(this.pos.x, this.pos.y + bob, this.pos.z);
    this.model.rotation.y = this.facing;
    this.model.scale.y = this.dodgeT > 0 ? 0.65 : 1;
    this.toolHolder.rotation.x = this.blocking ? -1.2 : -Math.sin((this.swing / 0.3) * Math.PI) * 1.8;
    this.toolHolder.rotation.z = this.blocking ? 1.2 : 0;
  }

  private updateCamera(): void {
    const dist = 6.5;
    const target = new THREE.Vector3(this.pos.x, this.pos.y + 1.6, this.pos.z);
    const cp = Math.cos(this.camPitch);
    const cam = new THREE.Vector3(
      target.x + Math.sin(this.camYaw) * cp * dist,
      target.y + Math.sin(this.camPitch) * dist,
      target.z + Math.cos(this.camYaw) * cp * dist,
    );
    cam.y = Math.max(cam.y, this.world.height(cam.x, cam.z) + 0.4);
    this.camera.position.copy(cam);
    this.camera.lookAt(target);
  }

  private updateNight(): void {
    const night = this.world.isNight(this.time);
    this.sfx.ambient(night);
    if (night === this.wasNight) return;
    this.wasNight = night;
    if (!night) {
      this.hud.message('Dawn. The creatures retreat.');
      return;
    }
    const nightNo = Math.floor(this.time / DAY_LENGTH) + 1;
    const gen = this.base.nearest(this.pos.x, this.pos.z, Infinity, (p) => p.data.kind === 'generator');
    const atBase = this.deadFor === null && this.base.inGeneratorBubble(this.pos.x, this.pos.z);
    if (nightNo % RAID_EVERY_NIGHTS === 0 && atBase && gen) {
      const size = Math.min(10, 4 + Math.floor(nightNo / RAID_EVERY_NIGHTS));
      this.enemies.spawnRaid({ x: gen.data.x, z: gen.data.z }, size, this.bossesDefeated.includes('brood_mother'));
      this.hud.showBanner('RAID INCOMING');
      this.hud.message(`A swarm of ${size} is heading for your base. Hold the walls.`);
      this.play('alarm');
    } else {
      this.hud.message('Night falls. Stay near your O2 bubble.');
    }
  }

  private updateHud(breathable: boolean): void {
    this.hud.vitals(this.vitals, breathable);
    this.hud.setInventory(this.progress.inventory);
    this.hud.setFoods(this.foods);
    this.hud.setHotbar(this.progress);
    this.hud.setBuildBar(this.buildMode, this.buildPiece, this.progress.inventory);
    const boss = this.enemies.boss();
    this.hud.setBoss(boss ? { name: CREATURE_DEFS[boss.kind].name, hp: boss.hp, max: CREATURE_DEFS[boss.kind].hp } : null);

    const phase = (this.time % DAY_LENGTH) / DAY_LENGTH;
    const hours = Math.floor(phase * 24);
    const mins = Math.floor((phase * 24 * 60) % 60);
    const day = Math.floor(this.time / DAY_LENGTH) + 1;
    const zone = zoneAt(this.pos.x, this.pos.z) === 'plains' ? 'Drift Plains' : 'Shard Wastes';
    const night = this.world.isNight(this.time) ? ' · NIGHT' : '';
    const clock = `${String(hours).padStart(2, '0')}:${String(mins).padStart(2, '0')}`;
    this.hud.setStatus(`${zone} · Day ${day} · ${clock}${night}`, this.objective());

    const target = this.deadFor === null && !this.hud.panelOpen ? this.interactTarget() : null;
    this.hud.setPrompt(target ? `[E] ${this.interactLabel(target)}` : null);

    const markers = this.markers();
    this.map.drawCompass(this.camYaw, this.pos, markers.filter((m) => m.label !== 'O2'));
    this.map.draw(this.explored, markers, { x: this.pos.x, z: this.pos.z, facing: this.facing });

    const queen = this.world.lairs.queen;
    if (!this.bossesDefeated.includes('brood_mother') && Math.hypot(this.pos.x - queen.x, this.pos.z - queen.z) < 45 && this.time - this.sealedMsgAt > 12) {
      this.sealedMsgAt = this.time;
      this.hud.message('The hive is sealed shut. Something in the plains still feeds it — find the orange beacon.');
    }
  }

  private markers(): Marker[] {
    const list: Marker[] = [{ x: 0, z: 0, color: '#ffffff', label: 'Pod' }];
    const next = this.nextBoss();
    if (next) {
      const lair = this.world.lairs[next];
      list.push({ ...lair, color: next === 'queen' ? '#c77dff' : '#ff8a3d', label: BOSS_NAMES[next] });
    }
    for (const c of this.caches) list.push({ x: c.x, z: c.z, color: '#ffcc33', label: 'Cache' });
    for (const g of this.base.generators()) list.push({ x: g.data.x, z: g.data.z, color: '#40d8ff', label: 'O2' });
    return list;
  }

  private objective(): string {
    const tools = this.progress.tools;
    const beaten = (b: BossId) => this.bossesDefeated.includes(b);
    if (this.caches.length) return 'Recover your gear from the death cache (yellow marker on the compass).';
    if (beaten('queen')) return 'The hive is silent. The planet is yours — keep building.';
    if (beaten('brood_mother')) {
      if (!tools.includes('plasma_cutter')) return "Fabricate the Plasma Cutter using the Mother's mandible.";
      if (!tools.includes('crystal_lance')) return 'Cross into the red Shard Wastes. Cut void crystals and forge the Crystal Lance.';
      return 'Follow the violet beacon. Kill the Hive Queen.';
    }
    if (!tools.includes('ferrite_drill')) return 'Harvest fungal stalks (biomass) and boulders (regolith). Craft a Ferrite Drill at the pod [E].';
    return 'Mine ferrite, build a base with an O2 generator, eat well, then hunt the Brood Mother under the orange beacon.';
  }

  // ---------- bosses ----------

  private nextBoss(): BossId | null {
    return BOSS_IDS.find((b) => !this.bossesDefeated.includes(b)) ?? null;
  }

  /** Bosses are fought in order; only the next one can spawn. */
  private awakeBosses(): BossId[] {
    const next = this.nextBoss();
    return next ? [next] : [];
  }

  private updateBeacons(): void {
    const next = this.nextBoss();
    for (const b of BOSS_IDS) this.world.setBeacon(b, b === next);
  }

  private onEnemyEvent(e: EnemyEvent): void {
    const sounds: Record<EnemyEvent, SfxName> = { bite: 'enemy', slam: 'slam', charge: 'boss', boss_spawn: 'boss' };
    this.play(sounds[e]);
    if (e === 'boss_spawn') {
      const boss = this.enemies.boss();
      if (boss) this.hud.showBanner(CREATURE_DEFS[boss.kind].name.toUpperCase());
    }
    if (e === 'slam') this.hud.message('Ground slam! Dodge [F] out of the red ring.');
  }

  // ---------- combat & harvesting ----------

  private attack(): void {
    const spent = spendStamina(this.vitals, ATTACK_STAMINA);
    if (!spent) {
      if (this.time - this.exhaustedMsgAt > 2) {
        this.exhaustedMsgAt = this.time;
        this.hud.message('Too exhausted to swing.');
      }
      return;
    }
    this.vitals = spent;
    this.attackCd = ATTACK_COOLDOWN;
    this.swing = 0.3;
    this.facing = this.camYaw + Math.PI;
    this.play('swing');
    const tool = TOOLS[this.progress.equipped];

    const inReach = (x: number, z: number, radius: number) => {
      const dx = x - this.pos.x;
      const dz = z - this.pos.z;
      const d = Math.hypot(dx, dz) - radius;
      const ok = d <= tool.range && (d < 0.6 || angleDiff(Math.atan2(dx, dz), this.facing) < ATTACK_ARC);
      return ok ? d : null;
    };

    let bestEnemy: { e: Enemy; d: number } | null = null;
    for (const e of this.enemies.list) {
      const d = inReach(e.x, e.z, CREATURE_DEFS[e.kind].radius);
      if (d !== null && (!bestEnemy || d < bestEnemy.d)) bestEnemy = { e, d };
    }
    if (bestEnemy) {
      this.play('hit');
      const drops = this.enemies.damage(bestEnemy.e, tool.damage, this.pos);
      if (drops) this.onKill(bestEnemy.e, drops);
      return;
    }

    let bestNode: { n: ResourceNode; d: number } | null = null;
    for (const n of this.world.nodes) {
      if (n.respawnAt !== null) continue;
      const d = inReach(n.x, n.z, NODE_DEFS[n.kind].radius);
      if (d !== null && (!bestNode || d < bestNode.d)) bestNode = { n, d };
    }
    if (!bestNode) return;
    const def = NODE_DEFS[bestNode.n.kind];
    if (def.tier > tool.tier) {
      const need = TOOL_ORDER.find((id) => TOOLS[id].tier >= def.tier);
      this.hud.message(`${def.label} is too hard — needs a ${need ? TOOLS[need].name : `tier ${def.tier} tool`}.`);
      this.play('block');
      return;
    }
    this.play('harvest');
    const drop = this.world.damageNode(bestNode.n, tool.damage, this.time);
    if (drop) {
      this.play('break');
      this.gain(drop.item, drop.qty);
    }
  }

  private onKill(e: Enemy, drops: [Item, number][]): void {
    this.stats.kills++;
    for (const [item, qty] of drops) this.gain(item, qty);
    if (!e.boss) return;
    this.bossesDefeated = [...this.bossesDefeated, e.boss];
    this.updateBeacons();
    this.hud.setBoss(null);
    this.play('boss');
    if (e.boss === 'brood_mother') {
      this.hud.showBanner('BROOD MOTHER SLAIN', 5);
      this.hud.message("Mother's Mandible acquired — the Plasma Cutter can now be fabricated.");
      this.hud.message('The hive in the wastes has unsealed. Its violet beacon is lit.');
    } else {
      this.onVictory(this.stats, Math.floor(this.time / DAY_LENGTH) + 1);
    }
    this.save();
  }

  private gain(item: Item, qty: number): void {
    this.progress = { ...this.progress, inventory: add(this.progress.inventory, item, qty) };
    this.hud.message(`+${qty} ${ITEMS[item]}`);
  }

  private hitPlayer(raw: number, by: string): void {
    if (this.deadFor !== null) return;
    const r = incomingDamage(raw, { blocking: this.blocking, dodging: this.dodgeT > 0, stamina: this.vitals.stamina });
    if (r.outcome === 'dodged') return;
    this.vitals = {
      ...this.vitals,
      health: Math.max(0, this.vitals.health - r.damage),
      stamina: Math.max(0, this.vitals.stamina - r.staminaCost),
    };
    this.lastHitBy = by;
    if (r.outcome === 'blocked') {
      this.play('block');
      return;
    }
    if (r.outcome === 'guard_break') this.hud.message('Guard broken — out of stamina!');
    this.play('hurt');
    this.hud.hurtFlash();
  }

  private hitPiece(p: BuiltPiece, damage: number): void {
    this.play('hit');
    if (!this.base.damage(p, damage)) return;
    this.play('break');
    this.hud.message(`Your ${PIECES[p.data.kind].name} was destroyed!`);
  }

  private die(): void {
    this.deadFor = RESPAWN_SECONDS;
    this.stats.deaths++;
    this.model.visible = false;
    this.mouseDown = false;
    this.blocking = false;
    this.dodgeT = 0;
    this.play('death');
    const nextId = Math.max(0, ...this.caches.map((c) => c.id)) + 1;
    const dropped = dropOnDeath(this.progress, this.caches, { x: this.pos.x, z: this.pos.z }, nextId);
    this.progress = dropped.progress;
    const fresh = dropped.caches.find((c) => c.id === nextId);
    if (fresh) this.addCache(fresh);
    this.foods = [];
    el('dead-reason').textContent = this.lastHitBy === 'suffocation' ? 'You ran out of oxygen.' : `Killed by ${this.lastHitBy}.`;
    el('dead').hidden = false;
    this.hud.closePanels();
    this.setBuildMode(false);
    this.save();
  }

  private respawn(): void {
    this.deadFor = null;
    this.enemies.clear();
    let spawn = { x: 0, z: SPAWN_Z };
    let best = Math.hypot(this.pos.x, this.pos.z);
    for (const g of this.base.generators()) {
      const d = Math.hypot(this.pos.x - g.data.x, this.pos.z - g.data.z);
      if (d < best) {
        best = d;
        spawn = { x: g.data.x + 2, z: g.data.z + 2 };
      }
    }
    const feet = this.world.height(spawn.x, spawn.z);
    const safe = this.base.resolveCollision(spawn.x, spawn.z, PLAYER_RADIUS, feet);
    this.pos.set(safe.x, 0, safe.z);
    this.pos.y = this.base.groundHeight(safe.x, safe.z, feet + 0.5);
    this.velY = 0;
    this.vitals = newVitals(this.maxOxygen());
    this.model.visible = true;
    el('dead').hidden = true;
    this.hud.message(this.caches.length ? 'Body re-printed. Your items wait in a death cache — follow the yellow marker.' : 'Body re-printed.');
  }

  private addCache(c: DeathCache): void {
    this.caches = [...this.caches.filter((x) => x.id !== c.id), c];
    const mesh = makeCache();
    mesh.position.set(c.x, this.world.height(c.x, c.z), c.z);
    this.world.scene.add(mesh);
    this.cacheMeshes.set(c.id, mesh);
  }

  // ---------- interaction ----------

  private interactTarget(): InteractTarget | null {
    const cache = this.caches.find((c) => Math.hypot(c.x - this.pos.x, c.z - this.pos.z) < INTERACT_RANGE);
    if (cache) return { kind: 'cache', cache };
    const door = this.base.nearest(this.pos.x, this.pos.z, INTERACT_RANGE, (p) => p.data.kind === 'door' && Math.abs(p.obj.position.y - this.pos.y) < 1.5);
    if (door) return { kind: 'door', piece: door };
    if (this.base.nearFabricator(this.pos.x, this.pos.z)) return { kind: 'fabricator' };
    return null;
  }

  private interactLabel(t: InteractTarget): string {
    if (t.kind === 'cache') return 'Recover death cache';
    if (t.kind === 'door') return t.piece.open ? 'Close hatch' : 'Open hatch';
    return 'Fabricator';
  }

  private interact(): void {
    if (this.hud.panelOpen) return this.closePanels();
    const t = this.interactTarget();
    if (!t) return this.hud.message('Nothing to use here. Fabricators are at the pod or wherever you build one [B].');
    if (t.kind === 'cache') {
      const r = recoverCache(this.progress, this.caches, t.cache.id);
      this.progress = r.progress;
      this.caches = r.caches;
      const mesh = this.cacheMeshes.get(t.cache.id);
      if (mesh) {
        this.world.scene.remove(mesh);
        disposeAll(mesh);
      }
      this.cacheMeshes.delete(t.cache.id);
      this.play('pickup');
      this.hud.message('Death cache recovered.');
      this.save();
      return;
    }
    if (t.kind === 'door') {
      this.base.toggleDoor(t.piece);
      this.play('door');
      return;
    }
    this.mouseDown = false;
    this.hud.openCraft(this.progress, (id) => this.doCraft(id));
    this.releasePointer();
  }

  private closePanels(): void {
    this.hud.closePanels();
    this.lockPointer();
  }

  private toggleInventory(): void {
    if (this.hud.inventoryOpen) return this.closePanels();
    this.mouseDown = false;
    this.hud.openInventory(this.progress.inventory, (item) => this.useItem(item));
    this.releasePointer();
  }

  // ---------- items, crafting ----------

  private maxOxygen(): number {
    return BASE_O2 + this.progress.o2Tanks * O2_PER_TANK;
  }

  private equip(toolId: Progress['equipped'], announce = true): void {
    this.progress = { ...this.progress, equipped: toolId };
    this.toolHolder.clear();
    this.toolHolder.add(makeToolMesh(toolId));
    if (announce) this.hud.message(`Equipped ${TOOLS[toolId].name}.`);
  }

  private useItem(item: Item): void {
    if (item === 'medkit') this.useMedkit();
    else if (isFood(item)) {
      if (count(this.progress.inventory, item) === 0) return;
      const r = eat(this.foods, item);
      if (!r.ok) return this.hud.message(r.reason);
      this.foods = r.foods;
      this.progress = { ...this.progress, inventory: pay(this.progress.inventory, { [item]: 1 }) };
      this.play('pickup');
      this.hud.message(`Ate ${ITEMS[item]}.`);
    }
    if (this.hud.inventoryOpen) this.hud.renderInventory(this.progress.inventory, (i) => this.useItem(i));
  }

  private useMedkit(): void {
    if (count(this.progress.inventory, 'medkit') === 0) return this.hud.message('No medkits. Craft one at a fabricator.');
    if (this.vitals.health >= this.vitals.maxHealth) return this.hud.message('Already at full health.');
    this.progress = { ...this.progress, inventory: pay(this.progress.inventory, { medkit: 1 }) };
    this.vitals = { ...this.vitals, health: Math.min(this.vitals.maxHealth, this.vitals.health + MEDKIT_HEAL) };
    this.play('pickup');
    this.hud.message(`Medkit used. +${MEDKIT_HEAL} health.`);
  }

  private doCraft(recipeId: string): void {
    const result = craft(this.progress, recipeId);
    if (!result.ok) return this.hud.message(result.reason);
    const before = this.progress;
    this.progress = result.progress;
    this.stats.crafted++;
    if (result.progress.equipped !== before.equipped) this.equip(result.progress.equipped, false);
    if (result.progress.o2Tanks !== before.o2Tanks) this.vitals = { ...this.vitals, maxOxygen: this.maxOxygen() };
    this.play('craft');
    this.hud.message(`Fabricated: ${recipeId.replace('_', ' ')}.`);
    this.hud.renderRecipes(this.progress, (id) => this.doCraft(id));
    this.save();
  }

  // ---------- building ----------

  private setBuildMode(on: boolean): void {
    this.buildMode = on;
    if (!on && this.ghost) {
      this.world.scene.remove(this.ghost);
      disposeGeometry(this.ghost);
      this.ghost = null;
      this.ghostTarget = null;
    }
    if (on) this.makeGhost();
  }

  private makeGhost(): void {
    if (this.ghost) {
      this.world.scene.remove(this.ghost);
      disposeGeometry(this.ghost);
    }
    this.ghost = makePiece(this.buildPiece);
    this.ghost.traverse((o) => {
      if (o instanceof THREE.Mesh) {
        o.material = this.ghostOk;
        o.castShadow = false;
      }
    });
    this.world.scene.add(this.ghost);
  }

  private placementProblem(p: PlacedPiece, y: number): string | null {
    const cost = PIECES[p.kind].cost;
    if (!canAfford(this.progress.inventory, cost)) return `Need ${formatCost(cost)}.`;
    if (Math.hypot(p.x, p.z) < 4.5) return 'Too close to the pod.';
    if (Math.abs(p.x) > WORLD_HALF - 3 || Math.abs(p.z) > WORLD_HALF - 3) return 'Edge of the survey zone.';
    if (this.base.occupied(p, y)) return 'Something is already built there.';
    return null;
  }

  private updateGhost(): void {
    if (!this.buildMode || !this.ghost) return;
    const tx = this.pos.x - Math.sin(this.camYaw) * BUILD_REACH;
    const tz = this.pos.z - Math.cos(this.camYaw) * BUILD_REACH;
    const piece = snapPiece(this.buildPiece, tx, tz, this.buildRot);
    const y = this.base.supportHeight(piece, this.pos.y);
    this.ghostTarget = { piece, y };
    this.ghost.position.set(piece.x, y + 0.02, piece.z);
    this.ghost.rotation.y = (piece.rot * Math.PI) / 2;
    const mat = this.placementProblem(piece, y) ? this.ghostBad : this.ghostOk;
    this.ghost.traverse((o) => {
      if (o instanceof THREE.Mesh) o.material = mat;
    });
  }

  private place(): void {
    if (!this.ghostTarget) return;
    const { piece, y } = this.ghostTarget;
    const problem = this.placementProblem(piece, y);
    if (problem) return this.hud.message(problem);
    this.progress = { ...this.progress, inventory: pay(this.progress.inventory, PIECES[piece.kind].cost) };
    this.base.add(piece, PIECES[piece.kind].maxHp, y);
    this.play('place');
    this.save();
  }

  /** The built piece the ghost is pointing at, preferring the one at the ghost's height. */
  private pieceAtGhost(): BuiltPiece | null {
    if (!this.ghost) return null;
    const g = this.ghost.position;
    let best: BuiltPiece | null = null;
    let bestScore = Infinity;
    for (const p of this.base.pieces) {
      const d = Math.hypot(p.data.x - g.x, p.data.z - g.z);
      if (d > 1.6) continue;
      const score = d + Math.abs(p.obj.position.y - g.y);
      if (score < bestScore) {
        bestScore = score;
        best = p;
      }
    }
    return best;
  }

  private dismantle(): void {
    const best = this.pieceAtGhost();
    if (!best) return this.hud.message('Nothing to dismantle there.');
    this.base.remove(best);
    this.progress = { ...this.progress, inventory: refund(this.progress.inventory, PIECES[best.data.kind].cost) };
    this.play('break');
    this.hud.message(`${PIECES[best.data.kind].name} dismantled. Materials refunded.`);
    this.save();
  }

  private repair(): void {
    const p = this.pieceAtGhost();
    if (!p) return this.hud.message('Nothing to repair there.');
    if (!this.base.nearFabricator(p.data.x, p.data.z)) return this.hud.message('Repairs need a fabricator within 6 m of the piece.');
    const max = this.base.maxHp(p);
    if (p.hp >= max) return this.hud.message(`${PIECES[p.data.kind].name} is undamaged.`);
    p.hp = max;
    this.play('craft');
    this.hud.message(`${PIECES[p.data.kind].name} repaired.`);
    this.save();
  }

  // ---------- input ----------

  private bindInput(): void {
    addEventListener('keydown', (e) => {
      if (e.code === 'Tab') e.preventDefault();
      this.keys.add(e.code);
      if (e.repeat) return;
      if (this.paused || this.deadFor !== null) return;
      this.onKey(e.code);
    });
    addEventListener('keyup', (e) => this.keys.delete(e.code));
    addEventListener('blur', () => {
      this.keys.clear();
      this.mouseDown = false;
      this.blocking = false;
    });
    this.canvas.addEventListener('contextmenu', (e) => e.preventDefault());
    this.canvas.addEventListener('mousedown', (e) => {
      if (this.paused || this.hud.panelOpen) return;
      if (document.pointerLockElement !== this.canvas) this.lockPointer();
      if (this.deadFor !== null) return;
      if (e.button === 2 && !this.buildMode) this.blocking = true;
      if (e.button !== 0) return;
      if (this.buildMode) this.place();
      else this.mouseDown = true;
    });
    addEventListener('mouseup', (e) => {
      if (e.button === 0) this.mouseDown = false;
      if (e.button === 2) this.blocking = false;
    });
    addEventListener('mousemove', (e) => {
      if (document.pointerLockElement !== this.canvas || this.paused) return;
      const k = MOUSE_SCALE * this.settings.sensitivity;
      this.camYaw -= e.movementX * k;
      this.camPitch = THREE.MathUtils.clamp(this.camPitch + e.movementY * k * (this.settings.invertY ? -1 : 1), -0.35, 1.15);
    });
  }

  private onKey(code: string): void {
    if (code === 'Escape') {
      if (this.hud.panelOpen) this.closePanels();
      else if (this.map.open) this.map.toggle();
      else requestPause();
      return;
    }
    if (code === 'Tab') return this.toggleInventory();
    if (code === 'KeyE') return this.interact();
    if (code === 'KeyM') return this.map.toggle();
    if (this.hud.panelOpen) return;
    if (code === 'Space' && this.grounded) {
      const spent = spendStamina(this.vitals, JUMP_STAMINA);
      if (spent) {
        this.vitals = spent;
        this.velY = JUMP_VELOCITY;
      }
    }
    if (code === 'KeyF') this.dodge();
    if (code === 'KeyQ') this.useMedkit();
    if (code === 'KeyB') this.setBuildMode(!this.buildMode);
    if (this.buildMode && code === 'KeyR') this.buildRot = (this.buildRot + 1) % 4;
    if (this.buildMode && code === 'KeyX') this.dismantle();
    if (this.buildMode && code === 'KeyV') this.repair();
    const digit = code.startsWith('Digit') ? Number(code.slice(5)) - 1 : -1;
    if (digit < 0) return;
    if (this.buildMode) {
      if (digit >= PIECE_ORDER.length) return;
      this.buildPiece = PIECE_ORDER[digit];
      this.makeGhost();
      return;
    }
    if (digit >= TOOL_ORDER.length) return;
    const tool = TOOL_ORDER[digit];
    if (this.progress.tools.includes(tool)) this.equip(tool);
    else this.hud.message(`${TOOLS[tool].name} not fabricated yet.`);
  }

  private dodge(): void {
    if (this.dodgeT > 0 || !this.grounded) return;
    const spent = spendStamina(this.vitals, DODGE_STAMINA);
    if (!spent) return this.hud.message('Too exhausted to dodge.');
    this.vitals = spent;
    this.dodgeT = DODGE_TIME;
    const fwd = new THREE.Vector3(-Math.sin(this.camYaw), 0, -Math.cos(this.camYaw));
    const right = new THREE.Vector3(Math.cos(this.camYaw), 0, -Math.sin(this.camYaw));
    this.dodgeDir.set(0, 0, 0);
    if (this.keys.has('KeyW')) this.dodgeDir.add(fwd);
    if (this.keys.has('KeyS')) this.dodgeDir.sub(fwd);
    if (this.keys.has('KeyD')) this.dodgeDir.add(right);
    if (this.keys.has('KeyA')) this.dodgeDir.sub(right);
    if (this.dodgeDir.lengthSq() === 0) this.dodgeDir.copy(fwd).negate();
    this.dodgeDir.normalize();
    this.play('dodge');
  }

  // ---------- persistence ----------

  save(): void {
    const data: SaveData = {
      version: SAVE_VERSION,
      seed: this.world.seed,
      player: { x: this.pos.x, y: this.pos.y, z: this.pos.z },
      progress: this.progress,
      pieces: this.base.pieces.map((p) => ({ ...p.data, hp: p.hp, y: p.obj.position.y })),
      time: this.time,
      bossesDefeated: this.bossesDefeated,
      caches: this.caches,
      foods: this.foods,
      explored: encodeExplored(this.explored),
      stats: this.stats,
    };
    try {
      localStorage.setItem(SAVE_KEY, JSON.stringify(data));
    } catch (err) {
      this.hud.message(`Save failed: ${(err as Error).message}`);
    }
  }

  private resize(): void {
    this.renderer.setSize(innerWidth, innerHeight, false);
    this.camera.aspect = innerWidth / innerHeight;
    this.camera.updateProjectionMatrix();
  }
}

// ---------- boot / menus ----------

const canvas = el<HTMLCanvasElement>('view');
const menu = el('menu');
const buttons = el('menu-buttons');
const menuError = el('menu-error');
const settingsPanel = el('settings');
const victory = el('victory');
let game: Game | null = null;

function showError(text: string): void {
  menuError.textContent = text;
  menuError.hidden = false;
}

function loadSettings(): Settings {
  const { settings, error } = parseSettings(localStorage.getItem(SETTINGS_KEY));
  if (error) showError(`Settings reset: ${error}.`);
  return settings;
}

let settings = loadSettings();
const sfx = new Sfx(settings.volume);

function saveSettings(): void {
  localStorage.setItem(SETTINGS_KEY, JSON.stringify(settings));
  game?.applySettings(settings);
}

function bindSettings(): void {
  const sens = el<HTMLInputElement>('set-sensitivity');
  const fov = el<HTMLInputElement>('set-fov');
  const vol = el<HTMLInputElement>('set-volume');
  const inv = el<HTMLInputElement>('set-invert');
  const sync = () => {
    sens.value = String(settings.sensitivity);
    fov.value = String(settings.fov);
    vol.value = String(settings.volume);
    inv.checked = settings.invertY;
  };
  sync();
  const update = () => {
    settings = { sensitivity: Number(sens.value), fov: Number(fov.value), volume: Number(vol.value), invertY: inv.checked };
    sfx.setVolume(settings.volume);
    saveSettings();
  };
  for (const input of [sens, fov, vol, inv]) input.addEventListener('input', update);
  el('settings-close').addEventListener('click', () => {
    settingsPanel.hidden = true;
    menu.hidden = false;
  });
}

function openSettings(): void {
  menu.hidden = true;
  settingsPanel.hidden = false;
}

function loadSave(): SaveData | null {
  const raw = localStorage.getItem(SAVE_KEY);
  if (raw === null) return null;
  try {
    return parseSave(raw);
  } catch (err) {
    localStorage.setItem(`${SAVE_KEY}.corrupt`, raw);
    showError(`Could not load your save (${(err as Error).message}). A copy was kept under "${SAVE_KEY}.corrupt"; starting fresh.`);
    return null;
  }
}

function button(label: string, onClick: () => void): HTMLButtonElement {
  const b = document.createElement('button');
  b.textContent = label;
  b.addEventListener('click', onClick);
  return b;
}

function showVictory(stats: Stats, days: number): void {
  if (!game) return;
  game.pause();
  document.exitPointerLock();
  el('victory-stats').innerHTML = [
    ['Days survived', days],
    ['Deaths', stats.deaths],
    ['Creatures killed', stats.kills],
    ['Items fabricated', stats.crafted],
  ]
    .map(([k, v]) => `<span>${k}</span><b>${v}</b>`)
    .join('');
  victory.hidden = false;
}

function begin(save: SaveData): void {
  sfx.unlock();
  menu.hidden = true;
  menuError.hidden = true;
  game = new Game(canvas, save, settings, sfx, showVictory);
  // Dev-only handle for poking at state from the browser console / automated checks.
  if (import.meta.env.DEV) (window as unknown as { game: Game }).game = game;
  game.start();
  game.lockPointer();
}

function showMainMenu(): void {
  const existing = loadSave();
  const list: HTMLButtonElement[] = [];
  if (existing) list.push(button('CONTINUE', () => begin(existing)));
  list.push(
    button('NEW GAME', () => {
      if (existing && !confirm('Start a new world? Your current world will be overwritten.')) return;
      begin(newSave());
    }),
    button('SETTINGS', openSettings),
  );
  buttons.replaceChildren(...list);
}

function requestPause(): void {
  if (!game || game.paused || !victory.hidden) return;
  game.pause();
  if (document.pointerLockElement === canvas) {
    game.intentionalUnlock = true;
    document.exitPointerLock();
  }
  menu.hidden = false;
  buttons.replaceChildren(
    button('RESUME', () => {
      if (!game) return;
      menu.hidden = true;
      game.resume();
    }),
    button('SETTINGS', openSettings),
    button('SAVE & QUIT', () => {
      game?.save();
      location.reload();
    }),
  );
}

document.addEventListener('pointerlockchange', () => {
  if (!game) return;
  if (document.pointerLockElement === canvas) return;
  if (game.intentionalUnlock) {
    game.intentionalUnlock = false;
    return;
  }
  requestPause();
});

el('victory-continue').addEventListener('click', () => {
  victory.hidden = true;
  game?.resume();
});

bindSettings();
showMainMenu();
