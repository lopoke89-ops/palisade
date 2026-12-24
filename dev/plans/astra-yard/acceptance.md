# Integration and acceptance · Evidence before expansion

## Route each change through the correct layer

Paths below start at godot/scripts unless stated otherwise. The simulation supplies truth. The view obtains it without writing back. Never solve an art issue by moving the player, changing terrain data or expanding the camera.

|Owner|Read first|Implementation strategy|
|---|---|---|
|Projection and lights|iso_view.gd, view3d/view3d.gd, main.gd|Preserve camera basis, screen mapping and height offsets. The warm light is updated each frame. A one-time editor adjustment can be overwritten. Integrate through the view's actual update path.|
|Ground, resource piles, stake|view3d/v3_world.gd, v3_mesh.gd, godot/shaders/v3/world.gdshader|Use a dedicated visual adapter for GLB instances or a faithful mesh conversion. _prop currently expects a V3Mesh builder and applies a material override. A raw scene path in the catalog cannot display a tree or pile.|
|Trees, boundaries, skyline|view3d/v3_scenery.gd and out_dress.gd|Route from the original placement records. Group by existing chunk and material. Preserve near-tree fade, height sampling, seed stability and map identity.|
|Build pieces|v3_world.gd _walls and godot/shaders/v3/wall.gdshader|Preserve MultiMesh transforms and four custom values. Separate per-material instancing only after measuring draw calls. Keep the player reveal, damage geometry, ghost and legal-placement colors.|
|Water and weather|godot/shaders/v3/water.gdshader, flood.gdshader, main.gd|Retain flood timing, bridge masking and 2D fallback. Read current weather. Never change the simulation for puddle coverage.|
|City, tunnels, casino|city_dress.gd, us_view3d.gd, us_dress.gd, casino_dress.gd in view3d|Respect generator masks, independent decoration hashes, life tiers, gate cache, light caps, table transforms and power state.|
|Actors and wardrobe|art_library.gd, view3d/v3_actors.gd, lobby3d.gd, locker_ui.gd|Keep IDs and rig contracts. Resolve equipment and visibility before merging. Recheck preview and actual gameplay after batching and shader overlays.|
|Effects and warnings|view3d/v3_fx.gd, main.gd, hud.gd, godot/shaders/light.gdshader and post.gdshader|Keep mandatory warning shape, lifetime, layering and contrast independent of decorative FX limits. Verify screen-space billboards against camera motion.|
|Settings and accessibility|view3d/quality3d.gd, menu_pages.gd, pal_settings.gd|Keep defaults and prior profiles. Make experimental overrides local to the test. Avoid persisted flags until the look is accepted.|

### Example integration contract for Y01, after authorization

1. Add a test-only selector in the presentation layer, default off. Resolve the existing resource type, layer count and lock state. The old branch must remain reachable. Load a reviewed PackedScene once, take the visual mesh and approved material data from it. Verify bounds, no script side effects, no collision, no navigation and no unrequested lights or cameras.
2. Key the immutable asset cache by asset revision, visual tier and variant. Key a placed pile by map identity and cell. For a layer j place its bottom center at (i + .5, terrain_height × TER + j × 5 × PXV, row + .5). Use the approved asset scale once. Confirm local coordinates against the old on-screen proxy. Keep mesh sharing across locations and reuse pooled instance buffers.
3. On state change update only the affected instance count, transform or visual variant. Zero layers uses the remnant. After map change release the correct map-owned nodes and references. Clear caches when style changes. Do not rebuild the map on a blink, flicker or door state. Profile transitions and repeated restart.
4. Do not add the new model above the old one. Disable the old visible representation only for this verified key. Missing, late or failed loads select the old art cleanly. Validate the same fallback with 3D disabled. Do not expose new UI settings in a benchmark patch.
5. For batching, remember that the current world shader reads UV2 as a reveal anchor and vertex alpha as an emission convention. Do not import an unrelated UV2 lightmap or opacity into that contract. Compare native PBR materials against any custom batched equivalent using the same light. Preserve tangent handedness, AO, normal and team tint.

## Renderer decision and proposed effect ladder

No Forward+ migration, paid dependency or vendor SDK is approved by the art decision. Review renderer-decision.md with Big U before R01. Preserve the shipped gl_compatibility default, LOW, desktop 2D and browser. Keep the option to return to the old driver on restart. A trial uses a separate process, a different profile and the same revision. Record actual active method and adapter. A silent fallback cannot pass as Forward+.

|Test one variable at a time|Method|What would reject it|
|---|---|---|
|Backend parity|Compare the untouched game on OpenGL then Vulkan. Check custom sRGB assumptions, vertex colors, HDR emission, screen textures, skin overlays, wall fade and the post layers. Examine D3D12 separately if justified.|Wrong palette, missing overlay, unreadable night, driver fallback, cold startup spike or a view alignment shift.|
|Dusk light|Neutral gray control, then warm sun and cool fill. Check elevations 10°, 18°, 26° with the same exposure. Favor 18° if it matches Version 4. Compare single shadow projection with two and four splits. Tighten the shadow volume, then tune bias on posts and feet.|Shadow acne, disconnected feet, bright edge leaks, fence bands resembling blocked tiles or crawling shadows when panning.|
|Indirect light and contact|Start with sky fill, localized contact treatment and one practical. Compare short-radius SSAO, SSIL, one baked static perimeter test and a limited VoxelGI or SDFGI test independently. Use an isolated static proxy for bakes. Explain whether dynamic building invalidates the result.|Doubled AO, dirty halos, visible bounce lag, leaking through doors or frame spikes. The old City SSAO study added about 1.1 ms GPU for little visible benefit.|
|Materials and wetness|Start with roughness and directional edge response. Add world-space detail normals, height-blended layers and shallow wet masks individually. Keep LOW to fewer samples, compact shared textures and simplified highlights.|Tiling, swimming, plastic surfaces, altered tile visibility or texture churn.|
|Lights, fog and reflections|Test a bounded warm lamp, probes on wet surfaces, then selective SSR or volumetric lighting only where visible. Check emissive signs against actual local spill. Use affordable masks on LOW. Verify behavior from the orthographic camera.|Edge popping, reflection ghosts, expensive per-frame probe refresh, fog bleaching warnings, false light through walls.|
|Particles and damage|Pool bursts and decals. Test depth-softened smoke and steam, restrained heat distortion and directional sparks. Keep smoke coverage and light counts bounded. Freeze ambient motion and remove distortion under Reduce Motion.|Overdraw spikes, haze moving the apparent target, residual effects after a restart, fabricated terrain or persistent simulation writes.|
|AA and scaling|Compare native MSAA 2× and 4×, FXAA, available SMAA support, TAA with a measured low sharpening pass, FSR 2 where supported. Test only exposed options on the installed build. Do not stack TAA over temporal upscaling. Record fallback modes and screen resolution.|Ghost trails on fast shots, wire crawl, fuzzy UI, boiling foliage, unstable transparencies. Compare identical movement at native speed and frame steps.|
|Grade|Start with fixed exposure. Evaluate AgX for preserving bright amber detail and ACES as a comparison. Test constrained exposure changes on night maps, a restrained bloom threshold and a per-map grade with a neutral bypass. Keep HUD and authoritative colors outside decorative grading.|Pumping when a flash fires, white snow clipping, red UI turning orange, dual vignette or crushed black cover. No decorative gameplay blur. Chromatic aberration stays off.|
|Vendor options|At the renderer gate, research then-current DLSS and XeSS integration, engine API, license, cost, driver floor, platform coverage and maintenance from primary sources. Present separately. No plugin installation, paid tools or acceptance of SDK terms.|An assumption of native support, unsupported platform, unclear rights, lack of fallback, new dependency without Big U's approval.|

Perform cold-load and warm checks separately. Select quality and environment first, then instantiate representative material features, surface layouts, skinning and effect variants during loading. Exercise visible canvas draws behind the loading screen. Log pipeline compilations and first-use timings. A shader baker reduces startup work but cannot ship every driver's final pipelines. Compare full scratch export folders, embedded pack and needed DLLs. Never write to the protected builds.

## Measurement protocol

### Before any Godot test

Use PowerShell from the workspace parent. Inspect the current test script first. This template is for a future approved local test. Run it once in a fresh shell. Use the same shell for the isolated child process. Exit it afterward. Backups may contain private information. Keep them on the owner's PC, outside Git and review packages. Do not read or display credentials. If save layout or paths differ, resolve them before testing.

~~~powershell
$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
$game = Join-Path $root 'godot-understrip-integration/godot'
$engine = Join-Path $root 'bench/godot/Godot_v4.7.2-stable_win64_console.exe'
$source = Join-Path $env:APPDATA 'Godot/app_userdata/Palisade'
if (!(Test-Path -LiteralPath $engine) -or !(Test-Path -LiteralPath "$game/project.godot")) { throw 'Verify workspace' }
$tag = 'astra-' + [guid]::NewGuid().ToString('N')
$backup = New-Item -ItemType Directory -Path (Join-Path $root "backups/$tag")
$run = New-Item -ItemType Directory -Path (Join-Path $root "bench/astra/v4/$tag")
if (Test-Path -LiteralPath $source) {
    $owned = Get-ChildItem -LiteralPath $source -Force | Where-Object { $_.Name -notin @('shader_cache','logs','objectdb_snapshots') }
    foreach ($entry in $owned) {
        Copy-Item -LiteralPath $entry.FullName -Destination $backup.FullName -Recurse -Force
    }
    foreach ($copy in (Get-ChildItem -LiteralPath $backup.FullName -Recurse -File -Force)) {
        $rel = $copy.FullName.Substring($backup.FullName.Length + 1)
        $original = Join-Path $source $rel
        if ((Get-FileHash -LiteralPath $copy.FullName).Hash -ne (Get-FileHash -LiteralPath $original).Hash) { throw 'Backup mismatch' }
    }
}
$env:APPDATA = (New-Item -ItemType Directory -Path (Join-Path $run.FullName 'profile')).FullName
if ($env:APPDATA -notlike "$($run.FullName)*") { throw 'Isolation failed' }
~~~

Confirm saves and nested progress directories are included. Do not copy private live data into the empty profile. Ensure PalAccount.offline, no session retention, disabled locker/profile persistence and dummy audio in the chosen offline harness. Do not assume an arbitrary test is offline. Skip live-account drivers. Use a bounded single process, log to an absolute path and put only nonprivate proof in a separate review folder.

If a new class_name script or new art needs import, run the following before launch and inspect errors even when the exit code is zero. Import may write caches and sidecars, so review the diff.

~~~powershell
& $engine --headless --path $game --audio-driver Dummy --import
if ($LASTEXITCODE -ne 0) { throw 'Import failed' }
~~~

### Paired captures

1. Record git commits, dirty patch hashes, asset hashes, actual driver and renderer, CPU, adapter, output dimensions, display scale, preset, zoom, MSAA, 3D scale, effects, life, brightness, motion, weather, seed, loadout, controls and camera origin. Confirm full 1920×1080 drawable pixels. A window once yielded 1920×1061. Keep that size specifically for the Locker regression.
2. Begin from gameplay seed 20261102, fixed match ID and controlled RNG states. Initialize the same fixture twice. Drain unrelated startup activity before starting measurement. Replay identical fixed simulation ticks and input events. Hold the same camera transform, animation phase, shader time, wind, roulette angle, exposure and network interpolation. Do not use an equal number of variable-speed frames as proof of equal sim time.
3. Save old code, new code disabled and new code enabled. Collect raw full-size PNGs, HUD on and off, matched crops and a difference view. For an intentional visual change describe the expected region. Require old versus disabled to agree outside documented nondeterministic areas. Never mask changed gameplay. No whole-frame equality requirement between old art and intentionally changed art.
4. Serialize equivalent simulation state per tick or checkpoint. Include game, terrain and log, walls, nodes, players, enemies, AI timers and navigation fields, projectiles, events before consumption, health, resources, progression, RNG and local make_snap(true) output. Include RNG state and nested objects explicitly. Compare bytes or canonical hashes with stable ordering, then identify the first divergent field and tick. Do not hide gameplay fields to obtain a pass. Use deterministic IDs and exclude only documented instrumentation. A local packet comparison is not a connected-client test.
5. Repeat in an independent wall-time timing pass. Keep file IO, screenshots, profiling dumps and per-frame hashing out of measured frames. Save timing buffers after sampling. Report frame count, p50, p95, p99, maximum, counts over 33 and 50 ms, worst frames, script and view CPU, GPU, draw calls, primitives, texture and buffer MiB. Do not add overlapping CPU and GPU times or call primitives exact triangles. Annotate focus changes and rerun affected samples.
6. Smoke first with 35 warm and 150–320 measured frames. For a major look gate propose three alternating-order 30-second runs per preset after warm-up. Ask before lengthy suites. Keep loading, shader compilation and traversal hitches in a separate log. A fast p95 can conceal an unacceptable single frame.
7. Capture 30 seconds of matched motion for the eventual slice. Suggested sequence is 0–5 s quiet Yard, 5–10 pan across near pines, 10–15 build and repair, 15–20 approach stake and turn, 20–25 crowded attack and warning, 25–30 damage, retreat and stable recovery. Use a legal setup and record the exact input timeline. Keep timing and recording passes separate. No music required.

### Acceptance matrix

|Case|Minimum evidence|Block promotion if|
|---|---|---|
|Gameplay budget|HIGH 1080p RTX 3060, busiest six-player connected raid with boss, sustained 60 fps and p95 <16.7 ms. MEDIUM GTX 1660-class 60 fps. LOW integrated Compatibility ≥30 fps.|New hitch >50 ms, failed budget or unmeasured target presented as certified. Do not infer GTX or integrated results from RTX LOW.|
|Cues|At normal and .7 zoom check enemies, allies, bullets, warnings, ghost, legal/blocked cells, labels and team bands. Inspect 1.4 for artifacts. Three presets × four tunnel brightness levels × motion on/off gives 24 tunnel states before zoom. Elsewhere test each applicable setting.|One warning missing, hidden actor, wrong team, visibility advantage, stale ghost, new blind spot or obscured objective.|
|Transitions|Warm and cold launch, change quality, pause and resume, focus recovery, restart, map travel, next level, damage and repair, 3D off/on, guest rejoin in authorized fixtures.|Nodes, cached textures or effects grow without bound, rebuild on ordinary door tick, old geometry leaks, fallback fails.|
|Identity and saves|First divergent tick, exact field comparison, original save file hash checks and Git diff.|Unexplained divergence, new persistence, account traffic or changed unrelated paths.|
|Art review|Actual-size paired crops, contact sheet, UV checker, neutral material turn, silhouette test, reference overlay and movement where applicable.|Read depends on close-up, fake light persists when key moves, foliage crawls, repeated pattern draws attention, HUD omitted from final evidence.|
|Honesty|Separate measured facts, artistic judgment and untested follow-up. State the weakest screenshot and unresolved risk.|Only a beauty shot, a single FPS average, a filtered montage or a promise of unverified parity.|

### Reuse the right tools

- bench/astra/full.gd gives coverage fixtures, not deterministic A/B proof. Its raid fixture can show wave 7 of 5. Use a legal ten-raid or endless setup. Avoid stacking many simulation events into one initial frame. The old overexposed Blitz frame was a fixture trap.
- bench/astra/parity.gd, compare.py, baseline.json and patched.json are the fixed-ID Custodian example. Use us5 for level 6. In 320 frames per preset the old door changes caused nine >50 ms hitches total, the patched version zero. Compare instance ID before and after shutters. The navigation update may occur one frame later. Do not run old shell scripts that temporarily replace project files.
- bench/astra/locker6/after.log, settled.gd and lobby.log document the Locker fix. Check 1920×1061, 1280×720 and 1600×900, six tabs, 18 size/tab combinations, collection expand and scroll, six lobby positions and original tests/lobby3d_shot.gd. Drain pending startup path work on both sides. Do not enable the old diagnostic override.
- bench/living/lw_out_shots.gd, lw_us_shots.gd, lw_city_shots.gd and lw_transitions.gd provide camera ideas. Audit their arguments and offline behavior before adapting. Keep new harnesses under bench. Use local original scripts, never scripts that silently swap source with HEAD.
- For affected features only, inspect godot/tests/shot3d.gd, sim_test.gd, understrip_deep_test.gd, understrip_props_shot.gd, understrip_visitor_shot.gd, casino_floor_shot.gd, hud_shot.gd, roll_shot.gd, wardrobe_shot.gd, locker_shot.gd and menu_stage_cleanup_test.gd. Review art from the camera as well as checking script status. Use tagged browser tests only if shared UI or browser work is approved.

## Stop rules and triage

|Symptom|First diagnostic|Safe response|
|---|---|---|
|White GLB or oversaturated faces|Check vertex colors, import script, albedo multiplication, output color space and material overrides.|Fix the surface contract on one object before touching light energy.|
|Object elongated or mirrored|Test T gauge, root transforms, applied modifiers, conversion and camera basis.|Correct the source/export boundary. Leave gameplay positions untouched.|
|Outfit missing in play only|Compare slots and mesh before/after merge, live tags and overlay eligibility.|Keep affected pieces independent and measure cost.|
|Moving grid or sparkling needles|Inspect mips, texture borders, depth offset, density and camera movement.|Simplify fine variation before adding sharpening.|
|Intermittent stall|Trace script, world, actors, FX, instance replacement, loads and pipeline compiler by frame.|Measure the offending subsystem. Avoid speculative rewrites.|
|Regression limited to LOW or Reduce Motion|Separate essential cues from cosmetic caps and check disabled overlays.|Retain the old path and block rollout until corrected.|

**Review package.** Deliver one short decision note, source inventory, raw captures with exact run JSON, comparison view, failure list, state proof and rollback. A visual experiment may be useful with incomplete hardware coverage but may not be labeled ship-ready. Once the assigned ticket is answered, stop.
