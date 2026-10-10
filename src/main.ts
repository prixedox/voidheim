import * as THREE from 'three';
import './style.css';
import { World, NODE_DEFS, DAY_LENGTH, type ResourceNode } from './game/world';
import { Enemies, CREATURE_DEFS, type Enemy } from './game/enemies';
import { makeAstronaut, makePiece, makeToolMesh } from './game/models';
import { Hud } from './ui/hud';
import { WORLD_HALF, zoneAt } from './sim/terrain';
import {
  add, canAfford, count, craft, formatCost, ITEMS, MEDKIT_HEAL, newProgress, O2_PER_TANK, pay, refund,
  TOOL_ORDER, TOOLS, type Progress,
} from './sim/items';
import {
  CRAFT_RADIUS, GENERATOR_RADIUS, GRID, PIECE_ORDER, PIECES, pieceHalfExtents, POD_O2_RADIUS, samePlacement,
  snapPiece, type PieceKind, type PlacedPiece,
} from './sim/build';
import { BASE_O2, newVitals, spendStamina, stepVitals, type Vitals } from './sim/vitals';
import { parseSave, SAVE_VERSION, type SaveData } from './sim/save';

const SAVE_KEY = 'voidheim.save.v1';
const WALK_SPEED = 5;
const SPRINT_SPEED = 8.5;
const JUMP_VELOCITY = 6.5;
const GRAVITY = 18;
const PLAYER_RADIUS = 0.45;
const ATTACK_STAMINA = 6;
const JUMP_STAMINA = 10;
const ATTACK_COOLDOWN = 0.5;
const ATTACK_ARC = 1.1;
const AUTOSAVE_SECONDS = 15;
const RESPAWN_SECONDS = 3;
const BUILD_REACH = 3.5;
const POD_COLLIDERS = [
  { x: 0, z: 0, r: 2.3 },
  { x: 2.8, z: 1.5, r: 0.85 },
  { x: -2.6, z: 1.4, r: 0.6 },
];

interface BuiltPiece {
  data: PlacedPiece;
  obj: THREE.Group;
}

function newSave(): SaveData {
  return {
    version: SAVE_VERSION,
    seed: Math.floor(Math.random() * 1e9),
    player: { x: 0, z: 5 },
    progress: newProgress(),
    pieces: [],
    time: DAY_LENGTH * 0.3,
    queenDefeated: false,
  };
}

function angleDiff(a: number, b: number): number {
  return Math.abs(Math.atan2(Math.sin(a - b), Math.cos(a - b)));
}

class Game {
  private readonly renderer: THREE.WebGLRenderer;
  private readonly camera = new THREE.PerspectiveCamera(65, 1, 0.1, 2500);
  private readonly world: World;
  private readonly enemies: Enemies;
  private readonly hud = new Hud();
  private progress: Progress;
  private vitals: Vitals;
  private readonly pieces: BuiltPiece[] = [];
  private time: number;
  private queenDefeated: boolean;

  private readonly pos = new THREE.Vector3();
  private velY = 0;
  private grounded = true;
  private facing = 0;
  /** Camera starts behind the player, looking away from the pod. */
  private camYaw = Math.PI;
  private camPitch = 0.35;
  private readonly model: THREE.Group;
  private readonly toolHolder: THREE.Group;
  private attackCd = 0;
  private swing = 0;
  private walkCycle = 0;

  private readonly keys = new Set<string>();
  private mouseDown = false;
  private buildMode = false;
  private buildPiece: PieceKind = 'floor';
  private buildRot = 0;
  private ghost: THREE.Group | null = null;
  private ghostTarget: PlacedPiece | null = null;
  private readonly ghostOk = new THREE.MeshBasicMaterial({ color: 0x52f2c6, transparent: true, opacity: 0.45, depthWrite: false });
  private readonly ghostBad = new THREE.MeshBasicMaterial({ color: 0xe5484d, transparent: true, opacity: 0.45, depthWrite: false });

  private deadFor: number | null = null;
  private lastHitBy = 'suffocation';
  private saveTimer = AUTOSAVE_SECONDS;
  private exhaustedMsgAt = 0;
  paused = false;
  /** Set when we release pointer lock ourselves (crafting), so the async unlock event doesn't pause. */
  intentionalUnlock = false;

  constructor(private readonly canvas: HTMLCanvasElement, save: SaveData) {
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
    this.renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;

    this.world = new World(save.seed);
    this.enemies = new Enemies(this.world);
    this.progress = save.progress;
    this.time = save.time;
    this.queenDefeated = save.queenDefeated;
    this.vitals = newVitals(this.maxOxygen());

    const astro = makeAstronaut();
    this.model = astro.root;
    this.toolHolder = astro.tool;
    this.world.scene.add(this.model);
    this.equip(this.progress.equipped, false);

    this.world.scene.add(this.makeBubble(POD_O2_RADIUS));
    for (const p of save.pieces) this.addPiece(p);
    this.pos.set(save.player.x, 0, save.player.z);
    this.pos.y = this.groundHeight(this.pos.x, this.pos.z, Infinity);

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

  // ---------- frame update ----------

  private update(dt: number): void {
    this.time += dt;
    if (this.deadFor !== null) {
      this.deadFor -= dt;
      if (this.deadFor <= 0) this.respawn();
    } else {
      this.updatePlayer(dt);
    }

    const breathable = this.isBreathable(this.pos.x, this.pos.z);
    const sprinting = this.isSprinting();
    if (this.deadFor === null) {
      this.vitals = stepVitals(this.vitals, { dt, breathable, sprinting });
      if (this.vitals.oxygen <= 0) this.lastHitBy = 'suffocation';
      if (this.vitals.health <= 0) this.die();
    }

    this.enemies.update({
      dt,
      time: this.time,
      player: this.pos,
      playerAlive: this.deadFor === null,
      queenDefeated: this.queenDefeated,
      isBreathable: (x, z) => this.isBreathable(x, z),
      resolveCollision: (x, z, r) => this.resolveCollision(x, z, r),
      hitPlayer: (dmg, by) => this.hitPlayer(dmg, by),
    });
    this.world.update(this.time, this.pos);
    this.updateGhost();
    this.updateCamera();
    this.updateHud(breathable);

    this.saveTimer -= dt;
    if (this.saveTimer <= 0) {
      this.saveTimer = AUTOSAVE_SECONDS;
      this.save();
    }
  }

  private isSprinting(): boolean {
    const moving = ['KeyW', 'KeyA', 'KeyS', 'KeyD'].some((k) => this.keys.has(k));
    return this.deadFor === null && !this.hud.craftOpen && moving && this.keys.has('ShiftLeft') && this.vitals.stamina > 1;
  }

  private updatePlayer(dt: number): void {
    const fwd = new THREE.Vector3(-Math.sin(this.camYaw), 0, -Math.cos(this.camYaw));
    const right = new THREE.Vector3(Math.cos(this.camYaw), 0, -Math.sin(this.camYaw));
    const move = new THREE.Vector3();
    if (!this.hud.craftOpen) {
      if (this.keys.has('KeyW')) move.add(fwd);
      if (this.keys.has('KeyS')) move.sub(fwd);
      if (this.keys.has('KeyD')) move.add(right);
      if (this.keys.has('KeyA')) move.sub(right);
    }
    const moving = move.lengthSq() > 0;
    if (moving) {
      move.normalize();
      const speed = this.isSprinting() ? SPRINT_SPEED : WALK_SPEED;
      const lim = WORLD_HALF - 2;
      const next = this.resolveCollision(this.pos.x + move.x * speed * dt, this.pos.z + move.z * speed * dt, PLAYER_RADIUS);
      this.pos.x = THREE.MathUtils.clamp(next.x, -lim, lim);
      this.pos.z = THREE.MathUtils.clamp(next.z, -lim, lim);
      const target = Math.atan2(move.x, move.z);
      this.facing += Math.atan2(Math.sin(target - this.facing), Math.cos(target - this.facing)) * Math.min(1, dt * 12);
      this.walkCycle += dt * speed * 1.6;
    }

    this.velY -= GRAVITY * dt;
    this.pos.y += this.velY * dt;
    const ground = this.groundHeight(this.pos.x, this.pos.z, this.pos.y);
    this.grounded = this.pos.y <= ground;
    if (this.grounded) {
      this.pos.y = ground;
      this.velY = 0;
    }

    this.attackCd -= dt;
    this.swing = Math.max(0, this.swing - dt);
    if (this.mouseDown && !this.buildMode && !this.hud.craftOpen && this.attackCd <= 0) this.attack();

    this.model.position.set(this.pos.x, this.pos.y + (moving && this.grounded ? Math.abs(Math.sin(this.walkCycle)) * 0.06 : 0), this.pos.z);
    this.model.rotation.y = this.facing;
    this.toolHolder.rotation.x = -Math.sin((this.swing / 0.3) * Math.PI) * 1.8;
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

  private updateHud(breathable: boolean): void {
    this.hud.vitals(this.vitals, breathable);
    this.hud.setInventory(this.progress.inventory);
    this.hud.setHotbar(this.progress);
    this.hud.setBuildBar(this.buildMode, this.buildPiece, this.progress.inventory);
    const queen = this.enemies.queen;
    this.hud.setBoss(queen ? queen.hp : null, CREATURE_DEFS.queen.hp);

    const phase = (this.time % DAY_LENGTH) / DAY_LENGTH;
    const hours = Math.floor(phase * 24);
    const mins = Math.floor((phase * 24 * 60) % 60);
    const day = Math.floor(this.time / DAY_LENGTH) + 1;
    const zone = zoneAt(this.pos.x, this.pos.z) === 'plains' ? 'Drift Plains' : 'Shard Wastes';
    const night = this.world.isNight(this.time) ? ' · NIGHT — they hunt' : '';
    const clock = `${String(hours).padStart(2, '0')}:${String(mins).padStart(2, '0')}`;
    this.hud.setStatus(`${zone} · Day ${day} · ${clock}${night}`, this.objective());
  }

  private objective(): string {
    const tools = this.progress.tools;
    if (!tools.includes('ferrite_drill')) return 'Harvest fungal stalks (biomass) and boulders (regolith). Craft a Ferrite Drill at the pod [E].';
    if (!tools.includes('plasma_cutter')) return 'Mine orange ferrite veins and hunt skitters for chitin. Craft a Plasma Cutter.';
    if (!tools.includes('crystal_lance')) return 'Cross into the red Shard Wastes. Cut void crystals and forge the Crystal Lance.';
    if (!this.queenDefeated) return 'Follow the violet beacon. Kill the Hive Queen.';
    return 'The hive is silent. The planet is yours — build your outpost.';
  }

  // ---------- world queries ----------

  private generators(): BuiltPiece[] {
    return this.pieces.filter((p) => p.data.kind === 'generator');
  }

  private isBreathable(x: number, z: number): boolean {
    if (Math.hypot(x, z) < POD_O2_RADIUS) return true;
    return this.generators().some((g) => Math.hypot(x - g.data.x, z - g.data.z) < GENERATOR_RADIUS);
  }

  private nearFabricator(): boolean {
    const podFab = POD_COLLIDERS[1];
    if (Math.hypot(this.pos.x - podFab.x, this.pos.z - podFab.z) < CRAFT_RADIUS) return true;
    return this.pieces.some((p) => p.data.kind === 'fabricator' && Math.hypot(this.pos.x - p.data.x, this.pos.z - p.data.z) < CRAFT_RADIUS);
  }

  private floorTopAt(x: number, z: number, feetY: number): number {
    let top = -Infinity;
    for (const p of this.pieces) {
      if (p.data.kind !== 'floor') continue;
      if (Math.abs(x - p.data.x) > GRID / 2 || Math.abs(z - p.data.z) > GRID / 2) continue;
      const t = p.obj.position.y + 0.2;
      // Only step up onto a floor from slightly below; otherwise you are under it.
      if (feetY >= t - 0.7) top = Math.max(top, t);
    }
    return top;
  }

  private groundHeight(x: number, z: number, feetY: number): number {
    return Math.max(this.world.height(x, z), this.floorTopAt(x, z, feetY));
  }

  /** Height a new piece should sit at: on a floor if one is there, else on the lowest terrain under it. */
  private supportHeight(p: PlacedPiece): number {
    const floor = this.floorTopAt(p.x, p.z, Infinity);
    const h = (dx: number, dz: number) => this.world.height(p.x + dx, p.z + dz);
    const half = GRID / 2;
    if (p.kind === 'floor') return Math.max(h(-half, -half), h(half, -half), h(-half, half), h(half, half), h(0, 0)) - 0.05;
    if (p.kind === 'wall') {
      const ends = p.rot % 2 === 0 ? [h(-half, 0), h(half, 0)] : [h(0, -half), h(0, half)];
      return Math.max(floor, Math.min(...ends));
    }
    return Math.max(floor, h(0, 0));
  }

  private resolveCollision(x: number, z: number, radius: number): { x: number; z: number } {
    let px = x;
    let pz = z;
    for (const c of POD_COLLIDERS) {
      const dx = px - c.x;
      const dz = pz - c.z;
      const d = Math.hypot(dx, dz);
      const min = c.r + radius;
      if (d < min && d > 1e-6) {
        px = c.x + (dx / d) * min;
        pz = c.z + (dz / d) * min;
      }
    }
    for (const p of this.pieces) {
      const ext = pieceHalfExtents(p.data);
      if (!ext) continue;
      const cx = THREE.MathUtils.clamp(px, p.data.x - ext.hx, p.data.x + ext.hx);
      const cz = THREE.MathUtils.clamp(pz, p.data.z - ext.hz, p.data.z + ext.hz);
      const dx = px - cx;
      const dz = pz - cz;
      const d = Math.hypot(dx, dz);
      if (d >= radius) continue;
      if (d > 1e-6) {
        px = cx + (dx / d) * radius;
        pz = cz + (dz / d) * radius;
      } else {
        // Centre is inside the box: push out along the shallowest axis.
        const ox = ext.hx - Math.abs(px - p.data.x) + radius;
        const oz = ext.hz - Math.abs(pz - p.data.z) + radius;
        if (ox < oz) px += Math.sign(px - p.data.x || 1) * ox;
        else pz += Math.sign(pz - p.data.z || 1) * oz;
      }
    }
    return { x: px, z: pz };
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
      const { e } = bestEnemy;
      const drops = this.enemies.damage(e, tool.damage, this.pos);
      if (!drops) return;
      for (const [item, qty] of drops) this.gain(item, qty);
      this.hud.message(`${CREATURE_DEFS[e.kind].name} slain.`);
      if (e.kind === 'queen') this.winQueen();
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
      return;
    }
    const drop = this.world.damageNode(bestNode.n, tool.damage, this.time);
    if (drop) this.gain(drop.item, drop.qty);
  }

  private gain(item: keyof typeof ITEMS, qty: number): void {
    this.progress = { ...this.progress, inventory: add(this.progress.inventory, item, qty) };
    this.hud.message(`+${qty} ${ITEMS[item]}`);
  }

  private winQueen(): void {
    this.queenDefeated = true;
    this.hud.message('THE HIVE QUEEN IS DEAD.');
    this.hud.message('The skitters scatter. Voidheim is yours.');
    this.save();
  }

  private hitPlayer(damage: number, by: string): void {
    if (this.deadFor !== null) return;
    this.vitals = { ...this.vitals, health: Math.max(0, this.vitals.health - damage) };
    this.lastHitBy = by;
    this.hud.hurtFlash();
  }

  private die(): void {
    this.deadFor = RESPAWN_SECONDS;
    this.model.visible = false;
    this.mouseDown = false;
    const reason = document.getElementById('dead-reason');
    if (reason) reason.textContent = this.lastHitBy === 'suffocation' ? 'You ran out of oxygen.' : `Killed by a ${this.lastHitBy}.`;
    document.getElementById('dead')?.removeAttribute('hidden');
  }

  private respawn(): void {
    this.deadFor = null;
    this.enemies.clear();
    let spawn = { x: 0, z: 5 };
    let best = Math.hypot(this.pos.x, this.pos.z);
    for (const g of this.generators()) {
      const d = Math.hypot(this.pos.x - g.data.x, this.pos.z - g.data.z);
      if (d < best) {
        best = d;
        spawn = { x: g.data.x + 2, z: g.data.z + 2 };
      }
    }
    const safe = this.resolveCollision(spawn.x, spawn.z, PLAYER_RADIUS);
    this.pos.set(safe.x, 0, safe.z);
    this.pos.y = this.groundHeight(safe.x, safe.z, Infinity);
    this.velY = 0;
    this.vitals = newVitals(this.maxOxygen());
    this.model.visible = true;
    document.getElementById('dead')?.setAttribute('hidden', '');
    this.hud.message('Body re-printed. Inventory intact.');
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

  private useMedkit(): void {
    if (count(this.progress.inventory, 'medkit') === 0) return this.hud.message('No medkits. Craft one at a fabricator.');
    if (this.vitals.health >= this.vitals.maxHealth) return this.hud.message('Already at full health.');
    this.progress = { ...this.progress, inventory: pay(this.progress.inventory, { medkit: 1 }) };
    this.vitals = { ...this.vitals, health: Math.min(this.vitals.maxHealth, this.vitals.health + MEDKIT_HEAL) };
    this.hud.message(`Medkit used. +${MEDKIT_HEAL} health.`);
  }

  private toggleCraft(): void {
    if (this.hud.craftOpen) {
      this.hud.closeCraft();
      this.lockPointer();
      return;
    }
    if (!this.nearFabricator()) {
      this.hud.message('No fabricator in range. Return to the pod or build one [B].');
      return;
    }
    this.mouseDown = false;
    this.hud.openCraft(this.progress, (id) => this.doCraft(id));
    if (document.pointerLockElement === this.canvas) {
      this.intentionalUnlock = true;
      document.exitPointerLock();
    }
  }

  private doCraft(recipeId: string): void {
    const result = craft(this.progress, recipeId);
    if (!result.ok) return this.hud.message(result.reason);
    const before = this.progress;
    this.progress = result.progress;
    if (result.progress.equipped !== before.equipped) this.equip(result.progress.equipped, false);
    if (result.progress.o2Tanks !== before.o2Tanks) this.vitals = { ...this.vitals, maxOxygen: this.maxOxygen() };
    this.hud.message(`Fabricated: ${recipeId.replace('_', ' ')}.`);
    this.hud.renderRecipes(this.progress, (id) => this.doCraft(id));
    this.save();
  }

  // ---------- building ----------

  private makeBubble(radius: number): THREE.Mesh {
    const m = new THREE.Mesh(
      new THREE.SphereGeometry(radius, 24, 12, 0, Math.PI * 2, 0, Math.PI / 2),
      new THREE.MeshBasicMaterial({ color: 0x40d8ff, transparent: true, opacity: 0.07, side: THREE.DoubleSide, depthWrite: false }),
    );
    return m;
  }

  private addPiece(data: PlacedPiece): void {
    const obj = makePiece(data.kind);
    obj.position.set(data.x, this.supportHeight(data), data.z);
    obj.rotation.y = (data.rot * Math.PI) / 2;
    if (data.kind === 'generator') obj.add(this.makeBubble(GENERATOR_RADIUS));
    this.world.scene.add(obj);
    this.pieces.push({ data, obj });
  }

  private setBuildMode(on: boolean): void {
    this.buildMode = on;
    if (!on && this.ghost) {
      this.world.scene.remove(this.ghost);
      this.ghost = null;
    }
    if (on) this.makeGhost();
  }

  private makeGhost(): void {
    if (this.ghost) this.world.scene.remove(this.ghost);
    this.ghost = makePiece(this.buildPiece);
    this.ghost.traverse((o) => {
      if (o instanceof THREE.Mesh) {
        o.material = this.ghostOk;
        o.castShadow = false;
      }
    });
    this.world.scene.add(this.ghost);
  }

  private placementProblem(p: PlacedPiece): string | null {
    const cost = PIECES[p.kind].cost;
    if (!canAfford(this.progress.inventory, cost)) return `Need ${formatCost(cost)}.`;
    if (Math.hypot(p.x, p.z) < 4.5) return 'Too close to the pod.';
    if (Math.abs(p.x) > WORLD_HALF - 3 || Math.abs(p.z) > WORLD_HALF - 3) return 'Edge of the survey zone.';
    if (this.pieces.some((b) => samePlacement(b.data, p))) return 'Something is already built there.';
    const solid = p.kind === 'generator' || p.kind === 'fabricator';
    if (solid && this.pieces.some((b) => (b.data.kind === 'generator' || b.data.kind === 'fabricator') && b.data.x === p.x && b.data.z === p.z)) {
      return 'Something is already built there.';
    }
    return null;
  }

  private updateGhost(): void {
    if (!this.buildMode || !this.ghost) return;
    const tx = this.pos.x - Math.sin(this.camYaw) * BUILD_REACH;
    const tz = this.pos.z - Math.cos(this.camYaw) * BUILD_REACH;
    const target = snapPiece(this.buildPiece, tx, tz, this.buildRot);
    this.ghostTarget = target;
    this.ghost.position.set(target.x, this.supportHeight(target) + 0.02, target.z);
    this.ghost.rotation.y = (target.rot * Math.PI) / 2;
    const mat = this.placementProblem(target) ? this.ghostBad : this.ghostOk;
    this.ghost.traverse((o) => {
      if (o instanceof THREE.Mesh) o.material = mat;
    });
  }

  private place(): void {
    const target = this.ghostTarget;
    if (!target) return;
    const problem = this.placementProblem(target);
    if (problem) return this.hud.message(problem);
    this.progress = { ...this.progress, inventory: pay(this.progress.inventory, PIECES[target.kind].cost) };
    this.addPiece(target);
    this.save();
  }

  private dismantle(): void {
    if (!this.ghost) return;
    const gx = this.ghost.position.x;
    const gz = this.ghost.position.z;
    let best: BuiltPiece | null = null;
    let bestD = 1.6;
    for (const p of this.pieces) {
      const d = Math.hypot(p.data.x - gx, p.data.z - gz);
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    }
    if (!best) return this.hud.message('Nothing to dismantle there.');
    this.world.scene.remove(best.obj);
    this.pieces.splice(this.pieces.indexOf(best), 1);
    this.progress = { ...this.progress, inventory: refund(this.progress.inventory, PIECES[best.data.kind].cost) };
    this.hud.message(`${PIECES[best.data.kind].name} dismantled. Materials refunded.`);
    this.save();
  }

  // ---------- input ----------

  private bindInput(): void {
    addEventListener('keydown', (e) => {
      if (e.code === 'Tab') e.preventDefault();
      if (e.repeat) return;
      this.keys.add(e.code);
      if (this.paused || this.deadFor !== null) return;
      this.onKey(e.code);
    });
    addEventListener('keyup', (e) => this.keys.delete(e.code));
    addEventListener('blur', () => {
      this.keys.clear();
      this.mouseDown = false;
    });
    this.canvas.addEventListener('mousedown', (e) => {
      if (this.paused) return;
      if (document.pointerLockElement !== this.canvas && !this.hud.craftOpen) this.lockPointer();
      if (e.button !== 0 || this.deadFor !== null) return;
      if (this.buildMode) this.place();
      else this.mouseDown = true;
    });
    addEventListener('mouseup', (e) => {
      if (e.button === 0) this.mouseDown = false;
    });
    addEventListener('mousemove', (e) => {
      if (document.pointerLockElement !== this.canvas) return;
      this.camYaw -= e.movementX * 0.0025;
      this.camPitch = THREE.MathUtils.clamp(this.camPitch + e.movementY * 0.0025, -0.35, 1.15);
    });
  }

  private onKey(code: string): void {
    if (code === 'Space' && this.grounded && !this.hud.craftOpen) {
      const spent = spendStamina(this.vitals, JUMP_STAMINA);
      if (spent) {
        this.vitals = spent;
        this.velY = JUMP_VELOCITY;
      }
    }
    if (code === 'KeyE') this.toggleCraft();
    if (code === 'Escape' && this.hud.craftOpen) this.toggleCraft();
    if (code === 'KeyQ') this.useMedkit();
    if (code === 'KeyB') this.setBuildMode(!this.buildMode);
    if (this.buildMode && code === 'KeyR') this.buildRot = (this.buildRot + 1) % 4;
    if (this.buildMode && code === 'KeyX') this.dismantle();
    const digit = code.startsWith('Digit') ? Number(code.slice(5)) - 1 : -1;
    if (digit < 0 || digit > 3) return;
    if (this.buildMode) {
      this.buildPiece = PIECE_ORDER[digit];
      this.makeGhost();
      return;
    }
    const tool = TOOL_ORDER[digit];
    if (this.progress.tools.includes(tool)) this.equip(tool);
    else this.hud.message(`${TOOLS[tool].name} not fabricated yet.`);
  }

  // ---------- persistence ----------

  save(): void {
    const data: SaveData = {
      version: SAVE_VERSION,
      seed: this.world.seed,
      player: { x: this.pos.x, z: this.pos.z },
      progress: this.progress,
      pieces: this.pieces.map((p) => p.data),
      time: this.time,
      queenDefeated: this.queenDefeated,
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

// ---------- boot / menu ----------

const canvas = document.getElementById('view') as HTMLCanvasElement;
const menu = document.getElementById('menu') as HTMLElement;
const buttons = document.getElementById('menu-buttons') as HTMLElement;
const menuError = document.getElementById('menu-error') as HTMLElement;
let game: Game | null = null;

function loadSave(): SaveData | null {
  const raw = localStorage.getItem(SAVE_KEY);
  if (raw === null) return null;
  try {
    return parseSave(raw);
  } catch (err) {
    localStorage.setItem(`${SAVE_KEY}.corrupt`, raw);
    menuError.textContent = `Could not load your save (${(err as Error).message}). A copy was kept under "${SAVE_KEY}.corrupt"; starting fresh.`;
    menuError.hidden = false;
    return null;
  }
}

function button(label: string, onClick: () => void): HTMLButtonElement {
  const b = document.createElement('button');
  b.textContent = label;
  b.addEventListener('click', onClick);
  return b;
}

function begin(save: SaveData): void {
  menu.hidden = true;
  game = new Game(canvas, save);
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
  );
  buttons.replaceChildren(...list);
}

document.addEventListener('pointerlockchange', () => {
  if (!game) return;
  const locked = document.pointerLockElement === canvas;
  if (!locked && game.intentionalUnlock) {
    game.intentionalUnlock = false;
    return;
  }
  if (!locked) {
    game.paused = true;
    game.save();
    menu.hidden = false;
    buttons.replaceChildren(
      button('RESUME', () => {
        if (!game) return;
        game.paused = false;
        menu.hidden = true;
        game.lockPointer();
      }),
    );
  }
});

showMainMenu();
