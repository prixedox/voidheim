// DOM HUD. Thin: takes state, writes DOM. No game rules here.
import { canAfford, formatCost, ITEMS, RECIPES, TOOL_ORDER, TOOLS, type Inventory, type Item, type Progress } from '../sim/items';
import { PIECE_ORDER, PIECES, type PieceKind } from '../sim/build';
import { FOODS, isFood, type ActiveFood } from '../sim/food';
import type { Vitals } from '../sim/vitals';

function el<T extends HTMLElement = HTMLElement>(id: string): T {
  const node = document.getElementById(id);
  if (!node) throw new Error(`HUD element #${id} missing from index.html`);
  return node as T;
}

const pct = (v: number, max: number) => `${Math.max(0, Math.min(100, (v / max) * 100))}%`;
const mmss = (s: number) => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;

export class Hud {
  private readonly root = el('hud');
  private readonly hp = el('hp-fill');
  private readonly st = el('st-fill');
  private readonly o2 = el('o2-fill');
  private readonly o2Label = el('o2-label');
  private readonly inventory = el('inventory');
  private readonly hotbar = el('hotbar');
  private readonly buildbar = el('buildbar');
  private readonly log = el('log');
  private readonly status = el('status');
  private readonly objective = el('objective');
  private readonly boss = el('boss');
  private readonly bossName = el('boss-name');
  private readonly bossFill = el('boss-fill');
  private readonly vignette = el('vignette');
  private readonly craft = el('craft');
  private readonly recipes = el('recipes');
  private readonly invPanel = el('inventory-panel');
  private readonly invItems = el('inventory-items');
  private readonly foods = el('foods');
  private readonly prompt = el('prompt');
  private readonly banner = el('banner');
  private bannerTimer: ReturnType<typeof setTimeout> | null = null;
  private lastInventoryKey = '';
  private lastHotbarKey = '';
  private lastBuildKey = '';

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

  setInventory(inv: Inventory): void {
    const key = JSON.stringify(inv);
    if (key === this.lastInventoryKey) return;
    this.lastInventoryKey = key;
    const rows = (Object.keys(ITEMS) as Item[])
      .filter((i) => (inv[i] ?? 0) > 0)
      .map((i) => `<div class="row"><span>${ITEMS[i]}</span><span>${inv[i]}</span></div>`);
    this.inventory.innerHTML = rows.length ? rows.join('') : '<div class="empty">Inventory empty</div>';
  }

  setFoods(foods: ActiveFood[]): void {
    this.foods.innerHTML = foods
      .map((f) => `<div class="food">${ITEMS[f.item]} <small>${mmss(f.remaining)}</small></div>`)
      .join('');
  }

  setHotbar(p: Progress): void {
    const key = `${p.tools.join()}|${p.equipped}`;
    if (key === this.lastHotbarKey) return;
    this.lastHotbarKey = key;
    this.hotbar.innerHTML = TOOL_ORDER.map((id, i) => {
      const owned = p.tools.includes(id);
      const cls = `slot${p.equipped === id ? ' active' : ''}${owned ? '' : ' locked'}`;
      return `<div class="${cls}"><span class="key">${i + 1}</span> ${owned ? TOOLS[id].name : '—'}</div>`;
    }).join('');
  }

  setBuildBar(visible: boolean, selected: PieceKind, inv: Inventory): void {
    this.buildbar.hidden = !visible;
    if (!visible) return;
    const key = `${selected}|${JSON.stringify(inv)}`;
    if (key === this.lastBuildKey) return;
    this.lastBuildKey = key;
    this.buildbar.innerHTML = PIECE_ORDER.map((kind, i) => {
      const piece = PIECES[kind];
      const cls = `slot${kind === selected ? ' active' : ''}${canAfford(inv, piece.cost) ? '' : ' locked'}`;
      return `<div class="${cls}"><span class="key">${i + 1}</span> ${piece.name}<div class="cost">${formatCost(piece.cost)}</div></div>`;
    }).join('');
  }

  message(text: string): void {
    const line = document.createElement('div');
    line.textContent = text;
    this.log.append(line);
    setTimeout(() => line.remove(), 4000);
    while (this.log.children.length > 6) this.log.firstElementChild?.remove();
  }

  showBanner(text: string, seconds = 3.5): void {
    this.banner.textContent = text;
    this.banner.hidden = false;
    if (this.bannerTimer) clearTimeout(this.bannerTimer);
    this.bannerTimer = setTimeout(() => (this.banner.hidden = true), seconds * 1000);
  }

  setPrompt(text: string | null): void {
    this.prompt.hidden = text === null;
    if (text !== null && this.prompt.textContent !== text) this.prompt.textContent = text;
  }

  setStatus(text: string, objective: string): void {
    if (this.status.textContent !== text) this.status.textContent = text;
    if (this.objective.textContent !== objective) this.objective.textContent = objective;
  }

  setBoss(boss: { name: string; hp: number; max: number } | null): void {
    this.boss.hidden = boss === null;
    if (!boss) return;
    if (this.bossName.textContent !== boss.name) this.bossName.textContent = boss.name.toUpperCase();
    this.bossFill.style.width = pct(boss.hp, boss.max);
  }

  // ---------- panels ----------

  get panelOpen(): boolean {
    return !this.craft.hidden || !this.invPanel.hidden;
  }

  get craftOpen(): boolean {
    return !this.craft.hidden;
  }

  get inventoryOpen(): boolean {
    return !this.invPanel.hidden;
  }

  closePanels(): void {
    this.craft.hidden = true;
    this.invPanel.hidden = true;
  }

  openCraft(p: Progress, onCraft: (recipeId: string) => void): void {
    this.closePanels();
    this.craft.hidden = false;
    this.renderRecipes(p, onCraft);
  }

  renderRecipes(p: Progress, onCraft: (recipeId: string) => void): void {
    this.recipes.replaceChildren(
      ...RECIPES.map((r) => {
        const btn = document.createElement('button');
        btn.className = 'recipe';
        const owned = r.output.kind === 'tool' && p.tools.includes(r.output.tool);
        btn.disabled = owned || !canAfford(p.inventory, r.cost);
        btn.innerHTML = `<b>${r.name}${owned ? ' (owned)' : ''}</b><span class="cost">${formatCost(r.cost)}</span><span class="desc">${r.description}</span>`;
        btn.addEventListener('click', () => onCraft(r.id));
        return btn;
      }),
    );
  }

  openInventory(inv: Inventory, onUse: (item: Item) => void): void {
    this.closePanels();
    this.invPanel.hidden = false;
    this.renderInventory(inv, onUse);
  }

  renderInventory(inv: Inventory, onUse: (item: Item) => void): void {
    const items = (Object.keys(ITEMS) as Item[]).filter((i) => (inv[i] ?? 0) > 0);
    if (items.length === 0) {
      this.invItems.innerHTML = '<p class="hint">Nothing carried.</p>';
      return;
    }
    this.invItems.replaceChildren(
      ...items.map((item) => {
        const row = document.createElement('div');
        row.className = 'item-row';
        const usable = item === 'medkit' || isFood(item);
        const info = isFood(item) ? ` <small class="hint">+${FOODS[item].health} hp / +${FOODS[item].stamina} st</small>` : '';
        row.innerHTML = `<span>${ITEMS[item]}${info}</span><span>×${inv[item]}</span>`;
        const btn = document.createElement('button');
        btn.textContent = isFood(item) ? 'Eat' : 'Use';
        btn.disabled = !usable;
        if (!usable) btn.style.visibility = 'hidden';
        btn.addEventListener('click', () => onUse(item));
        row.append(btn);
        return row;
      }),
    );
  }
}
