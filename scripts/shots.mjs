// Reference shots: six fixed views of the world for judging visual changes side by side.
// Run: node scripts/shots.mjs <label> [view|all] [low|medium|high]   → docs/shots/<view>-<label>.jpg (High by default)
import { mkdirSync } from 'node:fs';
import { createServer } from 'vite';
import { chromium } from 'playwright-core';

const label = process.argv[2];
/** Optional: only this view. */
const only = process.argv[3] && process.argv[3] !== 'all' ? process.argv[3] : null;
const quality = process.argv[4] ?? 'high';
if (!['low', 'medium', 'high'].includes(quality)) {
  console.error(`Unknown graphics preset "${quality}"; use low, medium or high`);
  process.exit(2);
}
if (!label || !/^[a-z0-9-]+$/.test(label)) {
  console.error('Usage: node scripts/shots.mjs <label>   (lowercase letters, digits and dashes, e.g. "before")');
  process.exit(2);
}

const DAY = 360;
/** Day 1 is in the grace period, so no event interrupts a shot. */
const at = (phase) => DAY + phase * DAY;
// Spots on the scenario seed (42); yaw faces the camera along (-sin yaw, -cos yaw).
const VIEWS = [
  { name: 'crash-noon', x: 3, z: 14, time: at(0.5), yaw: 0.2, pitch: 0.12, weather: 'clear' },
  { name: 'forest-dusk', x: -7, z: 90, time: at(0.74), yaw: -Math.PI / 2, pitch: 0.08, weather: 'clear' },
  { name: 'marsh-night', x: -133, z: -139, time: at(0.93), yaw: -Math.PI / 2, pitch: 0.1, weather: 'clear' },
  { name: 'frost-blizzard', x: 25, z: 148, time: at(0.45), yaw: 2.4, pitch: 0.1, weather: 'blizzard' },
  { name: 'wastes-midday', x: -247, z: -65, time: at(0.52), yaw: 1.2, pitch: 0.1, weather: 'clear' },
  { name: 'base-dusk', x: 2, z: 4, time: at(0.76), yaw: -0.6, pitch: 0.15, weather: 'clear' },
];

mkdirSync('docs/shots', { recursive: true });
const server = await createServer({ server: { port: 5196, strictPort: true }, logLevel: 'error' });
await server.listen();
const browser = await chromium.launch({ channel: 'chromium', args: ['--enable-gpu', '--use-angle=vulkan', '--enable-features=Vulkan'] });
try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  await page.addInitScript((q) => localStorage.setItem('outhold.settings.v1', JSON.stringify({ quality: q })), quality);
  await page.goto('http://localhost:5196/?scenario=reclaimer');
  await page.waitForFunction('window.game !== undefined', null, { timeout: 120000 });
  await page.addStyleTag({ content: '#hud { display: none !important; }' });
  for (const v of VIEWS.filter((x) => only === null || x.name === only)) {
    await page.evaluate(`(async () => {
      const g = window.game;
      const v = ${JSON.stringify(v)};
      g.time = v.time;
      g.weather.kind = v.weather;
      g.weather.timer = 1e9;
      // Weather fog eases in and out over many seconds; start each shot at what its weather settles to.
      g.weather.fog = v.weather === 'clear' ? 0 : 1;
      // Keep the pilot where we put them for a few seconds while the ground cover and weather settle.
      for (let i = 0; i < 25; i++) {
        g.pos.x = v.x;
        g.pos.z = v.z;
        g.pos.y = g.world.height(v.x, v.z) + 0.1;
        g.camYaw = v.yaw;
        g.camPitch = v.pitch;
        g.time = v.time;
        g.vitals = { ...g.vitals, health: g.vitals.maxHealth, oxygen: g.vitals.maxOxygen };
        await new Promise((r) => setTimeout(r, 160));
      }
    })()`);
    await page.screenshot({ path: `docs/shots/${v.name}-${label}.jpg`, type: 'jpeg', quality: 82 });
    console.log(`docs/shots/${v.name}-${label}.jpg`);
  }
} finally {
  await browser.close();
  await server.close();
}
