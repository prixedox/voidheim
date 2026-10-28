# v4 plan: from "Valheim in space" to a space survival game of its own

Date: 2026-10-23. Supersedes the open phases (2, 4, 7, 8) of `2026-10-11-v3-valheim-scale.md`.

## The problem

Voidheim copies Valheim one-to-one, with only the names changed:

| Valheim | Voidheim today |
|---|---|
| Meadows → Black Forest → Swamp → Mountain → Plains, as rings | Drift Plains → Spore Forest → Acid Marsh → Frost Peaks → Shard Wastes, as rings |
| Eikthyr, Elder, Bonemass, Moder, Queen, each summoned at an altar with trophies | Brood Mother, Mycelial Elder, Bloated Leviathan, Frost Wyrm, Hive Queen — the same |
| The antler pick, the swamp key and the wishbone unlock the next biome | Mandible Pick, Spore Key and Resonator, in the same order |
| Vegvisir runestones show where the bosses are | Data Spires |
| Hugin the raven gives tips | HUGIN-7 (even the name is the same) |
| Workbench range, upgrades, comfort, Rested, burnt meat, three food slots, meads, kiln, blast furnace, Haldor | Fabricator range, comfort, Rested, the stove, food, tonics, kiln, furnace, the trader ship |
| Portals that refuse ore, carts, tombstone runs, skill loss on death, base raids, taming boars and lox | All the same |
| Atgeir, battleaxe, capes, item stands, troll armour sets | All the same |

The space theme is only a coat of paint. Under it, the game plays like Valheim with a few things renamed.

## What we keep: the principles, not the content

1. **Start with nothing, end as a master of a hostile world.** Each step is earned by going somewhere harder.
2. **Danger is readable and fair.** You can see a threat coming and get ready for it.
3. **Building is how you feel at home.** It is free-form, it has physical rules, and your base protects you
   and makes you stronger.
4. **Exploration pays off.** Hand-made points of interest sit in a procedural world, and you have no idea
   what is over the next ridge.
5. **Plain, skill-based combat.** Stamina, positioning, telegraphed attacks.
6. **Food and rest give buffs, and they never feel like chores.**

## What players hate about Valheim, which we drop

These come up again and again in Valheim community threads and reviews. We drop them, or turn them around:

- **Corpse runs.** You die, run back naked, and die again. **Instead:** a recovery beacon. Your suit's cargo
  module drops with everything you carried. A recovery drone from any powered base flies it home in
  real time, so you can wait for it or fetch it yourself. Equipped gear always stays on you.
- **Skill loss on death.** You lose hours of progress and get nothing out of it. **Instead:** dying only
  costs the trip back and some suit damage (repaired at the base).
- **Ore can't go through portals, so you haul it by hand.** **Instead:** teleport pads take anything, but
  they cost power by mass. Logistics becomes a power problem you engineer, not a walk you repeat.
- **Raids that hit while you're busy, or wreck a base you just finished.** **Instead:** threats come as
  space events you can see coming and plan around (see phase 4). Swarms only come for loud bases
  (smelters, drills, generators), and the warning arrives a full day ahead.
- **Food timers forcing you to snack all the time.** **Instead:** meals last far longer (20 min). Base
  health and stamina come from suit upgrades; food is a bonus on top, not your maximum health.
- **Grinding the same boss summon, and bosses being a checklist.** **Instead:** see phase 3. Apex creatures
  roam and are tracked by signal, and their samples feed research instead of being keys.
- **Weight-and-slot inventory Tetris.** **Instead:** carry capacity grows through suit cargo modules.
  Stacks are bigger (raw materials stack to 200). Weight only matters past the module's limit.
- **Long empty travel.** **Instead:** vehicles (rover, then shuttle) and landing beacons. No sailing.
- **Fog you can't see through, and one-shot pests (the Mistlands, deathsquitos).** **Instead:** a scanner
  visor marks threats in bad visibility. Nothing below the end-game one-shots a player in tier-appropriate
  armour.

## What space brings that Valheim can't have

- **Air as the base resource.** Pressurised habitats you seal with walls, doors and an **airlock**. Inside a
  sealed, powered hab you breathe for free, take your helmet off and get **Morale** (Valheim's Rested, but
  physical). The O2 bubble shrinks into an early-game crutch.
- **Power.** Solar panels (day only), batteries, a biomass burner, then a geothermal tap and a reactor.
  **Power pylons** carry power within range, with no wiring. Machines, lights, heaters, teleport pads and
  turrets all draw power. This replaces torches with fuel and heaters with fuel.
- **The suit as your character.** Your helmet, life support, **jetpack** (short bursts that use suit
  energy), **scanner visor** (marks ore, creatures and signals) and **grapple** are suit modules you
  research and fit. This replaces most capes, armour set bonuses and part of the skill system.
- **The sky.** A ringed gas giant hangs over the horizon and two moons cross the sky. Eclipses come
  between them (eclipse night: bioluminescent creatures hunt). Auroras show up during solar storms.
  The sun is a little too big and a little too white.
- **Space weather and events:** meteor showers (rare metals land, and so does danger), solar flares (radiation;
  get under a shielded roof), ion storms (electronics fail, so turrets and teleports go down) and
  low-gravity zones near crystal fields.
- **Research instead of "the boss drop unlocks the next pick".** Scan flora, fauna and minerals with the
  visor, and analyse samples at a **Lab**. Research points unlock blueprints on a tech tree you can see. You
  pick a branch (weapons, suit, habitat, industry) and the order is partly yours.
- **Automation** (people often ask Valheim for it): mining drills on ore deposits, hauler drones between
  storage crates, and a fabricator queue. These cut the grind.
- **An orbital hub.** Your crashed ship's orbital section is still up there. Repairing it, the long goal
  that replaces "kill the five bosses", unlocks shuttle trips, an orbital trader and finally the way home.

## Decisions for you before starting

1. **Name.** "Voidheim" ends in the Norse *-heim*. My suggestion is to rename it: *Voidfall*, *Driftline* or
   *Outpost Zero*. Or keep it as is. This changes nothing in the gameplay.
   Decided after 4.7: the game is now called **Outhold**.
2. **Save reset.** Phases 2 and 3 change progression enough that existing worlds can't be migrated cleanly.
   - Option A, which I recommend: phase 1 keeps saves; at phase 2, a new world, but the character and
     inventory carry over.
   - Option B: keep migrating everything, which costs about 30 % more work and leaves odd states behind.
3. **One planet or several.**
   - **(a) One planet, which I recommend for now.** The biome rings break up into regions you reach by
     rover and shuttle.
   - **(b) Several small planets or moons, one biome each,** linked through the orbital hub. This is more
     space-like, but it rewrites world generation and is about twice the work.

## Phases

Each phase can ship on its own, plays well when it lands, and gets the same checks as v3: unit tests in
`src/sim`, a Playwright run through the new loop, a screenshot of every new thing, and an fps check
on the UHD 620.

### Phase 1: Identity pass (v4.0), about 1–2 days, keeps saves — shipped

Deviations:
- The game keeps its name until you pick one (decision 1).
- Internal ids keep the old words (`trophy_*`, `portal`, `*_cape`) so saves load; only what the player
  reads changed.
- "Raw materials stack to 200" didn't apply: the inventory has no slots or stacks, only a weight limit.
- Ground cover keeps the existing photo textures, tinted more strongly per biome; it doesn't use new
  textures.

- [x] **1.1 Rename the Norse and Valheim echoes.**
  - HUGIN-7 → a ship AI with its own voice (e.g. *ORRA*, the Orbital Recovery & Repair Assistant).
  - Data Spires → **Signal Relays**; "keepers" → **Apex lifeforms**; "trophy" → **specimen**.
  - Atgeir → **Arc Lance**; battleaxe → **Splitter**; cape → **suit mantle**.
  - The game's title, if you choose a new one.
- [x] **1.2 Sky.** A ringed gas giant (a textured sphere far away, with a lit side that follows the sun), two
  moons on their own orbits, an eclipse every few days, auroras, and a hint of a starfield in the daytime sky.
- [x] **1.3 Alien ground cover.** Grass becomes tendrils, ribbon moss and crystal shards per biome. Swap the
  Earth-looking photo textures where they read as "Norway" (the forest floor, the plains grass) for
  tinted alien versions.
- [x] **1.4 UI voice.** HUD and menus get a suit-display style: helmet-glass edges, telemetry readouts,
  O2/power/radiation gauges. Tips speak as the ship AI with a log timestamp.
- [x] **1.5 Drop the worst offenders right away:**
  - No skill loss on death.
  - Raw materials stack to 200.
  - Teleport pads (ex-portals) take ore. For now they cost biomass; the power cost comes in phase 2.

### Phase 2: Air and power (v4.1), the new core loop, new world — shipped

Deviations:
- Power pieces link automatically within 4 m, as well as through pylons.
- A burner burns its biomass whatever the load.
- The blast furnace keeps carbon, as flux.
- A generator sealed in a room no longer makes an outdoor bubble.
- Sleeping needs a pressurised habitat.
- Equipped gear stays on you when you die.
- The drone flies from home (the bunk, or the pod), not from "any powered base", and doesn't go underground.
- Landing on the new world resets bosses and the map; the old base's costs and contents, plus old caches,
  come back as one salvage crate by the pod.
- Torches and braziers are gone.

- [x] **2.1 Power grid (sim).** Sources (solar by sun elevation, a biomass burner, battery storage),
  consumers, and pylons with a 15 m range forming networks. Pure functions with tests (balance per tick,
  brownouts switch off consumers by priority).
- [x] **2.2 Sealed habitats (sim).**
  - Room detection over the build grid: a flood fill from inside, sealed if walls, floors, roof, doors and
    windows close it.
  - An airlock piece; a room counts as pressurised when it's sealed and a powered O2 generator is in it.
  - Tests for leaks: an open door, a missing panel, a broken window.
- [x] **2.3 Morale replaces Rested and comfort.** Pressurised, lit, warm and decorated raise Morale. Morale
  speeds up research and suit-energy regen.
- [x] **2.4 Fuel-free machines.**
  - Smelter, kiln, furnace and fermenter run on power instead of sporewood and carbon fuel. Carbon stays
    as a recipe ingredient.
  - Lights and heaters need power; there are no torches.
- [x] **2.5 Recovery beacon replaces the corpse run.** The drone carries the cache home at 6 m/s. A beacon on
  the map shows it.
- [x] **2.6 Save v5.** New world, the character and inventory carry over (decision 2).

### Phase 3: The suit and research (v4.2) — shipped

Deviations:
- The tech tree has 49 nodes, not about 60.
- The Lab is the research station itself: researching spends data instantly while it's powered. Analysing
  specimens there gives more data.
- Apex samples are uploaded as data on the kill.
- Apex drops (mandible, spore key, gland, scale) stay as crafting ingredients, as well as their sample
  opening the next research tier.
- An Apex appears when you come within 45 m of its den and patrols a 35 m territory. It doesn't roam the
  whole biome.
- Suit modules are fitted upgrades, not gear in slots. The helmet's scanner is built in.
- Suit energy isn't saved; the cell is full on load.
- Skills keep sneak along with the weapon skills.

- [x] **3.1 Suit modules.** Slots: helmet, life support, mobility, utility.
  - **Jetpack** (burst and hover, uses suit energy).
  - **Scanner visor** (scans in a cone; marks ore, creatures and signals for 60 s).
  - **Grapple** (pull yourself to terrain and pieces within 20 m).
  - Life support tiers replace the O2 tanks.
- [x] **3.2 Scanning and the Lab.**
  - Scanning anything new gives data. Samples from Apex lifeforms and rare finds give a lot.
  - The Lab turns data into research points.
- [x] **3.3 Tech tree.**
  - Four branches: weapons, suit, habitat and industry, about 60 nodes in all. The UI shows what each node
    needs and unlocks.
  - Recipes move from "you picked up the ingredient" to "you researched it".
  - Tests: every recipe can be reached; there are no loops; each biome's resources are needed by its tier.
- [x] **3.4 Apex lifeforms replace altar bosses.**
  - Each region has an Apex creature that roams its territory. Signal Relays triangulate it and the
    visor tracks it.
  - Its sample unlocks a research branch tier, not a key item.
  - The unique abilities stay; the summoning altar and the trophy offerings go.
- [x] **3.5 Skills shrink.** Skills now cover only weapon handling. Mining, chopping, running and jumping
  become suit and tool upgrades.

### Phase 4: Space events (v4.3) — shipped

Deviations:
- Events are planned per day from the seed, so nothing about them needs saving except meteorites. About half
  the days from day 3 on have one.
- Meteorites hold ferrite and stannite, not a new metal.
- Flares last 18 s and ion storms 29 s, not 3 minutes, because a whole day is 6 minutes.
- Life support is hardened against ion storms, so a habitat doesn't suffocate you.
- Hunters' night doesn't make the night longer. It's a normal-length night when lumen hunters spawn.
- Swarms replace the old raids every third night.

- [x] **4.1 Meteor shower.**
  - A one-day warning on the HUD.
  - Impact craters hold rare metal (the only early source of the next tier).
  - The impacts themselves damage whatever is under them.
- [x] **4.2 Solar flare.** Radiation outside shielded rooms for 3 minutes. Shielding is a habitat upgrade.
- [x] **4.3 Ion storm.** Electronics go dark (turrets, teleports, lights). Melee and preparation matter.
- [x] **4.4 Eclipse night.** A rare long night when the bioluminescent hunters come out. It's dangerous, and
  their glands are a valuable resource.
- [x] **4.5 Swarms.** A noise score from drills, smelters and generators. A swarm attacks only bases above a
  threshold, with a one-day warning, and only while you are within 150 m.

### Phase 5: Vehicles and the orbital hub (v4.4) — shipped

Deviations:
- The rover is the old hover sled piece reworked, so saves keep it. Its 4 cargo slots are 4 kinds of item,
  with any amount of each.
- The shuttle is a fixed wreck by the pod that you repair. Flights land at beacons; from a beacon, E calls
  it back home. There's no flying from beacon to beacon.
- The forest salvager stays; the orbital trader adds to it rather than replacing it.
- The research uplink also turns data chips into data.
- The game's ending moved from the Hive Queen's death to the jump drive, with a choice of ending.
- Companions forage into crates (nothing goes on the ground) and fight hostiles within 14 m.

- [x] **5.1 Rover.** Built at the fabricator. It carries cargo (4 slots), its headlights run on its own
  battery, and it climbs reasonable slopes. It replaces the hover sled and the mounts' hauling role.
- [x] **5.2 Landing beacons and the shuttle.** Repairing the shuttle (a research goal) lets you fly between
  beacons you've placed. It's quick travel that costs fuel.
- [x] **5.3 Orbital station.**
  - A small hub you reach by shuttle: the orbital trader (replaces the trader ship) and the research uplink.
  - The final goal is repairing the jump drive. The ending is going home, or staying as the planet's
    overseer.
- [x] **5.4 Mounts become companions.** Taming stays (people love it), but tamed creatures guard and forage
  around the base. Riding is only for the fast Dune Runner.

### Phase 6: Automation (v4.5) — shipped

Deviations:
- Drills tap any boulder or vein up to tier 2 beside them; the deposit doesn't need to be mapped first.
- Haulers serve every crate and machine within 60 m of their pad, with no tags.
- Haulers move goods the moment a job starts; the drone's flight is only for show, so nothing is lost
  mid-air.
- Only materials queue; gear is still made by hand.

- [x] **6.1 Drill.** On a mapped ore deposit, it slowly fills its own hopper. It needs power and makes noise.
- [x] **6.2 Hauler drone.** It flies between tagged crates and machines within 60 m.
- [x] **6.3 Fabricator queue.** Craft several at once while you're away; it uses the storage crates in range.

### Phase 7: Combat that feels like space (v4.6) — shipped

Deviations:
- The bolt-firing Bolt Caster and Ironite Crossbow stay alongside the energy weapons.
- Spears stay too, because throwing them is their own move.
- Retired: knives, the Splitter (battleaxe) and Shock Knuckles. Saves turn them into blades or maces.
- Low-gravity zones sit around void crystal nodes (22 m), so they're mostly in the Shard Wastes.

- [x] **7.1 Energy weapons.** A heat bar instead of ammo: plasma pistol, arc rifle, beam cutter (which also
  mines).
- [x] **7.2 Aerial moves.** A jetpack dodge, a grapple strike, and low-gravity zones with longer jumps.
- [x] **7.3 Melee stays,** with fewer one-to-one Valheim weapon types: a blade, a hammer, the Arc Lance, a
  shield. Parry stays because it's good.

### Presentation (v4.7) — shipped

- [x] Music: generative ambient per biome, night, dungeon and orbit, with a pulse for events and Apex fights.
  It's synthesized like the sound effects and has its own volume.
- [x] Rebindable keys (Settings), with a clash swapping the two keys. The build-mode keys, the hotbar digits
  and Esc stay fixed.
- [x] Gamepad support (standard mapping).
- [x] Three world slots, and a seed entry for new worlds.
- [x] Interface size setting.

Not done: colour-blind palettes, several characters per world, and a performance pass toward 60 fps on the
UHD 620.

### Carried over from the v3 plan

- **Presentation** (old phase 7): music per region and event, rebindable keys and a controller, several
  worlds. It moves to after phase 4 here.
- **Co-op** (old phase 8): still a separate project, and still needs your sign-off for hosting.
- **Dropped:**
  - Seas, boats and fishing (old phase 2): the rover and the shuttle replace them.
  - Mistlands and Ashlands analogues (old phase 4.1–4.2).
  - "Flux magic" (old 4.3): the suit modules take its place.
  - Boss powers on a Monolith (old 4.4).

## Order and size

1. Phase 1: small, safe, and it changes the feel right away. I'd start here.
2. Phase 2: the biggest change to how the game plays. About a week of work.
3. Phases 3 and 4: about a week together.
4. Phases 5 to 7: each can stand on its own afterwards.
