// The player's built structures: placement heights, stacking, support, collision, stations, power networks,
// sealed rooms, comfort and O2.
import * as THREE from 'three';
import { mergeStatic } from './merge';
import { PieceBatches } from './piecebatch';
import { P } from './palette';
import {
  bordersCell, comfortLevel, computeSupport, CRAFT_RADIUS, damagePiece, EXTENSION_RADIUS, GENERATOR_RADIUS, GRID,
  isRoof, isSlope, MIN_SUPPORT, onEdge, pieceFootprint, pieceHeight, PIECES, POD_O2_RADIUS, samePlacement, shapeOf, slopeHeightAt, WALL_HEIGHT,
  type PieceKind, type PlacedPiece, type SupportNode,
} from '../sim/build';
import {
  burnerLit, initialState, isProcessor, plotRipe, processorBusy, stepBurner, stepPlot, stepProcessor, stepStove, type ChestState, type PieceState,
} from '../sim/stations';
import { drawEnergy, PRIORITY, solarOutput, stepPower, type NetworkSummary, type PowerNode } from '../sim/power';
import { findRooms, inRoom, roomAt, type Room } from '../sim/habitat';
import { drillBusy, FAB_CRATE_RANGE, stepDrill, stepFabQueue, type FabQueueState } from '../sim/automation';
import type { StationLevels } from '../sim/recipes';
import { makePiece, PIECE_PART } from './models';
import { DAY_LENGTH, type World } from './world';
import { podArea, stepReclaimer, type HeldArea } from '../sim/reclaim';

/** Crash pod body, its built-in fabricator, and its O2 tank. */
export const POD_COLLIDERS = [
  { x: 0, z: 0, r: 2.3 },
  { x: 2.8, z: 1.5, r: 0.85 },
  { x: -2.6, z: 1.4, r: 0.6 },
];
const POD_FABRICATOR = POD_COLLIDERS[1];

/** How far above your feet you can step (onto floors, ramps) or build (upper floors). */
const STEP_UP = 0.7;
const FLOOR_THICKNESS = 0.2;
const BODY_HEIGHT = 1.8;
/** A piece within this of the terrain counts as resting on the ground. */
const GROUNDED_GAP = 0.35;
const FABRICATOR_EXTENSIONS: PieceKind[] = ['tool_rack', 'power_coupler', 'precision_lathe'];
const FORGE_EXTENSIONS: PieceKind[] = ['void_anvil', 'crystal_lens'];

export interface BuiltPiece {
  data: PlacedPiece;
  obj: THREE.Group;
  hp: number;
  open: boolean;
  state: PieceState | undefined;
  /** 0..1 structural support, refreshed whenever the base changes. */
  support: number;
  light: THREE.PointLight | null;
  /** Consumers: fed by their network this tick. Everything else: true. */
  powered: boolean;
  /** The model's merged static meshes, drawn through the kind's batch once the piece has settled in. */
  parts: THREE.Mesh[];
}

/** A new piece draws itself this long (its pop-in) before joining its kind's batch, in seconds. */
const BATCH_DELAY = 0.6;

/** Warmth reaches this far from a powered heater. */
export const HEATER_WARMTH = 8;

export class Base {
  readonly pieces: BuiltPiece[] = [];
  /** Recomputed when pieces or doors change. */
  private roomCache: Room[] | null = null;
  /** The last power tick: which pieces took part, their network ids, and each network's totals. */
  private powerPieces: BuiltPiece[] = [];
  private powerNodes: PowerNode[] = [];
  private networkIds: number[] = [];
  networks: NetworkSummary[] = [];
  /** An ion storm is blacking out electronics. */
  ionStorm = false;
  private readonly batches: PieceBatches;
  private readonly hostNetworks = new Map<BuiltPiece, NetworkSummary>();
  /** Told of every piece added or removed (co-op hosts pass it on to guests). */
  onChange: ((change: 'added' | 'removed' | 'door', p: BuiltPiece) => void) | null = null;
  /** Pieces waiting to join their batch, with seconds left. Rovers move, so they never join. */
  private readonly unbatched = new Map<BuiltPiece, number>();

  constructor(
    private readonly world: World,
    /** Takes over a removed piece's model (to animate its fall) and disposes it when done. */
    private readonly retire: (obj: THREE.Object3D) => void,
  ) {
    world.scene.add(makeBubble(POD_O2_RADIUS));
    this.batches = new PieceBatches(world.scene);
  }

  /** `y` is the build height; pass null to place at ground level (migrated saves). */
  add(data: PlacedPiece, hp: number, y: number | null, state?: PieceState): BuiltPiece {
    const obj = makePiece(data.kind);
    const parts = mergeStatic(obj);
    const groundFeet = this.world.height(data.x, data.z) + 0.5;
    obj.position.set(data.x, y ?? this.supportHeight(data, groundFeet), data.z);
    obj.rotation.y = (data.rot * Math.PI) / 2;
    if (data.kind === 'generator') {
      const bubble = makeBubble(GENERATOR_RADIUS);
      bubble.name = PIECE_PART.surface;
      obj.add(bubble);
    }
    let light: THREE.PointLight | null = null;
    if (data.kind === 'heater' || data.kind === 'lamp') {
      light = new THREE.PointLight(data.kind === 'heater' ? P.signal : P.mint, data.kind === 'heater' ? 6 : 3, 14, 1.6);
      light.position.y = data.kind === 'heater' ? 1.2 : 1.9;
      obj.add(light);
    }
    this.world.scene.add(obj);
    const piece: BuiltPiece = { data, obj, hp, open: false, state: state ?? initialState(data.kind), support: 1, light, powered: PIECES[data.kind].power?.role !== 'consumer', parts };
    this.pieces.push(piece);
    if (data.kind !== 'sled') this.unbatched.set(piece, BATCH_DELAY);
    this.roomCache = null;
    this.refreshVisuals(piece);
    this.onChange?.('added', piece);
    return piece;
  }

  /** Remove a piece. Returns nothing; callers deal with refunds and contents first. */
  remove(p: BuiltPiece): void {
    const i = this.pieces.indexOf(p);
    if (i < 0) return;
    this.pieces.splice(i, 1);
    this.roomCache = null;
    // Its own meshes take over again for the fall.
    this.batches.remove(p);
    this.unbatched.delete(p);
    this.onChange?.('removed', p);
    // Creatures may still hold a reference mid-bite; zero HP marks it gone for them.
    p.hp = 0;
    this.retire(p.obj);
  }

  /** Returns true if the piece was destroyed. */
  damage(p: BuiltPiece, amount: number): boolean {
    if (!this.pieces.includes(p)) return false;
    p.hp = damagePiece(p.hp, amount);
    p.obj.position.x = p.data.x + (Math.random() - 0.5) * 0.08;
    this.batches.move(p, p.obj);
    if (p.hp > 0) return false;
    this.remove(p);
    return true;
  }

  /** Put a rover at (x, z), facing `heading`, riding over the ground (or the acid). */
  moveRover(p: BuiltPiece, x: number, z: number, heading: number): void {
    if (p.state?.kind !== 'sled') throw new Error(`moveRover on a ${p.data.kind}`);
    p.data = { ...p.data, x, z };
    p.state = { ...p.state, heading };
    p.obj.position.set(x, Math.max(this.world.height(x, z), -1.2) + 0.35, z);
    p.obj.rotation.y = heading;
  }

  /** The rovers, in the order every co-op player has them. */
  rovers(): BuiltPiece[] {
    return this.pieces.filter((p) => p.data.kind === 'sled');
  }

  toggleDoor(p: BuiltPiece): void {
    p.open = !p.open;
    this.roomCache = null;
    if (!p.obj.getObjectByName(PIECE_PART.panel)) throw new Error('door model has no "panel" child');
    this.onChange?.('door', p);
  }

  /**
   * Visual life, every frame: doors swing toward open or shut, drill bits spin while drilling, solar arrays
   * follow the sun, generator rings turn while pumping, Reclaimer vents breathe while reclaiming, fires flicker.
   * Nothing here changes what anything does.
   */
  animate(time: number, dt: number, sunDir: THREE.Vector3): void {
    for (const [p, left] of this.unbatched) {
      if (left > dt) {
        this.unbatched.set(p, left - dt);
        continue;
      }
      this.unbatched.delete(p);
      this.batches.add(p, p.data.kind, p.obj, p.parts);
    }
    for (const p of this.pieces) {
      const kind = p.data.kind;
      const panel = p.obj.getObjectByName(PIECE_PART.panel);
      if (panel && shapeOf(kind) === 'door') {
        const target = p.open ? -Math.PI / 2 : 0;
        panel.rotation.y += (target - panel.rotation.y) * Math.min(1, dt * 9);
      }
      const spin = p.obj.getObjectByName(PIECE_PART.spin);
      if (spin) {
        const working = kind === 'drill' ? p.powered && p.state?.kind === 'drill' && drillBusy(p.state) : p.powered;
        if (working) spin.rotation[kind === 'generator' ? 'z' : 'y'] += dt * (kind === 'drill' ? 9 : 0.8);
      }
      const track = p.obj.getObjectByName(PIECE_PART.track);
      if (track && sunDir.y > -0.05) {
        // Face the sun's bearing, tilted to its height; a piece's own turn is undone first.
        const bearing = Math.atan2(sunDir.x, sunDir.z) - p.obj.rotation.y;
        const tilt = -(Math.PI / 2 - Math.asin(Math.min(1, Math.max(0.05, sunDir.y))));
        track.rotation.y += (bearing - track.rotation.y) * Math.min(1, dt * 0.5);
        track.rotation.x += (tilt * 0.9 - track.rotation.x) * Math.min(1, dt * 0.5);
      }
      const lit = p.obj.getObjectByName(PIECE_PART.lit);
      if (lit && lit.visible) {
        if (kind === 'reclaimer') lit.scale.setScalar(this.reclaiming(p) ? 1 + 0.12 * Math.sin(time * 2.2) : 1);
        if (kind === 'biomass_burner' || kind === 'smelter' || kind === 'kiln' || kind === 'blast_furnace') {
          lit.scale.y = 0.85 + 0.15 * Math.sin(time * 17 + p.data.x) * Math.sin(time * 7.3 + p.data.z);
        }
      }
    }
  }

  /** Same slot at (roughly) the same height is taken. */
  occupied(p: PlacedPiece, y: number): boolean {
    return this.pieces.some((b) => b.data.kind !== 'sled' && samePlacement(b.data, p) && Math.abs(b.obj.position.y - y) < 1);
  }

  nearest(x: number, z: number, maxDist: number, filter: (p: BuiltPiece) => boolean = () => true): BuiltPiece | null {
    let best: BuiltPiece | null = null;
    let bestD = maxDist;
    for (const p of this.pieces) {
      if (!filter(p)) continue;
      const d = Math.hypot(p.data.x - x, p.data.z - z);
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    }
    return best;
  }

  ofKind(kind: PieceKind): BuiltPiece[] {
    return this.pieces.filter((p) => p.data.kind === kind);
  }

  generators(): BuiltPiece[] {
    return this.ofKind('generator');
  }

  /** Air at (x, z) for something standing at `feetY`: the pod's bubble, a running generator's, or a pressurised room. */
  isBreathable(x: number, z: number, feetY: number): boolean {
    return Math.hypot(x, z) < POD_O2_RADIUS || this.inGeneratorBubble(x, z) || this.pressurisedRoomAt(x, feetY, z) !== null;
  }

  /** Inside a running O2 generator's outdoor bubble (one sealed in a room keeps its air in the room). */
  inGeneratorBubble(x: number, z: number): boolean {
    return this.generators().some((g) => this.bubbleUp(g) && Math.hypot(x - g.data.x, z - g.data.z) < GENERATOR_RADIUS);
  }

  private bubbleUp(generator: BuiltPiece): boolean {
    return generator.powered && !this.roomAt(generator.data.x, generator.obj.position.y, generator.data.z)?.sealed;
  }

  // ---------- held ground ----------

  /** A Reclaimer works while powered and on the same network as a pressurised habitat's O2 generator. */
  reclaiming(p: BuiltPiece): boolean {
    if (!p.powered) return false;
    const i = this.powerPieces.indexOf(p);
    if (i < 0) return false;
    return this.powerPieces.some((g, j) => g.data.kind === 'generator' && g.powered && this.networkIds[j] === this.networkIds[i]
      && this.roomAt(g.data.x, g.obj.position.y, g.data.z)?.sealed === true);
  }

  /** The crash pod's patch and the ground each Reclaimer holds. */
  heldAreas(): HeldArea[] {
    const areas = [podArea()];
    for (const p of this.pieces) if (p.state?.kind === 'reclaimer' && p.state.radius > 0) areas.push({ x: p.data.x, z: p.data.z, r: p.state.radius });
    return areas;
  }

  // ---------- sealed rooms ----------

  rooms(): Room[] {
    this.roomCache ??= findRooms(this.pieces.map((p) => ({ piece: p.data, y: p.obj.position.y, open: p.open })));
    return this.roomCache;
  }

  roomAt(x: number, feetY: number, z: number): Room | null {
    return roomAt(this.rooms(), x, z, feetY);
  }

  /** Pieces standing inside a room. */
  piecesIn(room: Room): BuiltPiece[] {
    return this.pieces.filter((p) => inRoom(room, p.data, p.obj.position.y));
  }

  /** A sealed room with a running O2 generator in it holds air. */
  pressurised(room: Room): boolean {
    return room.sealed && this.piecesIn(room).some((p) => p.data.kind === 'generator' && p.powered);
  }

  /** A pressurised room with a powered Radiation Shield in it keeps out a solar flare. */
  shielded(room: Room): boolean {
    return this.piecesIn(room).some((p) => p.data.kind === 'shield_emitter' && p.powered);
  }

  pressurisedRoomAt(x: number, feetY: number, z: number): Room | null {
    const room = this.roomAt(x, feetY, z);
    return room && this.pressurised(room) ? room : null;
  }

  // ---------- stations & comfort ----------

  /** Fabricator level = 1 + distinct extensions within EXTENSION_RADIUS of it. The best one in reach counts. */
  stationLevels(x: number, z: number): StationLevels {
    /** Best level among stations of `kind` in reach: 1 + distinct extensions within EXTENSION_RADIUS of it. */
    const level = (stations: { x: number; z: number }[], extensions: PieceKind[]) => {
      let best = 0;
      for (const f of stations) {
        if (Math.hypot(x - f.x, z - f.z) > CRAFT_RADIUS) continue;
        const ext = new Set(this.pieces.filter((p) => extensions.includes(p.data.kind) && Math.hypot(p.data.x - f.x, p.data.z - f.z) <= EXTENSION_RADIUS).map((p) => p.data.kind));
        best = Math.max(best, 1 + ext.size);
      }
      return best;
    };
    const at = (k: PieceKind) => this.ofKind(k).map((p) => p.data);
    return {
      fabricator: level([...at('fabricator'), POD_FABRICATOR], FABRICATOR_EXTENSIONS),
      // A Cooking Pot beside the stove lifts it to level 2.
      stove: level(at('stove'), ['cooking_pot']),
      forge: level(at('forge'), FORGE_EXTENSIONS),
    };
  }

  nearFabricator(x: number, z: number): boolean {
    return this.stationLevels(x, z).fabricator > 0;
  }

  warmHeaterNear(x: number, z: number): BuiltPiece | null {
    return this.nearest(x, z, HEATER_WARMTH, (p) => p.data.kind === 'heater' && p.powered);
  }

  /** 1 + one point per distinct comfort category among the room's working pieces. */
  comfort(room: Room): number {
    return comfortLevel(this.piecesIn(room).filter((p) => p.powered).map((p) => p.data));
  }

  // ---------- simulation ----------

  /**
   * Run the power networks, then advance stations. `daylight` 0 … 1 drives solar; crops grow in daylight.
   * In an `ionStorm` everything but life support goes dark.
   */
  step(dt: number, daylight: number, ionStorm: boolean): void {
    // The first frame after a pause or load can carry no time at all.
    if (dt <= 0) return;
    this.ionStorm = ionStorm;
    this.stepPower(dt, daylight);
    for (const p of this.pieces) {
      const s = p.state;
      if (!s) continue;
      if (isProcessor(s)) p.state = stepProcessor(s, dt, p.powered);
      else if (s.kind === 'drill') p.state = stepDrill(s, dt, p.powered);
      else if (s.kind === 'reclaimer') p.state = stepReclaimer(s, dt, this.reclaiming(p), DAY_LENGTH);
      else if (s.kind === 'fabqueue') this.stepQueue(p, s, dt);
      else if (s.kind === 'stove') p.state = stepStove(s, dt);
      else if (s.kind === 'burner') p.state = stepBurner(s, dt);
      else if (s.kind === 'plot') p.state = stepPlot(s, dt, daylight > 0.3);
      else continue;
    }
    for (const p of this.powerPieces) this.refreshVisuals(p);
    for (const p of this.pieces) if (p.state?.kind === 'plot') this.refreshVisuals(p);
  }

  /** A fabricator's queue pays from the crates around it and puts the product in its output. */
  private stepQueue(p: BuiltPiece, s: FabQueueState, dt: number): void {
    if (s.queue.length === 0) return;
    const crates = this.pieces.filter((c) => c.state?.kind === 'chest' && Math.hypot(c.data.x - p.data.x, c.data.z - p.data.z) <= FAB_CRATE_RANGE);
    const r = stepFabQueue(s, crates.map((c) => (c.state as ChestState).inventory), dt);
    p.state = r.state;
    crates.forEach((c, i) => {
      if (c.state?.kind === 'chest' && c.state.inventory !== r.crates[i]) c.state = { ...c.state, inventory: r.crates[i] };
    });
  }

  private stepPower(dt: number, daylight: number): void {
    this.powerPieces = this.pieces.filter((p) => PIECES[p.data.kind].power);
    this.powerNodes = this.powerPieces.map((p): PowerNode => {
      const spec = PIECES[p.data.kind].power;
      if (!spec) throw new Error(`${p.data.kind} has no power spec`);
      const s = p.state;
      let supply = 0;
      let demand = 0;
      if (spec.role === 'source') supply = p.data.kind === 'solar_panel' ? solarOutput(spec.output, daylight) : s?.kind === 'burner' && burnerLit(s) ? spec.output : 0;
      // Machines draw only while working.
      const idle = (s && isProcessor(s) && !processorBusy(s)) || (s?.kind === 'drill' && !drillBusy(s));
      if (spec.role === 'consumer') demand = idle ? 0 : spec.demand;
      return { x: p.data.x, z: p.data.z, spec, supply, demand, charge: s?.kind === 'battery' ? s.charge : 0 };
    });
    const r = stepPower(this.powerNodes, dt);
    this.networkIds = r.network;
    this.networks = r.networks;
    this.powerPieces.forEach((p, i) => {
      const spec = PIECES[p.data.kind].power;
      // Life support is hardened against ion storms; everything else drops out.
      const hardened = spec?.role === 'consumer' && spec.priority === PRIORITY.lifeSupport;
      p.powered = r.powered[i] && (!this.ionStorm || hardened);
      this.powerNodes[i].charge = r.charge[i];
      if (p.state?.kind === 'battery') p.state = { ...p.state, charge: r.charge[i] };
    });
  }

  /** The totals of the network a power piece belongs to (from the last tick, or the co-op host's), or null. */
  networkOf(p: BuiltPiece): NetworkSummary | null {
    const i = this.powerPieces.indexOf(p);
    return i < 0 ? this.hostNetworks.get(p) ?? null : this.networks[this.networkIds[i]];
  }

  /** Co-op guests: a power piece's network totals as the host computed them. */
  showNetwork(p: BuiltPiece, network: NetworkSummary | null): void {
    if (network) this.hostNetworks.set(p, network);
    else this.hostNetworks.delete(p);
  }

  /** Spend `amount` kJ from the batteries on a piece's network. False if they don't hold that much. */
  spendEnergy(p: BuiltPiece, amount: number): boolean {
    const i = this.powerPieces.indexOf(p);
    if (i < 0 || this.ionStorm) return false;
    const after = drawEnergy(this.powerNodes, this.networkIds, this.networkIds[i], amount);
    if (!after) return false;
    this.powerPieces.forEach((q, j) => {
      this.powerNodes[j].charge = after[j];
      if (q.state?.kind === 'battery') q.state = { ...q.state, charge: after[j] };
    });
    return true;
  }

  refreshVisuals(p: BuiltPiece): void {
    const s = p.state;
    const lit = p.obj.getObjectByName(PIECE_PART.lit);
    if (lit) {
      if (s?.kind === 'burner') lit.visible = burnerLit(s);
      // The rover's headlights are the driver's business (Game.updateSled).
      else if (s?.kind === 'sled') return;
      else if (s?.kind === 'battery') lit.scale.x = Math.max(0.02, s.charge / (PIECES.battery.power as { capacity: number }).capacity);
      else lit.visible = p.powered;
    }
    if (p.light) p.light.intensity = p.powered ? (p.data.kind === 'heater' ? 6 : 3) : 0;
    if (p.data.kind === 'generator') {
      const bubble = p.obj.getObjectByName(PIECE_PART.surface);
      if (!bubble) throw new Error('generator has no bubble');
      bubble.visible = this.bubbleUp(p);
    }
    if (s?.kind === 'plot') {
      const crop = p.obj.getObjectByName(PIECE_PART.crop);
      if (!crop) throw new Error('plot model has no crop');
      crop.visible = s.crop !== null;
      crop.scale.setScalar(plotRipe(s) ? 1.3 : 0.4 + 0.6 * Math.min(1, s.t / 360));
    }
  }

  // ---------- heights ----------

  /** Highest walkable surface from floors/ramps/roofs at (x, z) reachable from feet height `feetY`. */
  private builtSurfaceAt(x: number, z: number, feetY: number): number {
    let top = -Infinity;
    for (const p of this.pieces) {
      let t: number | null = null;
      if (shapeOf(p.data.kind) === 'floor') {
        if (Math.abs(x - p.data.x) <= GRID / 2 && Math.abs(z - p.data.z) <= GRID / 2) t = p.obj.position.y + FLOOR_THICKNESS;
      } else if (isSlope(p.data.kind)) {
        t = slopeHeightAt(p.data, p.obj.position.y, x, z);
      } else if (p.data.kind === 'sled' || p.data.kind === 'grow_plot') {
        const f = pieceFootprint(p.data);
        if (Math.abs(x - p.data.x) <= f.hx && Math.abs(z - p.data.z) <= f.hz) t = p.obj.position.y + (p.data.kind === 'sled' ? 0.7 : 0.25);
      }
      // Only step up from slightly below; otherwise you are underneath it.
      if (t !== null && feetY >= t - STEP_UP) top = Math.max(top, t);
    }
    return top;
  }

  groundHeight(x: number, z: number, feetY: number): number {
    return Math.max(this.world.height(x, z), this.builtSurfaceAt(x, z, feetY));
  }

  /**
   * Height a new piece sits at when the builder's feet are at `feetY`.
   * You build on the level you stand on: floors go on top of bordering walls (or next to an
   * existing upper floor) only when that level is within reach of your feet; roofs go on top of walls.
   */
  supportHeight(p: PlacedPiece, feetY: number): number {
    const h = (dx: number, dz: number) => this.world.height(p.x + dx, p.z + dz);
    const half = GRID / 2;
    const surface = this.builtSurfaceAt(p.x, p.z, feetY);
    const shape = shapeOf(p.kind);
    if (shape === 'floor' || isRoof(p.kind)) {
      const ground = Math.max(h(-half, -half), h(half, -half), h(-half, half), h(half, half), h(0, 0)) - 0.05;
      const levels: number[] = [];
      for (const b of this.pieces) {
        if (bordersCell(b.data, p.x, p.z) && shapeOf(b.data.kind) !== 'half_wall') levels.push(b.obj.position.y + WALL_HEIGHT);
        if (shapeOf(b.data.kind) === 'pillar' && Math.abs(b.data.x - p.x) <= half && Math.abs(b.data.z - p.z) <= half) levels.push(b.obj.position.y + WALL_HEIGHT);
        const neighbour = (shapeOf(b.data.kind) === 'floor' || isRoof(b.data.kind)) && Math.abs(b.data.x - p.x) + Math.abs(b.data.z - p.z) === GRID;
        if (neighbour && b.obj.position.y > this.world.height(b.data.x, b.data.z) + 1) levels.push(b.obj.position.y);
      }
      // Roofs can sit a full storey above you; floors must be within a step of your feet.
      const reach = isRoof(p.kind) ? WALL_HEIGHT + STEP_UP : STEP_UP;
      const reachable = levels.filter((l) => l > ground + 1 && l <= feetY + reach + FLOOR_THICKNESS);
      return reachable.length ? Math.max(...reachable) : ground;
    }
    if (shape === 'gable') {
      // Stands on the wall (or wall-high piece) along the same edge; on bare ground it's just a low panel.
      const walls = this.pieces.filter((b) => onEdge(b.data.kind) && shapeOf(b.data.kind) !== 'gable' && b.data.x === p.x && b.data.z === p.z && b.data.rot % 2 === p.rot % 2);
      if (walls.length) return Math.max(...walls.map((b) => b.obj.position.y + pieceHeight(b.data.kind)));
    }
    if (onEdge(p.kind)) {
      const ends = p.rot % 2 === 0 ? [h(-half, 0), h(half, 0)] : [h(0, -half), h(0, half)];
      return Math.max(surface, Math.min(...ends));
    }
    if (shape === 'ramp') return Math.max(surface, Math.min(h(-half, -half), h(half, -half), h(-half, half), h(half, half)));
    return Math.max(surface, h(0, 0));
  }

  // ---------- structural integrity ----------

  private supportNodes(extra?: { piece: PlacedPiece; y: number }): SupportNode[] {
    const list = this.pieces.filter((p) => p.data.kind !== 'sled').map((p) => ({ piece: p.data, y: p.obj.position.y }));
    if (extra) list.push(extra);
    return list.map(({ piece, y }) => {
      const f = pieceFootprint(piece);
      const corners = [[-f.hx, -f.hz], [f.hx, -f.hz], [-f.hx, f.hz], [f.hx, f.hz], [0, 0]];
      // Pieces sit at their highest footprint point on slopes, so touching that point is resting on the ground.
      const ground = Math.max(...corners.map(([dx, dz]) => this.world.height(piece.x + dx, piece.z + dz)));
      return { piece, y, grounded: y <= ground + GROUNDED_GAP };
    });
  }

  /** Support a new piece would have if placed at `y`. */
  supportIfPlaced(piece: PlacedPiece, y: number): number {
    const s = computeSupport(this.supportNodes({ piece, y }));
    return s[s.length - 1];
  }

  /**
   * Recompute support and remove everything that can no longer stand. Returns the collapsed pieces
   * (already removed) so the caller can report them.
   */
  settle(): BuiltPiece[] {
    const collapsed: BuiltPiece[] = [];
    for (;;) {
      const structural = this.pieces.filter((p) => p.data.kind !== 'sled');
      const s = computeSupport(this.supportNodes());
      structural.forEach((p, i) => (p.support = s[i]));
      const weak = structural.filter((p) => p.support < MIN_SUPPORT);
      if (weak.length === 0) return collapsed;
      for (const p of weak) {
        this.remove(p);
        collapsed.push(p);
      }
    }
  }

  // ---------- collision ----------

  /** Push a body of `radius` standing at feet height `feetY` out of solid pieces at its height. */
  resolveCollision(x: number, z: number, radius: number, feetY: number): { x: number; z: number } {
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
      if (p.open) continue;
      const ext = pieceFootprint(p.data);
      if (!ext.solid) continue;
      if (Math.abs(px - p.data.x) > ext.hx + radius + 0.5 || Math.abs(pz - p.data.z) > ext.hz + radius + 0.5) continue;
      const bottom = p.obj.position.y;
      const top = bottom + pieceHeight(p.data.kind);
      // Step over anything knee-high; walk under anything above your head.
      if (feetY + BODY_HEIGHT <= bottom + 0.1 || feetY >= top - 0.3) continue;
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

  maxHp(p: BuiltPiece): number {
    return PIECES[p.data.kind].maxHp;
  }
}

function makeBubble(radius: number): THREE.Mesh {
  return new THREE.Mesh(
    new THREE.SphereGeometry(radius, 24, 12, 0, Math.PI * 2, 0, Math.PI / 2),
    new THREE.MeshBasicMaterial({ color: P.mint, transparent: true, opacity: 0.07, side: THREE.DoubleSide, depthWrite: false }),
  );
}
