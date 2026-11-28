# v10 E: Story and late game

Part of the [v10 roadmap](../2026-11-23-v10-roadmap.md).

**Why:** Planet Crafter players complain of a thin story; Space Engineers players of an empty game once the
big goal is reached. Outhold has nine Holders' logs (`sim/holder_logs.gd`) and an epilogue when the last
goal is met (`_ending()` in `game/main.gd`). After that, nothing new happens.

## E1. Fix the Holders' logs

Three logs still tell of the summoning that task 29 removed:
- **h02 "The Queen":** "answers when we leave the dead crawlers' husks on the old stones".
- **h05 "The Titan":** "rose out of the dunes when we disturbed the altar".
- **h08 "The Wyrm":** "Vey went to the ice altar alone".

Rewrite each so the boss wakes with the planet, matching the game (queen at Thin Haze, titan at Blue Sky,
wyrm at Ice Thaw), e.g. h02: "The haze came in thicker last week, and something in the canyons woke with
it." Keep the voice and length of the others. Also check `game/altar.gd` and `tools/blender/altar.py`: if the
lairs still use the altar model, the name can stay in code, but no player-facing text may say "altar".

Test: `tests/test_bodies.gd` (or a new one) asserts no log text contains "altar", "husk" or "offering".

## E2. Logs at points of interest

1. Add a second, shorter set of logs: field notes found at probes and beacons (task 22), 2–3 sentences each,
   about 12 across the three worlds. They fill in the gaps between the wreck logs: who Ilse and Vey were,
   why the Holders left, what the machines were for.
2. `Points.loot` gains a log id for probes and beacons, picked by the seed so each world gets its set.
3. Found logs go into the existing log panel (`game/ui/log_panel.gd`), in a second section.
4. Test: every note id is reachable on its world for a few seeds. Check: `checks/points.gd` searches a probe
   and the log panel gains an entry.

## E3. What a finished world offers

Pick **one**. Recommendation first:

1. **Keep it alive (recommended).** After the ending, the planet keeps pushing: failures grow with the size
   of the grid (E4), storms get stronger as the climate settles, and a "days kept alive" counter runs. It
   builds on what exists (task 26 failures, task 28 dangers) and fits the identity: the planet is the enemy.
2. **Three worlds together.** The ending only counts when all three moons are breathable and their supply
   lines run. Long, but mostly reuses logistics.
3. **New game plus.** Start again on Ironman with the Holders' last machines to restart. Needs new content.

*Done when:* Martin picks one, and its own small plan is written under this heading before it is built.

**Picked (2026-11-24): keep it alive.** Plan:

1. **Days kept alive.** `SaveData.kept_since`: the sky time when the last goal was met (-1 before). Once
   it is set, the planet panel shows "Kept alive: day N" and the ending text counts it. Test: the count
   and a save round trip.
2. **Pressure.** `sim/pressure.gd`: `Pressure.of(days)` = 1 + 0.1 per day kept, capped at 2 (pure,
   1 before the ending). It scales the meteor shower chance (`Meteors.shower` takes it, default 1) and
   E4's knockout chances, so the planet pushes harder the longer you hold it. Test: grows, has a ceiling.
3. **Late storms wear machines.** After the ending, each dust storm may knock one solar panel or wind turbine
   offline (batteries were never knockable; chance 0.25 × pressure, capped at 0.6, rolled from the seed per
   storm window). It is
   repaired as a meteor knockout is (E beside it, 1 plate and 2 wire) and announced. Check: a storm
   after the ending with pressure at its cap knocks a panel out and says so.
4. Pillar kept: nothing is destroyed, everything is announced.

Not done: storms getting longer or stronger (every storm caller would need the pressure); the planet
panel counter is enough of a "keep going" signal for now.

## E4. Threats that scale with the base

1. A meteor or a lightning strike knocks out a machine within reach (task 26). Make the chance of a strike
   landing near the base grow with the number of machines, so a big base is a big target.
2. Storms clog solar panels (−70% today). A storm late in the game can also wear out a battery or panel;
   repair as now (E, 1 plate and 2 wire).
3. Keep the pillar: nothing is destroyed, failures only switch things off, and every one is announced.
4. Test: the strike chance grows with machine count and has a ceiling. Check: a large base sees a knockout
   within a shower; a small one mostly doesn't.

**Risk:** this is where "hard" turns into "nagging". Tune it with the hand-play rules from area A.
