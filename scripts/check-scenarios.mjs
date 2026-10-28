// Headless checks of the dev scenarios (src/dev/scenarios.ts): each starts a scenario in a real browser,
// drives the game through window.game, and asserts what the player would see. Run: npm run check:scenarios.
import { createServer } from 'vite';
import { chromium } from 'playwright-core';

const wait = (ms) => new Promise((r) => setTimeout(r, ms));

/** In-page: wait for the game, give the world a moment to settle, then hand it over. */
const READY = `(async () => {
  for (let i = 0; i < 200 && !window.game; i++) await new Promise((r) => setTimeout(r, 100));
  if (!window.game) throw new Error('the game never started');
  await new Promise((r) => setTimeout(r, 1500));
  return window.game;
})()`;

const CHECKS = {
  async relay(page) {
    return page.evaluate(`(async () => {
      const g = await ${READY};
      const t = g.interactions.target();
      if (t?.kind !== 'spire') return 'no Signal Relay in reach, got ' + (t?.kind ?? 'nothing');
      g.interactions.interact();
      if (g.progress.research.logs[0] !== 'relay:brood_mother:0') return 'reading the relay found no log: ' + JSON.stringify(g.progress.research.logs);
      if (!g.worldState.revealed.includes('brood_mother')) return 'the relay did not reveal the Brood Mother';
      return null;
    })()`);
  },
  async dungeon(page) {
    return page.evaluate(`(async () => {
      const g = await ${READY};
      const rt = g.world.pois.find((r) => r.poi.kind === 'crypt' && Math.hypot(r.poi.x - g.pos.x, r.poi.z - g.pos.z) < 20);
      if (!rt?.entrance) return 'no crypt entrance near the start';
      g.pos.x = rt.entrance.x;
      g.pos.z = rt.entrance.z + 0.5;
      await new Promise((r) => setTimeout(r, 300));
      if (g.interactions.target()?.kind !== 'enter') return 'the crypt entrance is not in reach';
      g.interactions.interact();
      await new Promise((r) => setTimeout(r, 1500));
      const site = g.dungeons.current;
      if (!site) return 'entering did not put us in the dungeon';
      g.dungeons.openChest(site.layout.reward);
      return g.progress.research.logs.includes('site:crypt') ? null : 'the reward chest gave no log';
    })()`);
  },
  async refit(page) {
    return page.evaluate(`(async () => {
      const g = await ${READY};
      g.pos.x = 5;
      g.pos.z = 2;
      await new Promise((r) => setTimeout(r, 300));
      g.interactions.interact();
      await new Promise((r) => setTimeout(r, 300));
      g.panelActions().setCraftTab('upgrade');
      await new Promise((r) => setTimeout(r, 300));
      const button = [...document.querySelectorAll('.panel:not([hidden]) button')].find((b) => b.textContent === 'Refit');
      if (!button) return 'the Upgrade tab shows no Refit button';
      button.click();
      await new Promise((r) => setTimeout(r, 300));
      const blade = g.progress.gear.find((x) => x.uid === 2);
      return blade?.id === 'ironite_sword' ? null : 'the blade was not refitted: ' + blade?.id;
    })()`);
  },
  async reclaimer(page) {
    return page.evaluate(`(async () => {
      const g = await ${READY};
      const rec = g.base.pieces.find((p) => p.data.kind === 'reclaimer');
      const gen = g.base.pieces.find((p) => p.data.kind === 'generator');
      const room = g.base.roomAt(gen.data.x, gen.obj.position.y, gen.data.z);
      if (!room?.sealed) return 'the hut is not sealed: ' + room?.leak;
      if (!g.base.reclaiming(rec)) return 'the Reclaimer is not reclaiming';
      const r0 = rec.state.radius;
      const raids = [];
      const spawn = g.enemies.spawnRaid.bind(g.enemies);
      g.enemies.spawnRaid = (c, n, roster, d) => { raids.push({ x: c.x, z: c.z, d }); spawn(c, n, roster, d); };
      // Wait on game time, not wall time: a slow headless browser runs the world slower than real time.
      const t0 = g.time;
      for (let i = 0; i < 600 && g.time - t0 < 15; i++) await new Promise((r) => setTimeout(r, 200));
      if (g.time - t0 < 15) return 'the world ran only ' + (g.time - t0).toFixed(1) + ' game seconds in two minutes';
      if (!(rec.state.radius > r0 + 0.5)) return 'held ground did not grow: ' + r0 + ' → ' + rec.state.radius;
      const raid = raids[0];
      if (!raid) return 'no swarm came on the swarm night';
      if (raid.x !== rec.data.x || raid.z !== rec.data.z) return 'the swarm went for something other than the Reclaimer';
      if (!(raid.d > rec.state.radius)) return 'the swarm started inside held ground';
      return null;
    })()`);
  },
  // Not a scenario of its own: the relay world, with one creature of each body plan hit, killed and cleared away.
  async combat(page) {
    return page.evaluate(`(async () => {
      const g = await ${READY};
      const kinds = ['skitter', 'nightfang', 'stalker', 'drifter', 'sporeling', 'dart_wasp', 'leech', 'husk', 'blob'];
      const foes = kinds.map((k, i) => g.enemies.add(k, g.pos.x + 6 + i * 2, g.pos.z + 6, null, 0));
      await new Promise((r) => setTimeout(r, 500));
      for (const e of foes) g.enemies.damage(e, { slash: 1 }, g.pos, 1);
      await new Promise((r) => setTimeout(r, 500));
      for (const e of foes) g.enemies.damage(e, { slash: 99999 }, g.pos, 1);
      if (foes.some((e) => g.enemies.list.includes(e))) return 'a creature survived a killing blow';
      const t0 = g.time;
      for (let i = 0; i < 300 && g.time - t0 < 8; i++) await new Promise((r) => setTimeout(r, 100));
      return g.enemies.corpses.length === 0 ? null : g.enemies.corpses.length + ' corpses never cleared';
    })()`);
  },
  async ending(page) {
    return page.evaluate(`(async () => {
      const g = await ${READY};
      g.flight.useConsole('drive');
      await new Promise((r) => setTimeout(r, 300));
      const panel = document.querySelector('.panel:not([hidden])')?.innerText ?? '';
      if (!panel.includes('Holder logs recovered: 14 of 14')) return 'the ending panel does not count the logs: ' + panel;
      [...document.querySelectorAll('.panel:not([hidden]) button')].find((b) => b.textContent === 'Stay')?.click();
      await new Promise((r) => setTimeout(r, 300));
      return document.getElementById('victory').innerText.includes('OVERSEER') ? null : 'staying did not reach the Overseer ending';
    })()`);
  },
};

const server = await createServer({ server: { port: 5198, strictPort: true }, logLevel: 'error' });
await server.listen();
// Full Chromium, headless, on the GPU through Vulkan: software WebGL runs the world at about 2 % of real time.
const browser = await chromium.launch({ channel: 'chromium', args: ['--enable-gpu', '--use-angle=vulkan', '--enable-features=Vulkan'] });
let failed = 0;
try {
  // Vite bundles dependencies on the first visit and reloads the page when it's done; let that happen here.
  const warm = await browser.newPage();
  await warm.goto('http://localhost:5198/?scenario=relay');
  await warm.waitForFunction('window.game !== undefined', null, { timeout: 120000 });
  await warm.close();
  for (const [name, check] of Object.entries(CHECKS)) {
    const page = await browser.newPage({ viewport: { width: 960, height: 600 } });
    const errors = [];
    page.on('pageerror', (e) => errors.push(e.message));
    await page.goto(`http://localhost:5198/?scenario=${name === 'combat' ? 'relay' : name}`);
    const problem = (await check(page)) ?? (errors.length ? `page errors: ${errors.join('; ')}` : null);
    console.log(problem ? `✗ ${name}: ${problem}` : `✓ ${name}`);
    if (problem) failed++;
    await page.close();
    await wait(100);
  }
} finally {
  await browser.close();
  await server.close();
}
process.exit(failed ? 1 : 0);
