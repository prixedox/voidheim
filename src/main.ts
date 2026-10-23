import './style.css';
import { Game, SAVE_KEY, el, newSave } from './game/game';
import type { Ending } from './game/orbit';
import { Sfx } from './game/audio';
import { parseSave, type SaveData, type Stats } from './sim/save';
import { parseSettings, type Settings } from './sim/settings';
import { loadAssets } from './game/assets';

const SETTINGS_KEY = 'voidheim.settings.v1';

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
const sfx = new Sfx(settings.volume);

function saveSettings(): void {
  localStorage.setItem(SETTINGS_KEY, JSON.stringify(settings));
  game?.applySettings(settings);
}

function bindSettings(): void {
  const sens = el<HTMLInputElement>('set-sensitivity');
  const fov = el<HTMLInputElement>('set-fov');
  const vol = el<HTMLInputElement>('set-volume');
  const inv = el<HTMLInputElement>('set-invert');
  const fx = el<HTMLInputElement>('set-effects');
  const sync = () => {
    sens.value = String(settings.sensitivity);
    fov.value = String(settings.fov);
    vol.value = String(settings.volume);
    inv.checked = settings.invertY;
    fx.checked = settings.effects;
  };
  sync();
  const update = () => {
    settings = { sensitivity: Number(sens.value), fov: Number(fov.value), volume: Number(vol.value), invertY: inv.checked, effects: fx.checked };
    sfx.setVolume(settings.volume);
    saveSettings();
  };
  for (const input of [sens, fov, vol, inv, fx]) input.addEventListener('input', update);
  el('settings-close').addEventListener('click', () => {
    settingsPanel.hidden = true;
    menu.hidden = false;
  });
}

function openSettings(): void {
  menu.hidden = true;
  settingsPanel.hidden = false;
}

function loadSave(): SaveData | null {
  const raw = localStorage.getItem(SAVE_KEY);
  if (raw === null) return null;
  try {
    return parseSave(raw);
  } catch (err) {
    localStorage.setItem(`${SAVE_KEY}.corrupt`, raw);
    showError(`Could not load your save (${(err as Error).message}). A copy was kept under "${SAVE_KEY}.corrupt"; starting fresh.`);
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

function showVictory(stats: Stats, days: number, ending: Ending): void {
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
  ]
    .map(([k, v]) => `<span>${k}</span><b>${v}</b>`)
    .join('');
  victory.hidden = false;
}

function begin(save: SaveData): void {
  sfx.unlock();
  menu.hidden = true;
  menuError.hidden = true;
  game = new Game(canvas, save, settings, sfx, showVictory, requestPause);
  // Dev-only handle for poking at state from the browser console / automated checks.
  if (import.meta.env.DEV) (window as unknown as { game: Game }).game = game;
  game.start();
  game.lockPointer();
}

function showMainMenu(): void {
  const existing = loadSave();
  const list: HTMLButtonElement[] = [];
  if (existing) list.push(button('CONTINUE', () => begin(existing)));
  list.push(
    button('NEW GAME', () => {
      if (existing && !confirm('Start a new world? Your current world will be overwritten.')) return;
      begin(newSave());
    }),
    button('SETTINGS', openSettings),
  );
  buttons.replaceChildren(...list);
}

function requestPause(): void {
  if (!game || game.paused || !victory.hidden) return;
  game.pause();
  if (document.pointerLockElement === canvas) {
    game.intentionalUnlock = true;
    document.exitPointerLock();
  }
  menu.hidden = false;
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
  .then(showMainMenu)
  .catch((err: Error) => {
    menuError.textContent = `Could not load game assets: ${err.message}. Reload the page; if it keeps failing, the files in public/ are missing.`;
    menuError.hidden = false;
  });
