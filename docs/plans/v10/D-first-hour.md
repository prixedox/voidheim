# v10 D: First hour and guidance

Part of the [v10 roadmap](../2026-11-23-v10-roadmap.md).

**Why:** players of Planet Crafter and Space Engineers complain most about poor guidance. Outhold's
fairness pillar 4 says nothing should kill you through a rule the game never showed. The game now has many
rules: air range, cold, breaches, base air, storms, meteors, lightning, moon rules, wear, Trauma.

**Now:**
- `Goals.LIST` (`sim/goals.gd`) walks you through 14 goals with a one-line "how".
- One-time hints live in `game/main.gd` as `_told_*` flags: dodge, heavy swing, cold per body, lightning,
  turn back, plus storm and shower warnings. The flags are not saved, so each hint comes again after a
  load.
- The death flow (`_on_player_died`, about line 3124) says "You fell." plus what happened to the pack. It
  doesn't say what killed you.
- `game/ui/pause_menu.gd` has buttons and the hardship mode, no controls page.

## D1. Audit: which rules hurt before they are told

1. List every way to lose health, air or heat (grep `vitals` changes in `main.gd` and `player.gd`).
2. For each, find where the game first explains it: a goal, a `_told_*` hint, a HUD label, or nothing.
3. Write the table in this file under "Audit".

Expected gaps to confirm: breaches (crack, patch with H), fall damage, gear wear, base air, Trauma, meteors
(the ring), and the air range readout.

## D2. A hint system, once per world

1. Replace the scattered `_told_*` bools with one `save.told: Array[String]` of hint ids, saved with the
   world, so a hint shows once per world, not once per session.
2. A small `Hints` table in `sim/hints.gd`: `id -> text`. `main.gd` calls `tell(id)` where the flag checks
   are today. Pure, testable: `tests/test_hints.gd` checks that `tell` returns the text once and then "".
3. Move the existing hints over without changing their wording.
4. Add one hint for every gap the audit found, each fired at the moment it first matters (the first crack:
   "Suit cracked: air leaks. Hold H to patch.").

**Note:** this replaces working code (the `_told_*` flags). It is a like-for-like move, but per the house
rules Martin should confirm before it is done.

## D3. The first night

1. The first night on a new world (Frontier and Pioneer, not Ironman) starts with a warning at dusk:
   "Night is coming. The suit loses heat outside. Build a heater or stay near the pod."
2. If the player has no heater and no room by dusk, put a goal-like nudge on the HUD until they reach warmth.
3. Check: a new world, run to dusk, the warning shows once.

## D4. Controls and HUD in the pause menu

1. Add a "Controls" button to `pause_menu.gd` that shows a two-column list built from `InputMap` (after C1,
   from the engine table), so it never goes out of date.
2. Add a "Suit display" page: one line per HUD bar and readout (O2 and metres to spare, HEAT/COOL,
   stamina, health, BASE AIR, Trauma), with the same labels as the HUD.
3. Check: opening the page lists every action that has a key.

## D5. Death that teaches

1. Track the last thing that hurt the player: a creature kind, cold, air, fall, meteor, lightning, breach.
   Set it in each damage function (pairs well with B1's `from`).
2. The death message names it and the answer: "Killed by a stalker's strike. Dodge (C) as it winds up, or
   hold for a heavy swing to break its plates." Texts in `sim/hints.gd` next to the others.
3. Test: each cause has a text. Check: `checks/hardship.gd` dies to cold and reads the cold text.

## Done when

The audit table has no "nothing" left, hints survive a save and load, and a new player's first death
tells them how to avoid the next one.

## Audit

Done 2026-11-24 from `game/main.gd`, `game/player/player.gd` and `sim/vitals.gd`. "Told" is the first
time the game explains the rule. Every `_told_*` flag lives only for the session: it is not saved, so a
reloaded world tells it again, and a new world in the same session does not.

| Loss | Where it happens | First told | Gap |
|---|---|---|---|
| Air drains outside | `Vitals.step` (O2_DRAIN) | Oxygen bar, time left beside it, `alarm_air` beeps as it runs low | None for the gauge; nothing says *why* air runs down before the first walk out |
| Suffocation | `Vitals.step` (SUFFOCATION_DPS at 0 air) | Nothing beyond the beeps | Never said that empty air hurts, or where air comes from (pod, base, relay) before it matters |
| Air range (metres to spare) | `main._update_expedition`, HUD "N m spare" | `_told_turn_back` message once below TURN_BACK | The readout appears with no explanation; told only when already short |
| Suit breach | `player._crack` (hard fall, meteor) | `breached` message "Suit breached! … patch it (H)" at the moment | Told after it happens; nothing says Suit Patches exist or how to make one |
| Fall damage | `player._land` (VoidCombat.fall_damage) | "Hard landing (-N)" after the fall | Told only after the damage; the breach threshold is never said |
| Creature blows | `player.receive_hit` | `_told_dodge` on the first wind-up within 12 m | Fine on first fight; a blow from an unseen creature (no wind-up near) comes untold |
| Plated creatures | combat in `main._on_swung` | `_told_heavy` on the first blunted blow | Fine |
| Gear wear | `main._wear` | Message when a tool turns worn | Told only once it already hits softer; wear itself is never mentioned |
| Cold / heat reserve | `Cold.dps` via `Vitals.step` | `_told_cold_on` per body, `Cold.BODY.danger`, when the reserve drops below 80% outside | Fine; told before it hurts |
| Lightning | `player.take_shock` | `_told_lightning` the first time a bolt seeks you | Told in the same moment it lands (BOLT_LEAD seconds); fair |
| Meteors | `player.take_impact` (always cracks) | Alarm and message at every shower start ("glowing ring …") | Fine; the ring is explained before the first rock |
| Machines knocked out by meteors | `main._on_meteor_landed` | Message naming the piece and repair cost | Fine |
| Base air (room air) | `LifeSupport.step`, `room_air` | Message when life support is short of power, with time left | Told only once failing; nothing says rooms need power to stay breathable |
| Trauma (after death) | `Hardship.after_death` | Message on waking ("You wake weakened…") | Told only after the first death; difficulty choice does not mention it |
| Hunger (max health) | `player` (`fed.health`, `fed.regen`) | Meals panel | No loss, only a missing bonus; not a hurt rule |

**After D2–D5 (2026-11-24):** every gap above now has a one-time hint (`sim/hints.gd`, saved per
character in `SaveData.told`), shown before or at the moment the rule first matters: `air` when the air
alarm starts, `air_range` the first time the metres-to-spare readout shows, `breach` at the first crack,
`fall` at the first hard landing, `wear` when a tool is halfway to worn, `base_air` when the first room
has an oxygen generator, `trauma` when health first drops below 30% in a mode with Trauma, and `night` at
the first dusk (D3). Every death names its cause and the answer (D5). D5 also found that running out of
air or heat drained health to 0 without killing the pilot; it now kills. No row is left at "nothing".

Confirmed gaps at the audit, all told only after they hurt: suffocation, air range, breaches and patches, fall
damage, gear wear, base air, Trauma. Meteors are already told in advance and are not a gap.
