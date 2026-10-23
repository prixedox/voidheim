// Shared PBR surfaces for props and buildings (CC0, Poly Haven — see public/textures/CREDITS.md).
// Terrain textures are separate texture arrays (assets.ts).
import * as THREE from 'three';

export interface Surface {
  map: THREE.Texture;
  normalMap: THREE.Texture;
  /** Poly Haven "arm": R ambient occlusion, G roughness, B metalness. */
  aoMap: THREE.Texture;
  roughnessMap: THREE.Texture;
  metalnessMap: THREE.Texture;
}

const loader = new THREE.TextureLoader();
const pending: Promise<void>[] = [];

function load(file: string, colour: boolean, repeatX: number, repeatY: number): THREE.Texture {
  const url = `${import.meta.env.BASE_URL}textures/props/${file}`;
  let tex!: THREE.Texture;
  pending.push(
    new Promise((resolve, reject) => {
      tex = loader.load(url, () => resolve(), undefined, () => reject(new Error(`Texture ${url} failed to load; check public/textures/props/`)));
    }),
  );
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(repeatX, repeatY);
  tex.anisotropy = 8;
  if (colour) tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function surface(slug: string, repeatX: number, repeatY = repeatX): Surface {
  const arm = load(`${slug}_arm.jpg`, false, repeatX, repeatY);
  return {
    map: load(`${slug}_diff.jpg`, true, repeatX, repeatY),
    normalMap: load(`${slug}_nor.jpg`, false, repeatX, repeatY),
    aoMap: arm,
    roughnessMap: arm,
    metalnessMap: arm,
  };
}

/** Terrain UVs span the whole 920 m world; the dummy maps that switch on terrain UVs repeat this often. */
export const TERRAIN_REPEAT = 115;
export const ROCK = surface('rock_boulder_dry', 1);
export const FLOOR_PLATE = surface('metal_plate', 1);
export const PANEL = surface('factory_wall', 1);
export const RUST = surface('rusty_metal_02', 1);
export const SHUTTER = surface('painted_metal_shutter', 1);
/** Capsule UVs wrap the circumference on u and run nose to tail on v. */
export const HULL = surface('painted_metal_shutter', 4, 2);
export const SUIT = surface('hessian_230', 1);
export const STALK = surface('bark_brown_02', 1, 3);
export const HIDE = surface('fabric_leather_02', 2);

/** Resolves once every prop texture has its image (clones made before that would never upload). */
export function propTexturesLoaded(): Promise<void> {
  return Promise.all(pending).then(() => undefined);
}
