// Assets loaded once before a world starts: terrain texture arrays, prop textures and rigged models.
// After `loadAssets` resolves, `assets()` hands them out synchronously.
import * as THREE from 'three';
import { propTexturesLoaded } from './textures';
import { buildSurface, TERRAIN_RECIPES, type SurfacePixels } from './surfacegen';
import { loadProps, loadRigs, loadScenes, PROP_NAMES, RIG_NAMES, SCENE_NAMES } from './rigs';

/** Terrain layers in array order (plains, forest, marsh, frost, wastes, cliffs, paved); see surfacegen.ts. */
const TERRAIN_SIZE = 512;

export interface TerrainArrays {
  albedo: THREE.DataArrayTexture;
  normal: THREE.DataArrayTexture;
  /** R ambient occlusion, G roughness, B metalness. */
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

/** One texture array holding a pixel set of every terrain layer. */
function textureArray(layers: Uint8Array<ArrayBuffer>[], colour: boolean): THREE.DataArrayTexture {
  const size = TERRAIN_SIZE * TERRAIN_SIZE * 4;
  const data = new Uint8Array(size * layers.length);
  layers.forEach((l, i) => data.set(l, i * size));
  const tex = new THREE.DataArrayTexture(data, TERRAIN_SIZE, TERRAIN_SIZE, layers.length);
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.magFilter = THREE.LinearFilter;
  tex.minFilter = THREE.LinearMipmapLinearFilter;
  tex.generateMipmaps = true;
  tex.anisotropy = 8;
  if (colour) tex.colorSpace = THREE.SRGBColorSpace;
  tex.needsUpdate = true;
  return tex;
}

/** Generate the terrain layers, yielding between them so the loading bar moves. */
async function terrainArrays(tick: () => void): Promise<TerrainArrays> {
  const layers: SurfacePixels[] = [];
  for (const recipe of TERRAIN_RECIPES) {
    layers.push(buildSurface(recipe(), TERRAIN_SIZE));
    tick();
    await new Promise((r) => setTimeout(r, 0));
  }
  return {
    albedo: textureArray(layers.map((l) => l.albedo), true),
    normal: textureArray(layers.map((l) => l.normal), false),
    arm: textureArray(layers.map((l) => l.arm), false),
  };
}

/** Load everything; `progress` gets 0..1. */
export async function loadAssets(progress: (f: number) => void): Promise<Assets> {
  if (loaded) return loaded;
  const total = TERRAIN_RECIPES.length + RIG_NAMES.length + PROP_NAMES.length + SCENE_NAMES.length;
  let done = 0;
  const tick = () => progress(++done / total);
  const [terrain] = await Promise.all([
    terrainArrays(tick),
    propTexturesLoaded(),
    loadRigs(tick),
    loadProps(tick),
    loadScenes(tick),
  ]);
  loaded = { terrain };
  return loaded;
}
