// Shared PBR surfaces for props and buildings, generated in code from recipes in surfacegen.ts.
// Terrain textures are separate texture arrays (assets.ts).
import * as THREE from 'three';
import { buildSurface, PROP_RECIPES } from './surfacegen';

export interface Surface {
  map: THREE.Texture;
  normalMap: THREE.Texture;
  /** "arm": R ambient occlusion, G roughness, B metalness. */
  aoMap: THREE.Texture;
  roughnessMap: THREE.Texture;
  metalnessMap: THREE.Texture;
}

const SIZE = 256;

function texture(data: Uint8Array<ArrayBuffer>, colour: boolean, repeatX: number, repeatY: number): THREE.DataTexture {
  const tex = new THREE.DataTexture(data, SIZE, SIZE, THREE.RGBAFormat);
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

function surface(recipe: keyof typeof PROP_RECIPES, repeatX: number, repeatY = repeatX): Surface {
  const px = buildSurface(PROP_RECIPES[recipe](), SIZE);
  const arm = texture(px.arm, false, repeatX, repeatY);
  return { map: texture(px.albedo, true, repeatX, repeatY), normalMap: texture(px.normal, false, repeatX, repeatY), aoMap: arm, roughnessMap: arm, metalnessMap: arm };
}

/** Terrain UVs span the whole 920 m world; the dummy maps that switch on terrain UVs repeat this often. */
export const TERRAIN_REPEAT = 115;
export const ROCK = surface('rock', 1);
export const FLOOR_PLATE = surface('floorPlate', 1);
export const PANEL = surface('panel', 1);
export const RUST = surface('rust', 1);
export const SHUTTER = surface('shutter', 1);
export const STALK = surface('stalk', 1, 3);
export const HIDE = surface('hide', 2);
export const PLANKS = surface('planks', 1);
export const SHINGLES = surface('shingles', 1);
export const STEEL = surface('steel', 1);


