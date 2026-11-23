# v10 A: Play it and tune it

Part of the [v10 roadmap](../2026-11-23-v10-roadmap.md).

**Why:** every v9 feature was proven by a script (`checks/*.gd`) and by screenshots. Scripts prove a rule
works; they don't prove it is fun, readable or fair. Nobody has played the game by hand since task 1 or
listened to the task 24 sounds. Everything in this area is done by Martin at the keyboard, with Claude
turning the notes into number changes.

**Output:** `docs/playtest/2026-MM-DD.md`, one file per session, in this shape:

```
## Session: Frontier, new world, seed N, 60 min, keyboard / pad
### Deaths
- 12:40, crawler pack at a cave mouth. Announced? yes (dust, chitter). Felt fair? no: second crawler hit during the dodge recovery.
### Confusing
- Didn't know what BASE AIR meant the first time.
### Boring
- Walking back to the pod after the first death took 3 minutes.
### Numbers to change
- DART_GAP 1.5 -> 2.0 s
```

Each number change is then made in code, with its test updated, and listed in the v9/v10 progress.

## A1. Hand-play the first hour

1. Start a new world on Frontier from the menu (not a `--check`), on the UHD 620 laptop if possible.
2. Play 60 minutes without debug keys. Aim: reach the "factory" goal (`Goals.LIST` #6).
3. Write down every death with the time, what killed it, and two answers: *was it announced* (sight and
   sound) and *did it feel like my fault*. A "no" on either is a bug against the fairness pillars.
4. Note every moment of "what do I do now?", and every wait longer than about 30 s with nothing to decide.
5. Note what looks wrong: clipping, floating feet, pop-in of landmarks and points, lighting at dusk.

*Done when:* the notes file exists and every "not announced" death has a follow-up task.

## A2. Listen to every sound

The list is `VoidSynth.NAMES` in `godot/sim/synth.gd`. To listen without playing:

1. Add a temporary `checks/zz_listen.gd` that plays each name in turn through `Audio` with a 1.5 s gap
   and prints the name. Run it windowed (not headless). Delete the check afterwards.
2. Rate each sound on harshness, loudness next to the others, and whether it can be told apart from the
   rest. The four wind-ups (`windup_crawler`, `windup_stalker`, `windup_boss`, `windup_wyrm`) and the three
   alarms (`alarm_air`, `alarm_breach`, `alarm_cold`) must each be recognisable with eyes closed.
3. Then the mix in play: rain plus storm plus a running factory plus breathing at full effort. The alarms
   must cut through it; if they don't, raise them or duck the ambience bus while an alarm sounds
   (`AudioBuses`).
4. Fix by editing the recipes in `synth.gd`. `tests/test_sounds.gd` must still pass (it renders every
   sound).

*Done when:* every sound is rated in the notes, the bad ones are re-made, and the mix check is written up.

## A3. Tune combat

Numbers to look at, all from the hand-play notes rather than guesses:

| Number | Where | Now |
|---|---|---|
| Dodge cost | `VoidCombat` | 15 stamina, 2 air |
| Dodge length | `VoidCombat.DODGE_SECONDS` | see file |
| Heavy swing hold | `player.gd` | 0.35 s, 1.8× damage, 2.5× stagger, 18 stamina |
| Stalker plates | `Creatures` | flat armour 8–12 |
| Lock-on range | `player.gd` | pick 18 m, let go 26 m |
| Pack dart gap | `Creatures.DART_GAP` | 1.5 s |
| Burrow chance | `Creatures.BURROW_CHANCE` | 35% |
| Wind-up times | `Creatures` per kind | see file |

Rules for changing them:
- A death where the dodge came "too late" while the wind-up was visible means the window is fine; one
  where the wind-up couldn't be seen means the telegraph is the problem, not the timing.
- Change one number at a time and replay the same fight.
- Update the matching test in `tests/` when a test pins the number; never loosen a check to pass.

*Done when:* each changed number is listed with its reason in the notes, and the sweep passes.

## A4. Tune the planet

| Danger | Where | Now | Question |
|---|---|---|---|
| Cold reserve | `Cold` | about 2 min of deepest night | Can you finish a night trip with one heater stop? |
| Dust storms | `Weather` / `Hazards` | 12% of windows, 30 s warning | Do they come often enough to plan around, rarely enough not to nag? |
| Meteors | `Meteors` | 18% of night windows after 40 min | Same |
| Lightning | `Hazards` | one every ~9 s in heavy rain | Is high ground avoided, or is it just noise? |
| Base air | `LifeSupport.ROOM_AIR` | 3 min with no power | Is there time to react when the alarm sounds? |

*Done when:* each row has an answer in the notes and the numbers that failed are changed.

## A5. Check Pioneer and Ironman

1. Pioneer: 20 minutes. Confirm death costs nothing and that a new player can learn without frustration.
2. Ironman: 20 minutes. Confirm the old pack is lost on a second death and the game still says so plainly.
3. If the three modes feel the same in the first hour, widen the gap in `Hardship.MODES`.

## A6. Co-op with two people

30 minutes, host plus one guest, on two machines. Script for the session:
1. Both build near the pod; one pastes a blueprint (`paste` op).
2. Wait for or force a storm and a meteor shower (debug, or play long enough).
3. Fight a pack together, then wake a boss.
4. Note what the guest sees wrong. Known gaps (from B2): the guest's dodge and patch, footprints and rover
   tracks don't show for others.

*Done when:* the notes list every co-op desync or visual gap, each with a task in B or a new one.

## Risks

- Hand-play takes Martin's time; Claude can't do it. If it can't happen soon, A2 (listening) is the part
  worth doing first, because it needs only 10 minutes.
