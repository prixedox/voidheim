// DOM HUD. Thin: takes state, writes DOM. No game rules here.
import { formatCost, canAfford, type Inventory } from '../sim/items';
import { CATEGORY_ORDER, PIECE_DEFS, PIECE_KINDS, type PieceCategory, type PieceKind } from '../sim/build';
import { ITEMS } from '../sim/items';
import { FOODS, type ActiveFood } from '../sim/food';
import { GEAR, maxDurability, type GearInstance } from '../sim/gear';
import { STATUS_INFO, type DerivedStatus, type Timed, type TimedStatus } from '../sim/status';
import type { Vitals } from '../sim/vitals';
import { pieceUnlocked, type Research } from '../sim/research';
import { HEAT_MAX, type Heat } from '../sim/heat';

export function el<T extends HTMLElement = HTMLElement>(id: string): T {
  const node = document.getElementById(id);
  if (!node) throw new Error(`HUD element #${id} missing from index.html`);
  return node as T;
}

export const pct = (v: number, max: number) => `${Math.max(0, Math.min(100, (v / max) * 100))}%`;
export const mmss = (s: number) => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;

export const CATEGORY_NAMES: Record<PieceCategory, string> = {
  composite: 'Composite', timber: 'Timber', ironite: 'Ironite', glass: 'Glass', crafting: 'Crafting', furniture: 'Furniture', utility: 'Utility', defence: 'Defence',
};

/** The researched pieces in a build category. */

export function piecesIn(category: PieceCategory, research: Research): PieceKind[] {
  return PIECE_KINDS.filter((k) => PIECE_DEFS[k].category === category && pieceUnlocked(research, k));
}

export class Hud {
  private readonly root = el('hud');
  private readonly hp = el('hp-fill');
  private readonly st = el('st-fill');
  private readonly o2 = el('o2-fill');
  private readonly suit = el('en-fill');
  private readonly suitBar = el('en-bar');
  private readonly scanLine = el('scanline');
  private readonly heatBar = el('ht-bar');
  private readonly heatFill = el('ht-fill');
  private readonly fader = el('fader');
  private readonly o2Label = el('o2-label');
  private readonly weight = el('weight');
  private readonly statuses = el('statuses');
  private readonly hotbar = el('hotbar');
  private readonly buildbar = el('buildbar');
  private readonly log = el('log');
  private readonly status = el('status');
  private readonly objective = el('objective');
  private readonly target = el('target');
  private readonly targetName = el('target-name');
  private readonly targetBar = el('target-bar');
  private readonly targetFill = el('target-fill');
  private readonly targetInfo = el('target-info');
  private readonly boss = el('boss');
  private readonly bossName = el('boss-name');
  private readonly bossFill = el('boss-fill');
  private readonly vignette = el('vignette');
  private readonly foods = el('foods');
  private readonly prompt = el('prompt');
  private readonly banner = el('banner');
  private readonly hint = el('hint');
  private readonly hintText = el('hint-text');
  private readonly hintStamp = el('hint-stamp');
  private bannerTimer: ReturnType<typeof setTimeout> | null = null;
  private hintTimer: ReturnType<typeof setTimeout> | null = null;
  private lastHotbarKey = '';
  private lastBuildKey = '';
  private lastStatusKey = '';

  show(): void {
    this.root.hidden = false;
  }

  vitals(v: Vitals, breathable: boolean): void {
    this.hp.style.width = pct(v.health, v.maxHealth);
    this.st.style.width = pct(v.stamina, v.maxStamina);
    this.o2.style.width = pct(v.oxygen, v.maxOxygen);
    this.o2Label.textContent = breathable ? 'Oxygen — refilling' : `Oxygen ${Math.ceil(v.oxygen)}`;
    const danger = v.oxygen <= 0 ? 0.8 : v.health < v.maxHealth * 0.3 ? 0.5 : 0;
    this.vignette.style.opacity = String(danger);
  }

  hurtFlash(): void {
    this.vignette.style.opacity = '0.9';
  }

  setWeight(weight: number, max: number): void {
    const text = `⚖ ${Math.round(weight)} / ${max}`;
    if (this.weight.textContent !== text) this.weight.textContent = text;
    this.weight.classList.toggle('over', weight > max);
  }

  setStatuses(timed: Timed, active: DerivedStatus[]): void {
    const list: [string, number | null][] = [
      ...(Object.entries(timed) as [TimedStatus, number][]).map(([k, v]): [string, number | null] => [k, v]),
      ...active.map((k): [string, number | null] => [k, null]),
    ];
    const key = list.map(([k, v]) => `${k}${v === null ? '' : Math.ceil(v)}`).join();
    if (key === this.lastStatusKey) return;
    this.lastStatusKey = key;
    this.statuses.innerHTML = list
      .map(([k, v]) => {
        const info = STATUS_INFO[k as TimedStatus];
        return `<div class="status ${info.good ? 'good' : 'bad'}" title="${info.name}: ${info.text}"><b>${info.icon}</b> ${info.name}${v === null ? '' : ` <small>${mmss(v)}</small>`}</div>`;
      })
      .join('');
  }

  setFoods(foods: ActiveFood[]): void {
    this.foods.innerHTML = foods
      .map((f) => `<div class="food">${ITEMS[f.item].name} <small>${mmss(f.remaining)}</small><i style="width:${pct(f.remaining, FOODS[f.item].duration)}"></i></div>`)
      .join('');
  }

  /** Hotbar: the first eight hand/offhand items you carry, in pickup order. */
  setHotbar(items: GearInstance[], equipped: number[]): void {
    const key = `${items.map((g) => `${g.uid}:${g.quality}:${Math.round(g.durability)}`).join()}|${equipped.join()}`;
    if (key === this.lastHotbarKey) return;
    this.lastHotbarKey = key;
    this.hotbar.innerHTML = items
      .map((g, i) => {
        const def = GEAR[g.id];
        const dur = g.durability / maxDurability(def, g.quality);
        const cls = `slot${equipped.includes(g.uid) ? ' active' : ''}${g.durability <= 0 ? ' broken' : ''}`;
        return `<div class="${cls}"><span class="key">${i + 1}</span> ${def.name}${g.quality > 1 ? ` <small>★${g.quality}</small>` : ''}<div class="dur"><i style="width:${dur * 100}%"></i></div></div>`;
      })
      .join('');
  }

  setBuildBar(visible: boolean, category: PieceCategory, selected: PieceKind, inv: Inventory, research: Research, info: string): void {
    this.buildbar.hidden = !visible;
    if (!visible) return;
    const key = `${category}|${selected}|${JSON.stringify(inv)}|${research.unlocked.length}|${info}`;
    if (key === this.lastBuildKey) return;
    this.lastBuildKey = key;
    const tabs = CATEGORY_ORDER.filter((c) => piecesIn(c, research).length > 0).map((c) => `<span class="tab${c === category ? ' active' : ''}">${CATEGORY_NAMES[c]}</span>`).join('');
    const pieces = piecesIn(category, research)
      .map((kind) => {
        const p = PIECE_DEFS[kind];
        const cls = `slot${kind === selected ? ' active' : ''}${canAfford(inv, p.cost) ? '' : ' locked'}`;
        return `<div class="${cls}">${p.name}<div class="cost">${formatCost(p.cost)}</div></div>`;
      })
      .join('');
    this.buildbar.innerHTML = `<div class="tabs"><small>Z/C</small> ${tabs}</div><div class="pieces">${pieces}</div><div class="build-info">${info}</div>`;
  }

  message(text: string): void {
    const line = document.createElement('div');
    line.textContent = text;
    this.log.append(line);
    setTimeout(() => line.remove(), 5000);
    while (this.log.children.length > 7) this.log.firstElementChild?.remove();
  }

  showBanner(text: string, seconds = 3.5): void {
    this.banner.textContent = text;
    this.banner.hidden = false;
    if (this.bannerTimer) clearTimeout(this.bannerTimer);
    this.bannerTimer = setTimeout(() => (this.banner.hidden = true), seconds * 1000);
  }

  /** ORRA, the ship's AI, logs a tip; `stamp` is the in-game day and time. */
  showHint(text: string, stamp: string): void {
    this.hintStamp.textContent = `LOG ${stamp}`;
    this.hintText.textContent = text;
    this.hint.hidden = false;
    if (this.hintTimer) clearTimeout(this.hintTimer);
    this.hintTimer = setTimeout(() => (this.hint.hidden = true), 12000);
  }

  /** A quick fade to black and back, covering a flight. */
  fade(): void {
    this.fader.classList.remove('fade');
    void this.fader.offsetWidth;
    this.fader.classList.add('fade');
  }

  /** The visor sweep: a bright line running down the helmet glass. */
  scanSweep(): void {
    this.scanLine.classList.remove('sweep');
    // Restart the animation even when scans come back to back.
    void this.scanLine.offsetWidth;
    this.scanLine.classList.add('sweep');
  }

  /** The energy weapon's heat; red while it vents. */
  setHeat(visible: boolean, heat: Heat): void {
    this.heatBar.hidden = !visible;
    if (!visible) return;
    this.heatFill.style.width = pct(heat.value, HEAT_MAX);
    this.heatBar.classList.toggle('venting', heat.venting);
  }

  setSuitEnergy(visible: boolean, energy: number, max: number): void {
    this.suitBar.hidden = !visible;
    if (visible) this.suit.style.width = pct(energy, max);
  }

  setPrompt(text: string | null): void {
    this.prompt.hidden = text === null;
    if (text !== null && this.prompt.textContent !== text) this.prompt.textContent = text;
  }

  setStatus(text: string, objective: string): void {
    if (this.status.textContent !== text) this.status.textContent = text;
    if (this.objective.textContent !== objective) this.objective.textContent = objective;
  }

  /** The visor readout of the creature in your sights; `hp` is null while it's unknown. */
  setTarget(t: { name: string; tag: string; hp: number | null; max: number; info: string } | null): void {
    this.target.hidden = t === null;
    if (!t) return;
    const name = `${t.name.toUpperCase()} <small>${t.tag}</small>`;
    if (this.targetName.innerHTML !== name) this.targetName.innerHTML = name;
    this.targetBar.hidden = t.hp === null;
    if (t.hp !== null) this.targetFill.style.width = pct(t.hp, t.max);
    if (this.targetInfo.textContent !== t.info) this.targetInfo.textContent = t.info;
  }

  setBoss(boss: { name: string; hp: number; max: number } | null): void {
    this.boss.hidden = boss === null;
    if (!boss) return;
    const name = boss.name.toUpperCase();
    if (this.bossName.textContent !== name) this.bossName.textContent = name;
    this.bossFill.style.width = pct(boss.hp, boss.max);
  }
}
