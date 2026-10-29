// Headless co-op check: a host and a guest in separate browser profiles connect through the menus by trading
// codes, each builds a wall the other must see, the guest's character goes home to its own slot, and once
// four guests are in, a fifth is refused because the world is full. Run: npm run check:coop.
import { createServer } from 'vite';
import { chromium } from 'playwright-core';

const PORT = 5199;
const URL = `http://localhost:${PORT}/`;
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const failures = [];
const check = (ok, what) => {
  console.log(`${ok ? '✓' : '✗'} ${what}`);
  if (!ok) failures.push(what);
};

const server = await createServer({ server: { port: PORT, strictPort: true }, logLevel: 'error' });
await server.listen();
const browser = await chromium.launch({ channel: 'chromium', args: ['--enable-gpu', '--use-angle=vulkan', '--enable-features=Vulkan'] });

/** A fresh profile (its own storage) on the given page. */
async function open(path, name) {
  const context = await browser.newContext({ viewport: { width: 1100, height: 700 } });
  const page = await context.newPage();
  page.on('pageerror', (e) => failures.push(`${name} page error: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') console.log(`  [${name}] ${m.text()}`);
  });
  await page.goto(URL + path);
  return page;
}

/** Host side: open Host co-op from the pause menu and turn `join` into a reply code. */
async function hostReply(host, join) {
  if (!(await host.isVisible('#coop-join'))) {
    await host.evaluate(() => document.dispatchEvent(new Event('pointerlockchange')));
    await host.getByRole('button', { name: 'HOST CO-OP' }).click();
  }
  await host.fill('#coop-join', join);
  await host.getByRole('button', { name: 'MAKE REPLY CODE' }).click();
  await host.waitForFunction((prev) => {
    const box = document.getElementById('coop-reply-code');
    return box && box.value && box.value !== prev;
  }, await host.evaluate(() => document.getElementById('coop-reply-code')?.value ?? ''), { timeout: 20000 });
  return host.inputValue('#coop-reply-code');
}

/** Guest side: through the main menu up to a join code. */
async function guestJoinCode(guest, name) {
  await guest.getByRole('button', { name: 'JOIN CO-OP' }).click({ timeout: 120000 });
  await guest.fill('#coop-name', name);
  await guest.getByRole('button', { name: 'MAKE JOIN CODE' }).click();
  await guest.waitForSelector('#coop-join-code', { timeout: 20000 });
  return guest.inputValue('#coop-join-code');
}

async function connect(guest, reply) {
  await guest.fill('#coop-reply', reply);
  await guest.getByRole('button', { name: 'CONNECT' }).click();
}

const piecesAt = (page, x, z) => page.evaluate(([x, z]) => window.game.base.pieces.filter((p) => p.data.kind === 'wall' && p.data.x === x && p.data.z === z).length, [x, z]);

try {
  const host = await open('?scenario=town', 'host');
  await host.waitForFunction('window.game !== undefined', null, { timeout: 120000 });

  // One real guest, all the way through the menus.
  const guest = await open('', 'guest');
  const join = await guestJoinCode(guest, 'Ada');
  check(join.length > 100, 'the guest gets a join code');
  const reply = await hostReply(host, join);
  check(reply.length > 100, 'the host turns it into a reply code');
  await connect(guest, reply);
  await guest.waitForFunction('window.game?.coop?.role === "guest"', null, { timeout: 120000 });
  check(true, 'the guest is in the host\'s world');
  check(await guest.evaluate(() => window.game.world.seed) === await host.evaluate(() => window.game.world.seed), 'both play the same world seed');
  await wait(1500);
  check(await host.evaluate(() => window.game.coop.players().join()) === 'Ada', 'the host lists the guest');
  const sees = await guest.evaluate(() => window.game.world.scene.children.some((o) => o.children.some((c) => c.isSprite)));
  check(sees, 'the guest sees the host\'s pilot');

  // The guest builds a wall beside where it stands; the host must get it, and the guest must pay for it.
  const spot = await guest.evaluate(() => {
    const g = window.game;
    g.progress = { ...g.progress, inventory: { ...g.progress.inventory, regolith: 10, biomass: 10 } };
    const x = Math.round(g.pos.x / 2) * 2 + 4;
    const z = Math.round(g.pos.z / 2) * 2 + 1;
    g.coop.requestPlace({ kind: 'wall', x, z, rot: 0 }, g.world.height(x, z) + 0.15);
    return { x, z };
  });
  await wait(1500);
  check(await piecesAt(host, spot.x, spot.z) === 1, 'the guest\'s wall stands in the host\'s world');
  check(await piecesAt(guest, spot.x, spot.z) === 1, 'the guest sees its own wall');
  check(await guest.evaluate(() => window.game.progress.inventory.regolith) === 7, 'the guest paid for its wall');

  // The host builds one; the guest must see it.
  const hostSpot = await host.evaluate(() => {
    const g = window.game;
    const x = Math.round(g.pos.x / 2) * 2 - 4;
    const z = Math.round(g.pos.z / 2) * 2 + 1;
    g.base.add({ kind: 'wall', x, z, rot: 0 }, 200, g.world.height(x, z) + 0.15);
    return { x, z };
  });
  await wait(1500);
  check(await piecesAt(guest, hostSpot.x, hostSpot.z) === 1, 'the guest sees the host\'s wall');
  check(Math.abs(await guest.evaluate(() => window.game.time) - await host.evaluate(() => window.game.time)) < 1, 'one world clock');

  // The guest's character goes home to its own slot; the host's world doesn't.
  const home = await guest.evaluate(() => {
    window.game.save();
    const own = JSON.parse(localStorage.getItem('outhold.save.v1') ?? 'null');
    return own && { pieces: own.pieces.length, regolith: own.progress.inventory.regolith };
  });
  check(home !== null && home.regolith === 7 && home.pieces === 0, 'the guest\'s slot keeps its character and its own world');

  // The guest takes a resource node; it's gone in the host's world too, and the host's harvest reaches the guest.
  const node = await guest.evaluate(() => {
    const g = window.game;
    const n = g.world.nodesNear(g.pos.x, g.pos.z, 20)[0];
    const i = g.world.nodes.indexOf(n);
    g.world.depleteAt(i, g.time + 600);
    g.coop.tookNode(i);
    return i;
  });
  await wait(800);
  check(await host.evaluate((i) => window.game.world.nodes[i].respawnAt !== null, node), 'a node the guest harvests is gone for the host');
  const hostNode = await host.evaluate(() => {
    const g = window.game;
    const n = g.world.nodesNear(g.pos.x, g.pos.z, 30).find((m) => m.respawnAt === null);
    const i = g.world.nodes.indexOf(n);
    g.world.depleteAt(i, g.time + 600);
    return i;
  });
  await wait(800);
  check(await guest.evaluate((i) => window.game.world.nodes[i].respawnAt !== null, hostNode), 'a node the host harvests is gone for the guest');

  // A creature by the guest: the guest sees it, kills it through the host, and gets the kill.
  const gpos = await guest.evaluate(() => ({ x: window.game.pos.x, z: window.game.pos.z }));
  const id = await host.evaluate(({ x, z }) => window.game.enemies.spawnGuard('skitter', x + 6, z, 0, 'coop-check').id, gpos);
  await guest.waitForFunction((id) => window.game.enemies.byId(id) !== undefined, id, { timeout: 5000 });
  check(true, 'the guest sees the host\'s creature');
  const kills = await guest.evaluate(() => window.game.stats.kills);
  await guest.evaluate((id) => window.game.coop.hit(id, { slash: 5000 }, 1), id);
  await wait(1500);
  check(await host.evaluate((id) => window.game.enemies.byId(id) === undefined, id), 'the guest\'s hit kills it on the host');
  check(await guest.evaluate(() => window.game.stats.kills) === kills + 1, 'the kill counts for the guest');
  check(await guest.evaluate((id) => window.game.enemies.byId(id) === undefined, id), 'it is gone for the guest too');

  // A hunter next to the guest, far from the host: it goes for the guest, whose own vitals take the hit.
  await guest.evaluate(() => {
    const g = window.game;
    g.vitals = { ...g.vitals, health: g.vitals.maxHealth };
  });
  const before = await guest.evaluate(() => window.game.vitals.health);
  await host.evaluate(({ x, z }) => {
    const e = window.game.enemies.spawnGuard('brute', x + 1.5, z, 0, 'coop-check-2');
    e.alert = true;
  }, gpos);
  await guest.waitForFunction((h) => window.game.vitals.health < h, before, { timeout: 20000 }).catch(() => undefined);
  check(await guest.evaluate(() => window.game.vitals.health) < before, 'a creature hunts and hurts the guest');

  // Fill the world: three more guests make five players; one more is refused.
  const extra = [];
  for (const name of ['Bo', 'Cy', 'Di', 'Ed']) {
    const page = await open('', name);
    const code = await guestJoinCode(page, name);
    await connect(page, await hostReply(host, code));
    extra.push(page);
    if (name !== 'Ed') await page.waitForFunction('window.game?.coop?.role === "guest"', null, { timeout: 120000 });
  }
  const refused = await extra[3].waitForFunction(() => {
    const e = document.getElementById('menu-error');
    return e && !e.hidden && e.textContent;
  }, null, { timeout: 30000 }).then((h) => h.jsonValue());
  check(/world is full/.test(refused), `a sixth player is refused: "${refused}"`);
  check(await host.evaluate(() => window.game.coop.players().length) === 4, 'four guests stay in');
} catch (err) {
  failures.push(`check crashed: ${err.message}`);
  console.log(err);
} finally {
  await browser.close();
  await server.close();
}

if (failures.length) {
  console.log(`\n${failures.length} failed:\n${failures.map((f) => `  ${f}`).join('\n')}`);
  process.exit(1);
}
console.log('\nco-op checks passed');
