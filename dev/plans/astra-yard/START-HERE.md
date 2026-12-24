# PALISADE · The Version 4 work order

Issued 16 December 2026 for Big U. Desktop graphics only. **The look is approved. The engine implementation, renderer migration, purchases, commits and releases have separate gates.** Work one reviewable step at a time. Big U wants to control usage. Finish the current step, show the evidence and stop.

![Version 4 · approved visual direction for The Yard](version-4.png)

## Give the next agent this assignment

> You are the technical artist responsible for PALISADE. Read START-HERE.md, blender-production.md, world-atlas.md and acceptance.md in dev/plans/astra-yard. Open version-4.png and current.png full size. Compare the original camera before modeling. Use asset-register.json to find exact IDs and source banks. Read the live code at every named hook before editing. Follow Big U's latest instruction first. If asked to begin the redesign, perform **B01 only** as described below, then stop. If asked for planning only, leave source and game files alone. Never treat this document as blanket permission to execute the backlog.
>
> Your deliverable is an original, editable, repeatable 3D asset that works from PALISADE's camera. A generated picture, a texture pasted across the map or a polished orbit render cannot pass the game review. Preserve the original projection, controls, grid, collision, sight, navigation, gameplay, network data, inventory and 2D fallbacks. Keep every change reversible. Report a failure where it occurs. Do not trade away a gameplay cue to make a frame attractive.

## The decision that must survive tomorrow

|Component|Big U's selection|Observable result|
|---|---|---|
|Trees and vegetation|3|Irregular individual sprays and gaps, visible bark and a dark understory. No repeating cone skirts.|
|Soil and mud|3|Compressed wet wheel paths, granular shoulder, broken sky glints, human-scale traffic wear.|
|Light and shadows|2|Warm top planes, short-to-medium soft-edged shadows. The light reveals the game board.|
|Characters|1.5 leaning toward 2|Recognizable compact bodies, larger heads, planted boots, articulated limbs. Keep the original proportions legible.|
|Construction and resources|2|Beveled graphic volumes. A player distinguishes wood, clay and metal before seeing a label.|
|Build grid|2|Fine, continuous, calmly contrasting, exactly snapped to the live cells.|
|Color|2|Honey, terracotta, evergreen, cool steel. Preserve saturated team cues.|
|Atmosphere|2.5 leaning toward 2|Cool depth between trunks, thin motion near the perimeter, clear air over the action.|
|Readability|2|Actor, threat, objective, resource, decoration in that order.|

**Resolve contradictions this way.** Version 4 controls the art. The current game controls all coordinates, counts, timing, legal states and information visibility. The concept omits the HUD, invents some tracks and boxes, and can change spacing. Never spawn its extra objects or infer a new game rule. Image 3's muted grade and long shadows are superseded. Use its forest and ground as close studies. The earlier renderer recommendation is a proposal. No default backend change. Keep Blender-first authoring independent of that decision.

[Current game](current.png) · [Middle direction](middle.png) · [Natural surfaces](dusk.png) · [Approved target](version-4.png) · [Interactive comparison](compare.html) · [One-page art bible](index.html) · [Renderer decision](renderer-decision.md)

## Where to work

Start at C:/Users/lopok/Documents/Palisade. The parent is a workspace containing multiple repositories. Recheck git status, branch, origin, HEAD and local instructions in each intended checkout. These are the observed anchors, not permission to reset either tree.

|Role|Location and baseline|
|---|---|
|Desktop|godot-understrip-integration on codex/understrip-integration, 96ef5b5. Godot project in godot, 4.7.2, game 0.12.5, gl_compatibility.|
|Authoring|model-library-github on understrip-on-weapons, 2852ba9aceb8cd69babbbc28b4aa203c8e6fdf06. Work under art/3d. Verify against godot/palisade_art/LIBRARY.txt. The similarly named model-library-worktree is a different revision.|
|Browser|Separate JS Canvas 2D client on main. No root site rebuild, no Pages deployment, no automatic 3D conversion.|
|Proof|bench/astra and bench/living outside Git. New runs in unique bench/astra/v4/<ticket>/<run> directories. Keep isolated saves and backups out of the evidence bundle.|
|Programs|Blender 5.2 at C:/Program Files/Blender Foundation/Blender 5.2/blender.exe. Godot console under bench/godot. Verify installed versions. No plugin required to begin.|

**Measured inventory.** The paired libraries have 442 matching GLBs by SHA-256. There are 427 main catalog records, eight separate equipment entries, one utility and six fitted variants. 436 catalog checksums matched. Six variants are mapped through fit overrides. The manifest clip names match all 163 rigged exports and total 4,662 entries. The older animation guide describes a smaller roster. This verifies file identity and names, not artistic quality, provenance clearance, bone binding or runtime playback. The searchable register lists every file. Procedural world geometry has a separate conversion plan in the atlas.

## First assignment · B01 · Wood and scale

**Why wood first.** One lumber layer tests the real tile size, warm top and cool side separation, material response, socket-free pivot, resource depletion and isometric legibility. It is small enough to reject cheaply. The first model review should answer whether this looks like PALISADE at actual play size.

1. Confirm current checkout and pinned library. Inspect V3World._node and _props, View3D constants, IsoView.resize and the Yard screenshots. Record any drift. Do not run a suite or start a renderer test.
2. Create an isolated, original Blender look study of one timber layer, using the worked recipe in the production manual. Include the existing stake as a simple scale proxy, a neutral ground plane, a grid proxy and a one-tile measuring frame. Keep proxies out of exports.
3. Save a before proxy matching the current box dimensions and a candidate in the same fixed scene. Render both at 1920×1080 and the far-zoom crop at native pixels. Show a neutral material view, dusk, and wireframe. No AI-generated geometry. Produce a 1-layer and a stacked view without creating new game states.
4. Save an editable .blend, repeatable source or build notes, texture sources, a candidate GLB, inventory and comparisons under **new** paths in the library development area. Examples below. No overwrites. A candidate is allowed to remain in staging awaiting review.
5. Re-import the candidate into a blank Blender scene. Check bounds, material slots, shading and axis with an asymmetric marker. Report visible pixel footprint, triangles, surfaces and texture sizes. Mark Godot timing and sim parity pending while the game is untouched. Never report a Blender render as a game result.
6. Show Big U the two gameplay-size crops first. State the exact compromise and next decision. **Stop.** No tree pack, character overhaul, runtime sync or renderer switch in B01.

Suggested paths relative to the model library root:

~~~text
art/3d/source/astra/yard/yard_timber_A_v001.blend
art/3d/tools/astra/yard_timber.py           (if generated)
art/3d/textures/astra/timber_A/             (editable maps and bake notes)
art/3d/verification/astra/B01/               (provenance, counts, screenshots)
art/3d/staging/astra/B01/yard_timber_A.glb  (candidate only)
~~~

These are proposed paths. Verify ignore rules and path collisions. Store the working copy even if a preview folder is ignored. Never quietly lose editable sources.

## Sequence after B01

Each row is a separate decision. If a row spans multiple assets, submit one representative before the family. Reopen the latest approved evidence when starting. A failed test stays on the same ticket.

|Ticket|Work and review output|Hold point|
|---|---|---|
|B02|Original pine, dead snag, base cover and far silhouette. Show crown gaps and actor overlap at the near fence.|Approve tree construction and overdraw plan.|
|B03|One modular ground patch with wet and dry variants, wheel path, boot scuff and grid alignment. Show repeated 4×4 tiles.|Approve surface scale, contrast and repetition.|
|B04|Assemble the Yard reference corner in Blender with timber, stake proxy, fence, bench light, boundary, soil and foliage. Include the real camera and a top-down footprint drawing.|Approve the combined visual language. No automatic production roster.|
|R01|Only with explicit permission, compare the unchanged Yard in isolated Compatibility and Forward+ Vulkan launches. Review driver, color, frame delivery and size implications.|Approval for a trial is distinct from migrating defaults or releasing.|
|Y01–Y04|One switch at a time in the test slice. First timber and scale, then ground, then forest and fence, then light and grade. Retain current runtime defaults outside the slice.|A paired proof pack for each. Stop at each important step.|
|Y05|AA, weather and combat readability. Compare old and new fixed-frame views and matched 30-second motion. Include performance verdict and outstanding renderer/vendor decisions.|Big U approves or rejects the actual in-engine Yard.|
|H01–H03|After the slice, one Soldier, one standard raider, one original equipment appearance on existing sockets. Prove wardrobe and animation contracts.|Hero pipeline review before conversion at scale.|
|H04 onward|Class by class, Delgado, enemy families, bosses, build families, cosmetics and effects. Migrate by stable IDs, retain reversible fallbacks.|No bulk regeneration from an unapproved example.|
|M01 onward|Finish Yard variants, then Riverbend, Quarry, Frostpeak, campaign transitions, City, Understrip levels 1–10, casino, PvP layouts, menus and Locker. One map or level per review.|Weather, life and reactive damage follow each approved base look as separate passes.|

## Non-negotiable working rules

- Ask before every commit in either repository. Push only when requested. Keep authoring and integration commits separate. Never deploy, change servers, Supabase, auth, live inventory or accounts. No passwords, tokens, shopping or unapproved paid tools. No auto-installers.
- Never overwrite Palisade.exe or the Latest Godot Build directory. Never delete unowned folders. Save backups and isolated APPDATA precede Godot testing. Never run long full suites without asking. Use short targeted tests first. No simultaneous heavy jobs.
- Original work only. No borrowed games, logos, real brands, likenesses, real casino identities or agency insignia. Log origin for every mesh, texture, pose and reference. A matching hash does not prove rights. Flag ambiguous legacy content for Big U and preserve entitlements.
- No changes to simulation, RNG consumption, movement, timers, collision, sight, bullets, pathing, economy, serialization or network state. Sim state is the only authority. Use local deterministic hashes for decorative variation. Never consume match RNG.
- Keep 96ef5b5 intact. Never rebuild an entire tunnel for a blast-door state change. Maintain a stable scrollbar gutter in the Locker. Confirm both regressions in affected work.
- Do not run godot/tools/sync_art.sh in the active project. It removes the destination and copies an allow-list that excludes new environment assets. Use the safe staging procedure. New class_name scripts require headless import before launch.
- Work from the evidence. Label each statement as measured, proposed or unknown where confusion is possible. A still cannot prove motion, a rig manifest cannot prove gameplay, and an idle six-actor fixture cannot certify online play.

## End every session with this record

~~~text
Ticket / date / author / approved starting reference
Game HEAD / art HEAD / candidate paths / touched files
What changed, what stayed fixed, why it improves the read at gameplay zoom
Before / after / motion links, conditions, counts, hashes and raw timing paths
Passed / failed / untested, including skipped hardware and visual discrepancies
How to turn the candidate off without undoing other work
Decision requested from Big U / next single task / STOP
~~~

When resuming, read the last record and verify the files. A previous plan or passing test is never a fresh approval.
