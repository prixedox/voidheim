// Frame-time measurement in fixed scenes at each graphics preset: frame time, draw calls and triangles, so each
// change to the renderer is judged on numbers. Run: node scripts/perf.mjs [label] [preset]
//   → a table, and docs/perf/<label>.json unless the label is "-" or missing.
// "workMs" is each frame's own cost: the game's frame callback plus waiting for the GPU to finish it. Frames
// themselves are capped by vsync, so 60 fps needs workMs under 16.7 ms on every frame, with room to spare.
import { mkdirSync, writeFileSync } from 'node:fs';
import { createServer } from 'vite';
import { chromium } from 'playwright-core';

// "-" measures without writing a file.
const label = process.argv[2] === '-' ? null : process.argv[2] ?? null;
const PRESETS = ['low', 'medium', 'high'];
const presets = process.argv[3] ? [process.argv[3]] : PRESETS;
if (!presets.every((p) => PRESETS.includes(p))) {
  console.error(`Unknown preset "${process.argv[3]}"; use one of ${PRESETS.join(', ')}`);
  process.exit(2);
}
if (label !== null && !/^[a-z0-9.-]+$/.test(label)) {
  console.error('Usage: node scripts/perf.mjs [label]   (lowercase letters, digits, dots and dashes)');
  process.exit(2);
}
const DAY = 360;
const SCENES = [
  { name: 'crash-site', scenario: 'reclaimer', x: 3, z: 14, time: DAY * 1.5, yaw: 0.2 },
  { name: 'forest-edge', scenario: 'reclaimer', x: -7, z: 90, time: DAY * 1.5, yaw: -Math.PI / 2 },
  { name: 'town', scenario: 'town', x: 8, z: -3, time: DAY * 1.5, yaw: -Math.PI / 2 },
  { name: 'dungeon', scenario: 'dungeon', underground: true },
  { name: 'wide-forest', scenario: 'wide', x: 900, z: -600, time: DAY * 1.5, yaw: 1 },
];
const SECONDS = 6;

const server = await createServer({ server: { port: 5197, strictPort: true }, logLevel: 'error' });
await server.listen();
// Unthrottled frames, so a faster frame shows as one.
const browser = await chromium.launch({ channel: 'chromium', args: ['--enable-gpu', '--use-angle=vulkan', '--enable-features=Vulkan', '--disable-gpu-vsync', '--disable-frame-rate-limit'] });
const results = [];
try {
  for (const quality of presets) for (const s of SCENES) {
    const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
    await page.addInitScript((q) => {
      localStorage.setItem('outhold.settings.v1', JSON.stringify({ quality: q }));
      // Time every animation-frame callback to the end of its GPU work.
      const raf = window.requestAnimationFrame.bind(window);
      // The measuring tick uses the untimed original.
      window.__raf = raf;
      window.__work = [];
      window.requestAnimationFrame = (cb) => raf((t) => {
        const start = performance.now();
        cb(t);
        const canvas = document.getElementById('view');
        canvas?.getContext('webgl2')?.finish();
        window.__work.push(performance.now() - start);
      });
    }, quality);
    await page.goto(`http://localhost:5197/?scenario=${s.scenario}`);
    await page.waitForFunction('window.game !== undefined', null, { timeout: 120000 });
    const r = await page.evaluate(`(async () => {
      const g = window.game;
      const s = ${JSON.stringify(s)};
      const wait = (ms) => new Promise((r) => setTimeout(r, ms));
      g.weather.kind = 'clear';
      g.weather.timer = 1e9;
      g.weather.fog = 0;
      if (s.underground) {
        const rt = g.world.pois.find((r) => r.poi.kind === 'crypt' && Math.hypot(r.poi.x - g.pos.x, r.poi.z - g.pos.z) < 20);
        g.pos.x = rt.entrance.x;
        g.pos.z = rt.entrance.z + 0.5;
        await wait(300);
        g.interactions.interact();
      }
      const hold = () => {
        if (s.underground) return;
        g.pos.x = s.x;
        g.pos.z = s.z;
        g.pos.y = g.world.height(s.x, s.z) + 0.1;
        g.camYaw = s.yaw;
        g.camPitch = 0.1;
        g.time = s.time;
        g.vitals = { ...g.vitals, health: g.vitals.maxHealth, oxygen: g.vitals.maxOxygen };
      };
      // Settle: ground cover, shaders and the environment map build in the first seconds, and Low and Medium
      // find the render scale that holds their frame rate.
      for (let i = 0; i < 60; i++) { hold(); await wait(150); }
      const frames = [];
      window.__work.length = 0;
      let calls = 0, triangles = 0;
      await new Promise((done) => {
        let last = performance.now();
        const end = last + ${SECONDS * 1000};
        const tick = () => {
          const now = performance.now();
          frames.push(now - last);
          last = now;
          hold();
          calls = Math.max(calls, g.renderer.info.render.calls);
          triangles = Math.max(triangles, g.renderer.info.render.triangles);
          if (now < end) window.__raf(tick); else done();
        };
        window.__raf(tick);
      });
      const work = [...window.__work].sort((a, b) => a - b);
      const fps = frames.length / ${SECONDS};
      const pick = (q) => +work[Math.floor(work.length * q)].toFixed(1);
      return { fps: +fps.toFixed(0), scale: +g.renderer.getPixelRatio().toFixed(2), workMs: pick(0.5), workP95: pick(0.95), calls, triangles };
    })()`);
    results.push({ quality, scene: s.name, ...r });
    await page.close();
  }
} finally {
  await browser.close();
  await server.close();
}
console.table(results);
if (label) {
  mkdirSync('docs/perf', { recursive: true });
  writeFileSync(`docs/perf/${label}.json`, JSON.stringify(results, null, 2) + '\n');
  console.log(`docs/perf/${label}.json`);
}
