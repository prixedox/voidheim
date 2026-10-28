// Spaceflight: the crashed shuttle by the pod (repair it, then fly it), landing beacons, and the orbital
// station — its trader, research uplink, docking port and the jump drive that ends the game.
import * as THREE from 'three';
import { canAfford, count, formatCost, pay, type Cost } from '../sim/items';
import { inPocket } from '../sim/dungeon';
import { UPLINK_DATA_PER_CHIP, CURRENCY } from '../sim/trader';
import { sceneModel } from './props';
import type { Game } from './game';

/** The crashed shuttle sits beside the pod. */
export const SHUTTLE_SPOT = { x: -9, z: 3 };
/** The station lives in pocket space, well clear of the dungeons. */
export const STATION = { x: 8000, z: -600 };
const HALF_W = 9;
const HALF_D = 5;
const WALL_H = 4;

export const SHUTTLE_REPAIR: Cost = { ironite: 10, duralloy: 8, stannite_bar: 6 };
export const JUMP_DRIVE_REPAIR: Cost = { crystal: 20, argentite: 10, ironite: 10, hive_core: 1 };
export const FUEL_GROUND = 1;
export const FUEL_ORBIT = 2;

export type Console = 'trader' | 'uplink' | 'dock' | 'drive';
export const CONSOLES: Record<Console, { name: string; dx: number; dz: number }> = {
  trader: { name: 'Orbital trader', dx: -6, dz: -3.5 },
  uplink: { name: 'Research uplink', dx: -2, dz: -3.5 },
  dock: { name: 'Docking port: fly down', dx: -8, dz: 2 },
  drive: { name: 'Jump drive', dx: 6, dz: 0 },
};

export function inStation(x: number, z: number): boolean {
  return Math.abs(x - STATION.x) < HALF_W + 2 && Math.abs(z - STATION.z) < HALF_D + 2;
}

/** Inside the station's walls with `margin` to spare (where the chase camera may go). */
export function insideStation(x: number, z: number, margin: number): boolean {
  return Math.abs(x - STATION.x) < HALF_W - margin && Math.abs(z - STATION.z) < HALF_D - margin;
}
export const STATION_CEILING = WALL_H;

export type Ending = 'home' | 'stay';

export class Spaceflight {
  private readonly shuttle: THREE.Group;

  constructor(private readonly g: Game) {
    this.shuttle = sceneModel('lander', 7);
    this.shuttle.position.set(SHUTTLE_SPOT.x, g.world.height(SHUTTLE_SPOT.x, SHUTTLE_SPOT.z), SHUTTLE_SPOT.z);
    g.world.scene.add(this.shuttle);
    g.world.addBox(SHUTTLE_SPOT.x, SHUTTLE_SPOT.z, 2.2, 2.2, 0);
    this.refreshShuttle();
    this.buildStation();
  }

  get repaired(): boolean {
    return this.g.worldState.shuttleRepaired;
  }

  /** A wreck leans in the dirt; a repaired shuttle stands level. */
  refreshShuttle(): void {
    this.shuttle.rotation.set(this.repaired ? 0 : 0.25, 0.6, this.repaired ? 0 : -0.18);
  }

  // ---------- the shuttle ----------

  useShuttle(): void {
    const g = this.g;
    if (!this.repaired) return this.repair();
    g.openTravel();
  }

  private repair(): void {
    const g = this.g;
    if (!g.progress.research.unlocked.includes('shuttle_repair')) return g.hud.message('The shuttle is wrecked. Research Shuttle Repair at a Survey Lab to fix it.');
    if (!canAfford(g.progress.inventory, SHUTTLE_REPAIR)) return g.hud.message(`Repairing the shuttle takes ${formatCost(SHUTTLE_REPAIR)}.`);
    g.progress = { ...g.progress, inventory: pay(g.progress.inventory, SHUTTLE_REPAIR) };
    g.worldState = { ...g.worldState, shuttleRepaired: true };
    this.refreshShuttle();
    g.play('craft');
    g.hud.showBanner('SHUTTLE REPAIRED');
    g.hint('shuttle', 'The shuttle flies to any tagged Landing Beacon (1 fuel cell) or up to the orbital station (2). Fuel cells are made at the fabricator.');
    g.save();
  }

  /** Where the shuttle can take you from home. */
  destinations(): { id: string; name: string; fuel: number }[] {
    const beacons = this.g.base.pieces.filter((p) => p.state?.kind === 'beacon' && p.state.tag);
    return [
      { id: 'orbit', name: 'Orbital station', fuel: FUEL_ORBIT },
      ...beacons.map((p) => ({ id: `beacon:${p.data.x},${p.data.z}`, name: `Beacon "${(p.state as { tag: string }).tag}"`, fuel: FUEL_GROUND })),
    ];
  }

  fly(id: string): void {
    const g = this.g;
    const dest = this.destinations().find((d) => d.id === id);
    if (!dest) throw new Error(`No shuttle destination ${id}`);
    if (!this.burn(dest.fuel)) return;
    g.closePanels();
    if (id === 'orbit') {
      this.arrive(STATION.x - 6, STATION.z + 2, Math.PI / 2, 'ORBITAL STATION');
      g.hint('station', 'The orbital station: trade, upload data chips as research data, and — once you can — repair the jump drive home.');
      return;
    }
    const [x, z] = id.slice('beacon:'.length).split(',').map(Number);
    this.arrive(x + 2, z, 0, dest.name.toUpperCase());
  }

  /** From a beacon: fly back to the pod. */
  callHome(): void {
    if (!this.repaired) return this.g.hud.message('The shuttle is still a wreck by the pod.');
    if (!this.burn(FUEL_GROUND)) return;
    this.arrive(SHUTTLE_SPOT.x + 4, SHUTTLE_SPOT.z + 2, 0, 'HOME');
  }

  private burn(fuel: number): boolean {
    const g = this.g;
    if (count(g.progress.inventory, 'fuel_cell') < fuel) {
      g.hud.message(`The flight needs ${fuel} fuel cell${fuel > 1 ? 's' : ''}.`);
      return false;
    }
    g.progress = { ...g.progress, inventory: pay(g.progress.inventory, { fuel_cell: fuel }) };
    return true;
  }

  private arrive(x: number, z: number, yaw: number, banner: string): void {
    const g = this.g;
    g.hud.fade();
    g.enemies.clear();
    g.teleport(x, z, yaw);
    g.play('portal');
    g.hud.showBanner(banner);
    g.save();
  }

  // ---------- the station ----------

  /** The console within reach, if any. */
  consoleNear(x: number, z: number): Console | null {
    if (!inStation(x, z)) return null;
    for (const [id, c] of Object.entries(CONSOLES) as [Console, (typeof CONSOLES)[Console]][]) {
      if (Math.hypot(x - (STATION.x + c.dx), z - (STATION.z + c.dz)) < 2.2) return id;
    }
    return null;
  }

  useConsole(c: Console): void {
    const g = this.g;
    if (c === 'trader') return g.openTrader(true);
    if (c === 'uplink') return g.openResearch(true);
    if (c === 'dock') {
      this.arrive(SHUTTLE_SPOT.x + 4, SHUTTLE_SPOT.z + 2, 0, 'HOME');
      return;
    }
    if (!g.progress.research.unlocked.includes('jump_drive')) return g.hud.message('The jump drive is dead. Research Jump Drive Theory to understand it.');
    if (!canAfford(g.progress.inventory, JUMP_DRIVE_REPAIR)) return g.hud.message(`Restarting the jump drive takes ${formatCost(JUMP_DRIVE_REPAIR)}.`);
    g.progress = { ...g.progress, inventory: pay(g.progress.inventory, JUMP_DRIVE_REPAIR) };
    g.play('levelup');
    g.openEnding();
  }

  /** Upload every data chip carried as survey data. */
  uplink(): number {
    const g = this.g;
    const chips = count(g.progress.inventory, CURRENCY);
    if (chips === 0) return 0;
    const gained = chips * UPLINK_DATA_PER_CHIP;
    g.progress = {
      ...g.progress,
      inventory: pay(g.progress.inventory, { [CURRENCY]: chips }),
      research: { ...g.progress.research, data: g.progress.research.data + gained },
    };
    return gained;
  }

  private buildStation(): void {
    const g = this.g;
    const root = new THREE.Group();
    root.position.set(STATION.x, 0, STATION.z);
    const hull = new THREE.MeshStandardMaterial({ color: 0x6a7280, roughness: 0.5, metalness: 0.6 });
    const deck = new THREE.MeshStandardMaterial({ color: 0x3a4250, roughness: 0.7, metalness: 0.4 });
    const glow = (c: number) => new THREE.MeshStandardMaterial({ color: c, emissive: c, emissiveIntensity: 1.4 });
    const box = (w: number, h: number, d: number, m: THREE.Material, x: number, y: number, z: number) => {
      const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m);
      mesh.position.set(x, y, z);
      mesh.receiveShadow = true;
      root.add(mesh);
      return mesh;
    };
    box(HALF_W * 2, 0.2, HALF_D * 2, deck, 0, -0.1, 0);
    box(HALF_W * 2, 0.2, HALF_D * 2, hull, 0, WALL_H, 0);
    // Solid back wall, end walls, and a long window along the front looking down at the planet.
    box(HALF_W * 2, WALL_H, 0.3, hull, 0, WALL_H / 2, -HALF_D);
    box(0.3, WALL_H, HALF_D * 2, hull, -HALF_W, WALL_H / 2, 0);
    box(0.3, WALL_H, HALF_D * 2, hull, HALF_W, WALL_H / 2, 0);
    box(HALF_W * 2, 0.8, 0.3, hull, 0, 0.4, HALF_D);
    box(HALF_W * 2, 0.6, 0.3, hull, 0, WALL_H - 0.3, HALF_D);
    const pane = box(HALF_W * 2, WALL_H - 1.4, 0.05, new THREE.MeshBasicMaterial({ color: 0x9fd0ff, transparent: true, opacity: 0.08, depthWrite: false }), 0, WALL_H / 2 + 0.1, HALF_D);
    pane.receiveShadow = false;
    for (const [hx, hz, x, z] of [[HALF_W, 0.2, 0, -HALF_D], [HALF_W, 0.2, 0, HALF_D], [0.2, HALF_D, -HALF_W, 0], [0.2, HALF_D, HALF_W, 0]]) {
      g.world.addBox(STATION.x + x, STATION.z + z, hx, hz, 0);
    }
    // Consoles.
    const panel = (c: Console, color: number) => {
      const { dx, dz } = CONSOLES[c];
      box(1.2, 1, 0.6, deck, dx, 0.5, dz);
      box(1, 0.6, 0.05, glow(color), dx, 1.3, dz + (dz < 0 ? 0.25 : -0.25));
    };
    panel('trader', 0xffb04a);
    panel('uplink', 0x3ff5c0);
    panel('dock', 0x6fd8ff);
    // The jump drive: a ring around a dark core.
    const ring = new THREE.Mesh(new THREE.TorusGeometry(1.4, 0.18, 10, 32), glow(0x9a62ff));
    ring.position.set(CONSOLES.drive.dx, 2, CONSOLES.drive.dz);
    ring.rotation.y = Math.PI / 2;
    root.add(ring);
    box(0.8, 0.8, 0.8, deck, CONSOLES.drive.dx, 2, CONSOLES.drive.dz);
    const light = new THREE.PointLight(0xdfefff, 8, 24, 1.5);
    light.position.set(0, WALL_H - 0.6, 0);
    root.add(light);
    // The planet below the window.
    // Its horizon sits just below eye level outside the window.
    const planet = new THREE.Mesh(new THREE.SphereGeometry(1150, 64, 32), new THREE.MeshStandardMaterial({ map: planetTexture(), roughness: 1 }));
    planet.position.set(0, -1135, 300);
    // Tilt the banded middle latitudes up toward the window.
    planet.rotation.x = 0.9;
    root.add(planet);
    g.world.scene.add(root);
  }
}

/** The moon seen from orbit: teal plains, violet forest, ochre wastes, white peaks, with cloud streaks. */
function planetTexture(): THREE.Texture {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 256;
  const ctx = c.getContext('2d') as CanvasRenderingContext2D;
  const bands = ['#2f6a70', '#7a6a9a', '#3f8a86', '#5a4a7a', '#a8784a', '#3f8a86', '#e8eef6'];
  bands.forEach((col, i) => {
    ctx.fillStyle = col;
    ctx.fillRect(0, (i * 256) / bands.length, 512, 256 / bands.length + 1);
  });
  ctx.fillStyle = 'rgba(255,255,255,0.35)';
  for (let i = 0; i < 60; i++) ctx.fillRect(Math.random() * 512, Math.random() * 256, 30 + Math.random() * 90, 2 + Math.random() * 3);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

/** The station counts as a pocket location (no weather, no spawns); this says which one it is. */
export function atStation(x: number, z: number): boolean {
  return inPocket(x) && inStation(x, z);
}
