// Full-screen map (M) and the compass strip. Reads state, draws to canvas/DOM.
import { EXPLORE_CELL, EXPLORE_SIZE } from '../sim/explore';
import { ACID_LEVEL, GRID_HALF, type Biome } from '../sim/terrain';
import { css, P, rgb, signals } from '../game/palette';
import { heldShare, type HeldArea } from '../sim/reclaim';

export interface Marker {
  x: number;
  z: number;
  color: string;
  label: string;
}

const MAP_PX = 480;
const BIOME_RGB: Record<Biome, [number, number, number]> = {
  plains: rgb(P.sage), forest: rgb(P.violet), marsh: rgb(P.teal), frost: rgb(P.ice), wastes: rgb(P.ochre), edge: rgb(P.plum),
};
/** Height bands of the printed map, in metres. */
const MAP_BAND = 6;
const TERRAIN_RES = 240;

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
  private readonly terrain: HTMLCanvasElement;
  /** Unexplored ground as a small image, one pixel per explore cell across the map, redrawn on each draw. */
  private readonly fog: HTMLCanvasElement;
  private readonly fogCells: number;

  /** Click on the map: left adds a pin, right removes the nearest. World coordinates. */
  onPin: ((x: number, z: number, remove: boolean) => void) | null = null;

  /** `half`: half the side of the square the map shows, in metres (a little more than the world's radius). */
  constructor(
    private readonly half: number,
    private readonly radius: number,
    height: (x: number, z: number) => number,
    biome: (x: number, z: number) => Biome,
  ) {
    this.fogCells = Math.ceil((half * 2) / EXPLORE_CELL);
    this.fog = document.createElement('canvas');
    this.fog.width = this.fog.height = this.fogCells;
    this.canvas.width = this.canvas.height = MAP_PX;
    this.terrain = document.createElement('canvas');
    this.terrain.width = this.terrain.height = TERRAIN_RES;
    const ctx = this.terrain.getContext('2d');
    if (!ctx) throw new Error('2D canvas context unavailable; cannot draw the map');
    const img = ctx.createImageData(TERRAIN_RES, TERRAIN_RES);
    const scale = (half * 2) / TERRAIN_RES;
    for (let j = 0; j < TERRAIN_RES; j++) {
      for (let i = 0; i < TERRAIN_RES; i++) {
        const x = (i + 0.5) * scale - half;
        const z = (j + 0.5) * scale - half;
        const h = height(x, z);
        // Posterised into height bands, with every band edge inked as a contour line.
        const band = Math.floor(h / MAP_BAND);
        const contour = Math.floor(height(x + scale, z) / MAP_BAND) !== band || Math.floor(height(x, z + scale) / MAP_BAND) !== band;
        const shade = contour ? 0.45 : 0.7 + Math.max(-0.2, Math.min(0.3, band * 0.06));
        const b0 = biome(x, z);
        const [r, g, b] = b0 === 'marsh' && h < ACID_LEVEL ? rgb(P.acid) : BIOME_RGB[b0];
        const k = (j * TERRAIN_RES + i) * 4;
        img.data.set([r * shade, g * shade, b * shade, 255], k);
      }
    }
    ctx.putImageData(img, 0, 0);
    const toWorld = (e: MouseEvent) => {
      const rect = this.canvas.getBoundingClientRect();
      return {
        x: ((e.clientX - rect.left) / rect.width) * this.half * 2 - this.half,
        z: ((e.clientY - rect.top) / rect.height) * this.half * 2 - this.half,
      };
    };
    this.canvas.addEventListener('click', (e) => {
      const w = toWorld(e);
      this.onPin?.(w.x, w.z, false);
    });
    this.canvas.addEventListener('contextmenu', (e) => {
      e.preventDefault();
      const w = toWorld(e);
      this.onPin?.(w.x, w.z, true);
    });
  }

  get open(): boolean {
    return !this.panel.hidden;
  }

  toggle(): void {
    this.panel.hidden = !this.panel.hidden;
  }

  draw(explored: Uint8Array, markers: Marker[], held: HeldArea[], player: { x: number; z: number; facing: number }): void {
    if (!this.open) return;
    const ctx = this.canvas.getContext('2d');
    if (!ctx) throw new Error('2D canvas context unavailable; cannot draw the map');
    const px = (v: number) => ((v + this.half) / (this.half * 2)) * MAP_PX;
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(this.terrain, 0, 0, MAP_PX, MAP_PX);
    this.drawFog(explored);
    ctx.drawImage(this.fog, 0, 0, MAP_PX, MAP_PX);
    ctx.fillStyle = signals.heldMap;
    for (const a of held) {
      ctx.beginPath();
      ctx.arc(px(a.x), px(a.z), (a.r / (this.half * 2)) * MAP_PX, 0, Math.PI * 2);
      ctx.fill();
    }
    const title = `Survey Map — ${(heldShare(held, this.radius) * 100).toFixed(1)} % of the moon held`;
    if (this.title.textContent !== title) this.title.textContent = title;
    ctx.font = '11px ui-monospace, monospace';
    for (const m of markers) {
      ctx.fillStyle = m.color;
      ctx.beginPath();
      ctx.arc(px(m.x), px(m.z), 5, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillText(m.label, px(m.x) + 8, px(m.z) + 4);
    }
    const x = px(player.x);
    const z = px(player.z);
    ctx.save();
    ctx.translate(x, z);
    // Map: +x right, +z down. facing is the angle from +z toward +x.
    ctx.rotate(-player.facing);
    ctx.fillStyle = css(P.cream);
    ctx.beginPath();
    ctx.moveTo(0, 9);
    ctx.lineTo(-5, -5);
    ctx.lineTo(5, -5);
    ctx.fill();
    ctx.restore();
  }

  /** Unexplored cells inked night-dark, explored ones clear; the explore grid spans GRID_HALF, the map `half`. */
  private drawFog(explored: Uint8Array): void {
    const ctx = this.fog.getContext('2d');
    if (!ctx) throw new Error('2D canvas context unavailable; cannot draw the map');
    const n = this.fogCells;
    const img = ctx.createImageData(n, n);
    const [r, g, b] = rgb(P.night);
    const offset = Math.round((GRID_HALF - this.half) / EXPLORE_CELL);
    for (let j = 0; j < n; j++) {
      for (let i = 0; i < n; i++) {
        const gi = i + offset;
        const gj = j + offset;
        const seen = gi >= 0 && gj >= 0 && gi < EXPLORE_SIZE && gj < EXPLORE_SIZE && explored[gj * EXPLORE_SIZE + gi] === 1;
        if (!seen) img.data.set([r, g, b, 255], (j * n + i) * 4);
      }
    }
    ctx.putImageData(img, 0, 0);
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
