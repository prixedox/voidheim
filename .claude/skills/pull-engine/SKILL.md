---
name: pull-engine
description: Pull the shared engine (prixedox/my-games-engine) into godot/addons/engine as a squashed git subtree, then verify. Use when the engine session says something is published, or when asked to update the engine.
disable-model-invocation: true
---

1. The engine checkout is `../my-games-engine` beside this repository (clone `https://github.com/prixedox/my-games-engine`
   there if missing). Run `git -C ../my-games-engine fetch origin`.
2. Pick the commit: `origin/addon` (what the engine session has published). Only if the user asks for
   something not yet published, use `git -C ../my-games-engine subtree split --prefix=addons/engine origin/main`
   (deterministic, so later `addon` pulls still merge cleanly) and say so.
3. Run `git update-index -q --refresh`, then
   `git subtree pull --prefix=godot/addons/engine ../my-games-engine <commit> --squash -m "Pull engine: <what is new>"`.
   Name what is new from `git -C ../my-games-engine log --oneline <last pulled>..<commit>`; the last pulled
   split is the `git-subtree-split:` line of the newest "Squashed 'godot/addons/engine/'" commit.
4. Run `/verify`. If it fails, report the failures and leave the pull in place for the user to judge.
