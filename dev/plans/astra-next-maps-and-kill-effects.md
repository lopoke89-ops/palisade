# Assignment for Astra: 3D kill effects, then the new look on the other maps

From Big U, 26 December 2026. Desktop Godot game only. Claude is working at the same time on the Yard's boss warnings,
the spotter's laser, the first F6 hitch and the exit crash.

## Read first

1. `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md`. It is not committed yet, so a new
   worktree won't have it: read it at this path. Its baseline is `c00c2d6`; the branch is now at `d54bea8`.
2. `AGENTS.md` and `godot/README.md`.
3. In `dev/plans/astra-yard/`: `START-HERE.md`, `blender-production.md`, `world-atlas.md`, `acceptance.md`.
   Version 4 is still the approved look. Its "B01 only" assignment is finished and is replaced by this one.

## Work in your own copy

Do not edit files in `godot-understrip-integration`. Claude is editing there.

```
git -C C:/Users/lopok/Documents/Palisade/godot-understrip-integration fetch origin
git -C C:/Users/lopok/Documents/Palisade/godot-understrip-integration worktree add C:/Users/lopok/Documents/Palisade/astra-maps -b codex/maps-and-kill-effects origin/codex/graphics-overhaul
```

- The first import of a fresh copy sometimes crashes on the first font. Run the import again.
- For library models, make a second worktree of `model-library-github` on a new branch from `understrip-on-weapons`
  (`2852ba9`). Leave the uncommitted `astra` folders in the existing checkout alone.
- Leave these to Claude: `main.gd`, `yard_camera.gd`, `yard_arms.gd`, `v3_warm.gd`, `v3_actors.gd`, and any new
  boss-warning file. In `v3_fx.gd`, change only `_pieces`, `_split`, `kill_effect` and `_kills`. Claude will stay out of
  those four. If you need something else in a file on this list, write it down for Big U and don't edit it.
- Both of you use one PC. Run one heavy render or timing test at a time, and don't trust timings taken while another
  game window is open.

## Part A: five kill effects as 3D models (do this first)

These have no model and are painted today: `bust`, `plumes`, `jackpot`, `dissolved`, `abducted`.

- **Look:** the painted versions are the reference for what happens and in what order: `US_FX` and the matching cases
  in `godot/scripts/cos_art.gd` (from about line 1464). Same idea, made better. Original models only.
- **Where:** `art/3d/models/kill_effects/<id>.glb` in the library, with editable sources, a catalog entry
  (`fx:<id>`, same fields as `fx:ashbrand`) and a checksum. Bring them in with `godot/tools/sync_art.sh`. That script
  deletes and rebuilds `godot/palisade_art/`, so check the diff shows only your additions and `LIBRARY.txt`.
- **How the game plays them:** `_pieces` splits a model into its connected parts and scales the whole to one tile.
  `_kills` moves the parts for 2.45 seconds and turns the effect to face the first/third person camera. The default
  motion only drifts pieces outward, so each of these needs its own case, as `swish`, `skull` and `bolt` have:
  - `bust`: cards scatter, then flip face down
  - `plumes`: feathers burst and settle
  - `jackpot`: three 7s land, then the coins
  - `dissolved`: melts into a puddle with bubbles
  - `abducted`: saucer, beam, and the body lifted up it
- As soon as a model exists, the game stops painting that effect (`has_kill_model`). Nothing in `main.gd` has to change.
- **Limits:** no hiding a live enemy or an attack windup. `abducted` must fit under the tunnel ceiling (about 1.9 tiles
  high). Keep piece counts near those of existing effects, because every piece is its own mesh.

Show Big U all five in the normal, third person and first person views, in the Yard and the Understrip. **Stop there for
approval.**

## Part B: the new look on the other maps

The new soil, trees, lumber, fort walls and block textures only run on the Yard. The switches are `for_sim` in
`astra_ground.gd` and `astra_trees.gd`, `use_yard_light()` in `view3d.gd`, and `use_blocks`, `Forts` and `timber_active`
in `v3_world.gd`. The Yard's PvP version gets the soil and trees but not the walls or light. The Understrip has its own
version already.

One map at a time, in this order, stopping for approval after each:

1. Riverbend (`river`)
2. Ashfall Quarry (`quarry`)
3. Frostpeak (`frost`, plus the campaign's winter versions of the other maps)
4. City Black Out (`city`)
5. The Yard in PvP
6. The casino, only if Big U asks for it after seeing the others

- Follow each map's row in `world-atlas.md`. Build on what is already placed by `out_dress.gd`, `casino_dress.gd` and
  the city dressing. Don't start over.
- Reuse the Yard's shaders and modules before making new ones. Give each map its own materials. Don't tint the Yard's.
- Don't change the layout, collisions, sight lines, pathfinding, node counts, network data or the 2D game. The build
  grid stays exact and readable.
- PvP maps must stay fair: equal cover and brightness for both sides.
- Any missing file must fall back to today's look, as the Yard does.
- First and third person only work in the solo Yard and Understrip. Don't extend them here.

## Not part of this

- First-person hands and arms, and character bodies. Those wait for Big U's model revamp.
- The browser game, a renderer change, buying assets, or anything on the live server.
- `godot/tests/account_live.gd`. It makes a real account.

## Check each step

- Before and after pictures from the same spot, by day, at dusk and at night, on High and Low.
- Frame time before and after in a busy raid on that map, measured alone on the PC. No new one-frame stalls when
  something first appears. New models need warming up in `v3_warm.gd`: give Claude the list.
- `sim_test`, `client_test` and `warm3d_test` pass, plus the Understrip client test for Part A. Run them with a
  throwaway profile folder so Big U's saves aren't touched. Never run every test script by wildcard.
- The Yard and the Understrip look the same as before Part B, apart from the change you meant to make.

## Rules on finishing

Show the evidence, say what you didn't test, and stop at each approval point. Ask Big U before each commit and before each
push. Never push to `main` or merge into it.
