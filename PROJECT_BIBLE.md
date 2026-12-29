# PALISADE | Project bible

**For Big U and anyone working on PALISADE** · Edition 1 · Compiled 27 December 2026 (UTC) · Updated 26 December, US Central evening · Local evidence through `fb7977f`

[Start here](#start-here) · [Game](#game) · [Timeline](#timeline) · [Decisions and ideas](#decisions-and-ideas) · [Design guide](#design-guide) · [Code map](#code-map) · [Fix history](#fix-history) · [Verification](#verification) · [Handoff](#handoff) · [Source library](#source-library) · [Commit ledger](#commit-ledger)

## Start here

**Big U’s standing instruction, 26 December 2026.** Update this shared bible before every stop, including approval pauses, blockers and handoffs. Read it before planning, reviewing, editing or testing PALISADE. Include the path `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` and both requirements in every handoff. Follow the [handoff format](#handoff) below even when changes live in a separate worktree. If nothing changed, add a brief status note to the current entry.

**Astra status.** Big U authorized publication and merging for phone playtesting. [PALISADE v0.12.8](https://lopoke89-ops.github.io/palisade/) is live with Option B combat and building. Desktop cross-play includes the five finishers, Riverbend, Quarry, Frostpeak and City in merge `cb509f9`. The model library is on main at `e4150ce`. Big U approved mobile Stage 4 and the HUD transparency slider in `astra-mobile`. [Review captures](../mobile-ui/stage4-review.html). Stages 5 and 6 are approved too. Stages 4 to 6 are pushed as `95ad07f` on `codex/mobile-hud-concepts`, not merged. The live game still has Stage 3. Stage 7 is on hold. Claude has mobile and desktop Test 6. [Stage 6 review](../mobile-ui/stage6-review.html).

**Performance slot (one heavy render or benchmark at a time).** FREE. Claude finished the Test 6 build at 21:30 Central on 27 December 2026. Before that, Astra completed City Black Out and the control renders at 06:04 Central on 27 December 2026.

**Default to Godot.** Read [AGENTS.md](AGENTS.md) and the owner's current request. The desktop baseline is `codex/graphics-overhaul` at `4f06336` (27 December, pushed), and web `main` is `5eb7b61` (v0.12.8). Earlier baselines follow. This edition was first compiled at `c00c2d6`. Both `d54bea8` and `fb7977f` were pushed to GitHub on 26 December. The local tracking ref for `origin/main` was `dd03251`. They share a recent instruction, but their game trees differ widely. Main serves the browser game. Keep browser inputs, generated website, worker and root audio untouched unless asked for web work. Get the owner's approval before merging or pushing to main.

1. Locate the checkout containing this book and [godot/project.godot](godot/project.godot). Run the checks below. Use a task branch from the designated desktop base for development. Preserve pending changes, including unfamiliar imports and UID files. Never assume a sibling folder or the newest EXE is current.
2. State the player-visible outcome, affected modes, what must stay identical and the smallest test that could disprove the change. Read the live code and its tests before following a dated plan.
3. Follow the current request and applicable instructions. Use explicit owner decisions for intent, implementation and tests for behavior, deployment evidence for live claims. If they disagree, record each separately. A work order can describe a finished feature or a discarded design.
4. Keep changes reviewable. A design selection alone grants no permission to buy assets, change renderer, run live writes, publish or deploy. Keep saves, real accounts and private data out of fixtures and reports.

```powershell
git status --short --branch
git worktree list
git log -1 --format="%h %as %s"
git log -5 --oneline -- godot
git diff --stat
git diff --cached --stat
```

**Local orientation.** On the original PC this book lives under `Palisade/godot-understrip-integration/`. The parent is a workspace with multiple Git stores. `palisade/` shares the desktop worktree's Git store but points at an earlier 2D plan. `repo/` and `sahur-open-games/` belong to the older store. `model-library-github/` has separate art history. `Godot Project/`, phone folders, previews, archives and export folders preserve other states. Check each one's provenance before using it. The parent PROJECT_MAP describes October's workspace. Its browser-first workflow is historical.

**Scope of this record.** The earliest surviving Git entry already contains a working game. The timeline reconstructs recorded work, including branches outside the desktop ancestry. It cannot date the first idea, recover unrecorded chats or prove today's remote, service or store state. The ledger preserves original subjects, including outdated promises. Dates in prose group related work by milestone. The ledger uses each commit's local committer date. No version number alone identifies a build.

## Game

PALISADE started as a phone-friendly online defense game. Its recurring question is where to spend the next few seconds. Repair the door, rescue a teammate, collect materials or take the shot? The shared language across modes is readable danger, distinct jobs, visible consequences and an earned way out. This is an editorial summary of the game. The following are concrete contracts to check when changing it.

| Experience | What the player does | What must survive a change |
|---|---|---|
| Stake defense | Gather wood, clay and metal, fortify with walls and doors, repair, upgrade at the Armory, defend through five, ten or endless raids. | Faced tile, ghost, cost, collision and shot rules agree. A breach matters. Boss warning precedes damage. Test the fifth raid and a restart. |
| Squad | Soldier uses burst fire and rockets, Sniper trades cadence for precision and stealth, Grenadier manages a shotgun and reload, Quartermaster sprints and helps revives. Delgado gathers, builds, repairs, fights, revives and follows or defends. | Keep class identity across spawn, down, revive, rejoin and next life. Delgado is an ally. A field medic is a raider. |
| Enemy language | Riflemen pressure, spotters mark, grenadiers flush players out, breachers threaten walls, shields block frontal fire, medics sustain groups, firebrands ignite ground and wood. | Preserve facing, warning, counterplay and recovery. A cosmetic or low effects preset must never hide a live threat. |
| Blitzkrieg Rush | Survive pressure and decide when to extract. | Track each player's evacuation and reward eligibility individually, including teammates left behind. |
| Operation Whiteout | Move between chapters, evacuate and face the Whiteout Gauntlet. | Test the map exit, carryover, left-behind state, combined boss display and final evac as separate transitions. |
| City Black Out | Fight over points of interest in a 64×64 city, spend salvage at held positions, prepare for the final push. | Preserve power, visibility, map arrows, readiness and pathfinding. Stress crowds and moving targets. |
| Base Battle / Free-for-all | Compete by team or individually. | Preserve team identity, mode-specific balance, scoring, respawns and fair information. Never infer PvP tuning from co-op. |
| THE UNDERSTRIP | Descend through seeded tunnels, recover lost salvage, trade, manage Lucky Juice, shared lives, weapons, perks and relics. | Check the whole ten-level run, arena gates, deaths, lift travel, late joins and completion. No regular stake loop, building or passive healing. |
| Locker and progression | Use skills, equip looks, open cases and collect rewards. | Separate run loot, permanent unlocks, account balances and local device settings. Preview, lobby, match and remote players must agree on equipment. |
| The Palisade Falls Casino | Walk to stations for blackjack, Texas Hold'em, roulette, baccarat, craps, slots and Plinko. | Preserve private information, station ownership, stakes, result review, settlement and leaving/rejoining. A replayed animation must never settle twice. |

For controls, modes and port mappings, use the [Godot manual](godot/README.md). Bindings are configurable. The manual's opening Understrip paragraph describes early G2. Later source and tests cover substantially more.

## Timeline

### September 2026 · From phone co-op to a persistent game

- **25 Sep** — Earliest commit `8cc7934` records phone co-op. The phone web readme explains why the game needed a hosted, installable site. A phone stutter fix follows immediately.
- **26 Sep** — Modes, upgrades, Locker, crosshair, touch recovery and connection fixes. Self-hosted dependencies and lazy online startup improve offline play. Base Battle and Free-for-all arrive. v0.7–0.7.3 add bolt-action tuning, chat, backup, iPhone sizing and relay support. v0.8 introduces guest-first accounts, cloud Locker and server-checked rewards.
- **27 Sep** — v0.8.2 onward brings Grenadier, Quartermaster, fifth-raid bosses, wall salvage, Afterglow, public rooms and case drops. Source, tests and backups move into dev. Shards, Delgado, wardrobe lighting, muzzle alignment, animated finishers and party lobbies follow. v0.9.0 expands beyond the Yard with Riverbend, Ashfall Quarry, XL, Ferryman, Foreman and Halloween content.
- **28–29 Sep** — Skill trees, modifiers, controller support, flags and cosmetics. Case animation work removes costly readbacks and blur. v0.9.3.1–.4 cover hardening, presentation and milestone cosmetics. See the [September blueprint](dev/PROJECT_BLUEPRINT_2026-09-29.md) for the design at this point.
- **30 Sep** — v0.9.3.5–.10 refine Class Issue, rejoin continuity, frame caps, touch assistance, settings, milestone credit, skill-point cases, HUD and hat fit. v0.9.4.0 Blitzkrieg Rush decisions define evacuation and rewards. v0.9.5.0 overhauls menus and .1 revisits Sahur headgear and public-room visibility.

### October 2026 · Campaign, city, casino and the desktop fork

- **1–2 Oct** — Special ammunition and compact Armory, Blitz discovery, Frostpeak, winter collection, Operation Whiteout, Delgado commands, Dead End, shield wear, soundtrack replacement and five-case opening. Skipped reels and shoulder markings corrected. v0.9.6.3 targets frame, CPU and network cost.
- **3–4 Oct** — v0.9.6.4 reworks campaign exits and Gauntlet, adds Hybrid Theory. .5 brings Index, weaknesses, boss health and attacks. v0.9.7 adds City Black Out. Beta feedback changes salvage, readiness, zoom, messages, music startup, lighting and map placement. v0.9.8 opens the Tables, then adjusts timing, background animation and Frostpeak stairs. v0.9.9 moves health above heads.
- **5–6 Oct** — Casino map, American roulette, seating, history and result review grow into seven games. **Version trap:** the expanded casino briefly used v0.11.0 before relabeling to v0.10.3 with a Plinko fix. October's later v0.11.0 is the roll.
- **7–11 Oct** — Conversion planning begins. Casino relay work, private state fixes, heads-up play, SLIM's wallet, result sounds and wider desktop panels lead to v0.10.9 (`4c26769`).
- **13–16 Oct** — Revised conversion target and owner platform decisions. The 14 Oct Soldier/Yard slice rapidly expands through enemies, Delgado, maps, classes, campaigns, menus and input. Port work extends to persistence, online and casino systems. The model library adds GLBs, trails, rigs and modular loadouts.
- **17–19 Oct** — Weapon attachment profiles, 3D lobby, actors, world, effects, quality controls, desktop menus and pack checks. v0.11.0 introduces the back roll. v0.11.1 rolls with movement and falls back to straight back when stationary. Check protocol compatibility independently of the version footer.

- **24 Oct** — Stage 9 records playtest results and the [in-game HUD plan](dev/plans/godot-ingame-hud.md), connecting the Windows pack checks to November's HUD implementation.

### November 2026 · Native 3D and THE UNDERSTRIP

- **2–3 Nov** — Desktop HUD stages through H4 and Windows pack verification. Black Out path fields, actor merging, texture arrays, fades, lighting and HUD work reduce repeated effort. The dungeon-crawler brief begins on 3 Nov.
- **4 Nov** — M0 decisions, room kits, mood boards and boss sheets lead into seeded generation, combat, loot, deeper regions, cases, accessibility and browser v0.12.0–.3. Desktop work splits between the 2D plan and 3D integration. G1 checks generator parity, G2 establishes region one, then `534639d` adds full-run, online and reward work. The Visitor art changes. v0.12.4 increases boss health.
- **5–11 Nov** — A local 5 Nov resume report documents the v0.12.5 investigation. The 11 Nov history records browser `c516d26` and Godot `a5e0bc6`. New boss values, Visitor support, weapons, snapshot and menu cleanup fixes. Distinguish report date from commit date.
- **12–13 Nov** — Living World audit, city neon, tunnel caching, co-op and casino set dressing. Environment work expands while maintaining gameplay footprints.
- **17 and 30 Nov** — Browser Xbox controller detection and invalid-session recovery. Verify ancestry before assuming fixes landed in another client.

### December 2026 · Desktop direction

- **3–4 Dec** — Browser Xbox memory and input refinements, followed by release housekeeping.
- **16 Dec** — Version 4 Yard art direction recorded. `96ef5b5` addresses Custodian hall rebuilds and Locker layout. The audit's earlier symptoms are useful reproduction cases.
- **24 Dec** — `828cf5c` brings Yard and tunnel graphics and alternate cameras. `c91968d` releases shared art on shutdown. `b2d4a9b` archives Astra production sources and plans. Inspect current assets before restarting any earlier production ticket.
- **25 Dec** — Godot-first instruction. Recorded positional audio and camera-relative footsteps. `a1aa43c` warms raid resources and `740b631` merges the fix. `c00c2d6` marks the Yard stutter resolved. Separate history includes v0.12.6–.8 audio, hit feedback and raider movement. Those subjects alone do not establish desktop inclusion or public deployment.

- **26 Dec** — Big U playtested the alternate cameras and approved how they play. `d54bea8` fixes what that session reported: kill effects and tracers now show in the F6 views, and a shieldbearer takes up a gun when the shield breaks. `fb7977f` adds boss warnings and the spotter's laser to those views, removes most of the first F6 stall and fixes the crash from Area 67's hum. Details are in [Handoff](#handoff).

### Working copy observed during compilation

Superseded. The uncommitted changes first noted here in `main.gd`, `view3d/v3_actors.gd`, `view3d/v3_fx.gd` and `view3d/v3_warm.gd` were committed as `d54bea8` on 26 December.

## Decisions and ideas

This register distinguishes an owner's choice from an agent's proposal. Follow the linked records for individual answers and exceptions. Later tuning can supersede the original numbers.

| Record | Direction worth preserving | Status and reference |
|---|---|---|
| Platform | Windows first, Steam and/or Epic as targets, keep the browser line, browser ↔ standalone combat cross-play, casino relay scoped to the casino. Preserve identities and history. | Owner answers, 13 Oct, [conversion blueprint](dev/plans/godot-conversion-blueprint.md). Store choice, account linking, minimum spec and distribution clearance need current confirmation before release. |
| Evacuation | Let individual escapes matter. Distinguish reaching an exit, surviving and being left behind. Keep chapter resources available and make the finale a Gauntlet. | [Blitz decisions](dev/plans/blitzkrieg-rush-work-order.md) and [campaign decisions](dev/plans/campaign-evac-and-finale-work-order.md). Check each mode's actual payout separately. |
| Beta feedback | Give players time to prepare. In the Black Out final preparation, all ready or the full 90 seconds, no forced early start. Lobby guests ready separately, changing setup clears readiness. Desktop zoom includes PvP. | [Beta work order](dev/plans/beta-feedback-work-order.md). Preserve the distinction between lobby, raid skip and final push. |
| Combat clarity | Boss weaknesses belong in the Index. Keep issued warnings readable during attack, distinguish boss bars from queued notices and give city navigation its own space. | [Index](dev/plans/index-and-boss-weakness-work-order.md) and [Black Out polish](dev/plans/blackout-polish-work-order.md). |
| Casino | A walkable destination with dealers and an American wheel. Preserve result inspection and rules by game. | [Map decisions](dev/plans/casino-map-and-roulette-work-order.md) and [rules and math](dev/plans/casino-games-v0103-rules-and-math.md). Verify current tables logic before changing odds or settlement. |
| Dungeon run | Open from the start. Two ordinary levels before each regional boss, then the finale. Neon Shrines, Lucky Juice, faster mode-specific roll, second weapon slot, mods, LUCKY BREAK and a 30-item case. | [Understrip D1–D17](dev/plans/understrip-work-order.md) and [M0 packet](dev/plans/understrip/README.md). Depth rewards and boss health changed later. |
| Art | Version 4 sets the target. The playable board determines scale, positions and information. Original editable assets, one reviewable step at a time. | [Owner selections](dev/plans/astra-yard/START-HERE.md). Earlier concepts explain ingredients. A renderer switch remains a separate decision. |
| Active client | Godot is the default for features, fixes, visuals and audio. | [December instruction](AGENTS.md). Check for newer instructions on the assigned branch. |

### Work to do on the desktop build (from Big U's Test 6 playtest)

Big U confirmed these on 27 December 2026. None is started. Big U says when to start and in what order. Screenshots: [test6-feedback](../bench/test6-feedback/) (local only). Causes have not been looked up in the code.

- [ ] **Delgado's hat clips.** His head pokes through the cap above the brim (`delgado-hat.png`).
- [ ] **Understrip tunnel ceilings lack proper textures.** In the F6 views the ceiling is flat, plain panels beside detailed walls (`tunnel-ceiling.png`).
- [ ] **The menus don't match each other.**
  - Tables still looks like the old style: small black box, gold top line, tabs on a second row, its own BACK button.
  - Skills and Settings use a narrower frame than Play, Multiplayer, Locker and Index, so the logo and tabs jump sideways.
  - The left panel is a different width on each of those four pages, so the title and character move, and the character's height on screen changes.
  - Locker case cards differ: the Supply Case price wraps onto four lines, descriptions cut off, and OPEN 5 is bright with 0 cases.
  - Flat pixel art (locker items, profile picture) sits beside the 3D character.

Claude also noticed these. Big U has not confirmed them, so ask before fixing: a strip of skin between the player's headband and the black top, and a stiff headband tail; the gun and arms sinking into the body in the menus; jagged or striped shading on clothes; lists cut off at the bottom of the menus; the Play page saying v0.12.5; Frostpeak's top-right text being hard to read on snow.

### Open questions for future work

- **Reconnect grace.** The older repo store preserves an explicitly unshipped v0.10.10 idea in `400b593d3a` with a 120-second RECONNECTING countdown. Compare current disconnect and rejoin behavior before treating that timing as a requirement.

- **Alternate cameras.** F6 cycles tactical, shoulder and eyes in eligible solo 3D Yard and Understrip play. F7 or Escape leaves the alternate view. Pitch changes the view while aim remains horizontal. The agent note lists vertical aim/headshots, building and multiplayer as missing. Since 26 December these views also show kill effects, tracers, boss warnings, the spotter laser and a SPOTTED tag. The vertical aim, building and multiplayer items are gaps, with no implied implementation order. Before expanding, settle cover, hit rules, build targeting, camera clipping, input capture, remote authority and compatibility. Keep existing tactical play usable.
- **Round boss warnings are drawn too small.** Found 26 December, undecided. In the usual view, `main._disc` and `main._ring` paint a circle of radius r that covers about r / √2 on the ground, roughly 71% of the radius the attack damages. Standing outside the ring can still hurt. Lanes and cones are drawn true. The F6 views draw every shape at its true size. The browser line appears to share the problem and was not checked. Owner: Big U decides whether the usual view's circles grow to match.
- **Art production.** Compare the [atlas](dev/plans/astra-yard/world-atlas.md), [asset register](dev/plans/astra-yard/asset-register.json) and current runtime. Record each asset as proposed, authored, imported, visible in play or accepted. The old B01 assignment and renderer study are historical scopes. Check what already exists before proposing a next ticket.
- **Ship readiness.** Recheck Windows export, real device coverage, cross-play in both host directions, distribution rights, store policies and account continuity against the intended release. Local migration files, old pending notes and a successful historical test cannot certify a live service.
- **Ideas without attribution.** Treat ideas found only in an agent's audit as suggestions. Capture the owner's exact decision, date and scope when known. Do not turn an unresolved question into a requirement or silently revive a superseded answer.

## Design guide

[Approved Yard reference](dev/plans/astra-yard/version-4.png) · [Earlier camera comparison](dev/plans/astra-yard/current.png) · [Production guide](dev/plans/astra-yard/blender-production.md) · [Acceptance criteria](dev/plans/astra-yard/acceptance.md)

**Read the frame in this order — actor, threat, objective, resource, decoration.** At normal play size, point to the local character, the incoming hit, the safe opening and the faced tile. If any requires zooming into the screenshot, reduce competing contrast first.

### World, characters and motion

- **Yard.** Honey light on top planes, terracotta clay, evergreen depth and cool steel. Use short to medium soft shadows. Keep warm surfaces distinct from cool air between trees. Give pines irregular sprays, gaps, bark and a dark understory. Put thin atmosphere near the perimeter. Keep the fight clear.
- **Ground and construction.** Wet compressed wheel tracks, granular edges and broken glints at human scale. Keep the snapped grid continuous and quiet. Give wood, clay and metal distinct silhouettes, bevels and material response, legible before labels. Compare intact, damaged, repaired, depleted and ghost states. Preserve door swing/readability and legal placement feedback.
- **People.** Compact proportions, expressive larger heads, articulated limbs and planted boots. Maintain class silhouette, team shapes, hand-to-weapon fit and muzzle origin through idle, travel, fire, roll, stealth, down and fade. West blue `#6fa8dc`, East red `#e0664a`. Pair hue with shape and labels.
- **Cosmetics.** Check all four Locker angles, lobby pose and gameplay against headgear, skin, weapon, aura, tracer and finisher combinations. Understrip skin boards use still rare/epic, one moving legendary feature and gold aura treatment. Keep built-in headwear exclusions explicit. Effects cannot disguise an enemy windup.
- **Composition.** Use purposeful clusters on solid footprints or beyond play. Leave quiet space between them. Keep bright accents near actual objectives. Let one ambient movement establish a place before adding more. Use separate decorative seeds. Never spend simulation randomness to scatter props.

| Location | Visual vocabulary | Reject the change if… |
|---|---|---|
| Riverbend | Wet bark, sediment bands, repaired bridge planks and cool reflections | Water disguises a safe edge, ford, raft route or flood transition. |
| Ashfall Quarry | Cut basalt, iron stains, amber work light and sharp pit lips | A decal looks like a hole or dust hides a drilling warning. |
| Frostpeak / Whiteout | Blue slate, exposed stair noses, peach ridges, warm beacon | Snow erases a stair, elevation cue, blue attack or evac ring. |
| City Black Out | Local lamp pools, powered signs, dark blocks and distinct objectives | Dressing reveals hidden information, fakes power or obscures an arrow. |
| Flood Tunnels | Wet concrete, Strip remnants, directional light and refuge at shrines | Foreground walls hide the player, or lowering one alters collision. |
| Shelter 7 | Original civil-defence signage, olive and orange, bunks, cream route markings | Dressing resembles a doorway, conceals a gas cycle or masks live water. |
| Area 67 | Containment equipment, specimen tanks and distinct hazard surfaces | Acid, gravity, alarm, drone and psychic cues become interchangeable. |
| Casino | Neon around the floor, restrained felt beneath play, visible seats and dealers | Decorative motion wins over hand, stake, result, timer or exit. |

### Interface, sound and asset pipeline

Use [UiKit](godot/scripts/ui_kit.gd) for menus and [Hud](godot/scripts/hud.gd) for the match. Big Shoulders Stencil Display carries headings and short emphatic labels. IBM Plex Mono carries values, instructions and supporting text. Use existing button, tab, toggle and slider builders. Scale text at its intended size from the 1600×900 desktop reference. Retain focus, disabled, selected and back states. Test long names, a full lobby and remapped prompts.

| Surface | Text | Secondary | Warning | Border | Background |
|---|---|---|---|---|---|
| Lobby shell | `#edf1e9` | `#9eb1b7` | `#efd347` | `#354e59` | RGB 6,15,23 at 84% |
| Match and warm overlays | `#dcd2ba` | `#9a8f7a` | `#e2b436` | `#3a3228` | RGB 27,24,20 at 80% |

Keep phase and kit controls reachable on the right, world labels tied to their subjects, queued banners clear of boss bars and the map, and touch targets separate from aim. Short verbs such as READY UP and SIT should describe the next action. Test text against the brightest moving background.

**Audio.** Use [recorded SFX notes](dev/audio/sfx/README.md) and `pal_audio.gd`. A source to camera-left should sound left after turning or switching perspective. Check near/far attenuation, overlapping volleys, footsteps, limiting, mute and pause/resume. Keep music, UI feedback and spatial events independently testable. Record source, license and redistribution status before introducing an asset.

**Production path.** Follow [Astra sources](dev/art/astra/README.md). Preserve editable Blender source, generator inputs and export settings. Yard ground generation depends on staged timber. Check units, origin, bounds, normals, textures, rig sockets and reimport. Copy only intended outputs to `godot/art/astra/`. Verify the actual runtime adapter draws them. Compare neutral and game lighting, far zoom, crowded play and fallback. GL Compatibility is the checked-in renderer. A concept image cannot define collision or replace a playable scene.

## Code map

Paths are under `godot/scripts/` unless specified. Follow the relevant call from input through simulation to presentation and persistence. Verify the function on the current branch before editing.

| Question | Start with | Boundary to keep |
|---|---|---|
| Who owns the frame? | `main.gd`, `pal_input.gd`, `pal_settings.gd`, `menus.gd`, `menu_pages.gd` | Gate chat, shop, pause and menu input. Restore cursor and camera on exit. |
| What actually happened? | `sim.gd`, `pal.gd`, `pal_maps.gd` | Rules, flow fields, shot tests, class, build, AI and phase state. Rendering consumes state. |
| Which dungeon was built? | `pal_understrip_gen.gd`, `pal_understrip.gd`, `godot/data/understrip/` | Preserve unsigned arithmetic, generator draw order, rotated pieces, markers and reachability. |
| Who runs the encounter? | `sim_understrip.gd`, `us_pitboss.gd`, `us_deep.gd`, `us_loot.gd`, `us_weapons.gd`, `us_trade_ui.gd` | Separate host state, seeded loot, shop actions, warning display and persistent rewards. |
| What travels over the wire? | `pal_net.gd`, `peer_net.gd`, `us_net.gd`, `pal_social.gd` | Distinguish host, guest, snapshot, delta, rejoin and invites. Check old peers and protocol before changing fields. |
| Where is progress? | `pal_profile.gd`, `pal_saves.gd`, `pal_account.gd`, `pal_locker.gd` | Protect local saves and pending claims through offline, expired session and reconnect. Keep display settings device-local. |
| Who owns casino state? | `pal_tables.gd`, `casino_relay.gd`, `casino_ui.gd`, `casino_view.gd` | Trace a request through acknowledgment, settlement, review and seat release. Preserve authoritative balances. |
| Where is it drawn? | `iso_view.gd`, `view3d/view3d.gd`, `v3_*` and `astra_*` under `view3d/`, `godot/shaders/` | Projection, height, culling, front wall cutaways, shadows and quality. Compare 2D fallback. |
| Why did a look change? | `art_library.gd`, `view3d/v3_actors.gd`, `lobby3d.gd`, `wardrobe.gd`, `locker_ui.gd`, `case_open.gd` | Check catalog ID, attachments, preview, merged mesh and transparent copies. |
| Where is the original rule? | [Godot mapping](godot/README.md), [browser guide](dev/README.md), [status history](dev/STATUS.md) | Read browser sources for comparison. For explicitly requested web changes, edit dev inputs and rebuild tracked outputs per the web guide. |

## Fix history

**When a symptom returns, first reproduce it on the assigned build.** Record branch, revision, mode, seed, map size, phase, player count, role, save type, camera, graphics preset, device, actual drawable resolution and the exact first bad frame or event. Compare a good build under the same conditions. Prefer a regression test that fails before the patch. Keep the original evidence.

| Symptom and precedent | What changed | How to investigate a recurrence |
|---|---|---|
| Yard hangs for one frame on a new enemy, boss or fade, `a1aa43c` | [V3Warm](godot/scripts/view3d/v3_warm.gd) prepares models, merged pieces, texture arrays, lit and unlit shader variants and faded copies during loading without consuming sim RNG. | **Resolved 25 Dec.** Compare cold first appearance with repeat. Check new equipment and effect variants, lighting settings and second match. Run warm3d_test, then time a rendered run. Separate load time from combat time. |
| First F6 press, or the first shot, boss or kill in those views, stalls, `fb7977f` | The haze, torch and perspective compile every shader again. V3Warm now draws the F6 views too (`_views`), forces lights into place before each hidden draw and runs on solo Understrip levels. | From a cleared shader cache the first press went from about 56 to 3 ms in the Yard and about 60 to 23–31 ms in the Understrip. Loading is up to about half a second longer in the Yard and about a second in the Understrip. Clear the cache before comparing. warm3d_test checks the views are warmed and the usual camera returns. |
| No kill effects, tracers or boss warnings in first or third person, `d54bea8`, `fb7977f` | Those views hide the 2D canvas the effects are painted on. Kill effects now stand on 3D cards and tracers leave the muzzle. `main._paint_fx` stays the only description of the warnings, and `pen3` sends its shapes to `V3Fx.warn_*`. | Add a new warning through the shared shapes in `main.gd` (`_ring`, `_disc`, `_lane`, `_fan`, `_beam`), never with a bare `cv.draw_*`, or it will be missing in F6. Check day, night and both views. warm3d_test covers a charge lane and the laser. |
| Broken-shield raider holds nothing, or a new one arrives without a shield, `d54bea8` | The break hid the sidearm but kept the shield pose. Pooled bodies also kept the last raider's hidden parts. | Break a shield, kill that raider and bring on another. Check a pose and a held item in each state. |
| Game crashes on closing, or leaving Area 67, `fb7977f` | Area 67's hum is an AudioStreamGenerator. It was freed while the sound thread still read it. `PalAudio.hum_gen` now keeps it, and quitting stops the hum first. | Run all ten levels, free the main scene, wait five frames and quit, many times. Under a debugger: 7 crashes in 45 runs before, none in 66 after. An earlier guess, art held in static variables, did not change the rate. understrip_client_test checks the generator is kept. |
| Custodian hall hitch following shutters, `96ef5b5` | Door-only terrain changes leave the hall intact. Tunnel walls already track the shutters. | Count terrain builds during open/close and a real terrain change. Test mixed changes, new level and return. If spikes remain, time AI, path rebuilds, loads and submission separately. |
| Locker stalls near a full grid, `96ef5b5` | Square thumbnails depend on width. A toggling scrollbar changed width repeatedly. Reserving its gutter stabilized layout. | Test one item below/at/above overflow. Resize, filter, switch categories and open from a dressed lobby. Compare 1280×720, 1920×1061 and actual 1080p. Check layout passes and first draw separately. |
| Preview saves an image then hangs or crashes at exit, `a5e0bc6`, `c91968d` | Detached cached Lobby3D stage and aura canvas needed explicit teardown. Shared Astra resources also received shutdown cleanup. | Run menu_stage_cleanup_test. Cycle lobby → Locker → match → menu → quit. Verify native process exit and renderer warnings. A completed screenshot is insufficient. |
| Valid guest rejected, wrong map or missing kit, `a5e0bc6` | Accept the entire unsigned 32-bit seed range, equip late arrivals and spawn on the dungeon map. | Cover seeds on both sides of 2³¹ and 4294967295, initial join, late join, disconnect and rejoin. Compare host and guest kit, position and stage. |
| Host reads past old walls on a larger floor, `a5e0bc6` | Send a full wall snapshot when dimensions change. | Travel into the larger final level and back through a fresh run. Compare wall lengths, doors and next delta on both peers. |
| Visitor replaced, repeated summon or duplicate credit, `a5e0bc6` | Finale always Visitor. At two-thirds health a protected transition leads to one seeded support boss from eight. Double support HP, damage and speed. No extra pay or boss credit. | Kill support first, then reverse kill order. Check no second summon, cleanup, relic, lift, bars and rejoin during transition. Use understrip_visitor_test. |
| Dungeon geometry diverges across clients | G1 matched browser hashes with unsigned mixing, ordered generation, rotation, backtracking and sealing. | Find the first divergent seed and compare RNG calls, markers and terrain. Check junk permits shots but stops movement. Compare all 1,400 reference hashes before considering a fixture refresh. |
| Crowded city slows or stalls | November work staggered flow fields, moved rebuilds to workers and reduced redundant HUD, lighting and actor work. | Compare identical ticks, path outputs and collisions. Watch stale fields when targets change. Distinguish CPU path cost from GPU fill and submission. |
| Audio pans backward after switching cameras, `44b414b` | Spatial placement follows the active perspective. Recorded footsteps use prepared takes. | Put one source to the side, rotate 180°, switch F6 views, return to tactical and repeat with distance changes. Run sfx_test and listen in stereo. |
| Case intro or Locker drops frames | September browser work removed transform readbacks and costly blur. October work constrained background and preview redraws. | Profile layout reads separately from drawing. Check skip, one and five opens, near-end easing and final awarded IDs. Use [case performance notes](dev/CASE_PERFORMANCE_2026-09-29.md). |
| Plinko freezes then jumps to result, `81b115b` | Polls replaced the view while the same canvas remained. Animation now reads the latest state. | Observe intermediate ball positions across several polls. Test the path as well as final pocket and settlement. |
| Xbox Edge presents touch UI or runs out of memory, `d942fee`, `4bfccd0` | Browser detection broadened beyond a literal Xbox user-agent string. Controller/TV presentation and memory use changed. | Verify on console where possible, ordinary desktop Edge and a real touch device. Keep scope browser-specific. |
| Account session invalid, `03e1297` on browser line | Recovery preserves local saves. | With disposable data compare profile, inventory and queued claims before/after expiry, offline launch and reconnect. Never clear the user's profile as a diagnostic shortcut. |

**Balance reference for v0.12.5.** Pit Boss, Custodian, Gatekeeper and Visitor base HP in order are 2,370 / 8,000 / 25,000 / 50,000. Solo Normal after the 1.25 multiplier gives 2,962.5 / 10,000 / 31,250 / 62,500. Account separately for difficulty, extra players and the Gatekeeper pilot. Check `us_deep.gd` and current tests before tuning. Do not apply multipliers twice.

**Known measurement traps.** The [Astra audit](dev/plans/astra-audit.md) documents a forced “raid 7 of 5”, queued events causing an artificial bright frame, and a requested 1080p window that drew 1061 rows. Use legal progression for balance, drain events normally for visual comparisons, and label synthetic stress cases. A test harness artifact is evidence about the fixture until reproduced in normal play.

## Verification

Use standard Godot 4.7.x. Open [the project](godot/project.godot) and press F5 for an interactive run. Use the repository root for commands. Substitute the installed executable path if needed. Read test setup before running it. Keep user data isolated in a disposable profile for tests that touch saves or settings.

```powershell
godot --version
godot --headless --path godot --script res://tests/sim_test.gd
godot --headless --fixed-fps 60 --path godot --script res://tests/warm3d_test.gd
git diff --check
git diff --cached --check
```

Use the relevant script from [godot/tests](godot/tests/) in the same command pattern, following its header for flags and prerequisites. The two examples above are independent. Check each exit code immediately.

| Change | First checks | Evidence still needed |
|---|---|---|
| Sim, input or HUD | sim_test, client_test | One normal run, one edge state, screenshots and controller navigation where relevant. |
| Dungeon | understrip_gen_test, understrip_sim_test, understrip_loot_test, understrip_deep_test, understrip_visitor_test | Use the affected subset. Check actual warnings, shop/lift transitions and a fresh run. |
| Joining | understrip_join_test, net_test | For network scope, review understrip_connection_test and cross-game drivers separately. Record host direction, transport and rejoin. Local mocks cannot establish internet parity. |
| Locker, menus, saves | menu_stage_cleanup_test, saves_test, client_test | Use wardrobe_shot and lobby3d_shot for visual checks. Preserve existing settings across restart. |
| Audio | sfx_test, music_test | Listen for clipping, repetition, wrong direction and scene transition leaks. |
| Casino | tables_test and relevant UI captures | With isolated fixtures check duplicate requests, hidden cards, leaving a seat, result review and balances. |
| Map or art upgrade | [bench3d.py](dev/bench/README.md) before and after, then its `compare` | GATE PASSED, or a written reason. The fight must read `same`. kit_test when a kit or `V3Kit` changes. |
| 3D | warm3d_test, shot3d and targeted rendered captures | Test cold and warm paths, camera return, menu exit, preset change and fallback. Headless checks cannot prove shader timing. |

**Live boundary.** `godot/tests/account_live.gd` creates a real account. Exclude it from routine checks. Inspect peer, relay, account and cross-client drivers for external dependencies. Never run every script by wildcard. Keep production credentials, account IDs, raw saves and service secrets out of examples. Verify current migration state before any authorized backend work. Preserve backup, rollback and read-only postchecks separately from a client rollout.

**Performance evidence.** Keep simulation ticks, camera, clocks, seed, loadout and weather fixed for paired visuals. Time a separate run without screenshot I/O. Record driver, renderer, hardware, preset, viewport, sample size, p50/p95/p99/max and counts over 33 and 50 ms. The Astra guide proposes 35 warm frames then 150–320 measured for smoke. Its HIGH target is 1080p RTX 3060, a busy six-player boss raid, sustained 60 fps and p95 below 16.7 ms. MEDIUM targets 60 on GTX 1660-class hardware and LOW at least 30 on integrated Compatibility. These are targets. Report unmeasured hardware honestly.

**Release evidence.** Tie the executable and pack to a commit, engine, export preset and hashes. Test from the exported pack, including assets, controls, saves, offline startup, return to menu and clean shutdown. Retain the prior known-good artifact. Distinguish local pass, committed, pushed, merged, deployed and verified on the intended device. A website build and a Windows export have different release paths.

## Handoff

For each material update, add a dated entry above the source library, amend the relevant current-state paragraph and preserve earlier decisions with a supersession note. For fixes, record the failing case and a prevention test. For ideas, preserve the request even if deferred. Link original work orders instead of silently rewriting their history.

```text
Date / branch / base and resulting revision / client / version
Owner request and source
Status (idea, decided, implemented, verified, released, deferred or superseded)
Player-visible result and what stayed unchanged
Decision, alternatives considered and reason
Reproduction, cause, fix and regression coverage
Changed paths, asset provenance and data compatibility
Commands, environment, results and evidence links
Untested cases, known risks and rollback
Next unresolved decision and who owns it
```

**Keeping the ledger current.** Its scope is pinned below. For a new edition, compare each store's `git log --all --format="%H %cs %s"` with the existing IDs. Deduplicate by full hash, retain older rows if refs disappeared, add newly discovered history and update the tip definitions. Recheck all relative links. For a quick handoff between editions use `git log --oneline fb7977f..HEAD` on a descendant desktop branch. Include unpublished changes separately.

### 26 December 2026 · First and third person fixes

```text
Branch: codex/graphics-overhaul, c00c2d6 -> d54bea8 (pushed) -> fb7977f (pushed). Client: Godot desktop. Version unchanged.
Owner request: Big U's playtest of the 25 December build, then "1 and 2" from the to-do list drawn from this book.
Status: implemented and tested. No playtest of either commit reported yet.
```

- **Player-visible result.** Kill effects, tracers, muzzle flashes, boss warnings, the spotter's laser and a SPOTTED tag show in first and third person. Shieldbearers keep a weapon after the break. The crash from Area 67's hum, on closing the game or leaving that level, is fixed. The five Understrip kill effects without models (`bust`, `plumes`, `jackpot`, `dissolved`, `abducted`) now show in every view.
- **Unchanged.** The simulation, saves and network data. For `fb7977f`, paired captures of the usual view matched the previous commit: 30 warning cases in the Yard and three in the Understrip, apart from the cursor, a pause menu and a fading banner.
- **Evidence.** sim_test, client_test, warm3d_test (headless and in a window), understrip_client_test, understrip_deep_test, understrip_visitor_test, understrip_playtest_test, sfx_test, music_test and menu_stage_cleanup_test pass. Windows 10, RTX 3060, Compatibility renderer. The local export `Palisade Graphics Overhaul Test 3` opened and closed cleanly three times. The Test and Test 2 folders are kept for comparison.
- **Untested.** A full boss fight or complete run in the F6 views, other graphics cards, and multiplayer. Warnings were checked in staged scenes.
- **Next.** Big U plays Test 3 and decides on the warning circles in [Open questions](#open-questions-for-future-work).
- **Assigned to Astra on 26 December.** Check its branch for progress. Models for those five kill effects, then the new look on Riverbend, Quarry, Frostpeak, City Black Out and the PvP Yard, one map per approval. Work order: [dev/plans/astra-next-maps-and-kill-effects.md](dev/plans/astra-next-maps-and-kill-effects.md). It uses its own worktree and the branch `codex/maps-and-kill-effects`.

### Astra progress

**26 December 2026 · Godot desktop · [Original work order](dev/plans/astra-next-maps-and-kill-effects.md).** This supersedes the earlier “not started” note. The [game worktree](../astra-maps/) is on `codex/maps-and-kill-effects` at `d54bea8`. The [model library](../astra-models/) is on `codex/astra-finishers` at `2852ba9`. Both sets of changes are uncommitted. The separate desktop commit `fb7977f` is outside the tested Astra base. No merge, push, export or release of these changes. Get Big U’s approval before each commit and each push. After an approved library commit, refresh the game’s `LIBRARY.txt` pin before committing the game.

#### Five 3D finishers · Approved by Big U in chat

Bust scatters seven cards and flips them face down. Showgirl Plumes bursts into feathers and sequins. Jackpot lands three sevens before paying out coins. Dissolved melts into a bubbling pool. Abducted lifts a figure into a saucer. Its measured peak was 1.777 tiles under the 1.9-tile tunnel ceiling.

- **Production.** Original [editable Blender scene](../astra-models/art/3d/source/astra/finishers.blend) and [generator](../astra-models/art/3d/tools/understrip_finishers.py). Five catalogued GLBs match their SHA-256 checksums. [V3Fx](../astra-maps/godot/scripts/view3d/v3_fx.gd) keeps attached details together, animates the authored pivots and fades effects over live raiders. Removing the five models and their catalog entries restores painted fallback.
- **Verification.** [Motion clip](../bench/astra/v4/fx-review/finishers.mp4), [120 comparison pairs](../bench/astra/v4/fx-review/review.html) and [test record](../bench/astra/v4/fx-review/handoff.md). Tactical, third person and first person were captured in the Yard and Flood Tunnels on High and Low. The four requested tests and [finishers_test](../astra-maps/godot/tests/finishers_test.gd) passed.
- **Open for Claude.** The tested `V3Warm.due()` skips the Understrip. First Bust took 36.7 ms versus 16.7 ms on repeat with competing Godot processes. Recheck first use in isolation before drawing a performance conclusion. The warm-up file remained untouched.

#### Riverbend · Implemented locally, awaiting Big U’s review

Standard and XL co-op Riverbend now use mossy soil, low-bank silt and gravel, wet tree trunks, repaired plank bridges, a graduated gauge, a weathered winch and reeds. Shared Astra assets provide lumber, forts and block textures. Foam follows the normal and flooded banks. A dotted line inside the channel came from rounding at shared tile edges. Encoding each tile’s origin with its edge flags fixed it. Campaign and PvP presentations, simulation, resource counts, collisions, saves, networking and 2D remain unchanged.

- **Verification.** [32 comparison pairs](../bench/astra/v4/river-review/review.html) include day, dusk, night, flood, recession and both sides of the Ferryman. The matched Yard and Understrip control frames had zero differing RGB pixels. Simulation, client, warm-up and [river_art_test](../astra-maps/godot/tests/river_art_test.gd) passed. The new test checks shoreline flags, bridge counts, flood overlay reuse, grid visibility, missing-atlas fallback and map transitions. Client shutdown warnings remain in the logs.
- **Performance.** [Final isolated timing results and rollback](../bench/astra/v4/river-review/handoff.md). Godot 4.7.2 Compatibility, RTX 3060, 1600 × 900, 180 measured frames per preset with 28 staged raiders and the Ferryman. High p95 went from 16.754 to 16.736 ms and Low from 16.753 to 16.780 ms. One Low frame reached 33.423 ms. A separate 360-frame Low repeat peaked at 16.903 ms. A six-player 1080p run and other GPUs remain untested.
- **Next decision.** Big U reviews Riverbend. Ashfall Quarry is next only after approval, followed by Frostpeak and winter campaign variants, City Black Out and the PvP Yard, each with its own review. Casino work requires a separate request.

#### 26 December 2026 · Asset sequencing proposal

Big U asked whether building all upgraded assets before integration would be faster. Planning only. Reuse approved modules first, test one representative section in Godot at gameplay zoom, then batch the variants that prove useful. For Quarry, compare a ramp, breakable tile, pit edge and drum together before spending time on detailed machinery. The headframe and hut already have procedural versions in `out_dress.gd`. Keep one review per map. No game changes or new approvals. Riverbend still awaits Big U’s decision.

#### 27 December 2026 · Astra environment library, Phase 1

- **Request and status.** Big U’s “phase 1, go” authorized the reusable library after the sequencing discussion. This supersedes the planning-only status for library creation. The [original map order](dev/plans/astra-next-maps-and-kill-effects.md) still applies. Implemented locally in `astra-models` on `codex/astra-finishers` at `2852ba9`, uncommitted. No client version, map, gameplay or release change.
- **Result.** [Overview](../astra-models/art/3d/environment/overview.png) · [offline catalog](../astra-models/art/3d/environment/index.html) · [Blender source](../astra-models/art/3d/environment/source/Astra_Environment.blend) · [rebuild and reuse notes](../astra-models/art/3d/environment/README.md). Four assets per family across vegetation, rock, snow and ice, industrial, cargo, hardscape, utilities and architecture. Existing Yard trees and timber stay in their original library. Map tags are suggestions. Separate detail levels allow testing before batch placement.
- **Verification.** Blender 5.2.2 reopened 64 editable meshes in eight collections. The isolated [Godot 4.7.2 Compatibility check](../bench/astra/v4/library-review/render.log) loaded all 64 GLBs. Initial simplified footprints varied, so the exporter now aligns bounds and inspect.gd checks both size and position within 4 mm, plus ground contact, hashes, colors, single surfaces and triangles. A continuous swept tube removed pipe seams. Check the elbow and snow highlights on each preview rebuild. LOD 0 totals 16,027 triangles and LOD 1 totals 5,506. The catalog script passed filter, reset and 128 file link checks. Sandbox cache warnings affected Blender OS thumbnails and Godot shader caching. Preview output succeeded.
- **Next decision.** Big U reviews Phase 1 and Riverbend. Phase 2 remains open for a representative in-game section, gameplay zoom, placement and timing checks. No commit or push. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Riverbend approved and Quarry Phase 2 implemented

- **Decision.** Big U confirmed Riverbend was already approved and requested Phase 2 in chat. This supersedes the Riverbend hold above. The [map work order](dev/plans/astra-next-maps-and-kill-effects.md) still governs scope. Local, uncommitted Godot work in `astra-maps` on `codex/maps-and-kill-effects` at `d54bea8` and catalog updates in `astra-models` on `codex/astra-finishers` at `2852ba9`. No version bump, commit, push or release.
- **Player view.** The representative ramp, weak floor, pit, outcrop and drum use common terrain rules across standard and XL Quarry so all instances of a hazard agree. Ordinary night lighting, existing fire positions, grid, simulation, collision, map nodes and 2D remain unchanged. Campaign and PvP retain their old art. Remaining scenery and other maps are outside this prototype.
- **Assets and warm-up for Claude.** The [baker](../astra-maps/dev/art/astra/tools/quarry_bake.gd) packs banded drum, basalt columns, fractured boulder and talus scatter into `godot/art/astra/quarry_kit.res`. Both levels load at map construction. [Quarry kit](../astra-maps/godot/scripts/view3d/astra_quarry.gd) selects simplified geometry at life 0–1, using existing terrain batches and shaders. No new first-raid model loads or edits to Claude’s warm-up file. Missing kit restores original art. See [rebuild notes](../astra-models/art/3d/environment/README.md).
- **Verification.** [20 matched pairs](../bench/astra/v4/quarry-review/review.html) at 1600 × 900, High and Low, standard and XL. Night is authentic. Day and dusk use a temporary fixture override. Yard and Understrip each differed by 360 pixels confined to the cursor. Isolated sim, client, warm3d, river_art and [quarry_art](../astra-maps/godot/tests/quarry_art_test.gd) passed. Client shutdown leak warnings, sandbox certificate and shader cache warnings remain. Git whitespace check passed.
- **Collapse performance.** An early 20.466 ms High collapse rebuilt static props. The renderer now caches them until a rock or drum changes. The new test covers both reuse and invalidation. Godot 4.7.2 Compatibility on RTX 3060, 28 staged raiders and Foreman, 180 measured frames per preset. [Baseline](../bench/astra/v4/quarry-review/before-time.log) High/Low p95 16.763/16.751 ms. [After](../bench/astra/v4/quarry-review/after-time.log) 16.812/19.695 ms with a 35.396 ms Low spike before collapse. [Repeat](../bench/astra/v4/quarry-review/repeat-time.log) 16.790/16.775 ms. [480-frame Low stress run](../bench/astra/v4/quarry-review/stress-time.log) with seven collapses peaked at 16.852 ms. Earlier spike unexplained. Full live raids, XL timings and other GPUs remain unverified.
- **Next decision.** Big U reviews Phase 2 before the full Quarry dressing pass. No Frostpeak work until Quarry approval. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Two-agent sequencing proposal

Big U requested prompts for Claude and Astra. Planning only. Checked the current branch and open handoffs. No game changes, new tests or approvals. Proposed first slot for Claude to verify Understrip finisher first-use timing against the actual prototype, while Astra prepares Quarry art after Big U approves the Phase 2 look. Serialize heavy runs. Big U decides whether to start. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Claude catch-up on Astra's Phase 1 and Phase 2

Read-only check, no game changes. Astra's tracked changes in `astra-maps` still apply cleanly on `fb7977f`/`4fbd3ab`. The saved test logs show passes for sim, client, warm3d, river_art and quarry_art; Claude did not rerun them. Recomputed from the timing logs: High never passed 17 ms; the first Low run had nine frames over 20 ms (peak 35.396), its repeat had one (21.804) and the 480-frame stress run had none. The original map's Low run also had one (24.079). Test 4 (`Palisade Graphics Overhaul Test 4`) holds the kill effects and Riverbend, not Quarry. Nothing committed or pushed. **Next decision:** Big U on the Quarry look, on committing the approved finishers and Riverbend, and on whether to start the two-agent plan. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Claude: finisher warm-up, Quarry review, map benchmark, asset kits

- **Status.** Implemented in `godot-understrip-integration` on `codex/graphics-overhaul` at `4fbd3ab`, uncommitted. Nothing committed, pushed or merged. Astra's worktrees were not touched. Tested in throwaway copies, with and without Astra's work. RTX 3060, 1600 × 900, Godot 4.7.2 Compatibility, vsync off, 2–3 runs a case. Results are in `bench/maps`.
- **Finisher hitch: solved for Understrip and PvP.** Solo was already covered when the finisher is equipped: no hitch from any of the five. The 36.7 ms came from testing without warm-up, and online Understrip and PvP never had any. There the first kill took 33–53 ms and now peaks at 6 ms. [V3Warm](godot/scripts/view3d/v3_warm.gd) now also runs there, about 0.45–0.5 s more loading. A teammate who drops in has their tracer and kill effect prepared one at a time just after arriving (about 35 and 33 ms in the tunnels, up to 61 ms in the Yard) instead of 45–64 ms at their first kill.
- **Two more hitches fixed.** River's first flood compiled its shader mid-raid (24 ms, the original River too). After a restart, the old match's raiders dropped dead in the new one and faded together (about 25 ms, 1.3 s in). That was the unexplained slow frame in Astra's Low runs: it hit whichever preset ran second. It is not a Low, Quarry or River fault.
- **Quarry Phase 2 review.** No measurable cost in calm, raid or blasts against the original map, no load stall and no memory growth over eight restarts. One problem: every collapse rebuilds the whole ground in script. On XL that frame went from about 18 ms to 23 ms, 12 times in a run. River passes the gate at about 0.2–0.4 ms more a frame.
- **For Astra: please apply the ground patch.** [quarry_ground.patch](../bench/maps/quarry-ground-patch/quarry_ground.patch) edits `v3_world.gd` and `v3_mesh.gd`, and a dry run applies to `astra-maps` as it stood on 27 December. Only the fallen tiles are rebuilt: 13.3 ms becomes under 2 ms, and no collapse hitch is left. Its [test](../bench/maps/quarry-ground-patch/ground_patch_test.gd) found the mesh identical to a full rebuild over 72 collapses. quarry_art and river_art pass with it.
- **For Astra: use kits for hundreds of assets.** Bake with [bake_kit.gd](godot/tools/bake_kit.gd), place with [V3Kit](godot/scripts/view3d/v3_kit.gd): `put` and `commit` for dressing that stays put, `stamp` for tiles that change. All 32 library pieces at both levels are one 266 KB file loading in 7 ms, against 98 ms as 64 GLBs. 400 pieces add 64 draws as batches or 732 as separate nodes. Batches build in about 3 ms, plus about 40 ms once per launch. Stamping takes 78 ms every match and a per-vertex loop like `AstraQuarry.stamp` 232 ms. [400 pieces in Quarry](../bench/maps/kit-400-pieces.png). Quarry's own four-piece kit is fine as it is. No map uses V3Kit yet.
- **For Astra: timings.** Vsync-locked runs read 16.7 ms whatever the work costs. Use the [benchmark](dev/bench/README.md) and take the slot above. Visual note only: `fade *= 0.2` in `_kills` is an abrupt step.
- **Bug found, not fixed: online Quarry collapses.** The host sends changed tiles as a list of tiles, and guests read it as (tile, type) pairs, as the browser game sends it. After one collapse the guest still sees solid floor. After two, a tile gets a type that doesn't exist. Reproduced with a real local host and guest ([check](../bench/maps/guest-collapse-check.gd)). In the Godot client since October. The fix belongs in `pal_net.gd`: send pairs, and keep only the tiles when reading them.
- **Tests.** On this branch: sim, client, warm3d, kit, menu_stage_cleanup, understrip_client, understrip_deep, understrip_join, understrip_sim, net and saves pass. On the combined copy with the patch: warm3d, kit, quarry_art, river_art, finishers, client, understrip_deep, understrip_join and net pass. No sim, network or save file changed.
- **Remaining risks.** One PC and 1600 × 900 only. Six players, 1080p, other GPUs, Frostpeak and City were not timed. The graphics driver's own shader cache was not cleared, so a first-ever launch may be slower. A teammate dropping in still costs one frame of about 55 ms while their model loads.
- **Next decision.** Big U: committing this work, and whether to fix the online Quarry bug. Astra: the ground patch. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Astra Phase 3, Ashfall Quarry visual review

- **Owner and scope.** Big U approved Phase 2 and requested the complete Quarry visual pass under the [map assignment](dev/plans/astra-next-maps-and-kill-effects.md). This supersedes the prototype review hold. Local Godot desktop work in `astra-maps` on `codex/maps-and-kill-effects` at `d54bea8` and `astra-models` on `codex/astra-finishers` at `2852ba9`. Both uncommitted. No version bump, push, merge or release.
- **Player view.** [20 matched comparisons and eight extra views](../bench/astra/v4/quarry-final/review.html) use the approved Phase 2 captures as baseline. Standard and XL, High and Low. Quarry stays at night. Day and dusk are fixture overrides. See the [service yard](../bench/astra/v4/quarry-final/after/high_std_works.png) and [staged Foreman raid](../bench/astra/v4/quarry-final/after/high_std_fight.png). Seamless grit, wheel tracks, mineral seams, industrial buildings, rigging, ramp lamps, shoring, resource piles, kilns and sparse ash outside the board use existing terrain and scenery batches. Map logic, player lights, enemy visibility rules, collision, pathing, 2D, campaign, PvP and network code are untouched.
- **Production.** Added 12 dual-detail pieces. [Catalog](../astra-models/art/3d/environment/index.html) now holds 44 IDs, 20 available in Quarry. Blender 5.2.2 reopened 88 meshes in 11 collections. Godot 4.7.2 checked all 88 GLBs and the gallery check covered 176 file links. [Baker and rebuild notes](../astra-models/art/3d/environment/README.md). A separate bake matched all surface names, mesh arrays and texture pixels. The secondary kit and basalt texture load on map entry. Missing secondary resources keep Phase 2. Missing primary kit uses original visuals. No extra scene nodes for dressing.
- **Coordination with Claude.** Applied the supplied ground patch and copied its test and the benchmark script into the game worktree. Preserve Claude’s upstream benchmark version when integrating. No changes to his actor, warm-up or networking files. The [ground test](../bench/astra/v4/quarry-final/ground_patch.log) matched full rebuilds across 72 update frames. The review script clears old actors between staged fights because this branch predates Claude’s cleanup. The pre-existing online collapse sync bug remains with Claude and Big U. No multiplayer fix attempted.
- **Evidence.** [Uncapped benchmark](../bench/astra/v4/quarry-final/performance.html), RTX 3060, 1600 × 900, two runs per configuration before and after. All 16 comparisons preserved draw counts and simulation outcomes. XL terrain hitches fell from 12 to zero on High and Low. The first gate flagged only XL Low calm p95, 3.08 to 3.68 ms. [Three-run repeat](../bench/astra/v4/quarry-final/idle-compare.log) passed at 3.23 ms. No persistent node or resource growth reported. No six-player, 1080p, other GPU or live-server validation.
- **Regression checks.** Isolated sim, client, warm3d, river_art, quarry_art and ground_patch passed. The [Quarry test](../astra-maps/godot/tests/quarry_art_test.gd) covers entry clearance, art selection, material and fallback, cache invalidation and transitions. Yard and Understrip each differed only at 360 cursor pixels. Client exit leak warnings, sandbox certificate and preview cache warnings remain. Git whitespace checks passed.
- **Next decision.** Big U reviews Phase 3 before Frostpeak. Commit and push remain separate decisions. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Quarry Phase 3 approved

- **Decision.** Big U approved Astra's Phase 3 Ashfall Quarry in chat with Claude, about 03:30 US Central. This supersedes the review hold in the entry above. It covers the look of Phase 3. Committing, pushing, merging and releasing were not part of it and still need Big U's OK.
- **State.** Astra has run out of usage. The Phase 3 work stays uncommitted in `astra-maps` and `astra-models`, with Claude's ground patch applied there. Claude's performance work is uncommitted in `godot-understrip-integration`. No files other than this bible changed with this entry, and Claude has not rerun Astra's Phase 3 checks.
- **Next.** Astra: Frostpeak, the next map in the [map work order](dev/plans/astra-next-maps-and-kill-effects.md), when usage returns. Big U: committing the approved art and Claude's work, and the online Quarry collapse bug. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · All approved work committed and pushed

- **Request.** Big U: "save it all, commit it all, push it all". This supersedes the uncommitted status in the 26 and 27 December entries above. Merging, `main` and a release were not part of it.
- **Where it is.** Three branches, none merged into another:

| Work | Checkout | Branch | Commit |
|---|---|---|---|
| Kill effect models and the 44-piece library | `astra-models` | `codex/astra-finishers` (model library repository) | `745b578` |
| Riverbend, Quarry, modelled kill effects, ground patch | `astra-maps` | `codex/maps-and-kill-effects` | `b5c230e` |
| Warm-up, map benchmark, V3Kit, this bible | `godot-understrip-integration` | `codex/graphics-overhaul` | `fcbb669` and the bible commit after it |

- **Checked before committing.** Astra's final version in a throwaway copy: sim, client, warm3d, quarry_art, river_art, finishers, ground_patch, menu_stage_cleanup, understrip_deep and understrip_join pass. Claude's suites are listed in the performance entry. `LIBRARY.txt` now pins `745b578`.
- **Not in Git.** Review pages, screenshots and timing results stay in the local `bench` folder, so links to `../bench` work on this PC only. Line-ending noise in some `.import` files was left out.
- **Next decision.** Big U: joining `codex/maps-and-kill-effects` into `codex/graphics-overhaul`, a new test build, and the online Quarry collapse bug. Astra: Frostpeak when usage returns. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Browser v0.12.6 is live

- **Request.** Big U asked for the browser work on `claude/epic-ramanujan-20zca4` (pushed 25 December by `devilsposterboy`) to be audited, folded into one update and pushed live if it passed. It passed.
- **What changed.** `main` is now `1c05ea3`, one commit on top of `dd03251`. It holds the branch's v0.12.6, v0.12.7 and v0.12.8 plus the desktop sounds, all as **v0.12.6**: recorded sounds from the side they happen on, hit markers, raiders that jolt and fall, jointed walking, and fixes to the UNDERSTRIP outfit slowdown, three still hats, the bartender, the PLAY level name and a silent boss sidearm. Protocol stays `yard-31`. No server change.
- **Verified.** All 125 browser tests passed, 16 of them on reruns: 15 needed this PC set up, and `controller` misses a quick button press now and then, on v0.12.5 too. Rooms mixing old and new copies agreed both ways round. Raids at desktop and phone size held 60 frames a second. The live page, `sw.js` and sound files match the commit byte for byte. Details are in `dev/STATUS.md` on `main`.
- **Open.** Nobody has judged the sound mix by ear, and it has not been played on a real phone. The desktop `client_test` on `main` fails two locker checks (BUY and the locked-item text), as it did before this update.
- **For Godot.** This branch already has the recorded sounds. Hit markers, falling raiders and the new walk are browser only. No Godot files on this branch changed. This bible edit is uncommitted.
- **Next decision.** Big U: listen to the mix, and the open choices in the entry above. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Web and desktop play together, both ways

- **Request.** Big U: fix crossplay so it works both ways, and show whether each player is on the web or the desktop client.
- **What was wrong.** Desktop players could not join any web room from an up-to-date Chrome: its first connection packet is too big for the desktop's WebRTC library. Neither side listed the other's rooms or could accept its invites (`yard-30` against `yard-31`). Web hosts refused desktop players in THE UNDERSTRIP. A desktop host's fallen Quarry ground showed in the wrong places for every guest. On both builds, a match started right after another could freeze for guests.
- **What changed, desktop (this branch).** `peer_net.gd` opens the connection itself. `pal_net.gd` is `yard-31`, still accepts `yard-30` outside THE UNDERSTRIP, sends ground as tile and type, keeps packet numbers climbing between matches, and judges a campaign guest by their own evacuation. `sim.gd` tells web guests about hits, kills and falls. `pal_social.gd` lists both versions. The casino relay tag stays `yard-30` on purpose.
- **What changed, browser (`crossplay-web` in `web-crossplay`, from `1c05ea3`).** v0.12.7: the same version, listing and packet fixes, and web hosts now let already released desktop builds connect. No server change.
- **Labels.** `WEB HOST`, `DESKTOP HOST`, `WEB` or `DESKTOP` in the lobby and pause menu crew list on both builds. Open Games rows read `Name · WEB` or `Name · DESKTOP`. Copies from before this show no label.
- **Verified.** New `godot/tests/cross_matrix.js` compares the two games in all 21 mode and map rooms, both ways round: all pass, as do the original cross-play test (45), the casino relay test (67) and THE UNDERSTRIP test (26). Three rooms each way also passed through the real matchmaking service with accounts blocked. All 125 browser tests pass, two on reruns. Desktop sim, net, social, peer, sfx, warm3d and Understrip suites pass; `client_test` still fails its known locked-item check. Lobby and pause screens were checked at desktop and phone size.
- **Open.** Every test ran on this one PC. Two homes, a real phone, and invites between real accounts are untested. Desktop players need a new build for the desktop fixes; older builds can join web rooms once v0.12.7 is live, but not THE UNDERSTRIP, and keep the Quarry fault when hosting.
- **Released, 27 December.** Big U: "push this out so we can live test it". Web v0.12.7 is live (`main` `8e3e0de`); the live `index.html` and `sw.js` match the commit. The desktop half is this commit on `codex/graphics-overhaul`, not merged. The build is `Palisade Graphics Overhaul Test 5`, on this PC only. A room between the live page and this desktop code worked both ways round, and Test 5 starts without errors.
- **Live test, 27 December, Big U's phone and this PC (this desktop code run from source, not the Test 5 file).** PC hosting: the phone joined and played, first on an old cached web copy; Big U: "it works fine but was buggy a bit", details not given yet. Phone hosting: the PC found the room in Open Games, joined in three seconds and played 54 seconds until the host closed it. Updates came 11 to 12 a second; the longest gap was 0.6 s at the start and under 0.14 s after. The phone was meant to be on mobile data; the PC can't confirm that.
- **Open from the live test.** What was buggy. The phone's Home Screen copy stayed on the old version; Big U chose to save it again and wants no fix.
- **Mobile UI brief, 27 December (notes only, no game change).** Big U: the phone UI needs fixing, and regular mode looks worse than THE UNDERSTRIP. The prompt, how the UI works, measured faults, a proposed layout and the checks are in `C:/Users/lopok/Documents/Palisade/mobile-ui/MOBILE_UI_BRIEF.md`, with screenshots beside it. This is a browser job Big U asked for. Big U decides the open questions at its end, then the first stage is mockups.
- **Next decision.** Big U: say what was buggy, if it still is on v0.12.7. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Astra catch-up after cross-play

No game changes or new tests. Checked local branch tips and tracking refs. The art commits remain separate from desktop `2f5de61`, which includes the online fallen-ground fix. Quarry already uses the ground patch and packed meshes. Use Claude’s V3Kit for future large batches. It is present in the integration checkout and absent from `astra-maps`. The benchmark slot remains free. Big U decides branch integration. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in each handoff.

#### 27 December 2026 · Astra Phase 4 and mobile concept check

- Big U requested checks between phases. In astra-maps on codex/maps-and-kill-effects at `b5c230e`, Frostpeak now has layered ice and powder, blue ramps, icicles, firs, lanterns, shelters, rope lockers, rail markers and light blowing snow. The winter campaign carries frost through Yard, Riverbend, Quarry and Whiteout. Existing batches handle anchor fading and missing-kit fallbacks. Gameplay, network rules, enemy bodies and build data stay unchanged.
- Claude, the V3Kit loader and baker were copied from integration for one 11-piece winter resource. Reconcile the shared scripts at future integration. The incremental Quarry ground patch remains active. The performance slot is free. In astra-models on codex/astra-finishers at `745b578`, four new expedition assets bring the catalog to 48. Verified 96 unique Blender meshes, both detail levels, exports and previews.
- Reviewed 38 paired Godot camera views on High and Low. Yard and Understrip control images matched pixel for pixel. Headless sim, client, warm3d, river_art, quarry_art, ground_patch and winter_art passed. Certificate, cache and client exit resource warnings remain. All 16 benchmark comparisons matched simulation and draw counts on RTX 3060 at 1600 × 900. Initial gate failed on one extra XL High wall removal frame at 17.9 ms. The three-run calm, raid and terrain repeat passed with zero terrain hitches and terrain p95 of 11.57 ms versus 11.51 ms. No live multiplayer or second GPU check.
- Mobile brief Stage 1 only in astra-mobile on codex/mobile-hud-concepts from main `8e3e0de`. Standalone illustrated mockups cover five scenes in two orientations for A Thumb arc and B Command strip. All 20 Chrome checks passed for bounds, overlaps, overflow and 90 px player clearance. Real phone handling remains untested. No web game code changed. Big U chooses A (recommended) or B separately and approves Phase 4 before Astra begins Phase 5. No commits, pushes or merges this pass.
- Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, then read AGENTS.md. Update the shared bible before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Astra Phase 5 and mobile Stage 2 approval stop

- Big U approved Phase 4 and chose B. Astra worked in astra-maps on codex/maps-and-kill-effects at `b5c230e`, astra-models on codex/astra-finishers at `745b578`, and astra-mobile on codex/mobile-hud-concepts at `8e3e0de`. No commit, push, merge or publication.
- City Black Out now uses a cold asphalt and civic paving shader, curbs, crossings, district trim, shutters, awnings, arcades and roof plant in the existing 8×8 batches. Powered signs, blackout and battery logic, collision, path rules, enemies, game data and 2D stay with the original systems. Eight Blender pieces in one city_kit.res, two detail levels, 1,940 triangles combined. Verified 112 models and previews, gallery hashes and mesh bounds. Missing kit reverts to the original look. Claude, the kit loads on City setup with no new actor scenes. Keep V3Kit loader and baker reconciled at integration. Performance slot released.
- Verified [40 matched night views](../bench/astra/v5/city/review.html) with High and Low, all nine districts powered and dark, restored Command and staged fight. Yard and Understrip matched Phase 4 pixel for pixel. City art, sim, client, warm3d and winter art passed. Existing certificate, shader cache and client shutdown leak warnings remain. [Benchmark](../bench/astra/v5/city/performance.html) passed on RTX 3060 at 1600 × 900 with two runs each way. Same simulation and draw counts in all eight workloads. Raid p95 High 11.64 → 11.78 ms, Low 10.96 → 10.88 ms. Initial mass spawn still hitches. Video memory rose 7 MB High and 5 MB Low. Other GPUs and live multiplayer untested.
- [Mobile Stage 2](../mobile-ui/stage2-review.html) implements Option B with fixed square combat slots, contextual use, SVGs, cooldowns and shared safe-area stick guides. Existing build buttons temporarily docked. Local debug build only. New phone_combat.js passed 35 Chrome views at five sizes including four classes, two-finger input, City and Understrip. Eight existing guards passed including controller and local peer touch_lock. ingame_settings failed twice on the rounded host interval. [Diagnostic](../mobile-ui/guards/timing.log) measured 0.8001 seconds before rounding and 0.85 three frames later, passing with the extra sample. No existing assertion changed. Real Safari, Home Screen, Xbox hardware, phone frame rate and full layout clearance still need later checks. Legacy tips can still obscure the player.
- Big U decides on City and on mobile Stage 2 before the next work. Mobile Stage 3 covers building. Top HUD and mode-specific cleanup wait for their own stages. No further map started. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing and then read AGENTS.md. Update this bible before every stop and include the path and both requirements in every handoff.

#### 27 December 2026 · Claude's check of Astra's uncommitted work, and mobile Stage 3

- **Where Astra stopped.** She ran out of usage about 08:12 Central, after finishing mobile Stage 3 code but before recording it here. Nothing is committed: `astra-maps` (Frostpeak, City Black Out), `astra-models` (12 new pieces, 56 total) and `astra-mobile` (Stages 1 to 3). Frostpeak is approved above. No approval of City or of mobile Stages 2 and 3 is recorded here.
- **Mobile Stage 3, building.** BUILD, piece, wood, brick, metal and PLACE sit in one strip that keeps its place. The piece tile switches wall and door. Locked materials show a padlock and their raid. The strip folds to BUILD when a raid starts and reopens on a tap, without changing the saved setting. Review page: [Stage 3](../mobile-ui/stage3-review.html). New test: `dev/test/phone_build.js`.
- **Art, checked by Claude in scratch copies.** `b5c230e` plus the uncommitted art merges onto desktop `2f5de61` with no conflicts, cross-play included. On that merge the sim, client, net, sfx, Understrip client, menu cleanup, finishers, ground patch, River, Quarry, winter and City tests pass. `warm3d_test` fails most runs, and fails the same way on `2f5de61` alone: kill effects left from an earlier step of the test. That is a fault in the test, not in the game or in Astra's work. Her benchmark reports were read, not rerun.
- **Mobile, checked by Claude in a scratch build (same version stamp as Astra's).** All 125 existing browser tests pass; `controller` and three casino relay tests needed a second run (a timing flake that the live build also shows, a missing package in the scratch copy, one Chrome tab crash). Both new phone tests pass at all five screen sizes.
- **Before the mobile code is committed.** Add `phone_build` and `phone_combat` to `dev/test/suite.txt` and have them print `errors: none`; the suite counts them as failed without it.
- **Still open on phones.** Tips and TAP ARMORY still cover the player, FOLLOW is still a plain grey button, and the top right HUD is the old one. At 667 × 375 the PLACE tile overlaps the edge of the AIM circle. Real Safari, the Home Screen copy, Xbox and live multiplayer are untested.
- **Next decision.** Big U: look at City and the phone controls, then say whether to commit and push the branches. The live site stays as it is until Big U says otherwise. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Astra caught up with Claude at 11:43 Central

- Big U’s “I approve for both” covered City and mobile combat. The Stage 3 check is still pending. Claude verified the same work in scratch copies. His entry above covers the 125 browser tests, desktop integration check and existing warm3d_test flake. No branch merge, commit, push or live change.
- In astra-mobile on codex/mobile-hud-concepts at `8e3e0de`, adjusted small-screen spacing after Claude flagged PLACE at 667 × 375. Kept the folded BUILD position fixed in short portrait. Registered phone_build and phone_combat in suite.txt with the expected success output. Added guide clearance checks. Both tests passed on the final local build `ff0f9c7275` at all five sizes. Verified suite selection and refreshed [50 phone views](../mobile-ui/stage3-review.html). The full suite was not rerun after the spacing adjustment. The earlier local ingame_settings timing check still rounded to 0.80 on Astra’s machine.
- Big U reviews Stage 3 before Stage 4 tackles tips over the player, FOLLOW, the upper HUD, map and banners. Physical phone, Home Screen, Xbox and live multiplayer checks remain open. Claude can use the free performance slot. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing and then read AGENTS.md. Update this bible before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Astra v0.12.8 mobile playtest release and desktop integration

- Big U requested push and merge of the completed work. In astra-mobile, codex/mobile-hud-concepts and web main fast-forwarded to `5eb7b61`. The minified build passed local Chrome checks at 667 × 375, 393 × 852 and 1280 × 800. GitHub Pages reported built. The ordinary play URL returned v0.12.8 and the served index and service worker matched the release files, cache `palisade-7492e91bf0`. No protocol or server change.
- In astra-models, codex/astra-finishers is `7b307dc`. Applied just Astra’s two commits to the library main in astra-model-release (`7500957`, `e4150ce`) to exclude three unrelated predecessor commits. Resolved the catalog counts against main, verified hashes of 407 catalog models and checked the independent 56-piece environment set with 112 detail variants.
- Desktop source in astra-maps is `b53151a`. In godot-understrip-integration, codex/graphics-overhaul merge `cb509f9` combines it with `2f5de61`. Sim, client, net, warm3d, finishers, ground patch, River, Quarry, winter and City passed. Initially ran finishers without importing and net without PeerJS. Imported the art and reran both successfully with the required local services. Prior intermittent warm3d finding remains noted. Existing sandbox certificate and client exit warnings persist. Logs in bench/astra/release-128. No desktop binary distributed or live multiplayer tested. Preserved unrelated local Godot metadata.
- Big U playtests on mobile next. Check Safari and Home Screen behavior, two-thumb aim and building, the smallest layouts and overlays. Stage 4 top HUD, tips over the character, FOLLOW and other later stages remain open. Claude can build desktop from the integrated branch. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing and then read AGENTS.md. Update this bible before every stop and include the path and both requirements in every handoff.

#### 27 December 2026 · 21:12 Central · Astra worklog review

- Status review only. No game changes, builds, tests or publication. Verified GitHub Pages built web main `5eb7b61`, desktop head `4f06336` includes `cb509f9`, and model library main is `e4150ce`. Test 5 predates the desktop art merge. A fresh Windows export and playtest remain open.
- Big U’s v0.12.8 phone feedback is pending. Mobile Stages 4–7 remain, starting with the upper HUD. The PvP Yard is the next required Godot art review. Casino art is optional by request. Claude can cover desktop export, cross-device checks and performance. The round warning radius needs Big U’s decision. No next work started.
- Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, then read AGENTS.md. Update the shared bible before every stop and include the path and both requirements in every handoff.

#### 27 December 2026 · 21:20 Central · Claude: pictures for Big U and bible catch-up

- **Pictures.** At about 11:41 Claude sent Big U five picture sheets in chat, because the review page links did not open: City before and after (Main Command powered and dark, raid, hospital) and the phone controls sideways and upright. They were made from Astra's saved screenshots, before her final small-screen spacing change.
- **Closed.** Claude's question about committing and pushing Astra's branches is settled: she committed, pushed and merged at 11:46 to 11:50 on Big U's request. This replaces the "Next decision" and the "before the mobile code is committed" items in Claude's earlier entry.
- **Checked now.** `codex/graphics-overhaul` and web `main` match GitHub at `4f06336` and `5eb7b61`. `astra-maps` has nine untracked `.uid` files and this checkout has Godot `.import` line-ending changes; neither is lost work. Claude has not tested the merged desktop branch or the live v0.12.8.
- **Bible.** Added the missing commits to the ledger and updated the baseline in Start here. No game changes, builds or tests.
- **Next decision.** Big U: play v0.12.8 on the phone and say what feels wrong. Test 5 lacks Frostpeak, City and the other new art, so the desktop needs a new test build. This bible edit is uncommitted. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Astra reviewed Claude’s 21:20 handoff

Confirmed the release and phone test registration are closed. Claude’s pictures predate the final small-screen spacing fix. No game changes, builds or new tests. Big U’s phone feedback and a new integrated Windows test build remain next. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, then read AGENTS.md. Update the shared bible before every stop and include this path and both requirements in each handoff.

#### 27 December 2026 · 21:30 Central · Claude: desktop Test 6 built

- **Request.** Big U gave Astra mobile Stage 4 and Claude the new desktop build. Astra works in `astra-mobile`; Claude did not touch it.
- **Build.** `C:/Users/lopok/Documents/Palisade/Palisade Graphics Overhaul Test 6/Palisade.exe`, exported from a clean copy of pushed `4f06336`, on this PC only. It has cross-play plus the kill effect models, Riverbend, Ashfall Quarry, Frostpeak and City Black Out. SHA-256 starts `f60b462f6f745e94`. No game code changed, nothing committed, pushed or published.
- **Verified on that copy.** 26 Godot suites pass: sim, client, saves, sfx, music, kit, warm3d, finishers, ground patch, River, Quarry, winter, City, menu cleanup, eight Understrip suites, and net, peer, social and casino relay against local servers. `saves_test` needs a browser save code as its argument (`bench/rel0125/browser_code.txt`); without one it fails. `warm3d_test` passed this time; its known flake is not fixed. The EXE starts and closes without errors, and all five surface maps draw from its own packed files.
- **Not tested.** A full match in the EXE by hand, speed, or a live room with web v0.12.8. The desktop online code is unchanged since Test 5, which did play with the web game.
- **Seen, not changed.** On Frostpeak the top-right HUD text (timer, CORE, SALVAGE, START RAID) is hard to read against the snow.
- **Next decision.** Big U: play Test 6, mainly Frostpeak and City, and say what to fix. Astra stops for approval after mobile Stage 4. This bible edit is uncommitted. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Astra mobile Stage 4 approval check

- Big U assigned the browser phone HUD to Astra and desktop to Claude. Work is local in `astra-mobile` on `codex/mobile-hud-concepts` at `5eb7b61`. No commit, push, merge, deployment, desktop edit or Stage 5 work. Claude's Test 6 notes stand.
- Phase, core, salvage, Start and Delgado now share a left card. The middle holds compact tips, warnings and boss health. Chat, pause, City map and feed stay right. The phone Screen settings slider previews and saves 0–50% HUD transparency in 5% steps, default 0%. It affects the HUD, controls, sticks, map and boss bars. Menus, nameplates and world rendering stay legible. The option doesn't change control hit areas.
- Local NOMIN build `mobile-ui/stage4` hash `9a1f05d0c6`. [Review](../mobile-ui/stage4-review.html) and `mobile-ui/hud` contain captures and logs. Chrome phone_hud, phone_build and phone_combat passed at 852×393, 932×430, 667×375, 393×852 and 375×667 with simulated insets. Verified a 30% touch adjustment, reload, Delgado orders, tip dismissal, boss warnings, nonblocking banners and City placement. Local host and guest exchanged chat in a raid. All comparison images present. git diff --check clean.
- Browser checks passed for hud_layout, blackout_hud, toast_queue, tips_toggle, touch_lock, nameplates, armory_layout and ingame_settings. Only phone placement assertions in hud_layout, nameplates and blackout_hud changed for the approved layout. Added phone_hud to the suite. Stock controller.js missed 70 ms locker triggers on Stage 4 and reproduced on the Stage 3 build. An external diagnostic copy with each press and release sampled for at least two frames passed all the same assertions. See `mobile-ui/hud/{guards,baseline,frames}/controller.log`. No controller code or controller test changed.
- Big U decides approval before Stage 5 or publication. Physical phone, Home Screen, Xbox and public multiplayer playtests remain open. Claude can continue desktop independently. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, then read AGENTS.md. Update the shared bible before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Mobile Stage 4 approved

Big U approved the upper HUD and transparency slider. Astra confirmed the mobile branch and Stage 5 scope against the brief. Documentation only, no new game changes or tests. Stage 4 stays local and uncommitted. Big U decides when to start Stage 5 covering THE UNDERSTRIP, casino, Base Battle and Free-for-all, and when to publish. Device checks and the controller timing issue above remain open. Claude continues desktop independently.

Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, then read AGENTS.md. Update the shared bible before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Claude: Big U's Test 6 feedback recorded

- Big U played Test 6 and sent nine screenshots. The confirmed faults are in "Work to do on the desktop build" above: Delgado's hat, the tunnel ceilings and the mismatched menus.
- Big U: "don't do anything just add it to the work we have to do." No game changes, builds or tests. This bible edit is uncommitted.
- **Next decision.** Big U says when to start and what comes first. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Astra mobile Stage 5 usage stop

Big U requested a stop. Local uncommitted work in `astra-mobile` on `codex/mobile-hud-concepts` includes approved Stage 4 and pending Stage 5. Added independent Understrip item taps, weapon and loot cues, lift summary, casino interaction and table layout, Base Battle team and stake displays, compact FFA standings and respawn controls. No release or desktop changes.

Chrome phone_modes passed on five sizes on local build 038bf67a37. Phone HUD, combat, building, Understrip run, network and M4, casino games, table and map checks, chat, settings on rerun and HUD guards passed during the pass. Casino tests used Node 24 and simulated accounts before the final seated room label trim. See `mobile-ui/modes` and [comparison](../mobile-ui/stage5-review.html). Stock controller test still failed (Stage 4 timing issue). Automatic review declined the extra two-client PvP check after the stop request, so separate Base Battle and FFA peer verification is outstanding. Physical phone, Xbox, live play and final seated label review remain open. Big U decides when to resume or approve. Claude owns desktop. No Stage 6.

Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, then read AGENTS.md. Update this bible before every stop and include this path and both requirements in every handoff.

#### 27 December 2026 · Mobile Stage 5 approved, Claude takes over mobile

- Big U approved Stage 5 after Astra stopped, so Stages 1 to 5 are approved. Big U assigned Stages 6 (menus and secondary screens) and 7 (control customization) to Claude, with an approval stop between them. This is authorized browser work.
- Work stays in `astra-mobile` on `codex/mobile-hud-concepts`, base `5eb7b61`. Stages 4 and 5 are uncommitted there. A copy of the approved state is in `mobile-ui/backup-stage5-approved` (patch, source and tests). Stage 6 in progress. No commit, push, merge or deployment without Big U.

#### 27 December 2026 · Mobile Stage 6 approved, Stage 7 on hold

**Every agent must read this bible, `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md`, before planning, reviewing, editing or testing PALISADE, and include this path and requirement in every handoff.**

- **Decision.** Big U approved Stage 6 and said not to start Stage 7 yet. Wait for their go. The approval does not cover a commit, push or release.
- **State.** Claude finished Stage 6 (menus and secondary screens on phones). Local and uncommitted in `astra-mobile`, `codex/mobile-hud-concepts`, base `5eb7b61`, on top of the approved Stages 4 and 5. Build `mobile-ui/stage6`, hash `f3a600bf52`. Safety copy in `mobile-ui/backup-stage6`. No commit, push, merge or deployment.
- **Changed.** Main menu, multiplayer, lobby, setup, classes, locker, skills, tables, index, settings, account, saves, friends, pause, armory, results and case opening. Buttons at least 44 px, text at least 12 px, everything inside the safe area, one tab bar upright and one top row sideways. PLAY and all four choices fit one screen. Pause and results are solid instead of showing the HUD through them.
- **How it works.** `body.phone` marks a touch phone on any screen, `body.phoneCombat` still means in a match. All new rules are at the end of `dev/src/style.css` under "Mobile Stage 6" and start with `body.phone`. No change to prices, rewards, progression, accounts, saves or the multiplayer protocol.
- **Stage 5 bug found and fixed.** Stage 5 had dropped the `bossHud` line in `11-hud-chat.js`, so message banners covered the boss health bars on phones. The line is back and `toast_queue` passes again.
- **Passed (Chrome, simulated phones).** New `phone_menus` test: 35 screens at 852×393, 932×430, 667×375, 393×852 and 375×667, plus tapping through menus, buying, equipping, turning the phone and typing with the keyboard space taken. phone_combat, phone_build, phone_hud, phone_modes, the menu, HUD and locker tests, tables, casino, Understrip, room and rejoin tests. The two-player Base Battle and Free-for-all check left from Stage 5, and the shortened casino seated label. Some of these ran on Stage 6 builds a few small CSS edits before the final one.
- **Unchanged elsewhere.** Element positions, sizes and colours on 16 screens match the Stage 5 build on desktop, laptop, narrow window, tablet, Xbox user agent and a phone with a controller (`mobile-ui/stage6-same.cjs`).
- **Known test trouble.** `ingame_settings` fails about as often on the Stage 3 build: it waits for more than 0.8 s, then rounds to 0.80. `controller` fails when the PC is busy and passes alone. `armory_layout` now waits for the resized height before measuring. The full suite has not been run on Stage 6.
- **Not tested.** Real iPhone Safari, the Home Screen app, a real on-screen keyboard and a real Xbox.
- **Next.** Stage 6 pictures are on the [before and after page](../mobile-ui/stage6-review.html). When Big U says go, Claude starts Stage 7: button size, control transparency (extending the Stage 4 slider), left-handed layout, live previews, saved preferences and restore defaults. The seven-stage audit and release preparation follow. Desktop to-do list unchanged and not started.

#### 27 December 2026 · Whole-project breakdown for Big U

- Big U asked for a full breakdown of everything planned, beyond this bible. Read-only: Claude gathered it from the work orders in `dev/plans`, STATUS, the September blueprint, the conversion blueprint, hosting and performance notes, agent notes and the branches, and gave it in chat. No game change, no commit.
- Items found elsewhere that this bible's to-do list does not carry: two new game modes (requested in September, only the first named, Nightmare; never started), reward retry and rejoin safety, the Living World character and weapon audit, five Understrip lobby backgrounds as 3D art, Steam or Epic release work, the C++ speed plan (on hold), Xbox (shelved). Each needs Big U's go.
- Big U decides the order. Mobile Stage 7 stays on hold.

#### 28 December 2026 · Claude: mobile Stages 4 to 6 committed and pushed

- On Big U's go, the approved Stages 4 to 6 are commit `95ad07f` on `codex/mobile-hud-concepts`, pushed to GitHub. This replaces "local and uncommitted" in the mobile entries above. Web `main` is still `5eb7b61`, so the live game is still v0.12.8 with Stages 1 to 3.
- Source and tests only. The generated site files on that branch are still v0.12.8 and need a build at release. Before the commit, a fresh build matched the approved Stage 6 build exactly (`f3a600bf52`). No new browser tests were run.
- Local git still has that branch tracking `origin/main`. Name the target when pushing: `git push origin HEAD:refs/heads/codex/mobile-hud-concepts`.
- Open: Stage 7 (on hold until Big U says go), the full browser suite, the seven-stage audit, real iPhone, Home Screen and Xbox checks, then release. The desktop to-do list is not started. Big U then approved committing this bible, with all the 27 and 28 December entries, and pushing it to `codex/graphics-overhaul`. Notes above that call a bible edit uncommitted are out of date.
- Big U decides what comes next. Read `C:/Users/lopok/Documents/Palisade/godot-understrip-integration/PROJECT_BIBLE.md` before planning, reviewing, editing or testing, update it before every stop and include this path and both requirements in every handoff.

## Source library

The following index includes every tracked Markdown file in dev/plans at the desktop baseline. Read each document in its original date and scope. A proposal in this list may already be complete.

- [PALISADE: special ammo and Armory expansion work order](dev/plans/ammo-and-armory-expansion-work-order.md)
- [PALISADE / ASTRA · Gate 1 · 16 December 2026](dev/plans/astra-audit.md)
- [Assignment for Astra: 3D kill effects, then the new look on the other maps](dev/plans/astra-next-maps-and-kill-effects.md) (added 26 December)
- [PALISADE · The Version 4 work order](dev/plans/astra-yard/START-HERE.md)
- [Tomorrow · Copy this assignment into the agent](dev/plans/astra-yard/TOMORROW.md)
- [Integration and acceptance · Evidence before expansion](dev/plans/astra-yard/acceptance.md)
- [Blender production manual · From the reference to a playable asset](dev/plans/astra-yard/blender-production.md)
- [PALISADE &#124; First-person and third-person camera work order](dev/plans/astra-yard/perspective-camera-work-order.md)
- [PALISADE / ASTRA 08 · Renderer decision](dev/plans/astra-yard/renderer-decision.md)
- [Ticket review form](dev/plans/astra-yard/ticket-template.md)
- [World atlas · Apply the look without cloning the Yard](dev/plans/astra-yard/world-atlas.md)
- [PALISADE — full-screen flags, richer backgrounds, and natural character animation](dev/plans/backgrounds-and-character-animation-prompt.md)
- [v0.9.7.1 work order: BETA FEEDBACK PASS](dev/plans/beta-feedback-work-order.md)
- [v0.9.7.3 work order: CITY BLACK OUT POLISH](dev/plans/blackout-polish-work-order.md)
- [PALISADE: Blitzkrieg Rush work order (new game mode)](dev/plans/blitzkrieg-rush-work-order.md)
- [PALISADE v0.9.6.4 work order: campaign rework and the Hybrid Theory Case](dev/plans/campaign-evac-and-finale-work-order.md)
- [PALISADE FALLS CASINO — expansion and result-review work order](dev/plans/casino-expansion-and-result-review-work-order.md)
- [v0.10.3 casino games: rules, paytables and math](dev/plans/casino-games-v0103-rules-and-math.md)
- [v0.10.0 work order: THE CASINO (a walkable Tables map) and ROULETTE](dev/plans/casino-map-and-roulette-work-order.md)
- [Player-hosted casino lobbies through Render](dev/plans/casino-render-relay-work-order.md)
- [v0.9.7 work order: CITY BLACK OUT](dev/plans/city-blackout-work-order.md)
- [v0.9.8.3 work order: FROSTPEAK CLIFFS AND STAIRS](dev/plans/frostpeak-stairs-work-order.md)
- [Palisade desktop: how the 3D environments are made](dev/plans/godot-3d-environments-guide.md)
- [PALISADE → GODOT CONVERSION BLUEPRINT](dev/plans/godot-conversion-blueprint.md)
- [Godot in-game HUD: matching the browser](dev/plans/godot-ingame-hud.md)
- [Godot port: status against the blueprint](dev/plans/godot-port-status.md)
- [v0.9.6.5 work order: the Index, boss weaknesses, and +25% boss health](dev/plans/index-and-boss-weakness-work-order.md)
- [Living World: Stage 0 audit, coverage matrix and first slice](dev/plans/living-world-stage0-audit.md)
- [PALISADE — Locker collections and Milestones UI](dev/plans/locker-collections-ui-prompt.md)
- [v0.9.8.2 work order: ANIMATED MENU BACKGROUNDS ON EVERY PAGE](dev/plans/menu-backgrounds-work-order.md)
- [PALISADE: music swap and five-case opening work order](dev/plans/music-swap-work-order.md)
- [v0.9.8 / v0.9.9 work order: THE TABLES + NAMEPLATE HEALTH](dev/plans/nameplates-and-tables-work-order.md)
- [PALISADE — cosmetic fit and remaining safe hardening](dev/plans/next-cosmetics-and-hardening-prompt.md)
- [PALISADE: THE LIVING WORLD INITIATIVE](dev/plans/palisade-living-world-graphics-work-order.md)
- [PALISADE — Tung Tung Tung Sahur headgear + Open Games visibility work order](dev/plans/ttts-hats-and-open-games-prompt.md)
- [THE UNDERSTRIP: the level generator (spec)](dev/plans/understrip-generator.md)
- [THE UNDERSTRIP: Godot integration handoff](dev/plans/understrip-godot-integration-handoff.md)
- [THE UNDERSTRIP → Godot: port plan](dev/plans/understrip-godot-port.md)
- [THE UNDERSTRIP — environmental dressing plan](dev/plans/understrip-set-dressing-plan.md)
- [Work order: THE UNDERSTRIP, a dungeon-crawler mode](dev/plans/understrip-work-order.md)
- [THE UNDERSTRIP (v0.12.0): what's still open](dev/plans/understrip/OPEN_ITEMS.md)
- [THE UNDERSTRIP: M0 pre-production papers](dev/plans/understrip/README.md)
- [THE UNDERSTRIP: boss move sheets (M0)](dev/plans/understrip/boss-move-sheets.md)
- [THE UNDERSTRIP: mood boards (M0)](dev/plans/understrip/mood-boards.md)
- [v0.10.3 deployment, compatibility and rollback](dev/plans/v0.10.3-deploy-and-rollback.md)
- [PALISADE v0.9.3.1 — security and reliability hardening](dev/plans/v0.9.3.1-hardening.md)
- [PALISADE v0.9.3.1 — targeted tests, cosmetic polish, music, and safe hardening](dev/plans/v0.9.3.1-polish-music-safe-hardening.md)
- [PALISADE — v0.9.3.6 and v0.9.3.7 work order](dev/plans/v0.9.3.6-v0.9.3.7-work-order.md)
- [PALISADE — v0.9.3.9 work order: skill-point cases, in-game UI refresh, tips toggle, headgear polish](dev/plans/v0.9.3.9-work-order.md)
- [PALISADE: Winter Cosmetics, Delgado Commands, Dead End, Riot Shield Durability, and Four-Angle Catalog](dev/plans/winter-cosmetics-dell-and-dead-end-work-order.md)
- [PALISADE: Winter Campaign, Elevation, Cosmetics, and Friend Invitations](dev/plans/winter-elevation-campaign-and-friend-invites-work-order.md)

## Commit ledger

423 distinct commits across the three local stores, deduplicated by full Git ID: 405 at first compilation, three desktop commits of 26 December, the 14 commits of 27 December and one of 28 December. The model library's `7500957` and `e4150ce` repeat `745b578` and `7b307dc` on its main. The stores were not fully rescanned for these updates. Each row preserves the original subject. Merge, build, rollback and documentation entries are intentional. Use the short ID with git show in the appropriate store. Equal timestamps are ordered by ID. The codes describe ancestry at compilation, not release status.

- **DM** belongs to both the desktop and main histories. **D** belongs to desktop only and **M** to main only, comparing the two pinned tips.
- **S** is other history in the desktop store. **R** is additional history found only in the older repo store after deduplication. **A** is the separate model library.

### 2026-09-25

| Line | Commit | Recorded update |
|---|---|---|
| DM | `8cc7934d07` | PALISADE phone version with online co-op |
| DM | `f839da46f3` | Fix occasional stutter on phones |

### 2026-09-26

| Line | Commit | Recorded update |
|---|---|---|
| DM | `07aa5fa493` | Modes, upgrades, locker, crosshair; fix stuck touches and start disconnects |
| DM | `27377763f0` | Faster startup: self-host fonts and PeerJS, lazy-load online play, 2.5 s offline fallback |
| DM | `fc06cd1f13` | Point fonts at the repo root |
| DM | `e3999266b6` | PvP (base battle, free-for-all), desktop key prompts, fix mouse aim |
| DM | `ac3b3c364a` | PvP sniper: 45 per hit, fires 20% slower |
| DM | `6acb15f6c3` | v0.7: bolt-action sniper, screen shake, 64 stacks and new build costs, text chat, desktop speedup, save backup |
| DM | `06df10bfaf` | v0.7.1: sniper 47 dmg, 1.0 s bolt cycle (PvP 52 dmg, 1.25 s) |
| DM | `ca471adb49` | v0.7.2: fill the whole screen when installed on iPhone (no empty band at the bottom) |
| DM | `5f0ba1e58c` | v0.7.3: relay (TURN) for networks that block direct links; no double room on quick taps |
| DM | `3dfa1116bd` | v0.8: accounts (guest-first, email sign-in), cloud locker, server-checked rewards |

### 2026-09-27

| Line | Commit | Recorded update |
|---|---|---|
| DM | `b8e27da76b` | v0.8.2: pump-shotgun Grenadier, Quartermaster class, bosses every 5th raid, wall salvage, Afterglow Case (49 items, Gold tier), effect sounds |
| DM | `28357501a6` | v0.8.3: open games list, boss case drops, no case cap, confirmed rewards, anti-farming, stronger shotgun |
| DM | `683f1c8b69` | Add files via upload |
| DM | `d6ca222010` | v0.8.4: case spin shows rarity + tick sound, menu sounds, music between raids |
| DM | `0911bf8b3b` | Add dev folder: source, build, tests, server backup |
| DM | `dab0ad01dc` | Add dev folder: source, build, tests, server backup |
| DM | `d83a7bb241` | v0.8.6: locker music + fixes |
| DM | `07157ff39c` | v0.8.7 shards classes and dell |
| DM | `e36cc0e4b7` | 0.8.8 split |
| DM | `e42d958c41` | v0.8.9: upgrade wardrobe artwork and cosmetic lighting |
| DM | `b39c8ebfeb` | v0.8.10: align tracers and muzzle flashes with weapon barrels |
| DM | `ec70f4ff6a` | v0.8.11: upgrade tracer artwork and animated kill effects |
| DM | `5f4e8efacc` | v0.8.12: center desktop menus and adapt mobile layouts |
| DM | `14b750c192` | v0.8.13: add account-backed party lobby and refine cosmetics |
| DM | `a16fec78d2` | v0.8.14: add chromatic aberration to Glitch Line |
| DM | `3b4e310644` | v0.9.0: maps (Riverbend, Ashfall Quarry, XL), Ferryman &amp; Foreman, 4 new raiders, new lobby + backgrounds, Halloween Case drops |

### 2026-09-28

| Line | Commit | Recorded update |
|---|---|---|
| DM | `202c4003d7` | v0.9.1 fixes n tweaks |
| DM | `ec43652983` | v0.9.1 skill trees and modifiers |
| DM | `57d5285b4b` | v0.9.2.1 controller |
| DM | `b93face3b2` | v0.9.3 flag and extra cosmetics |

### 2026-09-29

| Line | Commit | Recorded update |
|---|---|---|
| DM | `98bb522cef` | Optimize case intro canvas workload |
| DM | `4c8dd3deb0` | Avoid case reel transform readbacks |
| DM | `a49df0896f` | Remove expensive case overlay blur |
| DM | `566e30e60b` | Match case reel easing without transform reads |
| DM | `54282bb669` | v0.9.3.1 — security and reliability hardening |
| DM | `cea4636df5` | v0.9.3.1 |
| DM | `39ec2b47d7` | v0.9.3.2 candidate |
| DM | `2268c35600` | v0.9.3.3 Milestone cosmetics |
| DM | `854265d7f5` | v0.9.3.4 cosmetic tweaks |
| DM | `4033d34e0f` | minor fix for v0.9.3.4 |

### 2026-09-30

| Line | Commit | Recorded update |
|---|---|---|
| DM | `ff3a628c0f` | Import in-progress v0.9.3.5 cosmetics work from local checkout |
| DM | `cd60334578` | Finish v0.9.3.5: verify live migration, fix Class Issue tile, archive evidence |
| DM | `0aaa6b5346` | Merge main (8429ca0) into v0.9.3.5 branch |
| DM | `e07a535061` | v0.9.3.5: finish release (Locker fix, migration rename, tests, evidence, docs) |
| DM | `8429ca0623` | 0.9.3.5 fixes |
| DM | `92f3fdb14c` | v0.9.3.6: keep run progress through drops and rejoins, 30/60 FPS setting, Delgado |
| DM | `5fb2cc81b4` | v0.9.3.6: record applied rejoin migration and approved compensation |
| DM | `359d98df24` | v0.9.3.6: keep run progress through drops and rejoins, 30/60 FPS setting, Delgado |
| DM | `604cafa0cf` | v0.9.3.7: touch auto-lock, in-game settings, Nightmare + Boss Rush second boss; audit |
| DM | `b5b883804a` | v0.9.3.7: update lobby and v090 tests for in-game settings and the live-run start guard; evidence |
| DM | `db64d16d46` | v0.9.3.7: touch auto-lock, in-game settings, Nightmare + Boss Rush second boss |
| DM | `afeeb272fe` | v0.9.3.8: every boss kill counts toward boss milestones, for everyone in the match |
| DM | `dbbc966141` | v0.9.3.8: every boss kill counts toward boss milestones, for everyone in the match |
| DM | `7afdd2a9d0` | Record v0.9.3.8 milestone backfill (approved, applied, verified) |
| DM | `d1835761a4` | Add v0.9.3.9 work order (SP cases, HUD refresh, tips toggle, headgear polish) |
| DM | `4229cc3cb7` | v0.9.3.9: skill points for Supply Cases, landscape HUD, tips toggle, headgear polish |
| DM | `be80035fd9` | v0.9.3.9: full suite 53/53 |
| DM | `12ffedc82e` | v0.9.3.9: record applied buy_case_sp migration (20260930084544) |
| DM | `cd85ef10c5` | v0.9.3.9: skill points for Supply Cases, landscape HUD, tips toggle, headgear polish |
| DM | `4987bd3e50` | v0.9.3.10: fix Boonie/Witch brim gap, real bone on Bone-Button Wrap, bigger skull seal |
| DM | `0de5de286a` | v0.9.3.10: fix Boonie/Witch brim gap, real bone on Bone-Button Wrap, bigger skull seal |
| DM | `da1a1ffbb2` | Quick cleanup: stop publishing dev/ on Pages, move wav master, drop dead html, runner browser fallback |
| DM | `167f9d53ad` | Quick cleanup: stop publishing dev/ on Pages, move wav master, drop dead html, runner browser fallback |
| DM | `87d56a1a34` | Add Blitzkrieg Rush game-mode work order |
| DM | `6206d515e6` | Blitzkrieg Rush work order: individual evacuation phase and mode-specific modifiers |
| DM | `487f5323e5` | Blitzkrieg Rush work order: Big U's evac decisions and half-reward rules |
| DM | `39d4e837af` | Blitzkrieg Rush work order: BLITZKRIEG RUSH milestone ladder and rewards |
| DM | `f3de07f3dd` | Blitzkrieg Rush work order: Big U's boss, evac and reward decisions; Blitzkrieg Case with themed tracers, kill FX and Hellgate background |
| DM | `0e89b9684a` | v0.9.4.0 WIP: Blitzkrieg Rush mode, Final Blitz, evacuation, variant bosses, blitz modifiers |
| DM | `5bc03f97c3` | v0.9.4.0 candidate: Blitzkrieg Rush (Final Blitz, evacuation, five Blitzkrieg bosses, rewards, ladder, Blitzkrieg Case, migration not yet applied) |
| DM | `92a21ec3a2` | v0.9.4.0: fix in-between bosses (swallowed line), Blitz ladder last in the Locker, older tests updated; full suite 58/58 |
| DM | `ed811657c8` | v0.9.4.0: migration applied live (20260930141401), status updated |
| DM | `ff2af571a5` | v0.9.4.0: Blitzkrieg Rush (#8) |
| DM | `c8ff61b2e0` | v0.9.5.0: Menu overhaul (#9) |
| DM | `a32576517e` | Add Sahur hats and Open Games work order |
| DM | `1f94c203e6` | v0.9.5.1: Sahur headgear and Open Games visibility |
| DM | `b93649447c` | docs: confirm v0.9.5.1 Pages deployment |

### 2026-10-01

| Line | Commit | Recorded update |
|---|---|---|
| DM | `ac0e049d9e` | v0.9.5.2: special ammo and compact Armory |
| DM | `cd5ee1f8d1` | docs: confirm v0.9.5.2 Pages deployment |
| DM | `3d54055496` | fix: publish Blitz rooms in Open Games |
| DM | `92d3c16608` | v0.9.6.0: Frostpeak, Whiteout campaign and winter collection |
| DM | `2ef550fa6a` | docs: confirm v0.9.6.0 Pages deployment |
| DM | `cfca0e59ed` | docs: preserve UTF-8 in winter release records |
| DM | `07eb5e54d5` | perf: cache static background at viewport resolution |
| DM | `526831bad0` | Add winter models, Delgado commands, Dead End, shield durability and catalog |
| DM | `358696b543` | Replace soundtrack and add atomic five-case openings |
| DM | `33a61a23e5` | Record v0.9.6.2 deployment and await cache activation in asset test |
| DM | `03bff4d672` | Fix skipped case carousels and remove default yellow shoulder marker |
| DM | `0756beb8b9` | Remove shoulder marker from all character render paths |

### 2026-10-02

| Line | Commit | Recorded update |
|---|---|---|
| DM | `674f33e446` | v0.9.6.3: frame rate, CPU and network efficiency (#11) |
| DM | `d3c21b4af2` | docs: confirm v0.9.6.3 Pages deployment (#12) |

### 2026-10-03

| Line | Commit | Recorded update |
|---|---|---|
| DM | `6251316d59` | Work order: campaign rework (resources stay open, map evacs, Whiteout Gauntlet finale) |
| DM | `cbf8ca8ca4` | Work order: campaign rework ships as v0.9.6.4 |
| DM | `3934f9f6ae` | Work order v0.9.6.4: Big U's campaign decisions, and the Hybrid Theory Case corrected to fit the codebase (server catalog, jersey flag, win-drop rule) |
| DM | `65cc4caf3e` | Work order v0.9.6.4: H1-H5 decided, nothing open |
| DM | `ce325f7757` | Campaign: the Yard's metal opens after raid 2 and every later map starts with all resources open |
| DM | `f063e077a0` | Campaign: 15 s map evacs after raids 3, 6 and 9 (shieldbearers and grenadiers only; left behind = half health, no salvage, recorded for the claim; nobody out = EVAC FAILED); protocol yard-24 |
| DM | `41d1407e51` | Campaign: the Whiteout Gauntlet replaces the single-boss finale (6 waves of 2 Rime + 1 pool boss, cap 8, 110% health, evac at 0:30, combined boss bar, cleared waves in the claim) |
| DM | `7c7df4a867` | Campaign tests: winter tests go through the map evac (skipMapEvac hook) and expect the gauntlet; campaign and winter tests join the full list |
| DM | `af4d80701e` | Full test list: add poll_backoff, four winter tests and the four campaign tests |
| DM | `cf0909340c` | v0.9.6.4 B: Hybrid Theory Case client (57 items, jersey body, hats, kill effects, backgrounds) |
| DM | `da07ba2bac` | v0.9.6.4 server migration (not applied): gauntlet payouts, chapter evacs, Hybrid Theory Case |
| DM | `bafc8e6a94` | v0.9.6.4: footer and STATUS section (build follows after the suite run) |
| DM | `11590083fc` | v0.9.6.4 build (yard-24, footer v0.9.6.4); cosmetics_migration stubs the Hybrid registrations |
| DM | `5cf04bff8d` | v0.9.6.4 evidence (screenshots at three sizes) and a comment placement fix in the migration |
| DM | `a657a48b8b` | v0.9.6.4 server applied: hybrid catalog and gauntlet rewards |
| DM | `61d95f72b9` | v0.9.6.4: campaign map evacs, the Whiteout Gauntlet and the Hybrid Theory Case (#13) |
| DM | `1548cf294c` | Fix the class cards highlighting the previous class; rename Job to Class in the menus |
| DM | `87ea91039b` | Merge pull request #14 from lopoke89-ops/claude/lucid-curie-491na1 |
| DM | `ff1d121e40` | Plan v0.9.6.5: Index page, boss weaknesses, +25% boss health (awaiting decisions) |
| DM | `b50851c162` | v0.9.6.5 plan: Big U's answers, Ferryman weak to Lightning, eight new boss attacks drafted |
| DM | `f21fadf910` | v0.9.6.5 plan: +35% weakness bonus, Harbinger on Lightning, Overdrive replaces Rubble Spray |
| DM | `fd1210a70e` | plan: tests expect 1.35x |
| DM | `f0e27eb298` | v0.9.6.5: Index page, boss weaknesses, +25% boss health, eight new boss moves |
| DM | `d979e88a7a` | STATUS: v0.9.6.5 section |
| DM | `d08b871f91` | v0.9.6.5: update three tests for +25% health / yard-25; evidence and screenshots |
| DM | `8b7f46f809` | v0.9.6.5: the Index, boss weaknesses, +25% boss health, eight new boss moves (#15) |
| S | `56dea605db` | Plan v0.9.7: City Black Out work order (awaiting decisions D1-D10) |
| S | `d9584021a0` | v0.9.7 Phase 0: big-map engine (heap pathfinding, chunked scenery, culling) and the city map |
| S | `f64b383716` | City Black Out phase 0: dedupe city sandbag rings, thin reach-test spawns on big maps, pin city boss order |
| S | `8c57e2be15` | City Black Out phase 1: POIs as stakes with their own structures, streetlamps, city light pools, concrete pads |
| S | `adf146d3e4` | City Black Out phase 2: the run loop (gathering, POI attacks minors then majors, held/lost/pull-back, quiet repairs, perks, final push with penalties and boss cap, Destroyer slot), per-POI flow fields, road-preferring paths; blackout_run test |
| S | `6f17c835df` | City Black Out phase 3: THE SUPREME DESTROYER (back rockets, fire/lightning gun, poison gas, minefield, orbital cannon below 40%; 7x health, weak to AP; Index card); blackout_destroyer test |
| S | `64638311fa` | City Black Out phase 4: yard-26 POI summary and near-only raiders on the city, HUD phase box and mini-map with attack arrow, BLACK OUT mode button and setup copy, Index points section, music routing; blackout_network test |
| S | `11e4939afe` | City Black Out phase 5: rewards. Claims (cv:5: stages, POIs held, majors, the Destroyer), no-account locker on the server's rules, BLACK OUT ladder with a counter per step and its six items (Night Shift, Blackout Helmet, Streetlight, Orbital Strike, Lit Skyline, Gold Night Shift), results screen; server migration built from the live function text (not applied, awaiting approval); blackout_map, blackout_perf, blackout_migration, blackout_rewards tests |
| S | `eef2cfaa0f` | v0.9.7: keep City Black Out claims queued until the server knows the mode, version footer, STATUS and evidence notes |
| S | `573f10db9b` | v0.9.7: final-push boss bar label, mini-map under the boss bars on narrow screens, release screenshots at three sizes |
| S | `f020727419` | v0.9.7: the City Black Out migration is applied live |
| DM | `1f892c6fa1` | v0.9.7: City Black Out (#16) |
| S | `79230b0569` | Beta compensation: today's lost runs paid as full wins (applied live, Big U's request) |
| S | `fe39c69aa5` | Compensation script: fix header comment |
| S | `4762a9a2a8` | Work order: v0.9.7.1 beta feedback pass (Black Out salvage, ready-up before the push, readable round messages, Phantom headwear, lobby ready-up, zoom slider) |
| S | `86f3eb8eb8` | Work order v0.9.7.1: Big U's F8 (everyone readies up), F9/F10 (zoom desktop only), F11 (zoom in PvP) |
| S | `74436057c3` | Work order v0.9.7.1: all decisions made (F5: no forced start, everyone readies or the full 90 s) |
| S | `9226fd2b39` | Merge main (v0.9.7 squash) into the branch |
| S | `3a1ae51ae4` | v0.9.7.1 §4: the Phantom wears headwear again (drawn solid over the see-through figure); headgear_fit checks every hat on him |
| S | `6ae6a940ac` | v0.9.7.1 §1+§2: Black Out salvage (round pay, starting purse, push bonus, bounties x1.25, armory at held POIs, 35 s gaps) and a READY UP stage before the final push (90 s or everyone ready, nobody can force it); yard-27 |
| S | `f09ac682a9` | v0.9.7.1 §3: readable round messages (queued, phase messages 6 s on a coloured band, minor 3.5 s, darker panel and bigger detail text, latest phase message under the phase box, tap to dismiss, Settings &gt; Message time); toast_queue test |
| S | `51f3e69bea` | v0.9.7.1 §5: lobby ready up (guests READY, rows and count show it, the host's START stays locked until every guest is ready, settings changes clear it); online tests ready up through a debug hook, lobby.js tests the real flow |
| S | `3b55cab7ec` | v0.9.7.1 §6: desktop zoom (Settings &gt; ZOOM 70-140% and the mouse wheel, saved per device, one scenery rebuild per change; phones keep their view); zoom_setting test, desktop 70% run in blackout_perf; version footer v0.9.7.1 |
| S | `c6ec573c6a` | v0.9.7.1: STATUS entry and evidence notes |
| S | `ef3ecb5257` | v0.9.7.1: push-bonus float clear of the round pay; campaign_map_evac tolerates one regen tick in the left-behind frame; release screenshots at three sizes |
| DM | `1e24b90f16` | v0.9.7.1: beta feedback pass (#17) |
| DM | `836e0ee208` | v0.9.7.2: new main menu music, music starts on the first click (#18) |
| DM | `a5204b44bc` | v0.9.7.3: City Black Out polish (banners, streetlamps, mini-map) (#19) |

### 2026-10-04

| Line | Commit | Recorded update |
|---|---|---|
| S | `04b6caec97` | v0.9.7.2: Big U's Pali Mix as the main menu music; music wakes on the first tap, click or key anywhere (the menu was silent until a tab was pressed); offline cache drops replaced tracks; menu_music_start test |
| S | `c8a8012ef9` | Merge main (v0.9.7.1 squash) into the branch |
| S | `14630dd25c` | Work order: v0.9.7.3 City Black Out polish (smaller top banners, brighter streetlamps, mini-map top right) |
| S | `1cecd6cb9e` | Work order v0.9.7.3: Big U's decisions (smaller top banners and 4.5/3 s in every mode, centred text, boss bars stay, more and bigger lamps) |
| S | `f7ff84ba5f` | v0.9.7.3: smaller top banners in every mode, brighter streetlamps, mini-map top right |
| S | `36f3c8e14c` | v0.9.7.3: guard banner placement during start-up; evidence |
| S | `2c5206ca6a` | Merge main (v0.9.7.2 squash) into the branch |
| S | `0a37eb5d7f` | Merge main (v0.9.7.3 squash) into the branch |
| S | `514d333d3b` | Work order: v0.9.8 nameplate health and the Tables (blackjack, hold'em) |
| S | `815520dfb8` | Work order: record Big U's round-1 decisions; Tables first; round-2 questions |
| S | `859e01b8d0` | Work order: round-2 decisions (straight shards, side bet as asked, unlimited top-ups); lean test plan |
| S | `820280b31b` | v0.9.8: THE TABLES (Blackjack and Texas Hold'em for shards) |
| DM | `1b2df63db6` | v0.9.8: THE TABLES (Blackjack and Texas Hold'em for shards) (#20) |
| S | `58c74e880c` | Merge main (v0.9.8 squash) into the branch |
| S | `d2b4c22181` | Account bonus: 250 shards for every account, now and on sign-up (applied live) |
| S | `c1a208da30` | Record Big U's 1,000-shard gift to three players (applied live) |
| S | `e7e054ed9a` | v0.9.8.1: Tables fixes: host starts, no clock in a hand, 60 s between hands, clearer screens |
| DM | `7ea9089a41` | v0.9.8.1: Tables fixes (host starts, no clock in a hand, 60 s between hands, clearer screens) (#21) |
| S | `f3c411b2ad` | Work order: v0.9.8.2 animated menu backgrounds on every page |
| S | `257eeb8c3f` | v0.9.8.2: animated menu backgrounds move on every page |
| S | `f2b55ad43b` | v0.9.8.2: keep the Locker fast with the animated background (3/4-res phone background, figure and tracer dirty boxes) |
| S | `278ffd0695` | Merge main (v0.9.8.1 squash) into the branch |
| DM | `dbb4302707` | v0.9.8.2: animated menu backgrounds on every page (and a faster Locker) (#22) |
| S | `f769861887` | Work order: v0.9.8.3 Frostpeak cliff clipping into the stairs (left side) |
| S | `8f87b1471e` | v0.9.8.3: Frostpeak cliffs stop clipping into the stairs; handrails and cliff texture |
| S | `0557fd891e` | Merge main (v0.9.8.2 squash) into the branch |
| DM | `92407ca581` | v0.9.8.3: Frostpeak cliffs stop clipping into the stairs (plus handrails and cliff texture) (#23) |
| S | `13c5fce8d0` | v0.9.9: health above heads; the top-left health panel is gone during matches |
| S | `4a0aac2ba8` | Merge main (v0.9.8.3 squash) into the branch |
| DM | `04da6b7c6d` | v0.9.9: health above heads; the top-left health panel is gone during matches (#24) |
| DM | `146e7403cb` | Faster test suite: parallel runner, tags, and condition waits instead of fixed pauses (#25) |

### 2026-10-05

| Line | Commit | Recorded update |
|---|---|---|
| S | `0b58ab5065` | Test runner: parallel suite with tags, stale-build guard, failed/changed re-runs |
| S | `1a641fde05` | Tests wait for conditions instead of fixed pauses (validation run in progress) |
| S | `aced053b3f` | Rebuild (frame counter for the debug ready flag) |
| S | `beb475323b` | controller test: wait for the game to find the fake controller (it scans once a second) instead of a fixed pause |
| S | `81308e4c98` | presentation_network: wait for the remote pose to settle instead of a fixed 0.55 s (failed under parallel load) |
| S | `630c9a1410` | STATUS: test suite speed-up |
| S | `01e02aaf8b` | Merge main (v0.9.9 squash) into the branch |
| S | `148974a1eb` | Work order v0.10.0: the casino map and roulette (awaiting decisions C1-C12) |
| S | `a6483b40f9` | Work order v0.10.0: Big U's decisions C1-C12 (American wheel, walk-only, always no limit, 3D dealers, THE PALISADE FALLS CASINO) |
| S | `7d31d1136a` | Work order v0.10.0: audit findings A1-A14 folded in; fair-play ticket; Hold'em folded-hand reveal bug (F1 open) |
| S | `960964d476` | v0.9.9.1: Hold'em no longer reveals folded hands (the deck stays in the server's hand log) |
| S | `d9410cdc23` | Merge main (test-suite squash) into the branch |
| DM | `7fa1325095` | v0.9.9.1: Hold'em no longer reveals folded hands (hotfix) + casino work order (#26) |
| S | `b85fba0cea` | v0.10.0 server: roulette (American, always no limit), player seeds and committed server seeds, per-card fingerprints, room seating, hand history, daily books check |
| S | `5251d4c41b` | v0.10.0 casino map (WIP): THE PALISADE FALLS CASINO layout, art, neon, dealers, seating hooks; rooms migration; yard-28 seat field |
| S | `3b2b89c8d6` | v0.10.0 casino: walk up and sit (E / SIT), the table sheet, roulette board and wheel, peek, hand history with the in-browser check, house rules, the TABLES front door; casino_map test, tables_ui rewritten |
| S | `1942189354` | v0.10.0: STATUS, evidence, work-order corrections (A6, the edge tolerance), footer; the winning number lights up on the board once the spin lands |
| S | `129d879b7b` | v0.10.0 roulette: taps can't be lost (bets go down on release; the board isn't rebuilt when nothing changed) and a poll answered from before your tap no longer wipes it; tables_ui: the highlight waits for the ball, exact books check, no stale-view clicks |
| S | `4cff89da66` | Merge main (v0.9.9.1 squash) into the branch |
| S | `b5844a1239` | tables: a full table refuses a seat again (the check had slipped into a comment, so it would take a buy-in for a seat that doesn't exist); roulette_engine covers it |
| S | `b463f1e797` | STATUS: v0.10.0 deployed |
| DM | `0b74003e54` | v0.10.0: THE PALISADE FALLS CASINO (#27) |
| DM | `c7d54ce1d2` | casino ambience |
| DM | `dfb2be6656` | Record gift of 750 shards to lopoke89 (applied live) |
| DM | `b4eb3096e0` | Casino playlist: 11 ambience tracks, casino only, true shuffle with 5 s crossfades |
| DM | `ca90257131` | v0.10.1: version footer and STATUS for the casino playlist |

### 2026-10-06

| Line | Commit | Recorded update |
|---|---|---|
| DM | `8a2f5b80ed` | Work order: casino expansion (Craps, Baccarat, slots, Plinko) and result review, revised for v0.10.1 |
| DM | `fba66b9af7` | v0.11.0 (WIP) server: baccarat, craps, slots and Plinko engines; result review timing and receipts; stations, operation ids and one-seat-per-account in the transaction |
| DM | `6b7f2216ed` | v0.11.0 (WIP) backend tests: casino_server (operation ids, stations, seat races, craps roll-out, baccarat disclosure, books); schema.sql refreshed through v0.11.0 and the restore checks the casino |
| DM | `ae68869a38` | v0.11.0 (WIP) client: craps and baccarat tables, sixteen playable slot cabinets and a Plinko board on the casino floor; their sheets and reveal animations; the result review and receipt for every game; LAST RESULT; operation ids; history CHECK for the new games; yard-29 |
| DM | `29ad4c335e` | v0.11.0 candidate: rules and math report, deploy and rollback plan, STATUS, footer v0.11.0, evidence (screenshots, perf vs v0.10.1, test outputs); v090 and controller test expectations brought up to date |
| DM | `7fff4b8a1a` | v0.11.0 deployed: migration (in two parts, with a backup schema), tables function version 9, main at 29ad4c3 |
| DM | `f97149fcd5` | v0.11.0 deploy record: the site went live at 03:22 UTC (Pages run 84); what's left (next-day books check, delete tables-staging, drop the backup schema) |
| DM | `81b115b7b1` | v0.10.3: relabel the casino release (was v0.11.0) and fix the Plinko ball freezing mid-drop |
| DM | `ef88512a18` | v0.10.3: the Plinko evidence from the ball-tracking run; STATUS records the regression run (45/46) and that blackout_network's intermittent failure predates this release |
| DM | `493d31a483` | v0.10.3 deploy record: tables version 11 (comment-only, byte-identical), the version 10 deployed outside this session, the migration history row renamed |
| DM | `9ea6a47775` | Deploy record: Pages built nothing for pushes that moved main and the branch together; push main on its own |
| DM | `f71417f22c` | v0.10.3 live at 04:28 UTC (Pages run 85): footer v0.10.3 and the Plinko fix |
| DM | `76b5c90bb5` | v0.10.4 |

### 2026-10-08

| Line | Commit | Recorded update |
|---|---|---|
| S | `39da600f3d` | Add persistent casino staging server and fenced transactions |
| S | `901b3e3ae9` | Initialize isolated casino staging and record live access checks |
| S | `a925454fbe` | Support rotatable Supabase server keys in casino REST adapter |
| S | `a42d17a91b` | Verify real staging casino accounts and record deployment handoff |
| S | `b0476cefd5` | Publish casino identities before movement during slow joins |
| S | `70556d6143` | Handle empty recovery RPC responses and exercise all live casino games |
| S | `65ba8db6c5` | Record verified Render deployment and live casino settlement evidence |
| S | `0874ae40ea` | Measure casino capacity and coalesce slow movement receivers |
| S | `897e1eb437` | Bound controller refresh latency and reduce movement overhead |
| S | `731e6f7d03` | Confirm committed casino seats and preserve pending cash-outs |
| S | `3cb3cecec9` | Record release gates, screen evidence and Free capacity failure |
| DM | `10c629ef25` | Relay player-hosted casino lobbies through Render Free |
| DM | `0f7a9a0dea` | Verify Free relay and serialize account verification |
| DM | `08a20fdca4` | Complete Free casino relay release verification |
| DM | `55da1b3cac` | Publish v0.10.5 player-hosted casino relay |
| DM | `035a242700` | Record final relay staging and production configuration |
| DM | `4902668143` | Record verified public v0.10.5 relay release |

### 2026-10-09

| Line | Commit | Recorded update |
|---|---|---|
| DM | `5791cf3003` | Fund SLIM from settled casino net losses with a persistent wallet |
| DM | `814908c406` | Keep casino relay tokens current and allow two minutes to reconnect |

### 2026-10-10

| Line | Commit | Recorded update |
|---|---|---|
| DM | `121028a524` | v0.10.7: close the casino state leak (own-name request dispatch), heads-up Hold'em with SLIM, centred baccarat/craps chips |

### 2026-10-11

| Line | Commit | Recorded update |
|---|---|---|
| DM | `96e65ecff4` | v0.10.8: casino sounds for winning and losing, a fanfare for big wins |
| DM | `4c2676972c` | v0.10.9: widen the casino table panel to 40% of the screen on desktop |
| R | `400b593d3a` | On main: v0.10.10 reconnect grace (120s, RECONNECTING countdown) - not shipped |
| R | `a004cfa1a1` | index on main: 4c26769 v0.10.9: widen the casino table panel to 40% of the screen on desktop |

### 2026-10-13

| Line | Commit | Recorded update |
|---|---|---|
| DM | `d6f4771aa1` | Godot conversion blueprint, revised to v0.10.9 |
| DM | `0ba07fc5a8` | Godot blueprint: record the owner's Oct 13 decisions (v0.10.9 target, Windows + Steam/Epic, browser/standalone cross-play, casino relay; DEF-02/03 accepted) |
| DM | `61c72ced23` | Blueprint: tables-staging neutralised (v3 inert stub, no DB access, JWT required) |

### 2026-10-14

| Line | Commit | Recorded update |
|---|---|---|
| DM | `a3956add24` | Godot client: Phase 1 slice (Yard, Soldier, building, riflemen raids) |
| DM | `447429ba17` | Godot client: all seven raider types, Delgado's AI, sound and music |
| DM | `51802fb493` | Godot client: the Yard's bosses and the armory |
| DM | `edc7390e36` | Godot client: ten more bosses and the skill tree |
| DM | `7807b12cec` | Godot port status report against the blueprint |
| DM | `e8f77164aa` | Godot client: Sniper, Grenadier and Quartermaster |
| DM | `9fa64ab3e2` | Godot client: maps (Riverbend, Quarry, Frostpeak, XL) and modes |
| DM | `08a9ebd171` | Godot client: Operation Whiteout campaign |
| DM | `13e0cb6356` | Godot client: City Black Out, the city, ground chunks |
| DM | `6c2a82402f` | Godot client: presentation |
| DM | `d6b49d4daa` | Godot client: menus, settings and input |
| DM | `995f34802b` | Port status: presentation, menus and input are in |

### 2026-10-15

| Line | Commit | Recorded update |
|---|---|---|
| DM | `93778004d0` | Godot client: cosmetics catalog and the locker |
| DM | `f6786f6ff9` | Godot client: the wardrobe figure, outfit looks and auras |
| DM | `07589dcb1b` | Godot client: tracers, kill effects and their sounds |
| R | `d5f52cb3e1` | Add complete 3D model library with portable GLB exports |
| A | `3b9662d9dc` | Add complete Palisade 3D asset library |
| A | `e3ad1c64e4` | Refine all tracers as bullets with source-matched runtime trails |
| A | `6f2ade8988` | Rig and animate the complete character collection with modular loadouts |

### 2026-10-17

| Line | Commit | Recorded update |
|---|---|---|
| DM | `335ff3c5f9` | Godot client: the 78 lobby backgrounds |
| DM | `33be6ff1dc` | Godot client: the Locker and case openings |
| DM | `6080196419` | Port status and README: cosmetics are in |
| DM | `b6e4b88f11` | Godot client: accounts on the browser's Supabase project |
| DM | `b88711d0a7` | Godot client: a multi-player sim, Base Battle and Free-for-all, PeerJS transport |
| DM | `3e0874cba6` | Godot client: the yard-29 online protocol (host and guest), PvP rewards |
| DM | `15996e57e7` | Godot client: online play in the game, cross-play with the browser |
| DM | `5498573658` | Godot client: PvP HUD and stakes, the lobby's size, spectating after evac |
| DM | `3db9fdea86` | Godot client: friends, invitations and the open games list |
| DM | `6a0e078a93` | Godot client: the casino floor |
| A | `7c11ceee4f` | Add comprehensive Godot implementation blueprint and tested integration recipes |
| DM | `d0b9609a0d` | Godot client: the Windows export preset and build script; the menu, finale and casino music files |
| DM | `76381e5cfe` | Godot client: best runs and the save backup, in the browser's save-code format |
| DM | `357d86d44a` | Godot client: a Reduce motion setting, a quiet boot screen |
| DM | `44725e1c62` | Godot client: a guest's room session survives a restart for an hour, so the host restores their kit |
| DM | `283e5e6e60` | Godot client tests: PvP cross-play (Godot hosts a Free-for-all, the browser hosts a Base Battle) |
| DM | `b1675c8724` | Godot client: leaving a run early pays what was held; a run cut short by a crash pays at next start |
| DM | `e46082c572` | Godot client: join browser-hosted casino lobbies (R codes) over the casino relay |
| DM | `78c69c63fe` | Godot README: online play, friends, saves and backup, the Windows build |
| DM | `afc24051a4` | Godot client: the casino's seven table games, and the menu, finale and casino music |
| DM | `64a5444c45` | Godot docs: the casino, online and music in the README; the port status brought up to date |
| DM | `6f33bf0115` | Ignore the Windows build output (export/) |
| DM | `ae68007ee6` | Casino relay: let in the desktop game, which sends no Origin |
| DM | `bc9b3a3742` | Godot desktop port, and the casino relay admits the desktop game (#30) |
| DM | `cc9a34245e` | Godot casino: stand up from a seat left behind on an earlier visit before sitting |
| DM | `b43e0375fe` | Godot casino: stand up from a seat left behind before sitting (#31) |
| DM | `b8affae53b` | Godot docs: rooms hold up to six players (as the game and the browser enforce), not four |
| A | `75540237eb` | Add standalone weapon models and per-character attach profiles |
| DM | `6628ddf0ec` | The back roll for every class, in the browser and the desktop game (v0.11.0, protocol yard-30) |
| DM | `858ca8b29e` | Godot tests: the roll screenshot script's uid |
| DM | `0111180122` | Site build v0.11.0: the back roll (protocol yard-30) |
| DM | `a0fd0ae99d` | v0.11.0: the back roll for every class (#32) |
| D | `20aefd643f` | Godot: the 3D lobby and Locker with the model library |
| D | `6e08a31bc8` | Ignore agent worktrees |
| D | `dbf17daa4c` | Godot 3D view, checkpoint 1: the people in the game from the model library |
| D | `e50f8a7c0a` | Godot menus: the browser's desktop shell and PLAY page |
| D | `3c889b05d5` | Godot 3D view, checkpoint 2: the world in 3D |
| D | `c8967f37de` | Godot 3D view, checkpoint 3: effects in 3D |

### 2026-10-18

| Line | Commit | Recorded update |
|---|---|---|
| D | `81ed81f789` | Godot menus: the Locker, the case opening and the armory in the browser's look |
| D | `e7415a8b38` | Godot 3D view, checkpoint 4: performance, quality knobs, docs |
| D | `5c5f725ec9` | Merge branch 'worktree-agent-af0cdbacbf6c0f609' into claude/nice-brahmagupta-dm3mx6 |
| D | `84c75a5e85` | Merge branch 'worktree-agent-abb28fc11beb2425f' into claude/nice-brahmagupta-dm3mx6 |
| D | `b59291fcc4` | client_test: find the Locker inside the menu shell |
| D | `6c449c87e9` | Merge remote-tracking branch 'origin/claude/nice-brahmagupta-dm3mx6' into claude/palisade-godot-milestones-ggzdpn |
| D | `5136c618bf` | Godot hub menu: the browser's background, stage framing and Locker buttons |
| D | `0821e5e3c3` | Godot settings: display mode, window size and FPS limit |
| D | `6925928c58` | Godot settings: a GRAPHICS card for the 3D view |
| D | `8a191a15b6` | Godot: a check for the Windows build, from its own pack |

### 2026-10-19

| Line | Commit | Recorded update |
|---|---|---|
| D | `fd3584097e` | Godot: animated skins keep their effects on the 3D models |
| D | `cb39266943` | Godot: ENTER THE CASINO opens an online casino room |
| D | `f737305b3a` | Stage 7: roll the way you're moving, in the browser and Godot |
| D | `c5fde154a0` | Stage 8: Windows build with Stages 5–7, checked from its own pack |
| DM | `8078859218` | v0.11.1: roll the way you're moving (browser) |
| DM | `f13c745a5c` | Site build v0.11.1: roll the way you're moving |
| D | `52c659b3f5` | Handoff: the v0.11.1 website release is built and tested, not yet on main |
| D | `122e46ee6d` | Handoff: website v0.11.1 is live |

### 2026-10-24

| Line | Commit | Recorded update |
|---|---|---|
| D | `e9a1b94052` | Stage 9: playtest results and the plan for the in-game HUD |

### 2026-11-02

| Line | Commit | Recorded update |
|---|---|---|
| D | `7e1d1409e2` | Stage 10 (HUD H1): the phase box and tip, built as the browser builds them |
| D | `6920b4dc94` | Handoff: Stage 10 (HUD H1) and its verification |
| D | `3b261b5463` | Stage 11 (HUD H2): the build kit, built as the browser builds it |
| D | `868e860a70` | Handoff: Stage 11 (HUD H2) and its verification |
| D | `66a8d1e1ec` | Stage 12 (HUD H3): the key bar, banners, kill feed and boss bars, as the browser's |
| D | `13230058e0` | Handoff: Stage 12 (HUD H3) and its verification |
| D | `c334519518` | Stage 13 (HUD H4): the mini-map, chat, NEXT LIFE AS and the casino's SIT |
| D | `004b7ba96d` | Stage 13: Windows build checked from its pack (the HUD too); handoff |
| D | `b9c3377d9d` | Black Out flow field: flow_to 3x faster, same fields |
| D | `3d44185804` | 2D lights: visible bounds from this frame, not the last |
| D | `19db17a941` | Black Out: POI flow fields a step after the stake's |
| D | `37d485c661` | Raiders' push-apart: far pairs passed over first, same pushes |
| D | `96f6305238` | Characters: each look's skinned pieces merged into one mesh |

### 2026-11-03

| Line | Commit | Recorded update |
|---|---|---|
| D | `353857a59c` | 3D view update: walls, props, ghost, decals and particles do less per frame |
| D | `23f8eb9693` | Sim: raiders' path, collision and medic helpers read the tables off Frost |
| D | `9482b58978` | Characters: each look's body drawn over texture arrays |
| D | `0983efa486` | Fades: see-through copies of the materials, as the renderer ignores transparency |
| D | `a2e6b80fcf` | HUD and night light: key bar, mini-map and light scan do less per frame |
| D | `457a7daeb4` | Black Out: flow-field rebuilds in play on worker threads |
| D | `1fd02612d4` | Black Out field ahead, HUD layout on change, faster iso() |
| D | `d2fb034985` | Work order: THE UNDERSTRIP, a dungeon-crawler mode (browser first) |

### 2026-11-04

| Line | Commit | Recorded update |
|---|---|---|
| DM | `0d401e2125` | THE UNDERSTRIP M0: decisions, mood boards, region 1 room kit, boss sheets, tables |
| DM | `8d1a39297c` | Understrip plans: the room kit picture moves to its own images folder |
| DM | `2c3a15ea8f` | Understrip M1: the seeded level generator |
| DM | `58e3ff0b36` | Understrip M1: the mode, the tunnels' look and the Pit Boss |
| DM | `3689b1fbbf` | Understrip M1 done: co-op test, trader screen, music, settings, report |
| DM | `9aab69644a` | Understrip M2: second weapons, loot, perks, relics and elites |
| DM | `81b107cbcb` | Understrip M3: Shelter 7, Area 67 and their bosses |
| DM | `3fc7bc4c29` | Understrip M3: the UNDERSTRIP CASE, its 30 items and the server work |
| DM | `c3ffbecd4a` | Note the pending UNDERSTRIP migration for whoever deploys it |
| DM | `05a62e23c7` | Understrip M4: help, accessibility, the hum, balance and the budgets |
| DM | `29807d8d8d` | Site build v0.12.0: THE UNDERSTRIP (not merged) |
| DM | `3dec72de33` | v0.12.0: THE UNDERSTRIP (release prepared; not merged) |
| DM | `4421fa9c6d` | Note what's still open for THE UNDERSTRIP |
| DM | `600bf32dfd` | v0.12.0: THE UNDERSTRIP (#34) |
| DM | `04698167ba` | v0.12.1: THE UNDERSTRIP playtest pass (light, colour, ammo) |
| DM | `b67fe67209` | v0.12.1: THE UNDERSTRIP playtest pass (#35) |
| DM | `39b92a9d59` | v0.12.2: big maps don't draw raiders off the screen (#36) |
| DM | `8d6d2ee5fc` | v0.12.2: big maps don't draw raiders off the screen |
| DM | `16e5e49a22` | v0.12.3: Understrip rewards scale with depth; M0 sign-offs done |
| DM | `25e725e299` | Merge pull request #37 from lopoke89-ops/understrip-signoffs |
| A | `ae16dbe7ba` | THE UNDERSTRIP: case skins, headgear, tracers and the mode's bosses |
| S | `7bbf7cc6a0` | Godot (2D line): the UNDERSTRIP CASE and v0.11.1's roll; the port plan |
| A | `238a02fd15` | THE UNDERSTRIP on weapons-v1: case skins, headgear, tracers and bosses |
| D | `e7ee057013` | Godot 3D: merge v0.12.3 and THE UNDERSTRIP's G1 and G2 (region 1 playable solo) |
| D | `8af151740a` | Godot 3D: finish THE UNDERSTRIP's G2 (props, region 1 look, darkness, HUD) |
| D | `534639dca9` | Godot 3D: THE UNDERSTRIP's G3, G4 and G5 (a whole run, online, rewards) |
| A | `2852ba9ace` | The Visitor (boss): separate eyes and sculpted ribs |
| D | `e60164acba` | Art: the reworked Visitor (library 2852ba9) |
| M | `ae5edfc065` | v0.12.4: Understrip bosses are tougher, each 50% more than the last |
| M | `36c2ff443b` | Merge pull request #38 from lopoke89-ops/understrip-boss-hp |
| D | `6ead00d3f6` | Understrip bosses tougher, as the browser's v0.12.4 |

### 2026-11-11

| Line | Commit | Recorded update |
|---|---|---|
| M | `c516d26ca5` | v0.12.5: Understrip bosses 2,370 / 8,000 / 25,000 / 50,000; the Visitor calls in help |
| D | `a5e0bc6425` | Godot 3D: Understrip v0.12.5 bosses, new weapons, join fix, menu shutdown fix |
| M | `6338971d72` | Merge pull request #39 from lopoke89-ops/understrip-boss-hp2 |
| D | `4aff8f3f9e` | Cross-play test: drop the drone pack on open floor |

### 2026-11-12

| Line | Commit | Recorded update |
|---|---|---|
| D | `a08ef40a04` | Add the desktop 3D environments guide for modeling, design, dressing and perf work |
| D | `46b58edc72` | Living World stage 0: audit, baseline and the City Black Out neon prototype |

### 2026-11-13

| Line | Commit | Recorded update |
|---|---|---|
| D | `53325fff14` | Understrip 3D: rebuild the tunnel view only when it changes |
| D | `4cc01e341d` | Living World: set dressing for the Understrip and the four co-op maps |
| D | `4548d46483` | Living World: set dressing for the casino |

### 2026-11-17

| Line | Commit | Recorded update |
|---|---|---|
| D | `d942fee593` | Browser: treat Edge on Xbox as a TV with a controller, not a touch phone |
| M | `04b243ada7` | Merge pull request #40 from lopoke89-ops/xbox-edge-controls |
| M | `9434e9231e` | Browser: treat Edge on Xbox as a TV with a controller, not a touch phone |

### 2026-11-30

| Line | Commit | Recorded update |
|---|---|---|
| M | `03e129707f` | Recover invalid account sessions without discarding local saves |

### 2026-12-03

| Line | Commit | Recorded update |
|---|---|---|
| M | `299cdfdfee` | Merge pull request #41 from lopoke89-ops/xbox-device-memory |
| M | `4bfccd04dc` | Xbox: recognise the console without "Xbox" in the UA, drop touch, cut memory |

### 2026-12-04

| Line | Commit | Recorded update |
|---|---|---|
| M | `fc273e8e8f` | Housekeeping after the UNDERSTRIP releases (docs and snapshots only) |
| M | `e6161c1c3f` | Merge pull request #42 from lopoke89-ops/understrip-housekeeping |

### 2026-12-16

| Line | Commit | Recorded update |
|---|---|---|
| D | `96ef5b5617` | Godot: avoid rebuilding the Custodian hall on door changes and stabilize Locker layout |

### 2026-12-24

| Line | Commit | Recorded update |
|---|---|---|
| D | `828cf5c2be` | Godot: graphics overhaul for the Yard and the Understrip, first and third person views |
| D | `c91968d7fb` | Godot: release the shared Astra art when the game closes |
| D | `b2d4a9be2d` | Astra: Blender sources, art generators, audit and Yard plans |

### 2026-12-25

| Line | Commit | Recorded update |
|---|---|---|
| S | `d83dcd42dc` | v0.12.6: recorded sound effects, placed left and right |
| S | `5579b92b56` | Desktop: the recorded sounds, placed left and right |
| S | `7e29d878ff` | v0.12.7: hits you can feel, and the character painters keep working |
| D | `20e071e43c` | Agent note: work on the Godot build, not the browser game |
| D | `1a89f7c1b3` | Desktop: the recorded sounds, placed left and right |
| S | `393ea07578` | v0.12.8: raiders move like people |
| D | `44b414b2f4` | Godot: sounds follow the first and third person cameras; recorded footsteps |
| M | `7d03646e13` | Agent note: work on the Godot build, not the browser game |
| D | `a1aa43cf01` | Godot 3D: no single-frame stalls when a raid brings on something new |
| D | `740b6315b4` | Merge claude/godot-yard-hitches: no single-frame stalls in Yard raids |
| D | `c00c2d60f3` | Agent note: the Yard raid stutter is fixed |
| M | `dd03251c4e` | Agent note: the Yard raid stutter is fixed |

### 2026-12-26

| Line | Commit | Recorded update |
|---|---|---|
| D | `d54bea8635` | Godot 3D: kill effects and tracers in first and third person; armed raiders after a shield breaks |
| D | `fb7977f87f` | Godot: boss warnings in first and third person, no F6 stall, no crash from Area 67's hum |
| D | `4fbd3ab326` | Docs: the project bible, the note telling agents to read it, and Astra's next assignment |

### 2026-12-27

| Line | Commit | Recorded update |
|---|---|---|
| A | `745b578947` | Astra: five 3D kill effects and the 44-piece environment library |
| D | `b5c230e954` | Godot 3D: Riverbend and Ashfall Quarry in the new look, and five modelled kill effects |
| D | `79b04d3450` | Docs: the bible records the performance work, Astra's phases and Quarry's approval |
| D | `fcbb6699bc` | Godot 3D: no first-use hitch online or in a flood, a map benchmark, and asset kits |
| M | `1c05ea3034` | v0.12.6: real sounds, hits you can feel, raiders that move like people |
| M | `8e3e0de86f` | v0.12.7: web and desktop players in one room, both ways |
| D | `2f5de616a8` | Cross-play with the browser, both ways, in every mode |
| M | `5eb7b61130` | v0.12.8: fixed phone combat controls and folding build strip |
| A | `7b307dc2b6` | Expand environment library to 56 pieces with expedition and city sets |
| D | `b53151a6df` | Godot 3D: Frostpeak, winter campaign and City Black Out environment kits |
| A | `7500957913` | Astra: five 3D kill effects and the 44-piece environment library |
| A | `e4150ce9bc` | Expand environment library to 56 pieces with expedition and city sets |
| D | `cb509f9dc5` | Merge Astra's 3D finishers, improved raid maps and City into desktop cross-play |
| D | `4f06336c4f` | Record mobile playtest release and desktop integration checks |

### 2026-12-28

| Line | Commit | Recorded update |
|---|---|---|
| S | `95ad07f27e` | Phone UI Stages 4-6: top HUD, mode screens and menus |
