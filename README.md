# OUTHOLD

Survival on an alien moon of a ringed gas giant, in the browser (Three.js + TypeScript).

Your pod crashed on a moon nobody understands. The air is poison: oxygen drains outside an O2 bubble. Five
biomes lie around the crash site in regions, each harder than the last and each ruled by an apex creature.
Learn what lives here, build a sealed, powered habitat, and reclaim the ground around it outpost by outpost.
Gather, smelt, forge better gear, research better tech, locate each Apex lifeform through Signal Relays, and
find out who raised the relays before you.

```
npm install
npm run dev     # play at http://localhost:5173
npm test        # sim unit tests
npm run build   # static build in dist/
```

For testing, a dev build starts straight into a prepared scenario with `?scenario=relay`, `dungeon`, `refit`,
`reclaimer` or `ending` (see `src/dev/scenarios.ts`). Scenarios save under their own key, never a world slot.
`npm run check:scenarios` plays all five in headless Chromium and checks the outcome; run
`npx playwright-core install chromium` once first. It renders on the GPU through Vulkan.

## Controls

Every key below except Esc, the hotbar digits and build-mode keys can be rebound in Settings. A gamepad works
too (standard mapping: sticks move and look, RT attack, LT block, A jump, B dodge, X interact, Y inventory, LB scan,
RB heavy, d-pad build / medkit / grapple / next gear, Start pauses).

| Action | Key |
|---|---|
| Move / sprint / jump | WASD / Shift / Space |
| Look | Mouse (click the game to capture it) |
| Attack, harvest, shoot | Left mouse |
| Heavy attack | Middle mouse or G |
| Block — raise it just as a blow lands to **parry** | Hold right mouse |
| Dodge roll (invulnerable while rolling) | F |
| Equip hotbar gear | 1–8 |
| Interact, pick up, craft, loot, feed, ride | E |
| Inventory & equipment | Tab |
| Skills | K |
| Field journal: what you know about each lifeform | J |
| Map (click to pin, right-click to unpin) | M |
| Medkit | Q |
| Build mode | B, then wheel piece, Z/C category, R rotate, LMB place, X dismantle, V repair |
| Terraformer mode (dig / raise / level / pave) | T, with the Terraformer in hand |
| Crouch: sneak up for a backstab | Ctrl |
| Throw a spear (pick it up where it lands) | Middle mouse or G with a spear |
| Scan with the visor | C |
| Jetpack (once fitted) | Hold Space in the air |
| Grapple (once fitted) | R |
| Pause / settings | Esc |

## Holding ground

The moon is laid out in regions, not rings. The crash site is always in the Drift Plains. Harder biomes
tend to lie further out, but in different directions, so a marsh can border the plains on one side while
the forest lies the other way. Frost Peaks are the mountains outside the plains.

Danger comes from **wildness**: how far you are from held ground. Creatures roam in smaller numbers and
rarely carry stars near held ground; far out, more and stronger ones come. The pod holds a 30 m patch from
the start. A **Reclaimer** (research Reclamation) holds more: build it on the same power network as an O2
generator in a sealed room, and it reclaims the ground around it, 24 m a day up to 60 m. On held ground
nothing wild spawns, oxygen drains at half the rate, and the ground turns calm and green. Without power the
held ground shrinks again by 12 m a day. A Reclaimer is loud, so swarms come for it and gather at the edge of
the ground it holds. The map (M) shows held ground and how much of the moon you hold.

## The ladder

| Biome | You find | Apex lifeform | Its sample opens | Its drop |
|---|---|---|---|---|
| Drift Plains | biomass, regolith, flint, glowberries, drifters | Brood Mother | tier 1 research | Mandible: the Mandible Pick mines ferrite + stannite |
| Spore Forest | sporewood, ferrite, stannite, spore nests | Mycelial Elder | tier 2 | Spore Key: opens the Relay Vaults |
| Acid Marsh | Relay Vault salvage → ironite, acid pools | Bloated Leviathan | tier 3 | Leviathan Gland: the Resonator reveals argentite |
| Frost Peaks | argentite, obsidian, frost pelts | Frost Wyrm — flies, so bring bolts | tier 4 | Wyrm Scale: builds the Crystal Forge |
| Shard Wastes | void crystal, scavenger camps | Hive Queen | — | Hive Core: restarts the jump drive |

Each Apex prowls a territory around its den. A Signal Relay in its biome marks the territory on your map with
a sky beacon; it shows itself when you come within 45 m, and a kill uploads its sample as survey data.

## The Signal

Someone reached this moon before you: the Holders, an expedition that raised the Signal Relays. Each relay
holds one of their logs, and so does the deepest room of each kind of dungeon. Their wreck, their flooded relay
vaults and their habitat buried in the ice are the dungeons. ORRA plays each log as you find it, and the field
journal (J) keeps all fourteen. They explain why you crashed and what the Holders chose, but none is needed
to finish the game.

## Research and the suit

- **Survey data**: scan with the visor (C) — every new kind of creature, resource and site pays once.
  Analyse specimens (creature drops, and relics like ancient spores, fossil bones, wyrm eggs and shard totems)
  at a **Survey Lab** for more; an Apex sample pays a lot.
- **Creature knowledge**: every lifeform starts unknown. A first scan identifies it (name, threat, health in
  the visor readout). Three scans or a kill observe it: its resistances, where and when it roams, and its weak
  point, where your hits do +20 % (from behind, or while it's staggered). Analysing its specimen at a Survey
  Lab studies it: drops and taming food. The **field journal** (J) keeps it all.
- **Tech tree**: 49 nodes on four branches (weapons, suit, habitat, industry). Every recipe but meals and every
  build piece is unlocked by research at a powered Survey Lab; tier N nodes need the tier N−1 Apex's sample.
  Six nodes also ask for an **insight**, something you understood first: scan stannite (Alloys), witness a
  solar flare (Radiation Shielding), observe a toxin creature (Filter Mask), observe six lifeforms (Deep
  Scanner), spend a night in the Frost Peaks (Thermal Suit), scan a void crystal (Crystal Forge).
- **Suit modules** (fitted at a fabricator once researched): Jetpack (hold Space in the air), Grapple (R, up
  to 20 m), Deep Scanner (twice the range; finds an Apex through hills), Servo Joints (faster sprint, higher
  jump). Both the jetpack and the grapple run on the suit cell, which recharges, twice as fast in a habitat.
  Life Support Mk 1–3 add oxygen.

Beyond the wastes the void storm tears at anything that wanders in.

## Creatures, mounts and combat

- **About 36 creatures**: every biome has grazers, pack hunters (nightfangs, spore wolves, swamp and dune
  raptors), ranged wasps and spitters, and elites (thornfang, glacier stego, void rex), with nastier mixes at
  night. Twelve named **raids** unlock as bosses fall.
- **Companions**: tame a Drifter (glowberries), Bog Strider (tubers), Tusker (frostcap) or Dune Runner (ember
  peppers) by feeding it while it's calm. Fed companions fight anything hostile near them and forage into a
  Storage Crate within 25 m every 90 s. Only the Dune Runner takes a Saddle and a rider (W/S, A/D, E off).
- **Melee**: blades, maces and mauls (hammers), spears you can throw (heavy attack; pick them up where they
  land), the Ironite Arc Lance (sweeps a full circle) and shields. Parry stays king.
- **Energy weapons** heat up instead of using ammo (orange bar; overheat and they vent down to a third before
  firing again): the **Plasma Pistol** (fast bolts), the **Beam Cutter** (hold to cut — it burns creatures and
  mines ore up to tier 2) and the **Arc Rifle** (a heavy bolt that jumps to a second creature). The Bolt Caster
  and Ironite Crossbow still shoot bolts.
- **Aerial moves**: with a jetpack, F in the air is a dash; the grapple (R) fired at a creature pulls you in
  for a heavy, staggering **grapple strike**. Near void crystal fields gravity drops to under half: you jump
  more than twice as high and fall slowly.
- **Mantles** go in their own slot: hide (+5 % speed), spore (no fumes), pelt (no freezing), shard (+30 % stamina
  regen). A **full armour set** adds a bonus (shown in the inventory).
- **Sneaking**: Ctrl crouches. Creatures see you in front from far off, but only hear you close behind them —
  much closer when you crouch — and dungeon and ruin guards doze until something wakes them. Hit a creature
  that hasn't noticed you for a **backstab** (3×).

## Building

Four material sets in the build menu (Z/C switches tab): **Composite** (regolith), **Timber** (sporewood —
carries load further), **Ironite** (reinforced — strongest, longest spans, toughest against raids) and
**Glass** (crystal panes and skylights — fragile, short spans). Shapes: floors, walls, half walls, windows,
doors and gates, ramps and stairs, shallow and steep roofs, beams (span an edge at wall height; floors rest on
them) and poles. Furniture adds chairs, rugs, specimen and armour stands, lamps and biome banners —
each new kind is its own comfort group. Defences: spike barricades, stake walls and the **Bolt Turret**, which
shoots creatures within 25 m from a magazine you load with bolts. The Crystal Forge gains levels from a Void
Anvil and a Crystal Lens.

## Automation

- **Ore Drill**: build it beside a boulder or a vein (tier 2 at most): on power (3 kW) it fills its hopper with one
  ore every 30 s, up to 30. It's loud, so swarms will notice.
- **Hauler Drone Pad**: within 60 m its drone empties drill hoppers, machine outputs and fabricator queues into
  the nearest Storage Crate with room, and feeds smelters, kilns and furnaces from crates.
- **Production queues**: a built Fabricator's Queue tab makes materials (bars, bolts, medkits, fuel cells…) one
  every 8 s from the crates within 20 m, even while you're away.

## Shuttle, station and the way home

- **The shuttle** lies wrecked beside the pod. Research Shuttle Repair and bring ironite, duralloy and stannite
  ingots to fix it. Then it flies to any tagged **Landing Beacon** (1 fuel cell) or up to the **orbital
  station** (2). From a beacon, E calls it home.
- **The station**: the orbital trader, a research uplink (research there, and upload data chips at 6 data
  each), a docking port back down, and the dead **jump drive**. Research Jump Drive Theory and bring void
  crystal, argentite, ironite and the Hive Queen's core to restart it — then choose: jump home, or stay.

## Power and habitats

- **Power**: Solar Panels (up to 4 kW, by daylight), Biomass Burners (5 kW while fed, day or night) and
  Battery Banks (1200 kJ). Power pieces within 4 m of each other share a network; a **Power Pylon** links
  everything within 15 m. Machines, lamps, heaters, turrets, teleport pads and O2 generators draw power;
  when it runs short, life support stays on and industry goes dark first. E on any power piece shows its
  network.
- **Habitats**: floor plates, walls (windows count), a roof and an **Airlock** make a sealed room. A powered
  O2 Generator inside pressurises it: free air, warmth, and **Morale** after 20 s (stamina regen and learning
  +50 %, longer with powered comfort pieces in the room). Ordinary doors vent the room while open; airlocks
  don't. E on the generator tells you why a room leaks. Outdoors a running generator gives an 8 m bubble.
- **Sleeping** needs a Bunk inside a pressurised habitat.

## Economy, meals and stims

- **Meals**: one at a time. A meal raises max health and stamina and adds regen while it digests; the late
  ones last about twenty minutes. You can eat the next once less than a quarter of the last is left. Every
  biome has a health, a stamina and a balanced dish, each tier better than the last. A stove cooks the simple
  ones; a **Cooking Pot** next to it (stove level 2) the hearty ones. Eat at a table inside a pressurised
  habitat and Morale lifts at once.
- **Suit stims**, made at a fabricator (research Stims and Cooking): Vigor Stim (stamina regen), Frost Ward
  Gel (no cold), Antitox Gel, Burden Stim (+150 carry). One minute between two of a kind. Healing is the
  medkit's job.
- **Farming**: Grow Plots take glowberries, sunroot, spore seeds, violet beans, tubers, bog rice, frostcap and
  ember peppers (each found in its biome). Crops grow only in daylight; only frostcap survives the Frost Peaks.
- **Metals**: a **Kiln** chars sporewood into carbon; argentite ore melts only in a carbon-fed **Blast Furnace**.
- **Trader**: a salvager ship parks in the Spore Forest, and the orbital station has a trader with fuel cells,
  crystal and argentite too. Both buy relics and void pearls for data chips (found in ruins and dungeons) and
  sell seeds, supplies and the Grav Coil that makes a Cargo Belt (+150 carry).

## Dungeons

Each biome past the plains hides dungeon entrances. Inside: a seeded maze of rooms, guards, traps, chests, and
a miniboss in the deepest room whose specimen makes one signature weapon.

| Dungeon | Where | Trap | Miniboss → specimen → weapon |
|---|---|---|---|
| Overgrown Wreck | Spore Forest | spore vents | Spore Warden → Warden Heart → Mycelial Maul |
| Relay Vault (Spore Key) | Acid Marsh | acid pools | Drowned Sentinel → Sentinel Core → Sentinel Harpoon |
| Buried Habitat | Frost Peaks | ice spikes (rings) | Ice Matriarch → Matriarch Fang → Fang Blade |
| Hive Tunnel | Shard Wastes | spore vents | Hive Tyrant → Tyrant Carapace → Tyrant Aegis |

Chests and minibosses stay looted and dead; ordinary guards come back after a reload.

## Systems

- **Oxygen**: drains outside the pod's bubble, a running generator's bubble or a pressurised habitat; O2 tanks
  (three tiers) and canisters extend it.
- **Gear**: weapons by damage type (slash, blunt, pierce, plasma, frost), shields, three armor slots and a
  utility slot (Filter Mask, Thermal Cloak, Resonator). Gear wears out; repair it free at its station.
  Blades, clubs, spears, picks, crossbows and each armour piece are **lines**: you craft the first and then
  **refit** it in place to the next tier (Upgrade tab), paying that tier's materials once you've researched
  it. Gear outside a line (energy weapons, shields, unique weapons) upgrades to ★4 with a higher-level station.
- **Combat**: creatures resist or fear damage types, carry up to two stars, and stagger; parries and heavy
  hits stagger them for double damage. Stamina regen pauses briefly after every spend.
- **Skills**: weapon handling only — blades, clubs, spears, ranged, blocking, knives, polearms, axes, fists and sneak. They rise with
  use, learn faster with Morale, and are never lost.
- **Stations**: the Fabricator gains levels from nearby Tool Rack, Power Coupler and Precision Lathe.
  The Smelter turns ore into ingots on power; the Blast Furnace also needs carbon flux; the Stove cooks meat (and burns it if you
  forget) and makes meals; the Crystal Forge works void crystal.
- **Food**: three slots; each raises max health/stamina and adds regen while it digests.
- **Building**: build within 20 m of a fabricator. Support flows from the ground: the ghost shows it, and
  pieces that lose support collapse. A Bunk sets your respawn. Storage Crates, Grow Plots, Teleport Pads
  (anything goes through; each jump draws 60 kJ per 25 kg carried from the pad's batteries), Spike
  Barricades and the **Rover** (drive it with E: fast, hovers over acid, headlights at night, takes slopes but
  not cliffs; Shift+E opens its 4-kind cargo hold).
- **World**: Signal Relays reveal lairs; ruins and camps hold crates; dungeon entrances lead underground;
  spore nests breed sporelings.
  Weather per biome (dust, spore haze, acid rain, blizzard, shard storm). Cold, freezing, wet, poison and
  encumbrance are shown as statuses. Drifters can be tamed with glowberries; fed pairs breed.
- **Death**: what you wear and hold stays on you; everything else drops in a cache where you fell. A
  recovery drone flies it home (beside your bunk, or the pod) at 6 m/s; meet it on the way if you like.
  Caches in dungeons wait for you. You respawn at your bunk.
- **Space events** (one about every other day from day 3; ORRA forecasts each a day ahead, and the status
  line shows today's):
  - **Meteor shower** (morning): meteors burn whatever they hit; their meteorites hold ferrite and stannite
    for any pick, a way to early Duralloy.
  - **Solar flare** (noon): radiation outdoors; shelter underground or in a pressurised habitat with a powered
    Radiation Shield.
  - **Ion storm** (afternoon): everything but life support goes dark — machines, lamps, turrets, teleport
    pads, the jetpack, grapple and visor.
  - **Hunters' night**: lumen hunters come for you; their glands are worth 40 data at the Lab.
  - **Swarm** (night): homes in on your loudest base — smelters, furnaces, burners and generators make noise —
    if it is loud enough and you're within 150 m. Quiet bases are left alone.
- **Terrain**: the Terraformer digs (yields regolith), raises, levels and paves the ground. Creatures can't
  climb the steep walls you dig or raise, so a moat about 2 m deep keeps raids out.
- ORRA, the ship's AI (Orbital Recovery & Repair Assistant), logs one-time tips as you meet new things.
- **Sky**: a ringed gas giant hangs in the north-west, two moons cross the sky, the big one eclipses the sun
  every fifth day at noon, and auroras ripple over the cold north at night. Ground cover glows after dark.

Progress autosaves to localStorage, in three world slots; a new world can take a seed (a number or any word).
Music is generative and changes with where you are, night, events and Apex fights; it has its own volume, and the
interface can be scaled in Settings. Knives, the Splitter and Shock Knuckles were retired in 4.6; saves carrying
them get a blade or a mace instead. Saves from before 4.1 land on a new world: your character, gear, inventory and
skills come along, and the old base's materials wait in a salvage crate beside the pod.

## Code layout

`src/sim/` is pure, unit-tested game logic (terrain and biomes, items, gear, recipes, stations, skills,
statuses, combat, creatures, nodes, POIs, building and support, bosses, food, death caches, fog-of-war,
settings, save validation and migration). `src/game/` is the Three.js world, base, creatures, weather,
synthesized audio and the game loop (`game.ts`, `interact.ts`, `building.ts`); `src/ui/` is the DOM HUD,
panels and map. The look is described in `docs/art-direction.md`: PBR materials lit by a physical sky,
Poly Haven photo textures and photoscans, and animated Quaternius rigs (credits in `public/textures/CREDITS.md`
and `public/models/CREDITS.md`).
