// Dungeon runtime: going down and back up, the interior meshes, guards, chests and traps.
import * as THREE from 'three';
import {
  chestLoot, chestSpot, DUNGEONS, exitSpot, guardSpots, roomAt, roomCentre, ROOM_SIZE, WALL_HEIGHT_DUNGEON, type DungeonKind,
} from '../sim/dungeon';
import { rollStars, SITE_WILDNESS } from '../sim/creatures';
import type { Item } from '../sim/items';
import { P } from './palette';
import { disposeAll, makeCrate, makeEntrance, makeInterior, makeWarningRing, type InteriorInks } from './models';
import { FLOOR_PLATE, HIDE, ROCK, RUST, SHUTTER } from './textures';
import type { DungeonSite, PoiRuntime } from './world';
import type { Enemy } from './enemies';
import type { Game } from './game';

const INKS: Record<DungeonKind, InteriorInks> = {
  crypt: { wall: P.violet, floor: P.plum, ceiling: P.ink, glow: P.magenta, wallSurface: ROCK, floorSurface: ROCK },
  drowned: { wall: P.teal, floor: P.ink, ceiling: P.night, glow: P.acid, wallSurface: RUST, floorSurface: FLOOR_PLATE },
  icecave: { wall: P.glacier, floor: P.ice, ceiling: P.plum, glow: P.ice, wallSurface: ROCK, floorSurface: ROCK },
  hive: { wall: P.rust, floor: P.ochre, ceiling: P.plum, glow: P.crystal, wallSurface: HIDE, floorSurface: SHUTTER },
};

const HINTS: Record<DungeonKind, string> = {
  crypt: 'An Overgrown Wreck: the Holders\' lander, wrapped in spores. Vents puff spores in some rooms; keep moving. Its Warden guards the deepest room.',
  drowned: 'A Relay Vault the Holders built to keep their relays dry, long since flooded. Salvage heaps line the halls; acid pools burn. A Sentinel waits at the bottom.',
  icecave: 'A Buried Habitat the Holders sank into the ice: freezing without a Thermal Cloak. Ice spikes erupt under your feet — watch for the rings.',
  hive: 'A Hive Tunnel. Spore vents and swarms; the Hive Tyrant calls skitters to its side.',
};

/** Spore vents puff, ice spikes erupt and acid burns on these beats while you stand in a trapped room. */
const TRAP_EVERY = { spores: 5, spikes: 4, acid: 1 } as const;
const SPIKE_WINDUP = 1;
const PUDDLE_RADIUS = 1.4;
const PUDDLES = [{ x: 2.5, z: -1 }, { x: -2.5, z: -1 }];

interface Spike {
  x: number;
  z: number;
  t: number;
  ring: THREE.Mesh;
}

export class Dungeons {
  current: DungeonSite | null = null;
  private interior: THREE.Group | null = null;
  private readonly chests = new Map<number, THREE.Object3D>();
  /** Guards killed this session, per entrance, so leaving and coming back doesn't refill a dungeon. */
  private readonly killed = new Map<number, Set<string>>();
  private trapTimer = 0;
  /** Sites whose guards are out (by entrance POI id): wherever a player is underground. Not on guests. */
  private readonly guarded = new Set<number>();
  private spike: Spike | null = null;

  constructor(private readonly g: Game) {}

  /** The surface entrance a dungeon belongs to. */
  entranceOf(site: DungeonSite): PoiRuntime {
    const rt = this.g.world.pois.find((p) => p.poi.id === site.poi.id);
    if (!rt?.entrance) throw new Error(`Dungeon ${site.poi.id} has no surface entrance`);
    return rt;
  }

  siteOf(rt: PoiRuntime): DungeonSite {
    const site = this.g.world.dungeons.find((d) => d.poi.id === rt.poi.id);
    if (!site) throw new Error(`POI ${rt.poi.id} (${rt.poi.kind}) leads to no dungeon`);
    return site;
  }

  /** Go down: build the interior and put the player by the way out. */
  enter(rt: PoiRuntime): void {
    const site = this.siteOf(rt);
    this.build(site);
    const exit = exitSpot(site.origin, site.layout);
    this.g.teleport(exit.x, exit.z - 4, 0);
    this.g.play('portal');
    this.g.hud.showBanner(DUNGEONS[site.kind].name.toUpperCase());
    this.g.hint(`dungeon_${site.kind}`, HINTS[site.kind]);
    this.g.save();
  }

  /** Climb out to the surface entrance. */
  leave(): void {
    const site = this.current;
    if (!site) throw new Error('Leaving a dungeon while not in one');
    const rt = this.entranceOf(site);
    this.teardown();
    const e = rt.entrance as { x: number; z: number };
    // Step out in front of the entrance, facing away from it.
    const away = Math.atan2(e.x - rt.poi.x, e.z - rt.poi.z);
    this.g.teleport(e.x + Math.sin(away) * 1.5, e.z + Math.cos(away) * 1.5, away + Math.PI);
    this.g.play('portal');
    this.g.save();
  }

  /** Rebuild the interior after loading a save made underground. */
  resume(site: DungeonSite): void {
    this.build(site);
  }

  /** Called each frame. Tears the interior down if the player left it some other way (death, respawn). */
  update(dt: number): void {
    // The host (or a solo player) keeps guards in every site someone is in; a guest sees the host's.
    if (this.g.coop?.role !== 'guest') this.stepGuards();
    const site = this.current;
    if (!site) return;
    if (this.g.world.siteAt(this.g.pos.x, this.g.pos.z) !== site) {
      this.teardown();
      return;
    }
    this.stepTraps(site, dt);
  }

  /** Exit and unopened chests, for the interact prompt. */
  targets(): { kind: 'exit' | 'chest'; x: number; z: number; room: number }[] {
    const site = this.current;
    if (!site) return [];
    const out: { kind: 'exit' | 'chest'; x: number; z: number; room: number }[] = [];
    const exit = exitSpot(site.origin, site.layout);
    out.push({ kind: 'exit', x: exit.x, z: exit.z, room: site.layout.entrance });
    for (const room of this.chests.keys()) {
      const p = chestSpot(site.origin, site.layout.rooms[room]);
      out.push({ kind: 'chest', x: p.x, z: p.z, room });
    }
    return out;
  }

  openChest(room: number): void {
    const site = this.current;
    const mesh = this.chests.get(room);
    if (!site || !mesh) throw new Error(`No unopened chest in room ${room}`);
    const loot = chestLoot(site.kind, site.seed, room, room === site.layout.reward);
    for (const [item, qty] of Object.entries(loot) as [Item, number][]) this.g.gain(item, qty);
    if (room === site.layout.reward) this.g.findLog(`site:${site.kind}`);
    this.chestOpened(site.poi.id, room);
    this.g.coop?.chestOpened(site.poi.id, room);
    this.g.play('pickup');
    this.g.save();
  }

  /** A chest in site `id` was opened, here or by another player: it's empty for everyone from now on. */
  chestOpened(id: number, room: number): void {
    const key = `${id}:${room}`;
    if (!this.g.worldState.dungeonChests.includes(key)) this.g.worldState = { ...this.g.worldState, dungeonChests: [...this.g.worldState.dungeonChests, key] };
    const mesh = this.current?.poi.id === id ? this.chests.get(room) : undefined;
    if (!mesh) return;
    this.g.world.scene.remove(mesh);
    disposeAll(mesh);
    this.chests.delete(room);
  }

  onKill(e: Enemy): void {
    if (e.dungeonGuard === null) return;
    // The guard's key starts with its site's entrance id; the killer may be anyone, anywhere.
    const site = this.g.world.dungeons.find((d) => d.poi.id === Number((e.dungeonGuard as string).split(':')[0]));
    if (!site) throw new Error(`Guard ${e.dungeonGuard} belongs to no dungeon`);
    let set = this.killed.get(site.poi.id);
    if (!set) this.killed.set(site.poi.id, (set = new Set()));
    set.add(e.dungeonGuard);
    if (e.def.behaviour !== 'miniboss' || this.g.worldState.cleared.includes(site.poi.id)) return;
    this.g.worldState = { ...this.g.worldState, cleared: [...this.g.worldState.cleared, site.poi.id] };
    this.g.hud.showBanner(`${e.def.name.toUpperCase()} FALLS`);
    this.g.save();
  }

  private build(site: DungeonSite): void {
    if (this.current) this.teardown();
    this.current = site;
    const rooms = site.layout.rooms.map((r) => roomCentre(site.origin, r));
    this.interior = makeInterior(site.walls, rooms, ROOM_SIZE, WALL_HEIGHT_DUNGEON, INKS[site.kind]);
    const exit = exitSpot(site.origin, site.layout);
    const way = makeEntrance(site.kind === 'drowned' ? 'crypt' : site.kind, INKS[site.kind].glow);
    // The way out is the surface doorway turned to face into the room, its body sunk into the south wall.
    way.position.set(exit.x, 0, exit.z + 1.3);
    way.rotation.y = Math.PI;
    this.interior.add(way);
    if (site.kind === 'drowned') {
      for (const r of site.layout.rooms) {
        if (!r.trap) continue;
        const c = roomCentre(site.origin, r);
        for (const p of PUDDLES) {
          const pool = new THREE.Mesh(new THREE.CircleGeometry(PUDDLE_RADIUS, 16), new THREE.MeshBasicMaterial({ color: P.acid, transparent: true, opacity: 0.75 }));
          pool.rotation.x = -Math.PI / 2;
          pool.position.set(c.x + p.x, 0.03, c.z + p.z);
          this.interior.add(pool);
        }
      }
    }
    this.g.world.scene.add(this.interior);
    this.placeChests(site);
  }

  /** Crates in the rooms whose chest nobody has opened. */
  private placeChests(site: DungeonSite): void {
    const opened = new Set(this.g.worldState.dungeonChests);
    site.layout.rooms.forEach((r, i) => {
      if (!r.chest || opened.has(`${site.poi.id}:${i}`)) return;
      const crate = makeCrate();
      const p = chestSpot(site.origin, r);
      crate.position.set(p.x, 0, p.z);
      this.g.world.scene.add(crate);
      this.chests.set(i, crate);
    });
  }

  /** Bring out the guards of every site a player is in; send home those of sites now empty. */
  private stepGuards(): void {
    const occupied = new Set<DungeonSite>();
    for (const p of this.g.playerSpots()) {
      const s = this.g.world.siteAt(p.x, p.z);
      if (s) occupied.add(s);
    }
    for (const s of occupied) {
      if (this.guarded.has(s.poi.id)) continue;
      this.guarded.add(s.poi.id);
      this.spawnGuards(s);
    }
    for (const id of [...this.guarded]) {
      if ([...occupied].some((s) => s.poi.id === id)) continue;
      this.guarded.delete(id);
      this.g.enemies.clearGuards(id);
    }
  }

  private spawnGuards(site: DungeonSite): void {
    const dead = this.killed.get(site.poi.id) ?? new Set<string>();
    const cleared = this.g.worldState.cleared.includes(site.poi.id);
    site.layout.rooms.forEach((r, i) => {
      guardSpots(site.origin, r).forEach((p, k) => {
        const key = `${site.poi.id}:${i}:${k}`;
        const kind = r.guards[k];
        if (dead.has(key) || (cleared && kind === DUNGEONS[site.kind].miniboss)) return;
        // Deeper rooms breed tougher guards.
        const stars = kind === DUNGEONS[site.kind].miniboss ? 0 : rollStars(Math.random, r.depth >= 4, SITE_WILDNESS);
        this.g.enemies.spawnGuard(kind, p.x, p.z, stars, key);
      });
    });
  }

  private teardown(): void {
    for (const c of this.chests.values()) {
      this.g.world.scene.remove(c);
      disposeAll(c);
    }
    this.chests.clear();
    if (this.interior) {
      this.g.world.scene.remove(this.interior);
      disposeAll(this.interior);
      this.interior = null;
    }
    if (this.spike) this.dropSpike();
    this.current = null;
  }

  private stepTraps(site: DungeonSite, dt: number): void {
    const g = this.g;
    const room = roomAt(site.layout, site.origin, g.pos.x, g.pos.z);
    if (this.spike) {
      const s = this.spike;
      s.t += dt;
      s.ring.scale.setScalar(Math.min(1, s.t / SPIKE_WINDUP));
      if (s.t >= SPIKE_WINDUP) {
        if (Math.hypot(g.pos.x - s.x, g.pos.z - s.z) < 2) g.hitPlayer({ pierce: 22, frost: 10 }, 'ice spikes', null);
        this.dropSpike();
      }
    }
    if (room < 0 || !site.layout.rooms[room].trap || g.deadFor !== null) return;
    const trap = DUNGEONS[site.kind].trap;
    this.trapTimer -= dt;
    if (this.trapTimer > 0) return;
    this.trapTimer = TRAP_EVERY[trap];
    const c = roomCentre(site.origin, site.layout.rooms[room]);
    switch (trap) {
      case 'spores': {
        // The vent opens a step or two ahead of you, not on top of you: you can dodge it.
        const a = Math.random() * Math.PI * 2;
        g.enemies.addCloud(g.pos.x + Math.cos(a) * 1.5, g.pos.z + Math.sin(a) * 1.5, 2.5, 4);
        g.play('burst');
        break;
      }
      case 'spikes': {
        if (this.spike) break;
        const ring = makeWarningRing(2, P.ice);
        ring.position.set(g.pos.x, 0.1, g.pos.z);
        ring.scale.setScalar(0.05);
        g.world.scene.add(ring);
        this.spike = { x: g.pos.x, z: g.pos.z, t: 0, ring };
        break;
      }
      case 'acid':
        if (PUDDLES.some((p) => Math.hypot(g.pos.x - (c.x + p.x), g.pos.z - (c.z + p.z)) < PUDDLE_RADIUS)) g.poison(4, false);
        break;
    }
  }

  private dropSpike(): void {
    const s = this.spike as Spike;
    this.g.world.scene.remove(s.ring);
    disposeAll(s.ring);
    this.spike = null;
  }
}
