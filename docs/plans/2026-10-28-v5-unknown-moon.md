# v5 plan: an unknown moon you make your own

Date: 2026-10-28. It builds on `2026-10-28-v5-research.md`, which has the reasons and the sources.

## The idea in one line

You crash on a moon nobody understands. Through what you learn and what you hold, you slowly make it yours.

The idea has two halves. Every phase serves at least one of them.

- **The unknown:** creatures, minerals and ruins start as questions. Progress means understanding them.
- **Holding ground:** powered outposts reclaim the land around them, and you can see it change. Danger
  depends on how far you are from ground you hold, not on rings around the crash site.

## Decisions taken

1. **The core idea:** "an unknown moon you make your own".
2. **World shape:**
   - Reclaimed ground sets how dangerous a place is.
   - Biomes become regions instead of rings, as option (a) in the research.
   - The tidally locked moon is not part of v5.
3. **Co-op:** later, as a separate project after v5. It still needs your sign-off for hosting.
4. **Saves:**
   - Phases 1, 2 and 4 keep saves.
   - Phase 3 lands on a new world, and the character, research and inventory carry over, as in v4.1.

## What stays as it is

These are the sealed habitat and Morale, power, the suit modules, soft death through the recovery drone,
space events with their day-ahead warning, automation, building with structural support, the sky,
companions, and the jump drive ending.

## Phases

### Phase 1: Field journal (v5.0), knowledge as progression, keeps saves — shipped

Deviations:
- Ordinary creatures never had health bars, so "unknown" lives in a new **visor readout**: the creature
  nearest the middle of your view, within 25 m. Unknown: no name and no health. Scanned: name, threat, health.
  Observed: resistances, range, weak point.
- Observing is three scans (one per sweep) or a kill. "Watching it hunt or flee" was left out: it needs AI
  hooks for little gain.
- An unknown attacker shows as "an unknown lifeform" in the death message and the taming prompt.
- Six insights, not eight. Each one maps cleanly to a node; the rest felt forced.
- ORRA's comments are HUD messages ("Observed: …", "Insight: …"), plus one ORRA tip on the first observation.
- Save v7 comes in phase 1, because the research shape changed. The phase 3 world becomes save v8.

The unknown, using the scanner and research systems that already exist.

- [x] **1.1 Knowledge levels (sim).** Each creature kind has a level from 0 to 3.

  | Level | How you reach it | What the game shows |
  |---|---|---|
  | 0, unknown | — | "Unknown lifeform" with no health bar and no threat level |
  | 1, scanned | First scan | Name, health bar, threat level |
  | 2, observed | Scan it 3 times, or watch it hunt or flee | Resistances, when it is active, and its weak spot |
  | 3, studied | Analyse a specimen at the Lab | A research hint and the full journal entry |

  - Level 2 adds +20 % damage on that kind's weak point (hits from behind, or during its stagger
    window). This makes knowing something into a skill of its own.
  - `Research.scanned` becomes `knowledge: Record<string, 0 | 1 | 2 | 3>`. Old saves read every kind they
    scanned as level 1.
  - Minerals and points of interest get only levels 0 and 1. An unscanned vein reads "Unknown mineral".
  - Tests: level-ups, the save migration, and that the bonus applies only at level 2 or higher.
- [x] **1.2 Telegraphs stay readable at level 0.**
  - An unknown creature still shows its windups and attack rings.
  - The unknown hides *information*, not *fairness*. The research shows that readable danger is what keeps
    players playing.
- [x] **1.3 Field journal UI.**
  - The bestiary panel becomes a journal: silhouettes for unknown kinds, and entries that fill in as you
    learn.
  - ORRA comments on each new entry in a line or two. ORRA is relatedness for a solo player, so give it
    a voice.
- [x] **1.4 Insights in research.** A tech node can ask for an **insight**, a thing you understood, as well as
  data. For example:
  - *Filter Mask* needs a spore creature observed (level 2).
  - *Radiation Shielding* needs one solar flare survived.
  - *Thermal Suit* needs one night spent in the Frost Peaks.
  - *Crystal Forge* needs a void crystal node studied.

  There are about 8 insights in all. Each is shown in the tech tree as a question ("What protects against
  the flares?"), not as a checklist. Tests: every insight can be reached, and the tech tree stays free of
  loops.

Size: about 3 days.

### Phase 2: The Signal (v5.1), relays and dungeons tell one story, keeps saves — shipped

Deviations:
- The lore went in as a draft for your review: 14 logs in `src/sim/signal.ts`, which is the only file to edit
  to change the story. Main characters: Commander Ilse Varga, Dr. Ren Ota, and their ship, the *Long Hold*.
- Each Signal Relay plays one log (two per Apex). Each kind of dungeon has one log in its reward room. That
  makes 14 in all.
- Dungeons changed their names and intro texts (Overgrown Wreck, Relay Vault, Buried Habitat), not their
  models or props. Loot stays as it was; data chips were already in it.
- The ending panel and the victory screen count the logs. If you've found "The vote", the ending panel
  also notes how the Holders split.
- Logs are kept with research, so they come along when phase 3 moves you to a new world.

The unknown, applied to the world itself.

- [x] **2.1 Who was here before.** Write the story first: about 15 fragments, each a page or less.
  - The working idea: an earlier expedition, *the Holders*, tried the same thing and failed.
  - The relays are their network, and the moon "answers" because it remembers them.
  - The jump drive ending's choice (go home, or stay) means more once you know how they ended.
  - The lore needs your sign-off before the fragments go in.
- [x] **2.2 Relays give fragments.** Reading a relay still reveals an Apex. It also plays a fragment through
  ORRA and stores it in the journal. The ending screen notes how many fragments you found.
- [x] **2.3 Dungeons become their sites.**
  - The crypt becomes a *Holder wreck*.
  - The drowned vault becomes a *flooded relay vault*.
  - The ice cave becomes a *buried habitat*.
  - The hive stays alien.
  - Layouts and guards keep their code in `sim/dungeon.ts`. Their names, props and loot change, and the
    loot now includes fragments and data chips as well as metal.
- [x] **2.4 Tests:** every fragment can be found on a few seeds, and no fragment is required for the ending.

Size: about 2 days, plus the writing.

### Phase 3: Hold the ground (v5.2), reclamation and regions, new world (save v8) — shipped

Deviations:
- Held ground comes from each Reclaimer's radius, not from a stored per-cell grid. It needs no extra save
  data. A destroyed Reclaimer loses its ground at once; an unpowered one shrinks by 12 m a day.
- A fixed growth of 24 m a day up to 60 m, not 40 to 80 m by power share: a consumer is either powered or not.
- Fog doesn't thin. Held ground shows as a green tint on the terrain, calm green ground cover, and no
  crystal shards.
- No Reclaimer slot on landing beacons. A Reclaimer works anywhere on a network with a pressurised habitat,
  so an outpost needs a small sealed room, a generator and power.
- Wildness is measured from the edge of held ground, including the pod's 30 m patch. It sets star chances,
  and spawn caps from half at the edge to full at 220 m out.
- Regions are a Voronoi split over a jittered 105 m grid. Sites within 125 m of the crash are plains.
- Apex dens now sit at least 90 m from the pod, which fixes the Brood Mother waiting at the crash site.
- As in v4.1, companions, pins and the explored map stay behind on landing.

Holding ground, the visible progress bar. This is the biggest phase.

- [x] **3.1 Reclamation grid (sim).**
  - A grid of 8 m cells, like the fog-of-war grid `explore.ts`. Each cell holds a level from 0 to 1.
  - A new piece, the **Reclaimer**:
    - It draws 3 kW and must be on a network with a pressurised habitat.
    - It grows the reclaimed area around it each day, up to a radius set by how much of its power it gets
      (40 m to 80 m).
    - Without power, its cells slowly fall back.
  - Pure functions with tests: growth, the cap, decay, and overlapping reclaimers.
- [x] **3.2 What held ground does.**
  - **No wild spawns.** `Enemies.spawn` already skips breathable spots; it also skips held cells.
  - **Outdoor O2 drains at half the rate** on held ground. The helmet stays on, so air still matters.
  - **It looks different:** ground cover turns into calmer, greener alien flora (`grass.ts`), fog thins and
    hostile flora dies back.
  - **The map** shows held ground as a tint, and a stat counts what share of the moon you hold.
- [x] **3.3 Pushing out costs safety.** A Reclaimer adds noise, so it counts toward swarms. Swarms aim at the
  edge of held ground, and a destroyed or unpowered Reclaimer loses ground. Expanding becomes a choice.
- [x] **3.4 Biomes become regions, not rings.**
  - `biomeAt` changes from a warped radius to seeded regions (Voronoi cells).
  - The crash site is always on the Drift Plains. Harder biomes still *tend* to lie further out, but they
    lie in different directions, and the borders between them don't run in circles.
  - Each biome still gives its own resources.
  - Tests: every biome exists on every seed in the test set, and the start is plains.
- [x] **3.5 Danger comes from wildness.**
  - **Wildness** = distance to the nearest held cell, measured outward from the crash pod.
  - It sets star levels (`rollStars`) and spawn caps. A biome sets *which* creatures appear; wildness sets
    *how dangerous* they are.
  - An outpost deep in the wastes makes a safe pocket there.
- [x] **3.6 Outposts.** Landing beacons gain a Reclaimer slot, so a shuttle landing site can become a held
  island. Haulers and pylons already work per site.
- [x] **3.7 Save v8.** Land on a new world. The character, research, knowledge, journal and inventory carry over.
  The old base comes back as one salvage crate, as in v4.1.

Size: about a week.

### Phase 4: Fewer Valheim loops (v5.3), keeps saves (save v9) — shipped

Deviations:
- Weapons and armour became **gear lines**, refitted in place: blade (duralloy, ironite, argentite, void),
  club, spear, pick, crossbow, and one line for each armour slot. A refit keeps the item's uid, pays the
  next tier's recipe and needs its research and station. Only a line's first item is crafted.
- Armour stays as worn armour in three slots, each one a line, instead of turning into a suit-plating
  module. That keeps set bonuses and the equipment UI as they are; the effect for players is the same:
  one helm, one chest piece and one pair of legs that you improve.
- Gear outside a line (energy weapons, shields, unique weapons such as the Fang Blade and Mycelial Maul)
  keeps its quality upgrades to ★4.
- Line gear in old saves comes back at quality 1; the extra quality isn't refunded.
- Meals hit twice as hard and last twice as long, so one meal still adds up to about two of the old three.
- Stims carry the tonic item ids under new names. Healing and Greater Healing tonics come back as medkits
  (one and two each); brew bases come back as the three stims they would have made.
- Fermenters are dismantled on load; their cost and contents go to your inventory.

Make the existing systems serve the core idea, and cut the grind that's left.

- [x] **4.1 One weapon per type, upgraded by research.**
  - Today there are 52 gear recipes, many of them the same weapon in another metal (duralloy, ironite,
    argentite, void).
  - Each type keeps one item (blade, mace, lance, spear, crossbow, the energy weapons, shield), with
    upgrade levels 1 to 4.
  - Each level needs a tech node and materials from the matching biome. Materials still matter by tier,
    but you don't craft a new sword for every biome.
  - Armour sets become **suit plating**, a suit module with tiers (hide, then duralloy, then ironite, then
    argentite, then crystal). Set bonuses move to the plating tier.
  - Save: each retired item turns into the type that replaces it, at the matching level. Tests cover the
    mapping.
- [x] **4.2 Meals replace food and tonics.**
  - There's one active meal, not three food slots, and it lasts about 20 minutes.
  - Meals are cooked at the stove. Eating at a table inside a pressurised habitat also starts Morale, which
    makes the refuge stronger.
  - Tonics: the healing ones become medkits at the fabricator. Antitox and frost ward become suit
    consumables. The fermenter goes, and existing fermenters are refunded.
  - Tests: meal stacking rules, save migration of food and tonics in inventories.
- [x] **4.3 Recheck the progression tests** (`progression.test.ts`, `economy.test.ts`): every biome's
  resources are still needed by its tier, and nothing is left without a use.

Size: about 4 days.

## Later, not in v5

- **Co-op**, as its own project with its own plan. The simulation is already pure, which helps.
- **The tidally locked moon**, if the regions from phase 3 still feel like rings.
- Carried over from v4.7: colour-blind palettes, several characters per world, and a performance pass toward
  60 fps on the UHD 620.

## Order

1. Phase 1 first. It's the cheapest, keeps saves, and changes how the first hour feels right away.
2. Phase 2 next, once the lore is signed off. It can run alongside phase 1's journal UI.
3. Phase 3 is the core change and the only new world.
4. Phase 4 last. It's cleanup, and it's easier once regions and reclamation set the new pacing.

Each phase ships on its own branch and merges as a version, as in v4.
