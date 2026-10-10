// Shared surface textures (CC0, Poly Haven — see public/textures/CREDITS.md).
// Albedos are greyscale and centred near white so each material's colour (or the terrain's vertex colour) tints them.
import * as THREE from 'three';

const loader = new THREE.TextureLoader();

function load(file: string, colour: boolean, repeatX: number, repeatY: number): THREE.Texture {
  const url = `${import.meta.env.BASE_URL}textures/${file}`;
  const tex = loader.load(url, undefined, undefined, () => {
    throw new Error(`Texture ${url} failed to load; check public/textures/`);
  });
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(repeatX, repeatY);
  tex.anisotropy = 8;
  if (colour) tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

export interface Surface {
  map: THREE.Texture;
  normalMap: THREE.Texture;
}

function surface(slug: string, repeatX: number, repeatY = repeatX): Surface {
  return { map: load(`${slug}_albedo.jpg`, true, repeatX, repeatY), normalMap: load(`${slug}_normal.jpg`, false, repeatX, repeatY) };
}

/** Terrain UVs span the whole 480 m world: 60 repeats gives an 8 m tile, 40 a 12 m one. */
export const GROUND = surface('ground_grey', 60);
export const WASTES_GROUND = surface('cracked_red_ground', 40);
export const ROCK = surface('rock_boulder_dry', 1);
export const FLOOR_PLATE = surface('metal_plate', 1);
export const PANEL = surface('factory_wall', 1);
/** Capsule UVs wrap the circumference on u and run nose to tail on v. */
export const HULL = surface('factory_wall', 4, 2);
export const SUIT = surface('hessian_230', 1);
export const STALK = surface('bark_platanus', 1, 3);
export const HIDE = surface('fabric_leather_02', 2);
