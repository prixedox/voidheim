// DOM HUD. Thin: takes state, writes DOM. No game rules here.
import { canAfford, formatCost, ITEMS, RECIPES, TOOL_ORDER, TOOLS, type Inventory, type Item, type Progress } from '../sim/items';
import { PIECE_ORDER, PIECES, type PieceKind } from '../sim/build';
import type { Vitals } from '../sim/vitals';

function el<T extends HTMLElement = HTMLElement>(id: string): T {
  const node = document.getElementById(id);
  if (!node) throw new Error(`HUD element #${id} missing from index.html`);
  return node as T;
}

const pct = (v: number, max: number) => `${Math.max(0, Math.min(100, (v / max) * 100))}%`;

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
  private readonly bossFill = el('boss-fill');
  private readonly vignette = el('vignette');
  private readonly craft = el('craft');
  private readonly recipes = el('recipes');
  private lastInventoryKey = '';
  private lastHotbarKey = '';

  show(): void {
    this.root.hidden = false;
  }

  vitals(v: Vitals, breathable: boolean): void {
    this.hp.style.width = pct(v.health, v.maxHealth);
    this.st.style.width = pct(v.stamina, v.maxStamina);
    this.o2.style.width = pct(v.oxygen, v.maxOxygen);
    this.o2Label.textContent = breathable ? 'Oxygen — refilling' : `Oxygen ${Math.ceil(v.oxygen)}`;
    const danger = v.oxygen <= 0 ? 0.8 : v.health < 30 ? 0.5 : 0;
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

  setStatus(text: string, objective: string): void {
    if (this.status.textContent !== text) this.status.textContent = text;
    if (this.objective.textContent !== objective) this.objective.textContent = objective;
  }

  setBoss(hp: number | null, max: number): void {
    this.boss.hidden = hp === null;
    if (hp !== null) this.bossFill.style.width = pct(hp, max);
  }

  get craftOpen(): boolean {
    return !this.craft.hidden;
  }

  openCraft(p: Progress, onCraft: (recipeId: string) => void): void {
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

  closeCraft(): void {
    this.craft.hidden = true;
  }
}
