// Shared surface textures, painted in code from the printed-look patterns (see docs/art-direction.md).
// Albedos are near-white "paper" with dark ink, so each material's palette colour tints them.
import * as THREE from 'three';
import { contours, corrosion, crackedCrust, facets, hatch, plates, quilt, rings, ripples, scales, spores, tread, type Pattern } from './patterns';

export interface Surface {
  map: THREE.Texture;
  normalMap: THREE.Texture;
}

/** How far a full ink stroke darkens the paper; the rest is left to the tint and toon shading. */
const INK_DEPTH = 0.55;
const BUMP = 3;

function dataTexture(data: Uint8Array<ArrayBuffer>, size: number, repeatX: number, repeatY: number, colour: boolean): THREE.DataTexture {
  const tex = new THREE.DataTexture(data, size, size, THREE.RGBAFormat);
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(repeatX, repeatY);
  tex.magFilter = THREE.LinearFilter;
  tex.minFilter = THREE.LinearMipmapLinearFilter;
  tex.generateMipmaps = true;
  tex.anisotropy = 8;
  if (colour) tex.colorSpace = THREE.SRGBColorSpace;
  tex.needsUpdate = true;
  return tex;
}

function paint(pattern: Pattern, size: number, repeatX: number, repeatY = repeatX): Surface {
  const h = new Float32Array(size * size);
  const albedo = new Uint8Array(size * size * 4);
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const s = pattern(x / size, y / size);
      const i = y * size + x;
      h[i] = s.h;
      const v = Math.round(255 * (1 - INK_DEPTH * Math.min(1, Math.max(0, s.ink))));
      albedo.set([v, v, v, 255], i * 4);
    }
  }
  const normal = new Uint8Array(size * size * 4);
  const at = (x: number, y: number) => h[((y + size) % size) * size + ((x + size) % size)];
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const dx = (at(x - 1, y) - at(x + 1, y)) * BUMP;
      const dy = (at(x, y - 1) - at(x, y + 1)) * BUMP;
      const len = Math.hypot(dx, dy, 1);
      normal.set([((dx / len) * 0.5 + 0.5) * 255, ((-dy / len) * 0.5 + 0.5) * 255, ((1 / len) * 0.5 + 0.5) * 255, 255], (y * size + x) * 4);
    }
  }
  return { map: dataTexture(albedo, size, repeatX, repeatY, true), normalMap: dataTexture(normal, size, repeatX, repeatY, false) };
}

/** Terrain UVs span the whole 920 m world: 115 repeats gives an 8 m tile. Biome maps share that UV. */
export const TERRAIN_REPEAT = 115;
export const GROUND = paint(contours, 256, TERRAIN_REPEAT);
export const FOREST_GROUND = paint(spores, 256, TERRAIN_REPEAT);
export const MUD = paint(ripples, 256, TERRAIN_REPEAT);
export const SNOW = paint(facets, 256, TERRAIN_REPEAT);
export const WASTES_GROUND = paint(crackedCrust, 256, TERRAIN_REPEAT);
export const ROCK = paint(hatch, 128, 1);
export const FLOOR_PLATE = paint(tread, 128, 1);
export const PANEL = paint(plates, 128, 1);
export const RUST = paint(corrosion, 128, 1);
/** Capsule UVs wrap the circumference on u and run nose to tail on v. */
export const HULL = paint(plates, 128, 4, 2);
export const SUIT = paint(quilt, 128, 1);
export const STALK = paint(rings, 128, 1, 3);
export const HIDE = paint(scales, 128, 2);

/** Three hard light bands: the toon look. Nearest filtering keeps the steps crisp. */
export const TOON_STEPS = (() => {
  const tex = new THREE.DataTexture(new Uint8Array([90, 170, 255]), 3, 1, THREE.RedFormat);
  tex.minFilter = tex.magFilter = THREE.NearestFilter;
  tex.generateMipmaps = false;
  tex.needsUpdate = true;
  return tex;
})();
