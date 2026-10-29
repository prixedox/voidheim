// Full-screen map (M) and the compass strip. Reads state, draws to canvas/DOM.
import { EXPLORE_CELL, EXPLORE_SIZE } from '../sim/explore';
import { GRID_HALF, type Biome } from '../sim/terrain';
import { mapPixels } from './mapsample';
import { css, P, rgb, signals } from '../game/palette';
import { heldShare, type HeldArea } from '../sim/reclaim';

export interface Marker {
  x: number;
  z: number;
  color: string;
  label: string;
}

const MAP_PX = 480;
/** The whole world's coarse image, drawn at load; zoomed-in detail comes in tiles. */
const BASE_RES = 240;
/** Pixels per side of a detail tile. */
const TILE_PX = 128;
/** Deepest detail level: tiles 1/32 of the map wide. */
const MAX_LEVEL = 5;
/** Narrowest view, in metres across. */
const MIN_SPAN = 120;

/** A round length (1, 2 or 5 times a power of ten) no longer than `max` metres, for the scale bar. */
function niceLength(max: number): number {
  const p = 10 ** Math.floor(Math.log10(max));
  return [5, 2, 1].map((k) => k * p).find((v) => v <= max) ?? p;
}

function el<T extends HTMLElement>(id: string): T {
  const node = document.getElementById(id);
  if (!node) throw new Error(`Map element #${id} missing from index.html`);
  return node as T;
}

export class MapView {
  private readonly panel = el('map');
  private readonly canvas = el<HTMLCanvasElement>('map-canvas');
  private readonly title = el('map-title');
  private readonly compass = el('compass');
  private readonly base: HTMLCanvasElement;
  /** Unexplored ground as a small image (one pixel per explore cell in view), redrawn each draw. */
  private readonly fog = document.createElement('canvas');
  /** Detail tiles by level and position; null while one is being drawn. */
  private readonly tiles = new Map<string, HTMLCanvasElement | null>();
  private readonly worker = new Worker(new URL('./map.worker.ts', import.meta.url), { type: 'module' });
  private readonly jobs = new Map<number, string>();
  private nextJob = 0;
  /** The view: its centre and how many metres it spans. */
  private cx = 0;
  private cz = 0;
  private span: number;

  /** Click on the map: left adds a pin, right removes the nearest. World coordinates. */
  onPin: ((x: number, z: number, remove: boolean) => void) | null = null;

  /** `half`: half the side of the square the map covers, in metres (a little more than the world's radius). */
  constructor(
    private readonly seed: number,
    private readonly half: number,
    private readonly radius: number,
    height: (x: number, z: number) => number,
    biome: (x: number, z: number) => Biome,
  ) {
    this.span = half * 2;
    this.canvas.width = this.canvas.height = MAP_PX;
    this.base = this.image(mapPixels(height, biome, -half, -half, half * 2, BASE_RES), BASE_RES);
    this.worker.onmessage = (e: MessageEvent<{ id: number; pixels: Uint8ClampedArray<ArrayBuffer> }>) => {
      const key = this.jobs.get(e.data.id);
      if (key === undefined) throw new Error(`Map worker answered job ${e.data.id}, which was never asked for`);
      this.jobs.delete(e.data.id);
      this.tiles.set(key, this.image(e.data.pixels, TILE_PX));
    };
    this.worker.onerror = (e) => {
      throw new Error(`Map worker failed: ${e.message}`);
    };
    this.bindInput();
  }

  private image(pixels: Uint8ClampedArray<ArrayBuffer>, px: number): HTMLCanvasElement {
    const c = document.createElement('canvas');
    c.width = c.height = px;
    const ctx = c.getContext('2d');
    if (!ctx) throw new Error('2D canvas context unavailable; cannot draw the map');
    ctx.putImageData(new ImageData(pixels, px, px), 0, 0);
    return c;
  }

  /** Map pixels (on the 480 px canvas) to world metres and back, for the current view. */
  private toWorld(mx: number, my: number): { x: number; z: number } {
    return { x: this.cx - this.span / 2 + (mx / MAP_PX) * this.span, z: this.cz - this.span / 2 + (my / MAP_PX) * this.span };
  }

  private toMap(x: number, z: number): { x: number; y: number } {
    return { x: ((x - (this.cx - this.span / 2)) / this.span) * MAP_PX, y: ((z - (this.cz - this.span / 2)) / this.span) * MAP_PX };
  }

  /** Keep the view on the world. */
  private clampView(): void {
    this.span = Math.max(MIN_SPAN, Math.min(this.half * 2, this.span));
    const room = this.half - this.span / 2;
    this.cx = Math.max(-room, Math.min(room, this.cx));
    this.cz = Math.max(-room, Math.min(room, this.cz));
  }

  private bindInput(): void {
    const local = (e: MouseEvent) => {
      const rect = this.canvas.getBoundingClientRect();
      return { mx: ((e.clientX - rect.left) / rect.width) * MAP_PX, my: ((e.clientY - rect.top) / rect.height) * MAP_PX, scale: MAP_PX / rect.width };
    };
    // Wheel: zoom about the point under the cursor.
    this.canvas.addEventListener('wheel', (e) => {
      e.preventDefault();
      const { mx, my } = local(e);
      const before = this.toWorld(mx, my);
      this.span *= e.deltaY > 0 ? 1.25 : 0.8;
      this.clampView();
      const after = this.toWorld(mx, my);
      this.cx += before.x - after.x;
      this.cz += before.z - after.z;
      this.clampView();
    }, { passive: false });
    // Drag pans; a press that barely moves is a click, which pins.
    let drag: { x: number; y: number; moved: boolean } | null = null;
    this.canvas.addEventListener('mousedown', (e) => {
      if (e.button === 0) drag = { x: e.clientX, y: e.clientY, moved: false };
    });
    addEventListener('mousemove', (e) => {
      if (!drag) return;
      const dx = e.clientX - drag.x;
      const dy = e.clientY - drag.y;
      if (!drag.moved && Math.hypot(dx, dy) < 4) return;
      drag.moved = true;
      const { scale } = local(e);
      this.cx -= (dx * scale * this.span) / MAP_PX;
      this.cz -= (dy * scale * this.span) / MAP_PX;
      drag.x = e.clientX;
      drag.y = e.clientY;
      this.clampView();
    });
    addEventListener('mouseup', (e) => {
      if (!drag) return;
      const clicked = !drag.moved && e.target === this.canvas;
      drag = null;
      if (!clicked) return;
      const { mx, my } = local(e);
      const w = this.toWorld(mx, my);
      this.onPin?.(w.x, w.z, false);
    });
    this.canvas.addEventListener('contextmenu', (e) => {
      e.preventDefault();
      const { mx, my } = local(e);
      const w = this.toWorld(mx, my);
      this.onPin?.(w.x, w.z, true);
    });
  }

  get open(): boolean {
    return !this.panel.hidden;
  }

  /** Opening the map centres it on you, at the zoom you left it. */
  toggle(at?: { x: number; z: number }): void {
    this.panel.hidden = !this.panel.hidden;
    if (!this.panel.hidden && at) {
      this.cx = at.x;
      this.cz = at.z;
      this.clampView();
    }
  }

  draw(explored: Uint8Array, markers: Marker[], held: HeldArea[], player: { x: number; z: number; facing: number }): void {
    if (!this.open) return;
    const ctx = this.canvas.getContext('2d');
    if (!ctx) throw new Error('2D canvas context unavailable; cannot draw the map');
    ctx.imageSmoothingEnabled = false;
    ctx.fillStyle = css(P.night);
    ctx.fillRect(0, 0, MAP_PX, MAP_PX);
    // The coarse whole-world image, then whatever detail tiles are ready on top.
    const o = this.toMap(-this.half, -this.half);
    const full = ((this.half * 2) / this.span) * MAP_PX;
    ctx.drawImage(this.base, o.x, o.y, full, full);
    this.drawTiles(ctx);
    this.drawFog(ctx, explored);
    ctx.fillStyle = signals.heldMap;
    for (const a of held) {
      const p = this.toMap(a.x, a.z);
      ctx.beginPath();
      ctx.arc(p.x, p.y, (a.r / this.span) * MAP_PX, 0, Math.PI * 2);
      ctx.fill();
    }
    const title = `Survey Map — ${(heldShare(held, this.radius) * 100).toFixed(1)} % of the moon held`;
    if (this.title.textContent !== title) this.title.textContent = title;
    ctx.font = '11px ui-monospace, monospace';
    for (const m of markers) {
      const p = this.toMap(m.x, m.z);
      if (p.x < -20 || p.y < -20 || p.x > MAP_PX + 20 || p.y > MAP_PX + 20) continue;
      ctx.fillStyle = m.color;
      ctx.beginPath();
      ctx.arc(p.x, p.y, 5, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillText(m.label, p.x + 8, p.y + 4);
    }
    const me = this.toMap(player.x, player.z);
    ctx.save();
    ctx.translate(me.x, me.y);
    // Map: +x right, +z down. facing is the angle from +z toward +x.
    ctx.rotate(-player.facing);
    ctx.fillStyle = css(P.cream);
    ctx.beginPath();
    ctx.moveTo(0, 9);
    ctx.lineTo(-5, -5);
    ctx.lineTo(5, -5);
    ctx.fill();
    ctx.restore();
    // Scale bar, so a wide world reads as wide.
    const metres = niceLength(this.span / 4);
    const bar = (metres / this.span) * MAP_PX;
    ctx.fillStyle = css(P.cream);
    ctx.fillRect(12, MAP_PX - 16, bar, 3);
    ctx.fillText(metres >= 1000 ? `${metres / 1000} km` : `${metres} m`, 12, MAP_PX - 22);
  }

  /** Detail tiles at the level where a tile is about its own size on screen; asks for the ones missing. */
  private drawTiles(ctx: CanvasRenderingContext2D): void {
    const level = Math.max(0, Math.min(MAX_LEVEL, Math.round(Math.log2(((this.half * 2) * MAP_PX) / (this.span * TILE_PX)))));
    if (level === 0) return;
    const tileSpan = (this.half * 2) / 2 ** level;
    const a = this.toWorld(0, 0);
    const b = this.toWorld(MAP_PX, MAP_PX);
    const i0 = Math.max(0, Math.floor((a.x + this.half) / tileSpan));
    const j0 = Math.max(0, Math.floor((a.z + this.half) / tileSpan));
    const i1 = Math.min(2 ** level - 1, Math.floor((b.x + this.half) / tileSpan));
    const j1 = Math.min(2 ** level - 1, Math.floor((b.z + this.half) / tileSpan));
    for (let j = j0; j <= j1; j++) {
      for (let i = i0; i <= i1; i++) {
        const key = `${level}:${i}:${j}`;
        const tile = this.tiles.get(key);
        const x0 = -this.half + i * tileSpan;
        const z0 = -this.half + j * tileSpan;
        if (tile === undefined) {
          this.tiles.set(key, null);
          const id = this.nextJob++;
          this.jobs.set(id, key);
          this.worker.postMessage({ id, seed: this.seed, x0, z0, span: tileSpan, px: TILE_PX });
        }
        if (!tile) continue;
        const p = this.toMap(x0, z0);
        const size = (tileSpan / this.span) * MAP_PX;
        ctx.drawImage(tile, p.x, p.y, size + 0.5, size + 0.5);
      }
    }
  }

  /** Unexplored cells inked night-dark over the view (the explore grid spans GRID_HALF). */
  private drawFog(ctx: CanvasRenderingContext2D, explored: Uint8Array): void {
    const a = this.toWorld(0, 0);
    const i0 = Math.max(0, Math.floor((a.x + GRID_HALF) / EXPLORE_CELL));
    const j0 = Math.max(0, Math.floor((a.z + GRID_HALF) / EXPLORE_CELL));
    const n = Math.min(EXPLORE_SIZE, Math.ceil(this.span / EXPLORE_CELL) + 2);
    if (this.fog.width !== n) this.fog.width = this.fog.height = n;
    const fctx = this.fog.getContext('2d');
    if (!fctx) throw new Error('2D canvas context unavailable; cannot draw the map');
    const img = fctx.createImageData(n, n);
    const [r, g, b] = rgb(P.night);
    for (let j = 0; j < n; j++) {
      for (let i = 0; i < n; i++) {
        const gi = i0 + i;
        const gj = j0 + j;
        const seen = gi < EXPLORE_SIZE && gj < EXPLORE_SIZE && explored[gj * EXPLORE_SIZE + gi] === 1;
        if (!seen) img.data.set([r, g, b, 255], (j * n + i) * 4);
      }
    }
    fctx.putImageData(img, 0, 0);
    const p = this.toMap(-GRID_HALF + i0 * EXPLORE_CELL, -GRID_HALF + j0 * EXPLORE_CELL);
    const size = ((n * EXPLORE_CELL) / this.span) * MAP_PX;
    // Soft edges: the fog is coarse, and stepped edges read as a fault in the map.
    ctx.imageSmoothingEnabled = true;
    ctx.drawImage(this.fog, p.x, p.y, size, size);
    ctx.imageSmoothingEnabled = false;
  }

  /** `yaw` is the camera heading: forward = (-sin yaw, -cos yaw). */
  drawCompass(yaw: number, from: { x: number; z: number }, markers: Marker[]): void {
    const heading = Math.atan2(-Math.sin(yaw), -Math.cos(yaw));
    const span = Math.PI / 2;
    const items: string[] = [];
    const put = (angle: number, html: string) => {
      const d = Math.atan2(Math.sin(angle - heading), Math.cos(angle - heading));
      if (Math.abs(d) > span) return;
      // Facing north (angle π), east has angle π/2 (d < 0) yet sits on your right: negate d for screen x.
      items.push(`<span style="left:${50 - (d / span) * 50}%">${html}</span>`);
    };
    // World north is -z.
    const dirs: [string, number][] = [['N', Math.atan2(0, -1)], ['E', Math.atan2(1, 0)], ['S', Math.atan2(0, 1)], ['W', Math.atan2(-1, 0)]];
    for (const [label, a] of dirs) put(a, `<b>${label}</b>`);
    for (const m of markers) {
      const dist = Math.hypot(m.x - from.x, m.z - from.z);
      put(Math.atan2(m.x - from.x, m.z - from.z), `<i style="color:${m.color}">◆</i><small>${Math.round(dist)}m</small>`);
    }
    this.compass.innerHTML = items.join('');
  }
}
