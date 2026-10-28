import './style.css';
import { Game, SAVE_SLOTS, el, newSave, saveKey } from './game/game';
import type { Ending } from './game/orbit';
import { Sfx } from './game/audio';
import { parseSave, renameKeys, type SaveData, type Stats } from './sim/save';
import { ACTION_IDS, ACTIONS, bindable, DEFAULT_BINDINGS, parseSettings, QUALITIES, rebind, type Action, type Quality, type Settings } from './sim/settings';
import { loadAssets } from './game/assets';
import { LOG_IDS } from './sim/signal';

const SETTINGS_KEY = 'outhold.settings.v1';

// The game was called Voidheim until 4.7; move its settings and worlds to the new keys.
renameKeys(localStorage, [
  ['voidheim.settings.v1', SETTINGS_KEY],
  ...Array.from({ length: SAVE_SLOTS }, (_, i) => [saveKey(i + 1).replace(/^outhold\./, 'voidheim.'), saveKey(i + 1)] as const),
]);

// ---------- boot / menus ----------

const canvas = el<HTMLCanvasElement>('view');
const menu = el('menu');
const buttons = el('menu-buttons');
const menuError = el('menu-error');
const settingsPanel = el('settings');
const victory = el('victory');
let game: Game | null = null;

function showError(text: string): void {
  menuError.textContent = text;
  menuError.hidden = false;
}

function loadSettings(): Settings {
  const { settings, error } = parseSettings(localStorage.getItem(SETTINGS_KEY));
  if (error) showError(`Settings reset: ${error}.`);
  return settings;
}

let settings = loadSettings();
const sfx = new Sfx(settings.volume, settings.music);
document.documentElement.style.setProperty('--ui-scale', String(settings.uiScale));

function saveSettings(): void {
  localStorage.setItem(SETTINGS_KEY, JSON.stringify(settings));
  sfx.setVolume(settings.volume);
  sfx.setMusicVolume(settings.music);
  document.documentElement.style.setProperty('--ui-scale', String(settings.uiScale));
  game?.applySettings(settings);
}

/** A readable name for a key code ("KeyE" → "E", "ShiftLeft" → "Shift Left"). */
function keyName(code: string): string {
  return code.replace(/^Key/, '').replace(/^Digit/, '').replace(/([a-z])([A-Z])/g, '$1 $2');
}

/** The key list: click a key, press the new one. Esc cancels. */
function renderKeys(): void {
  const list = el('set-keys');
  list.replaceChildren(
    ...ACTION_IDS.map((a: Action) => {
      const row = document.createElement('div');
      row.className = 'item-row';
      const label = document.createElement('span');
      label.textContent = ACTIONS[a];
      row.append(label, button(keyName(settings.keys[a]), () => captureKey(a, row.lastElementChild as HTMLButtonElement)));
      return row;
    }),
  );
}

function captureKey(action: Action, b: HTMLButtonElement): void {
  b.textContent = 'press a key…';
  const onKey = (e: KeyboardEvent) => {
    e.preventDefault();
    e.stopImmediatePropagation();
    removeEventListener('keydown', onKey, true);
    if (e.code !== 'Escape' && bindable(e.code)) {
      settings = { ...settings, keys: rebind(settings.keys, action, e.code) };
      saveSettings();
    }
    renderKeys();
  };
  addEventListener('keydown', onKey, true);
}

function bindSettings(): void {
  const sens = el<HTMLInputElement>('set-sensitivity');
  const fov = el<HTMLInputElement>('set-fov');
  const vol = el<HTMLInputElement>('set-volume');
  const music = el<HTMLInputElement>('set-music');
  const ui = el<HTMLInputElement>('set-ui');
  const inv = el<HTMLInputElement>('set-invert');
  const showFps = el<HTMLInputElement>('set-fps');
  const quality = el<HTMLSelectElement>('set-quality');
  const sync = () => {
    sens.value = String(settings.sensitivity);
    fov.value = String(settings.fov);
    vol.value = String(settings.volume);
    music.value = String(settings.music);
    ui.value = String(settings.uiScale);
    inv.checked = settings.invertY;
    showFps.checked = settings.showFps;
    quality.value = settings.quality;
  };
  sync();
  renderKeys();
  const update = () => {
    settings = {
      ...settings, sensitivity: Number(sens.value), fov: Number(fov.value), volume: Number(vol.value), music: Number(music.value),
      uiScale: Number(ui.value), invertY: inv.checked, showFps: showFps.checked, quality: parseQuality(quality.value),
    };
    saveSettings();
  };
  for (const input of [sens, fov, vol, music, ui, inv, showFps, quality]) input.addEventListener('input', update);
  el('keys-reset').addEventListener('click', () => {
    settings = { ...settings, keys: { ...DEFAULT_BINDINGS } };
    saveSettings();
    renderKeys();
  });
  el('settings-close').addEventListener('click', () => {
    settingsPanel.hidden = true;
    menu.hidden = false;
  });
}

function parseQuality(value: string): Quality {
  const q = QUALITIES.find((x) => x === value);
  if (!q) throw new Error(`Graphics setting "${value}" is not one of ${QUALITIES.join(', ')}; the settings page and QUALITIES disagree`);
  return q;
}

function openSettings(): void {
  menu.hidden = true;
  settingsPanel.hidden = false;
}

function loadSave(slot: number): SaveData | null {
  const key = saveKey(slot);
  const raw = localStorage.getItem(key);
  if (raw === null) return null;
  try {
    return parseSave(raw);
  } catch (err) {
    localStorage.setItem(`${key}.corrupt`, raw);
    showError(`Could not load slot ${slot} (${(err as Error).message}). A copy was kept under "${key}.corrupt"; the slot starts fresh.`);
    return null;
  }
}

function button(label: string, onClick: () => void): HTMLButtonElement {
  const b = document.createElement('button');
  b.textContent = label;
  b.addEventListener('click', onClick);
  return b;
}

const ENDINGS: Record<Ending, [string, string]> = {
  home: ['HOME', 'The drive folds space around the station. The gas giant, the two moons and the moon you tamed shrink to a point. Somewhere ahead, home.'],
  stay: ['OVERSEER', 'You let the drive spin down. Below, your habitats glow on the night side. This moon is yours now, and it is home.'],
};

function showVictory(stats: Stats, days: number, ending: Ending, logs: number): void {
  if (!game) return;
  game.pause();
  document.exitPointerLock();
  el('victory-title').textContent = ENDINGS[ending][0];
  el('victory-tag').textContent = ENDINGS[ending][1];
  el('victory-stats').innerHTML = [
    ['Days survived', days],
    ['Deaths', stats.deaths],
    ['Creatures killed', stats.kills],
    ['Items fabricated', stats.crafted],
    ['Holder logs', `${logs} of ${LOG_IDS.length}`],
  ]
    .map(([k, v]) => `<span>${k}</span><b>${v}</b>`)
    .join('');
  victory.hidden = false;
}

/** Start a world that saves to the localStorage key `key`. */
function begin(save: SaveData, key: string): void {
  sfx.unlock();
  menu.hidden = true;
  menuError.hidden = true;
  game = new Game(canvas, save, key, settings, sfx, showVictory, requestPause);
  // Dev-only handle for poking at state from the browser console / automated checks.
  if (import.meta.env.DEV) (window as unknown as { game: Game }).game = game;
  game.start();
  game.lockPointer();
}

/** The seed typed in the menu, or null for a random world. Any text works: it's hashed to a number. */
function seedFrom(text: string): number | null {
  const t = text.trim();
  if (!t) return null;
  if (/^\d+$/.test(t)) return Number(t) % 1_000_000_007;
  let h = 2166136261;
  for (const ch of t) h = Math.imul(h ^ ch.charCodeAt(0), 16777619);
  return (h >>> 0) % 1_000_000_007;
}

function showMainMenu(): void {
  const seed = document.createElement('input');
  seed.className = 'seed';
  seed.placeholder = 'world seed (blank: random)';
  const rows: HTMLElement[] = [];
  for (let slot = 1; slot <= SAVE_SLOTS; slot++) {
    const save = loadSave(slot);
    const row = document.createElement('div');
    row.className = 'slot-row';
    const info = document.createElement('span');
    info.innerHTML = save
      ? `<b>World ${slot}</b> <small class="hint">day ${Math.floor(save.time / 360) + 1} · seed ${save.seed} · ${save.bossesDefeated.length}/5 Apex</small>`
      : `<b>World ${slot}</b> <small class="hint">empty</small>`;
    row.append(info);
    if (save) row.append(button('CONTINUE', () => begin(save, saveKey(slot))));
    else row.append(document.createElement('span'));
    row.append(button('NEW', () => {
      if (save && !confirm(`Start a new world in slot ${slot}? World ${slot} will be overwritten.`)) return;
      begin(newSave(seedFrom(seed.value)), saveKey(slot));
    }));
    rows.push(row);
  }
  buttons.replaceChildren(...rows, seed, button('SETTINGS', openSettings));
  buttons.style.flexDirection = 'column';
}

function requestPause(): void {
  if (!game || game.paused || !victory.hidden) return;
  game.pause();
  if (document.pointerLockElement === canvas) {
    game.intentionalUnlock = true;
    document.exitPointerLock();
  }
  menu.hidden = false;
  buttons.style.flexDirection = '';
  buttons.replaceChildren(
    button('RESUME', () => {
      if (!game) return;
      menu.hidden = true;
      game.resume();
    }),
    button('SETTINGS', openSettings),
    button('SAVE & QUIT', () => {
      game?.save();
      location.reload();
    }),
  );
}

document.addEventListener('pointerlockchange', () => {
  if (!game) return;
  if (document.pointerLockElement === canvas) return;
  if (game.intentionalUnlock) {
    game.intentionalUnlock = false;
    return;
  }
  requestPause();
});

el('victory-continue').addEventListener('click', () => {
  victory.hidden = true;
  game?.resume();
});

bindSettings();
buttons.replaceChildren(Object.assign(document.createElement('p'), { className: 'tag', textContent: 'Loading…' }));
loadAssets((f) => {
  (buttons.firstElementChild as HTMLElement).textContent = `Loading… ${Math.round(f * 100)} %`;
})
  .then(async () => {
    const scenario = import.meta.env.DEV ? new URLSearchParams(location.search).get('scenario') : null;
    if (!scenario) return showMainMenu();
    // Dev only: start straight into a prepared scenario that saves under its own key, never a world slot.
    const { scenarioSave } = await import('./dev/scenarios');
    try {
      begin(scenarioSave(scenario), `outhold.scenario.${scenario}`);
    } catch (err) {
      showMainMenu();
      showError(`Scenario "${scenario}" failed: ${(err as Error).message}`);
    }
  })
  .catch((err: Error) => {
    menuError.textContent = `Could not load game assets: ${err.message}. Reload the page; if it keeps failing, the files in public/ are missing.`;
    menuError.hidden = false;
  });
