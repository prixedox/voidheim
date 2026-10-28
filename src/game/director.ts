// Runs the day's space event: ORRA's forecast the day before, the onset, and what each event does while it
// lasts (meteors fall and leave ore, flares irradiate, ion storms black out electronics, hunters and swarms
// come for you). Which day has which event comes from the seed (sim/events.ts).
import * as THREE from 'three';
import { eventFor, eventProgress, EVENTS, METEORITE_HP, METEORS_PER_SHOWER, noiseOf, SWARM_NOISE, SWARM_RANGE, type EventKind } from '../sim/events';
import { inPocket } from '../sim/dungeon';
import { pickRaid } from '../sim/raids';
import type { Meteorite } from '../sim/save';
import type { Item } from '../sim/items';
import { disposeGeometry, makeMeteor, makeMeteorite } from './models';
import { DAY_LENGTH } from './world';
import type { Game } from './game';
import { RAID_DISTANCE } from './enemies';

const FALL_SECONDS = 2.2;
const IMPACT_RADIUS = 4;
/** Hunters' night keeps this many lumen hunters near you. */
const HUNTERS = 5;

interface Falling {
  mesh: THREE.Mesh;
  from: THREE.Vector3;
  to: THREE.Vector3;
  t: number;
}

export class EventDirector {
  /** The event under way right now, if any. */
  active: EventKind | null = null;
  private readonly told = new Set<string>();
  private readonly falling: Falling[] = [];
  private readonly rocks = new Map<number, THREE.Group>();
  private meteorsLeft = 0;
  private hunterCd = 0;

  constructor(private readonly g: Game) {
    for (const m of g.worldState.meteorites) this.placeRock(m);
  }

  get ion(): boolean {
    return this.active === 'ion';
  }

  get flare(): boolean {
    return this.active === 'flare';
  }

  private day(): number {
    return Math.floor(this.g.time / DAY_LENGTH);
  }

  /** For the status line: today's event, when it comes or that it's on. */
  outlook(): string {
    const kind = eventFor(this.g.world.seed, this.day());
    if (!kind) return '';
    if (this.active) return ` · ⚠ ${EVENTS[kind].name.toUpperCase()}`;
    const phase = (this.g.time % DAY_LENGTH) / DAY_LENGTH;
    const [start] = EVENTS[kind].window;
    if (phase >= start) return '';
    const h = Math.floor(start * 24);
    const m = Math.floor((start * 24 * 60) % 60);
    return ` · ⚠ ${EVENTS[kind].name} at ${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}`;
  }

  update(dt: number): void {
    const g = this.g;
    const day = this.day();
    const phase = (g.time % DAY_LENGTH) / DAY_LENGTH;
    const today = eventFor(g.world.seed, day);
    // The forecast for tomorrow comes once the morning is under way.
    const tomorrow = eventFor(g.world.seed, day + 1);
    if (tomorrow && phase > 0.3 && this.once(`${day + 1}:forecast`)) {
      g.hud.showHint(`Forecast: ${EVENTS[tomorrow].forecast}`, `D${g.day()} ${g.clock()}`);
      g.hud.message(`ORRA forecast for tomorrow: ${EVENTS[tomorrow].name}.`);
    }
    const now = today && eventProgress(today, phase) !== null ? today : null;
    if (now && now !== this.active) this.begin(now, day);
    if (!now && this.active) g.hud.message(`${EVENTS[this.active].name} is over.`);
    this.active = now;
    if (this.active === 'meteors') this.stepMeteors(phase);
    if (this.active === 'hunters') this.stepHunters(dt);
    this.stepFalling(dt);
  }

  private once(key: string): boolean {
    if (this.told.has(key)) return false;
    this.told.add(key);
    return true;
  }

  private begin(kind: EventKind, day: number): void {
    const g = this.g;
    if (!this.once(`${day}:onset`)) return;
    g.hud.showBanner(EVENTS[kind].name.toUpperCase());
    g.hud.message(EVENTS[kind].onset);
    g.play('alarm');
    if (kind === 'meteors') this.meteorsLeft = METEORS_PER_SHOWER;
    if (kind === 'swarm') this.startSwarm();
  }

  // ---------- meteors ----------

  private stepMeteors(phase: number): void {
    const g = this.g;
    if (this.meteorsLeft <= 0 || inPocket(g.pos.x)) return;
    // Spread the drops over the window.
    const [a, b] = EVENTS.meteors.window;
    const due = Math.ceil(((phase - a) / (b - a)) * METEORS_PER_SHOWER);
    if (METEORS_PER_SHOWER - this.meteorsLeft >= due) return;
    this.meteorsLeft--;
    const ang = Math.random() * Math.PI * 2;
    const d = 25 + Math.random() * 60;
    const x = g.pos.x + Math.cos(ang) * d;
    const z = g.pos.z + Math.sin(ang) * d;
    const to = new THREE.Vector3(x, g.world.height(x, z), z);
    const from = to.clone().add(new THREE.Vector3(60, 140, -40));
    const mesh = makeMeteor();
    mesh.position.copy(from);
    g.world.scene.add(mesh);
    this.falling.push({ mesh, from, to, t: 0 });
  }

  private stepFalling(dt: number): void {
    const g = this.g;
    for (const f of [...this.falling]) {
      f.t += dt / FALL_SECONDS;
      f.mesh.position.lerpVectors(f.from, f.to, Math.min(1, f.t));
      if (Math.random() < 0.6) g.fx.puff(f.mesh.position.clone(), new THREE.Color(1, 0.6, 0.3), 1, 2);
      if (f.t < 1) continue;
      g.world.scene.remove(f.mesh);
      disposeGeometry(f.mesh);
      this.falling.splice(this.falling.indexOf(f), 1);
      this.impact(f.to);
    }
  }

  private impact(at: THREE.Vector3): void {
    const g = this.g;
    g.fx.chips(at.clone().add(new THREE.Vector3(0, 0.5, 0)), new THREE.Color(0.35, 0.25, 0.2), 40, { power: 9, size: 0.14, spread: 1.5 });
    g.fx.puff(at, new THREE.Color(0.5, 0.4, 0.35), 6, 4);
    g.play('burst');
    if (Math.hypot(g.pos.x - at.x, g.pos.z - at.z) < IMPACT_RADIUS + 1) g.hitPlayer({ blunt: 35, plasma: 20 }, 'a meteor', null);
    const hit = g.base.pieces.filter((p) => Math.hypot(p.data.x - at.x, p.data.z - at.z) < IMPACT_RADIUS);
    const destroyed = hit.filter((p) => g.base.damage(p, 200));
    if (hit.length) g.building.afterRemoval(destroyed);
    const id = Math.max(0, ...g.worldState.meteorites.map((m) => m.id)) + 1;
    const rock: Meteorite = { id, x: at.x, z: at.z, hp: METEORITE_HP };
    g.worldState = { ...g.worldState, meteorites: [...g.worldState.meteorites, rock] };
    this.placeRock(rock);
    g.hint('meteorite', 'A meteorite: mine it with any pick for ferrite and stannite — metal you could otherwise only dig in the Spore Forest.');
  }

  private placeRock(m: Meteorite): void {
    const mesh = makeMeteorite();
    mesh.position.set(m.x, this.g.world.height(m.x, m.z) - 0.2, m.z);
    mesh.rotation.y = m.id * 1.7;
    this.g.world.scene.add(mesh);
    this.rocks.set(m.id, mesh);
  }

  /** A meteorite within `range` of (x, z), nearest first. */
  meteoriteNear(x: number, z: number, range: number): Meteorite | null {
    let best: Meteorite | null = null;
    let bestD = range;
    for (const m of this.g.worldState.meteorites) {
      const d = Math.hypot(m.x - x, m.z - z);
      if (d < bestD) {
        best = m;
        bestD = d;
      }
    }
    return best;
  }

  /** Hit a meteorite; returns its drops when it breaks. */
  mine(m: Meteorite, power: number): [Item, number][] | null {
    const g = this.g;
    const mesh = this.rocks.get(m.id);
    const left = m.hp - power;
    if (mesh) g.fx.chips(mesh.position.clone().add(new THREE.Vector3(0, 0.7, 0)), new THREE.Color(1, 0.5, 0.2), 6, { power: 3, size: 0.06 });
    if (left > 0) {
      g.worldState = { ...g.worldState, meteorites: g.worldState.meteorites.map((x) => (x.id === m.id ? { ...x, hp: left } : x)) };
      return null;
    }
    g.worldState = { ...g.worldState, meteorites: g.worldState.meteorites.filter((x) => x.id !== m.id) };
    if (mesh) {
        g.fx.crumble(mesh, 1.2, new THREE.Color(0.3, 0.22, 0.2), () => disposeGeometry(mesh));
      this.rocks.delete(m.id);
    }
    return [['ferrite', 3], ['stannite', 2], ['regolith', 2]];
  }

  // ---------- hunters and swarms ----------

  private stepHunters(dt: number): void {
    const g = this.g;
    this.hunterCd -= dt;
    if (this.hunterCd > 0 || inPocket(g.pos.x) || g.deadFor !== null) return;
    this.hunterCd = 25;
    const out = g.enemies.list.filter((e) => e.kind === 'lumen_hunter').length;
    if (out >= HUNTERS) return;
    g.enemies.spawnRaid({ x: g.pos.x, z: g.pos.z }, Math.min(3, HUNTERS - out), ['lumen_hunter']);
  }

  /**
   * The swarm homes in on the loudest base near you, if it's loud enough. A Reclaimer's swarm gathers at the
   * edge of the ground it holds, so pushing outward is what draws them.
   */
  private startSwarm(): void {
    const g = this.g;
    let best: { x: number; z: number; noise: number; from: number } | null = null;
    // Reclaimers first, so a tie in noise sends the swarm to the edge of held ground.
    for (const heart of [...g.base.ofKind('reclaimer'), ...g.base.generators()]) {
      const near = g.base.pieces.filter((p) => Math.hypot(p.data.x - heart.data.x, p.data.z - heart.data.z) < 30).map((p) => p.data.kind);
      const noise = noiseOf(near);
      const from = heart.state?.kind === 'reclaimer' ? heart.state.radius + RAID_DISTANCE / 4 : RAID_DISTANCE;
      if (!best || noise > best.noise) best = { x: heart.data.x, z: heart.data.z, noise, from };
    }
    if (!best || best.noise < SWARM_NOISE || Math.hypot(g.pos.x - best.x, g.pos.z - best.z) > SWARM_RANGE || g.deadFor !== null) {
      g.hud.message('The swarm found nothing loud enough to come for. Quiet bases are safe.');
      return;
    }
    const nightNo = this.day() + 1;
    const size = Math.min(12, 4 + Math.floor(nightNo / 3));
    const raid = pickRaid(g.bossesDefeated, Math.random());
    g.enemies.spawnRaid(best, size, raid.roster, best.from);
    g.hud.showBanner(`SWARM: ${raid.name.toUpperCase()}`);
    g.hud.message(`${raid.warning} (${size} of them, drawn by noise ${best.noise})`);
    g.hint('swarm', 'Swarms home in on noise: smelters, furnaces, burners and generators. A quiet base, or turrets and spikes by the loud ones, keeps you safe.');
  }
}
