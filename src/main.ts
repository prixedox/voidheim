import './style.css';
import { Game, SAVE_SLOTS, el, newSave, saveKey } from './game/game';
import type { Ending } from './game/orbit';
import { Sfx } from './game/audio';
import { addPilot, joinWorld, MAX_PILOTS, parseSave, renameKeys, switchPilot, type SaveData, type Stats } from './sim/save';
import { GuestSession, hello, HostSession } from './game/coop';
import { startJoin } from './net/link';
import { ACTION_IDS, ACTIONS, bindable, DEFAULT_BINDINGS, PALETTES, parseSettings, QUALITIES, rebind, type Action, type PaletteName, type Quality, type Settings } from './sim/settings';
import { loadAssets } from './game/assets';
import { WIDE_SEEDS, wideSeed } from './sim/terrain';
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
  const palette = el<HTMLSelectElement>('set-palette');
  const quality = el<HTMLSelectElement>('set-quality');
  const sync = () => {
    sens.value = String(settings.sensitivity);
    fov.value = String(settings.fov);
    vol.value = String(settings.volume);
    music.value = String(settings.music);
    ui.value = String(settings.uiScale);
    inv.checked = settings.invertY;
    showFps.checked = settings.showFps;
    palette.value = settings.palette;
    quality.value = settings.quality;
  };
  sync();
  renderKeys();
  const update = () => {
    settings = {
      ...settings, sensitivity: Number(sens.value), fov: Number(fov.value), volume: Number(vol.value), music: Number(music.value),
      uiScale: Number(ui.value), invertY: inv.checked, showFps: showFps.checked, palette: parsePalette(palette.value), quality: parseQuality(quality.value),
    };
    saveSettings();
  };
  for (const input of [sens, fov, vol, music, ui, inv, showFps, palette, quality]) input.addEventListener('input', update);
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

function parsePalette(value: string): PaletteName {
  const p = PALETTES.find((x) => x === value);
  if (!p) throw new Error(`Colour setting "${value}" is not one of ${PALETTES.join(', ')}; the settings page and PALETTES disagree`);
  return p;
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
function begin(save: SaveData, key: string): Game {
  sfx.unlock();
  menu.hidden = true;
  menuError.hidden = true;
  game = new Game(canvas, save, key, settings, sfx, showVictory, requestPause);
  // Dev-only handle for poking at state from the browser console / automated checks.
  if (import.meta.env.DEV) (window as unknown as { game: Game }).game = game;
  game.start();
  game.lockPointer();
  return game;
}

const NAME_KEY = 'outhold.coop.name';

function field(id: string, placeholder: string, rows = 0): HTMLInputElement | HTMLTextAreaElement {
  const f = rows ? document.createElement('textarea') : document.createElement('input');
  f.id = id;
  f.className = 'code';
  f.placeholder = placeholder;
  if (f instanceof HTMLTextAreaElement) f.rows = rows;
  f.spellcheck = false;
  return f;
}

/** A read-only code with a copy button. */
function codeBox(id: string, code: string): HTMLElement {
  const box = field(id, '', 3) as HTMLTextAreaElement;
  box.readOnly = true;
  box.value = code;
  const copy = button('COPY', () => {
    box.select();
    void navigator.clipboard?.writeText(code);
  });
  const row = document.createElement('div');
  row.className = 'code-row';
  row.append(box, copy);
  return row;
}

/**
 * Join someone's world with the character from one of your slots: make a join code for the host, paste
 * their reply, and play. Your character goes back into that slot as you play; their world stays theirs.
 */
function showJoin(): void {
  const name = field('coop-name', 'your name in their world') as HTMLInputElement;
  name.maxLength = 24;
  name.value = localStorage.getItem(NAME_KEY) ?? '';
  const slot = document.createElement('select');
  slot.id = 'coop-slot';
  for (let i = 1; i <= SAVE_SLOTS; i++) {
    const s = loadSave(i);
    if (!s) {
      slot.append(new Option(`New pilot (into empty world ${i})`, `${i}:-1`));
      continue;
    }
    slot.append(new Option(`${s.pilot}, from world ${i}`, `${i}:-1`));
    s.bench.forEach((b, k) => slot.append(new Option(`${b.name}, from world ${i}`, `${i}:${k}`)));
  }
  const status = Object.assign(document.createElement('p'), { className: 'tag', textContent: '1. Pick a name and a character, then make a join code and send it to the host.' });
  const area = document.createElement('div');
  area.className = 'coop';
  const make = button('MAKE JOIN CODE', () => {
    const who = name.value.trim();
    if (!who) return showError('Pick a name first.');
    localStorage.setItem(NAME_KEY, who);
    make.disabled = true;
    void startJoin().then(({ code, finish }) => {
      status.textContent = '2. Send this join code to the host, then paste the reply code they send back.';
      const reply = field('coop-reply', 'reply code from the host', 3);
      const connect = button('CONNECT', () => {
        connect.disabled = true;
        status.textContent = 'Connecting…';
        void finish(reply.value)
          .then((link) => hello(link, who).then((w) => ({ link, w })))
          .then(({ link, w }) => {
            const [n, pick] = slot.value.split(':').map(Number);
            const key = saveKey(n);
            // An empty slot gets a fresh pilot (and world of their own) to go home to; a benched pilot is
            // brought forward in their world, so their character is the one that goes back there.
            const saved = loadSave(n);
            const own = saved ? (pick >= 0 ? switchPilot(saved, pick) : saved) : { ...newSave(wideSeed(Math.floor(Math.random() * 1e9))), pilot: who };
            localStorage.setItem(key, JSON.stringify(own));
            const g = begin(joinWorld(parseSave(w.world), own, w.at), key);
            g.coop = new GuestSession(g, link, w.id);
          })
          .catch((err: Error) => {
            connect.disabled = false;
            status.textContent = 'Could not join.';
            showError(err.message);
          });
      });
      area.replaceChildren(codeBox('coop-join-code', code), reply, connect);
    }, (err: Error) => {
      make.disabled = false;
      showError(`Could not make a join code: ${err.message}`);
    });
  });
  area.append(make);
  buttons.replaceChildren(status, name, slot, area, button('BACK', showMainMenu));
  buttons.style.flexDirection = 'column';
}

/** In your own world: let a friend in by turning their join code into a reply code. */
function showHost(): void {
  if (!game) return;
  const g = game;
  if (g.coop?.role === 'guest') return;
  const session = g.coop?.role === 'host' ? g.coop : (g.coop = new HostSession(g));
  const players = Object.assign(document.createElement('p'), { className: 'tag' });
  const list = () => {
    const names = session.players();
    players.textContent = names.length ? `Here now: you, ${names.join(', ')}.` : 'Nobody has joined yet. Up to four friends can.';
  };
  list();
  const join = field('coop-join', "paste a friend's join code", 3);
  const area = document.createElement('div');
  area.className = 'coop';
  const make = button('MAKE REPLY CODE', () => {
    make.disabled = true;
    void session.accept(join.value).then((code) => {
      area.replaceChildren(Object.assign(document.createElement('p'), { className: 'tag', textContent: 'Send this reply code back; they are in once they paste it.' }), codeBox('coop-reply-code', code));
      join.value = '';
      make.disabled = false;
      area.prepend(make);
    }, (err: Error) => {
      make.disabled = false;
      showError(err.message);
    });
  });
  area.append(make);
  const refresh = setInterval(list, 1000);
  buttons.replaceChildren(players, join, area, button('BACK', () => {
    clearInterval(refresh);
    requestPause(true);
  }));
  buttons.style.flexDirection = 'column';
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
      ? `<b>World ${slot}</b> <small class="hint">${escapeHtml(save.pilot)} · day ${Math.floor(save.time / 360) + 1} · ${save.seed >= WIDE_SEEDS ? `wide, seed ${save.seed - WIDE_SEEDS}` : `classic, seed ${save.seed}`} · ${save.bossesDefeated.length}/5 Apex</small>`
      : `<b>World ${slot}</b> <small class="hint">empty</small>`;
    row.append(info);
    if (save) row.append(button('CONTINUE', () => begin(save, saveKey(slot))), button('PILOTS', () => showPilots(slot, save)));
    else row.append(document.createElement('span'), document.createElement('span'));
    row.append(button('NEW', () => {
      if (save && !confirm(`Start a new world in slot ${slot}? World ${slot} will be overwritten.`)) return;
      // New worlds are wide (v7); a typed seed picks which one.
      begin(newSave(wideSeed(seedFrom(seed.value) ?? Math.floor(Math.random() * 1e9))), saveKey(slot));
    }));
    rows.push(row);
  }
  buttons.replaceChildren(...rows, seed, button('JOIN CO-OP', showJoin), button('SETTINGS', openSettings));
  buttons.style.flexDirection = 'column';
}

function escapeHtml(text: string): string {
  return text.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
}

/** A world's pilots: play as any of them, or add one (up to MAX_PILOTS). */
function showPilots(slot: number, save: SaveData): void {
  const key = saveKey(slot);
  const start = (s: SaveData) => {
    localStorage.setItem(key, JSON.stringify(s));
    begin(s, key);
  };
  const rows: HTMLElement[] = [Object.assign(document.createElement('p'), { className: 'tag', textContent: `World ${slot} has ${save.bench.length + 1} of ${MAX_PILOTS} pilots. Pilots share the world; each has their own gear, skills and research.` })];
  const row = (label: string, ...actions: HTMLElement[]) => {
    const r = document.createElement('div');
    r.className = 'slot-row';
    r.append(Object.assign(document.createElement('span'), { textContent: label }), ...actions);
    rows.push(r);
  };
  row(`${save.pilot} (last played)`, button('PLAY', () => begin(save, key)), document.createElement('span'));
  save.bench.forEach((b, i) => row(b.name, button('PLAY', () => start(switchPilot(save, i))), document.createElement('span')));
  if (save.bench.length < MAX_PILOTS - 1) {
    const name = field('pilot-name', 'new pilot\'s name') as HTMLInputElement;
    name.maxLength = 24;
    rows.push(name, button('NEW PILOT', () => {
      if (!name.value.trim()) return showError('Name the new pilot first.');
      start(addPilot(save, name.value.trim(), newSave(save.seed)));
    }));
  }
  buttons.replaceChildren(...rows, button('BACK', showMainMenu));
  buttons.style.flexDirection = 'column';
}

function requestPause(again = false): void {
  if (!game || (game.paused && !again) || !victory.hidden) return;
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
    ...(game.coop?.role === 'guest' ? [] : [button('HOST CO-OP', showHost)]),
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
