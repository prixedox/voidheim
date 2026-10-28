// Portraits of every creature, one at a time on the flat ground by the crash pod, stitched into contact sheets
// for judging the creature kit. Run: node scripts/zoo.mjs <label>   → docs/shots/zoo-<n>-<label>.jpg
import { mkdirSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { createServer } from 'vite';
import { chromium } from 'playwright-core';

const label = process.argv[2] ?? 'zoo';
const KINDS = [
  'skitter', 'hopper', 'dart_wasp', 'nightfang', 'drifter', 'sporeling',
  'brute', 'stalker', 'spore_wolf', 'thornfang', 'leech', 'husk',
  'bog_spitter', 'swamp_raptor', 'ice_stalker', 'frost_wasp', 'tusker', 'scavenger',
  'shardback', 'shard_wasp', 'dune_raptor', 'dune_runner', 'lumen_hunter', 'golem',
  'strider', 'glacier_stego', 'void_rex', 'warden', 'sentinel', 'matriarch',
  'mother', 'elder', 'leviathan', 'wyrm', 'queen', 'tyrant',
];
const tmp = 'scripts/.zoo';
mkdirSync(tmp, { recursive: true });
mkdirSync('docs/shots', { recursive: true });
const server = await createServer({ server: { port: 5192, strictPort: true }, logLevel: 'error' });
await server.listen();
const browser = await chromium.launch({ channel: 'chromium', args: ['--enable-gpu', '--use-angle=vulkan', '--enable-features=Vulkan'] });
try {
  const page = await browser.newPage({ viewport: { width: 640, height: 480 } });
  const errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  await page.goto('http://localhost:5192/?scenario=relay');
  await page.waitForFunction('window.game !== undefined', null, { timeout: 120000 });
  await page.addStyleTag({ content: '#hud { display: none !important; }' });
  // Take over the camera and hide the pilot; the game keeps animating everything else.
  await page.evaluate(`(() => {
    const g = window.game;
    g.updateCamera = () => {
      const s = window.__shot;
      if (!s) return;
      g.camera.position.set(s.cx, s.cy, s.cz);
      g.camera.lookAt(s.tx, s.ty, s.tz);
    };
    g.avatar.root.visible = false;
  })()`);
  for (const [i, kind] of KINDS.entries()) {
    await page.evaluate(`(async () => {
      const g = window.game;
      for (const e of [...g.enemies.list]) g.enemies.remove(e);
      const e = g.enemies.add(${JSON.stringify(kind)}, 0, 20, null, 0);
      const box = new (g.camera.position.constructor)();
      // Frame by the model's size: a little above its middle, from the front three-quarters.
      const size = new (g.camera.position.constructor)();
      const bb = { min: null, max: null };
      e.obj.updateMatrixWorld(true);
      const b3 = new (Object.getPrototypeOf(g.world.scene).constructor === Object ? Object : Object)();
      for (let n = 0; n < 18; n++) {
        e.asleep = true; e.alert = false; e.x = 0; e.z = 20; e.obj.rotation.y = 0.6;
        g.pos.x = 0; g.pos.z = 40; g.pos.y = g.world.height(0, 40) + 0.1;
        g.time = 360 + 0.42 * 360; g.weather.kind = 'clear'; g.weather.timer = 1e9; g.weather.fog = 0;
        g.vitals = { ...g.vitals, health: g.vitals.maxHealth };
        const h = e.def.height;
        const d = 1.0 + h * 1.15;
        const y = g.world.height(0, 20) + (e.flying ? e.lift : 0);
        window.__shot = { cx: d * 0.55, cy: y + h * 0.75, cz: 20 + d, tx: 0, ty: y + h * 0.45, tz: 20 };
        await new Promise((r) => setTimeout(r, 110));
      }
    })()`);
    await page.screenshot({ path: `${tmp}/${String(i).padStart(2, '0')}-${kind}.png` });
  }
  if (errors.length) console.log('PAGE ERRORS', errors.slice(0, 3).join(' | '));
} finally {
  await browser.close();
  await server.close();
}
// Six portraits to a sheet, each labelled.
execFileSync('python3', ['-c', `
import glob, os
from PIL import Image, ImageDraw
files = sorted(glob.glob('${tmp}/*.png'))
for s in range(0, len(files), 6):
    sheet = Image.new('RGB', (960, 480))
    for j, f in enumerate(files[s:s + 6]):
        im = Image.open(f).resize((320, 240))
        ImageDraw.Draw(im).text((6, 4), os.path.basename(f)[3:-4], fill=(255, 255, 255))
        sheet.paste(im, ((j % 3) * 320, (j // 3) * 240))
    out = 'docs/shots/zoo-%d-${label}.jpg' % (s // 6 + 1)
    sheet.save(out, quality=85)
    print(out)
for f in files: os.remove(f)
`], { stdio: 'inherit' });
