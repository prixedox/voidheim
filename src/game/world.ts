// Scene, terrain, sky, day/night, resource nodes (chunked instancing), lairs and points of interest.
import * as THREE from 'three';
import { mergeStatic } from './merge';
import {
  ACID_LEVEL, biomeAt, FROST_LINE, inAcid, TERRAIN_SEGMENTS, terrainHeight, WORLD_HALF, WORLD_RADIUS, type Biome,
} from '../sim/terrain';
import { BOSS_IDS, lairPosition, type BossId } from '../sim/bosses';
import { mulberry32 } from '../sim/rng';
import type { Item } from '../sim/items';
import { generateNodes, NODE_DEFS, rollDrops, type NodeDef, type NodeKind } from '../sim/nodes';
import { generatePois, POI_CLEAR_RADIUS, POI_DUNGEON, VAULT_HALF, type Poi } from '../sim/poi';
import {
  DUNGEON_GRID, dungeonWalls, DUNGEONS, generateLayout, ROOM_SIZE, inPocket, pocketOrigin, salvageSpots, type DungeonKind, type Layout,
} from '../sim/dungeon';
import { TERRAIN_REPEAT } from './textures';
import { assets } from './assets';
import { blinkPodLight, sceneModel } from './props';
import type { AirState } from './atmosphere';
import { windUniforms } from './wind';
import { isHeld, type HeldArea } from '../sim/reclaim';
import { CHUNK_CELLS, CHUNKS, deltaAt, EDIT_STEP, EDIT_SUB, editedChunks, isEdited, NO_EDITS, vertexKey, type TerrainEdits } from '../sim/terraform';
import { BOSS_INK, P, SIGNALS, type Signals } from './palette';
import { Heavens } from './sky';
import { inStation } from './orbit';
import { Sky } from 'three/examples/jsm/objects/Sky.js';
import {
  makeAltar, makeBeam, makeCrashPod, makeCrate, makeEntrance, makeHatch, makeNest, makeRuinSlab, makeRuinWall, makeSpire, makeTent, makeTotem, makeVaultDoor,
  nodeParts, PIECE_PART, pulseGlows, type NodePart,
} from './models';

export const DAY_LENGTH = 360;
/** Saves index depleted nodes in an order that grouped them by kind and 160 m chunk; nodes keep that order. */
const SAVE_ORDER_CHUNK = 160;
const DUNGEON_SPAN = DUNGEON_GRID * ROOM_SIZE;
const LAIR_CLEAR = 16;

export interface ResourceNode {
  kind: NodeKind;
  def: NodeDef;
  x: number;
  z: number;
  y: number;
  size: number;
  rot: number;
  hp: number;
  /** World time at which a depleted node regrows; null while standing. */
  respawnAt: number | null;
  /** The instanced meshes drawing this node now (near or far set of its kind); empty while out of view. */
  meshes: THREE.InstancedMesh[];
  /** This node's instance index inside each of `meshes`; -1 while out of view. */
  index: number;
  parts: NodePart[];
  /** Biome colour for its tinted parts. */
  tint: THREE.Color;
}

/** Every node of one kind draws through two sets of instanced meshes: near ones cast shadows, far ones don't. */
interface NodeLayers {
  parts: NodePart[];
  near: THREE.InstancedMesh[];
  far: THREE.InstancedMesh[];
}

/** Oriented box collider (POI walls, doors). */
interface BoxCollider {
  x: number;
  z: number;
  hx: number;
  hz: number;
  rot: number;
  /** Doors can be opened, removing their collider. */
  enabled: boolean;
}

interface CircleCollider {
  x: number;
  z: number;
  r: number;
}

/** A dungeon behind a surface entrance; its interior lives in pocket space (see sim/dungeon.ts). */
export interface DungeonSite {
  poi: Poi;
  kind: DungeonKind;
  seed: number;
  layout: Layout;
  origin: { x: number; z: number };
  walls: BoxCollider[];
}

export interface PoiRuntime {
  poi: Poi;
  root: THREE.Group;
  crate: THREE.Object3D | null;
  door: THREE.Object3D | null;
  doorCollider: BoxCollider | null;
  /** Where you stand to go down into this POI's dungeon. */
  entrance: { x: number; z: number } | null;
  nestHp: number;
}

/** Gentle per-biome tints over the photoscanned rocks. */
const ROCK_TINT: Record<Biome, number> = {
  plains: 0xffffff, forest: 0xd9cff2, marsh: 0xccd9bf, frost: 0xf2f8ff, wastes: 0xffd9b3, edge: 0x888888,
};
const BIOME_INDEX: Record<Biome, number> = { plains: 0, forest: 1, marsh: 2, frost: 3, wastes: 4, edge: 4 };

export class World {
  readonly scene = new THREE.Scene();
  readonly nodes: ResourceNode[] = [];
  readonly lairs: Record<BossId, { x: number; z: number }>;
  readonly pois: PoiRuntime[] = [];
  readonly dungeons: DungeonSite[] = [];
  private readonly beacons: Record<BossId, THREE.Mesh>;
  private readonly sun: THREE.DirectionalLight;
  private readonly hemi: THREE.HemisphereLight;
  readonly heavens: Heavens;
  /** 0 at night (or underground, or in an eclipse) … 1 in full day, as the player sees it. */
  daylight = 1;
  /** Sunlight on the surface, wherever the player is: what solar panels get. */
  sunlight = 1;
  private readonly sky = new Sky();
  /** The same sky, small, alone in a scene: the source of image-based lighting and fog colour. */
  private readonly envScene = new THREE.Scene();
  private envTarget: THREE.WebGLRenderTarget | null = null;
  private readonly envCube = new THREE.WebGLCubeRenderTarget(64, { type: THREE.HalfFloatType });
  private readonly envCamera = new THREE.CubeCamera(0.1, 500, this.envCube);
  /** A fog probe read is on its way back from the GPU. */
  private fogReading = false;
  private pmrem: THREE.PMREMGenerator | null = null;
  private readonly fogProbe = new THREE.WebGLRenderTarget(8, 8, { type: THREE.FloatType });
  private readonly fogCamera = new THREE.PerspectiveCamera(60, 1, 0.1, 1000);
  private readonly sunDir = new THREE.Vector3(0, 1, 0);
  private inside = false;
  private readonly fog: THREE.Fog;
  /** Extra fog pull-in from weather, 0..1. */
  fogDensity = 0;
  /** Set pieces that turn on their own (relay crystals). */
  private readonly spinners: THREE.Object3D[] = [];
  /** When the atmosphere pass draws the air, the scene's own linear fog stays off outdoors. */
  atmosphereOn = false;
  /** The air for the atmosphere pass, as of the last update. */
  readonly air: AirState = {
    fog: new THREE.Color(), sun: new THREE.Color(), sunDir: new THREE.Vector3(0, 1, 0), sunlight: 1,
    density: 0.003, falloff: 0.035, shafts: 0, tint: new THREE.Color(1, 1, 1), saturation: 1, contrast: 1,
  };
  private readonly grid = new Map<number, ResourceNode[]>();
  private readonly depleted = new Set<ResourceNode>();
  private readonly shaking = new Map<ResourceNode, number>();
  private readonly hiddenMeshes: THREE.InstancedMesh[] = [];
  private readonly nodeLayers = new Map<NodeKind, NodeLayers>();
  /** Nodes in the instanced meshes now. */
  private drawnNodes: ResourceNode[] = [];
  /** Where the drawn set was chosen; it is chosen again once the focus moves further than NODE_RECULL. */
  private readonly culledAt = new THREE.Vector2(Infinity, Infinity);
  /** 0 out in the wild … 1 standing on held ground, eased: how much the air has cleared. */
  private clearing = 0;
  /** Told of every node taken (co-op hosts pass it on to guests). */
  onDeplete: ((index: number, respawnAt: number) => void) | null = null;
  /** Nodes further than this from the focus aren't drawn (metres). */
  viewDistance = 320;
  private resonating = false;
  private readonly boxes: BoxCollider[] = [];
  private readonly circles: CircleCollider[] = [];
  private readonly rand = mulberry32(Date.now() % 100000);
  private readonly tmp = new THREE.Matrix4();
  edits: TerrainEdits = NO_EDITS;
  private readonly terrainBase: TerrainBase;
  /** One texel per chunk: 255 where a patch replaces the base mesh. */
  private readonly patchMask = new THREE.DataTexture(new Uint8Array(CHUNKS * CHUNKS), CHUNKS, CHUNKS, THREE.RedFormat);
  private readonly patchMaterial: THREE.MeshStandardMaterial;
  /** The whole-world terrain's material (edited chunks draw with patchMaterial). */
  private readonly terrainMaterial: THREE.MeshStandardMaterial;
  private readonly patches = new Map<number, THREE.Mesh>();

  constructor(readonly seed: number) {
    this.lairs = Object.fromEntries(BOSS_IDS.map((b) => [b, lairPosition(seed, b)])) as Record<BossId, { x: number; z: number }>;
    this.fog = new THREE.Fog(0xb8c4d6, 60, 340);
    this.scene.fog = this.fog;
    // A clear, slightly violet atmosphere: more Rayleigh than Earth's and little haze.
    const u = this.sky.material.uniforms;
    u.turbidity.value = 2.5;
    u.rayleigh.value = 3;
    u.mieCoefficient.value = 0.004;
    u.mieDirectionalG.value = 0.82;
    // Preetham's noon sky is far brighter than the ground it lights and clips to white; scale it into range so
    // it keeps its colour. The environment lighting and fog are sampled from this same sky, so they follow.
    const m = this.sky.material;
    const end = 'gl_FragColor = vec4( retColor, 1.0 );';
    if (!m.fragmentShader.includes(end)) throw new Error('Sky shader changed: cannot apply the sky gain; update World');
    u.skyGain = { value: SKY_GAIN };
    m.fragmentShader = `uniform float skyGain;\n${m.fragmentShader.replace(end, 'gl_FragColor = vec4( retColor * skyGain, 1.0 );')}`;
    this.sky.scale.setScalar(2000);
    this.scene.add(this.sky);
    const envSky = new Sky();
    envSky.material = this.sky.material;
    envSky.scale.setScalar(100);
    this.envScene.add(envSky);

    // Sky light comes from the environment map; the hemisphere adds only a little ground bounce.
    this.hemi = new THREE.HemisphereLight(0xcfd8ff, 0x5a4a3a, 0.35);
    this.scene.add(this.hemi);
    this.sun = new THREE.DirectionalLight(0xfff1dc, 3);
    this.sun.castShadow = true;
    // Shadows keep a quarter of the light: bounce light fills them, and a dusk scene isn't half black.
    this.sun.shadow.intensity = 0.75;
    this.sun.shadow.mapSize.set(2048, 2048);
    const sc = this.sun.shadow.camera;
    sc.left = sc.bottom = -45;
    sc.right = sc.top = 45;
    sc.far = 260;
    this.scene.add(this.sun, this.sun.target);

    this.heavens = new Heavens(seed);
    this.scene.add(this.heavens.root);
    this.patchMask.needsUpdate = true;
    this.patchMaterial = terrainMaterial(this.patchMask, false);
    this.terrainMaterial = terrainMaterial(this.patchMask, true);
    this.terrainBase = this.sampleTerrain();
    this.scene.add(this.makeTerrain());
    this.scene.add(this.makeVoidWall());
    const pod = makeCrashPod();
    mergeStatic(pod);
    this.scene.add(pod);

    const beacons: Partial<Record<BossId, THREE.Mesh>> = {};
    for (const b of BOSS_IDS) {
      const altar = makeAltar(BOSS_INK[b]);
      const p = this.lairs[b];
      altar.root.position.set(p.x, this.height(p.x, p.z), p.z);
      mergeStatic(altar.root, new Set([altar.beam]));
      this.scene.add(altar.root);
      beacons[b] = altar.beam;
      altar.beam.visible = false;
      this.circles.push({ x: p.x, z: p.z, r: 1.3 });
    }
    this.beacons = beacons as Record<BossId, THREE.Mesh>;

    const pois = generatePois(seed, this.lairs);
    for (const poi of pois) {
      const kind = POI_DUNGEON[poi.kind];
      if (!kind) continue;
      const origin = pocketOrigin(this.dungeons.length);
      const layout = generateLayout(kind, seed * 31 + poi.id);
      const walls = dungeonWalls(layout, origin).map((w): BoxCollider => ({ ...w, rot: 0, enabled: true }));
      this.dungeons.push({ poi, kind, seed: seed * 31 + poi.id, layout, origin, walls });
    }
    for (const poi of pois) this.buildPoi(poi);
    this.spawnNodes(pois);
    // Relay crystals turn; collected once, since the world's set pieces never change.
    this.scene.traverse((o) => {
      if (o.name === PIECE_PART.spin) this.spinners.push(o);
    });
  }

  /** Ground height, including terrain edits. Dungeon floors are flat at zero. */
  height(x: number, z: number): number {
    if (inPocket(x)) return 0;
    return terrainHeight(this.seed, x, z) + deltaAt(this.edits, x, z);
  }

  /** A point within `margin` of a dungeon wall (camera clipping). */
  wallAt(x: number, z: number, margin: number): boolean {
    const site = this.siteAt(x, z);
    return !!site && site.walls.some((w) => Math.abs(x - w.x) < w.hx + margin && Math.abs(z - w.z) < w.hz + margin);
  }

  /** The dungeon whose interior contains this point, if any. */
  siteAt(x: number, z: number): DungeonSite | null {
    if (!inPocket(x)) return null;
    return this.dungeons.find((d) => x >= d.origin.x && z >= d.origin.z && x < d.origin.x + DUNGEON_SPAN && z < d.origin.z + DUNGEON_SPAN) ?? null;
  }

  /** Ground height as the world was generated, before any edits. */
  baseHeight(x: number, z: number): number {
    return terrainHeight(this.seed, x, z);
  }

  /** Someone dug or raised the ground here: steep climbs are walls. */
  edited(x: number, z: number): boolean {
    return isEdited(this.edits, x, z);
  }

  /** Held ground, as the game last set it: tints the terrain and calms the ground cover. */
  private held: HeldArea[] = [];

  setHeld(areas: HeldArea[]): void {
    this.held = areas;
    // shortcut: the shader takes the MAX_HELD largest areas; more Reclaimers than that still hold ground, untinted.
    const shown = [...areas].sort((a, b) => b.r - a.r).slice(0, MAX_HELD);
    shown.forEach((a, i) => heldUniforms.areas.value[i].set(a.x, a.z, a.r, 0));
    heldUniforms.count.value = shown.length;
  }

  isHeld(x: number, z: number): boolean {
    return this.siteAt(x, z) === null && isHeld(this.held, x, z);
  }

  biome(x: number, z: number): Biome {
    const site = this.siteAt(x, z);
    return site ? DUNGEONS[site.kind].biome : biomeAt(this.seed, x, z);
  }

  inAcid(x: number, z: number): boolean {
    return !inPocket(x) && inAcid(this.seed, x, z);
  }

  /**
   * Re-light the world from the current sky: rebuilds the environment map (image-based lighting) and samples
   * the horizon for the fog colour. A few milliseconds, so the game calls it every couple of seconds.
   */
  updateEnvironment(renderer: THREE.WebGLRenderer): void {
    if (this.inside) return;
    // A small cube is plenty for sky light and blurry reflections; PMREM's own 256 px cube cost far more.
    this.envCamera.update(renderer, this.envScene);
    this.pmrem ??= new THREE.PMREMGenerator(renderer);
    this.envTarget = this.pmrem.fromCubemap(this.envCube.texture, this.envTarget);
    this.scene.environment = this.envTarget.texture;
    // Fog takes the colour of the horizon opposite the sun, so distant land melts into the sky.
    if (this.fogReading) return;
    this.fogCamera.position.set(0, 0, 0);
    this.fogCamera.lookAt(-this.sunDir.x, 0.08, -this.sunDir.z);
    renderer.setRenderTarget(this.fogProbe);
    renderer.render(this.envScene, this.fogCamera);
    renderer.setRenderTarget(null);
    // Read back without waiting: a blocking float read stalled a frame for half a second on integrated graphics.
    this.fogReading = true;
    const px = new Float32Array(8 * 8 * 4);
    void renderer.readRenderTargetPixelsAsync(this.fogProbe, 0, 0, 8, 8, px).then(() => {
      this.fogReading = false;
      let r = 0;
      let g = 0;
      let b = 0;
      for (let i = 0; i < 64; i++) {
        r += px[i * 4];
        g += px[i * 4 + 1];
        b += px[i * 4 + 2];
      }
      // The sky renders in absolute radiance; scale it into the scene's exposure range.
      const k = 0.55 / 64;
      this.fog.color.setRGB(Math.min(1, r * k), Math.min(1, g * k), Math.min(1, b * k));
    });
  }

  /** Ease the air toward what this biome, hour and weather call for. */
  private updateAir(biome: Biome, sunlight: number, dt: number): void {
    const a = this.air;
    const grade = GRADE[biome];
    const k = Math.min(1, dt * 0.6);
    a.fog.copy(this.fog.color);
    // A low sun burns orange through the haze; a high one is white-gold.
    a.sun.setRGB(1.6, 1.05 + 0.45 * sunlight, 0.55 + 0.65 * sunlight).multiplyScalar(0.4 + 0.6 * sunlight);
    a.sunDir.copy(this.sunDir);
    a.sunlight = sunlight;
    const fog = this.fogDensity * (1 - HELD_FOG_CUT * this.clearing);
    const density = (grade.density + 0.028 * fog) * (1 - 0.45 * this.clearing);
    a.density += (density - a.density) * k;
    a.falloff = 0.035;
    a.shafts += (grade.shafts * (1 - 0.6 * fog) - a.shafts) * k;
    // Night pulls everything cool and a little flatter.
    const night = 1 - sunlight;
    const tint = new THREE.Color(grade.tint[0], grade.tint[1], grade.tint[2]).lerp(new THREE.Color(0.82, 0.9, 1.12), night * 0.7);
    a.tint.lerp(tint, k);
    a.saturation += (grade.saturation * (1 - 0.25 * night) - a.saturation) * k;
    a.contrast += (grade.contrast - a.contrast) * k;
  }

  /** Show a boss's sky beacon (lair revealed and boss still alive). */
  setBeacon(boss: BossId, visible: boolean): void {
    this.beacons[boss].visible = visible;
  }

  isNight(time: number): boolean {
    return this.sunElevation(time) < -0.05;
  }

  private sunElevation(time: number): number {
    return -Math.cos(((time % DAY_LENGTH) / DAY_LENGTH) * Math.PI * 2);
  }

  /** Argentite veins only show (and can be mined) while a Resonator is worn. */
  setResonator(on: boolean): void {
    this.resonating = on;
    for (const m of this.hiddenMeshes) m.visible = on;
  }

  /** Gravity as a fraction of normal: void crystal fields pull less, so you jump further near them. */
  gravityAt(x: number, z: number): number {
    if (inPocket(x)) return 1;
    return this.nodesNear(x, z, LOW_GRAVITY_RADIUS).some((n) => n.kind === 'crystal') ? LOW_GRAVITY : 1;
  }

  /** Buried veins are visible (a Resonator is worn). */
  hiddenVisible(): boolean {
    return this.resonating;
  }

  update(time: number, focus: THREE.Vector3, dt: number): void {
    const phase = ((time % DAY_LENGTH) / DAY_LENGTH) * Math.PI * 2;
    const elevation = this.sunElevation(time);
    const daylight = THREE.MathUtils.smoothstep(elevation, -0.25, 0.35);
    this.sunDir.set(Math.sin(phase) * 60, elevation * 80, 30).normalize();
    this.sky.position.copy(focus);
    // Underground: no sky or sun, short dark fog; the head lamp and glowing fixtures do the rest.
    // In orbit (the station, also in pocket space): no atmosphere, just space, the giant and the moons.
    const orbit = inStation(focus.x, focus.z);
    const inside = inPocket(focus.x) && !orbit;
    // Neither place samples the surface sky for its fog and reflections.
    this.inside = inPocket(focus.x);
    this.sky.visible = !inPocket(focus.x);
    this.heavens.setVisible(!inside);
    if (!inside) {
      this.heavens.update(time, time / DAY_LENGTH, focus, this.sunDir, orbit ? 0 : daylight, orbit ? 0 : AURORA[this.biome(focus.x, focus.z)], orbit ? 0 : this.fogDensity);
    }
    // The big moon over the sun: the light drains out of the day.
    const lit = 1 - 0.85 * this.heavens.eclipse;
    this.sunlight = daylight * lit;
    this.daylight = inside ? 0 : this.sunlight;
    // The sky (and the fog sampled from it) darkens as if the sun had set.
    const skySun = this.sky.material.uniforms.sunPosition.value as THREE.Vector3;
    skySun.copy(this.sunDir);
    skySun.y -= this.heavens.eclipse * (this.sunDir.y + 0.3);
    // The sky gain dims the environment map too; ENV_BOOST gives the sky light back without the white sky.
    this.scene.environmentIntensity = inside ? 0.08 : (0.35 + 0.65 * daylight) * lit * ENV_BOOST;
    // Held ground clears the air around you: weather fog thins, and so does the biome's haze.
    this.clearing += ((this.isHeld(focus.x, focus.z) ? 1 : 0) - this.clearing) * Math.min(1, dt * 0.5);
    const fog = this.fogDensity * (1 - HELD_FOG_CUT * this.clearing);
    this.fog.near = 90 - 70 * fog;
    this.fog.far = (480 - 400 * fog) * (1 + 0.5 * this.clearing);
    // Low sun reddens and dims the light. After sunset the same light turns into cool moonlight from the
    // other side of the sky, so nights are dark and blue but readable.
    const moon = 1 - THREE.MathUtils.smoothstep(daylight, 0, 0.25);
    this.sun.color.setRGB(1, 0.75 + 0.2 * daylight, 0.55 + 0.35 * daylight).lerp(MOONLIGHT, moon);
    this.sun.intensity = inside ? 0 : 3.2 * daylight * (1 - 0.5 * this.fogDensity) * lit + 0.15 + MOON_INTENSITY * moon * (1 - 0.6 * this.fogDensity);
    // A floor of sky light, a little higher after dark, so shade and night read as dim rather than black.
    this.hemi.intensity = inside ? 0.25 : (0.3 + 0.12 * daylight) * lit;
    if (inside) {
      this.fog.color.setHex(0x05040a);
      this.fog.near = 6;
      this.fog.far = 42;
    }
    if (orbit) {
      this.fog.color.setHex(0x000000);
      this.fog.near = 2000;
      this.fog.far = 8000;
      this.sun.intensity = 1.6;
      this.hemi.intensity = 0.15;
      this.scene.environmentIntensity = 0.3;
    }
    this.scene.fog = this.atmosphereOn && !inside && !orbit ? null : this.fog;
    // Weather that thickens the air also brings the wind.
    windUniforms.windTime.value = time;
    windUniforms.windStrength.value = 0.3 + 0.7 * this.fogDensity;
    pulseGlows(time);
    blinkPodLight(time);
    for (const s of this.spinners) {
      s.rotation.y = time * 0.6;
      s.position.y = 7.6 + Math.sin(time * 1.2) * 0.15;
    }
    if (!inside && !orbit) this.updateAir(this.biome(focus.x, focus.z), daylight * lit, dt);
    // Sun (or moon, at night) orbits around the focus so shadows stay crisp near the player.
    const night = elevation < 0;
    this.sun.position.set(focus.x + Math.sin(phase) * (night ? -60 : 60), focus.y + Math.max(Math.abs(elevation), 0.15) * 80, focus.z + 30);
    this.sun.target.position.copy(focus);

    this.cullScenery(focus);
    for (const node of this.depleted) {
      if (node.respawnAt !== null && time >= node.respawnAt) {
        node.respawnAt = null;
        node.hp = node.def.hp;
        this.depleted.delete(node);
        this.writeNode(node, 0);
      }
    }
    for (const [node, t] of this.shaking) {
      const left = t - dt;
      if (left <= 0) {
        this.shaking.delete(node);
        this.writeNode(node, 0);
      } else {
        this.shaking.set(node, left);
        this.writeNode(node, Math.sin(left * 60) * 0.06);
      }
    }
  }

  // ---------- nodes ----------

  /** Standing nodes within `r` of (x, z). */
  nodesNear(x: number, z: number, r: number): ResourceNode[] {
    const out: ResourceNode[] = [];
    const c0x = Math.floor((x - r) / 16);
    const c1x = Math.floor((x + r) / 16);
    const c0z = Math.floor((z - r) / 16);
    const c1z = Math.floor((z + r) / 16);
    for (let cx = c0x; cx <= c1x; cx++) {
      for (let cz = c0z; cz <= c1z; cz++) {
        for (const n of this.grid.get(cx * 1000 + cz) ?? []) {
          if (n.respawnAt === null && Math.hypot(n.x - x, n.z - z) <= r) out.push(n);
        }
      }
    }
    return out;
  }

  /** Hit a node with a tool; returns drops when it breaks. */
  damageNode(node: ResourceNode, dmg: number, time: number): [Item, number][] | null {
    node.hp -= dmg;
    this.shaking.set(node, 0.25);
    if (node.hp > 0) return null;
    return this.deplete(node, time);
  }

  /** Take a pickable. */
  pickNode(node: ResourceNode, time: number): [Item, number][] {
    if (node.def.method !== 'pick') throw new Error(`${node.def.label} can't be picked by hand`);
    return this.deplete(node, time);
  }

  private deplete(node: ResourceNode, time: number): [Item, number][] {
    this.depleteAt(this.nodes.indexOf(node), time + node.def.respawn);
    return rollDrops(node.def, this.rand);
  }

  /** Take node `index` away until `respawnAt` (also for nodes another co-op player took). */
  depleteAt(index: number, respawnAt: number): void {
    const node = this.nodes[index];
    if (!node) throw new Error(`No node ${index} in this world (${this.nodes.length} nodes)`);
    node.respawnAt = respawnAt;
    this.depleted.add(node);
    this.shaking.delete(node);
    this.writeNode(node, 0);
    this.onDeplete?.(index, respawnAt);
  }

  depletedNodes(): [number, number][] {
    return [...this.depleted].map((n) => [this.nodes.indexOf(n), n.respawnAt as number]);
  }

  restoreDepleted(list: [number, number][]): void {
    for (const [i, at] of list) {
      const node = this.nodes[i];
      if (!node) throw new Error(`Saved depleted node ${i} doesn't exist in this world (${this.nodes.length} nodes)`);
      node.respawnAt = at;
      this.depleted.add(node);
      this.writeNode(node, 0);
    }
  }

  /**
   * A stand-alone copy of a node as it looks now (for felling, crumbling and picking effects), its main
   * colour for chips, and a disposer for the materials it cloned. Geometry stays shared with the instances.
   */
  nodeCopy(node: ResourceNode): { obj: THREE.Group; color: THREE.Color; height: number; dispose: () => void } {
    const obj = new THREE.Group();
    const tint = node.tint;
    const cloned: THREE.Material[] = [];
    for (const part of node.parts) {
      let material = part.material;
      if (part.tinted) {
        const m = (part.material as THREE.MeshStandardMaterial).clone();
        m.color.multiply(tint);
        cloned.push(m);
        material = m;
      }
      const mesh = new THREE.Mesh(part.geometry, material);
      mesh.applyMatrix4(part.matrix);
      mesh.castShadow = true;
      obj.add(mesh);
    }
    const s = 0.7 + node.size * 0.6;
    obj.position.set(node.x, node.y, node.z);
    obj.rotation.y = node.rot;
    obj.scale.setScalar(s);
    obj.updateMatrixWorld(true);
    const height = new THREE.Box3().setFromObject(obj).getSize(new THREE.Vector3()).y;
    return { obj, color: this.nodeColor(node), height, dispose: () => cloned.forEach((m) => m.dispose()) };
  }

  /** The colour of a node's main part, for the chips that fly off it. */
  nodeColor(node: ResourceNode): THREE.Color {
    const part = node.parts[0];
    const m = part.material as THREE.MeshStandardMaterial;
    const c = m.color ? m.color.clone() : new THREE.Color(0.5, 0.5, 0.5);
    if (part.tinted) c.multiply(new THREE.Color(ROCK_TINT[this.biome(node.x, node.z)]));
    // Textured surfaces read darker than their white base colour.
    if (m.map) c.multiplyScalar(0.5);
    return c;
  }

  private writeNode(node: ResourceNode, wobble: number): void {
    if (node.index < 0) return;
    const gone = node.respawnAt !== null;
    const s = gone ? 0 : 0.7 + node.size * 0.6;
    const base = new THREE.Matrix4().compose(
      new THREE.Vector3(node.x, node.y, node.z),
      new THREE.Quaternion().setFromEuler(new THREE.Euler(0, node.rot, wobble)),
      new THREE.Vector3(s, s, s),
    );
    node.meshes.forEach((m, i) => {
      m.setMatrixAt(node.index, this.tmp.multiplyMatrices(base, node.parts[i].matrix));
      m.instanceMatrix.needsUpdate = true;
    });
  }

  private spawnNodes(pois: Poi[]): void {
    const blocked = (x: number, z: number) =>
      BOSS_IDS.some((b) => Math.hypot(x - this.lairs[b].x, z - this.lairs[b].z) < LAIR_CLEAR) ||
      pois.some((p) => Math.hypot(x - p.x, z - p.z) < POI_CLEAR_RADIUS[p.kind]);
    const spawns = generateNodes(this.seed, blocked);
    for (const d of this.dungeons) for (const room of d.layout.rooms) for (const s of salvageSpots(d.origin, room)) spawns.push({ kind: 'salvage', x: s.x, z: s.z, scale: 0.5, rot: 0 });

    const counts = new Map<NodeKind, number>();
    for (const sp of spawns) counts.set(sp.kind, (counts.get(sp.kind) ?? 0) + 1);
    for (const [kind, count] of counts) {
      const parts = nodeParts(kind);
      const layer = (near: boolean) => parts.map((pt) => {
        const m = new THREE.InstancedMesh(near ? pt.geometry : pt.farGeometry ?? pt.geometry, pt.material, count);
        m.count = 0;
        m.castShadow = near;
        m.receiveShadow = true;
        // The drawn set is a disc around the focus, which the camera always looks into.
        m.frustumCulled = false;
        this.scene.add(m);
        if (NODE_DEFS[kind].hidden) {
          m.visible = false;
          this.hiddenMeshes.push(m);
        }
        return m;
      });
      this.nodeLayers.set(kind, { parts, near: layer(true), far: layer(false) });
    }
    const buckets = new Map<string, typeof spawns>();
    for (const sp of spawns) {
      const key = `${sp.kind}:${Math.floor(sp.x / SAVE_ORDER_CHUNK)}:${Math.floor(sp.z / SAVE_ORDER_CHUNK)}`;
      let list = buckets.get(key);
      if (!list) buckets.set(key, (list = []));
      list.push(sp);
    }
    for (const sp of [...buckets.values()].flat()) {
      const def = NODE_DEFS[sp.kind];
      const node: ResourceNode = {
        kind: sp.kind, def, x: sp.x, z: sp.z, y: this.height(sp.x, sp.z), size: sp.scale, rot: sp.rot, hp: def.hp,
        respawnAt: null, meshes: [], index: -1, parts: (this.nodeLayers.get(sp.kind) as NodeLayers).parts,
        tint: new THREE.Color(ROCK_TINT[this.biome(sp.x, sp.z)]),
      };
      this.nodes.push(node);
      const cell = Math.floor(sp.x / 16) * 1000 + Math.floor(sp.z / 16);
      let bucket = this.grid.get(cell);
      if (!bucket) this.grid.set(cell, (bucket = []));
      bucket.push(node);
    }
  }

  /**
   * Show the set pieces within `viewDistance` of `focus` and put the nodes within it into the instanced meshes,
   * those within NODE_SHADOW_REACH into the shadow-casting set. Cheap enough for every NODE_RECULL metres moved.
   */
  private cullScenery(focus: THREE.Vector3): void {
    if (Math.hypot(focus.x - this.culledAt.x, focus.z - this.culledAt.y) < NODE_RECULL) return;
    this.culledAt.set(focus.x, focus.z);
    // Set pieces past the view distance go too; a destroyed nest stays gone.
    for (const rt of this.pois) {
      rt.root.visible = Math.hypot(rt.poi.x - focus.x, rt.poi.z - focus.z) < this.viewDistance && !(rt.poi.kind === 'nest' && rt.nestHp <= 0);
    }
    for (const n of this.drawnNodes) {
      n.meshes = [];
      n.index = -1;
    }
    for (const l of this.nodeLayers.values()) for (const m of [...l.near, ...l.far]) m.count = 0;
    const drawn: ResourceNode[] = [];
    const r = this.viewDistance;
    for (let cx = Math.floor((focus.x - r) / 16); cx <= Math.floor((focus.x + r) / 16); cx++) {
      for (let cz = Math.floor((focus.z - r) / 16); cz <= Math.floor((focus.z + r) / 16); cz++) {
        for (const n of this.grid.get(cx * 1000 + cz) ?? []) {
          const d = Math.hypot(n.x - focus.x, n.z - focus.z);
          if (d > r) continue;
          const layers = this.nodeLayers.get(n.kind) as NodeLayers;
          n.meshes = d < NODE_SHADOW_REACH ? layers.near : layers.far;
          n.index = n.meshes[0].count;
          n.meshes.forEach((m, i) => {
            m.count++;
            m.setColorAt(n.index, n.parts[i].tinted ? n.tint : WHITE);
          });
          this.writeNode(n, 0);
          drawn.push(n);
        }
      }
    }
    for (const l of this.nodeLayers.values()) for (const m of [...l.near, ...l.far]) if (m.instanceColor) m.instanceColor.needsUpdate = true;
    this.drawnNodes = drawn;
  }

  /**
   * Terrain texture tiles per layer (a quality setting): 2 mixes a rotated far tile in to hide repetition,
   * 1 halves the terrain's texture reads for weak GPUs.
   */
  setTerrainTiles(tiles: 1 | 2): void {
    this.terrainDefines.TERRAIN_ONE_TILE = tiles === 1;
    this.applyTerrainDefines();
  }

  /** Terrain surface detail (a quality setting): without it, the ground's bumps aren't lit, only its slopes. */
  setTerrainNormals(on: boolean): void {
    this.terrainDefines.TERRAIN_FLAT = !on;
    this.applyTerrainDefines();
  }

  private readonly terrainDefines = { TERRAIN_ONE_TILE: false, TERRAIN_FLAT: false };

  private applyTerrainDefines(): void {
    const defines = Object.fromEntries(Object.entries(this.terrainDefines).filter(([, on]) => on).map(([k]) => [k, '']));
    for (const m of [this.terrainMaterial, this.patchMaterial]) {
      m.defines = defines;
      m.needsUpdate = true;
    }
  }

  /** Sun shadows at `size`² texels, or none (a quality setting). */
  setShadowMap(size: number | null): void {
    this.sun.castShadow = size !== null;
    if (size === null || this.sun.shadow.mapSize.x === size) return;
    this.sun.shadow.mapSize.set(size, size);
    // The renderer makes a new map at the new size when the old one is gone.
    this.sun.shadow.map?.dispose();
    this.sun.shadow.map = null;
  }

  /** Draw nodes out to `metres` from the focus (a quality setting). */
  setViewDistance(metres: number): void {
    this.viewDistance = metres;
    this.culledAt.set(Infinity, Infinity);
  }

  // ---------- collision ----------

  /** Push a body out of trees, boulders and POI structures. */
  resolveCollision(x: number, z: number, radius: number): { x: number; z: number } {
    let px = x;
    let pz = z;
    for (const n of this.nodesNear(x, z, radius + 1.5)) {
      if (n.def.radius === 0) continue;
      const r = n.def.radius * (0.7 + n.size * 0.6) + radius;
      const dx = px - n.x;
      const dz = pz - n.z;
      const d = Math.hypot(dx, dz);
      if (d < r && d > 1e-6) {
        px = n.x + (dx / d) * r;
        pz = n.z + (dz / d) * r;
      }
    }
    // Inside a dungeon only its own walls matter; the surface's circles and boxes are kilometres away.
    const site = this.siteAt(x, z);
    for (const c of site ? [] : this.circles) {
      const dx = px - c.x;
      const dz = pz - c.z;
      const d = Math.hypot(dx, dz);
      const r = c.r + radius;
      if (d < r && d > 1e-6) {
        px = c.x + (dx / d) * r;
        pz = c.z + (dz / d) * r;
      }
    }
    for (const b of site ? site.walls : this.boxes) {
      if (!b.enabled || Math.abs(px - b.x) > b.hx + b.hz + radius + 1 || Math.abs(pz - b.z) > b.hx + b.hz + radius + 1) continue;
      const c = Math.cos(b.rot);
      const s = Math.sin(b.rot);
      // Into box space.
      const lx = (px - b.x) * c + (pz - b.z) * s;
      const lz = -(px - b.x) * s + (pz - b.z) * c;
      const qx = THREE.MathUtils.clamp(lx, -b.hx, b.hx);
      const qz = THREE.MathUtils.clamp(lz, -b.hz, b.hz);
      let dx = lx - qx;
      let dz = lz - qz;
      const d = Math.hypot(dx, dz);
      if (d >= radius) continue;
      let nx: number;
      let nz: number;
      if (d > 1e-6) {
        nx = qx + (dx / d) * radius;
        nz = qz + (dz / d) * radius;
      } else {
        const ox = b.hx - Math.abs(lx) + radius;
        const oz = b.hz - Math.abs(lz) + radius;
        dx = ox < oz ? Math.sign(lx || 1) * ox : 0;
        dz = ox < oz ? 0 : Math.sign(lz || 1) * oz;
        nx = lx + dx;
        nz = lz + dz;
      }
      px = b.x + nx * c - nz * s;
      pz = b.z + nx * s + nz * c;
    }
    return { x: px, z: pz };
  }

  // ---------- points of interest ----------

  /** A solid box (walls). Public so the orbital station can add its own. */
  addBox(x: number, z: number, hx: number, hz: number, rot: number): BoxCollider {
    const b: BoxCollider = { x, z, hx, hz, rot, enabled: true };
    this.boxes.push(b);
    return b;
  }

  private buildPoi(poi: Poi): void {
    const root = new THREE.Group();
    const y = this.height(poi.x, poi.z);
    root.position.set(poi.x, y, poi.z);
    root.rotation.y = -poi.rot;
    this.scene.add(root);
    const c = Math.cos(poi.rot);
    const s = Math.sin(poi.rot);
    const world = (lx: number, lz: number) => ({ x: poi.x + lx * c - lz * s, z: poi.z + lx * s + lz * c });
    const rt: PoiRuntime = { poi, root, crate: null, door: null, doorCollider: null, entrance: null, nestHp: 0 };
    // Local +x maps to world (c, s): matches root.rotation.y = -rot.
    const wall = (lx: number, lz: number, length: number, height: number, alongX: boolean) => {
      const m = makeRuinWall(length, height);
      m.position.set(lx, 0, lz);
      if (!alongX) m.rotation.y = Math.PI / 2;
      root.add(m);
      const w = world(lx, lz);
      this.addBox(w.x, w.z, alongX ? length / 2 : 0.25, alongX ? 0.25 : length / 2, poi.rot);
    };
    switch (poi.kind) {
      case 'spire':
        root.add(makeSpire());
        this.circles.push({ x: poi.x, z: poi.z, r: 0.9 });
        break;
      case 'ruin': {
        wall(0, -3, 6, 2.4, true);
        wall(-3, 0, 4, 1.4, false);
        wall(2.5, 2, 3, 0.8, true);
        // A burst fuel tank from whatever crashed here before you.
        const tank = sceneModel('fuel_tank', 3.2);
        tank.position.set(-1.2, -0.3, 2.2);
        tank.rotation.set(0.15, 0.8, 0.1);
        root.add(tank);
        rt.crate = makeCrate();
        rt.crate.position.set(0.5, 0, -1.5);
        root.add(rt.crate);
        break;
      }
      case 'vault': {
        const H = VAULT_HALF;
        wall(0, -H, H * 2, 3.4, true);
        wall(-H, 0, H * 2, 3.4, false);
        wall(H, 0, H * 2, 3.4, false);
        wall(-H / 2 - 0.65, H, H - 1.3, 3.4, true);
        wall(H / 2 + 0.65, H, H - 1.3, 3.4, true);
        const roof = makeRuinSlab(H * 2 + 0.5, 0.4);
        roof.position.set(0, 3.4, 0);
        root.add(roof);
        rt.door = makeVaultDoor();
        rt.door.position.set(0, 0, H);
        root.add(rt.door);
        const w = world(0, H);
        rt.doorCollider = this.addBox(w.x, w.z, 1.3, 0.25, poi.rot);
        // Behind the door, a hatch leads down into the Relay Vault.
        root.add(makeHatch(P.acid));
        rt.entrance = { x: poi.x, z: poi.z };
        break;
      }
      case 'trader': {
        // The salvager's ship, set down on its landing struts; you trade at its nose.
        const ship = sceneModel('trader_ship', 11);
        root.add(ship);
        const beacon = makeBeam(P.signal, 40);
        beacon.position.set(0, 0, 0);
        root.add(beacon);
        const hull = world(0, 0);
        this.circles.push({ x: hull.x, z: hull.z, r: 3.2 });
        rt.entrance = world(0, 5.5);
        break;
      }
      case 'crypt':
      case 'icecave':
      case 'hive': {
        const ink = { crypt: P.magenta, icecave: P.ice, hive: P.crystal }[poi.kind];
        root.add(makeEntrance(poi.kind, ink));
        // The structure is solid except for its open front, where you step in.
        const back = world(0, -1.2);
        this.addBox(back.x, back.z, 2.6, 2, poi.rot);
        rt.entrance = world(0, 2.6);
        break;
      }
      case 'nest':
        root.add(makeNest());
        rt.nestHp = 1;
        this.circles.push({ x: poi.x, z: poi.z, r: 1.4 });
        break;
      case 'camp': {
        for (let i = 0; i < 3; i++) {
          const a = (i / 3) * Math.PI * 2;
          const t = makeTent();
          t.position.set(Math.cos(a) * 5, 0, Math.sin(a) * 5);
          root.add(t);
          const w = world(Math.cos(a) * 5, Math.sin(a) * 5);
          this.circles.push({ x: w.x, z: w.z, r: 1.3 });
        }
        const totem = makeTotem();
        root.add(totem);
        rt.crate = makeCrate();
        rt.crate.position.set(1.5, 0, 1.5);
        root.add(rt.crate);
        break;
      }
    }
    mergeStatic(root, new Set([rt.crate, rt.door].filter((o): o is THREE.Object3D => o !== null)));
    this.pois.push(rt);
  }

  /** Crate position in world space. */
  crateAt(rt: PoiRuntime): { x: number; z: number } | null {
    if (!rt.crate) return null;
    const v = rt.crate.getWorldPosition(new THREE.Vector3());
    return { x: v.x, z: v.z };
  }

  /** Vault door position in world space. */
  doorAt(rt: PoiRuntime): { x: number; z: number } | null {
    if (!rt.door) return null;
    const v = rt.door.getWorldPosition(new THREE.Vector3());
    return { x: v.x, z: v.z };
  }

  setCrateLooted(rt: PoiRuntime): void {
    if (rt.crate) rt.crate.visible = false;
  }

  setVaultOpen(rt: PoiRuntime): void {
    if (!rt.door || !rt.doorCollider) throw new Error(`POI ${rt.poi.id} has no door`);
    const panel = rt.door.getObjectByName(PIECE_PART.panel);
    if (!panel) throw new Error('vault door model has no panel');
    panel.position.y = 3.2;
    rt.doorCollider.enabled = false;
  }

  setNestDestroyed(rt: PoiRuntime): void {
    rt.nestHp = 0;
    rt.root.visible = false;
    const i = this.circles.findIndex((c) => c.x === rt.poi.x && c.z === rt.poi.z);
    if (i < 0) throw new Error(`Nest ${rt.poi.id} has no collider to remove`);
    this.circles.splice(i, 1);
  }

  // ---------- scenery ----------

  /** The whole-world terrain mesh; chunks with edits are cut out of it and drawn as patches. */
  private makeTerrain(): THREE.Mesh {
    const size = WORLD_HALF * 2;
    const seg = TERRAIN_SEGMENTS;
    const geo = new THREE.PlaneGeometry(size, size, seg, seg);
    geo.rotateX(-Math.PI / 2);
    const pos = geo.attributes.position;
    const t = this.terrainBase;
    for (let i = 0; i < pos.count; i++) {
      // PlaneGeometry orders vertices row by row from -z to +z, each row from -x to +x: the same as terrainBase.
      pos.setY(i, t.heights[i]);
    }
    geo.setAttribute('color', new THREE.BufferAttribute(t.colors, 3));
    geo.setAttribute('biomeWeights', new THREE.BufferAttribute(t.weights, 4));
    geo.setAttribute('acid', new THREE.BufferAttribute(t.acid, 1));
    geo.setAttribute('paved', new THREE.BufferAttribute(new Float32Array(pos.count), 1));
    geo.computeVertexNormals();
    const m = new THREE.Mesh(geo, this.terrainMaterial);
    m.receiveShadow = true;
    return m;
  }

  /** Per-vertex height, colour, biome weights and acid of the base mesh grid, sampled once at load. */
  private sampleTerrain(): TerrainBase {
    const seg = TERRAIN_SEGMENTS;
    const n = (seg + 1) * (seg + 1);
    const step = (WORLD_HALF * 2) / seg;
    const heights = new Float32Array(n);
    const colors = new Float32Array(n * 3);
    const weights = new Float32Array(n * 4);
    const acid = new Float32Array(n);
    // Per-biome tints over the photo textures (low ground first, high ground second): teal plains, violet
    // forest, amber marsh, rust wastes — alien ground that still keeps the photo's detail.
    const tint = (r: number, g: number, b: number) => new THREE.Color(r, g, b);
    const tints: Record<Biome, [THREE.Color, THREE.Color]> = {
      plains: [tint(0.6, 0.86, 0.84), tint(0.86, 1.0, 0.98)],
      forest: [tint(0.68, 0.56, 0.9), tint(0.9, 0.78, 1.05)],
      marsh: [tint(0.72, 0.64, 0.46), tint(0.9, 0.85, 0.66)],
      frost: [tint(0.82, 0.88, 1.0), tint(1.0, 1.0, 1.0)],
      wastes: [tint(1.0, 0.7, 0.56), tint(1.08, 0.9, 0.78)],
      edge: [tint(0.2, 0.18, 0.28), tint(0.35, 0.3, 0.45)],
    };
    const c = new THREE.Color();
    // Average biome colour/weights over a small footprint so borders blend instead of stepping.
    const SAMPLES: [number, number][] = [[0, 0], [3, 0], [-3, 0], [0, 3], [0, -3]];
    const w = [0, 0, 0, 0, 0];
    for (let iz = 0; iz <= seg; iz++) {
      for (let ix = 0; ix <= seg; ix++) {
        const i = iz * (seg + 1) + ix;
        const x = -WORLD_HALF + ix * step;
        const z = -WORLD_HALF + iz * step;
        const h = terrainHeight(this.seed, x, z);
        const wet = inAcid(this.seed, x, z, h);
        heights[i] = wet ? ACID_LEVEL : h;
        acid[i] = wet ? 1 : 0;
        w.fill(0);
        let r = 0;
        let g = 0;
        let b = 0;
        for (const [dx, dz] of SAMPLES) {
          const sh = terrainHeight(this.seed, x + dx, z + dz);
          const biome = biomeAt(this.seed, x + dx, z + dz, sh);
          w[BIOME_INDEX[biome]] += 1 / SAMPLES.length;
          const [lo, hi] = tints[biome];
          const k = biome === 'frost' ? THREE.MathUtils.clamp((sh - FROST_LINE) / 20, 0, 1) : THREE.MathUtils.clamp((sh + 6) / 18, 0, 1);
          c.copy(lo).lerp(hi, k);
          r += c.r / SAMPLES.length;
          g += c.g / SAMPLES.length;
          b += c.b / SAMPLES.length;
        }
        colors.set([r, g, b], i * 3);
        weights.set([w[1], w[2], w[3], w[4]], i * 4);
      }
    }
    return { heights, colors, weights, acid };
  }

  /**
   * A patch redraws one chunk at the edit grid's resolution. Every attribute is the bilinear upsample of
   * the base mesh's own vertices plus the edit, so along chunk borders (which lie on mesh grid lines)
   * the patch matches the base mesh exactly.
   */
  private makePatch(chunk: number): THREE.Mesh {
    const n = CHUNK_CELLS + 1;
    const cx = chunk % CHUNKS;
    const cz = Math.floor(chunk / CHUNKS);
    const seg = TERRAIN_SEGMENTS;
    const t = this.terrainBase;
    const position = new Float32Array(n * n * 3);
    const uv = new Float32Array(n * n * 2);
    const colors = new Float32Array(n * n * 3);
    const weights = new Float32Array(n * n * 4);
    const acid = new Float32Array(n * n);
    const paved = new Float32Array(n * n);
    for (let j = 0; j < n; j++) {
      for (let i = 0; i < n; i++) {
        const v = j * n + i;
        const gx = cx * CHUNK_CELLS + i;
        const gz = cz * CHUNK_CELLS + j;
        const x = -WORLD_HALF + gx * EDIT_STEP;
        const z = -WORLD_HALF + gz * EDIT_STEP;
        // Position inside the base mesh quad this vertex falls in.
        const mx = Math.min(seg - 1, Math.floor(gx / EDIT_SUB));
        const mz = Math.min(seg - 1, Math.floor(gz / EDIT_SUB));
        const fx = gx / EDIT_SUB - mx;
        const fz = gz / EDIT_SUB - mz;
        const corners = [mz * (seg + 1) + mx, mz * (seg + 1) + mx + 1, (mz + 1) * (seg + 1) + mx, (mz + 1) * (seg + 1) + mx + 1];
        const cw = [(1 - fx) * (1 - fz), fx * (1 - fz), (1 - fx) * fz, fx * fz];
        const lerp = (arr: Float32Array, stride: number, k: number) => corners.reduce((sum, c, ci) => sum + arr[c * stride + k] * cw[ci], 0);
        position.set([x, lerp(t.heights, 1, 0) + deltaAt(this.edits, x, z), z], v * 3);
        uv.set([(x + WORLD_HALF) / (WORLD_HALF * 2), 1 - (z + WORLD_HALF) / (WORLD_HALF * 2)], v * 2);
        colors.set([0, 1, 2].map((k) => lerp(t.colors, 3, k)), v * 3);
        weights.set([0, 1, 2, 3].map((k) => lerp(t.weights, 4, k)), v * 4);
        acid[v] = lerp(t.acid, 1, 0);
        paved[v] = this.edits.paved.has(vertexKey(gx, gz)) ? 1 : 0;
      }
    }
    const index: number[] = [];
    for (let j = 0; j < CHUNK_CELLS; j++) {
      for (let i = 0; i < CHUNK_CELLS; i++) {
        const a = j * n + i;
        index.push(a, a + n, a + 1, a + 1, a + n, a + n + 1);
      }
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(position, 3));
    geo.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
    geo.setAttribute('color', new THREE.BufferAttribute(colors, 3));
    geo.setAttribute('biomeWeights', new THREE.BufferAttribute(weights, 4));
    geo.setAttribute('acid', new THREE.BufferAttribute(acid, 1));
    geo.setAttribute('paved', new THREE.BufferAttribute(paved, 1));
    geo.setIndex(index);
    geo.computeVertexNormals();
    // Rim vertices reach a little past the chunk so the patch overlaps the base mesh instead of leaving
    // sub-pixel cracks; the overlap is flat (edits are zero on an unpatched neighbour's border).
    for (let j = 0; j < n; j++) {
      for (let i = 0; i < n; i++) {
        const v = j * n + i;
        if (i === 0) position[v * 3] -= PATCH_OVERLAP;
        if (i === n - 1) position[v * 3] += PATCH_OVERLAP;
        if (j === 0) position[v * 3 + 2] -= PATCH_OVERLAP;
        if (j === n - 1) position[v * 3 + 2] += PATCH_OVERLAP;
      }
    }
    const m = new THREE.Mesh(geo, this.patchMaterial);
    m.receiveShadow = true;
    return m;
  }

  /** Swap in new edits: rebuild the touched patches, update the cut-out mask, and settle nodes onto the ground. */
  setEdits(edits: TerrainEdits, chunks: Iterable<number>): void {
    this.edits = edits;
    const live = editedChunks(edits);
    const mask = this.patchMask.image.data as Uint8Array;
    for (const c of chunks) {
      const old = this.patches.get(c);
      if (old) {
        this.scene.remove(old);
        old.geometry.dispose();
        this.patches.delete(c);
      }
      mask[c] = live.has(c) ? 255 : 0;
      if (live.has(c)) {
        const patch = this.makePatch(c);
        this.patches.set(c, patch);
        this.scene.add(patch);
      }
      const x0 = -WORLD_HALF + (c % CHUNKS) * CHUNK_CELLS * EDIT_STEP;
      const z0 = -WORLD_HALF + Math.floor(c / CHUNKS) * CHUNK_CELLS * EDIT_STEP;
      const span = CHUNK_CELLS * EDIT_STEP;
      for (const node of this.nodesNear(x0 + span / 2, z0 + span / 2, span)) {
        node.y = this.height(node.x, node.z);
        this.writeNode(node, 0);
      }
    }
    this.patchMask.needsUpdate = true;
  }

  private makeVoidWall(): THREE.Mesh {
    const wall = new THREE.Mesh(
      new THREE.CylinderGeometry(WORLD_RADIUS + 6, WORLD_RADIUS + 6, 260, 96, 1, true),
      // Fades out upward so the storm wall never draws a hard line across the sky.
      new THREE.MeshBasicMaterial({ color: P.magenta, transparent: true, opacity: 0.22, side: THREE.DoubleSide, depthWrite: false, fog: false, alphaMap: fadeUp() }),
    );
    wall.position.y = 60;
    return wall;
  }
}

const WHITE = new THREE.Color(1, 1, 1);
/** Share of weather fog that held ground clears away. */
const HELD_FOG_CUT = 0.6;
/** Nodes this close to the focus cast shadows; the sun's shadow map covers about ±45 m around it. */
const NODE_SHADOW_REACH = 60;
/** How far the focus moves before the drawn nodes are chosen again (metres). */
const NODE_RECULL = 8;
/** Within this distance of void crystal, gravity drops to LOW_GRAVITY of normal. */
const LOW_GRAVITY_RADIUS = 22;
const LOW_GRAVITY = 0.45;

/** A vertical alpha ramp: opaque at the bottom (v = 0), clear at the top. */
function fadeUp(): THREE.Texture {
  const data = new Uint8Array(64 * 4);
  for (let i = 0; i < 64; i++) data.fill(Math.round(255 * (1 - i / 63) ** 1.6), i * 4, i * 4 + 4);
  const t = new THREE.DataTexture(data, 1, 64);
  t.needsUpdate = true;
  return t;
}

/** How strongly each biome's night sky shows auroras (the cold north most). */
const AURORA: Record<Biome, number> = { plains: 0.25, forest: 0.2, marsh: 0.3, frost: 1, wastes: 0.5, edge: 0.8 };

/** How bright the sky dome draws, against the radiance the sky model gives. */
const SKY_GAIN = 0.4;
const ENV_BOOST = 1.6;
const MOONLIGHT = new THREE.Color(0.5, 0.62, 1);
const MOON_INTENSITY = 1.2;

/** Each biome's air: base fog density, light-shaft strength, and colour grade (tint, saturation, contrast). */
const GRADE: Record<Biome, { density: number; shafts: number; tint: [number, number, number]; saturation: number; contrast: number }> = {
  plains: { density: 0.0028, shafts: 0.5, tint: [1.0, 1.0, 0.96], saturation: 1.12, contrast: 1.08 },
  forest: { density: 0.0045, shafts: 1.0, tint: [0.96, 0.93, 1.05], saturation: 1.18, contrast: 1.1 },
  marsh: { density: 0.0075, shafts: 0.6, tint: [0.94, 1.03, 0.88], saturation: 0.95, contrast: 1.06 },
  frost: { density: 0.004, shafts: 0.5, tint: [0.93, 0.98, 1.08], saturation: 0.88, contrast: 1.05 },
  wastes: { density: 0.0035, shafts: 0.4, tint: [1.07, 0.97, 0.88], saturation: 1.06, contrast: 1.12 },
  edge: { density: 0.012, shafts: 0, tint: [1.05, 0.9, 1.1], saturation: 1.1, contrast: 1.1 },
};

/** Metres per terrain texture tile. */
const TERRAIN_TILE = 6;
/** How far a patch reaches past its chunk to cover rasterisation cracks. */
const PATCH_OVERLAP = 0.05;

interface TerrainBase {
  heights: Float32Array;
  colors: Float32Array;
  weights: Float32Array;
  acid: Float32Array;
}

/**
 * PBR terrain: seven photo-texture layers (biomes, cliffs, paving) from texture arrays, blended per vertex by
 * biome weight, with rock taking over on steep slopes. Each layer is sampled at two scales mixed by noise,
 * so the 8 m tile never reads as a grid. The base mesh discards fragments where a patch is drawn.
 */
/** Held areas the terrain shader tints: (x, z, radius, 0) each. */
const MAX_HELD = 16;
const heldUniforms = {
  areas: { value: Array.from({ length: MAX_HELD }, () => new THREE.Vector4()) },
  count: { value: 0 },
  /** How held ground recolours the terrain (palette.ts signals). */
  tint: { value: new THREE.Vector3(...SIGNALS.standard.heldTint) },
  lift: { value: new THREE.Vector3(...SIGNALS.standard.heldLift) },
};

/** Recolour held ground for the current palette. */
export function setHeldColours(s: Signals): void {
  heldUniforms.tint.value.set(...s.heldTint);
  heldUniforms.lift.value.set(...s.heldLift);
}

function terrainMaterial(patchMask: THREE.DataTexture, cutPatches: boolean): THREE.MeshStandardMaterial {
  const t = assets().terrain;
  // Dummy maps switch on three's UV and tangent-frame code; the shader samples the arrays itself.
  const dummy = new THREE.DataTexture(new Uint8Array([255, 255, 255, 255]), 1, 1);
  dummy.wrapS = dummy.wrapT = THREE.RepeatWrapping;
  dummy.repeat.set(TERRAIN_REPEAT, TERRAIN_REPEAT);
  dummy.needsUpdate = true;
  const mat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 1, metalness: 0, map: dummy, normalMap: dummy });
  mat.customProgramCacheKey = () => (cutPatches ? 'terrain-base' : 'terrain-patch');
  mat.onBeforeCompile = (shader) => {
    shader.uniforms.layerAlbedo = { value: t.albedo };
    shader.uniforms.layerNormal = { value: t.normal };
    shader.uniforms.layerArm = { value: t.arm };
    shader.uniforms.patchMask = { value: patchMask };
    shader.uniforms.heldAreas = heldUniforms.areas;
    shader.uniforms.heldTint = heldUniforms.tint;
    shader.uniforms.heldLift = heldUniforms.lift;
    shader.uniforms.windTime = windUniforms.windTime;
    shader.uniforms.heldCount = heldUniforms.count;
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nattribute vec4 biomeWeights;\nattribute float acid;\nattribute float paved;\nvarying vec4 vBiome;\nvarying float vAcid;\nvarying float vPaved;\nvarying vec2 vTerrainXZ;\nvarying float vUp;')
      .replace('#include <beginnormal_vertex>', '#include <beginnormal_vertex>\nvUp = objectNormal.y;')
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nvBiome = biomeWeights;\nvAcid = acid;\nvPaved = paved;\nvTerrainXZ = position.xz;');
    const cut = cutPatches
      ? `if ( texture2D( patchMask, ( vTerrainXZ + ${WORLD_HALF.toFixed(1)} ) / ${(WORLD_HALF * 2).toFixed(1)} ).r > 0.5 ) discard;\n`
      : '';
    shader.fragmentShader = shader.fragmentShader
      .replace('#include <common>', `#include <common>
uniform sampler2DArray layerAlbedo;
uniform sampler2DArray layerNormal;
uniform sampler2DArray layerArm;
uniform sampler2D patchMask;
uniform vec4 heldAreas[ ${MAX_HELD} ];
uniform vec3 heldTint;
uniform vec3 heldLift;
uniform float windTime;
uniform int heldCount;
varying vec4 vBiome;
varying float vAcid;
varying float vPaved;
varying vec2 vTerrainXZ;
varying float vUp;
float tHash( vec2 p ) { return fract( sin( dot( p, vec2( 127.1, 311.7 ) ) ) * 43758.5453 ); }
float tNoise( vec2 p ) {
  vec2 i = floor( p ); vec2 f = fract( p ); f = f * f * ( 3.0 - 2.0 * f );
  return mix( mix( tHash( i ), tHash( i + vec2( 1, 0 ) ), f.x ), mix( tHash( i + vec2( 0, 1 ) ), tHash( i + vec2( 1, 1 ) ), f.x ), f.y );
}
// Near tile and a rotated far tile, mixed by low-frequency noise: kills visible repetition.
vec4 tLayer( sampler2DArray tex, float layer, vec2 uv, float m ) {
  vec4 a = texture( tex, vec3( uv, layer ) );
  #ifdef TERRAIN_ONE_TILE
    return a;
  #endif
  vec2 r = mat2( 0.8, -0.6, 0.6, 0.8 ) * uv * 0.37 + vec2( 0.31, 0.17 );
  vec4 b = texture( tex, vec3( r, layer ) );
  return mix( a, b, m );
}`)
      .replace('#include <clipping_planes_fragment>', `#include <clipping_planes_fragment>\n${cut}`)
      .replace('#include <map_fragment>', `
vec2 tUv = vTerrainXZ / ${TERRAIN_TILE.toFixed(1)};
float tMix = smoothstep( 0.3, 0.7, tNoise( vTerrainXZ * 0.045 ) );
float tRock = smoothstep( 0.78, 0.6, vUp ) * ( 1.0 - vPaved );
float tW[7];
tW[0] = max( 0.0, 1.0 - vBiome.x - vBiome.y - vBiome.z - vBiome.w );
tW[1] = vBiome.x; tW[2] = vBiome.y; tW[3] = vBiome.z; tW[4] = vBiome.w;
for ( int i = 0; i < 5; i++ ) tW[i] *= ( 1.0 - tRock ) * ( 1.0 - vPaved );
tW[5] = tRock;
tW[6] = vPaved;
vec4 tAlbedo = vec4( 0.0 ); vec3 tNormal = vec3( 0.0 ); vec3 tArm = vec3( 0.0 );
for ( int i = 0; i < 7; i++ ) {
  if ( tW[i] < 0.002 ) continue;
  tAlbedo += tLayer( layerAlbedo, float( i ), tUv, tMix ) * tW[i];
  #ifdef TERRAIN_FLAT
    tNormal = vec3( 0.0, 0.0, 1.0 );
  #else
    tNormal += ( tLayer( layerNormal, float( i ), tUv, tMix ).xyz * 2.0 - 1.0 ) * tW[i];
  #endif
  tArm += tLayer( layerArm, float( i ), tUv, tMix ).xyz * tW[i];
}
// Broad brightness variation, the way real ground is never one value.
tAlbedo.rgb *= 0.82 + 0.36 * tNoise( vTerrainXZ * 0.013 );
// Acid is a dark, murky, glossy pool: it reflects the sky more than it glows.
tAlbedo = mix( tAlbedo, vec4( vec3( ${glslColor(P.acid)} ) * 0.3, 1.0 ), vAcid * 0.85 );
// A foam line where the acid meets the shore, broken up by drifting noise.
float tFoam = smoothstep( 0.4, 0.5, vAcid ) * ( 1.0 - smoothstep( 0.5, 0.62, vAcid ) ) * smoothstep( 0.45, 0.8, tNoise( vTerrainXZ * 1.3 + windTime * 0.2 ) );
tAlbedo = mix( tAlbedo, vec4( 0.55, 0.65, 0.4, 1.0 ), tFoam * 0.6 );
// Held ground turns calmer and greener, fading in over its last few metres.
float tHeld = 0.0;
for ( int i = 0; i < ${MAX_HELD}; i++ ) {
  if ( i >= heldCount ) break;
  tHeld = max( tHeld, smoothstep( heldAreas[i].z, heldAreas[i].z - 6.0, distance( vTerrainXZ, heldAreas[i].xy ) ) );
}
tAlbedo.rgb = mix( tAlbedo.rgb, tAlbedo.rgb * heldTint + heldLift, tHeld * ( 1.0 - vPaved ) * 0.65 );
diffuseColor *= tAlbedo;`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = mix( tArm.g, 0.08, vAcid );')
      .replace('#include <metalnessmap_fragment>', 'float metalnessFactor = 0.0;')
      .replace('#include <normal_fragment_maps>', `
// The acid's surface ripples: two noise layers drifting across each other.
vec2 tFlow = vTerrainXZ * 0.45;
float tR1 = tNoise( tFlow + vec2( windTime * 0.35, windTime * 0.21 ) );
float tR2 = tNoise( tFlow * 1.7 - vec2( windTime * 0.27, windTime * 0.4 ) );
float tR3 = tNoise( tFlow.yx + windTime * 0.3 );
vec3 tAcidN = normalize( vec3( ( tR1 - 0.5 ) * 0.6 + ( tR2 - 0.5 ) * 0.4, ( tR3 - 0.5 ) * 0.6, 1.0 ) );
vec3 mapN = normalize( mix( tNormal, tAcidN, vAcid ) );
mapN.xy *= normalScale;
normal = normalize( tbn * mapN );`)
      .replace('#include <aomap_fragment>', `
float tAo = mix( tArm.r, 1.0, vAcid );
reflectedLight.indirectDiffuse *= tAo;
reflectedLight.indirectSpecular *= tAo;`)
      .replace('#include <emissivemap_fragment>', `#include <emissivemap_fragment>\ntotalEmissiveRadiance += vAcid * ( 0.008 + 0.04 * tR1 * tR2 ) * vec3( ${glslColor(P.acid)} );`);
    for (const needle of ['tLayer( layerAlbedo', 'tHeld = max', 'uniform vec4 heldAreas', 'normal = normalize( tbn * mapN )', 'tAo = mix', 'roughnessFactor = mix( tArm.g', 'vUp = objectNormal.y', ...(cutPatches ? ['patchMask, ('] : [])]) {
      if (!shader.fragmentShader.includes(needle) && !shader.vertexShader.includes(needle)) {
        throw new Error(`Terrain shader patch failed at "${needle}": three.js chunks changed; update terrainMaterial`);
      }
    }
  };
  return mat;
}

/** Linear-space GLSL vec3 literal for a palette colour. */
function glslColor(hex: number): string {
  const c = new THREE.Color(hex);
  return `${c.r.toFixed(3)}, ${c.g.toFixed(3)}, ${c.b.toFixed(3)}`;
}

