# Read this first

**Every agent must read [PROJECT_BIBLE.md](PROJECT_BIBLE.md) before planning, reviewing, editing or testing PALISADE.** This applies to new sessions and delegated tasks. Include the bible path and this requirement in every handoff. Check its baseline against your branch before relying on historical details.

**Work on the Godot build, not the browser game.** This is the owner's instruction for every agent on this project.

- The Godot game is in `godot/`. Put new features, fixes, graphics and sound there.
- Leave the browser game alone unless the owner asks for a browser change: `index.html`, `sw.js`, the audio files in
  the repository root, `dev/src/` and `dev/build.py`.
- If a task doesn't say which build it means, it means Godot.
- `main` serves the live browser game. Don't push to it or merge into it without the owner's OK.

## Where to start

- Start from `codex/graphics-overhaul`, which has the newest Godot work, and push to a new branch of your own.
- On that branch, `godot/README.md` covers setup, running and tests, and `dev/art/astra/README.md` covers the art sources.
- Quick check: `godot --headless --path godot --script res://tests/sim_test.gd` (exit 0 = pass).
- `godot/tests/account_live.gd` makes a real account on the live server. Don't run it as a routine test.

## Open Godot work

- The first and third person views have no vertical aiming or headshots, no building and no multiplayer.

Done: the Yard raid stutter was fixed on 2026-12-25 (`godot/scripts/view3d/v3_warm.gd`). Don't redo it.
