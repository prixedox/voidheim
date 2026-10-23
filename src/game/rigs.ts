// Rigged, animated glTF models (CC0, Quaternius — see public/models/CREDITS.md): instancing, sizing,
// tinting, and a small animator that picks clips by role (idle, move, attack, hit, death).
import * as THREE from 'three';
import { GLTFLoader, type GLTF } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { clone as cloneSkinned } from 'three/examples/jsm/utils/SkeletonUtils.js';

export const RIG_NAMES = [
  'astronaut', 'spider', 'wasp', 'deer', 'frog', 'bull', 'raptor', 'wolf', 'stegosaurus', 'trex', 'triceratops',
  'dragon', 'snake', 'apatosaurus', 'parasaurolophus',
] as const;
export type RigName = (typeof RIG_NAMES)[number];

export type Clip =
  | 'idle' | 'move' | 'run' | 'attack' | 'hit' | 'death' | 'roll'
  // The pilot's extra clips; creature rigs simply lack them.
  | 'idle_armed' | 'idle_gun' | 'run_back' | 'run_left' | 'run_right'
  | 'hit_2' | 'interact' | 'shoot' | 'punch_left' | 'punch_right' | 'kick';
export type LoopClip = 'idle' | 'move' | 'run' | 'idle_armed' | 'idle_gun' | 'run_back' | 'run_left' | 'run_right';
export type OneShotClip = 'attack' | 'hit' | 'death' | 'roll' | 'hit_2' | 'interact' | 'shoot' | 'punch_left' | 'punch_right' | 'kick';

/** Clip roles matched against each model's animation names, first match wins. */
const CLIP_PATTERNS: Record<Clip, RegExp[]> = {
  idle: [/(^|\|)idle$/i, /_idle$/i, /flying$/i, /idle/i],
  // Rigs without a walk (the frog) hop with their jump.
  move: [/(^|\|)walk$/i, /_walk$/i, /flying$/i, /walk/i, /run/i, /jump/i],
  run: [/(^|\|)run$/i, /_run$/i, /gallop$/i, /flying$/i, /run/i, /walk/i],
  attack: [/sword_slash/i, /_attack$/i, /attack_headbutt/i, /(^|\|)attack$/i, /bite/i, /attack/i, /punch/i],
  hit: [/hitrecieve$/i, /hit_?react/i, /hit/i],
  death: [/death/i],
  roll: [/roll/i],
  idle_armed: [/idle_sword$/i],
  idle_gun: [/(^|\|)idle_gun$/i],
  run_back: [/run_back$/i],
  run_left: [/run_left$/i],
  run_right: [/run_right$/i],
  hit_2: [/hitrecieve_2$/i],
  interact: [/interact$/i],
  shoot: [/(^|\|)gun_shoot$/i],
  punch_left: [/punch_left$/i],
  punch_right: [/punch_right$/i],
  kick: [/kick_right$/i],
};

/** Each loop falls back along its chain to a clip the rig has. */
const LOOP_CHAIN: Record<LoopClip, Clip[]> = {
  idle: ['idle'],
  move: ['move', 'idle'],
  run: ['run', 'move', 'idle'],
  idle_armed: ['idle_armed', 'idle'],
  idle_gun: ['idle_gun', 'idle'],
  run_back: ['run_back', 'move', 'idle'],
  run_left: ['run_left', 'move', 'idle'],
  run_right: ['run_right', 'move', 'idle'],
};

let templates: Map<RigName, GLTF> | null = null;

/** Static photoscanned props (CC0, Poly Haven), reduced in Blender. One mesh each. */
export const PROP_NAMES = ['moon_rock_01', 'moon_rock_03', 'moon_rock_05', 'namaqualand_boulder_02', 'namaqualand_boulder_04', 'fern_02', 'dead_quiver_trunk'] as const;
export type PropName = (typeof PROP_NAMES)[number];
const props = new Map<PropName, THREE.Mesh>();

export async function loadProps(onLoaded: () => void): Promise<void> {
  const loader = new GLTFLoader();
  await Promise.all(
    PROP_NAMES.map(async (name) => {
      const url = `${import.meta.env.BASE_URL}models/props/${name}.glb`;
      let gltf: GLTF;
      try {
        gltf = await loader.loadAsync(url);
      } catch (err) {
        throw new Error(`Model ${url} failed to load: ${(err as Error).message}`);
      }
      let mesh: THREE.Mesh | null = null;
      gltf.scene.traverse((o) => {
        if (o instanceof THREE.Mesh && !mesh) mesh = o;
      });
      if (!mesh) throw new Error(`Model ${url} has no mesh`);
      props.set(name, mesh);
      onLoaded();
    }),
  );
}

/** Multi-part Quaternius scenes placed once each (crash pod, generators, crates). */
export const SCENE_NAMES = ['escape_pod', 'lander', 'fuel_tank', 'crate', 'trader_ship'] as const;
export type SceneName = (typeof SCENE_NAMES)[number];
const scenes = new Map<SceneName, THREE.Group>();

export async function loadScenes(onLoaded: () => void): Promise<void> {
  const loader = new GLTFLoader();
  await Promise.all(
    SCENE_NAMES.map(async (name) => {
      const url = `${import.meta.env.BASE_URL}models/props/${name}.glb`;
      try {
        scenes.set(name, (await loader.loadAsync(url)).scene);
      } catch (err) {
        throw new Error(`Model ${url} failed to load: ${(err as Error).message}`);
      }
      onLoaded();
    }),
  );
}

/** A copy of a scene model, scaled so its largest extent is `size` metres, centred and standing on y = 0. */
export function sceneModel(name: SceneName, size: number): THREE.Group {
  const src = scenes.get(name);
  if (!src) throw new Error(`sceneModel(${name}) before loadScenes() finished`);
  const model = src.clone(true);
  model.traverse((o) => {
    if (!(o instanceof THREE.Mesh)) return;
    o.castShadow = true;
    o.receiveShadow = true;
    const m = o.material as THREE.MeshStandardMaterial;
    m.roughness = Math.max(m.roughness, 0.45);
  });
  model.updateMatrixWorld(true);
  const box = new THREE.Box3().setFromObject(model);
  const ext = box.getSize(new THREE.Vector3());
  const k = size / Math.max(ext.x, ext.y, ext.z);
  model.scale.multiplyScalar(k);
  model.position.set(-((box.min.x + box.max.x) / 2) * k, -box.min.y * k, -((box.min.z + box.max.z) / 2) * k);
  const root = new THREE.Group();
  root.add(model);
  return root;
}

/** A prop's geometry scaled so its largest extent is `size` metres, standing on y = 0, and its material. */
export function propPart(name: PropName, size: number): { geometry: THREE.BufferGeometry; material: THREE.Material } {
  const mesh = props.get(name);
  if (!mesh) throw new Error(`propPart(${name}) before loadProps() finished`);
  const geometry = mesh.geometry.clone();
  geometry.computeBoundingBox();
  const box = geometry.boundingBox as THREE.Box3;
  const ext = box.getSize(new THREE.Vector3());
  const k = size / Math.max(ext.x, ext.y, ext.z);
  geometry.translate(-(box.min.x + box.max.x) / 2, -box.min.y, -(box.min.z + box.max.z) / 2);
  geometry.scale(k, k, k);
  return { geometry, material: mesh.material as THREE.Material };
}

export async function loadRigs(onLoaded: () => void): Promise<void> {
  const loader = new GLTFLoader();
  const out = new Map<RigName, GLTF>();
  await Promise.all(
    RIG_NAMES.map(async (name) => {
      const url = `${import.meta.env.BASE_URL}models/${name}.glb`;
      try {
        out.set(name, await loader.loadAsync(url));
      } catch (err) {
        throw new Error(`Model ${url} failed to load: ${(err as Error).message}`);
      }
      onLoaded();
    }),
  );
  templates = out;
}

export interface RigOptions {
  /** The model's longest horizontal extent (or height for upright models) is scaled to this many metres. */
  size: number;
  /** Measure height instead of length (people). */
  upright?: boolean;
  /** Multiplies every material's colour. */
  tint?: THREE.Color;
  /** Adds a self-lit glow of this colour (eyes, crystals). */
  glow?: THREE.Color;
}

/** A fresh, independently animated copy of a rig, sized and tinted, standing on y = 0, facing +z. */
export function instantiateRig(name: RigName, opts: RigOptions): { root: THREE.Group; animator: Animator } {
  if (!templates) throw new Error('instantiateRig() before loadRigs() finished');
  const gltf = templates.get(name);
  if (!gltf) throw new Error(`No rig named ${name}`);
  const model = cloneSkinned(gltf.scene) as THREE.Group;
  model.traverse((o) => {
    if (!(o instanceof THREE.Mesh)) return;
    o.castShadow = true;
    o.receiveShadow = true;
    // Skinned meshes animate outside their bind-pose bounds; culling them by those bounds makes limbs vanish.
    o.frustumCulled = false;
    const mats = (Array.isArray(o.material) ? o.material : [o.material]).map((m: THREE.Material) => {
      const c = (m as THREE.MeshStandardMaterial).clone();
      if (opts.tint) c.color.multiply(opts.tint);
      if (opts.glow) {
        c.emissive = opts.glow.clone();
        c.emissiveIntensity = 0.12;
      }
      c.roughness = Math.max(c.roughness, 0.55);
      return c;
    });
    o.material = Array.isArray(o.material) ? mats : mats[0];
  });
  // Normalise size from the bind pose.
  model.updateMatrixWorld(true);
  const box = new THREE.Box3().setFromObject(model);
  const ext = box.getSize(new THREE.Vector3());
  const k = opts.size / (opts.upright ? ext.y : Math.max(ext.x, ext.z));
  model.scale.multiplyScalar(k);
  model.position.set(-((box.min.x + box.max.x) / 2) * k, -box.min.y * k, -((box.min.z + box.max.z) / 2) * k);
  const root = new THREE.Group();
  root.add(model);
  return { root, animator: new Animator(model, gltf.animations) };
}

/** Plays one looping clip at a time with short cross-fades; one-shots (attack, hit, death) return to the loop. */
export class Animator {
  private readonly mixer: THREE.AnimationMixer;
  private readonly actions = new Map<Clip, THREE.AnimationAction>();
  private loop: Clip = 'idle';
  private current: THREE.AnimationAction | null = null;
  private oneShot = false;

  constructor(target: THREE.Object3D, clips: THREE.AnimationClip[]) {
    this.mixer = new THREE.AnimationMixer(target);
    for (const role of Object.keys(CLIP_PATTERNS) as Clip[]) {
      const clip = CLIP_PATTERNS[role].map((re) => clips.find((c) => re.test(c.name))).find((c) => c);
      if (clip) this.actions.set(role, this.mixer.clipAction(clip));
    }
    if (!this.actions.has('idle')) throw new Error(`Rig has no idle-like clip among: ${clips.map((c) => c.name).join(', ')}`);
    this.mixer.addEventListener('finished', () => {
      if (!this.oneShot || this.dead) return;
      this.oneShot = false;
      this.fadeTo(this.loop);
    });
    this.fadeTo('idle');
  }

  dead = false;

  has(clip: Clip): boolean {
    return this.actions.has(clip);
  }

  /** The looping clip to settle into. */
  setLoop(clip: LoopClip, speed = 1): void {
    const target = LOOP_CHAIN[clip].find((c) => this.actions.has(c)) as Clip;
    const action = this.actions.get(target);
    if (action) action.timeScale = speed;
    if (target === this.loop) return;
    this.loop = target;
    if (!this.oneShot) this.fadeTo(target);
  }

  /** Play a clip once over the loop. Death holds its last frame. */
  play(clip: OneShotClip, speed = 1): void {
    if (this.dead || !this.actions.has(clip)) return;
    this.oneShot = true;
    if (clip === 'death') this.dead = true;
    const action = this.fadeTo(clip);
    action.setLoop(THREE.LoopOnce, 1);
    action.clampWhenFinished = true;
    action.timeScale = speed;
  }

  update(dt: number): void {
    this.mixer.update(dt);
  }

  /** Back on its feet after a death (the player respawning). */
  revive(): void {
    this.dead = false;
    this.oneShot = false;
    this.fadeTo(this.loop);
  }

  private fadeTo(clip: Clip): THREE.AnimationAction {
    const next = this.actions.get(clip) as THREE.AnimationAction;
    if (next === this.current) {
      next.reset().play();
      return next;
    }
    next.reset();
    next.setLoop(THREE.LoopRepeat, Infinity);
    next.clampWhenFinished = false;
    next.play();
    if (this.current) next.crossFadeFrom(this.current, 0.18, false);
    this.current = next;
    return next;
  }
}
