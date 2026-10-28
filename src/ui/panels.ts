// Modal panels: inventory & equipment, crafting (craft / upgrade / repair), stations, chest, skills, research.
// Each render takes plain state plus callbacks; the game re-renders after every action.
import { count, formatCost, ITEMS, type Inventory, type Item } from '../sim/items';
import { GEAR, maxDurability, nextInLine, scaledArmor, scaledBlock, scaledDamage, SLOTS, totalDamage, type GearId, type GearInstance, type Slot } from '../sim/gear';
import { armorSet, isEquipped, SET_BONUS, SUIT_MODULES, type Progress } from '../sim/progress';
import {
  BRANCH_NAMES, creatureTier, habitatText, hasInsight, INSIGHT_IDS, INSIGHTS, KNOWLEDGE_NAMES, knowledgeOf, OBSERVED, recipeUnlocked, researchProblem, resistText,
  scanKey, specimenValue, TECH_IDS, TECH_NODES, threatOf, WEAK_POINT_MULT, type Branch, type Research, type TechId,
} from '../sim/research';
import { CREATURES, type CreatureKind } from '../sim/creatures';
import { holderLog, LOG_IDS, type LogId } from '../sim/signal';
import type { BossId } from '../sim/bosses';
import { PIECES } from '../sim/build';
import { RECIPES, STATION_NAMES, gearRecipe, isRefit, upgradeCost, upgradeLevel, type StationKind, type StationLevels } from '../sim/recipes';
import { FOODS, isFood } from '../sim/food';
import { isTonic } from '../sim/tonics';
import { BUYS, CURRENCY, UPLINK_DATA_PER_CHIP, type Offer } from '../sim/trader';
import { DRILL_HOPPER, DRILL_SECONDS, drillYield, FAB_CRATE_RANGE, FAB_QUEUE_MAX, FAB_SECONDS, type FabQueueState } from '../sim/automation';
import { NODE_DEFS } from '../sim/nodes';
import {
  BURN_SECONDS, canCook, canPlant, canProcess, CHEST_MAX_KINDS, COOK_SECONDS, cookStage, CROPS, BURNER_MAX_FUEL, BURNER_BURN_SECONDS, plotRipe,
  PORTAL_TAG_MAX, PROCESSORS, ROVER_CARGO_KINDS, STOVE_SLOTS, TURRET_AMMO, TURRET_MAX_AMMO, TURRET_RANGE, turretAmmo, type PieceState,
} from '../sim/stations';
import { SKILL_IDS, SKILLS, type Skills } from '../sim/skills';
import { el, mmss, pct } from './hud';
import { RECLAIM_DECAY, RECLAIM_GROWTH, RECLAIM_MAX_RADIUS } from '../sim/reclaim';

export type PanelKind = 'inventory' | 'craft' | 'station' | 'skills' | 'journal' | 'trader' | 'research' | 'travel' | 'ending';
export type CraftTab = 'craft' | 'upgrade' | 'repair' | 'queue';

export interface PanelActions {
  toggleEquip(uid: number): void;
  useItem(item: Item): void;
  craft(recipeId: string): void;
  upgrade(uid: number): void;
  repair(uid: number): void;
  setCraftTab(tab: CraftTab): void;
  station(action: StationAction): void;
  buy(offer: Offer): void;
  sell(item: Item): void;
  research(id: TechId): void;
  analyse(item: Item): void;
  setResearchTab(branch: Branch): void;
  uplink(): void;
  queue(recipeId: string, n: number): void;
  collectQueue(): void;
  clearQueue(): void;
  fly(destination: string): void;
  ending(choice: 'home' | 'stay'): void;
}

export type StationAction =
  | { kind: 'process_add'; item: Item }
  | { kind: 'process_fuel' }
  | { kind: 'process_collect' }
  | { kind: 'cook'; item: Item }
  | { kind: 'cook_collect' }
  | { kind: 'chest_put'; item: Item }
  | { kind: 'chest_take'; item: Item }
  | { kind: 'plant'; item: Item }
  | { kind: 'harvest' }
  | { kind: 'burner_fuel' }
  | { kind: 'turret_load'; item: Item }
  | { kind: 'portal_tag'; tag: string }
  | { kind: 'beacon_tag'; tag: string }
  | { kind: 'drill_collect' };

const SLOT_NAMES: Record<Slot, string> = { hand: 'Hand', offhand: 'Off hand', head: 'Head', chest: 'Chest', legs: 'Legs', back: 'Mantle', utility: 'Utility' };

function button(label: string, onClick: () => void, disabled = false): HTMLButtonElement {
  const b = document.createElement('button');
  b.textContent = label;
  b.disabled = disabled;
  b.addEventListener('click', onClick);
  return b;
}

function row(html: string, ...buttons: HTMLButtonElement[]): HTMLDivElement {
  const d = document.createElement('div');
  d.className = 'item-row';
  const span = document.createElement('span');
  span.innerHTML = html;
  d.append(span, ...buttons);
  return d;
}

function heading(text: string): HTMLHeadingElement {
  const h = document.createElement('h3');
  h.textContent = text;
  return h;
}

function gearLine(g: GearInstance): string {
  const def = GEAR[g.id];
  const dmg = def.damage ? Math.round(totalDamage(scaledDamage(def, g.quality))) : 0;
  const stats = [
    dmg ? `${dmg} dmg` : '',
    def.armor ? `${Math.round(scaledArmor(def, g.quality))} armor` : '',
    def.block ? `${Math.round(scaledBlock(def, g.quality))} block` : '',
    def.harvest?.mine ? `mines T${def.harvest.mine.tier}` : '',
    def.harvest?.chop ? `chops T${def.harvest.chop.tier}` : '',
  ].filter(Boolean).join(' · ');
  const dur = `<span class="durbar"><i style="width:${pct(g.durability, maxDurability(def, g.quality))}"></i></span>`;
  return `${def.name}${g.quality > 1 ? ` <small>★${g.quality}</small>` : ''} ${dur}<br><small class="hint">${stats || def.description}</small>`;
}

export class Panels {
  private readonly panel = el('panel');
  private readonly title = el('panel-title');
  private readonly tabs = el('panel-tabs');
  private readonly body = el('panel-body');
  private readonly footer = el('panel-hint');
  kind: PanelKind | null = null;

  get open(): boolean {
    return this.kind !== null;
  }

  close(): void {
    this.kind = null;
    this.panel.hidden = true;
  }

  private show(kind: PanelKind, title: string, hint: string): void {
    this.kind = kind;
    this.panel.hidden = false;
    this.title.textContent = title;
    this.footer.textContent = hint;
    this.tabs.replaceChildren();
    this.body.replaceChildren();
  }

  // ---------- inventory ----------

  inventory(p: Progress, weight: number, maxWeight: number, a: PanelActions): void {
    this.show('inventory', `Inventory — ⚖ ${Math.round(weight)} / ${maxWeight}`, 'Tab or Esc to close · click gear to equip · one meal at a time');
    const equip = document.createElement('div');
    equip.className = 'equip-grid';
    for (const slot of SLOTS) {
      const uid = p.equipped[slot];
      const g = uid === undefined ? null : p.gear.find((x) => x.uid === uid) ?? null;
      const cell = document.createElement('div');
      cell.className = `equip-slot${g ? ' filled' : ''}`;
      cell.innerHTML = `<small>${SLOT_NAMES[slot]}</small><br>${g ? gearLine(g) : '<span class="hint">—</span>'}`;
      if (g) cell.addEventListener('click', () => a.toggleEquip(g.uid));
      equip.append(cell);
    }
    const set = armorSet(p);
    this.body.append(heading('Equipped'), equip);
    if (set) this.body.append(row(`<b class="done">${SET_BONUS[set].text}</b>`));
    this.body.append(heading('Gear'));
    const unequipped = p.gear.filter((g) => !isEquipped(p, g.uid));
    if (unequipped.length === 0) this.body.append(row('<span class="hint">Nothing else carried.</span>'));
    for (const g of unequipped) this.body.append(row(gearLine(g), button('Equip', () => a.toggleEquip(g.uid))));
    this.body.append(heading('Items'));
    const items = (Object.keys(p.inventory) as Item[]).filter((i) => count(p.inventory, i) > 0);
    if (items.length === 0) this.body.append(row('<span class="hint">Nothing carried.</span>'));
    for (const item of items) {
      const def = ITEMS[item];
      const usable = item === 'medkit' || item === 'o2_canister' || isTonic(item) || isFood(item);
      const food = isFood(item) ? ` <small class="hint">+${FOODS[item].health} hp / +${FOODS[item].stamina} st / ${FOODS[item].regen} regen</small>` : '';
      this.body.append(row(`${def.name} ×${count(p.inventory, item)}${food} <small class="hint">${(def.weight * count(p.inventory, item)).toFixed(1)} kg</small>`,
        ...(usable ? [button(isFood(item) ? 'Eat' : isTonic(item) ? 'Drink' : 'Use', () => a.useItem(item))] : [])));
    }
  }

  // ---------- crafting ----------

  /** `queue` is the built fabricator in reach (the pod's own can't queue), or null. */
  craft(p: Progress, stations: StationLevels, tab: CraftTab, a: PanelActions, queue: FabQueueState | null): void {
    const names = (Object.keys(stations) as StationKind[]).filter((k) => stations[k] > 0)
      .map((k) => `${STATION_NAMES[k]}${k === 'fabricator' ? ` L${stations[k]}` : ''}`);
    this.show('craft', names.join(' + ') || 'No station', 'E or Esc to close · extensions near a fabricator raise its level');
    for (const t of ['craft', 'upgrade', 'repair', 'queue'] as CraftTab[]) {
      const b = button(t[0].toUpperCase() + t.slice(1), () => a.setCraftTab(t));
      if (t === tab) b.className = 'active';
      this.tabs.append(b);
    }
    if (tab === 'craft') {
      let unresearched = 0;
      for (const r of RECIPES) {
        const have = stations[r.station];
        if (have === 0 || isRefit(r)) continue;
        if (!recipeUnlocked(p.research, r.id)) {
          unresearched++;
          continue;
        }
        const locked = have < r.level;
        const owned = (r.output.kind === 'o2tank' && p.o2Tanks >= r.output.tank) || (r.output.kind === 'module' && p.modules.includes(r.output.module));
        const b = document.createElement('button');
        b.className = 'recipe';
        b.disabled = locked || owned;
        b.innerHTML = `<b>${r.name}${owned ? ' (fitted)' : ''}</b><span class="cost">${locked ? `needs level ${r.level}` : formatCost(r.cost)}</span><span class="desc">${r.description}</span>`;
        b.addEventListener('click', () => a.craft(r.id));
        this.body.append(b);
      }
      if (unresearched) this.body.append(row(`<span class="hint">${unresearched} more recipes here wait for research at a Survey Lab.</span>`));
      return;
    }
    if (tab === 'queue') {
      if (!queue) {
        this.body.append(row('<span class="hint">Production queues need a built Fabricator in reach (the pod\'s can\'t queue).</span>'));
        return;
      }
      this.body.append(row(`<span class="hint">Queued items are made one every ${FAB_SECONDS} s from the Storage Crates within ${FAB_CRATE_RANGE} m, even while you're away. Only materials queue; gear is made by hand.</span>`));
      this.body.append(row(`Queue: <b>${queue.queue.length}/${FAB_QUEUE_MAX}</b> ${queue.queue.map((id) => RECIPES.find((r) => r.id === id)?.name ?? id).join(', ')}`, button('Clear', () => a.clearQueue(), queue.queue.length === 0)));
      const out = (Object.keys(queue.output) as Item[]).map((i) => `${ITEMS[i].name} ×${queue.output[i]}`).join(', ');
      this.body.append(row(`Output: ${out || '<span class="hint">nothing yet</span>'}`, button('Collect', () => a.collectQueue(), !out)));
      for (const r of RECIPES) {
        if (r.output.kind !== 'item' || r.station !== 'fabricator' || stations.fabricator < r.level || !recipeUnlocked(p.research, r.id)) continue;
        this.body.append(row(`${r.name} <small class="hint">${formatCost(r.cost)}</small>`, button('+1', () => a.queue(r.id, 1)), button('+5', () => a.queue(r.id, 5))));
      }
      return;
    }
    if (tab === 'upgrade') {
      const refits = p.gear.filter((g) => {
        const next = nextInLine(g.id);
        return next !== null && stations[gearRecipe(next).station] > 0;
      });
      for (const g of refits) {
        const r = gearRecipe(nextInLine(g.id) as GearId);
        const problem = !recipeUnlocked(p.research, r.id) ? 'needs research' : stations[r.station] < r.level ? `needs ${STATION_NAMES[r.station]} level ${r.level}` : null;
        this.body.append(row(`${gearLine(g)}<br><small class="hint">refit → ${r.name}: ${problem ?? formatCost(r.cost)}</small>`, button('Refit', () => a.upgrade(g.uid), problem !== null)));
      }
      const list = p.gear.filter((g) => stations[gearRecipe(g.id).station] > 0 && g.quality < GEAR[g.id].maxQuality);
      if (list.length === 0 && refits.length === 0) this.body.append(row('<span class="hint">Nothing here can be upgraded at these stations.</span>'));
      for (const g of list) {
        const need = upgradeLevel(g.id, g.quality + 1);
        const station = gearRecipe(g.id).station;
        const ok = stations[station] >= need;
        this.body.append(row(`${gearLine(g)}<br><small class="hint">→ ★${g.quality + 1}: ${ok ? formatCost(upgradeCost(g.id)) : `needs ${STATION_NAMES[station]} level ${need}`}</small>`, button('Upgrade', () => a.upgrade(g.uid), !ok)));
      }
      return;
    }
    const worn = p.gear.filter((g) => g.durability < maxDurability(GEAR[g.id], g.quality));
    if (worn.length === 0) this.body.append(row('<span class="hint">Everything is in good shape.</span>'));
    for (const g of worn) {
      const r = gearRecipe(g.id);
      const ok = stations[r.station] >= r.level;
      this.body.append(row(gearLine(g), button('Repair', () => a.repair(g.uid), !ok)));
    }
  }

  // ---------- stations ----------

  /** A station's panel, with `notes` (power and room status) at the top. */
  station(state: PieceState, inv: Inventory, a: PanelActions, notes: string[]): void {
    this.stationBody(state, inv, a);
    this.body.prepend(...notes.map((n) => row(n)));
  }

  /** Your items beside a container's, each stack a click away from moving across. */
  private transferColumns(inv: Inventory, held: Inventory, name: string, a: PanelActions): HTMLDivElement {
    const cols = document.createElement('div');
    cols.className = 'chest-cols';
    const mine = document.createElement('div');
    const theirs = document.createElement('div');
    mine.append(heading('You'));
    theirs.append(heading(name));
    for (const item of (Object.keys(inv) as Item[]).filter((i) => count(inv, i) > 0)) mine.append(row(`${ITEMS[item].name} ×${count(inv, item)}`, button('→', () => a.station({ kind: 'chest_put', item }))));
    for (const item of Object.keys(held) as Item[]) theirs.append(row(`${ITEMS[item].name} ×${count(held, item)}`, button('←', () => a.station({ kind: 'chest_take', item }))));
    cols.append(mine, theirs);
    return cols;
  }

  /** A piece with nothing to load or take: just what it is and how it's doing. */
  device(title: string, description: string, notes: string[]): void {
    this.show('station', title, 'E or Esc to close');
    this.body.append(row(description), ...notes.map((n) => row(n)));
  }

  private stationBody(state: PieceState, inv: Inventory, a: PanelActions): void {
    switch (state.kind) {
      case 'smelter':
      case 'kiln':
      case 'furnace': {
        const def = PROCESSORS[state.kind];
        const fuelText = def.fuel ? `, with ${ITEMS[def.fuel].name} as flux` : '';
        this.show('station', def.name, `${def.seconds}s per item while powered${fuelText}. Keeps working while you explore (not while the game is closed).`);
        const running = state.queue.length > 0 && (def.fuel === null || state.fuel > 0);
        const progress = running ? ` · next in ${Math.ceil(def.seconds - state.timer)}s` : '';
        this.body.append(row(`Queued: <b>${state.queue.length}/${def.maxQueue}</b>${def.fuel ? ` · Flux: <b>${state.fuel}/${def.maxFuel}</b>` : ''}${progress}`));
        const inputs = (Object.keys(inv) as Item[]).filter((i) => canProcess(state.kind, i));
        if (inputs.length === 0) this.body.append(row(`<span class="hint">Nothing it takes: ${Object.keys(def.recipes).map((i) => ITEMS[i as Item].name).join(', ')}.</span>`));
        for (const item of inputs) {
          this.body.append(row(`${ITEMS[item].name} ×${count(inv, item)}`, button('Add', () => a.station({ kind: 'process_add', item }), state.queue.length >= def.maxQueue)));
        }
        if (def.fuel) {
          const fuel = def.fuel;
          this.body.append(row(`${ITEMS[fuel].name} ×${count(inv, fuel)}`, button('Add flux ×5', () => a.station({ kind: 'process_fuel' }), count(inv, fuel) === 0 || state.fuel >= def.maxFuel)));
        }
        const out = (Object.keys(state.output) as Item[]).map((i) => `${ITEMS[i].name} ×${state.output[i]}`).join(', ');
        this.body.append(row(`Output: ${out || '<span class="hint">nothing yet</span>'}`, button('Collect', () => a.station({ kind: 'process_collect' }), !out)));
        return;
      }
      case 'stove': {
        this.show('station', 'Stove', `Raw meat cooks in ${COOK_SECONDS}s and burns ${BURN_SECONDS}s later. Meals are crafted with E at the stove.`);
        for (const c of state.slots) {
          const stage = cookStage(c);
          this.body.append(row(`${ITEMS[c.item].name}: <b class="${stage}">${stage === 'raw' ? `cooking ${Math.ceil(COOK_SECONDS - c.t)}s` : stage === 'done' ? 'DONE — take it!' : 'burnt'}</b>`));
        }
        for (const item of (Object.keys(inv) as Item[]).filter(canCook)) {
          this.body.append(row(`${ITEMS[item].name} ×${count(inv, item)}`, button('Cook', () => a.station({ kind: 'cook', item }), state.slots.length >= STOVE_SLOTS)));
        }
        this.body.append(row('', button('Take finished', () => a.station({ kind: 'cook_collect' }), !state.slots.some((c) => cookStage(c) !== 'raw'))));
        return;
      }
      case 'chest':
        this.show('station', `Storage Crate — ${Object.keys(state.inventory).length}/${CHEST_MAX_KINDS} kinds`, 'Click to move the whole stack.');
        this.body.append(this.transferColumns(inv, state.inventory, 'Crate', a));
        return;
      case 'sled':
        this.show('station', `Rover cargo — ${Object.keys(state.cargo).length}/${ROVER_CARGO_KINDS} kinds`, 'Click to move the whole stack. E drives.');
        this.body.append(this.transferColumns(inv, state.cargo, 'Cargo hold', a));
        return;
      case 'plot': {
        this.show('station', 'Grow Plot', 'Crops grow in daylight only, even while you explore. Frostcap grows only in the Frost Peaks; nothing else survives there.');
        if (state.crop) {
          const crop = CROPS[state.crop];
          if (!crop) throw new Error(`${state.crop} is not a crop`);
          const ripe = plotRipe(state);
          this.body.append(row(`${ITEMS[state.crop].name}: ${ripe ? '<b class="done">ripe</b>' : `growing, ${mmss(crop.seconds - state.t)} left`}`, button('Harvest', () => a.station({ kind: 'harvest' }), !ripe)));
        } else {
          const seeds = (Object.keys(inv) as Item[]).filter(canPlant);
          if (seeds.length === 0) this.body.append(row(`<span class="hint">Nothing to plant: ${Object.keys(CROPS).map((i) => ITEMS[i as Item].name).join(', ')}.</span>`));
          for (const item of seeds) this.body.append(row(`${ITEMS[item].name} ×${count(inv, item)}`, button('Plant', () => a.station({ kind: 'plant', item }))));
        }
        return;
      }
      case 'burner': {
        this.show('station', 'Biomass Burner', `Makes power day and night: one biomass every ${BURNER_BURN_SECONDS} s.`);
        this.body.append(row(`Fuel: <b>${state.fuel}/${BURNER_MAX_FUEL}</b>${state.burn > 0 ? ` · burning ${Math.ceil(state.burn)}s` : ' · out'}`, button('Add biomass ×5', () => a.station({ kind: 'burner_fuel' }), count(inv, 'biomass') === 0 || state.fuel >= BURNER_MAX_FUEL)));
        return;
      }
      case 'battery':
        this.show('station', 'Battery Bank', 'Charges from surplus power and feeds the network when the sources fall short.');
        this.body.append(row(`Stored: <b>${Math.round(state.charge)} kJ</b>`));
        return;
      case 'portal': {
        this.show('station', 'Teleport Pad', 'Two teleport pads with the same tag link. Each jump draws 60 kJ per 25 kg you carry from the pad\'s batteries.');
        const input = document.createElement('input');
        input.maxLength = PORTAL_TAG_MAX;
        input.value = state.tag;
        input.placeholder = 'tag';
        input.addEventListener('keydown', (e) => e.stopPropagation());
        this.body.append(row('Tag:', button('Set', () => a.station({ kind: 'portal_tag', tag: input.value.trim() }))));
        this.body.lastElementChild?.insertBefore(input, this.body.lastElementChild.lastChild);
        input.focus();
        return;
      }
      case 'turret': {
        this.show('station', 'Bolt Turret', `Fires at creatures within ${TURRET_RANGE} m, ironite bolts first. Raiders aim for generators — put turrets beside them.`);
        this.body.append(row(`Magazine: <b>${turretAmmo(state)}/${TURRET_MAX_AMMO}</b>`));
        for (const [item] of TURRET_AMMO) {
          this.body.append(row(`${ITEMS[item].name} ×${count(inv, item)}`, button('Load ×20', () => a.station({ kind: 'turret_load', item }), count(inv, item) === 0 || turretAmmo(state) >= TURRET_MAX_AMMO)));
        }
        return;
      }
      case 'drill': {
        const ore = state.node ? drillYield(state.node) : null;
        this.show('station', 'Ore Drill', state.node && ore ? `Taps a ${NODE_DEFS[state.node].label}: one ${ITEMS[ore].name} every ${DRILL_SECONDS} s while powered, up to ${DRILL_HOPPER}.` : 'Not on a deposit it can tap. Dismantle it and build it beside a boulder or a vein.');
        const hop = (Object.keys(state.hopper) as Item[]).map((i) => `${ITEMS[i].name} ×${state.hopper[i]}`).join(', ');
        this.body.append(row(`Hopper: ${hop || '<span class="hint">empty</span>'}`, button('Collect', () => a.station({ kind: 'drill_collect' }), !hop)));
        return;
      }
      case 'fabqueue':
        throw new Error('A fabricator opens the craft panel, not a station panel');
      case 'reclaimer':
        this.show('station', 'Reclaimer', `Holds the ground within its radius: no wild spawns, half the oxygen drain. It gains ${RECLAIM_GROWTH} m a day while working, up to ${RECLAIM_MAX_RADIUS} m, and loses ${RECLAIM_DECAY} m a day while not.`);
        this.body.append(row(`Held: <b>${Math.round(state.radius)} m</b> of ${RECLAIM_MAX_RADIUS} m`));
        return;
      case 'beacon': {
        this.show('station', 'Landing Beacon', 'Tag it, and the repaired shuttle can land here. E on a tagged beacon calls the shuttle home.');
        const input = document.createElement('input');
        input.maxLength = PORTAL_TAG_MAX;
        input.value = state.tag;
        input.placeholder = 'name';
        input.addEventListener('keydown', (e) => e.stopPropagation());
        this.body.append(row('Name:', button('Set', () => a.station({ kind: 'beacon_tag', tag: input.value.trim() }))));
        this.body.lastElementChild?.insertBefore(input, this.body.lastElementChild.lastChild);
        input.focus();
        return;
      }
    }
  }

  // ---------- research ----------

  /** The Survey Lab: the tech tree, one branch at a time, and specimens to analyse for more data. */
  /** `uplink` is the orbital station's console, which also turns data chips into data. */
  research(p: Progress, apexSampled: BossId[], tab: Branch, a: PanelActions, uplink: boolean): void {
    const r = p.research;
    this.show('research', `${uplink ? 'Research uplink' : 'Survey Lab'} — ${r.data} data`, 'E or Esc to close · scan (C) new things for data · Apex samples open each tier');
    if (uplink) {
      const chips = count(p.inventory, CURRENCY);
      this.body.append(row(`Data chips ×${chips} <small class="hint">${UPLINK_DATA_PER_CHIP} data each</small>`, button('Upload all', () => a.uplink(), chips === 0)));
    }
    for (const b of Object.keys(BRANCH_NAMES) as Branch[]) {
      const btn = button(BRANCH_NAMES[b], () => a.setResearchTab(b));
      if (b === tab) btn.className = 'active';
      this.tabs.append(btn);
    }
    const nodes = TECH_IDS.filter((id) => TECH_NODES[id].branch === tab).sort((x, y) => TECH_NODES[x].tier - TECH_NODES[y].tier);
    for (const id of nodes) {
      const node = TECH_NODES[id];
      const done = r.unlocked.includes(id);
      const problem = done ? null : researchProblem(r, id, apexSampled);
      const unlocks = [
        ...node.recipes.map((rid) => RECIPES.find((x) => x.id === rid)?.name ?? (rid in SUIT_MODULES ? SUIT_MODULES[rid as keyof typeof SUIT_MODULES].name : rid)),
        ...node.pieces.map((k) => PIECES[k].name),
      ].join(', ');
      const status = done ? '<b class="done">researched</b>' : problem ? `<small class="warn">${problem}</small>` : `<small class="hint">${node.cost} data</small>`;
      this.body.append(row(`<b>${node.name}</b> <small class="hint">T${node.tier}</small> ${status}<br><small class="hint">${unlocks}</small>`, ...(done ? [] : [button('Research', () => a.research(id), problem !== null)])));
    }
    const specimens = (Object.keys(p.inventory) as Item[]).filter((i) => count(p.inventory, i) > 0 && specimenValue(i) !== null);
    this.body.append(heading('Analyse specimens'));
    if (specimens.length === 0) this.body.append(row('<span class="hint">Creatures sometimes drop specimens; relics from nests, vaults, peaks and camps work too.</span>'));
    for (const item of specimens) this.body.append(row(`${ITEMS[item].name} ×${count(p.inventory, item)}`, button(`Analyse (+${specimenValue(item)})`, () => a.analyse(item))));
  }

  // ---------- spaceflight ----------

  travel(destinations: { id: string; name: string; fuel: number }[], fuel: number, a: PanelActions): void {
    this.show('travel', `Shuttle — ${fuel} fuel cell${fuel === 1 ? '' : 's'}`, 'E or Esc to close · tag Landing Beacons to add destinations');
    for (const d of destinations) this.body.append(row(`${d.name} <small class="hint">${d.fuel} fuel</small>`, button('Fly', () => a.fly(d.id), fuel < d.fuel)));
    if (destinations.length === 1) this.body.append(row('<span class="hint">No tagged Landing Beacons yet.</span>'));
  }

  ending(logs: LogId[], a: PanelActions): void {
    this.show('ending', 'The jump drive hums', 'Choose');
    this.body.append(row('The drive is charged. One jump takes you home, out past the gas giant and the void beyond. Or you could stay: this moon is yours now.'));
    if (logs.includes('site:icecave')) this.body.append(row('<span class="hint">The Holders made this choice too: thirty-one left, twenty-nine stayed.</span>'));
    this.body.append(row(`<span class="hint">Holder logs recovered: ${logs.length} of ${LOG_IDS.length}.</span>`));
    this.body.append(row('', button('Jump home', () => a.ending('home')), button('Stay', () => a.ending('stay'))));
  }

  // ---------- trader ----------

  trader(inv: Inventory, a: PanelActions, shop: Offer[], name: string): void {
    this.show('trader', `${name} — you have ${count(inv, CURRENCY)} data chips`, 'Data chips come from ruins and dungeons. Relics and void pearls sell well.');
    this.body.append(heading('Buy'));
    for (const o of shop) {
      this.body.append(row(`${ITEMS[o.item].name} ×${o.qty} <small class="hint">${o.price} chips</small>`, button('Buy', () => a.buy(o), count(inv, CURRENCY) < o.price)));
    }
    this.body.append(heading('Sell'));
    for (const [item, price] of Object.entries(BUYS) as [Item, number][]) {
      const n = count(inv, item);
      this.body.append(row(`${ITEMS[item].name} ×${n} <small class="hint">${price} chips each</small>`, button('Sell all', () => a.sell(item), n === 0)));
    }
  }

  // ---------- field journal ----------

  journal(r: Research): void {
    const kinds = (Object.keys(CREATURES) as CreatureKind[]).sort((a, b) => creatureTier(a) - creatureTier(b));
    const known = kinds.filter((k) => knowledgeOf(r, k) > 0);
    this.show('journal', `Field journal — ${known.length} of ${kinds.length} lifeforms`, 'J or Esc to close · scan with the visor, bring creatures down, analyse specimens at a Survey Lab');
    this.body.append(heading('Insights'));
    for (const id of INSIGHT_IDS) {
      const def = INSIGHTS[id];
      this.body.append(row(hasInsight(r, id) ? `◆ <b>${def.answer}</b>` : `◇ ${def.question} <small class="hint">${def.how}</small>`));
    }
    this.body.append(heading('Lifeforms'));
    for (const k of known) {
      const def = CREATURES[k];
      const level = knowledgeOf(r, k);
      const lines = [`threat ${threatOf(k).toLowerCase()}`];
      if (level === 1) lines.push(`scanned ${r.seen[scanKey({ kind: 'creature', creature: k })]}/${OBSERVED}: scan it again or bring one down to observe it`);
      if (level >= 2) {
        const resist = resistText(k);
        if (resist) lines.push(resist);
        lines.push(habitatText(k), `weak point: its back, or while staggered (+${Math.round((WEAK_POINT_MULT - 1) * 100)} %)`);
      }
      if (level === 3) {
        lines.push(`drops ${def.drops.map((d) => ITEMS[d.item].name).join(', ')}`);
        if (def.tame) lines.push(`tames with ${ITEMS[def.tame.food].name}`);
      } else if (level === 2) {
        lines.push('analyse a specimen at a Survey Lab to study it');
      }
      this.body.append(row(`<b>${def.name}</b> <small class="hint">${KNOWLEDGE_NAMES[level]}</small><br><small class="hint">${lines.join(' · ')}</small>`));
    }
    const unknown = kinds.length - known.length;
    if (unknown > 0) this.body.append(row(`<span class="hint">${unknown} lifeforms not yet identified.</span>`));
    this.body.append(heading(`Holder logs — ${r.logs.length} of ${LOG_IDS.length}`));
    for (const id of LOG_IDS.filter((l) => r.logs.includes(l))) {
      const log = holderLog(id);
      this.body.append(row(`<b>${log.title}</b> <small class="hint">${log.by}</small><br><small class="hint">${log.text}</small>`));
    }
    if (r.logs.length < LOG_IDS.length) this.body.append(row('<span class="hint">Read Signal Relays and reach the deepest room of each kind of dungeon to find the rest.</span>'));
  }

  // ---------- skills ----------

  skills(skills: Skills): void {
    this.show('skills', 'Skills', 'K or Esc to close · skills rise with use and are never lost');
    for (const id of SKILL_IDS) {
      const l = skills[id];
      this.body.append(row(`${SKILLS[id]} <b>${Math.floor(l)}</b><span class="durbar wide"><i style="width:${(l - Math.floor(l)) * 100}%"></i></span>`));
    }
  }
}
