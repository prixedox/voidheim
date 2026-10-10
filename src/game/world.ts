// Scene, terrain, sky, day/night and harvestable resource nodes.
import * as THREE from 'three';
import { terrainHeight, WASTES_RADIUS, WORLD_HALF } from '../sim/terrain';
import { BOSS_IDS, lairPosition, type BossId } from '../sim/bosses';
import { mulberry32 } from '../sim/rng';
import type { Item } from '../sim/items';
import { GROUND, WASTES_GROUND } from './textures';
import { makeCrashPod, makeHive, makeNest, makeNode, type NodeKind } from './models';

export const DAY_LENGTH = 360;
const NODE_RESPAWN_SECONDS = 300;
const NODE_DRAW_DISTANCE = 200;

export const NODE_DEFS: Record<NodeKind, { hp: number; tier: number; drop: Item; qty: number; radius: number; label: string }> = {
  shroom: { hp: 30, tier: 0, drop: 'biomass', qty: 3, radius: 0.5, label: 'Fungal Stalk' },
  rock: { hp: 40, tier: 0, drop: 'regolith', qty: 3, radius: 1.0, label: 'Boulder' },
  ferrite: { hp: 60, tier: 1, drop: 'ferrite', qty: 2, radius: 1.1, label: 'Ferrite Vein' },
  crystal: { hp: 80, tier: 2, drop: 'crystal', qty: 2, radius: 0.8, label: 'Void Crystal' },
};

export interface ResourceNode {
  kind: NodeKind;
  x: number;
  z: number;
  hp: number;
  /** World time at which a depleted node regrows; null while standing. */
  respawnAt: number | null;
  obj: THREE.Group;
}

function pickNodeKind(r: number, roll: number): NodeKind {
  if (r < WASTES_RADIUS) {
    if (roll < 0.45) return 'shroom';
    if (roll < 0.8 || r < 40) return 'rock';
    return 'ferrite';
  }
  if (roll < 0.1) return 'shroom';
  if (roll < 0.4) return 'rock';
  if (roll < 0.7) return 'ferrite';
  return 'crystal';
}

export class World {
  readonly scene = new THREE.Scene();
  readonly nodes: ResourceNode[] = [];
  readonly lairs: Record<BossId, { x: number; z: number }>;
  private readonly beacons: Record<BossId, THREE.Mesh>;
  private readonly sun: THREE.DirectionalLight;
  private readonly hemi: THREE.HemisphereLight;
  private readonly stars: THREE.Points;
  private readonly skyDay = new THREE.Color(0x7b6fb0);
  private readonly skyNight = new THREE.Color(0x05060f);
  private readonly fog: THREE.Fog;

  constructor(readonly seed: number) {
    this.lairs = { brood_mother: lairPosition(seed, 'brood_mother'), queen: lairPosition(seed, 'queen') };
    this.fog = new THREE.Fog(this.skyDay.clone(), 60, 230);
    this.scene.fog = this.fog;
    this.scene.background = this.skyDay.clone();

    this.hemi = new THREE.HemisphereLight(0xb8a8ff, 0x3a2a40, 0.9);
    this.scene.add(this.hemi);
    this.sun = new THREE.DirectionalLight(0xfff0dd, 2);
    this.sun.castShadow = true;
    this.sun.shadow.mapSize.set(2048, 2048);
    const sc = this.sun.shadow.camera;
    sc.left = sc.bottom = -45;
    sc.right = sc.top = 45;
    sc.far = 200;
    this.scene.add(this.sun, this.sun.target);

    this.stars = this.makeStars();
    this.scene.add(this.stars);
    this.scene.add(this.makeGasGiant());
    this.scene.add(this.makeTerrain());

    const pod = makeCrashPod();
    this.scene.add(pod);
    const hive = makeHive();
    const nest = makeNest();
    this.beacons = { brood_mother: nest.beam, queen: hive.beam };
    const q = this.lairs.queen;
    hive.root.position.set(q.x, this.height(q.x, q.z) - 1, q.z);
    const m = this.lairs.brood_mother;
    nest.root.position.set(m.x, this.height(m.x, m.z), m.z);
    this.scene.add(hive.root, nest.root);

    this.spawnNodes();
  }

  height(x: number, z: number): number {
    return terrainHeight(this.seed, x, z);
  }

  /** Show a boss's sky beacon only while it is the next boss to hunt. */
  setBeacon(boss: BossId, visible: boolean): void {
    this.beacons[boss].visible = visible;
  }

  isNight(time: number): boolean {
    return this.sunElevation(time) < -0.05;
  }

  private sunElevation(time: number): number {
    return -Math.cos(((time % DAY_LENGTH) / DAY_LENGTH) * Math.PI * 2);
  }

  update(time: number, focus: THREE.Vector3): void {
    const phase = ((time % DAY_LENGTH) / DAY_LENGTH) * Math.PI * 2;
    const elevation = this.sunElevation(time);
    const daylight = THREE.MathUtils.smoothstep(elevation, -0.25, 0.35);
    const sky = this.skyNight.clone().lerp(this.skyDay, daylight);
    (this.scene.background as THREE.Color).copy(sky);
    this.fog.color.copy(sky);
    this.sun.intensity = 0.3 + 1.9 * daylight;
    this.hemi.intensity = 0.7 + 0.3 * daylight;
    (this.stars.material as THREE.PointsMaterial).opacity = 1 - daylight * 0.85;
    // Sun orbits around the focus so shadows stay crisp near the player.
    this.sun.position.set(focus.x + Math.sin(phase) * 60, focus.y + Math.max(elevation, 0.15) * 80, focus.z + 30);
    this.sun.target.position.copy(focus);
    this.stars.position.copy(focus);

    for (const node of this.nodes) {
      if (node.respawnAt !== null && time >= node.respawnAt) {
        node.respawnAt = null;
        node.hp = NODE_DEFS[node.kind].hp;
      }
      // Beyond the fog nothing is visible anyway; skipping draw calls keeps frame time flat.
      node.obj.visible = node.respawnAt === null && Math.hypot(node.x - focus.x, node.z - focus.z) < NODE_DRAW_DISTANCE;
    }
  }

  /** Apply damage to a node; returns the drop when the node breaks. */
  damageNode(node: ResourceNode, dmg: number, time: number): { item: Item; qty: number } | null {
    node.hp -= dmg;
    node.obj.rotation.z = (Math.random() - 0.5) * 0.15;
    if (node.hp > 0) return null;
    node.respawnAt = time + NODE_RESPAWN_SECONDS;
    node.obj.visible = false;
    const def = NODE_DEFS[node.kind];
    return { item: def.drop, qty: def.qty };
  }

  private spawnNodes(): void {
    const rand = mulberry32(this.seed * 7919 + 1);
    for (let i = 0; i < 1100; i++) {
      const x = (rand() * 2 - 1) * (WORLD_HALF - 8);
      const z = (rand() * 2 - 1) * (WORLD_HALF - 8);
      const roll = rand();
      const scale = rand();
      const r = Math.hypot(x, z);
      if (r < 10 || BOSS_IDS.some((b) => Math.hypot(x - this.lairs[b].x, z - this.lairs[b].z) < 14)) continue;
      const kind = pickNodeKind(r, roll);
      const obj = makeNode(kind, scale);
      obj.position.set(x, this.height(x, z), z);
      obj.rotation.y = scale * Math.PI * 2;
      this.scene.add(obj);
      this.nodes.push({ kind, x, z, hp: NODE_DEFS[kind].hp, respawnAt: null, obj });
    }
  }

  private makeTerrain(): THREE.Mesh {
    const size = WORLD_HALF * 2;
    const seg = 192;
    const geo = new THREE.PlaneGeometry(size, size, seg, seg);
    geo.rotateX(-Math.PI / 2);
    const pos = geo.attributes.position;
    const colors = new Float32Array(pos.count * 3);
    const wastes = new Float32Array(pos.count);
    const plainsLow = new THREE.Color(0x3c5a5e);
    const plainsHigh = new THREE.Color(0x6a5f8a);
    const wastesLow = new THREE.Color(0x5a2c2a);
    const wastesHigh = new THREE.Color(0x8a5a4a);
    const c = new THREE.Color();
    const c2 = new THREE.Color();
    for (let i = 0; i < pos.count; i++) {
      const x = pos.getX(i);
      const z = pos.getZ(i);
      const h = this.height(x, z);
      pos.setY(i, h);
      const t = THREE.MathUtils.clamp((h + 6) / 18, 0, 1);
      c.copy(plainsLow).lerp(plainsHigh, t);
      c2.copy(wastesLow).lerp(wastesHigh, t);
      const w = THREE.MathUtils.smoothstep(Math.hypot(x, z), WASTES_RADIUS - 15, WASTES_RADIUS + 15);
      c.lerp(c2, w);
      colors.set([c.r, c.g, c.b], i * 3);
      wastes[i] = w;
    }
    geo.setAttribute('color', new THREE.BufferAttribute(colors, 3));
    geo.setAttribute('wastes', new THREE.BufferAttribute(wastes, 1));
    geo.computeVertexNormals();
    const mat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.95, ...GROUND });
    // Cross-fade to the cracked wastes texture by the per-vertex zone weight; both maps share the terrain UVs.
    mat.onBeforeCompile = (shader) => {
      shader.uniforms.wastesMap = { value: WASTES_GROUND.map };
      shader.uniforms.wastesNormalMap = { value: WASTES_GROUND.normalMap };
      shader.uniforms.wastesUvScale = { value: WASTES_GROUND.map.repeat.x / GROUND.map.repeat.x };
      shader.vertexShader = shader.vertexShader
        .replace('#include <common>', '#include <common>\nattribute float wastes;\nvarying float vWastes;')
        .replace('#include <begin_vertex>', '#include <begin_vertex>\nvWastes = wastes;');
      shader.fragmentShader = shader.fragmentShader
        .replace('#include <common>', '#include <common>\nuniform sampler2D wastesMap;\nuniform sampler2D wastesNormalMap;\nuniform float wastesUvScale;\nvarying float vWastes;')
        .replace(
          '#include <map_fragment>',
          THREE.ShaderChunk.map_fragment.replace(
            'texture2D( map, vMapUv )',
            'mix( texture2D( map, vMapUv ), texture2D( wastesMap, vMapUv * wastesUvScale ), vWastes )',
          ),
        )
        .replace(
          '#include <normal_fragment_maps>',
          THREE.ShaderChunk.normal_fragment_maps.replace(
            'vec3 mapN = texture2D( normalMap, vNormalMapUv ).xyz',
            'vec3 mapN = mix( texture2D( normalMap, vNormalMapUv ).xyz, texture2D( wastesNormalMap, vNormalMapUv * wastesUvScale ).xyz, vWastes )',
          ),
        );
      if (!shader.fragmentShader.includes('wastesMap, vMapUv') || !shader.fragmentShader.includes('wastesNormalMap, vNormalMapUv')) {
        throw new Error('Terrain shader patch failed: three.js map/normal chunks changed; update makeTerrain');
      }
    };
    const m = new THREE.Mesh(geo, mat);
    m.receiveShadow = true;
    return m;
  }

  private makeStars(): THREE.Points {
    const rand = mulberry32(this.seed + 99);
    const n = 2500;
    const arr = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) {
      const u = rand() * 2 - 1;
      const theta = rand() * Math.PI * 2;
      const s = Math.sqrt(1 - u * u);
      arr.set([Math.cos(theta) * s * 900, Math.abs(u) * 900, Math.sin(theta) * s * 900], i * 3);
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(arr, 3));
    return new THREE.Points(
      geo,
      new THREE.PointsMaterial({ color: 0xffffff, size: 2, sizeAttenuation: false, transparent: true, fog: false, depthWrite: false }),
    );
  }

  private makeGasGiant(): THREE.Group {
    const canvas = document.createElement('canvas');
    canvas.width = 64;
    canvas.height = 256;
    const ctx = canvas.getContext('2d');
    if (!ctx) throw new Error('2D canvas context unavailable; cannot paint gas giant texture');
    const bands = ['#d9a066', '#b5653a', '#f2d0a0', '#8a4a3a', '#e8b880', '#c47a4a'];
    for (let y = 0; y < 256; y += 8) {
      ctx.fillStyle = bands[(y / 8 + (y % 24 === 0 ? 2 : 0)) % bands.length];
      ctx.fillRect(0, y, 64, 8);
    }
    const tex = new THREE.CanvasTexture(canvas);
    tex.colorSpace = THREE.SRGBColorSpace;
    const g = new THREE.Group();
    const planet = new THREE.Mesh(new THREE.SphereGeometry(140, 32, 24), new THREE.MeshBasicMaterial({ map: tex, fog: false }));
    const ring = new THREE.Mesh(
      new THREE.RingGeometry(180, 260, 64),
      new THREE.MeshBasicMaterial({ color: 0xe0c8a0, side: THREE.DoubleSide, transparent: true, opacity: 0.45, fog: false }),
    );
    ring.rotation.x = Math.PI / 2.4;
    g.add(planet, ring);
    g.position.set(-500, 380, -900);
    g.rotation.z = 0.35;
    return g;
  }
}
