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
    // The pause menu opens when pointer lock is lost; keep nudging until it shows.
    await host.waitForFunction(() => {
      // Like pressing Esc: give up pointer lock if the canvas has it, else report it lost.
      if (document.pointerLockElement) document.exitPointerLock();
      else document.dispatchEvent(new Event('pointerlockchange'));
      return [...document.querySelectorAll('button')].some((b) => b.textContent === 'HOST CO-OP' && b.offsetParent !== null);
    }, null, { timeout: 30000, polling: 500 }).catch(async (err) => {
      const state = await host.evaluate(() => ({ paused: window.game?.paused, menu: !document.getElementById('menu').hidden, buttons: [...document.querySelectorAll('#menu-buttons button')].map((b) => b.textContent) }));
      throw new Error(`the pause menu never offered HOST CO-OP: ${JSON.stringify(state)} (${err.message})`);
    });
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

  const gpos = await guest.evaluate(() => ({ x: window.game.pos.x, z: window.game.pos.z }));
  // A door, a chest and a rover the host builds by the guest, and a terraformer stroke from the guest.
  const near = await host.evaluate(({ x, z }) => {
    const g = window.game;
    const at = (dx, dz) => ({ x: Math.round((x + dx) / 2) * 2, z: Math.round((z + dz) / 2) * 2 + 1 });
    const d = at(-2, 6);
    const door = g.base.add({ kind: 'door', x: d.x, z: d.z, rot: 0 }, 150, g.world.height(d.x, d.z) + 0.15);
    const c = at(2, 6);
    const chest = g.base.add({ kind: 'chest', x: c.x, z: c.z - 1, rot: 0 }, 100, g.world.height(c.x, c.z - 1));
    chest.state = { kind: 'chest', inventory: { regolith: 5 } };
    const r = at(0, -6);
    g.base.add({ kind: 'sled', x: r.x, z: r.z - 1, rot: 0 }, 300, g.world.height(r.x, r.z - 1));
    return { door: door.data, chest: chest.data };
  }, gpos);
  await wait(1500);
  const find = (data) => `window.game.base.pieces.find((p) => p.data.kind === '${data.kind}' && p.data.x === ${data.x} && p.data.z === ${data.z})`;
  check(await guest.evaluate(`${find(near.chest)}?.state?.inventory?.regolith`) === 5, 'the guest sees what is in the host\'s chest');
  await guest.evaluate(`window.game.coop.requestDoor(${find(near.door)}, true)`);
  await wait(800);
  check(await host.evaluate(`${find(near.door)}.open`) === true && await guest.evaluate(`${find(near.door)}.open`) === true, 'a door the guest opens is open for both');
  // The guest takes two from the chest, as its panel would: the host's chest has three left.
  await guest.evaluate(`(() => { const p = ${find(near.chest)}; window.game.openStation = p; p.state = { kind: 'chest', inventory: { regolith: 3 } }; })()`);
  await wait(1200);
  await guest.evaluate('window.game.openStation = null');
  check(await host.evaluate(`${find(near.chest)}.state.inventory.regolith`) === 3, 'a guest\'s change to a chest reaches the host');
  const edits = () => `window.game.world.edits.delta.size`;
  const editsBefore = await host.evaluate(edits());
  await guest.evaluate(() => {
    const g = window.game;
    g.coop.requestStroke({ mode: 'dig', x: g.pos.x + 3, z: g.pos.z + 3, target: g.world.height(g.pos.x, g.pos.z) });
  });
  await wait(1000);
  const hostEdits = await host.evaluate(edits());
  check(hostEdits > editsBefore && hostEdits === await guest.evaluate(edits()), 'a guest\'s terraformer stroke shapes the same ground for both');
  await guest.evaluate(() => {
    const g = window.game;
    const rover = g.base.rovers()[0];
    g.mount(rover);
  });
  await guest.evaluate(() => {
    const g = window.game;
    const rover = g.base.rovers()[0];
    g.base.moveRover(rover, rover.data.x + 3, rover.data.z, 0.5);
  });
  await wait(1000);
  const roverGap = await host.evaluate(() => window.game.base.rovers()[0].data.x) - await guest.evaluate(() => window.game.base.rovers()[0].data.x);
  check(Math.abs(roverGap) < 0.01, 'a rover the guest drives moves in the host\'s world');
  // Keep the guest's rover talking for a moment, then the host tries to take it.
  await guest.evaluate(() => window.game.coop.update(0.1));
  const taken = await host.evaluate(() => {
    const g = window.game;
    g.mount(g.base.rovers()[0]);
    const riding = g.riding !== null;
    if (riding) g.dismount();
    return riding;
  });
  check(!taken, 'the host can\'t take a rover the guest is driving');
  await guest.evaluate(() => window.game.dismount());

  // A creature by the guest: the guest sees it, kills it through the host, and gets the kill.
  const id = await host.evaluate(({ x, z }) => {
    const e = window.game.enemies;
    e.spawnRaid({ x, z }, 1, ['skitter'], 8);
    return e.list[e.list.length - 1].id;
  }, gpos);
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
  // Away from the pieces built above, so the brute has nothing to go for but the guest.
  const clear = await guest.evaluate(() => {
    const g = window.game;
    g.teleport(g.pos.x - 40, g.pos.z + 30, 0);
    return { x: g.pos.x, z: g.pos.z };
  });
  await wait(800);
  await host.evaluate(({ x, z }) => window.game.enemies.spawnRaid({ x, z }, 1, ['brute'], 2), clear);
  await guest.waitForFunction((h) => window.game.vitals.health < h, before, { timeout: 20000 }).catch(() => undefined);
  const hurt = await guest.evaluate(() => window.game.vitals.health) < before;
  if (!hurt) {
    console.log('  brute:', await host.evaluate(() => window.game.enemies.list.filter((e) => e.kind === 'brute').map((e) => ({ x: e.x.toFixed(1), z: e.z.toFixed(1), hp: e.hp, raid: e.raidTarget, windup: e.windup, alert: e.alert, cd: e.attackCd }))));
    console.log('  guest at:', await guest.evaluate(() => [window.game.pos.x.toFixed(1), window.game.pos.y.toFixed(1), window.game.pos.z.toFixed(1), window.game.deadFor, window.game.riding !== null]));
    console.log('  host sees guest at:', await host.evaluate(() => window.game.coop.targets().map((t) => [t.pos.x.toFixed(1), t.pos.z.toFixed(1), t.alive])));
  }
  check(hurt, 'a creature hunts and hurts the guest');
  // Clear the brute away and heal the guest, so the next steps don't start with a fight (or a respawn).
  await host.evaluate(() => {
    const g = window.game;
    for (const e of g.enemies.list.filter((x) => x.kind === 'brute')) g.enemies.damage(e, { blunt: 1e4 }, e.obj.position, 0);
  });
  await guest.waitForFunction(() => window.game.deadFor === null, null, { timeout: 30000 });
  await guest.evaluate(() => {
    const g = window.game;
    g.vitals = { ...g.vitals, health: g.vitals.maxHealth };
  });

  // The guest goes into a site alone: the host brings out its guards, and the guest sees them.
  await guest.evaluate(() => {
    const g = window.game;
    const rt = g.world.pois.find((r) => r.entrance && g.world.dungeons.some((d) => d.poi.id === r.poi.id));
    g.dungeons.enter(rt);
  });
  await wait(2500);
  const guards = await host.evaluate(() => window.game.enemies.list.filter((e) => e.dungeonGuard !== null).length);
  check(guards > 0, `the host keeps guards in the site the guest is in (${guards})`);
  check(await guest.evaluate(() => window.game.enemies.list.length) > 0, 'the guest sees them');
  await guest.evaluate(() => window.game.dungeons.leave());
  await wait(1500);
  check(await host.evaluate(() => window.game.enemies.list.filter((e) => e.dungeonGuard !== null).length) === 0, 'they go once nobody is down there');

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
