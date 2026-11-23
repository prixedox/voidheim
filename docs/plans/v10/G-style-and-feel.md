# v10 G: Style and combat feel

Part of the [v10 roadmap](../2026-11-23-v10-roadmap.md). Added 2026-11-23 at Martin's request: "change the
menu so it has some unique style, not just plain text; the animation should be more like GTA or Valheim,
not like it is in Paint; more animations and the hit showing, not just some squares out of the stalker".

**Why:** first impressions and moment-to-moment feel. The menus are Godot's default buttons in a centred
column, the same as any prototype. A landed blow throws grey boxes (`Effects.burst`, a `BoxMesh` chip)
and the creature twitches (`_flinch` in `creature.gd`); there is no wound, no spray, no weight. The pilot
has one swing.

**Order:** G1 (hit effects) and G2 (creature reactions) first: they are what Martin saw. Then G3 (UI
style), G4 (pilot moves, partly in the engine), G5 (camera and sound punch).

## G1. Hits that read

**Now:** `Effects.burst` throws 12–16 box chips; `Effects.flash` grows a sphere. The same for rock,
creatures and plates.

**Steps:**
1. Split by what was hit, one function each (no flag parameter):
   - `Effects.wound(parent, at, normal, color)`: creature flesh. A cone spray of stretched droplets along
     the blow (velocity-aligned quads, `particle_flag_align_y`), in the kind's blood colour (crawlers green-
     black ichor, stalkers dark amber, grazers red-brown, bosses per kind), plus a few heavier drops that fall
     and leave small splat decals on the ground (fade over 20 s, pooled like `Tracks`).
   - `Effects.sparks(parent, at, normal)`: armour plates and the guard. Bright additive streaks that bounce,
     a white-orange flash billboard, no chips.
   - `Effects.chips(parent, at, color)`: rock and ore keep chips, but as rough rock shards (a low-poly
     irregular mesh, not a box) with dust.
2. **Hit flash on the body:** the creature's materials flash white for 0.06 s on a hit (a shader
   parameter or `material_overlay`), then tint the wound colour briefly.
3. **Kind blood colour** goes in `Creatures.KINDS` (`blood`), with a test that every kind has one.
4. **Death:** a burst of the kind's colour and a lingering ichor pool decal under the body; the body stays
   for 30 s, then sinks and fades instead of vanishing.
5. Check: `checks/hit_effects.gd` lands a light blow, a heavy blow and a blow on plates, and finds a
   wound emitter, a sparks emitter, and a ground splat respectively. Captures: close-up of each.

## G2. Creatures react with weight

**Now:** `take_hit` sets `_flinch = 1` and a knock-back; the pose code dips by `_flinch²`. Death enters
`State.DEAD`. Wind-ups and strikes are posed procedurally in `creature.gd`.

**Steps:**
1. **Directional flinch:** keep the hit direction (`from`) and recoil the body away from it: the spine
   bends, the head snaps back, the legs on the struck side buckle briefly. Strength by damage share of max
   health; a heavy swing doubles it.
2. **Stagger:** the stunned state (`STAGGER`) gets its own pose: the body sways, legs splay, head lolls, for
   the whole stun, so the opening to punish is visible.
3. **Death:** not a freeze. The body rolls onto its side (or back for crawlers, legs curling in), with a
   short twitch, settling to the ground slope (`slope_lean`).
4. **Strikes with anticipation and follow-through:** the wind-up draws further back, the lunge snaps
   forward faster, and recovery overshoots and settles. Same timings (fairness), better shape. Per kind:
   crawler rears and pounces, stalker coils and slashes in an arc, grazer lowers its head and charges.
5. **Limp when hurt:** below 35% health, the gait drags one leg and slows a little.
6. Test: the recoil direction maths (pure, in `Creatures`). Check: `checks/creature_hits.gd` hits a stalker
   from its left and finds its body leaning right; kills one and finds it lying, not standing.
7. Captures: a mid-flinch frame, a stagger, a dead crawler on its back.

## G3. A house style for the menus and HUD

**Now:** title screen = shader sky plus a centred `VBoxContainer` of default buttons; pause menu = one dark
rounded panel; panels each set their own colours.

**Direction:** the suit's own display. Dark smoked glass, thin orange frontier trim, cut (chamfered)
corners, a condensed technical font, small caps labels, subtle scan lines, and everything sliding in
rather than popping.

**Steps:**
1. **One theme:** `game/ui/suit_theme.gd` builds a `Theme` once (buttons normal, hover, pressed, focus;
   panels; labels; option buttons; line edits; sliders), applied at the root of the menu, the HUD and the
   pause menu. Panels stop setting their own colours.
2. **Font:** an open-licence condensed technical font (e.g. Oxanium or Rajdhani, SIL OFL) in
   `godot/art/fonts/` with its licence file. Title in a heavier weight.
3. **Title screen:**
   - The background is the game itself: a 3D scene behind the menu with the pod on a ridge at dusk, the
     pilot standing by it, dust blowing, the gas giant up, the camera drifting slowly.
   - The menu is a left-side column, not centred: the OUTHOLD wordmark, then items as text with a trim
     bar that slides in on hover, a click sound and a hover tick (`Sfx.ui` after C2, the house audio
     before).
   - Host and Join move to their own page; Settings to its own page; New World opens a page with the three
     Hardship modes as cards (name, one line, what death costs).
   - Fades between pages; the first screen fades in from black.
4. **Pause menu:** same style, darkened blurred game behind.
5. **HUD:** the bars and readouts take the theme's font and trim; the message line slides in; alarms flash
   the trim.
6. Keyboard and pad focus work on every page (focus style visible), Esc goes back a page.
7. Check: `checks/menu.gd` (menu scene) walks every page with the keyboard and finds a focused control on
   each. Captures: title, new world, settings, pause, HUD.

## G4. More pilot moves

The pilot's moves come from the engine's `BodyMesh` (clips in `addons/engine/actor/clips`). Outhold can't
add clips there; requests go to the engine session.

**Outhold side:**
1. A three-step light combo: swing, back-swing, overhead, chained when the next press comes within a window
   after the hit, each with its own damage curve (test in `VoidCombat`).
2. Heavy swing gets its own overhead clip instead of the drawn-back light one.
3. Block holds a guard pose; a parry plays a sharp deflect; a guard break staggers the pilot.
4. Directional hit reactions (B1 does the direction).

**Engine request (to engine session):** clips for tool combos (back-swing, overhead), a guard pose and
deflect, a stagger, and a heavy overhead; `strike(weapon, step)` to choose the combo step. Until they land,
Outhold uses what exists.

## G5. Camera and sound punch

1. A light hit: tiny camera nudge along the blow; a heavy hit: a short FOV kick and a slightly longer
   hit-stop (the hit-stop exists, task 4).
2. Per-material impact sounds: flesh thud, plate clang, rock crack (synth recipes in `VoidSynth`).
3. A kill gets a short low thump and a 0.1 s slow-down.
4. Test: `tests/test_sounds.gd` renders the new sounds. Check: `checks/hitstop.gd` still passes.

## Done when

The captures show sprays, sparks, recoils, stagger and death poses instead of chips and a twitch; the menu
looks like the suit's display with a 3D backdrop; Martin has looked at the captures and agrees.
