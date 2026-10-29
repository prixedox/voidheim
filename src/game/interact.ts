// What [E] does: pick up, loot, read relays, feed animals, use stations, research at the Lab, sleep, ride, teleport.
import { add, count, itemName, merge, pay, type Item } from '../sim/items';
import { craft, repair, upgrade, type CraftResult } from '../sim/recipes';
import { recoverCache, type DeathCache } from '../sim/death';
import { BOSS_INFO } from '../sim/bosses';
import { creatureLabel } from '../sim/research';
import { relayLog } from '../sim/signal';
import { crateLoot, type Poi } from '../sim/poi';
import { DUNGEONS } from '../sim/dungeon';
import {
  BURNER_FUEL, BURNER_MAX_FUEL, canCook, canPlant, canProcess, CHEST_MAX_KINDS, collectStove, CROPS, isProcessor, plantProblem, plotRipe,
  loadTurret, PROCESSORS, ROVER_CARGO_KINDS, STOVE_SLOTS, transfer,
} from '../sim/stations';
import { CRAFT_RADIUS, PIECES, shapeOf, type PieceKind } from '../sim/build';
import { GEAR } from '../sim/gear';
import { applyTimed, moraleDuration } from '../sim/status';
import { DAY_LENGTH, type PoiRuntime, type ResourceNode } from './world';
import type { BuiltPiece } from './base';
import type { Enemy } from './enemies';
import type { StationAction } from '../ui/panels';
import { PLAYER_RADIUS, type Game } from './game';
import { canQueue, FAB_QUEUE_MAX } from '../sim/automation';
import { CONSOLES, SHUTTLE_SPOT, type Console } from './orbit';
import { hasEffect, teleportEnergy } from '../sim/progress';

const INTERACT_RANGE = 2.6;
const POD_FAB = { x: 2.8, z: 1.5 };
const CRAFT_PIECES: PieceKind[] = ['fabricator', 'stove', 'forge', 'tool_rack', 'power_coupler', 'precision_lathe', 'cooking_pot', 'void_anvil', 'crystal_lens'];
const STATE_PIECES: PieceKind[] = ['smelter', 'kiln', 'blast_furnace', 'chest', 'grow_plot', 'portal', 'turret', 'landing_beacon', 'drill'];

export type Target =
  | { kind: 'cache'; cache: DeathCache }
  | { kind: 'pick'; node: ResourceNode }
  | { kind: 'crate'; rt: PoiRuntime }
  | { kind: 'vault'; rt: PoiRuntime }
  | { kind: 'enter'; rt: PoiRuntime }
  | { kind: 'exit' }
  | { kind: 'chest'; room: number }
  | { kind: 'trader'; rt: PoiRuntime }
  | { kind: 'spire'; rt: PoiRuntime }
  | { kind: 'beast'; e: Enemy }
  | { kind: 'piece'; piece: BuiltPiece }
  | { kind: 'pod' }
  | { kind: 'shuttle' }
  | { kind: 'console'; console: Console };

export class Interactions {
  constructor(private readonly g: Game) {}

  /** The closest thing in reach worth pressing E on. */
  target(): Target | null {
    const g = this.g;
    const { x, z } = g.pos;
    const near: [number, Target][] = [];
    const consider = (px: number, pz: number, t: Target, reach = INTERACT_RANGE) => {
      const d = Math.hypot(px - x, pz - z);
      if (d <= reach) near.push([d, t]);
    };
    for (const c of g.caches) consider(c.x, c.z, { kind: 'cache', cache: c });
    const resonator = hasEffect(g.progress, 'resonator');
    for (const n of g.world.nodesNear(x, z, INTERACT_RANGE)) if (n.def.method === 'pick' && (!n.def.hidden || resonator)) consider(n.x, n.z, { kind: 'pick', node: n });
    for (const rt of g.world.pois) {
      if (Math.hypot(rt.poi.x - x, rt.poi.z - z) > 12) continue;
      const crate = g.world.crateAt(rt);
      if (crate && !g.worldState.looted.includes(rt.poi.id)) consider(crate.x, crate.z, { kind: 'crate', rt });
      const door = g.world.doorAt(rt);
      if (door && !g.worldState.vaults.includes(rt.poi.id)) consider(door.x, door.z, { kind: 'vault', rt }, 3.2);
      if (rt.poi.kind === 'spire') consider(rt.poi.x, rt.poi.z, { kind: 'spire', rt }, 3.2);
      if (rt.poi.kind === 'trader' && rt.entrance) consider(rt.entrance.x, rt.entrance.z, { kind: 'trader', rt }, 3.5);
      // A vault's hatch is reachable only once its door is open.
      if (rt.entrance && (rt.poi.kind !== 'vault' || g.worldState.vaults.includes(rt.poi.id))) consider(rt.entrance.x, rt.entrance.z, { kind: 'enter', rt }, 2.8);
    }
    for (const t of g.dungeons.targets()) consider(t.x, t.z, t.kind === 'exit' ? { kind: 'exit' } : { kind: 'chest', room: t.room }, t.kind === 'exit' ? 3 : INTERACT_RANGE);
    for (const e of g.enemies.list) if (e.def.tame) consider(e.x, e.z, { kind: 'beast', e }, INTERACT_RANGE + e.def.radius);
    for (const p of g.base.pieces) {
      const k = p.data.kind;
      if (shapeOf(k) !== 'door' && k !== 'bed' && k !== 'sled' && !CRAFT_PIECES.includes(k) && !STATE_PIECES.includes(k) && !PIECES[k].power) continue;
      if (Math.abs(p.obj.position.y - g.pos.y) > 1.6) continue;
      consider(p.data.x, p.data.z, { kind: 'piece', piece: p }, k === 'sled' || k === 'bed' ? 2.8 : INTERACT_RANGE);
    }
    consider(POD_FAB.x, POD_FAB.z, { kind: 'pod' }, 3);
    consider(SHUTTLE_SPOT.x, SHUTTLE_SPOT.z, { kind: 'shuttle' }, 4.5);
    const console = g.flight.consoleNear(x, z);
    if (console) consider(x, z, { kind: 'console', console });
    near.sort((a, b) => a[0] - b[0]);
    return near[0]?.[1] ?? null;
  }

  label(t: Target): string {
    switch (t.kind) {
      case 'cache': return 'Recover death cache';
      case 'pick': return `Pick ${t.node.def.label}`;
      case 'crate': return 'Search crate';
      case 'vault': return 'Open vault door';
      case 'enter': {
        const site = this.g.dungeons.siteOf(t.rt);
        return `Enter the ${DUNGEONS[site.kind].name}${this.g.worldState.cleared.includes(t.rt.poi.id) ? ' (cleared)' : ''}`;
      }
      case 'exit': return 'Climb out';
      case 'chest': return 'Open chest';
      case 'trader': return 'Trade with the salvager';
      case 'spire': return 'Read Signal Relay';
      case 'beast': {
        const { e } = t;
        const tame = e.def.tame as { food: Item; feeds: number };
        if (e.tamed && e.def.mount) return e.saddled ? `Ride the ${e.def.name}` : `Saddle the ${e.def.name} (needs a Saddle)`;
        return e.tamed ? `Feed tame ${e.def.name} (${itemName(tame.food)})` : `Feed the ${creatureLabel(this.g.progress.research, e.kind).toLowerCase()} (${e.tameness}/${tame.feeds} ${itemName(tame.food)})`;
      }
      case 'pod': return 'Pod fabricator';
      case 'shuttle': return this.g.flight.repaired ? 'Fly the shuttle' : 'Wrecked shuttle — repair';
      case 'console': return CONSOLES[t.console].name;
      case 'piece': {
        const k = t.piece.data.kind;
        if (shapeOf(k) === 'door') return `${t.piece.open ? 'Close' : 'Open'} ${PIECES[k].name}`;
        if (k === 'bed') return 'Sleep / set respawn';
        if (k === 'sled') return 'Drive the Rover — Shift+E cargo';
        if (k === 'landing_beacon') return t.piece.state?.kind === 'beacon' && t.piece.state.tag ? `Beacon "${t.piece.state.tag}" — E call the shuttle home, Shift+E rename` : 'Tag landing beacon';
        if (k === 'portal') return t.piece.state?.kind === 'portal' && t.piece.state.tag ? `Teleport Pad "${t.piece.state.tag}" — E travel, hold Shift+E to retag` : 'Tag teleport pad';
        return PIECES[k].name;
      }
    }
  }

  interact(): void {
    const g = this.g;
    if (g.panels.open) return g.closePanels();
    if (g.riding || g.ridingBeast) return g.dismount();
    const t = this.target();
    if (!t) return g.hud.message('Nothing to use here.');
    switch (t.kind) {
      case 'cache': return this.recover(t.cache);
      case 'pick': {
        const copy = g.world.nodeCopy(t.node);
        g.fx.absorb(copy.obj, () => g.handPosition(), copy.dispose);
        for (const [item, qty] of g.world.pickNode(t.node, g.time)) g.gain(item, qty);
        g.pickUp();
        g.play('pickup');
        return;
      }
      case 'crate':
        g.pickUp();
        return this.loot(t.rt);
      case 'vault': return this.openVault(t.rt);
      // shortcut: dungeon guards run on the host only when the host goes in; guests wait until they're shared.
      case 'enter': return g.coop?.role === 'guest' ? g.hud.message('In co-op, only the host can enter sites for now.') : g.dungeons.enter(t.rt);
      case 'exit': return g.dungeons.leave();
      case 'chest':
        g.gesture();
        return g.dungeons.openChest(t.room);
      case 'trader': {
        g.hints.add('trader_met');
        g.mouseDown = false;
        return g.openTrader(false);
      }
      case 'spire': return this.readSpire(t.rt.poi);
      case 'beast': {
        const e = t.e;
        g.gesture();
        if (!e.tamed || !e.def.mount) return this.feed(e);
        if (e.saddled) return g.mountBeast(e);
        if (count(g.progress.inventory, 'saddle') === 0) return g.hud.message('Craft a Saddle at the fabricator (level 2) first.');
        g.progress = { ...g.progress, inventory: pay(g.progress.inventory, { saddle: 1 }) };
        e.saddled = true;
        g.play('pickup');
        return g.hud.message(`Saddled. Press E to ride the ${e.def.name}.`);
      }
      case 'pod': return this.openCraft();
      case 'shuttle': return g.flight.useShuttle();
      case 'console': return g.flight.useConsole(t.console);
      case 'piece': return this.usePiece(t.piece);
    }
  }

  private recover(cache: DeathCache): void {
    const g = this.g;
    const r = recoverCache(g.progress, g.caches, cache.id);
    g.progress = r.progress;
    g.caches = r.caches;
    g.removeCacheMesh(cache.id);
    g.pickUp();
    g.refreshGearVisuals();
    g.play('pickup');
    g.hud.message('Death cache recovered.');
    g.save();
  }

  private loot(rt: PoiRuntime): void {
    const g = this.g;
    const loot = crateLoot(g.world.seed, rt.poi);
    for (const [item, qty] of Object.entries(loot) as [Item, number][]) g.gain(item, qty);
    g.worldState = { ...g.worldState, looted: [...g.worldState.looted, rt.poi.id] };
    g.world.setCrateLooted(rt);
    g.play('pickup');
    g.save();
  }

  private openVault(rt: PoiRuntime): void {
    const g = this.g;
    if (count(g.progress.inventory, 'spore_key') === 0) return g.hud.message('Sealed by fungal growth. The Mycelial Elder\'s Spore Key would open it.');
    g.world.setVaultOpen(rt);
    g.worldState = { ...g.worldState, vaults: [...g.worldState.vaults, rt.poi.id] };
    g.play('door');
    g.hud.message('The vault door grinds open. A hatch in the floor leads down into the Relay Vault.');
    g.save();
  }

  private readSpire(poi: Poi): void {
    const g = this.g;
    const boss = poi.reveals;
    if (!boss) throw new Error(`Relay ${poi.id} reveals nothing`);
    const fresh = g.findLog(relayLog(g.world.pois.map((rt) => rt.poi), poi));
    if (g.worldState.revealed.includes(boss)) {
      if (!fresh) g.hud.message(`The relay repeats the ${BOSS_INFO[boss].name}'s location. It's on your map.`);
      return;
    }
    g.worldState = { ...g.worldState, revealed: [...g.worldState.revealed, boss] };
    g.updateBeacons();
    g.hud.showBanner(`APEX LOCATED: ${BOSS_INFO[boss].name.toUpperCase()}`);
    g.hud.message('Its territory is marked on your map and compass; look for the beacon.');
    g.play('portal');
    g.save();
  }

  private feed(e: Enemy): void {
    const g = this.g;
    const tame = e.def.tame;
    if (!tame) throw new Error(`${e.kind} can't be fed`);
    if (count(g.progress.inventory, tame.food) === 0) return g.hud.message(`${e.def.name}s eat ${itemName(tame.food)}.`);
    const r = g.enemies.feed(e, { event: () => g.play('tame') });
    if (r === 'scared') return g.hud.message('It is too spooked to eat. Let it calm down.');
    if (r === 'full') return g.hud.message('It is not hungry.');
    g.progress = { ...g.progress, inventory: pay(g.progress.inventory, { [tame.food]: 1 }) };
    g.play('eat');
    if (r === 'fed') g.hud.message(e.tamed ? 'Fed. Fed pairs breed.' : `The ${e.def.name} eats. (${e.tameness}/${tame.feeds})`);
    else g.hud.message(e.def.mount ? `Tamed! Saddle it to ride.` : 'Tamed! It will stay near here.');
  }

  private usePiece(p: BuiltPiece): void {
    const g = this.g;
    const k = p.data.kind;
    if (shapeOf(k) === 'door') {
      g.base.toggleDoor(p);
      return g.play('door');
    }
    if (k === 'bed') return this.sleep(p);
    // shortcut: guests can't drive rovers or open stations and containers yet; their state lives on the host.
    const guest = g.coop?.role === 'guest';
    if (guest && (k === 'sled' || STATE_PIECES.includes(k))) return g.hud.message('In co-op, only the host can use rovers, stations and containers for now.');
    if (k === 'sled' && !g.held('alt')) return g.mount(p);
    if (k === 'landing_beacon' && p.state?.kind === 'beacon' && p.state.tag && !g.held('alt')) return g.flight.callHome();
    if (k === 'portal' && p.state?.kind === 'portal' && p.state.tag && !g.held('alt')) return this.teleport(p);
    if (CRAFT_PIECES.includes(k)) return this.openCraft();
    if (k === 'lab') {
      if (!p.powered) return g.hud.message('The Survey Lab needs power (1 kW).');
      return g.openResearch(false);
    }
    g.openStation = p;
    g.mouseDown = false;
    this.renderStation();
    g.releasePointer();
  }

  private sleep(bed: BuiltPiece): void {
    const g = this.g;
    g.spawn = { x: bed.data.x, z: bed.data.z };
    if (!g.world.isNight(g.time)) return g.hud.message('Respawn point set. You can only sleep at night.');
    const room = g.base.roomAt(bed.data.x, bed.obj.position.y, bed.data.z);
    if (!room || !g.base.pressurised(room)) {
      const why = !room ? 'stand it on floor plates inside walls and a roof' : !room.sealed ? (room.leak ?? '') : 'the room needs a powered O2 generator';
      return g.hud.message(`Respawn point set. To sleep, the bunk must be in a pressurised habitat: ${why}`);
    }
    if (g.enemies.list.some((e) => !e.tamed && e.def.behaviour !== 'passive' && Math.hypot(e.x - g.pos.x, e.z - g.pos.z) < 25)) return g.hud.message('You can\'t sleep with enemies nearby.');
    const day = Math.floor(g.time / DAY_LENGTH);
    const phase = (g.time % DAY_LENGTH) / DAY_LENGTH;
    g.time = (phase > 0.5 ? day + 1 : day) * DAY_LENGTH + DAY_LENGTH * 0.27;
    g.timed = applyTimed(g.timed, 'morale', moraleDuration(g.base.comfort(room)));
    g.play('sleep');
    g.hud.showBanner('GOOD MORNING');
    g.save();
  }

  private teleport(from: BuiltPiece): void {
    const g = this.g;
    if (from.state?.kind !== 'portal') throw new Error('Not a teleport pad');
    const tag = from.state.tag;
    const to = g.base.pieces.find((p) => p !== from && p.state?.kind === 'portal' && p.state.tag === tag);
    if (!to) return g.hud.message(`No other teleport pad is tagged "${tag}".`);
    if (g.base.ionStorm) return g.hud.message('The ion storm has the pads dark. Wait it out.');
    const cost = teleportEnergy(g.progress);
    if (!g.base.spendEnergy(from, cost)) {
      const stored = Math.round(g.base.networkOf(from)?.stored ?? 0);
      return g.hud.message(`The jump needs ${cost} kJ stored for what you carry; this pad's batteries hold ${stored} kJ.`);
    }
    const a = (to.data.rot * Math.PI) / 2;
    const dest = g.collide(to.data.x + Math.sin(a) * 2, to.data.z + Math.cos(a) * 2, PLAYER_RADIUS, to.obj.position.y);
    g.enemies.clear();
    g.pos.set(dest.x, 0, dest.z);
    g.pos.y = g.base.groundHeight(dest.x, dest.z, to.obj.position.y + 0.5);
    g.velY = 0;
    g.play('portal');
    g.hud.message(`Through the teleport pad to "${tag}".`);
  }

  // ---------- crafting ----------

  openCraft(): void {
    const g = this.g;
    g.mouseDown = false;
    g.craftTab = 'craft';
    this.renderCraft();
    g.releasePointer();
  }

  renderCraft(): void {
    const g = this.g;
    const fab = this.queueFabricator();
    g.panels.craft(g.progress, g.base.stationLevels(g.pos.x, g.pos.z), g.craftTab, g.panelActions(), fab?.state?.kind === 'fabqueue' ? fab.state : null);
  }

  /** The built fabricator in reach whose production queue the craft panel shows. */
  queueFabricator(): BuiltPiece | null {
    const g = this.g;
    return g.base.nearest(g.pos.x, g.pos.z, CRAFT_RADIUS, (p) => p.data.kind === 'fabricator');
  }

  queueRecipe(recipeId: string, n: number): void {
    const fab = this.queueFabricator();
    const s = fab?.state;
    if (!fab || s?.kind !== 'fabqueue') throw new Error('Queueing with no built fabricator in reach');
    if (!canQueue(recipeId)) throw new Error(`${recipeId} can't be queued`);
    const room = FAB_QUEUE_MAX - s.queue.length;
    if (room <= 0) this.g.hud.message('The queue is full.');
    fab.state = { ...s, queue: [...s.queue, ...Array<string>(Math.min(n, room)).fill(recipeId)] };
    this.renderCraft();
  }

  collectQueue(): void {
    const g = this.g;
    const fab = this.queueFabricator();
    const s = fab?.state;
    if (!fab || s?.kind !== 'fabqueue') throw new Error('Collecting with no built fabricator in reach');
    g.progress = { ...g.progress, inventory: merge(g.progress.inventory, s.output) };
    fab.state = { ...s, output: {} };
    g.play('pickup');
    g.save();
    this.renderCraft();
  }

  clearQueue(): void {
    const fab = this.queueFabricator();
    const s = fab?.state;
    if (!fab || s?.kind !== 'fabqueue') throw new Error('Clearing with no built fabricator in reach');
    fab.state = { ...s, queue: [], t: 0 };
    this.renderCraft();
  }

  private apply(r: CraftResult, done: string): boolean {
    const g = this.g;
    if (!r.ok) {
      g.hud.message(r.reason);
      return false;
    }
    g.progress = r.progress;
    g.play('craft');
    g.hud.message(done);
    return true;
  }

  craft(id: string): void {
    const g = this.g;
    const before = g.progress;
    const r = craft(g.progress, id, g.base.stationLevels(g.pos.x, g.pos.z));
    if (this.apply(r, 'Fabricated.')) {
      g.stats.crafted++;
      const made = g.progress.gear.find((x) => !before.gear.some((b) => b.uid === x.uid));
      // Fresh armor and tools go straight on when the slot is free.
      if (made && g.progress.equipped[GEAR[made.id].slot] === undefined) g.toggleEquip(made.uid);
      if (g.progress.o2Tanks !== before.o2Tanks) g.vitals = { ...g.vitals, maxOxygen: g.maxOxygen() };
      g.save();
    }
    this.renderCraft();
  }

  upgrade(uid: number): void {
    const g = this.g;
    if (this.apply(upgrade(g.progress, uid, g.base.stationLevels(g.pos.x, g.pos.z)), 'Upgraded.')) g.save();
    this.renderCraft();
  }

  repair(uid: number): void {
    const g = this.g;
    if (this.apply(repair(g.progress, uid, g.base.stationLevels(g.pos.x, g.pos.z)), 'Repaired.')) {
      g.refreshGearVisuals();
      g.save();
    }
    this.renderCraft();
  }

  // ---------- stations ----------

  renderStation(): void {
    const g = this.g;
    const p = g.openStation;
    if (!p || !g.base.pieces.includes(p)) return g.closePanels();
    const notes = [this.powerNote(p), this.roomNote(p), this.reclaimNote(p)].filter((n): n is string => n !== null);
    if (p.state) return g.panels.station(p.state, g.progress.inventory, g.panelActions(), notes);
    const def = PIECES[p.data.kind];
    g.panels.device(def.name, def.description, notes);
  }

  /** How a power piece and its network are doing. */
  private powerNote(p: BuiltPiece): string | null {
    const spec = PIECES[p.data.kind].power;
    const net = this.g.base.networkOf(p);
    if (!spec || !net) return null;
    const status = spec.role === 'consumer' ? (p.powered ? '<b class="done">Powered</b> · ' : '<b class="burnt">No power</b> · ') : '';
    const stored = net.capacity > 0 ? `batteries ${Math.round((100 * net.stored) / net.capacity)} %` : 'no battery';
    return `${status}Network: makes ${net.supply.toFixed(1)} kW, feeds ${net.served.toFixed(1)} of ${net.demand.toFixed(1)} kW wanted, ${stored}.`;
  }

  /** For a Reclaimer: whether it is reclaiming, and if not, why. */
  private reclaimNote(p: BuiltPiece): string | null {
    if (p.data.kind !== 'reclaimer') return null;
    if (this.g.base.reclaiming(p)) return '<b class="done">Reclaiming</b>';
    if (!p.powered) return '<b class="burnt">Not reclaiming</b>: it needs power.';
    return '<b class="burnt">Not reclaiming</b>: link it by pylon to the network of an O2 generator inside a sealed room.';
  }

  /** For an O2 generator: whether its room holds air, and if not, why. */
  private roomNote(p: BuiltPiece): string | null {
    if (p.data.kind !== 'generator') return null;
    const room = this.g.base.roomAt(p.data.x, p.obj.position.y, p.data.z);
    if (!room) return 'Outdoors: an 8 m bubble while powered. Put it in a sealed room to pressurise the room.';
    if (!room.sealed) return `Room not sealed: ${room.leak}`;
    return this.g.base.pressurised(room) ? `<b class="done">Room pressurised</b> (${room.cells.length} floor plates).` : 'Room sealed; it pressurises once the generator has power.';
  }

  stationAction(a: StationAction): void {
    const g = this.g;
    const p = g.openStation;
    // It may have collapsed or been destroyed since the panel was drawn.
    if (!p || !p.state || !g.base.pieces.includes(p)) return g.closePanels();
    const s = p.state;
    const inv = g.progress.inventory;
    const take = (item: Item, n: number) => {
      g.progress = { ...g.progress, inventory: pay(g.progress.inventory, { [item]: n }) };
    };
    switch (a.kind) {
      case 'process_add': {
        if (!isProcessor(s) || !canProcess(s.kind, a.item)) throw new Error(`process_add of ${a.item} on a ${s.kind}`);
        const n = Math.min(count(inv, a.item), PROCESSORS[s.kind].maxQueue - s.queue.length);
        if (n <= 0) break;
        take(a.item, n);
        p.state = { ...s, queue: [...s.queue, ...Array<Item>(n).fill(a.item)] };
        break;
      }
      case 'process_fuel': {
        if (!isProcessor(s)) throw new Error(`process_fuel on a ${s.kind}`);
        const def = PROCESSORS[s.kind];
        if (def.fuel === null) throw new Error(`${def.name} takes no fuel`);
        const n = Math.min(count(inv, def.fuel), 5, def.maxFuel - s.fuel);
        if (n <= 0) break;
        take(def.fuel, n);
        p.state = { ...s, fuel: s.fuel + n };
        break;
      }
      case 'process_collect': {
        if (!isProcessor(s)) throw new Error(`process_collect on a ${s.kind}`);
        g.progress = { ...g.progress, inventory: merge(g.progress.inventory, s.output) };
        p.state = { ...s, output: {} };
        g.play('pickup');
        break;
      }
      case 'cook': {
        if (s.kind !== 'stove' || !canCook(a.item) || s.slots.length >= STOVE_SLOTS) break;
        take(a.item, 1);
        p.state = { ...s, slots: [...s.slots, { item: a.item, t: 0 }] };
        break;
      }
      case 'cook_collect': {
        if (s.kind !== 'stove') throw new Error('cook_collect on a non-stove');
        const r = collectStove(s);
        p.state = r.state;
        g.progress = { ...g.progress, inventory: merge(g.progress.inventory, r.items) };
        g.play('pickup');
        break;
      }
      case 'chest_put':
      case 'chest_take': {
        // Crates and the rover's cargo hold work the same way, with different room.
        if (s.kind !== 'chest' && s.kind !== 'sled') throw new Error('chest action on a non-container');
        const held = s.kind === 'chest' ? s.inventory : s.cargo;
        const putting = a.kind === 'chest_put';
        const from = putting ? inv : held;
        const r = transfer(from, putting ? held : inv, a.item, count(from, a.item), putting ? (s.kind === 'chest' ? CHEST_MAX_KINDS : ROVER_CARGO_KINDS) : Infinity);
        if (!r.ok) {
          g.hud.message(r.reason);
          break;
        }
        g.progress = { ...g.progress, inventory: putting ? r.from : r.to };
        const after = putting ? r.to : r.from;
        p.state = s.kind === 'chest' ? { ...s, inventory: after } : { ...s, cargo: after };
        break;
      }
      case 'drill_collect': {
        if (s.kind !== 'drill') throw new Error('drill_collect on a non-drill');
        g.progress = { ...g.progress, inventory: merge(g.progress.inventory, s.hopper) };
        p.state = { ...s, hopper: {} };
        g.play('pickup');
        break;
      }
      case 'beacon_tag': {
        if (s.kind !== 'beacon') throw new Error('beacon_tag on a non-beacon');
        p.state = { ...s, tag: a.tag.slice(0, 16) };
        g.hud.message(a.tag ? `Beacon "${a.tag}" ready: the shuttle can land here.` : 'Beacon untagged.');
        break;
      }
      case 'plant': {
        if (s.kind !== 'plot' || s.crop !== null || !canPlant(a.item)) break;
        const problem = plantProblem(a.item, g.world.biome(p.data.x, p.data.z) === 'frost');
        if (problem) {
          g.hud.message(problem);
          break;
        }
        take(a.item, 1);
        p.state = { ...s, crop: a.item, t: 0 };
        break;
      }
      case 'harvest': {
        if (s.kind !== 'plot' || !plotRipe(s) || s.crop === null) break;
        const crop = CROPS[s.crop];
        if (!crop) throw new Error(`${s.crop} is not a crop`);
        g.progress = { ...g.progress, inventory: add(g.progress.inventory, crop.yield, crop.qty) };
        p.state = { ...s, crop: null, t: 0 };
        g.play('pickup');
        break;
      }
      case 'burner_fuel': {
        if (s.kind !== 'burner') throw new Error('burner_fuel on a non-burner');
        const n = Math.min(count(inv, BURNER_FUEL), 5, BURNER_MAX_FUEL - s.fuel);
        if (n <= 0) break;
        take(BURNER_FUEL, n);
        p.state = { ...s, fuel: s.fuel + n };
        break;
      }
      case 'turret_load': {
        if (s.kind !== 'turret') throw new Error('turret_load on a non-turret');
        const r = loadTurret(s, a.item, Math.min(20, count(inv, a.item)));
        take(a.item, r.loaded);
        p.state = r.state;
        break;
      }
      case 'portal_tag': {
        if (s.kind !== 'portal') throw new Error('portal_tag on a non-teleport pad');
        const tag = a.tag.slice(0, 16);
        const others = g.base.pieces.filter((x) => x !== p && x.state?.kind === 'portal' && x.state.tag === tag);
        if (tag && others.length >= 1) {
          g.hud.message(others.length > 1 ? `Two teleport pads already use "${tag}".` : `Linked with the other "${tag}" teleport pad.`);
          if (others.length > 1) break;
        }
        p.state = { ...s, tag };
        break;
      }
    }
    g.base.refreshVisuals(p);
    this.renderStation();
    g.save();
  }
}
