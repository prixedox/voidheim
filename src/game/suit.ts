// The pilot's suit: an energy cell feeding the jetpack and grapple, and the scanner visor that tags what
// it sees and turns first sightings into survey data.
import * as THREE from 'three';
import { hasModule } from '../sim/progress';
import { scan, scanKey, type ScanTarget } from '../sim/research';
import { NODE_DEFS } from '../sim/nodes';
import { POI_NAMES } from '../sim/poi';
import { inPocket } from '../sim/dungeon';
import type { Game } from './game';
import type { Enemy } from './enemies';

export const SUIT_ENERGY = 100;
const REGEN = 12;
const REGEN_DELAY = 1;
/** Upward acceleration while thrusting, against gravity's 18. */
const JET_THRUST = 28;
const JET_DRAIN = 26;
const JET_MAX_RISE = 7;
const DASH_COST = 20;
const GRAPPLE_RANGE = 20;
const GRAPPLE_SPEED = 16;
const GRAPPLE_COST = 22;
const SCAN_COST = 8;
const SCAN_COOLDOWN = 1.2;
const PING_SECONDS = 30;

interface Ping {
  sprite: THREE.Sprite;
  /** Where the tagged thing is now, or null once it's gone. */
  at: () => THREE.Vector3 | null;
  until: number;
}

const labelCache = new Map<string, THREE.Texture>();

/** A visor tag: the thing's name on a dark chip, in its category's colour. */
function label(text: string, color: string): THREE.Texture {
  const key = `${text}|${color}`;
  const hit = labelCache.get(key);
  if (hit) return hit;
  const c = document.createElement('canvas');
  c.width = 256;
  c.height = 48;
  const ctx = c.getContext('2d') as CanvasRenderingContext2D;
  ctx.fillStyle = 'rgba(4, 14, 18, 0.7)';
  ctx.fillRect(0, 8, 256, 32);
  ctx.fillStyle = color;
  ctx.fillRect(0, 8, 4, 32);
  ctx.font = '20px ui-monospace, Menlo, Consolas, monospace';
  ctx.fillText(text, 12, 31);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  labelCache.set(key, t);
  return t;
}

export class Suit {
  energy = SUIT_ENERGY;
  private pause = 0;
  private scanCd = 0;
  /** The hook's anchor, and the creature it's sunk into for a grapple strike. */
  private grapple: { target: THREE.Vector3; t: number; strike: Enemy | null } | null = null;
  private readonly rope: THREE.Line;
  private readonly pings: Ping[] = [];

  constructor(private readonly g: Game) {
    this.rope = new THREE.Line(new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(), new THREE.Vector3()]), new THREE.LineBasicMaterial({ color: 0x9ff8e0 }));
    this.rope.visible = false;
    this.rope.frustumCulled = false;
    g.world.scene.add(this.rope);
  }

  /** Has the suit anything that draws on its energy cell (and so a bar on the HUD)? */
  hasEnergyUse(): boolean {
    return hasModule(this.g.progress, 'jetpack') || hasModule(this.g.progress, 'grapple');
  }

  private spend(amount: number): boolean {
    if (this.energy < amount) return false;
    this.energy -= amount;
    this.pause = REGEN_DELAY;
    return true;
  }

  /** Thrust while Space is held in the air. Call before gravity is applied. */
  thrust(dt: number): void {
    const g = this.g;
    if (!hasModule(g.progress, 'jetpack') || g.grounded || !g.held('jump') || g.velY > JET_MAX_RISE || g.director.ion) return;
    if (!this.spend(JET_DRAIN * dt)) return;
    g.velY += JET_THRUST * dt;
    // Fire from under the pack's two tanks (on the Torso joint), down and a little back.
    const torso = g.avatar.root.getObjectByName('Torso');
    if (!torso) throw new Error('The pilot model has no Torso joint for the jetpack');
    const tail = torso.localToWorld(new THREE.Vector3(0, -0.02, -0.3));
    const back = tail.clone().sub(torso.localToWorld(new THREE.Vector3(0, -0.02, 0))).setY(0).normalize();
    const down = new THREE.Vector3(0, -1, 0).addScaledVector(back, 0.25).normalize();
    for (const x of [-0.09, 0.09]) g.fx.flame(torso.localToWorld(new THREE.Vector3(x, -0.02, -0.3)), down);
    if (Math.random() < dt * 30) g.fx.puff(g.pos.clone().add(new THREE.Vector3(0, 0.6, 0)), new THREE.Color(0.9, 0.7, 0.5), 1, 0.5);
    g.hint('jetpack', 'Jetpack: hold Space in the air; F in the air dashes. Both drain the suit cell (cyan bar), which refills when you stop.');
  }

  /** A jetpack dash in the air (the dodge key). False if there's no jetpack or not enough cell. */
  dash(): boolean {
    const g = this.g;
    if (!hasModule(g.progress, 'jetpack') || g.director.ion) return false;
    if (!this.spend(DASH_COST)) {
      g.hud.message('Suit cell too low to dash.');
      return false;
    }
    g.velY = Math.max(g.velY, 1.5);
    g.fx.puff(g.pos.clone().add(new THREE.Vector3(0, 0.8, 0)), new THREE.Color(0.9, 0.7, 0.5), 3, 0.8);
    return true;
  }

  /** Fire the grapple at what the camera aims at. */
  fireGrapple(): void {
    const g = this.g;
    if (!hasModule(g.progress, 'grapple') || this.grapple) return;
    if (g.director.ion) return g.hud.message('Ion storm: the grapple is offline.');
    const dir = new THREE.Vector3();
    g.camera.getWorldDirection(dir);
    const from = g.pos.clone().add(new THREE.Vector3(0, 1.6, 0));
    // A creature on the line: the hook bites and the pull ends in a strike.
    let prey: Enemy | null = null;
    let preyT = GRAPPLE_RANGE;
    for (const e of g.enemies.list) {
      if (e.tamed) continue;
      const c = new THREE.Vector3(e.x, e.obj.position.y + e.def.height * 0.5, e.z);
      const t = c.clone().sub(from).dot(dir);
      if (t < 1 || t > preyT) continue;
      if (from.clone().addScaledVector(dir, t).distanceTo(c) < e.def.radius + 0.6) {
        prey = e;
        preyT = t;
      }
    }
    if (prey) {
      if (!this.spend(GRAPPLE_COST)) return g.hud.message('Suit cell too low to fire the grapple.');
      this.grapple = { target: new THREE.Vector3(prey.x, prey.obj.position.y, prey.z), t: 0, strike: prey };
      g.play('shoot');
      return;
    }
    const p = new THREE.Vector3();
    for (let d = 1; d <= GRAPPLE_RANGE; d += 0.4) {
      p.copy(from).addScaledVector(dir, d);
      const ground = g.base.groundHeight(p.x, p.z, p.y);
      if (p.y > ground) continue;
      if (!this.spend(GRAPPLE_COST)) return g.hud.message('Suit cell too low to fire the grapple.');
      p.y = ground;
      this.grapple = { target: p.clone(), t: 0, strike: null };
      g.play('shoot');
      return;
    }
    g.hud.message(`Nothing to hook within ${GRAPPLE_RANGE} m.`);
  }

  /** Reel in. Returns true while the grapple is moving the pilot (the normal walk and gravity are off). */
  reel(dt: number): boolean {
    const g = this.g;
    const gr = this.grapple;
    if (!gr) return false;
    gr.t += dt;
    // A hooked creature drags the anchor with it.
    if (gr.strike && g.enemies.list.includes(gr.strike)) gr.target.set(gr.strike.x, gr.strike.obj.position.y, gr.strike.z);
    const to = gr.target.clone().sub(g.pos).add(new THREE.Vector3(0, 0.2, 0));
    const d = to.length();
    const arrive = gr.strike ? gr.strike.def.radius + 1.3 : 1.2;
    if (d < arrive || gr.t > 2) {
      this.grapple = null;
      this.rope.visible = false;
      if (gr.strike && d < arrive && g.enemies.list.includes(gr.strike)) g.grappleStrike(gr.strike);
      // A small hop so you land on the ledge rather than slide off it.
      g.velY = 3;
      return false;
    }
    const step = Math.min(d, GRAPPLE_SPEED * dt);
    const next = g.collide(g.pos.x + (to.x / d) * step, g.pos.z + (to.z / d) * step, 0.4, g.pos.y);
    g.pos.set(next.x, g.pos.y + (to.y / d) * step, next.z);
    g.pos.y = Math.max(g.pos.y, g.base.groundHeight(g.pos.x, g.pos.z, g.pos.y));
    g.velY = 0;
    g.facing = Math.atan2(to.x, to.z);
    const pos = this.rope.geometry.attributes.position as THREE.BufferAttribute;
    const hand = g.handPosition();
    pos.setXYZ(0, hand.x, hand.y, hand.z);
    pos.setXYZ(1, gr.target.x, gr.target.y, gr.target.z);
    pos.needsUpdate = true;
    this.rope.visible = true;
    return true;
  }

  /** Sweep the visor across what you face: tag everything in the cone, and log first sightings as data. */
  scan(): void {
    const g = this.g;
    if (this.scanCd > 0) return;
    if (g.director.ion) return g.hud.message('Ion storm: the visor is offline.');
    if (!this.spend(SCAN_COST)) return g.hud.message('Suit cell too low to scan.');
    this.scanCd = SCAN_COOLDOWN;
    const deep = hasModule(g.progress, 'deep_scanner');
    const range = deep ? 60 : 30;
    const cone = deep ? 0.8 : 0.6;
    const yaw = g.camYaw + Math.PI;
    const inCone = (x: number, z: number, r: number) => {
      const dx = x - g.pos.x;
      const dz = z - g.pos.z;
      const d = Math.hypot(dx, dz);
      return d <= r && (d < 3 || Math.abs(Math.atan2(Math.sin(Math.atan2(dx, dz) - yaw), Math.cos(Math.atan2(dx, dz) - yaw))) < cone);
    };
    const found: { target: ScanTarget; name: string; color: string; at: () => THREE.Vector3 | null; lift: number }[] = [];
    for (const e of g.enemies.list) {
      // The deep scanner finds an Apex anywhere ahead, through hills.
      const r = e.boss && deep ? 200 : range;
      if (!inCone(e.x, e.z, r)) continue;
      found.push({
        target: { kind: 'creature', creature: e.kind }, name: e.def.name, color: e.boss ? '#ff4f9a' : '#ff8a5c', lift: e.def.height + 0.6,
        at: () => (g.enemies.list.includes(e) ? new THREE.Vector3(e.x, e.obj.position.y, e.z) : null),
      });
    }
    if (!inPocket(g.pos.x)) {
      for (const n of g.world.nodesNear(g.pos.x, g.pos.z, range)) {
        if (n.def.hidden && !g.world.hiddenVisible() || !inCone(n.x, n.z, range)) continue;
        found.push({ target: { kind: 'node', node: n.kind }, name: NODE_DEFS[n.kind].label, color: '#ffd23f', lift: 1.6, at: () => (n.respawnAt === null ? new THREE.Vector3(n.x, n.y, n.z) : null) });
      }
      for (const rt of g.world.pois) {
        if (!inCone(rt.poi.x, rt.poi.z, range * 2)) continue;
        const y = g.world.height(rt.poi.x, rt.poi.z);
        found.push({ target: { kind: 'poi', poi: rt.poi.kind }, name: POI_NAMES[rt.poi.kind], color: '#3ff5c0', lift: 4, at: () => new THREE.Vector3(rt.poi.x, y, rt.poi.z) });
      }
    }
    g.hud.scanSweep();
    g.play('portal');
    let gained = 0;
    const fresh: string[] = [];
    let research = g.progress.research;
    // A sweep counts each kind once, however many of it are in view.
    const counted = new Set<string>();
    for (const f of found) {
      const key = scanKey(f.target);
      if (!counted.has(key)) {
        counted.add(key);
        const r = scan(research, f.target);
        research = r.research;
        if (r.gained > 0) {
          gained += r.gained;
          fresh.push(f.name);
        }
      }
      this.ping(f.name, f.color, f.at, f.lift);
    }
    g.learn(research);
    if (gained > 0) g.hud.message(`New: ${fresh.join(', ')}. +${gained} survey data (${g.progress.research.data}).`);
    else if (found.length === 0) g.hud.message('Visor: nothing new in view.');
    g.hint('scan', 'The visor tags what you scan for 30 s. Every new kind of creature, resource or site logs survey data: spend it on research at a Survey Lab.');
  }

  private ping(name: string, color: string, at: () => THREE.Vector3 | null, lift: number): void {
    const where = at();
    if (!where) return;
    const old = this.pings.find((p) => p.at === at);
    if (old) {
      old.until = this.g.time + PING_SECONDS;
      return;
    }
    const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: label(name, color), depthTest: false, transparent: true, sizeAttenuation: false }));
    sprite.scale.set(0.16, 0.03, 1);
    sprite.center.set(0, 0);
    sprite.renderOrder = 10;
    sprite.userData.lift = lift;
    this.g.world.scene.add(sprite);
    this.pings.push({ sprite, at, until: this.g.time + PING_SECONDS });
  }

  update(dt: number, pressurised: boolean): void {
    this.scanCd = Math.max(0, this.scanCd - dt);
    this.pause = Math.max(0, this.pause - dt);
    // Habitat sockets charge the cell twice as fast.
    if (this.pause === 0) this.energy = Math.min(SUIT_ENERGY, this.energy + REGEN * (pressurised ? 2 : 1) * dt);
    for (const p of [...this.pings]) {
      const where = p.at();
      if (!where || this.g.time > p.until) {
        this.g.world.scene.remove(p.sprite);
        p.sprite.material.dispose();
        this.pings.splice(this.pings.indexOf(p), 1);
        continue;
      }
      p.sprite.position.copy(where).add(new THREE.Vector3(0, p.sprite.userData.lift as number, 0));
    }
  }
}
