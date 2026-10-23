// Assets loaded once before a world starts: terrain texture arrays, prop textures and rigged models.
// After `loadAssets` resolves, `assets()` hands them out synchronously.
import * as THREE from 'three';
import { propTexturesLoaded } from './textures';
import { loadProps, loadRigs, loadScenes, PROP_NAMES, RIG_NAMES, SCENE_NAMES } from './rigs';

/** Terrain layers in array order. Indices are shared with the terrain shader (see world.ts). */
export const TERRAIN_LAYERS = [
  'aerial_grass_rock', // 0 plains
  'forest_leaves_04', // 1 forest
  'brown_mud_leaves_01', // 2 marsh
  'snow_02', // 3 frost
  'dry_ground_rocks', // 4 wastes
  'aerial_rocks_02', // 5 cliffs
  'grass_path_2', // 6 paved
] as const;
const TERRAIN_SIZE = 1024;

export interface TerrainArrays {
  albedo: THREE.DataArrayTexture;
  normal: THREE.DataArrayTexture;
  /** R ambient occlusion, G roughness, B metalness (Poly Haven "arm"). */
  arm: THREE.DataArrayTexture;
}

export interface Assets {
  terrain: TerrainArrays;
}

let loaded: Assets | null = null;

export function assets(): Assets {
  if (!loaded) throw new Error('assets() called before loadAssets() finished');
  return loaded;
}

async function pixels(url: string, size: number): Promise<Uint8ClampedArray> {
  const res = await fetch(url);
  if (!res.ok) throw new Error(`Asset ${url} failed to load (${res.status}); check public/textures/`);
  const bitmap = await createImageBitmap(await res.blob());
  if (bitmap.width !== size || bitmap.height !== size) throw new Error(`Asset ${url} is ${bitmap.width}×${bitmap.height}, expected ${size}×${size}`);
  const canvas = new OffscreenCanvas(size, size);
  const ctx = canvas.getContext('2d');
  if (!ctx) throw new Error('2D canvas unavailable; cannot decode textures');
  // Flip rows so the array matches three's flipY convention (and normal maps keep their green direction).
  ctx.translate(0, size);
  ctx.scale(1, -1);
  ctx.drawImage(bitmap, 0, 0);
  return ctx.getImageData(0, 0, size, size).data;
}

async function textureArray(suffix: string, colour: boolean, onLayer: () => void): Promise<THREE.DataArrayTexture> {
  const layer = TERRAIN_SIZE * TERRAIN_SIZE * 4;
  const data = new Uint8Array(layer * TERRAIN_LAYERS.length);
  await Promise.all(
    TERRAIN_LAYERS.map(async (slug, i) => {
      data.set(await pixels(`${import.meta.env.BASE_URL}textures/terrain/${slug}_${suffix}.jpg`, TERRAIN_SIZE), i * layer);
      onLayer();
    }),
  );
  const tex = new THREE.DataArrayTexture(data, TERRAIN_SIZE, TERRAIN_SIZE, TERRAIN_LAYERS.length);
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.magFilter = THREE.LinearFilter;
  tex.minFilter = THREE.LinearMipmapLinearFilter;
  tex.generateMipmaps = true;
  tex.anisotropy = 8;
  if (colour) tex.colorSpace = THREE.SRGBColorSpace;
  tex.needsUpdate = true;
  return tex;
}

/** Load everything; `progress` gets 0..1. */
export async function loadAssets(progress: (f: number) => void): Promise<Assets> {
  if (loaded) return loaded;
  const total = TERRAIN_LAYERS.length * 3 + RIG_NAMES.length + PROP_NAMES.length + SCENE_NAMES.length;
  let done = 0;
  const tick = () => progress(++done / total);
  const [albedo, normal, arm] = await Promise.all([
    textureArray('diff', true, tick),
    textureArray('nor', false, tick),
    textureArray('arm', false, tick),
    propTexturesLoaded(),
    loadRigs(tick),
    loadProps(tick),
    loadScenes(tick),
  ]);
  loaded = { terrain: { albedo, normal, arm } };
  return loaded;
}
