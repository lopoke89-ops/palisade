# PALISADE | First-person and third-person camera work order

## Objective and boundaries
Prototype switching between tactical, shoulder and eye-level views in the offline 3D Yard. Keep tactical as the default. Use the existing Godot Compatibility renderer and character assets. Start behind a local feature flag. No changes to saves, network packets, damage rules, construction reach or the shipped executable. Back up the profile and run with isolated APPDATA. Stop after each milestone with a playable comparison, captures and remaining risks. This is a proposal, not a shipped control scheme.

## 1. Establish the baseline
- Capture one fixed seed at the stake, fence, forest edge, a doorway and an active raid. Record resolution, preset, hardware, frame-time median, p95, worst frame and visible object counts. Save an input trace for the tactical camera.
- Trace godot/scripts/view3d/view3d.gd camera setup and update, v3_world.gd visibility bounds and wall fading, actors, FX and HUD projection. Inventory every iso_view.gd and main.gd screen-to-world call, camera-dependent despawn and cursor capture. Confirm axis mapping with a debug marker at a known wall.
- Audit input actions for conflicts. Propose a rebindable cycle action (V if free) and direct tactical return. Do not override build, aim, chat or menu bindings.

## 2. Camera-only proof
- Implement one view controller with tactical, shoulder and eyes modes. Keep the existing orthographic path exact. Allow one active camera. Only the controller writes projection and transform. Do not interpolate projection matrices. Start with clean cuts, carry yaw between perspective modes, reset smoothing after teleports.
- Convert the interpolated local player pose to render space using the actor renderer, including terrain elevation. Use measured avatar height H. Start shoulder pivot at 0.82H, lateral offset 0.22H, boom 1.7H, vertical FOV 65 degrees. Start eyes at 0.92H and 72 degrees. Clamp pitch to -80 through +75 degrees. Tune against the real mesh.
- Sweep a sphere from pivot to camera including the shoulder offset. Check for actual collision bodies first. For render-only MultiMeshes query occupied grid cells, terrain and solid scenery bounds. Pull in immediately, ease out with frame-independent damping. Check near-plane corners and overhead cover. Never move the pawn to fix clipping.
- Hide only the local head and obstructing body parts in eyes mode. If the mesh is inseparable hide the local mesh and retain a shadow proxy. Keep remote actors intact. Use a stable eye anchor independent of animation bob.
- Replace isometric viewport bounds for perspective rendering with conservative frustum bounds and a tested far limit. Disable isometric player-fade logic in perspective. Check sky, underside faces, tree cards and horizon gaps. Do not reveal hidden enemies.
- Deliver a stationary three-view switch test before modifying combat. Verify ten cycles, menu open/close, focus loss, death, respawn and map exit. Restore cursor, projection, zoom, local visibility and original input on return.

## 3. Movement, targeting and building
- Convert camera yaw to normalized horizontal forward/right movement, preserve speed, existing collision and simulation ticks. Use relative mouse motion while captured. Pause and release on UI focus, ignore the first delta on recapture.
- Cast from screen centre into terrain and occupied cells. Resolve the nearest valid point, then check the existing player-to-target firing path to prevent shooting past cover. Feed the horizontal direction to existing simulation input. Vertical aiming is visual until a separate projectile design is approved. Show a blocked reticle when camera and muzzle disagree.
- Initially return to tactical for building. Preserve selected material, door state and previous mode. For direct placement later, derive a grid cell from the closest valid face and pass it through sim.gd build_eval and do_build. Test reach limits, repairs, converting doors, raised terrain and occupied tiles.
- Project markers through the active camera, reject behind-camera positions and occluded labels. Check HUD at 16:9 and ultrawide. Avoid camera shake by default.

## 4. Art and release checks
- Review close surfaces under day, dusk and night lighting. In Blender inspect wall caps, back faces, tree bases, weapon sockets and hand placement. Prioritize missing geometry visible from walking height. Add dedicated arms only after aiming and occlusion pass.
- Repeat the baseline on low, medium and high. Compare identical input in tactical mode with flag off/on, check state and resource counts. Report each mode separately. Investigate frame spikes, GPU overdraw and objects appearing at screen edges. No per-frame mesh loads or extra full-scene viewport.
- Deliver paired screenshots, short switch recording, key map, measured timings and rollback instructions. Block promotion for clipping through cover, stuck input, changing gameplay state on switch, save changes or tactical regressions. Keep PvP disabled pending a separate visibility and fairness review.
