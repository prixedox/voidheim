# Outhold

The game is the Godot 4.7 project in `godot/` (GDScript). The root `README.md`, `src/` and `npm` scripts
are the old web version (Voidheim, v1–v7); leave them alone. Current work is on branch `v11-big-game`,
planned in `docs/plans/2026-11-28-v11-big-game.md`: each task appends a **Progress** line there when done.

## Setup and verify

- New machine or cloud VM: `tools/setup.sh` (Godot 4.7.2; `--blender` adds Blender 5.3 for `tools/blender/`).
- `godot/tools/verify.sh` runs import, unit tests, every play-check (in parallel) and co-op; modes
  `tests`, `checks [name…]`, `coop`. About 4 minutes in full; `tests` is about one.
- A new `class_name` file resolves only after `godot --headless --import` (verify does it first).
- One play-check: `godot --headless --path godot -- --check=<name>` runs `godot/checks/<name>.gd`.
- Screenshots: `godot/tools/capture.sh <shot>[,<shot>…] [--capture-body=<body>]` writes
  `godot/captures/<shot>.png` (shots are posed in `godot/game/shots.gd`; look at them for anything visible).
  It runs Godot on a virtual display (`xvfb-run`, software Vulkan with the full Forward+ look, about two
  minutes a shot) with `--fixed-fps 60`, so slow frames still cover the game time the shots wait for, and
  one run at a time on the machine. Never open a Godot window on the desktop, not even off-screen.
- The GPU under WSL works through Mesa's D3D12 GL driver with the Compatibility renderer (no SSAO or other
  Forward+ effects): `GALLIUM_DRIVER=d3d12 LD_LIBRARY_PATH=/usr/lib/wsl/lib:$LD_LIBRARY_PATH godot --path
  godot --rendering-method gl_compatibility --rendering-driver opengl3`. That opens a window: only when asked.

## Rules

- A task is done when it has: data in `godot/sim/` with a unit test in `godot/tests/`, a play-check in
  `godot/checks/` that fails with the feature switched off, captures looked at, `verify.sh` passing, and one
  commit with its Progress line.
- New content goes into the existing tables (`Items.DEFS`, `Recipes.DEFS`, `Factory`, `VoidBuild.PIECES`,
  `Creatures.DEFS`, `SolarSystem.BODIES`, `Terraform`). `tests/test_economy.gd` must keep passing.
- Saves stay compatible: new `SaveData` fields default when missing (`tests/test_save_compat.gd`).
- Co-op: anything that changes the shared world is an op (`do_op` in `game/main.gd`; validated and applied
  in `game/world_ops.gd` on every copy); a pilot's moves go through `VoidPlayer._moved` and `Net.MOVES`.
- Never edit `godot/addons/engine`: it is the shared engine (`prixedox/my-games-engine`), pulled with
  `/pull-engine`. Engine features and animation clips are asked of the engine session.
- Models are built by scripts in `tools/blender/*.py` into `godot/art/*.glb`; never hand-edit a glb.
- Kill only your own processes: other sessions run the same checks.

## Working in parallel

Start each session in its own worktree (`claude -w <task>`; `.worktreeinclude` copies the import cache),
so sessions never share an index or see each other's half-written code. Message peer sessions (the engine, Hradov '91, Come Up) with `SendMessage`
instead of pasted prompts; `ListAgents` shows who is up. Skills: `/verify`, `/pull-engine`, `/next-task`.
