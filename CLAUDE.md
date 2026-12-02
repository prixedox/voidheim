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
- Screenshots (needs a display, WSLg works): `godot --path godot -- --capture=<shot>` writes
  `godot/captures/<shot>.png`; shots are posed in `godot/game/shots.gd`. Look at them for anything visible.
- Running on the GPU under WSL: Godot's Vulkan finds only llvmpipe (software, very slow, captures time out
  under load). The GPU works through Mesa's D3D12 GL driver with the Compatibility renderer:
  `GALLIUM_DRIVER=d3d12 LD_LIBRARY_PATH=/usr/lib/wsl/lib:$LD_LIBRARY_PATH godot --path godot
  --rendering-method gl_compatibility --rendering-driver opengl3` (no SSAO or other Forward+ effects).
  For the full Forward+ look on the GPU, run the Windows Godot 4.7.2 build on a copy on a Windows disk:
  `rsync -a --delete --exclude captures godot/ /mnt/c/tmp/outhold/`, then
  `/mnt/c/Users/prixe/Desktop/Overrun/Godot_v4.7.2-stable_win64.exe --path 'C:\tmp\outhold' --position 4000,4000
  -- --capture=<shot> --capture-wait=900` (about 20 s a shot; the window opens off-screen; a fast GPU needs the
  longer wait or the camera is still inside the pilot). Take captures one at a time, not in parallel windows.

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
