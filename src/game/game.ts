// The running game: player controller, combat, harvesting, statuses, bosses, raids, HUD, persistence.
// Interactions live in interact.ts and build mode in building.ts; both drive this class.
import * as THREE from 'three';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { QUALITY } from './quality';
import { ResolutionGovernor } from './resolution';
import { AtmospherePass } from './atmosphere';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';
import { BOSS_INK, css, P, setSignals, signals } from './palette';
import { setHeldColours, World, DAY_LENGTH, type ResourceNode } from './world';
import { Enemies, type Enemy, type EnemyEvent } from './enemies';
import { ARMOR_TINT, disposeAll, disposeGeometry, makeCache, makeGearMesh, makeMarkerRing, PIECE_PART, SMOKE_FROM } from './models';
import { makePilot, type PilotParts } from './pilot';
import { Base, type BuiltPiece } from './base';
import { Sfx, type SfxName } from './audio';
import { Weather, WEATHER_NAMES } from './weather';
import { Hud } from '../ui/hud';
import { Panels, type CraftTab, type PanelActions } from '../ui/panels';
import { MapView, type Marker } from '../ui/map';
import { ACID_LEVEL, BIOME_NAMES, type Biome } from '../sim/terrain';
import { add, count, itemName, merge, pay, type Item } from '../sim/items';
import type { CoopSession } from './coop';
import type { Stroke } from '../net/protocol';
import { GEAR, isBroken, scaledBlock, scaledDamage, scaledHarvest, type Damage, type GearDef, type GearInstance, type Slot } from '../sim/gear';
import {
  activeGear, carryWeight, gearStaminaRegen, maxCarry, removeGear, equippedIn, hasEffect, isEncumbered, O2_PER_TANK, speedModifier, toggleEquip, totalArmor, wear,
  type Progress, addGear, newProgress, hasModule,
} from '../sim/progress';
import { BASE_O2, calmInput, newVitals, spendStamina, stepVitals, type Vitals } from '../sim/vitals';
import { emptyExtras, keepCharacter, NEW_WORLD_TIME, parseSave, SALVAGE_SPOT, SAVE_VERSION, SPAWN_Z, type MapPin, type SaveData, type Stats, type WorldState } from '../sim/save';
import { eat, foodBonus, isFood, stepFoods, type ActiveFood } from '../sim/food';
import { incomingDamage, PARRY_WINDOW, resistedDamage, scaleDamage } from '../sim/combat';
import { dropOnDeath, type DeathCache } from '../sim/death';
import { APEX_WAKE, BOSS_IDS, BOSS_INFO, type BossId } from '../sim/bosses';
import {
  analyse, apexSample, gainInsight, habitatText, hasInsight, INSIGHT_IDS, INSIGHTS, knowledgeOf, KNOWLEDGE_NAMES, observeKill, OBSERVED,
  research, resistText, scanKey, specimenCreature, TECH_NODES, threatOf, UNKNOWN_LIFEFORM, WEAK_POINT_MULT, type Branch, type InsightId, type Research,
} from '../sim/research';
import { CREATURES, type CreatureKind } from '../sim/creatures';
import { findLog, holderLog, LOG_IDS, type LogId } from '../sim/signal';
import { decodeExplored, encodeExplored, markExplored } from '../sim/explore';
import { ACTION_IDS, type Action, type Settings } from '../sim/settings';
import { damageMultiplier, raiseSkill, staminaMultiplier, type SkillId, type Skills, SKILLS } from '../sim/skills';
import { applyTimed, derived, effects, stepTimed, WET_LINGER, MORALE_DELAY, moraleDuration, type DerivedStatus, type Timed } from '../sim/status';
import { isSurface, pieceFootprint, PIECES, shapeOf } from '../sim/build';
import { applyBrush, blocksClimb, decodeEdits, editedChunks, encodeEdits, isPaved, TERRAFORM_MODES, type TerraformMode } from '../sim/terraform';
import { NEST_HP } from '../sim/poi';
import { Interactions } from './interact';
import { Building } from './building';
import { Dungeons } from './dungeon';
import { Grass } from './grass';
import { Fx } from './fx';
import { RecoveryDrones } from './drones';
import { Haulers } from './haulers';
import { Suit, SUIT_ENERGY } from './suit';
import { Pad, type PadTarget } from './gamepad';
import { Music, type Mood } from './music';
import { coldHeat, coolHeat, fireHeat, type Heat } from '../sim/heat';
import { EventDirector } from './director';
import { insideStation, inStation, Spaceflight, STATION_CEILING, type Ending } from './orbit';
import { PilotPose } from './pose';
import type { MotionLoop as LoopClip } from './creaturekit';
import { drink, isTonic, TONIC_COOLDOWN, UNBURDENED_CARRY } from '../sim/tonics';
import { CHEST_MAX_KINDS, fireTurret, isProcessor, processorBusy, TURRET_INTERVAL, TURRET_RANGE } from '../sim/stations';
import { windUniforms } from './wind';
import { VisorRain } from './visor';
import { Flyers } from './flyers';
import { buy, ORBIT_SHOP, sell, SHOP, type TradeResult } from '../sim/trader';
import { DUNGEONS, inPocket, WALL_HEIGHT_DUNGEON } from '../sim/dungeon';
import { HELD_O2_DRAIN, isHeld, podArea, wildness, type HeldArea } from '../sim/reclaim';

/** Save slots in localStorage; slot 1 has no suffix because it predates the other slots. */
export const SAVE_SLOTS = 3;
export function saveKey(slot: number): string {
  if (!Number.isInteger(slot) || slot < 1 || slot > SAVE_SLOTS) throw new Error(`No save slot ${slot}`);
  return slot === 1 ? 'outhold.save.v1' : `outhold.save.v1.slot${slot}`;
}
const WALK_SPEED = 5;
const SPRINT_SPEED = 8.5;
const JUMP_VELOCITY = 6.5;
const GRAVITY = 18;
export const PLAYER_RADIUS = 0.45;
const JUMP_STAMINA = 10;
const DODGE_STAMINA = 20;
const DODGE_TIME = 0.4;
const DODGE_SPEED = 9;
const ATTACK_COOLDOWN = 0.5;
/** The Terraformer works on the ground this far in front of you. */
const TERRAFORM_REACH = 2.4;
/** Keep the crash pod's pad intact. */
const POD_PAD_RADIUS = 7;
/** Seconds between sky-lighting refreshes (environment map + fog colour). */
const ENV_REFRESH_SECONDS = 2;
const MINIBOSS_BAR_RANGE = 16;
/** The visor reads out the nearest creature this close to the middle of your view. */
const TARGET_RANGE = 25;
const TARGET_CONE = 0.25;
const CREATURE_KINDS = Object.keys(CREATURES) as CreatureKind[];
/** The dust your feet kick up on each ground. */
const FOOT_DUST: Record<Biome, THREE.Color> = {
  plains: new THREE.Color(0.55, 0.5, 0.38), forest: new THREE.Color(0.42, 0.32, 0.45), marsh: new THREE.Color(0.35, 0.4, 0.24),
  frost: new THREE.Color(0.92, 0.96, 1), wastes: new THREE.Color(0.78, 0.56, 0.36), edge: new THREE.Color(0.7, 0.4, 0.8),
};
/** Ground cover regrows each time held ground moves this many metres. */
const HELD_COVER_STEP = 4;
const ACID_SPLASH = new THREE.Color(P.acid).multiplyScalar(0.55);
/** How deep you stand in an acid pool at most (metres): chest-deep, head well clear. */
const WADE_DEPTH = 1.1;
/** Chimney smoke shows within this distance (metres). */
const SMOKE_RANGE = 70;
const HEAVY_COOLDOWN = 1.0;
const BACKSTAB_MULT = 3;
const CAPE_TINT: Partial<Record<string, number>> = { hide_cape: 0xa07a58, spore_cape: 0x8a4f88, pelt_cape: 0xe8eef6, shard_cape: 0x9a62c8, thermal_cloak: P.ice };
const ATTACK_ARC = 1.1;
const AUTOSAVE_SECONDS = 15;
const RESPAWN_SECONDS = 3;
const EXPLORE_RADIUS = 40;
const MOUSE_SCALE = 0.0025;
const UNARMED: Damage = { blunt: 4 };
const SLED_SPEED = 14;
/** Build mode's fixed keys: rotate, dismantle, repair, category back and forward, and piece digits. */
const BUILD_KEYS = ['KeyR', 'KeyX', 'KeyV', 'KeyZ', 'KeyC', 'Digit1', 'Digit2', 'Digit3', 'Digit4', 'Digit5', 'Digit6', 'Digit7', 'Digit8', 'Digit9'];
/** Companions forage into crates this close to them. */
const FORAGE_CRATE_RANGE = 25;
/** Steepest climb (rise over run) the rover's wheels take. */
const ROVER_MAX_SLOPE = 0.9;
const STAMINA_REGEN_DELAY = 1;
const BLOOD = new THREE.Color(0.32, 0.05, 0.04);

/** A fresh world; `seed` picks the world (random when null). */
export function newSave(seed: number | null): SaveData {
  return {
    version: SAVE_VERSION,
    seed: seed ?? Math.floor(Math.random() * 1e9),
    player: { x: 0, y: null, z: SPAWN_Z },
    progress: newProgress(),
    skills: Object.fromEntries(Object.keys(SKILLS).map((s) => [s, 0])) as Skills,
    pieces: [],
    time: NEW_WORLD_TIME,
    bossesDefeated: [],
    caches: [],
    foods: [],
    explored: '',
    stats: { deaths: 0, kills: 0, crafted: 0 },
    ...emptyExtras(),
  };
}

/** A model's main surface colour (its first mesh), for the debris it leaves. */
function surfaceColor(obj: THREE.Object3D): THREE.Color {
  let found: THREE.Color | null = null;
  obj.traverse((o) => {
    if (found || !(o instanceof THREE.Mesh)) return;
    const m = (Array.isArray(o.material) ? o.material[0] : o.material) as THREE.MeshStandardMaterial;
    if (m.color) found = m.color.clone().multiplyScalar(m.map ? 0.5 : 1);
  });
  return found ?? new THREE.Color(0.5, 0.5, 0.5);
}

function angleDiff(a: number, b: number): number {
  return Math.abs(Math.atan2(Math.sin(a - b), Math.cos(a - b)));
}

export function el<T extends HTMLElement = HTMLElement>(id: string): T {
  const node = document.getElementById(id);
  if (!node) throw new Error(`Element #${id} missing from index.html`);
  return node as T;
}


export class Game {
  readonly renderer: THREE.WebGLRenderer;
  private readonly composer: EffectComposer;
  private readonly atmosphere: AtmospherePass;
  private readonly bloom: UnrealBloomPass;
  /** Holds the preset's frame rate by render scale; null when the preset keeps a fixed scale. */
  private governor: ResolutionGovernor | null = null;
  readonly camera = new THREE.PerspectiveCamera(65, 1, 0.1, 2500);
  readonly world: World;
  readonly enemies: Enemies;
  readonly base: Base;
  readonly weather: Weather;
  readonly hud = new Hud();
  readonly panels = new Panels();
  readonly map: MapView;
  readonly interactions: Interactions;
  readonly building: Building;
  readonly dungeons: Dungeons;
  readonly grass: Grass;
  readonly fx: Fx;
  private readonly drones = new RecoveryDrones(this);
  private readonly haulers = new Haulers(this);
  suit!: Suit;
  director!: EventDirector;
  flight!: Spaceflight;
  private pose!: PilotPose;
  /** Alternates the bare-handed jab between left and right. */
  private leftJab = false;
  progress: Progress;
  vitals: Vitals;
  skills: Skills;
  foods: ActiveFood[];
  caches: DeathCache[];
  readonly cacheMeshes = new Map<number, THREE.Group>();
  bossesDefeated: BossId[];
  stats: Stats;
  readonly explored: Uint8Array;
  time: number;
  timed: Timed;
  activeStatuses: DerivedStatus[] = [];
  /** Held ground as of the last base step: the pod's patch and every Reclaimer's. */
  heldGround: HeldArea[] = [podArea()];
  worldState: WorldState;
  pins: MapPin[];
  readonly hints: Set<string>;
  spawn: { x: number; z: number } | null;
  /** Who is playing, and the world's other pilots (kept as loaded; the menu switches between them). */
  private readonly pilot: string;
  private readonly bench: SaveData['bench'];

  /** A co-op session this game hosts or joined; null when playing alone. */
  coop: CoopSession | null = null;
  readonly pos = new THREE.Vector3();
  velY = 0;
  grounded = true;
  /** Seconds until the next footstep puff. */
  private stepDust = 0;
  facing = Math.PI;
  /** Camera starts behind the player, looking at the pod (camera behind on +z, clear of the hull). */
  camYaw = 0;
  camPitch = 0.35;
  /** Share of the full camera distance free of terrain (0.2 … 1). */
  private camReach = 1;
  readonly avatar: PilotParts;
  attackCd = 0;
  swing = 0;
  blocking = false;
  /** World time the block was raised, for parry timing. */
  blockStart = -10;
  dodgeT = 0;
  readonly dodgeDir = new THREE.Vector3();
  riding: BuiltPiece | null = null;
  /** A tamed, saddled mount you are sitting on. */
  ridingBeast: Enemy | null = null;
  private beastHeading = 0;
  terraformMode: TerraformMode = 'dig';
  /** Crouched: half speed, and creatures notice you from much closer (Ctrl toggles). */
  crouched = false;
  /** World time each stim can be taken again. Not saved: a reload resets the cooldowns. */
  private readonly tonicReady = new Map<Item, number>();
  private readonly turretCooldown = new Map<BuiltPiece, number>();
  private readonly headLamp = new THREE.PointLight(P.cream, 0, 26, 1.2);
  private readonly brushRing = makeMarkerRing(1.8, P.mint);
  sledSpeed = 0;
  /** Seconds spent in a pressurised habitat since Morale last lifted. */
  private moraleTimer = 0;
  /** Stamina regen pauses briefly after any spend (Valheim), so you can't swing forever. */
  private staminaPause = 0;
  private lastStamina = 100;

  readonly keys = new Set<string>();
  mouseDown = false;
  deadFor: number | null = null;
  lastHitBy = 'suffocation';
  private saveTimer = AUTOSAVE_SECONDS;
  private exploreTimer = 0;
  private reclaimTimer = 0;
  private resonatorTimer = 0;
  private exhaustedMsgAt = -10;
  readonly pad = new Pad();
  private readonly music: Music;
  /** The pad's attack trigger was down last frame (a press places in build mode). */
  private padAttack = false;
  private padBlock = false;
  /** The hand weapon's heat (energy weapons). */
  heat: Heat = coldHeat();
  /** This frame's step, for things that act per frame from event handlers (a held beam). */
  private frameDt = 0;
  private wasNight: boolean;
  private panelRefresh = 0;
  craftTab: CraftTab = 'craft';
  researchTab: Branch = 'suit';
  private researchUplink = false;
  private tradingInOrbit = false;
  /** Station piece whose panel is open (smelter, chest…). */
  openStation: BuiltPiece | null = null;
  paused = false;
  /** Set when we release pointer lock ourselves (panels), so the async unlock event doesn't pause. */
  intentionalUnlock = false;

  constructor(
    private readonly canvas: HTMLCanvasElement,
    save: SaveData,
    /** The localStorage key this world saves to. */
    private readonly saveKey: string,
    private settings: Settings,
    private readonly sfx: Sfx,
    private readonly onVictory: (stats: Stats, days: number, ending: Ending, logs: number) => void,
    private readonly onPause: () => void,
  ) {
    // No multisampled canvas: on an integrated GPU it cost about 40 % of Low's frame rate, and the post-processed
    // presets draw a single full-screen quad to it, which gains nothing from it.
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: false });
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 0.9;
    // Count a whole frame's passes, not just the last one; the frame loop resets it.
    this.renderer.info.autoReset = false;

    this.world = new World(save.seed);
    // Post: a soft bloom lets glows glow, then tone mapping. (Screen-space AO cost 30 fps on an integrated GPU;
    // the baked AO in every texture set carries that job instead.)
    // The scene renders into a target with depth, so the atmosphere pass can put air between you and the world.
    // The composer ping-pongs between two targets, so each gets its own depth: sharing one makes a feedback loop.
    const target = new THREE.WebGLRenderTarget(innerWidth, innerHeight, { type: THREE.HalfFloatType, depthTexture: new THREE.DepthTexture(innerWidth, innerHeight) });
    this.composer = new EffectComposer(this.renderer, target);
    this.composer.renderTarget2.depthTexture = new THREE.DepthTexture(innerWidth, innerHeight);
    this.composer.addPass(new RenderPass(this.world.scene, this.camera));
    this.atmosphere = new AtmospherePass();
    this.composer.addPass(this.atmosphere);
    // Only real glows bloom: the scene is HDR, and a threshold under the sky's brightness veils everything in white.
    this.bloom = new UnrealBloomPass(new THREE.Vector2(innerWidth, innerHeight), 0.5, 0.5, 2);
    this.composer.addPass(this.bloom);
    this.composer.addPass(new OutputPass());
    const edits = decodeEdits(save.terrain);
    this.world.setEdits(edits, editedChunks(edits));
    this.brushRing.visible = false;
    // Drawn over the ground it marks, so bumps and pits never hide it.
    (this.brushRing.material as THREE.Material).depthTest = false;
    this.brushRing.renderOrder = 2;
    this.world.scene.add(this.brushRing);
    this.enemies = new Enemies(this.world);
    this.enemies.onFootfall = (x, z, size) => {
      const d = Math.hypot(x - this.pos.x, z - this.pos.z);
      if (d > 60) return;
      this.fx.puff(new THREE.Vector3(x, this.world.height(x, z) + 0.1, z), FOOT_DUST[this.world.biome(x, z)], 2, size * 0.35);
      if (d < size * 6) this.kick(0.015 * size * (1 - d / (size * 6)));
    };
    this.fx = new Fx(this.world.scene, (x, z, y) => this.base.groundHeight(x, z, y));
    this.base = new Base(this.world, (obj) => this.fx.collapse(obj, surfaceColor(obj), () => disposeGeometry(obj)));
    this.weather = new Weather(this.world.scene);
    this.flyers = new Flyers(this.world.scene, (x, z) => this.world.height(x, z));
    this.map = new MapView(this.world.seed, this.world.radius + 40, this.world.radius, (x, z) => this.world.height(x, z), (x, z) => this.world.biome(x, z));
    this.map.onPin = (x, z, remove) => this.pin(x, z, remove);
    this.progress = save.progress;
    this.skills = save.skills;
    this.time = save.time;
    this.bossesDefeated = [...save.bossesDefeated];
    this.stats = { ...save.stats };
    this.foods = save.foods;
    this.timed = save.statuses;
    this.worldState = { ...save.world };
    this.pins = [...save.pins];
    this.hints = new Set(save.hints);
    this.spawn = save.spawn;
    this.pilot = save.pilot;
    this.bench = save.bench;
    this.caches = [];
    for (const c of save.caches) this.addCache(c);
    this.explored = decodeExplored(save.explored);
    this.vitals = newVitals(this.maxOxygen());
    this.wasNight = this.world.isNight(this.time);

    this.avatar = makePilot();
    this.pose = new PilotPose(this.avatar.root);
    this.suit = new Suit(this);
    this.director = new EventDirector(this);
    this.flight = new Spaceflight(this);
    this.world.scene.add(this.avatar.root);
    // The suit's head lamp. Always in the scene (lights changing count would recompile every shader); lit underground.
    this.headLamp.position.set(0, 2.8, 1.4);
    this.avatar.root.add(this.headLamp);
    this.refreshGearVisuals();

    for (const p of save.pieces) {
      const built = this.base.add({ kind: p.kind, x: p.x, z: p.z, rot: p.rot }, p.hp, p.y, p.state);
      if (p.open) this.base.toggleDoor(built);
    }
    this.world.restoreDepleted(save.world.depleted);
    this.base.settle();
    for (const rt of this.world.pois) {
      if (this.worldState.looted.includes(rt.poi.id)) this.world.setCrateLooted(rt);
      if (this.worldState.nests.includes(rt.poi.id)) this.world.setNestDestroyed(rt);
      else if (rt.poi.kind === 'nest') rt.nestHp = NEST_HP;
      if (this.worldState.vaults.includes(rt.poi.id)) this.world.setVaultOpen(rt);
    }
    this.enemies.restoreTamed(save.tamed);
    const { x, y, z } = save.player;
    this.pos.set(x, 0, z);
    this.pos.y = this.base.groundHeight(x, z, y ?? this.world.height(x, z) + 0.5);
    this.updateBeacons();
    this.music = new Music(sfx);

    this.interactions = new Interactions(this);
    this.building = new Building(this);
    this.dungeons = new Dungeons(this);
    // No grass on paving, underground, or under anything built.
    this.grass = new Grass(this.world, (x, z) =>
      inPocket(x) || isPaved(this.world.edits, x, z) || this.base.nearest(x, z, 1.6, (p) => pieceFootprint(p.data).solid || isSurface(p.data.kind)) !== null);
    this.applySettings(settings);
    const underground = this.world.siteAt(this.pos.x, this.pos.z);
    if (underground) this.dungeons.resume(underground);
    this.bindInput();
    this.resize();
    addEventListener('resize', () => this.resize());
    addEventListener('beforeunload', () => this.save());
    this.hud.show();
    this.hud.message('Pod systems online. Oxygen bubble active.');
    const salvage = this.caches.find((c) => c.x === SALVAGE_SPOT.x && c.z === SALVAGE_SPOT.z);
    if (salvage) this.hint('landing', 'New landing site, pilot. Your old base didn\'t survive the move: its materials are in the salvage crate beside the pod [E]. Build a sealed, powered habitat, then a Reclaimer on its network to hold the ground around it.');
    else this.hint('start', 'Welcome back, pilot. Chop fungal stalks for biomass, break boulders for regolith, pick up shard flint [E]; the pod fabricator [E] makes gear. Scan everything new with your visor (C): survey data buys research at a Survey Lab.');
  }

  start(): void {
    const clock = new THREE.Clock();
    let envTimer = 0;
    const fps = el('fps');
    let fpsFrames = 0;
    let fpsSince = performance.now();
    let lastFrame = performance.now();
    const frame = () => {
      let dt = Math.min(clock.getDelta(), 0.05);
      // Hit-stop: a landed blow holds the world for a few frames, so it feels like it connected.
      if (this.hitStop > 0) {
        this.hitStop -= dt;
        dt *= 0.08;
      }
      this.renderer.info.reset();
      const now = performance.now();
      const real = (now - lastFrame) / 1000;
      lastFrame = now;
      // A long gap is a hidden tab or a stall, not the preset running slow.
      if (real < 0.5 && this.governor?.frame(real)) this.setRenderScale(this.governor.scale);
      fps.hidden = !this.settings.showFps;
      fpsFrames++;
      if (now - fpsSince >= 500) {
        fps.textContent = `${Math.round((fpsFrames * 1000) / (now - fpsSince))} fps · ${this.settings.quality} · ${Math.round(this.renderer.getPixelRatio() * 100)}% scale`;
        fpsFrames = 0;
        fpsSince = now;
      }
      // Others keep playing while your menu is open, so a co-op world never stops.
      if (!this.paused || this.coop) this.update(dt);
      // Underground and in orbit the sun is off; skip its shadow pass instead of drawing everything twice.
      this.renderer.shadowMap.autoUpdate = !inPocket(this.pos.x);
      envTimer -= dt;
      if (envTimer <= 0) {
        envTimer = ENV_REFRESH_SECONDS;
        this.world.updateEnvironment(this.renderer);
      }
      const q = QUALITY[this.settings.quality];
      if (q.air || q.bloom) {
        this.atmosphere.enabled = this.world.scene.fog === null;
        this.atmosphere.update(this.camera, this.world.air);
        this.composer.render(dt);
      }
      else this.renderer.render(this.world.scene, this.camera);
      requestAnimationFrame(frame);
    };
    frame();
  }

  lockPointer(): void {
    // Pointer lock can be refused (no user gesture, headless); the game still runs without it.
    this.canvas.requestPointerLock()?.catch?.(() => undefined);
  }

  releasePointer(): void {
    if (document.pointerLockElement !== this.canvas) return;
    this.intentionalUnlock = true;
    document.exitPointerLock();
  }

  pause(): void {
    this.paused = true;
    this.keys.clear();
    this.mouseDown = false;
    this.blocking = false;
    this.save();
  }

  resume(): void {
    this.paused = false;
    this.keys.clear();
    this.mouseDown = false;
    this.blocking = false;
    this.lockPointer();
  }

  /** Is the key bound to `action` held (or the gamepad pressing it)? */
  held(action: Action): boolean {
    return this.keys.has(this.settings.keys[action]) || this.pad.held(action);
  }

  applySettings(s: Settings): void {
    this.settings = s;
    this.camera.fov = s.fov;
    this.camera.updateProjectionMatrix();
    this.sfx.setVolume(s.volume);
    this.sfx.setMusicVolume(s.music);
    document.documentElement.style.setProperty('--ui-scale', String(s.uiScale));
    setSignals(s.palette);
    const root = document.documentElement.style;
    root.setProperty('--hp', css(signals.health));
    root.setProperty('--st', css(signals.stamina));
    root.setProperty('--o2', css(signals.oxygen));
    root.setProperty('--accent', css(signals.accent));
    root.setProperty('--accent2', css(signals.accent2));
    setHeldColours(signals);
    this.grass.regrow();
    const q = QUALITY[s.quality];
    const max = Math.min(devicePixelRatio, q.maxPixelRatio);
    this.governor = q.targetFps === null ? null : new ResolutionGovernor(Math.min(max, q.minPixelRatio), max, q.targetFps);
    this.setRenderScale(max);
    this.world.atmosphereOn = q.air;
    this.bloom.enabled = q.bloom;
    this.world.setShadowMap(q.shadowMap);
    this.world.setTerrainTiles(q.terrainTiles);
    this.world.setTerrainNormals(q.terrainNormals);
    this.world.setViewDistance(q.viewDistance);
    this.grass.setDensity(q.grass);
    this.weather.setMoteShare(q.motes);
  }

  play(name: SfxName): void {
    this.sfx.play(name);
  }

  /** ORRA, the ship's AI, logs each tip once per world. */
  hint(id: string, text: string): void {
    if (this.hints.has(id)) return;
    this.hints.add(id);
    this.hud.showHint(text, `D${this.day()} ${this.clock()}`);
  }

  day(): number {
    return Math.floor(this.time / DAY_LENGTH) + 1;
  }

  /** Local time on the planet's 24-hour clock. */
  clock(): string {
    const phase = (this.time % DAY_LENGTH) / DAY_LENGTH;
    return `${String(Math.floor(phase * 24)).padStart(2, '0')}:${String(Math.floor((phase * 24 * 60) % 60)).padStart(2, '0')}`;
  }

  // ---------- frame update ----------

  private update(dt: number): void {
    this.time += dt;
    this.pad.update(dt, this.padTarget(), this.settings.sensitivity, this.settings.invertY);
    this.frameDt = dt;
    // A held beam keeps firing, so it doesn't cool while it does.
    if (!(this.mouseDown && GEAR[this.weapon()?.id ?? 'multitool'].energy?.kind === 'beam')) this.heat = coolHeat(this.heat, dt);
    if (this.deadFor !== null) {
      this.deadFor -= dt;
      if (this.deadFor <= 0) this.respawn();
    } else {
      this.updatePlayer(dt);
    }

    const biome = this.world.biome(this.pos.x, this.pos.z);
    // Dungeons still have air: their old scrubbers run (a plan deviation; see the phase 1 notes).
    this.music.update(this.mood(biome));
    const breathable = inPocket(this.pos.x) || this.base.isBreathable(this.pos.x, this.pos.z, this.pos.y);
    if (this.deadFor === null) this.updateSurvival(dt, biome, breathable);
    this.suit.update(dt, this.activeStatuses.includes('pressurised'));

    // A guest's stations run on the host; their states arrive with its updates.
    if (this.coop?.role !== 'guest') this.base.step(dt, this.world.sunlight, this.director.ion);
    this.base.animate(this.time, dt, this.world.air.sunDir);
    this.emitSmoke(dt);
    // A working Reclaimer nearby breathes in time with its vents (their swell, Base.animate).
    this.reclaimTimer -= dt;
    if (this.reclaimTimer <= 0) {
      this.reclaimTimer = (Math.PI * 2) / 2.2;
      if (this.base.nearest(this.pos.x, this.pos.z, 16, (p) => p.data.kind === 'reclaimer' && this.base.reclaiming(p))) this.play('reclaim');
    }
    this.updateHeld();
    if (this.coop?.role === 'guest') {
      // The host runs creatures, events and Apexes; a guest shows them.
      this.coop.update(dt);
    } else {
      this.stepTurrets(dt);
      this.wakeApexes();
      this.director.update(dt);
      this.enemies.update(this.enemyContext(dt), this.world.pois.map((rt) => ({ poi: rt.poi, alive: rt.poi.kind !== 'nest' || rt.nestHp > 0 })));
      this.coop?.update(dt);
    }
    this.dungeons.update(dt);
    // No weather underground; the surface's keeps its state for when you come back up.
    this.world.fogDensity = inPocket(this.pos.x) ? 0 : this.weather.update(dt, biome, this.pos, this.time);
    this.weather.updateMotes(biome, this.pos, this.time, this.world.daylight, !inPocket(this.pos.x));
    this.flyers.update(dt, this.time, this.pos, biome, this.world.daylight < 0.25, !inPocket(this.pos.x));
    // Rain reaches the visor outdoors, not under a roof or underground.
    const sheltered = inPocket(this.pos.x) || this.base.roomAt(this.pos.x, this.pos.y, this.pos.z) !== null;
    this.visor.update(dt, this.weather.wetting && !sheltered ? 1 : 0);
    this.world.update(this.time, this.pos, dt);
    this.grass.update(this.pos, this.time, this.world.daylight);
    this.grass.setPushers(this.pushers());
    this.fx.update(dt);
    this.drones.update(dt, this.time);
    this.haulers.update(dt, this.time);
    this.updateNight();
    this.building.update();
    this.updateCamera();

    this.exploreTimer -= dt;
    if (this.exploreTimer <= 0) {
      this.exploreTimer = 0.5;
      if (!inPocket(this.pos.x)) {
        markExplored(this.explored, this.pos.x, this.pos.z, EXPLORE_RADIUS);
        this.discoveryHints(biome);
      }
    }
    this.updateHud(breathable, biome);

    this.saveTimer -= dt;
    if (this.saveTimer <= 0) {
      this.saveTimer = AUTOSAVE_SECONDS;
      this.save();
    }
  }

  private enemyContext(dt: number) {
    return {
      dt,
      time: this.time,
      player: this.pos,
      playerAlive: this.deadFor === null,
      playerCalm: !this.isSprinting() && this.swing <= 0,
      others: this.coop?.role === 'host' ? this.coop.targets() : [],
      stealth: this.stealth(),
      isBreathable: (x: number, z: number) => this.base.isBreathable(x, z, this.world.height(x, z)),
      isHeld: (x: number, z: number) => isHeld(this.heldGround, x, z),
      wildness: (x: number, z: number) => wildness(this.heldGround, x, z),
      resolveCollision: (x: number, z: number, r: number, feet: number) => this.collide(x, z, r, feet),
      pieceNear: (x: number, z: number, range: number) => this.base.nearest(x, z, range, (p) => !p.open && pieceFootprint(p.data).solid),
      hitPiece: (p: BuiltPiece, dmg: number, attacker: Enemy) => this.hitPiece(p, dmg, attacker),
      hitPlayer: (dmg: Damage, by: string, attacker: Enemy | null) => this.hitPlayer(dmg, by, attacker),
      poisonPlayer: (s: number) => this.poison(s, true),
      event: (e: EnemyEvent) => this.onEnemyEvent(e),
      forage: (e: Enemy, items: Partial<Record<Item, number>>) => this.storeForage(e, items),
    };
  }

  collide(x: number, z: number, r: number, feet: number): { x: number; z: number } {
    const a = this.base.resolveCollision(x, z, r, feet);
    return this.world.resolveCollision(a.x, a.z, r);
  }

  isSprinting(): boolean {
    const moving = (['forward', 'back', 'left', 'right'] as const).some((a) => this.held(a));
    return this.deadFor === null && !this.riding && !this.ridingBeast && !this.panels.open && !this.blocking && moving && this.held('sprint') &&
      this.vitals.stamina > 1 && !isEncumbered(this.progress, this.carryBonus());
  }

  private updatePlayer(dt: number): void {
    if (this.riding) return this.updateSled(dt);
    if (this.ridingBeast) return this.updateBeast(dt);
    if (this.suit.reel(dt)) {
      this.avatar.animator.setLoop('run');
      this.avatar.animator.update(dt);
      this.placeAvatar();
      return;
    }
    const fwd = new THREE.Vector3(-Math.sin(this.camYaw), 0, -Math.cos(this.camYaw));
    const right = new THREE.Vector3(Math.cos(this.camYaw), 0, -Math.sin(this.camYaw));
    const move = new THREE.Vector3();
    if (!this.panels.open) {
      if (this.held('forward')) move.add(fwd);
      if (this.held('back')) move.sub(fwd);
      if (this.held('right')) move.add(right);
      if (this.held('left')) move.sub(right);
    }
    let moving = move.lengthSq() > 0;
    const sprinting = this.isSprinting();
    if (sprinting) this.crouched = false;
    const servo = hasModule(this.progress, 'servo');
    let speed = sprinting ? SPRINT_SPEED * (servo ? 1.1 : 1) : this.blocking || this.crouched ? WALK_SPEED * 0.5 : WALK_SPEED;
    if (this.crouched && moving && this.enemies.list.some((e) => !e.alert && !e.tamed && Math.hypot(e.x - this.pos.x, e.z - this.pos.z) < 15)) this.train('sneak', dt * 0.3);
    speed *= 1 + speedModifier(this.progress);
    if (isEncumbered(this.progress, this.carryBonus())) speed *= 0.6;
    if (this.world.inAcid(this.pos.x, this.pos.z)) speed *= 0.6;
    if (this.dodgeT > 0) {
      this.dodgeT -= dt;
      move.copy(this.dodgeDir);
      speed = DODGE_SPEED;
      moving = true;
    }
    if (moving) {
      move.normalize();
      const next = this.collide(this.pos.x + move.x * speed * dt, this.pos.z + move.z * speed * dt, PLAYER_RADIUS, this.pos.y);
      // Dungeon interiors live outside the map (pocket space); their walls keep you in instead.
      const underground = inPocket(this.pos.x);
      const nx = underground ? next.x : THREE.MathUtils.clamp(next.x, -this.world.radius - 38, this.world.radius + 38);
      const nz = underground ? next.z : THREE.MathUtils.clamp(next.z, -this.world.radius - 38, this.world.radius + 38);
      // Dug and raised walls can't be walked up; a jump that already carries your feet over the lip can.
      const toGround = this.world.height(nx, nz);
      const wall = blocksClimb(this.world.height(this.pos.x, this.pos.z), toGround, Math.hypot(nx - this.pos.x, nz - this.pos.z),
        this.world.edited(this.pos.x, this.pos.z) || this.world.edited(nx, nz));
      if (!wall || this.pos.y >= toGround - 0.05) {
        this.pos.x = nx;
        this.pos.z = nz;
      }
      if (this.dodgeT <= 0) {
        const target = this.blocking ? this.camYaw + Math.PI : Math.atan2(move.x, move.z);
        this.facing += Math.atan2(Math.sin(target - this.facing), Math.cos(target - this.facing)) * Math.min(1, dt * 12);
      }
    } else if (this.blocking) {
      this.facing = this.camYaw + Math.PI;
    }
    // The void storm shoves you back toward the world.
    const r = Math.hypot(this.pos.x, this.pos.z);
    if (r > this.world.radius && !inPocket(this.pos.x)) {
      const push = Math.min(12, (r - this.world.radius) * 0.8 + 3) * dt;
      this.pos.x -= (this.pos.x / r) * push;
      this.pos.z -= (this.pos.z / r) * push;
    }

    this.suit.thrust(dt);
    this.velY -= GRAVITY * this.world.gravityAt(this.pos.x, this.pos.z) * dt;
    this.pos.y += this.velY * dt;
    const outdoors = !inPocket(this.pos.x);
    const inAcid = outdoors && this.world.inAcid(this.pos.x, this.pos.z);
    // Deep pools are waded chest-deep, never walked along the bottom out of sight.
    const ground = Math.max(this.base.groundHeight(this.pos.x, this.pos.z, this.pos.y), inAcid ? ACID_LEVEL - WADE_DEPTH : -Infinity);
    const wasAirborne = !this.grounded;
    this.grounded = this.pos.y <= ground;
    if (this.grounded && wasAirborne && this.velY < -5) {
      this.pose.land();
      if (inAcid) this.fx.splash(this.pos.clone(), ACID_SPLASH, 1.2);
      else if (outdoors) this.fx.puff(this.pos.clone(), FOOT_DUST[this.world.biome(this.pos.x, this.pos.z)], 6, 1.1);
    }
    if (this.grounded) {
      this.pos.y = ground;
      this.velY = 0;
    }
    // Running feet kick up dust (snow in the frost); walking is too light to.
    this.stepDust -= dt;
    if (this.grounded && moving && inAcid && this.stepDust <= 0) {
      // Wading: every step splashes, walking or running.
      this.stepDust = 0.28;
      this.fx.splash(this.pos.clone(), ACID_SPLASH, 0.5);
    } else if (this.grounded && moving && speed > WALK_SPEED && outdoors && this.stepDust <= 0) {
      this.stepDust = 0.3;
      this.fx.puff(this.pos.clone(), FOOT_DUST[this.world.biome(this.pos.x, this.pos.z)], 1, 0.6);
    }
    // In the cold, your breath fogs the air in front of the helmet now and then.
    this.breathTimer -= dt;
    if (this.breathTimer <= 0) {
      this.breathTimer = 2.4 + Math.random() * 1.2;
      const cold = outdoors && (this.world.biome(this.pos.x, this.pos.z) === 'frost' || this.activeStatuses.includes('cold') || this.activeStatuses.includes('freezing'));
      const head = this.avatar.root.getObjectByName('Head');
      if (cold && head && this.deadFor === null) {
        const forward = new THREE.Vector3(Math.sin(this.facing), 0, Math.cos(this.facing));
        this.fx.breath(head.localToWorld(new THREE.Vector3(0, 0.02, 0.17)), forward);
      }
    }

    this.attackCd -= dt;
    this.swing = Math.max(0, this.swing - dt);
    if (this.mouseDown && !this.building.active && !this.panels.open && !this.blocking && this.attackCd <= 0) this.attack(false);

    const anim = this.avatar.animator;
    anim.setLoop(this.loopClip(moving && this.dodgeT <= 0, sprinting, move), moving ? speed / (sprinting ? SPRINT_SPEED : WALK_SPEED) : 1);
    // Lean into turns: how fast the facing swung this frame.
    const swung = Math.atan2(Math.sin(this.facing - this.lastFacing), Math.cos(this.facing - this.lastFacing));
    this.lastFacing = this.facing;
    if (dt > 0) anim.turn?.(swung / dt);
    anim.update(dt);
    this.placeAvatar();
    this.pose.apply(dt, { crouched: this.crouched, look: this.camYaw + Math.PI - this.facing });
    // The lamp lights underground, and comes on outdoors as night falls, so you can see yourself and the path.
    this.headLamp.intensity = inPocket(this.pos.x) ? 30 : 14 * (1 - THREE.MathUtils.smoothstep(this.world.daylight, 0.05, 0.3));
    this.updateBrushRing();
  }

  /** Which looping clip fits: armed stances at rest, and strafing or backing off while the guard faces the camera. */
  private loopClip(moving: boolean, sprinting: boolean, move: THREE.Vector3): LoopClip {
    if (!moving) {
      const def = this.weapon() ? GEAR[(this.weapon() as GearInstance).id] : null;
      return def?.ammo || def?.energy ? 'idle_gun' : def?.damage ? 'idle_armed' : 'idle';
    }
    if (sprinting) return 'run';
    // The body faces where it walks unless blocking; then the step's direction relative to the body picks the clip.
    const rel = Math.atan2(move.x, move.z) - this.facing;
    if (Math.cos(rel) > 0.5) return 'move';
    if (Math.cos(rel) < -0.5) return 'run_back';
    return Math.sin(rel) > 0 ? 'run_left' : 'run_right';
  }

  /** Reach out with a hand: chests, animals, eating. */
  gesture(): void {
    this.avatar.animator.play('interact', 1.4);
  }

  /** Bend down and take something from the ground. */
  pickUp(): void {
    this.gesture();
    this.pose.pickup();
  }

  /** Where the right hand is, for pickups flying into it. */
  handPosition(): THREE.Vector3 {
    return this.avatar.tool.getWorldPosition(new THREE.Vector3());
  }

  private bleed(e: Enemy, n: number): void {
    this.fx.chips(e.obj.position.clone().add(new THREE.Vector3(0, e.def.height * 0.6, 0)), BLOOD, n, { power: 2.5, size: 0.05 });
  }

  private terraformerInHand(): boolean {
    return this.weapon()?.id === 'terraformer' && !this.building.active;
  }

  private brushPoint(): { x: number; z: number } {
    const f = this.camYaw + Math.PI;
    return { x: this.pos.x + Math.sin(f) * TERRAFORM_REACH, z: this.pos.z + Math.cos(f) * TERRAFORM_REACH };
  }

  private updateBrushRing(): void {
    this.brushRing.visible = this.terraformerInHand() && !this.panels.open;
    if (!this.brushRing.visible) return;
    this.hint('terraform', 'Terraformer: LMB shapes the ground inside the ring, T switches dig / raise / level / pave. Creatures can\'t climb walls you dig: a moat 2 m deep keeps raids out.');
    const p = this.brushPoint();
    this.brushRing.position.set(p.x, this.world.height(p.x, p.z) + 0.08, p.z);
  }

  private terraform(g: GearInstance): void {
    const mode = this.terraformMode;
    const costs = mode === 'raise' || mode === 'pave';
    if (costs && count(this.progress.inventory, 'regolith') < 1) return this.hud.message(`${mode === 'raise' ? 'Raising' : 'Paving'} needs regolith.`);
    const spent = spendStamina(this.vitals, GEAR.terraformer.stamina ?? 5);
    if (!spent) return this.hud.message('Too exhausted to dig.');
    const p = this.brushPoint();
    const stroke: Stroke = { mode, x: p.x, z: p.z, target: this.world.height(this.pos.x, this.pos.z) };
    this.attackCd = ATTACK_COOLDOWN;
    this.vitals = spent;
    this.swing = 0.3;
    this.avatar.animator.play('attack', 1.6);
    this.facing = this.camYaw + Math.PI;
    this.wearGear(g.uid, 1);
    this.play('harvest');
    // A guest's stroke lands when the host relays it, in the host's order, so every copy of the ground agrees.
    if (this.coop?.role === 'guest') return this.coop.requestStroke(stroke);
    if (this.shapeGround(stroke)) this.strokePaid(mode);
    else this.hud.message(this.world.inAcid(p.x, p.z) ? 'Acid eats anything you shape here.' : 'Nothing to shape here.');
  }

  /** Apply one terraformer stroke to the ground; false (with a reason shown) if it changed nothing. */
  shapeGround(stroke: Stroke): boolean {
    const result = applyBrush(this.world.edits, {
      ...stroke,
      base: (x, z) => this.world.baseHeight(x, z),
      blocked: (x, z) => this.world.inAcid(x, z) || Math.hypot(x, z) < POD_PAD_RADIUS,
    });
    if (this.coop?.role === 'host') this.coop.stroke(stroke);
    if (result.changed === 0) return false;
    this.world.setEdits(result.edits, result.chunks);
    this.grass.invalidate(stroke.x, stroke.z, 3);
    return true;
  }

  /** Your own stroke changed the ground: digging yields regolith, raising and paving spend it. */
  strokePaid(mode: TerraformMode): void {
    if (mode === 'dig') this.gain('regolith', 1);
    if (mode === 'raise' || mode === 'pave') this.progress = { ...this.progress, inventory: pay(this.progress.inventory, { regolith: 1 }) };
  }

  private placeAvatar(): void {
    this.avatar.root.position.set(this.pos.x, this.pos.y, this.pos.z);
    this.avatar.root.rotation.y = this.facing;
    // Raising a guard: the shield (or the weapon, without one) swings across the body.
    this.avatar.offhand.rotation.y = this.blocking ? -0.9 : 0;
  }

  private updateSled(dt: number): void {
    const sled = this.riding;
    if (!sled || sled.state?.kind !== 'sled') throw new Error('Riding something that is not a sled');
    if (!this.panels.open) {
      if (this.held('left')) sled.state = { ...sled.state, heading: sled.state.heading + dt * 1.8 };
      if (this.held('right')) sled.state = { ...sled.state, heading: sled.state.heading - dt * 1.8 };
      const want = this.held('forward') ? SLED_SPEED : this.held('back') ? -SLED_SPEED * 0.4 : 0;
      this.sledSpeed += (want - this.sledSpeed) * Math.min(1, dt * 1.5);
    }
    const h = sled.state.heading;
    let next = this.collide(sled.data.x + Math.sin(h) * this.sledSpeed * dt, sled.data.z + Math.cos(h) * this.sledSpeed * dt, 1.1, sled.obj.position.y);
    // Wheels take reasonable slopes, not cliffs.
    const climb = this.world.height(next.x, next.z) - this.world.height(sled.data.x, sled.data.z);
    const run = Math.hypot(next.x - sled.data.x, next.z - sled.data.z);
    if (run > 1e-4 && climb / run > ROVER_MAX_SLOPE) {
      next = { x: sled.data.x, z: sled.data.z };
      this.sledSpeed *= 0.5;
    }
    const lights = sled.obj.getObjectByName(PIECE_PART.lit);
    if (lights) lights.visible = this.world.isNight(this.time) || inPocket(this.pos.x);
    const r = Math.hypot(next.x, next.z);
    const k = r > this.world.radius - 2 ? (this.world.radius - 2) / r : 1;
    this.base.moveRover(sled, next.x * k, next.z * k, h);
    this.pos.set(sled.data.x, sled.obj.position.y + 0.7, sled.data.z);
    this.facing = h;
    this.velY = 0;
    this.grounded = true;
    this.placeAvatar();
  }

  private updateSurvival(dt: number, biome: Biome, breathable: boolean): void {
    // Hazards from where you stand.
    const wading = this.world.inAcid(this.pos.x, this.pos.z) && !this.riding && !this.ridingBeast;
    const filter = hasEffect(this.progress, 'filter');
    const outdoors = !inPocket(this.pos.x);
    if (wading || (outdoors && this.weather.wetting)) this.timed = applyTimed(this.timed, 'wet', WET_LINGER);
    if (wading && !filter) this.poison(2, false);
    if (wading) this.hint('acid', 'Acid! Wading burns and poisons you. A Filter Mask (Fabricator L3) keeps the fumes out; a Rover hovers over it.');
    const room = this.base.pressurisedRoomAt(this.pos.x, this.pos.y, this.pos.z);
    const shielded = room !== null && this.base.shielded(room);
    if (this.director.flare && outdoors) this.gainInsight('flare');
    if (this.director.flare && outdoors && !shielded) this.hint('flare', 'Radiation! Get underground, or inside a pressurised habitat with a powered Radiation Shield.');
    const warm = hasEffect(this.progress, 'thermal') || (this.timed.frost_ward ?? 0) > 0 || room !== null || this.base.warmHeaterNear(this.pos.x, this.pos.z) !== null;
    const night = this.world.isNight(this.time);
    if (biome === 'frost' && night && outdoors) this.gainInsight('frost_night');
    this.activeStatuses = derived({
      frost: biome === 'frost', night, blizzard: outdoors && this.weather.freezing && biome === 'frost', warm, pressurised: room !== null,
      encumbered: isEncumbered(this.progress, this.carryBonus()), inVoid: outdoors && Math.hypot(this.pos.x, this.pos.z) > this.world.radius,
      irradiated: this.director.flare && outdoors && !shielded,
    });
    if (this.activeStatuses.includes('cold') || this.activeStatuses.includes('freezing')) {
      this.hint('cold', 'Sub-zero. You won\'t heal while Cold and you freeze at night. Craft a Thermal Cloak from frost pelts, stand by a powered heater, or get inside a pressurised habitat.');
    }
    if (this.activeStatuses.includes('encumbered')) this.hint('encumbered', 'Overloaded: no sprinting and stamina drains. Stash materials in a Storage Crate.');
    // Morale: time inside a pressurised habitat lifts it; working comfort pieces in the room make it last.
    this.moraleTimer = room ? this.moraleTimer + dt : 0;
    if (room && this.moraleTimer >= MORALE_DELAY) {
      const fresh = (this.timed.morale ?? 0) < 30;
      const comfort = this.base.comfort(room);
      this.timed = applyTimed(this.timed, 'morale', moraleDuration(comfort));
      this.moraleTimer = 0;
      if (fresh) {
        this.hud.message(`Morale up (comfort ${comfort}). Stamina regen and learning boosted.`);
        this.hint('morale', 'Morale! Powered comfort pieces in the room (bunk, table, lamp, banner, heater, rug…) make it last longer.');
      }
    }
    this.timed = stepTimed(this.timed, dt);
    const fx = effects(this.timed, this.activeStatuses);

    if (this.vitals.stamina < this.lastStamina - 1e-6) this.staminaPause = STAMINA_REGEN_DELAY;
    this.staminaPause = Math.max(0, this.staminaPause - dt);

    this.foods = stepFoods(this.foods, dt);
    const bonus = foodBonus(this.foods);
    const maxHealth = 100 + bonus.health;
    const maxStamina = 100 + bonus.stamina;
    this.vitals = { ...this.vitals, maxHealth, maxStamina, health: Math.min(this.vitals.health, maxHealth), stamina: Math.min(this.vitals.stamina, maxStamina) };
    // Compared next frame: any drop since here (spends, sprint drain) pauses regen.
    this.lastStamina = this.vitals.stamina;
    this.vitals = stepVitals(this.vitals, {
      ...calmInput(dt, breathable, this.isSprinting()),
      healthRegen: bonus.regen,
      healthRegenAllowed: fx.healthRegenAllowed,
      staminaRegenMult: this.staminaPause > 0 ? 0 : fx.staminaRegenMult * gearStaminaRegen(this.progress),
      sprintDrainMult: hasModule(this.progress, 'servo') ? 0.7 : 1,
      dps: fx.dps,
      encumbered: isEncumbered(this.progress, this.carryBonus()),
      o2DrainMult: !inPocket(this.pos.x) && isHeld(this.heldGround, this.pos.x, this.pos.z) ? HELD_O2_DRAIN : 1,
    });
    if (fx.dps > 0) {
      this.lastHitBy = this.activeStatuses.includes('void') ? 'the void storm' : this.activeStatuses.includes('freezing') ? 'the cold' : 'poison';
    }
    if (this.vitals.oxygen <= 0) this.lastHitBy = 'suffocation';
    if (this.vitals.health <= 0) this.die();

    const resonator = hasEffect(this.progress, 'resonator');
    this.world.setResonator(resonator);
    this.resonatorTimer -= dt;
    if (resonator && this.resonatorTimer <= 0) {
      this.resonatorTimer = 2;
      const vein = this.world.nodesNear(this.pos.x, this.pos.z, 40).find((n) => n.def.hidden);
      if (vein) this.play('pickup');
    }
  }

  poison(seconds: number, fromCreature: boolean): void {
    if (!fromCreature && hasEffect(this.progress, 'filter')) return;
    const before = this.timed.poisoned ?? 0;
    this.timed = applyTimed(this.timed, 'poisoned', seconds);
    if (before === 0 && (this.timed.poisoned ?? 0) > 0) this.hud.message('Poisoned!');
  }

  private updateCamera(): void {
    const dist = this.riding || this.ridingBeast ? 8.5 : 6.5;
    const target = new THREE.Vector3(this.pos.x, this.pos.y + 1.6, this.pos.z);
    const cp = Math.cos(this.camPitch);
    const cam = new THREE.Vector3(
      target.x + Math.sin(this.camYaw) * cp * dist,
      target.y + Math.sin(this.camPitch) * dist,
      target.z + Math.cos(this.camYaw) * cp * dist,
    );
    // Low pitch rests the lens on the ground rather than pulling it in.
    cam.y = Math.max(cam.y, this.world.height(cam.x, cam.z) + 0.4);
    // Underground, and on the station, the camera stays inside the rooms: pull it toward the player until it
    // clears walls and ceiling.
    const station = inStation(this.pos.x, this.pos.z);
    const indoors = station || this.world.siteAt(this.pos.x, this.pos.z);
    // A hill crest between you and the lens pulls the camera in front of it; it snaps in and eases back out.
    let reach = 1;
    for (let i = 1; i <= 16 && !indoors; i++) {
      const t = i / 16;
      const x = target.x + (cam.x - target.x) * t;
      const z = target.z + (cam.z - target.z) * t;
      if (target.y + (cam.y - target.y) * t < this.world.height(x, z) + 0.3) {
        reach = Math.max(0.2, (i - 1) / 16);
        break;
      }
    }
    this.camReach = reach < this.camReach ? reach : this.camReach + (reach - this.camReach) * Math.min(1, this.frameDt * 3);
    cam.sub(target).multiplyScalar(this.camReach).add(target);
    cam.y = Math.max(cam.y, this.world.height(cam.x, cam.z) + 0.4);
    if (indoors) {
      const free = (p: THREE.Vector3) => (station ? insideStation(p.x, p.z, 0.35) : !this.world.wallAt(p.x, p.z, 0.35));
      const step = new THREE.Vector3().subVectors(cam, target).divideScalar(20);
      const probe = target.clone();
      for (let i = 0; i < 20; i++) {
        probe.add(step);
        if (!free(probe)) {
          probe.sub(step);
          break;
        }
      }
      cam.copy(probe);
      cam.y = Math.min(cam.y, (station ? STATION_CEILING : WALL_HEIGHT_DUNGEON) - 0.4);
    }
    // Shake: the camera jolts with blows, both ways, and settles fast.
    if (this.shake > 0.002) {
      const j = () => (Math.random() - 0.5) * 2 * this.shake;
      cam.add(new THREE.Vector3(j(), j(), j()));
      target.add(new THREE.Vector3(j(), j(), j()).multiplyScalar(0.5));
    }
    this.shake *= Math.exp(-this.frameDt * 12);
    this.camera.position.copy(cam);
    this.camera.lookAt(target);
  }

  /** Jolt the camera by `amount` metres (it takes the larger of this and what's still shaking). */
  kick(amount: number): void {
    this.shake = Math.max(this.shake, amount);
  }

  private updateNight(): void {
    const night = this.world.isNight(this.time);
    this.sfx.ambient(night);
    if (night === this.wasNight) return;
    this.wasNight = night;
    if (!night) {
      this.hud.message('Dawn. The creatures retreat.');
      return;
    }
    this.hint('night', 'Night: more creatures, and nastier ones. Solar panels stop; batteries carry you. Sleep through it in a Bunk inside a pressurised habitat.');
    this.hud.message('Night falls. Stay near your O2 bubble.');
  }

  private discoveryHints(biome: Biome): void {
    if (biome === 'forest') this.hint('forest', 'Spore Forest. Ferrite and stannite veins need the Mandible Pick. Smelt ore in a Smelter fuelled with sporewood, then alloy Duralloy at a level 2 fabricator (add a Tool Rack).');
    if (biome === 'forest') this.hint('trader', 'A salvager ship is parked somewhere in this forest. It trades data chips for gear you can\'t make; ruins and dungeons hold chips, relics and void pearls.');
    if (biome === 'marsh') this.hint('pot', 'Marsh meals need a Cooking Pot next to your stove.');
    if (biome === 'marsh') this.hint('marsh', 'Acid Marsh. Relay Vaults below hold salvage — smelt it into Ironite. Their doors open for the Elder\'s Spore Key. Bring blunt weapons for blobs and husks.');
    if (biome === 'frost') this.hint('frost', 'Frost Peaks. Argentite is buried: the Resonator (from the Leviathan\'s gland) pings veins nearby. Golems guard the peaks and drop obsidian. Argentite ore only melts in a Blast Furnace burning carbon from a Kiln.');
    if (biome === 'wastes') this.hint('wastes', 'Shard Wastes. Void crystal needs an Argentite Pick and a Crystal Forge. Scavenger camps keep Shard Totems in their crates.');
    const spire = this.world.pois.find((rt) => rt.poi.kind === 'spire' && Math.hypot(rt.poi.x - this.pos.x, rt.poi.z - this.pos.z) < 30);
    if (spire) this.hint('spire', 'A Signal Relay. Read it [E] to mark a boss lair on your map.');
    if (this.world.gravityAt(this.pos.x, this.pos.z) < 1) this.hint('lowgrav', 'Low gravity: void crystal fields pull less. You jump much further here, and fall slowly.');
    const den = BOSS_IDS.find((b) => !this.bossesDefeated.includes(b) && Math.hypot(this.world.lairs[b].x - this.pos.x, this.world.lairs[b].z - this.pos.z) < APEX_WAKE + 10);
    if (den) this.hint('apex', `Apex territory: the ${BOSS_INFO[den].name} hunts here. Its sample, uploaded when it dies, unlocks the next tier of research.`);
    const drifter = this.enemies.list.find((e) => e.kind === 'drifter' && !e.tamed && Math.hypot(e.x - this.pos.x, e.z - this.pos.z) < 20);
    if (drifter) this.hint('drifter', 'Drifters graze the plains: hide, meat and specimens. Or feed one glowberries [E] four times without spooking it to tame it; fed pairs breed.');
  }

  updateHud(breathable: boolean, biome: Biome): void {
    this.hud.vitals(this.vitals, breathable);
    this.hud.setSuitEnergy(this.suit.hasEnergyUse(), this.suit.energy, SUIT_ENERGY);
    const held = this.weapon();
    this.hud.setHeat(held !== null && GEAR[held.id].energy !== undefined, this.heat);
    this.hud.setWeight(carryWeight(this.progress), maxCarry(this.progress, this.carryBonus()));
    this.hud.setStatuses(this.timed, this.activeStatuses);
    this.hud.setFoods(this.foods);
    const hotbar = this.hotbarItems();
    this.hud.setHotbar(hotbar, Object.values(this.progress.equipped));
    const boss = this.enemies.boss();
    // A miniboss's bar shows only once you are in its room, not from the other end of the dungeon.
    const shown = boss && (boss.boss !== null || Math.hypot(boss.x - this.pos.x, boss.z - this.pos.z) < MINIBOSS_BAR_RANGE) ? boss : null;
    this.hud.setBoss(shown ? { name: shown.def.name, hp: shown.hp, max: shown.maxHp } : null);
    this.hud.setTarget(this.targetReadout());

    const night = this.world.isNight(this.time) ? ' · NIGHT' : '';
    const site = this.world.siteAt(this.pos.x, this.pos.z);
    const weather = site || this.weather.kind === 'clear' ? '' : ` · ${WEATHER_NAMES[this.weather.kind]}`;
    const where = site ? DUNGEONS[site.kind].name : inStation(this.pos.x, this.pos.z) ? 'Orbital Station' : BIOME_NAMES[biome];
    const holding = !site && isHeld(this.heldGround, this.pos.x, this.pos.z) ? ' · held ground' : '';
    this.hud.setStatus(`${where}${holding} · Day ${this.day()} · ${this.clock()}${night}${weather}${this.crouched ? ' · crouched' : ''}${this.director.outlook()}`, this.objective());

    const target = this.deadFor === null && !this.panels.open ? this.interactions.target() : null;
    this.hud.setPrompt(target ? `[E] ${this.interactions.label(target)}` : null);

    const markers = this.markers();
    const at = this.surfacePos();
    this.map.drawCompass(this.camYaw, at, markers.filter((m) => m.label !== 'O2' && m.label !== 'Teleport Pad'));
    this.map.draw(this.explored, markers, this.heldGround, { ...at, facing: this.facing });

    // Timers on station panels tick even when nothing is clicked.
    this.panelRefresh -= 1 / 60;
    if (this.panels.kind === 'station' && this.panelRefresh <= 0) {
      this.panelRefresh = 0.5;
      this.interactions.renderStation();
    }
  }

  hotbarItems(): GearInstance[] {
    return this.progress.gear.filter((g) => GEAR[g.id].slot === 'hand' || GEAR[g.id].slot === 'offhand').slice(0, 8);
  }

  markers(): Marker[] {
    const list: Marker[] = [{ x: 0, z: 0, color: css(P.cream), label: 'Pod' }];
    for (const b of BOSS_IDS) {
      if (!this.worldState.revealed.includes(b) || this.bossesDefeated.includes(b)) continue;
      list.push({ ...this.world.lairs[b], color: BOSS_COLORS[b], label: BOSS_INFO[b].name });
    }
    for (const c of this.caches) list.push({ ...this.surfacePos(c.x, c.z), color: css(P.sun), label: 'Cache' });
    for (const g of this.base.generators()) list.push({ x: g.data.x, z: g.data.z, color: css(P.mint), label: 'O2' });
    for (const p of this.base.ofKind('portal')) if (p.state?.kind === 'portal' && p.state.tag) list.push({ x: p.data.x, z: p.data.z, color: css(P.crystal), label: 'Teleport Pad' });
    for (const p of this.pins) list.push({ x: p.x, z: p.z, color: css(P.peach), label: p.label });
    const trader = this.world.pois.find((rt) => rt.poi.kind === 'trader');
    if (trader && this.hints.has('trader_met')) list.push({ x: trader.poi.x, z: trader.poi.z, color: css(P.signal), label: 'Salvager' });
    return list;
  }

  objective(): string {
    const has = (b: BossId) => this.bossesDefeated.includes(b);
    const revealed = (b: BossId) => this.worldState.revealed.includes(b);
    const owns = (id: GearInstance['id']) => this.progress.gear.some((g) => g.id === id);
    const summon = (b: BossId, prepare: string): string => {
      if (!revealed(b)) return `${prepare} Read a Signal Relay in the ${BIOME_NAMES[BOSS_INFO[b].biome]} to locate the ${BOSS_INFO[b].name}.`;
      return `${prepare} Hunt the ${BOSS_INFO[b].name} in its territory (beacon on your map).`;
    };
    if (this.caches.length) return 'Recover your gear from the death cache (yellow marker on the compass).';
    if (!has('brood_mother')) {
      if (!owns('shard_club') && !owns('flint_spear')) return 'Gather biomass, regolith and shard flint. Craft a Shard Club or Flint Spear at the pod fabricator [E].';
      return summon('brood_mother', 'Scan creatures (C) and research at a Survey Lab. Hide armour helps.');
    }
    if (!has('elder')) {
      if (!owns('mandible_pick')) return 'Craft the Mandible Pick from the Brood Mother\'s mandible.';
      if (!this.progress.gear.some((g) => g.id.startsWith('duralloy'))) {
        return 'Spore Forest: mine ferrite + stannite, chop sporewood (fuel, resin), build a Smelter, add a Tool Rack by a fabricator and alloy Duralloy gear.';
      }
      return summon('elder', 'Spore nests breed sporelings around the forest.');
    }
    if (!has('leviathan')) {
      if (!this.progress.gear.some((g) => g.id.startsWith('ironite'))) return 'Acid Marsh: open the Relay Vaults with the Spore Key. Mine salvage (Duralloy Pick), smelt Ironite, add a Power Coupler next to the Tool Rack (L3).';
      return summon('leviathan', 'Its fumes poison: bring Antitox.');
    }
    if (!has('wyrm')) {
      if (!owns('resonator')) return 'Craft the Resonator from the Leviathan Gland and wear it in the Frost Peaks.';
      if (!this.progress.gear.some((g) => g.id.startsWith('argentite') || g.id.startsWith('frost'))) return 'Frost Peaks: find argentite with the Resonator (Ironite Pick), melt it in a Blast Furnace fed with Kiln carbon, add a Precision Lathe (all three extensions: L4). A Thermal Cloak keeps you alive.';
      return summon('wyrm', 'It flies: bring bolts.');
    }
    if (!has('queen')) {
      if (!this.base.ofKind('forge').length) return 'Build a Crystal Forge with the Wyrm Scale. Mine void crystal in the Shard Wastes with an Argentite Pick.';
      return summon('queen', 'Her drones come in swarms.');
    }
    if (!this.flight.repaired) return 'Repair the wrecked shuttle by the pod (research Shuttle Repair), then fly up to the orbital station.';
    return 'Take the Hive Core up to the orbital station and restart the jump drive. Then choose: home, or stay.';
  }

  // ---------- bosses ----------

  /** A companion's finds go into the nearest crate within reach that has room for them. */
  private storeForage(e: Enemy, items: Partial<Record<Item, number>>): void {
    const crate = this.base.nearest(e.x, e.z, FORAGE_CRATE_RANGE, (p) => {
      if (p.state?.kind !== 'chest') return false;
      const kinds = new Set([...Object.keys(p.state.inventory), ...Object.keys(items)]);
      return kinds.size <= CHEST_MAX_KINDS;
    });
    if (!crate || crate.state?.kind !== 'chest') return;
    crate.state = { ...crate.state, inventory: merge(crate.state.inventory, items) };
    this.hint('forage', `Your ${e.def.name} foraged into a crate. Fed companions forage every minute and a half, and fight off anything that comes near.`);
  }

  /** An Apex shows itself when you come near its lair, and leaves (keeping its wounds) when you go. */
  private wakeApexes(): void {
    if (this.deadFor !== null || inPocket(this.pos.x)) return;
    for (const b of BOSS_IDS) {
      if (this.bossesDefeated.includes(b) || this.enemies.list.some((e) => e.boss === b)) continue;
      const lair = this.world.lairs[b];
      if (Math.hypot(lair.x - this.pos.x, lair.z - this.pos.z) > APEX_WAKE) continue;
      this.enemies.spawnApex(b, { event: (e) => this.onEnemyEvent(e) });
      this.hud.showBanner(BOSS_INFO[b].name.toUpperCase());
    }
  }

  updateBeacons(): void {
    for (const b of BOSS_IDS) this.world.setBeacon(b, this.worldState.revealed.includes(b) && !this.bossesDefeated.includes(b));
  }

  private onEnemyEvent(e: EnemyEvent): void {
    const sounds: Record<EnemyEvent, SfxName> = {
      bite: 'enemy', slam: 'slam', charge: 'boss', boss_spawn: 'boss', shoot: 'shoot', burst: 'burst', roar: 'roar', tamed: 'tame', born: 'tame',
    };
    this.play(sounds[e]);
    if (e === 'boss_spawn') {
      const boss = this.enemies.boss();
      if (boss) this.hud.showBanner(boss.def.name.toUpperCase());
    }
    if (e === 'slam') {
      this.kick(0.25);
      this.hint('slam', 'Toothed rings mark where a blow will land. Dodge [F] out before they fill.');
    }
    if (e === 'tamed') this.hud.message('The drifter is tame. Keep pairs fed and they will breed.');
    if (e === 'born') this.hud.message('A drifter calf was born at your base.');
  }

  // ---------- combat & harvesting ----------

  /** Hand gear that still works, or null for bare hands. */
  weapon(): GearInstance | null {
    const g = equippedIn(this.progress, 'hand');
    return g && !isBroken(g) ? g : null;
  }

  attack(heavy: boolean): void {
    const g = this.weapon();
    if (g?.id === 'terraformer' && !heavy) return this.terraform(g);
    const def = g ? GEAR[g.id] : null;
    if (heavy && g && def?.throwable) return this.throwWeapon(g);
    if (def?.energy) return this.fireEnergy(g as GearInstance, def.energy);
    if (def?.ammo) return this.shoot(g as GearInstance);
    const heavyDef = heavy ? def?.heavy : undefined;
    if (heavy && !heavyDef) return this.hud.message(def ? `${def.name} has no heavy attack.` : 'Bare hands have no heavy attack.');
    const skill: SkillId | null = def?.skill ?? null;
    const baseCost = heavyDef ? heavyDef.stamina : (def?.stamina ?? 4);
    const cost = baseCost * (skill ? staminaMultiplier(this.skills, skill) : 1);
    const spent = spendStamina(this.vitals, cost);
    if (!spent) {
      if (this.time - this.exhaustedMsgAt > 2) {
        this.exhaustedMsgAt = this.time;
        this.hud.message('Too exhausted to swing.');
      }
      return;
    }
    this.vitals = spent;
    this.attackCd = (heavyDef ? HEAVY_COOLDOWN : ATTACK_COOLDOWN) * (def?.attackSpeed ?? 1);
    this.swing = 0.3;
    this.facing = this.camYaw + Math.PI;
    this.swingClip(def, heavy);
    this.play(heavyDef ? 'heavy' : 'swing');
    const range = def?.range ?? 2.2;
    const skillMult = skill ? damageMultiplier(this.skills, skill) : 1;
    let dmg = scaleDamage(g ? scaledDamage(GEAR[g.id], g.quality) : UNARMED, skillMult);
    if (heavyDef) dmg = scaleDamage(dmg, heavyDef.mult);
    const stagger = heavyDef ? 2 : 1;

    const inReach = (x: number, z: number, radius: number) => {
      const dx = x - this.pos.x;
      const dz = z - this.pos.z;
      const d = Math.hypot(dx, dz) - radius;
      const arcOk = heavyDef?.aoe !== undefined || d < 0.6 || angleDiff(Math.atan2(dx, dz), this.facing) < ATTACK_ARC;
      return d <= (heavyDef?.aoe ?? range) && arcOk ? d : null;
    };

    const targets = this.enemies.list.filter((e) => inReach(e.x, e.z, e.def.radius) !== null)
      .sort((a, b) => (inReach(a.x, a.z, a.def.radius) as number) - (inReach(b.x, b.z, b.def.radius) as number));
    const hits = heavyDef?.aoe !== undefined ? targets : targets.slice(0, 1);
    if (hits.length) {
      for (const e of hits) this.strike(e, dmg, stagger, g, skill);
      return;
    }

    const rock = this.director.meteoriteNear(this.pos.x, this.pos.z, range + 2);
    if (rock && inReach(rock.x, rock.z, 1.2) !== null) {
      const tool = g ? scaledHarvest(GEAR[g.id], 'mine', g.quality) : null;
      if (!tool) return this.hud.message('Meteorites need a pick.');
      this.play('harvest');
      if (g) this.wearGear(g.uid, 1);
      const drops = this.director.mine(rock, tool.power);
      if (drops) {
        this.play('break');
        for (const [item, qty] of drops) this.gain(item, qty);
      }
      return;
    }

    const nest = this.world.pois.find((rt) => rt.poi.kind === 'nest' && rt.nestHp > 0 && inReach(rt.poi.x, rt.poi.z, 1.4) !== null);
    if (nest) {
      this.play('hit');
      nest.nestHp -= Object.values(dmg).reduce((a, b) => a + (b ?? 0), 0);
      if (g) this.wearGear(g.uid, 1);
      if (nest.nestHp <= 0) {
        this.world.setNestDestroyed(nest);
        const at = new THREE.Vector3(nest.poi.x, this.world.height(nest.poi.x, nest.poi.z) + 0.8, nest.poi.z);
        this.fx.chips(at, new THREE.Color(P.magenta).multiplyScalar(0.5), 30, { power: 5, size: 0.1, spread: 1 });
        this.fx.puff(at, new THREE.Color(P.magenta), 5, 2);
        this.worldState = { ...this.worldState, nests: [...this.worldState.nests, nest.poi.id] };
        this.play('break');
        this.gain('ancient_spore', 1);
        this.gain('resin', 2);
        this.hud.message('Spore nest destroyed.');
        this.save();
      }
      return;
    }

    const node = this.world.nodesNear(this.pos.x, this.pos.z, range + 2)
      .filter((n) => n.def.method !== 'pick' && (!n.def.hidden || hasEffect(this.progress, 'resonator')))
      .map((n) => ({ n, d: inReach(n.x, n.z, n.def.radius * (0.7 + n.size * 0.6)) }))
      .filter((x): x is { n: ResourceNode; d: number } => x.d !== null)
      .sort((a, b) => a.d - b.d)[0]?.n;
    if (node) this.harvest(node, g);
  }

  /** Bare hands jab left and right and kick for a heavy; anything held swings. */
  private swingClip(def: GearDef | null, heavy: boolean): void {
    const anim = this.avatar.animator;
    if (!def) {
      this.leftJab = !this.leftJab;
      return anim.play(heavy ? 'kick' : this.leftJab ? 'punch_left' : 'punch_right', heavy ? 1.3 : 1.8);
    }
    anim.play('attack', heavy ? 1.1 : 1.6);
  }

  /** A spear's heavy attack: it leaves your hand, hits hard, and lands where it stops for you to pick up. */
  private throwWeapon(g: GearInstance): void {
    const def = GEAR[g.id];
    const skill = def.skill ?? 'spears';
    const spent = spendStamina(this.vitals, (def.heavy?.stamina ?? 18) * staminaMultiplier(this.skills, skill));
    if (!spent) return this.hud.message('Too exhausted to throw.');
    this.vitals = spent;
    this.attackCd = HEAVY_COOLDOWN;
    this.facing = this.camYaw + Math.PI;
    this.avatar.animator.play('punch_right', 1.3);
    const dir = new THREE.Vector3();
    this.camera.getWorldDirection(dir);
    dir.y += 0.08;
    const from = new THREE.Vector3(this.pos.x, this.pos.y + 1.5, this.pos.z).addScaledVector(dir, 0.8);
    const dmg = scaleDamage(scaledDamage(def, g.quality), (def.heavy?.mult ?? 2) * damageMultiplier(this.skills, skill));
    this.progress = removeGear(this.progress, g.uid);
    this.refreshGearVisuals();
    this.play('swing');
    this.enemies.fire('bolt', from, dir, 32, dmg, (e) => this.strike(e, dmg, 1, null, skill), (at) => {
      const id = Math.max(0, ...this.caches.map((c) => c.id)) + 1;
      const landed: DeathCache = { id, x: at.x, z: at.z, inventory: {}, gear: [g], equipped: {} };
      this.addCache(landed);
    });
    this.hint('throw', 'Thrown! Walk to where it landed (yellow marker) and press E to pick it up.');
  }

  private strike(e: Enemy, raw: Damage, stagger: number, g: GearInstance | null, skill: SkillId | null): void {
    const wasStaggered = e.staggered > 0;
    // A creature that hasn't noticed you takes a backstab (bosses always know you're there).
    const backstab = !e.alert && e.boss === null && e.def.behaviour !== 'miniboss';
    const dmg = backstab ? scaleDamage(raw, BACKSTAB_MULT) : raw;
    if (backstab) {
      this.hud.message('Backstab!');
      this.train('sneak', 2);
    }
    const r = this.hitCreature(e, dmg, this.pos, stagger);
    this.play(r.dealt <= 0 ? 'block' : 'hit');
    if (r.dealt > 0) {
      this.bleed(e, backstab ? 12 : 5);
      // Heavier blows (and finishing ones) hold longer and jolt harder.
      const heavy = stagger > 1 || backstab || r.drops !== null;
      this.hitStop = heavy ? 0.09 : 0.05;
      this.kick(heavy ? 0.12 : 0.05);
    }
    if (r.dealt <= 0 && e.flying) this.hud.message('Out of reach — shoot it with bolts!');
    if (!wasStaggered && e.staggered > 0) this.play('stagger');
    if (g) this.wearGear(g.uid, 1);
    if (skill && r.dealt > 0) this.train(skill, 1);
    if (r.drops) this.onKill(e, r.drops);
  }

  /** Energy weapons: plasma bolts, an arc that jumps, or a held cutting beam. They heat instead of using ammo. */
  private fireEnergy(g: GearInstance, energy: NonNullable<GearDef['energy']>): void {
    const def = GEAR[g.id];
    const beam = energy.kind === 'beam';
    // A beam is held: each frame it fires a slice of its per-second heat and damage.
    const slice = beam ? this.frameDt : 1;
    const next = fireHeat(this.heat, energy.heat * slice);
    if (!next) {
      if (this.time - this.exhaustedMsgAt > 2) {
        this.exhaustedMsgAt = this.time;
        this.hud.message(`${def.name} is venting heat.`);
      }
      this.attackCd = 0.2;
      return;
    }
    this.heat = next;
    if (next.venting) {
      this.play('burst');
      this.hint('overheat', 'Overheated! Energy weapons vent down to a third before they fire again. Fire in bursts.');
    }
    this.facing = this.camYaw + Math.PI;
    const dir = new THREE.Vector3();
    this.camera.getWorldDirection(dir);
    const from = new THREE.Vector3(this.pos.x, this.pos.y + 1.4, this.pos.z).addScaledVector(dir, 0.6);
    const dmg = scaleDamage(scaleDamage(scaledDamage(def, g.quality), damageMultiplier(this.skills, 'ranged')), slice);
    if (beam) return this.cutBeam(g, from, dir, dmg, slice);
    this.attackCd = ATTACK_COOLDOWN * (def.attackSpeed ?? 1);
    this.avatar.animator.play('shoot', 1.6);
    this.play('shoot');
    this.wearGear(g.uid, 1);
    this.enemies.fire('plasma', from, dir, 60, dmg, (e) => {
      const r = this.hitCreature(e, dmg, from, 1);
      this.play('hit');
      this.fx.chips(new THREE.Vector3(e.x, e.obj.position.y + e.def.height * 0.6, e.z), new THREE.Color(0.4, 1, 0.85), 6, { power: 3, size: 0.05 });
      if (r.dealt > 0) this.train('ranged', 1);
      if (r.drops) this.onKill(e, r.drops);
      if (energy.kind !== 'arc') return;
      // The arc jumps to the nearest other creature within 7 m for half the damage.
      const next = this.enemies.list.filter((o) => o !== e && !o.tamed && Math.hypot(o.x - e.x, o.z - e.z) < 7).sort((a, b) => Math.hypot(a.x - e.x, a.z - e.z) - Math.hypot(b.x - e.x, b.z - e.z))[0];
      if (!next) return;
      const a = new THREE.Vector3(e.x, e.obj.position.y + e.def.height * 0.6, e.z);
      const b = new THREE.Vector3(next.x, next.obj.position.y + next.def.height * 0.6, next.z);
      this.fx.beam(a, b, 0xb98cff, 0.25);
      const jr = this.hitCreature(next, scaleDamage(dmg, 0.5), a, 1);
      if (jr.drops) this.onKill(next, jr.drops);
    });
  }

  /** The end of a grapple pull into a creature: a heavy, staggering hit with whatever you hold. */
  grappleStrike(e: Enemy): void {
    const g = this.weapon();
    const def = g ? GEAR[g.id] : null;
    const skill = def?.skill ?? null;
    const dmg = scaleDamage(g ? scaledDamage(GEAR[g.id], g.quality) : UNARMED, 2 * (skill ? damageMultiplier(this.skills, skill) : 1));
    this.facing = Math.atan2(e.x - this.pos.x, e.z - this.pos.z);
    this.avatar.animator.play('kick', 1.4);
    this.play('heavy');
    this.hud.message('Grapple strike!');
    this.strike(e, dmg, 2, g, skill);
  }

  /** A held beam: burns the first creature on its line, or mines what it touches, up to the weapon's range. */
  private cutBeam(g: GearInstance, from: THREE.Vector3, dir: THREE.Vector3, dmg: Damage, slice: number): void {
    const def = GEAR[g.id];
    this.attackCd = 0;
    this.swing = 0.1;
    this.avatar.animator.setLoop('idle_gun');
    const range = def.range ?? 12;
    let end = from.clone().addScaledVector(dir, range);
    // The nearest creature whose body the line passes through.
    let hit: Enemy | null = null;
    let hitT = range;
    for (const e of this.enemies.list) {
      if (e.tamed) continue;
      const c = new THREE.Vector3(e.x, e.obj.position.y + e.def.height * 0.5, e.z);
      const t = c.clone().sub(from).dot(dir);
      if (t < 0 || t > hitT) continue;
      if (from.clone().addScaledVector(dir, t).distanceTo(c) < e.def.radius + 0.4) {
        hit = e;
        hitT = t;
      }
    }
    // Otherwise the ground (or a node standing on it) stops it.
    if (!hit) {
      for (let t = 0.5; t <= range; t += 0.5) {
        const p = from.clone().addScaledVector(dir, t);
        if (p.y <= this.base.groundHeight(p.x, p.z, p.y)) {
          end = p;
          break;
        }
      }
      const tool = def.harvest?.mine;
      const node = tool && this.world.nodesNear(end.x, end.z, 2.2).find((n) => n.def.method === 'mine' && n.def.tier <= tool.tier && (!n.def.hidden || this.world.hiddenVisible()));
      if (node && tool) {
        const drops = this.world.damageNode(node, tool.power * slice, this.time);
        if (Math.random() < slice * 20) this.fx.chips(end.clone().add(new THREE.Vector3(0, 0.5, 0)), this.world.nodeColor(node), 2, { power: 2.5, size: 0.05 });
        if (drops) {
          const copy = this.world.nodeCopy(node);
          this.play('break');
          this.fx.crumble(copy.obj, copy.height, copy.color, copy.dispose);
          for (const [item, qty] of drops) this.gain(item, qty);
          this.wearGear(g.uid, 1);
        }
      }
    } else {
      end = from.clone().addScaledVector(dir, hitT);
      const r = this.hitCreature(hit, dmg, from, 0);
      if (Math.random() < slice * 15) this.fx.chips(end, new THREE.Color(1, 0.6, 0.3), 2, { power: 2, size: 0.04 });
      if (r.drops) {
        this.onKill(hit, r.drops);
        this.wearGear(g.uid, 1);
      }
      if (r.dealt > 0) this.train('ranged', slice);
    }
    this.fx.beam(from, end, 0xffa040, 0.06);
  }

  private shoot(g: GearInstance): void {
    const def = GEAR[g.id];
    const ammo = def.ammo?.find((a) => count(this.progress.inventory, a) > 0);
    if (!ammo) {
      this.attackCd = 0.5;
      return this.hud.message('No bolts. Craft Flint Bolts at the fabricator.');
    }
    const spent = spendStamina(this.vitals, (def.stamina ?? 5) * staminaMultiplier(this.skills, 'ranged'));
    if (!spent) return;
    this.vitals = spent;
    this.progress = { ...this.progress, inventory: pay(this.progress.inventory, { [ammo]: 1 }) };
    this.attackCd = 0.9;
    this.swing = 0.15;
    this.facing = this.camYaw + Math.PI;
    this.avatar.animator.play('shoot', 1.4);
    const dir = new THREE.Vector3();
    this.camera.getWorldDirection(dir);
    const from = new THREE.Vector3(this.pos.x, this.pos.y + 1.4, this.pos.z).addScaledVector(dir, 0.8);
    const bonus = ammo === 'ironite_bolt' ? 14 : 0;
    const dmg = scaleDamage({ ...scaledDamage(def, g.quality), pierce: (scaledDamage(def, g.quality).pierce ?? 0) + bonus }, damageMultiplier(this.skills, 'ranged'));
    this.enemies.fire('bolt', from, dir, 55, dmg, (e) => {
      const r = this.hitCreature(e, dmg, from, 0);
      this.play('hit');
      if (r.dealt > 0) this.bleed(e, 4);
      if (r.dealt > 0) this.train('ranged', 1);
      if (r.drops) this.onKill(e, r.drops);
    });
    this.wearGear(g.uid, 1);
    this.play('shoot');
  }

  private harvest(node: ResourceNode, g: GearInstance | null): void {
    const method = node.def.method as 'chop' | 'mine';
    const tool = g ? scaledHarvest(GEAR[g.id], method, g.quality) : null;
    if (!tool || tool.tier < node.def.tier) {
      this.hud.message(`${node.def.label} needs a ${method === 'mine' ? 'pick' : 'chopping tool'} of tier ${node.def.tier}${tool ? ` (yours is tier ${tool.tier})` : ''}.`);
      this.play('block');
      return;
    }
    this.play('harvest');
    if (g) this.wearGear(g.uid, 1);
    // Chips fly from the side facing the tool, about waist high.
    const toward = Math.atan2(this.pos.x - node.x, this.pos.z - node.z);
    const reach = node.def.radius * (0.7 + node.size * 0.6) * 0.8;
    const at = new THREE.Vector3(node.x + Math.sin(toward) * reach, node.y + 0.9, node.z + Math.cos(toward) * reach);
    this.fx.chips(at, this.world.nodeColor(node), 6, { power: 3, size: 0.06 });
    const drops = this.world.damageNode(node, tool.power, this.time);
    if (!drops) return;
    if (this.coop?.role === 'guest') this.coop.tookNode(this.world.nodes.indexOf(node));
    const copy = this.world.nodeCopy(node);
    if (method === 'chop') {
      this.fx.topple(copy.obj, toward + Math.PI, copy.height, copy.color, () => this.play('break'), copy.dispose);
    } else {
      this.play('break');
      this.fx.crumble(copy.obj, copy.height, copy.color, copy.dispose);
    }
    for (const [item, qty] of drops) this.gain(item, qty);
  }

  wearGear(uid: number, amount: number): void {
    const before = this.progress.gear.find((x) => x.uid === uid);
    if (!before) return;
    this.progress = wear(this.progress, uid, amount);
    const after = this.progress.gear.find((x) => x.uid === uid);
    if (after && before.durability > 0 && after.durability <= 0) {
      this.hud.message(`${GEAR[after.id].name} broke! Repair it at its station.`);
      this.refreshGearVisuals();
    }
  }

  train(skill: SkillId, xp: number): void {
    const before = Math.floor(this.skills[skill]);
    this.skills = raiseSkill(this.skills, skill, xp * effects(this.timed, this.activeStatuses).xpMult);
    const after = Math.floor(this.skills[skill]);
    if (after > before) {
      this.hud.message(`${SKILLS[skill]} skill ${after}`);
      if (after % 5 === 0) this.play('levelup');
    }
  }

  /** Areas as of the last ground-cover refresh, rounded to whole steps. */
  private heldKey = '';

  /** Take the held ground from the base; regrow the ground cover over any area that moved a few metres. */
  private updateHeld(): void {
    const before = this.heldGround;
    this.heldGround = this.base.heldAreas();
    this.world.setHeld(this.heldGround);
    const key = this.heldGround.map((a) => `${a.x},${a.z},${Math.floor(a.r / HELD_COVER_STEP)}`).join('|');
    if (key === this.heldKey) return;
    // Held ground that grows within earshot sounds it (not on load, when it all appears at once).
    const reach = (areas: HeldArea[]) => areas.reduce((n, a) => n + a.r, 0);
    if (this.heldKey !== '' && reach(this.heldGround) > reach(before) && this.heldGround.some((a) => Math.hypot(a.x - this.pos.x, a.z - this.pos.z) < a.r + 30)) this.play('grow');
    this.heldKey = key;
    for (const a of [...before, ...this.heldGround]) this.grass.invalidate(a.x, a.z, a.r + HELD_COVER_STEP);
  }

  /** Your hits land harder on an observed creature's weak point: its back, or while it's staggered. */
  private hitCreature(e: Enemy, dmg: Damage, from: THREE.Vector3, stagger: number): ReturnType<Enemies['damage']> {
    const behind = Math.cos(Math.atan2(from.x - e.x, from.z - e.z) - e.obj.rotation.y) < 0;
    const weak = knowledgeOf(this.progress.research, e.kind) >= 2 && (behind || e.staggered > 0);
    const dealt = weak ? scaleDamage(dmg, WEAK_POINT_MULT) : dmg;
    if (this.coop?.role === 'guest') {
      // The host owns the creature: it takes the hit there, and a kill comes back as a message.
      this.coop.hit(e.id, dealt, stagger);
      e.hitPulse = 0.18;
      return { dealt: resistedDamage(dealt, e.def.resist), drops: null };
    }
    return this.enemies.damage(e, dealt, from, stagger);
  }

  /** Take new research, and tell the player what they now understand: creatures observed, insights reached. */
  learn(next: Research): void {
    const before = this.progress.research;
    this.progress = { ...this.progress, research: next };
    if (CREATURE_KINDS.some((k) => knowledgeOf(next, k) > knowledgeOf(before, k))) this.play('journal');
    for (const k of CREATURE_KINDS) {
      if (knowledgeOf(before, k) < 2 && knowledgeOf(next, k) === 2) {
        this.hud.message(`Observed: ${CREATURES[k].name}. Its weak point is open to you: hit its back, or hit it while it's staggered.`);
        this.hint('observed', 'Observed creatures take +20 % damage on their weak point: from behind, or while staggered. Your field journal (J) keeps what you learn.');
      }
    }
    for (const id of INSIGHT_IDS) {
      if (hasInsight(before, id) || !hasInsight(next, id)) continue;
      this.hud.message(`Insight: ${INSIGHTS[id].answer}`);
      this.play('insight');
    }
  }

  /** Decode a Holder log: ORRA plays it, and the journal keeps it. False if it was already found. */
  findLog(id: LogId): boolean {
    const logs = findLog(this.progress.research.logs, id);
    if (!logs) return false;
    this.progress = { ...this.progress, research: { ...this.progress.research, logs } };
    const log = holderLog(id);
    this.hud.showHint(`"${log.title}", ${log.by}. ${log.text}`, `D${this.day()} ${this.clock()}`);
    this.hud.message(`Holder log decoded: ${logs.length} of ${LOG_IDS.length}. Your journal (J) keeps it.`);
    this.play('log');
    this.save();
    return true;
  }

  private gainInsight(id: InsightId): void {
    const r = gainInsight(this.progress.research, id);
    if (r) this.learn(r);
  }

  /** What the visor shows about the creature in your sights; more the better you know it. */
  private targetReadout(): Parameters<Hud['setTarget']>[0] {
    const yaw = this.camYaw + Math.PI;
    let e: Enemy | null = null;
    let nearest = TARGET_RANGE;
    for (const o of this.enemies.list) {
      if (o.tamed || o.boss) continue;
      const dx = o.x - this.pos.x;
      const dz = o.z - this.pos.z;
      const d = Math.hypot(dx, dz);
      const a = Math.atan2(dx, dz) - yaw;
      if (d >= nearest || Math.abs(Math.atan2(Math.sin(a), Math.cos(a))) > TARGET_CONE) continue;
      e = o;
      nearest = d;
    }
    if (!e) return null;
    const r = this.progress.research;
    const level = knowledgeOf(r, e.kind);
    if (level === 0) return { name: UNKNOWN_LIFEFORM, tag: KNOWLEDGE_NAMES[0], hp: null, max: e.maxHp, info: 'Scan it with the visor to identify it.' };
    const tag = `${KNOWLEDGE_NAMES[level]} · threat ${threatOf(e.kind).toLowerCase()}`;
    if (level === 1) {
      const scans = r.seen[scanKey({ kind: 'creature', creature: e.kind })] ?? 0;
      return { name: e.def.name, tag, hp: e.hp, max: e.maxHp, info: `Scanned ${scans}/${OBSERVED}. Scan it again or bring one down to learn its weak point.` };
    }
    const info = [resistText(e.kind), habitatText(e.kind), 'weak point: its back, or while staggered'].filter((t) => t !== null).join(' · ');
    return { name: e.def.name, tag, hp: e.hp, max: e.maxHp, info };
  }

  onKill(e: Enemy, drops: [Item, number][]): void {
    this.personalKill(e, drops);
    this.worldKill(e);
  }

  /** What a kill gives the one who made it: the count, what they learn, the drops and an Apex sample. */
  personalKill(e: Enemy | null, drops: [Item, number][]): void {
    this.stats.kills++;
    for (const [item, qty] of drops) this.gain(item, qty);
    if (!e) return;
    const seen = observeKill(this.progress.research, e.kind);
    if (seen.gained > 0) this.hud.message(`Identified: ${e.def.name}. +${seen.gained} survey data.`);
    this.learn(seen.research);
    if (!e.boss) return;
    const sample = apexSample(e.boss);
    this.progress = { ...this.progress, research: { ...this.progress.research, data: this.progress.research.data + sample } };
    this.hud.message(`Apex sample uploaded: +${sample} survey data. Tier ${BOSS_IDS.indexOf(e.boss) + 1} research is open.`);
  }

  /** What a kill changes in the world, whoever made it: dungeon rooms, and a fallen Apex. */
  worldKill(e: Enemy): void {
    this.dungeons.onKill(e);
    if (!e.boss) return;
    const boss = e.boss;
    this.bossesDefeated = [...this.bossesDefeated, boss];
    this.updateBeacons();
    this.hud.setBoss(null);
    this.play('boss');
    this.hud.showBanner(`${BOSS_INFO[boss].name.toUpperCase()} SLAIN`, 5);
    const next: Record<BossId, string> = {
      brood_mother: "Mother's Mandible: craft the Mandible Pick and head for the Spore Forest.",
      elder: 'Spore Key: the Relay Vaults in the Acid Marsh will open for you.',
      leviathan: 'Leviathan Gland: craft the Resonator to find argentite in the Frost Peaks.',
      wyrm: 'Wyrm Scale: build a Crystal Forge to work void crystal.',
      queen: '',
    };
    if (next[boss]) this.hud.message(next[boss]);
    if (boss === 'queen') this.hud.message('The Hive Queen is dead. Her Hive Core can restart the jump drive on the orbital station.');
    this.save();
  }

  gain(item: Item, qty: number): void {
    this.progress = { ...this.progress, inventory: add(this.progress.inventory, item, qty) };
    this.hud.message(`+${qty} ${itemName(item)}`);
  }

  private blockStats(): { power: number; parry: number; gear: GearInstance | null } {
    const shield = equippedIn(this.progress, 'offhand');
    if (shield && !isBroken(shield)) return { power: scaledBlock(GEAR[shield.id], shield.quality), parry: GEAR[shield.id].parry ?? 1, gear: shield };
    const w = this.weapon();
    if (w && GEAR[w.id].block) return { power: scaledBlock(GEAR[w.id], w.quality), parry: GEAR[w.id].parry ?? 1, gear: w };
    return { power: 2, parry: 1, gear: null };
  }

  hitPlayer(raw: Damage, by: string, attacker: Enemy | null): void {
    if (this.deadFor !== null) return;
    const block = this.blockStats();
    const r = incomingDamage(raw, {
      blocking: this.blocking,
      parrying: this.blocking && this.time - this.blockStart < PARRY_WINDOW,
      dodging: this.dodgeT > 0,
      stamina: this.vitals.stamina,
      blockPower: block.power,
      parryBonus: block.parry,
      armor: totalArmor(this.progress),
      blockStaminaMult: staminaMultiplier(this.skills, 'blocking'),
    });
    if (r.outcome === 'dodged') return;
    this.vitals = { ...this.vitals, health: Math.max(0, this.vitals.health - r.damage), stamina: Math.max(0, this.vitals.stamina - r.staminaCost) };
    if (r.damage > 0 && this.vitals.health > 0) this.avatar.animator.play(Math.random() < 0.5 ? 'hit' : 'hit_2');
    this.lastHitBy = attacker && knowledgeOf(this.progress.research, attacker.kind) === 0 ? 'an unknown lifeform' : by;
    if (r.outcome === 'parried') {
      this.play('parry');
      this.train('blocking', 2);
      if (attacker) this.enemies.staggerNow(attacker);
      if (block.gear) this.wearGear(block.gear.uid, 1);
      return;
    }
    if (r.outcome === 'blocked') {
      this.play('block');
      this.train('blocking', 1);
      if (block.gear) this.wearGear(block.gear.uid, 1);
      this.hint('parry', 'Blocked. Raise your block [RMB] just as the blow lands to PARRY: no damage, and the attacker staggers for double damage.');
      return;
    }
    for (const g of activeGear(this.progress)) if (GEAR[g.id].armor) this.wearGear(g.uid, 1);
    if (r.outcome === 'guard_break') this.hud.message('Guard broken — out of stamina!');
    this.play('hurt');
    this.hud.hurtFlash();
    this.kick(Math.min(0.3, 0.06 + r.damage * 0.006));
  }

  /** Turrets swivel to the nearest hostile in range and loose a bolt every TURRET_INTERVAL seconds. */
  private stepTurrets(dt: number): void {
    for (const t of this.base.ofKind('turret')) {
      const s = t.state;
      if (s?.kind !== 'turret') throw new Error('turret without turret state');
      if (!t.powered) continue;
      const cd = (this.turretCooldown.get(t) ?? 0) - dt;
      this.turretCooldown.set(t, cd);
      const from = t.obj.position.clone().add(new THREE.Vector3(0, 1.5, 0));
      const target = this.enemies.list
        .filter((e) => !e.tamed && e.def.behaviour !== 'passive' && e.dungeonGuard === null)
        .map((e) => ({ e, d: Math.hypot(e.x - from.x, e.z - from.z) }))
        .filter((x) => x.d <= TURRET_RANGE)
        .sort((a, b) => a.d - b.d)[0]?.e;
      if (!target) continue;
      const aim = new THREE.Vector3(target.x, this.world.height(target.x, target.z) + target.lift + target.def.height * 0.5, target.z).sub(from);
      t.obj.getObjectByName(PIECE_PART.head)?.rotation.set(0, Math.atan2(aim.x, aim.z), 0);
      if (cd > 0) continue;
      const shot = fireTurret(s);
      if (!shot) continue;
      t.state = shot.state;
      this.turretCooldown.set(t, TURRET_INTERVAL);
      const dmg = { pierce: shot.damage };
      this.enemies.fire('bolt', from, aim, 50, dmg, (e) => {
        const r = this.enemies.damage(e, dmg, from, 0);
        if (r.drops) this.onKill(e, r.drops);
      });
      this.play('shoot');
    }
  }

  private hitPiece(p: BuiltPiece, damage: number, attacker: Enemy): void {
    this.play('hit');
    if (shapeOf(p.data.kind) === 'spikes') {
      const r = this.enemies.damage(attacker, { pierce: p.data.kind === 'timber_stakes' ? 35 : 25 }, p.obj.position, 0);
      if (r.drops) this.onKill(attacker, r.drops);
    }
    if (!this.base.damage(p, damage)) return;
    this.play('break');
    this.hud.message(`Your ${PIECES[p.data.kind].name} was destroyed!`);
    this.building.afterRemoval([p]);
  }

  // ---------- death ----------

  private die(): void {
    if (this.riding || this.ridingBeast) this.dismount();
    this.deadFor = RESPAWN_SECONDS;
    this.stats.deaths++;
    this.avatar.animator.play('death');
    this.mouseDown = false;
    this.blocking = false;
    this.dodgeT = 0;
    this.play('death');
    const nextId = Math.max(0, ...this.caches.map((c) => c.id)) + 1;
    const dropped = dropOnDeath(this.progress, this.caches, { x: this.pos.x, z: this.pos.z }, nextId);
    this.progress = dropped.progress;
    const fresh = dropped.caches.find((c) => c.id === nextId);
    if (fresh) this.addCache(fresh);
    this.foods = [];
    this.timed = {};
    this.refreshGearVisuals();
    el('dead-reason').textContent = this.lastHitBy === 'suffocation' ? 'You ran out of oxygen.' : `Killed by ${this.lastHitBy}.`;
    el('dead').hidden = false;
    this.closePanels();
    this.building.setActive(false);
    this.save();
  }

  private respawn(): void {
    this.deadFor = null;
    this.enemies.clear();
    const bed = this.spawn ? this.base.nearest(this.spawn.x, this.spawn.z, 2, (p) => p.data.kind === 'bed') : null;
    let spawn = bed ? { x: bed.data.x + 1.5, z: bed.data.z } : { x: 0, z: SPAWN_Z };
    if (!bed && this.spawn) {
      this.hud.message('Your bunk is gone. Re-printed at the pod.');
      this.spawn = null;
    }
    const feet = bed ? bed.obj.position.y + 0.5 : this.world.height(spawn.x, spawn.z);
    spawn = this.collide(spawn.x, spawn.z, PLAYER_RADIUS, feet);
    this.pos.set(spawn.x, 0, spawn.z);
    this.pos.y = this.base.groundHeight(spawn.x, spawn.z, feet + 0.5);
    this.velY = 0;
    this.vitals = newVitals(this.maxOxygen());
    // A bare respawn kit, so a lost cache never leaves you without a way to gather.
    if (!this.progress.gear.some((g) => GEAR[g.id].harvest)) {
      this.progress = addGear(this.progress, 'multitool');
      this.progress = toggleEquip(this.progress, this.progress.nextUid - 1);
      this.refreshGearVisuals();
    }
    this.avatar.animator.revive();
    el('dead').hidden = true;
    this.hud.message(this.caches.length ? 'Body re-printed. A recovery drone is bringing what you dropped home (yellow marker).' : 'Body re-printed.');
  }

  addCache(c: DeathCache): void {
    this.caches = [...this.caches.filter((x) => x.id !== c.id), c];
    const mesh = makeCache();
    mesh.position.set(c.x, this.world.height(c.x, c.z), c.z);
    this.world.scene.add(mesh);
    this.cacheMeshes.set(c.id, mesh);
  }

  /** Move a cache (a drone carrying it); `y` null sets it on the ground. */
  moveCache(id: number, x: number, z: number, y: number | null): void {
    this.caches = this.caches.map((c) => (c.id === id ? { ...c, x, z } : c));
    this.cacheMeshes.get(id)?.position.set(x, y ?? this.world.height(x, z), z);
  }

  removeCacheMesh(id: number): void {
    const mesh = this.cacheMeshes.get(id);
    if (mesh) {
      this.world.scene.remove(mesh);
      disposeAll(mesh);
    }
    this.cacheMeshes.delete(id);
  }

  // ---------- items & gear ----------

  maxOxygen(): number {
    return BASE_O2 + this.progress.o2Tanks * O2_PER_TANK;
  }

  /** Re-dress the avatar: held items, armor tints, cloak. */
  refreshGearVisuals(): void {
    const hand = equippedIn(this.progress, 'hand');
    const off = equippedIn(this.progress, 'offhand');
    this.avatar.tool.clear();
    this.avatar.offhand.clear();
    if (hand) this.avatar.tool.add(makeGearMesh(hand.id));
    if (off) this.avatar.offhand.add(makeGearMesh(off.id));
    const tint = (slot: Slot, mat: THREE.MeshStandardMaterial) => {
      const g = equippedIn(this.progress, slot);
      const tier = g ? g.id.split('_')[0] : null;
      const base = mat.userData.base as THREE.Color;
      mat.color.copy(base);
      if (tier && ARMOR_TINT[tier]) mat.color.lerp(new THREE.Color(ARMOR_TINT[tier]), 0.7);
    };
    tint('head', this.avatar.helmet);
    tint('chest', this.avatar.torso);
    tint('legs', this.avatar.legs);
    // A cape shows on your back; the Thermal Cloak (utility) still reads as one.
    const cape = equippedIn(this.progress, 'back') ?? (equippedIn(this.progress, 'utility')?.id === 'thermal_cloak' ? equippedIn(this.progress, 'utility') : null);
    this.avatar.cloak.visible = cape !== null;
    if (cape) (this.avatar.cloak.material as THREE.MeshStandardMaterial).color.setHex(CAPE_TINT[cape.id] ?? P.ice);
  }

  toggleEquip(uid: number): void {
    this.progress = toggleEquip(this.progress, uid);
    this.refreshGearVisuals();
  }

  useItem(item: Item): void {
    if (count(this.progress.inventory, item) === 0) return;
    if (item === 'medkit') return this.useMedkit();
    if (item === 'o2_canister') {
      this.vitals = { ...this.vitals, oxygen: Math.min(this.vitals.maxOxygen, this.vitals.oxygen + 60) };
      this.progress = { ...this.progress, inventory: pay(this.progress.inventory, { o2_canister: 1 }) };
      this.play('pickup');
      return this.hud.message('O2 canister vented into the suit. +60 oxygen.');
    }
    if (isTonic(item)) {
      const ready = this.tonicReady.get(item) ?? 0;
      if (this.time < ready) return this.hud.message(`${itemName(item)}: your body needs ${Math.ceil(ready - this.time)} s more before another.`);
      const r = drink(item, this.timed);
      this.timed = r.timed;
      if (r.heal) this.vitals = { ...this.vitals, health: Math.min(this.vitals.maxHealth, this.vitals.health + r.heal) };
      this.tonicReady.set(item, this.time + TONIC_COOLDOWN);
      this.progress = { ...this.progress, inventory: pay(this.progress.inventory, { [item]: 1 }) };
      this.play('eat');
      this.gesture();
      return this.hud.message(`Drank ${itemName(item)}.`);
    }
    if (!isFood(item)) return;
    const r = eat(this.foods, item);
    if (!r.ok) return this.hud.message(r.reason);
    this.foods = r.foods;
    this.progress = { ...this.progress, inventory: pay(this.progress.inventory, { [item]: 1 }) };
    this.play('eat');
    this.gesture();
    // A meal at a table in a pressurised habitat lifts Morale straight away.
    const room = this.base.pressurisedRoomAt(this.pos.x, this.pos.y, this.pos.z);
    if (room && this.base.piecesIn(room).some((p) => p.data.kind === 'table')) {
      this.timed = applyTimed(this.timed, 'morale', moraleDuration(this.base.comfort(room)));
      return this.hud.message(`Ate ${itemName(item)} at the table. Morale up.`);
    }
    this.hud.message(`Ate ${itemName(item)}.`);
  }

  useMedkit(): void {
    if (count(this.progress.inventory, 'medkit') === 0) return this.hud.message('No medkits. Craft one at a fabricator.');
    if (this.vitals.health >= this.vitals.maxHealth) return this.hud.message('Already at full health.');
    this.progress = { ...this.progress, inventory: pay(this.progress.inventory, { medkit: 1 }) };
    this.vitals = { ...this.vitals, health: Math.min(this.vitals.maxHealth, this.vitals.health + 45) };
    this.play('pickup');
    this.hud.message('Medkit used. +45 health.');
  }

  // ---------- panels ----------

  panelActions(): PanelActions {
    return {
      toggleEquip: (uid) => {
        this.toggleEquip(uid);
        this.openInventory();
      },
      useItem: (item) => {
        this.useItem(item);
        this.openInventory();
      },
      craft: (id) => this.interactions.craft(id),
      upgrade: (uid) => this.interactions.upgrade(uid),
      repair: (uid) => this.interactions.repair(uid),
      setCraftTab: (t) => {
        this.craftTab = t;
        this.interactions.renderCraft();
      },
      station: (a) => this.interactions.stationAction(a),
      buy: (offer) => this.trade(buy(this.progress.inventory, offer), `Bought ${itemName(offer.item)} ×${offer.qty}.`),
      sell: (item) => this.trade(sell(this.progress.inventory, item), `Sold your ${itemName(item)}.`),
      research: (id) => {
        this.progress = { ...this.progress, research: research(this.progress.research, id, this.bossesDefeated) };
        this.play('craft');
        this.hud.message(`Researched ${TECH_NODES[id].name}.`);
        this.save();
        this.openResearch();
      },
      analyse: (item) => {
        const r = analyse(this.progress.research, this.progress.inventory, item);
        const kind = specimenCreature(item);
        const fresh = kind !== null && knowledgeOf(this.progress.research, kind) < 3;
        this.learn(r.research);
        this.progress = { ...this.progress, inventory: pay(this.progress.inventory, { [item]: 1 }) };
        this.play('craft');
        this.hud.message(`${itemName(item)} analysed: +${r.gained} data.${fresh ? ` The ${CREATURES[kind].name} is studied: its full entry is in your journal.` : ''}`);
        this.openResearch();
      },
      setResearchTab: (b) => {
        this.researchTab = b;
        this.openResearch();
      },
      uplink: () => {
        const gained = this.flight.uplink();
        this.hud.message(`Uploaded: +${gained} survey data.`);
        this.save();
        this.openResearch();
      },
      fly: (id) => this.flight.fly(id),
      queue: (id, n) => this.interactions.queueRecipe(id, n),
      collectQueue: () => this.interactions.collectQueue(),
      clearQueue: () => this.interactions.clearQueue(),
      ending: (choice) => {
        this.closePanels();
        this.onVictory(this.stats, Math.floor(this.time / DAY_LENGTH) + 1, choice, this.progress.research.logs.length);
      },
    };
  }

  private trade(r: TradeResult, done: string): void {
    if (!r.ok) return this.hud.message(r.reason);
    this.progress = { ...this.progress, inventory: r.inventory };
    this.play('pickup');
    this.hud.message(done);
    this.openTrader(this.tradingInOrbit);
    this.save();
  }

  /** The salvager in the forest, or the orbital trader with its spacefaring stock. */
  openTrader(orbit: boolean): void {
    this.mouseDown = false;
    this.tradingInOrbit = orbit;
    this.panels.trader(this.progress.inventory, this.panelActions(), orbit ? ORBIT_SHOP : SHOP, orbit ? 'Orbital trader' : 'Salvager');
    this.releasePointer();
  }

  /** The Survey Lab, or the station's uplink (which also takes data chips). */
  openResearch(uplink = this.researchUplink): void {
    this.mouseDown = false;
    this.researchUplink = uplink;
    this.panels.research(this.progress, this.bossesDefeated, this.researchTab, this.panelActions(), uplink);
    this.releasePointer();
  }

  openTravel(): void {
    this.mouseDown = false;
    this.panels.travel(this.flight.destinations(), count(this.progress.inventory, 'fuel_cell'), this.panelActions());
    this.releasePointer();
  }

  openEnding(): void {
    this.mouseDown = false;
    this.panels.ending(this.progress.research.logs, this.panelActions());
    this.releasePointer();
  }

  openInventory(): void {
    this.mouseDown = false;
    this.panels.inventory(this.progress, carryWeight(this.progress), maxCarry(this.progress, this.carryBonus()), this.panelActions());
    this.releasePointer();
  }

  closePanels(): void {
    this.panels.close();
    this.openStation = null;
    if (this.deadFor === null) this.lockPointer();
  }

  // ---------- map pins ----------

  private pin(x: number, z: number, remove: boolean): void {
    if (remove) {
      const near = this.pins.map((p, i) => ({ i, d: Math.hypot(p.x - x, p.z - z) })).sort((a, b) => a.d - b.d)[0];
      if (near && near.d < 15) this.pins = this.pins.filter((_, i) => i !== near.i);
      return;
    }
    if (this.pins.length >= 50) return this.hud.message('Too many pins (50). Right-click one to remove it.');
    const n = Math.max(0, ...this.pins.map((p) => Number(p.label.replace('Pin ', '')) || 0)) + 1;
    this.pins = [...this.pins, { x, z, label: `Pin ${n}` }];
  }

  // ---------- riding ----------

  mountBeast(e: Enemy): void {
    if (!e.def.mount) throw new Error(`${e.kind} is not a mount`);
    this.ridingBeast = e;
    e.ridden = true;
    this.beastHeading = e.obj.rotation.y;
    this.sledSpeed = 0;
    this.hud.message(`Riding the ${e.def.name}. W/S speed, A/D steer, E to get off.`);
  }

  /** Steer a ridden mount like the sled, at its own top speed, with its legs doing the work. */
  private updateBeast(dt: number): void {
    const e = this.ridingBeast as Enemy;
    if (!this.enemies.list.includes(e)) {
      this.ridingBeast = null;
      return;
    }
    const top = e.def.mount?.speed ?? 6;
    if (!this.panels.open) {
      if (this.held('left')) this.beastHeading += dt * 2;
      if (this.held('right')) this.beastHeading -= dt * 2;
      const want = this.held('forward') ? top : this.held('back') ? -top * 0.3 : 0;
      this.sledSpeed += (want - this.sledSpeed) * Math.min(1, dt * 2);
    }
    const h = this.beastHeading;
    const next = this.collide(e.x + Math.sin(h) * this.sledSpeed * dt, e.z + Math.cos(h) * this.sledSpeed * dt, e.def.radius, this.pos.y);
    const r = Math.hypot(next.x, next.z);
    const k = r > this.world.radius - 2 && !inPocket(next.x) ? (this.world.radius - 2) / r : 1;
    e.x = next.x * k;
    e.z = next.z * k;
    const ground = this.world.height(e.x, e.z);
    e.obj.position.set(e.x, ground, e.z);
    e.obj.rotation.y = h;
    e.animator?.setLoop(Math.abs(this.sledSpeed) > top * 0.6 ? 'run' : Math.abs(this.sledSpeed) > 0.3 ? 'move' : 'idle');
    e.animator?.update(dt);
    this.pos.set(e.x, ground + e.def.height * 0.55, e.z);
    this.facing = h;
    this.velY = 0;
    this.grounded = true;
    this.avatar.animator.setLoop('idle');
    this.avatar.animator.update(dt);
    this.placeAvatar();
  }

  mount(sled: BuiltPiece): void {
    const driver = this.coop?.driverOf(sled) ?? -1;
    const me = this.coop?.role === 'guest' ? this.coop.id : 0;
    if (driver !== -1 && driver !== me) return this.hud.message('Someone else is driving that Rover.');
    this.riding = sled;
    this.sledSpeed = 0;
    this.hud.message('Driving the Rover. W/S throttle, A/D steer, E to get out.');
  }

  dismount(): void {
    const beast = this.ridingBeast;
    if (beast) {
      this.ridingBeast = null;
      beast.ridden = false;
      this.sledSpeed = 0;
      const off = this.collide(beast.x + beast.def.radius + 1, beast.z, PLAYER_RADIUS, this.pos.y);
      this.pos.set(off.x, this.world.height(off.x, off.z) + 0.5, off.z);
      return;
    }
    const sled = this.riding;
    if (!sled) return;
    this.riding = null;
    const lights = sled.obj.getObjectByName(PIECE_PART.lit);
    if (lights) lights.visible = false;
    this.sledSpeed = 0;
    const off = this.collide(sled.data.x + 1.6, sled.data.z, PLAYER_RADIUS, this.pos.y);
    this.pos.set(off.x, this.world.height(off.x, off.z) + 0.5, off.z);
  }

  // ---------- input ----------

  private bindInput(): void {
    addEventListener('keydown', (e) => {
      if (e.code === 'Tab') e.preventDefault();
      this.keys.add(e.code);
      if (e.repeat) return;
      if (this.paused || this.deadFor !== null) return;
      this.onKey(e.code);
    });
    addEventListener('keyup', (e) => this.keys.delete(e.code));
    addEventListener('blur', () => {
      this.keys.clear();
      this.mouseDown = false;
      this.blocking = false;
    });
    this.canvas.addEventListener('contextmenu', (e) => e.preventDefault());
    this.canvas.addEventListener('mousedown', (e) => {
      if (this.paused || this.panels.open) return;
      if (document.pointerLockElement !== this.canvas) this.lockPointer();
      if (this.deadFor !== null) return;
      if (e.button === 2 && !this.building.active) {
        this.blocking = true;
        this.blockStart = this.time;
      }
      if (e.button === 1) {
        e.preventDefault();
        if (!this.building.active && this.attackCd <= 0 && !this.riding && !this.ridingBeast) this.attack(true);
      }
      if (e.button !== 0) return;
      if (this.building.active) this.building.place();
      else if (!this.riding && !this.ridingBeast) this.mouseDown = true;
    });
    addEventListener('mouseup', (e) => {
      if (e.button === 0) this.mouseDown = false;
      if (e.button === 2) this.blocking = false;
    });
    addEventListener('mousemove', (e) => {
      if (document.pointerLockElement !== this.canvas || this.paused) return;
      const k = MOUSE_SCALE * this.settings.sensitivity;
      this.look(e.movementX * k, e.movementY * k * (this.settings.invertY ? -1 : 1));
    });
    addEventListener('wheel', (e) => {
      if (this.paused || this.panels.open || !this.building.active) return;
      this.building.cycle(e.deltaY > 0 ? 1 : -1);
    });
  }

  /** What the music should sound like right now. */
  private mood(biome: Biome): Mood {
    if (this.enemies.list.some((e) => e.boss && Math.hypot(e.x - this.pos.x, e.z - this.pos.z) < 60)) return 'boss';
    if (inStation(this.pos.x, this.pos.z)) return 'orbit';
    if (inPocket(this.pos.x)) return 'dungeon';
    if (this.director.active) return 'event';
    if (this.world.isNight(this.time)) return 'night';
    return biome;
  }

  /** Turn the camera by (dx, dy) radians: mouse and right stick. */
  look(dx: number, dy: number): void {
    this.camYaw -= dx;
    this.camPitch = THREE.MathUtils.clamp(this.camPitch + dy, -0.35, 1.15);
  }

  /** What the gamepad drives each frame. */
  private padTarget(): PadTarget {
    return {
      onAction: (a) => {
        if (this.deadFor === null) this.onAction(a);
      },
      look: (dx, dy) => this.look(dx, dy),
      // Triggers act on their edges only, so a pad left plugged in never fights the mouse.
      setAttack: (down) => {
        if (down === this.padAttack) return;
        this.padAttack = down;
        if (down && this.building.active) return this.building.place();
        if (!this.riding && !this.ridingBeast) this.mouseDown = down;
      },
      setBlock: (down) => {
        if (down === this.padBlock) return;
        this.padBlock = down;
        if (down && !this.building.active) this.blockStart = this.time;
        this.blocking = down && !this.building.active;
      },
      nextHotbar: () => {
        const items = this.hotbarItems();
        if (items.length === 0) return;
        const i = items.findIndex((g) => g.uid === this.weapon()?.uid);
        this.toggleEquip(items[(i + 1) % items.length].uid);
      },
      pause: () => (this.panels.open ? this.closePanels() : this.onPause()),
    };
  }

  private onKey(code: string): void {
    if (code === 'Escape') {
      // Esc is also the browser's pointer-unlock key: re-locking here would be undone at once and read
      // as a pause, so the next click on the canvas re-locks instead.
      if (this.panels.open) {
        this.panels.close();
        this.openStation = null;
      } else if (this.map.open) this.map.toggle();
      else if (this.building.active) this.building.setActive(false);
      else this.onPause();
      return;
    }
    // Build mode's own keys come first while building.
    if (this.building.active && !this.panels.open && BUILD_KEYS.includes(code)) return this.building.onKey(code);
    const action = ACTION_IDS.find((a) => this.settings.keys[a] === code && a !== 'alt') ?? null;
    if (action) return this.onAction(action);
    if (this.panels.open || this.riding || this.ridingBeast) return;
    const digit = code.startsWith('Digit') ? Number(code.slice(5)) - 1 : -1;
    if (digit < 0) return;
    const g = this.hotbarItems()[digit];
    if (g) this.toggleEquip(g.uid);
  }

  /** What each bound action does when its key goes down (keyboard or gamepad). */
  onAction(action: Action): void {
    if (action === 'inventory') return this.panels.kind === 'inventory' ? this.closePanels() : this.openInventory();
    if (action === 'skills') {
      if (this.panels.kind === 'skills') return this.closePanels();
      this.panels.skills(this.skills);
      return this.releasePointer();
    }
    if (action === 'journal') {
      if (this.panels.kind === 'journal') return this.closePanels();
      this.panels.journal(this.progress.research);
      return this.releasePointer();
    }
    if (action === 'interact') return this.interactions.interact();
    if (action === 'map') {
      this.map.toggle();
      // Free the cursor so pins can be clicked on the map.
      return this.map.open ? this.releasePointer() : this.lockPointer();
    }
    if (this.panels.open) return;
    if (this.riding || this.ridingBeast) return;
    if (action === 'jump' && this.grounded) {
      const spent = spendStamina(this.vitals, JUMP_STAMINA);
      if (spent) {
        this.vitals = spent;
        this.velY = JUMP_VELOCITY * (hasModule(this.progress, 'servo') ? 1.15 : 1);
      }
    }
    if (action === 'dodge') this.dodge();
    if (action === 'crouch') {
      this.crouched = !this.crouched;
      this.hint('sneak', 'Crouched: creatures notice you from much closer, and sleeping guards stay asleep. Hit an unaware creature for a backstab: three times the damage.');
    }
    if (action === 'medkit') this.useMedkit();
    if (action === 'heavy' && !this.building.active && this.attackCd <= 0) this.attack(true);
    if (action === 'build') this.building.setActive(!this.building.active);
    // Build mode has its own keys; scan and grapple step aside for them.
    if (this.building.active) return;
    if (action === 'scan') this.suit.scan();
    if (action === 'grapple') this.suit.fireGrapple();
    if (action === 'terraform' && this.terraformerInHand()) {
      this.terraformMode = TERRAFORM_MODES[(TERRAFORM_MODES.indexOf(this.terraformMode) + 1) % TERRAFORM_MODES.length];
      this.hud.message(`Terraformer: ${this.terraformMode}`);
    }
  }

  /** How far creatures notice you, as a fraction of normal: crouching cuts it, Sneak skill cuts it further. */
  stealth(): number {
    return this.crouched ? 0.35 - 0.2 * (this.skills.sneak / 100) : 1;
  }

  /** Extra carry weight from a Burden Stim. */
  carryBonus(): number {
    return (this.timed.unburdened ?? 0) > 0 ? UNBURDENED_CARRY : 0;
  }

  /** A point as the surface map sees it: anything underground shows at its dungeon's entrance. */
  surfacePos(x = this.pos.x, z = this.pos.z): { x: number; z: number } {
    const site = this.world.siteAt(x, z);
    if (!site) return { x, z };
    const e = this.dungeons.entranceOf(site).entrance as { x: number; z: number };
    return { x: e.x, z: e.z };
  }

  /** Move the player somewhere else entirely (dungeon stairs), standing, facing `yaw`. */
  teleport(x: number, z: number, yaw: number): void {
    this.pos.set(x, this.world.height(x, z), z);
    this.velY = 0;
    this.camYaw = yaw;
    this.facing = yaw + Math.PI;
    this.placeAvatar();
  }

  private dodge(): void {
    if (this.dodgeT > 0) return;
    // In the air, a jetpack turns the roll into a dash on the suit cell.
    if (!this.grounded) {
      if (!this.suit.dash()) return;
    } else {
      const spent = spendStamina(this.vitals, DODGE_STAMINA);
      if (!spent) return this.hud.message('Too exhausted to dodge.');
      this.vitals = spent;
    }
    this.dodgeT = DODGE_TIME;
    const fwd = new THREE.Vector3(-Math.sin(this.camYaw), 0, -Math.cos(this.camYaw));
    const right = new THREE.Vector3(Math.cos(this.camYaw), 0, -Math.sin(this.camYaw));
    this.dodgeDir.set(0, 0, 0);
    if (this.held('forward')) this.dodgeDir.add(fwd);
    if (this.held('back')) this.dodgeDir.sub(fwd);
    if (this.held('right')) this.dodgeDir.add(right);
    if (this.held('left')) this.dodgeDir.sub(right);
    if (this.dodgeDir.lengthSq() === 0) this.dodgeDir.copy(fwd).negate();
    this.dodgeDir.normalize();
    this.play('dodge');
    this.avatar.animator.play('roll', 1.5);
  }

  // ---------- persistence ----------

  /** Who the ground cover bends away from: you, then the creatures nearest you. */
  private pushers(): { x: number; z: number; r: number }[] {
    const near = this.enemies.list
      .map((e) => ({ x: e.x, z: e.z, r: 0.6 + e.def.radius * 1.4, d: Math.hypot(e.x - this.pos.x, e.z - this.pos.z) }))
      .filter((e) => e.d < 40)
      .sort((a, b) => a.d - b.d)
      .slice(0, 7);
    return [{ x: this.pos.x, z: this.pos.z, r: 1.4 }, ...near];
  }

  private smokeTimer = 0;
  private readonly flyers: Flyers;
  private breathTimer = 0;
  private lastFacing = Math.PI;
  /** Camera shake left, in metres; and seconds of hit-stop left. */
  private shake = 0;
  private hitStop = 0;
  private readonly visor = new VisorRain(el('hud'));

  /** Smelters, kilns, furnaces and stoves at work smoke from the top, if you're near enough to see it. */
  private emitSmoke(dt: number): void {
    this.smokeTimer -= dt;
    if (this.smokeTimer > 0) return;
    this.smokeTimer = 0.22;
    for (const p of this.base.pieces) {
      const s = p.state;
      const working = (s && isProcessor(s) && processorBusy(s)) || (s?.kind === 'stove' && s.slots.length > 0);
      const from = SMOKE_FROM[p.data.kind];
      if (!working || !from || Math.hypot(p.data.x - this.pos.x, p.data.z - this.pos.z) > SMOKE_RANGE) continue;
      this.fx.smoke(p.obj.localToWorld(new THREE.Vector3(...from)), windUniforms.windStrength.value);
    }
  }

  /** Where every player in this world stands: you, and co-op guests if you host. */
  playerSpots(): { x: number; z: number }[] {
    return [this.pos, ...(this.coop?.role === 'host' ? this.coop.targets().map((t) => t.pos) : [])];
  }

  /** The world and character as they are now, in save form. */
  saveData(): SaveData {
    return {
      version: SAVE_VERSION,
      seed: this.world.seed,
      player: { x: this.pos.x, y: this.pos.y, z: this.pos.z },
      progress: this.progress,
      skills: this.skills,
      pieces: this.base.pieces.map((p) => ({ ...p.data, hp: p.hp, y: p.obj.position.y, ...(p.state ? { state: p.state } : {}), ...(p.open ? { open: true as const } : {}) })),
      time: this.time,
      bossesDefeated: this.bossesDefeated,
      caches: this.caches,
      foods: this.foods,
      explored: encodeExplored(this.explored),
      stats: this.stats,
      world: { ...this.worldState, depleted: this.world.depletedNodes() },
      tamed: this.enemies.saveTamed(),
      pins: this.pins,
      hints: [...this.hints],
      statuses: this.timed,
      spawn: this.spawn,
      terrain: encodeEdits(this.world.edits),
      pilot: this.pilot,
      bench: this.bench,
    };
  }

  /** Save to this game's slot. A co-op guest saves only their character, into their own world's slot. */
  save(): void {
    try {
      let data = this.saveData();
      if (this.coop?.role === 'guest') {
        const own = localStorage.getItem(this.saveKey);
        if (own === null) throw new Error(`the slot ${this.saveKey} this character came from is gone`);
        data = keepCharacter(parseSave(own), data);
      }
      localStorage.setItem(this.saveKey, JSON.stringify(data));
    } catch (err) {
      this.hud.message(`Save failed: ${(err as Error).message}`);
    }
  }

  private setRenderScale(pixelRatio: number): void {
    this.renderer.setPixelRatio(pixelRatio);
    this.composer.setPixelRatio(pixelRatio);
    this.resize();
  }

  private resize(): void {
    this.renderer.setSize(innerWidth, innerHeight, false);
    this.composer.setSize(innerWidth, innerHeight);
    this.camera.aspect = innerWidth / innerHeight;
    this.camera.updateProjectionMatrix();
  }
}

export const BOSS_COLORS: Record<BossId, string> = {
  brood_mother: css(BOSS_INK.brood_mother), elder: css(BOSS_INK.elder), leviathan: css(BOSS_INK.leviathan), wyrm: css(BOSS_INK.wyrm), queen: css(BOSS_INK.queen),
};
