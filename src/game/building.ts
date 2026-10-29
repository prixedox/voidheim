// Build mode: ghost placement with support preview, categories, dismantle and repair, collapse handling.
import * as THREE from 'three';
import { P } from './palette';
import { canAfford, formatCost, merge, pay, refund } from '../sim/items';
import { CATEGORY_ORDER, MIN_SUPPORT, PIECES, snapPiece, type PieceCategory, type PieceKind, type PlacedPiece } from '../sim/build';
import { WORLD_RADIUS } from '../sim/terrain';
import { stateContents } from '../sim/stations';
import { DRILL_REACH, drillYield } from '../sim/automation';
import type { NodeKind } from '../sim/nodes';
import { disposeGeometry, makePiece } from './models';
import type { BuiltPiece } from './base';
import { piecesIn } from '../ui/hud';
import type { Game } from './game';

const BUILD_REACH = 3.5;
/** Like Valheim's workbench rule: you build within this range of a fabricator (or the pod). */
const BUILD_STATION_RANGE = 20;

export class Building {
  active = false;
  category: PieceCategory = 'composite';
  piece: PieceKind = 'floor';
  rot = 0;
  private ghost: THREE.Group | null = null;
  private target: { piece: PlacedPiece; y: number; support: number } | null = null;
  private readonly mat = new THREE.MeshBasicMaterial({ color: P.mint, transparent: true, opacity: 0.45, depthWrite: false });
  private problem: string | null = null;

  constructor(private readonly g: Game) {}

  setActive(on: boolean): void {
    this.active = on;
    if (this.ghost) {
      this.g.world.scene.remove(this.ghost);
      disposeGeometry(this.ghost);
      this.ghost = null;
      this.target = null;
    }
    if (!on) this.g.hud.setBuildBar(false, this.category, this.piece, {}, this.g.progress.research, '');
    if (on) {
      this.makeGhost();
      this.g.hint('build', 'Build mode. Pieces need a fabricator within 20 m and must connect to the ground (the ghost turns red when support runs out). Air needs power: Solar Panel + Battery Bank feed an O2 Generator. Seal it in a room — floor plates, walls, a roof, an Airlock — and you breathe free inside.');
    }
  }

  onKey(code: string): void {
    if (code === 'KeyR') this.rot = (this.rot + 1) % 4;
    if (code === 'KeyX') this.dismantle();
    if (code === 'KeyV') this.repair();
    if (code === 'KeyZ' || code === 'KeyC') {
      // Skip categories with nothing researched yet.
      const open = CATEGORY_ORDER.filter((c) => c === this.category || this.list(c).length > 0);
      const i = open.indexOf(this.category);
      this.category = open[(i + (code === 'KeyC' ? 1 : open.length - 1)) % open.length];
      this.piece = this.list(this.category)[0];
      this.makeGhost();
    }
    const digit = code.startsWith('Digit') ? Number(code.slice(5)) - 1 : -1;
    const list = this.list(this.category);
    if (digit >= 0 && digit < list.length) {
      this.piece = list[digit];
      this.makeGhost();
    }
  }

  private list(category: PieceCategory): PieceKind[] {
    return piecesIn(category, this.g.progress.research);
  }

  cycle(dir: number): void {
    const list = this.list(this.category);
    this.piece = list[(list.indexOf(this.piece) + dir + list.length) % list.length];
    this.makeGhost();
  }

  private makeGhost(): void {
    if (this.ghost) {
      this.g.world.scene.remove(this.ghost);
      disposeGeometry(this.ghost);
    }
    this.ghost = makePiece(this.piece);
    this.ghost.traverse((o) => {
      if (o instanceof THREE.Mesh) {
        o.material = this.mat;
        o.castShadow = false;
      }
      if (o instanceof THREE.Light) o.visible = false;
    });
    this.g.world.scene.add(this.ghost);
  }

  private placementProblem(p: PlacedPiece, y: number, support: number): string | null {
    const g = this.g;
    const cost = PIECES[p.kind].cost;
    if (!canAfford(g.progress.inventory, cost)) return `Need ${formatCost(cost)}.`;
    if (Math.hypot(p.x, p.z) < 4.5) return 'Too close to the pod.';
    if (Math.hypot(p.x, p.z) > WORLD_RADIUS - 3) return 'The void storm would tear it apart.';
    if (g.base.occupied(p, y)) return 'Something is already built there.';
    if (p.kind !== 'fabricator' && g.base.stationLevels(p.x, p.z).fabricator === 0 && !g.base.nearest(p.x, p.z, BUILD_STATION_RANGE, (b) => b.data.kind === 'fabricator') && Math.hypot(p.x - 2.8, p.z - 1.5) > BUILD_STATION_RANGE) {
      return 'Too far from a fabricator. Build one here first.';
    }
    if (p.kind !== 'sled' && g.world.inAcid(p.x, p.z)) return 'Nothing stands in acid.';
    if (p.kind !== 'sled' && support < MIN_SUPPORT) return 'Not enough support — connect it to something on the ground.';
    if (p.kind === 'drill' && !this.deposit(p.x, p.z)) return 'A drill needs a deposit: build it beside a boulder or a vein (tier 2 at most).';
    return null;
  }

  update(): void {
    if (!this.active || !this.ghost) return;
    const g = this.g;
    const tx = g.pos.x - Math.sin(g.camYaw) * BUILD_REACH;
    const tz = g.pos.z - Math.cos(g.camYaw) * BUILD_REACH;
    const piece = snapPiece(this.piece, tx, tz, this.rot);
    const y = g.base.supportHeight(piece, g.pos.y);
    const support = this.piece === 'sled' ? 1 : g.base.supportIfPlaced(piece, y);
    this.target = { piece, y, support };
    this.ghost.position.set(piece.x, y + 0.02, piece.z);
    this.ghost.rotation.y = (piece.rot * Math.PI) / 2;
    this.problem = this.placementProblem(piece, y, support);
    // Support colours, Valheim style: blue on the ground fading through green and yellow to red.
    const c = this.problem ? new THREE.Color(P.alarm) : support >= 0.99 ? new THREE.Color(P.glacier) : new THREE.Color(P.sun).lerp(new THREE.Color(P.mint), support);
    this.mat.color.copy(c);
    const def = PIECES[this.piece];
    g.hud.setBuildBar(true, this.category, this.piece, g.progress.inventory, g.progress.research,
      `${def.description} · support ${Math.round(support * 100)}%${this.problem ? ` · ${this.problem}` : ''} · R rotate · X dismantle · V repair`);
  }

  place(): void {
    const g = this.g;
    if (!this.target) return;
    const { piece, y, support } = this.target;
    const problem = this.placementProblem(piece, y, support);
    if (problem) return g.hud.message(problem);
    if (g.coop?.role === 'guest') {
      // The host builds it; it's paid for when the host's word comes back.
      g.coop.requestPlace(piece, y);
      return g.play('place');
    }
    this.payFor(piece.kind);
    const built = g.base.add(piece, PIECES[piece.kind].maxHp, y);
    g.fx.popIn(built.obj);
    if (built.state?.kind === 'drill') built.state = { ...built.state, node: this.deposit(piece.x, piece.z) };
    g.grass.invalidate(piece.x, piece.z, 3);
    g.base.settle();
    g.play('place');
    if (piece.kind === 'smelter') g.hint('smelter', 'Smelter: add ore [E]. It needs power (3 kW) while it works, and keeps going while you explore; come back for ingots.');
    if (piece.kind === 'portal') g.hint('portal', 'Tag two teleport pads the same name [E] to link them. Anything goes through; each jump burns biomass by what you carry.');
    g.save();
  }

  payFor(kind: PieceKind): void {
    const g = this.g;
    g.progress = { ...g.progress, inventory: pay(g.progress.inventory, PIECES[kind].cost) };
  }

  /** A dismantled piece's cost and whatever it held go back to the inventory. */
  refundFor(p: BuiltPiece): void {
    const g = this.g;
    g.progress = { ...g.progress, inventory: merge(refund(g.progress.inventory, PIECES[p.data.kind].cost), stateContents(p.state)) };
  }

  /** The deposit a drill at (x, z) would tap: the nearest drillable node in reach. */
  private deposit(x: number, z: number): NodeKind | null {
    const n = this.g.world.nodesNear(x, z, DRILL_REACH).filter((d) => drillYield(d.kind) !== null).sort((a, b) => Math.hypot(a.x - x, a.z - z) - Math.hypot(b.x - x, b.z - z))[0];
    return n?.kind ?? null;
  }

  /** The built piece the ghost points at, preferring the one at the ghost's height. */
  private pieceAtGhost(): BuiltPiece | null {
    if (!this.ghost) return null;
    const at = this.ghost.position;
    let best: BuiltPiece | null = null;
    let bestScore = Infinity;
    for (const p of this.g.base.pieces) {
      const d = Math.hypot(p.data.x - at.x, p.data.z - at.z);
      if (d > 1.6) continue;
      const score = d + Math.abs(p.obj.position.y - at.y);
      if (score < bestScore) {
        bestScore = score;
        best = p;
      }
    }
    return best;
  }

  private dismantle(): void {
    const g = this.g;
    const best = this.pieceAtGhost();
    if (!best) return g.hud.message('Nothing to dismantle there.');
    if (best === g.riding) return g.hud.message('Get off the sled first.');
    if (g.coop?.role === 'guest') return g.coop.requestDismantle(best);
    this.refundFor(best);
    g.base.remove(best);
    g.play('break');
    g.hud.message(`${PIECES[best.data.kind].name} dismantled. Materials refunded.`);
    this.afterRemoval([]);
    g.save();
  }

  private repair(): void {
    const g = this.g;
    const p = this.pieceAtGhost();
    if (!p) return g.hud.message('Nothing to repair there.');
    if (!g.base.nearFabricator(p.data.x, p.data.z) && !g.base.nearest(p.data.x, p.data.z, BUILD_STATION_RANGE, (b) => b.data.kind === 'fabricator')) {
      return g.hud.message('Repairs need a fabricator within 20 m of the piece.');
    }
    const max = g.base.maxHp(p);
    if (p.hp >= max) return g.hud.message(`${PIECES[p.data.kind].name} is undamaged.`);
    p.hp = max;
    g.play('craft');
    g.hud.message(`${PIECES[p.data.kind].name} repaired.`);
    g.save();
  }

  /**
   * After pieces are destroyed: whatever they held spills into a cache, and anything that lost its
   * support collapses (and spills too).
   */
  afterRemoval(destroyed: BuiltPiece[]): void {
    const g = this.g;
    const collapsed = g.base.settle();
    for (const p of [...destroyed, ...collapsed]) {
      if (p === g.riding) g.dismount();
      const inv = stateContents(p.state);
      if (Object.keys(inv).length === 0) continue;
      g.addCache({ id: Math.max(0, ...g.caches.map((c) => c.id)) + 1, x: p.data.x, z: p.data.z, inventory: inv, gear: [], equipped: {} });
    }
    if (collapsed.length) {
      g.play('break');
      g.hud.message(`${collapsed.length} unsupported piece${collapsed.length > 1 ? 's' : ''} collapsed.`);
    }
  }
}
