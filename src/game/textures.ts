// Shared surface textures (CC0, Poly Haven — see public/textures/CREDITS.md).
// Albedos are pre-desaturated so each material's colour (or the terrain's vertex colour) tints them.
import * as THREE from 'three';

const loader = new THREE.TextureLoader();

function load(file: string, colour: boolean, repeat: number): THREE.Texture {
  const url = `${import.meta.env.BASE_URL}textures/${file}`;
  const tex = loader.load(url, undefined, undefined, () => {
    throw new Error(`Texture ${url} failed to load; check public/textures/`);
  });
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(repeat, repeat);
  tex.anisotropy = 8;
  if (colour) tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

export interface Surface {
  map: THREE.Texture;
  normalMap: THREE.Texture;
}

function surface(slug: string, repeat: number): Surface {
  return { map: load(`${slug}_albedo.jpg`, true, repeat), normalMap: load(`${slug}_normal.jpg`, false, repeat) };
}

/** Terrain UVs span the whole 480 m world: 60 repeats gives an 8 m tile. */
export const GROUND = surface('ground_grey', 60);
export const ROCK = surface('rock_boulder_dry', 1);
export const METAL = surface('metal_plate', 1);
