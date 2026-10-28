// Props and set pieces generated in code instead of loaded from model files: rocks and boulders displaced from a
// sphere by noise, a fern of arching fronds, and the craft of the crash site (escape pod, lander, fuel tank, crate,
// the salvager's ship) built from primitives over our generated surfaces. Same calls as the old model loaders:
// `propPart` gives a geometry and material, `sceneModel` a group, each scaled to a size.
import * as THREE from 'three';
import { mulberry32 } from '../sim/rng';
import { PANEL, ROCK, RUST, STEEL, FLOOR_PLATE, type Surface } from './textures';
import { P } from './palette';

export const PROP_NAMES = ['moon_rock_01', 'moon_rock_03', 'moon_rock_05', 'namaqualand_boulder_02', 'namaqualand_boulder_04', 'fern_02'] as const;
export type PropName = (typeof PROP_NAMES)[number];
export const SCENE_NAMES = ['escape_pod', 'lander', 'fuel_tank', 'crate', 'trader_ship'] as const;
export type SceneName = (typeof SCENE_NAMES)[number];

// ---------- rocks ----------

/** Smooth 3D value noise from a seed, roughly -1..1, for displacing rock surfaces. */
function noise3(seed: number): (x: number, y: number, z: number) => number {
  const rand = mulberry32(seed);
  const table = Float32Array.from({ length: 512 }, () => rand() * 2 - 1);
  const hash = (i: number, j: number, k: number) => table[(((i * 73856093) ^ (j * 19349663) ^ (k * 83492791)) >>> 0) % 512];
  const s = (t: number) => t * t * (3 - 2 * t);
  return (x, y, z) => {
    const i = Math.floor(x);
    const j = Math.floor(y);
    const k = Math.floor(z);
    const fx = s(x - i);
    const fy = s(y - j);
    const fz = s(z - k);
    const lerp = (a: number, b: number, t: number) => a + (b - a) * t;
    const x00 = lerp(hash(i, j, k), hash(i + 1, j, k), fx);
    const x10 = lerp(hash(i, j + 1, k), hash(i + 1, j + 1, k), fx);
    const x01 = lerp(hash(i, j, k + 1), hash(i + 1, j, k + 1), fx);
    const x11 = lerp(hash(i, j + 1, k + 1), hash(i + 1, j + 1, k + 1), fx);
    return lerp(lerp(x00, x10, fy), lerp(x01, x11, fy), fz);
  };
}

interface RockShape {
  seed: number;
  /** Width : height : depth before displacement. */
  stretch: [number, number, number];
  /** How lumpy, and how sharply faceted (higher = crisper planes). */
  lumps: number;
  facets: number;
}

const ROCKS: Record<Exclude<PropName, 'fern_02'>, RockShape> = {
  moon_rock_01: { seed: 11, stretch: [1, 0.55, 0.9], lumps: 0.25, facets: 0.3 },
  moon_rock_03: { seed: 23, stretch: [1.2, 0.75, 1], lumps: 0.3, facets: 0.45 },
  moon_rock_05: { seed: 37, stretch: [1, 0.9, 0.85], lumps: 0.35, facets: 0.6 },
  namaqualand_boulder_02: { seed: 41, stretch: [1.1, 0.8, 1], lumps: 0.2, facets: 0.2 },
  namaqualand_boulder_04: { seed: 53, stretch: [1.3, 0.85, 1.1], lumps: 0.28, facets: 0.35 },
};

/**
 * A rock: an icosphere pushed in and out by noise, its planes sharpened, its base flattened into the ground.
 * `detail` subdivides the icosphere: the same noise at a lower detail gives the same rock in fewer triangles.
 */
function rockGeometry(shape: RockShape, detail: number): THREE.BufferGeometry {
  const geo = new THREE.IcosahedronGeometry(1, detail);
  const n = noise3(shape.seed);
  const pos = geo.attributes.position as THREE.BufferAttribute;
  const v = new THREE.Vector3();
  for (let i = 0; i < pos.count; i++) {
    v.fromBufferAttribute(pos, i);
    const big = n(v.x * 1.3, v.y * 1.3, v.z * 1.3);
    const small = n(v.x * 4 + 9, v.y * 4, v.z * 4) * 0.35;
    // Faceting: quantise the displacement a little so the rock reads as split stone, not a potato.
    let d = big + small;
    d = d * (1 - shape.facets) + Math.round(d * 3) / 3 * shape.facets;
    v.multiplyScalar(1 + d * shape.lumps);
    v.set(v.x * shape.stretch[0], v.y * shape.stretch[1], v.z * shape.stretch[2]);
    // Sink the bottom flat, as rocks settle.
    if (v.y < -0.35) v.y = -0.35 + (v.y + 0.35) * 0.15;
    pos.setXYZ(i, v.x, v.y, v.z);
  }
  geo.computeVertexNormals();
  return geo;
}

// ---------- fern ----------

/** Arching fronds of paired leaflets around a crown; leaflets brighten toward the tips. */
function fernGeometry(): THREE.BufferGeometry {
  const rand = mulberry32(61);
  const positions: number[] = [];
  const colors: number[] = [];
  const base = new THREE.Color(0x1f5a4a);
  const tip = new THREE.Color(0x7ad8b0);
  const fronds = 9;
  for (let f = 0; f < fronds; f++) {
    const yaw = (f / fronds) * Math.PI * 2 + rand() * 0.4;
    const len = 0.8 + rand() * 0.35;
    const arch = 0.9 + rand() * 0.4;
    const steps = 10;
    for (let s = 0; s < steps; s++) {
      const t0 = s / steps;
      const t1 = (s + 1) / steps;
      // The frond's spine rises and arches over.
      const at = (t: number) => new THREE.Vector3(Math.cos(yaw) * t * len, Math.sin(t * Math.PI * 0.75) * 0.55 * arch, Math.sin(yaw) * t * len);
      const a = at(t0);
      const b = at(t1);
      const side = new THREE.Vector3(-Math.sin(yaw), 0, Math.cos(yaw));
      const leaf = 0.16 * (1 - t0 * 0.7);
      const c = base.clone().lerp(tip, t0);
      for (const dir of [-1, 1]) {
        const out = a.clone().addScaledVector(side, dir * leaf).add(new THREE.Vector3(0, -0.04, 0));
        positions.push(a.x, a.y, a.z, b.x, b.y, b.z, out.x, out.y, out.z);
        for (let k = 0; k < 3; k++) colors.push(c.r, c.g, c.b);
      }
    }
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geo.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
  geo.computeVertexNormals();
  return geo;
}

// ---------- materials ----------

const surfaceMat = (s: Surface, color = 0xffffff, extra: THREE.MeshStandardMaterialParameters = {}) =>
  new THREE.MeshStandardMaterial({ color, map: s.map, normalMap: s.normalMap, roughnessMap: s.roughnessMap, metalnessMap: s.metalnessMap, metalness: 1, roughness: 1, ...extra });
const mats = {
  rock: new THREE.MeshStandardMaterial({ color: 0xffffff, map: ROCK.map, normalMap: ROCK.normalMap, roughness: 0.9 }),
  fern: new THREE.MeshStandardMaterial({ vertexColors: true, side: THREE.DoubleSide, roughness: 0.7, emissive: P.mint, emissiveIntensity: 0.08 }),
  hull: surfaceMat(PANEL, 0xd8dde2),
  darkHull: surfaceMat(STEEL, 0x4a5058),
  trim: surfaceMat(STEEL, 0xd8a040),
  rust: surfaceMat(RUST),
  deck: surfaceMat(FLOOR_PLATE),
  glass: new THREE.MeshStandardMaterial({ color: 0x9ad8ff, roughness: 0.05, metalness: 0, transparent: true, opacity: 0.55 }),
  light: new THREE.MeshStandardMaterial({ color: P.mint, emissive: P.mint, emissiveIntensity: 2 }),
  warn: new THREE.MeshStandardMaterial({ color: P.signal, emissive: P.signal, emissiveIntensity: 1.6 }),
};

function part(geo: THREE.BufferGeometry, mat: THREE.Material, x = 0, y = 0, z = 0, rx = 0, ry = 0, rz = 0): THREE.Mesh {
  const m = new THREE.Mesh(geo, mat);
  m.position.set(x, y, z);
  m.rotation.set(rx, ry, rz);
  m.castShadow = true;
  m.receiveShadow = true;
  return m;
}

// ---------- craft ----------

/** The escape pod: a capsule with a heat-scarred shell, a round hatch with a window, and fins at the tail. */
function escapePod(): THREE.Group {
  const g = new THREE.Group();
  g.add(part(new THREE.CapsuleGeometry(1, 2, 8, 20), mats.hull, 0, 2, 0));
  g.add(part(new THREE.CylinderGeometry(1.05, 1.05, 0.5, 20), mats.darkHull, 0, 1.1, 0));
  g.add(part(new THREE.CylinderGeometry(0.55, 0.55, 0.12, 16), mats.trim, 0, 2.3, 0.95, Math.PI / 2));
  g.add(part(new THREE.SphereGeometry(0.42, 16, 10, 0, Math.PI * 2, 0, Math.PI / 2), mats.glass, 0, 2.3, 1.0, Math.PI / 2));
  for (let i = 0; i < 4; i++) {
    const a = (i / 4) * Math.PI * 2;
    g.add(part(new THREE.BoxGeometry(0.08, 0.9, 0.7), mats.darkHull, Math.cos(a) * 1.05, 0.55, Math.sin(a) * 1.05, 0, -a, 0));
  }
  g.add(part(new THREE.TorusGeometry(1.02, 0.05, 6, 24), mats.light, 0, 3.0, 0, Math.PI / 2));
  return g;
}

/** The pod's beacon light blinks while it waits to be found. */
export function blinkPodLight(time: number): void {
  mats.light.emissiveIntensity = 1.2 + 1.4 * Math.max(0, Math.sin(time * 2.4)) ** 6;
}

/** A lander: a squat body on four splayed legs with pads, an engine bell beneath, and a lit cockpit band. */
function lander(): THREE.Group {
  const g = new THREE.Group();
  g.add(part(new THREE.CylinderGeometry(1.1, 1.4, 1.2, 8), mats.hull, 0, 1.7, 0));
  g.add(part(new THREE.CylinderGeometry(0.7, 1.1, 0.6, 8), mats.darkHull, 0, 2.6, 0));
  g.add(part(new THREE.CylinderGeometry(1.42, 1.42, 0.15, 8), mats.light, 0, 2.0, 0));
  g.add(part(new THREE.ConeGeometry(0.6, 0.8, 12, 1, true), mats.rust, 0, 0.85, 0));
  for (let i = 0; i < 4; i++) {
    const a = (i / 4) * Math.PI * 2 + Math.PI / 4;
    const leg = part(new THREE.CylinderGeometry(0.06, 0.08, 1.6, 6), mats.darkHull, Math.cos(a) * 1.4, 0.8, Math.sin(a) * 1.4);
    leg.rotation.set(Math.sin(a) * 0.45, 0, -Math.cos(a) * 0.45);
    g.add(leg, part(new THREE.CylinderGeometry(0.28, 0.32, 0.08, 10), mats.deck, Math.cos(a) * 1.75, 0.04, Math.sin(a) * 1.75));
  }
  return g;
}

/** A fuel tank: a long cylinder with domed ends, hoop bands and a hazard stripe. */
function fuelTank(): THREE.Group {
  const g = new THREE.Group();
  g.add(part(new THREE.CapsuleGeometry(0.7, 2.6, 8, 16), mats.hull, 0, 0.75, 0, 0, 0, Math.PI / 2));
  for (const x of [-1, 0, 1]) g.add(part(new THREE.TorusGeometry(0.72, 0.05, 6, 20), mats.darkHull, x, 0.75, 0, 0, Math.PI / 2));
  g.add(part(new THREE.CylinderGeometry(0.71, 0.71, 0.25, 20, 1, true), mats.warn, 0.5, 0.75, 0, 0, 0, Math.PI / 2));
  return g;
}

/** A supply crate: a ribbed steel box with corner caps. */
function crate(): THREE.Group {
  const g = new THREE.Group();
  g.add(part(new THREE.BoxGeometry(1, 0.8, 0.8), mats.darkHull, 0, 0.4, 0));
  for (const x of [-0.5, 0.5]) for (const z of [-0.4, 0.4]) g.add(part(new THREE.BoxGeometry(0.12, 0.84, 0.12), mats.trim, x, 0.42, z));
  for (const y of [0.25, 0.55]) g.add(part(new THREE.BoxGeometry(1.02, 0.06, 0.82), mats.hull, 0, y, 0));
  return g;
}

/** The salvager's ship: a long hull with a raised bridge, side engine pods, landing struts and running lights. */
function traderShip(): THREE.Group {
  const g = new THREE.Group();
  const hull = part(new THREE.CapsuleGeometry(1.4, 7, 8, 16), mats.hull, 0, 2.6, 0, Math.PI / 2);
  g.add(hull);
  g.add(part(new THREE.BoxGeometry(1.8, 1.2, 2.4), mats.darkHull, 0, 3.9, 2.2));
  g.add(part(new THREE.BoxGeometry(1.6, 0.5, 0.1), mats.glass, 0, 4.1, 3.42));
  for (const side of [-1, 1]) {
    g.add(part(new THREE.CylinderGeometry(0.6, 0.7, 3, 12), mats.rust, side * 2.1, 2.4, -2.2, Math.PI / 2));
    g.add(part(new THREE.CylinderGeometry(0.62, 0.62, 0.2, 12), mats.light, side * 2.1, 2.4, -3.75, Math.PI / 2));
    g.add(part(new THREE.BoxGeometry(1.2, 0.15, 2), mats.darkHull, side * 1.4, 2.4, -2.2));
    for (const z of [-2.5, 2]) g.add(part(new THREE.CylinderGeometry(0.08, 0.1, 1.6, 6), mats.darkHull, side * 1, 0.8, z));
  }
  g.add(part(new THREE.SphereGeometry(0.12, 8, 6), mats.warn, 0, 4.6, 2.2));
  return g;
}

const SCENES: Record<SceneName, () => THREE.Group> = { escape_pod: escapePod, lander, fuel_tank: fuelTank, crate, trader_ship: traderShip };

/** Scale `obj` so its largest extent is `size`, centred on x and z and standing on y = 0. */
function fit(obj: THREE.Object3D, size: number): THREE.Group {
  obj.updateMatrixWorld(true);
  const box = new THREE.Box3().setFromObject(obj);
  const ext = box.getSize(new THREE.Vector3());
  const k = size / Math.max(ext.x, ext.y, ext.z);
  obj.scale.multiplyScalar(k);
  obj.position.set(-((box.min.x + box.max.x) / 2) * k, -box.min.y * k, -((box.min.z + box.max.z) / 2) * k);
  const root = new THREE.Group();
  root.add(obj);
  return root;
}

/** A set piece, scaled so its largest extent is `size` metres, centred and standing on y = 0. */
export function sceneModel(name: SceneName, size: number): THREE.Group {
  return fit(SCENES[name](), size);
}

/**
 * A prop's geometry scaled so its largest extent is `size` metres, standing on y = 0, and its material. Rocks
 * take a `detail` (icosphere subdivisions, 4 = 500 triangles); the fern has one form.
 */
export function propPart(name: PropName, size: number, detail = 4): { geometry: THREE.BufferGeometry; material: THREE.Material } {
  const geometry = name === 'fern_02' ? fernGeometry() : rockGeometry(ROCKS[name], detail);
  geometry.computeBoundingBox();
  const box = geometry.boundingBox as THREE.Box3;
  const ext = box.getSize(new THREE.Vector3());
  const k = size / Math.max(ext.x, ext.y, ext.z);
  geometry.translate(-(box.min.x + box.max.x) / 2, -box.min.y, -(box.min.z + box.max.z) / 2);
  geometry.scale(k, k, k);
  return { geometry, material: name === 'fern_02' ? mats.fern : mats.rock };
}
