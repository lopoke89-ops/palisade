# PALISADE / ASTRA 08 · Renderer decision

**Recommendation for Big U — keep Godot 4.7.2. Test Forward+ with Vulkan on The Yard in an isolated desktop launch.** Approval is pending. Keep OpenGL Compatibility as the shipping default during evaluation, with LOW and desktop 2D preserved. The browser stays Canvas 2D. No engine swap, plugin, purchase, model change or renderer migration is needed for this decision.

[Current game](current.png) · [Dusk concept](dusk.png) · [Art bible](index.html) · [Audit](../astra-audit.md)

|Current Chapter 1 build phase|Proposed dusk lighting and surfaces|
|---|---|
|![Yard with gameplay HUD](current.png)|![Concept paintover with HUD omitted](dusk.png)|

The right image is a paintover. Its lighting, material separation, irregular tree line and grounded props look attainable at play zoom. The exact foliage density, wet highlights in motion and stability of long shadows remain open. Keep the original tile positions, silhouettes, sight lines and HUD. Judge the result on a moving camera with the build cursor active.

## Where the biggest gains are

1. **Low sun and a readable foreground.** In [view3d.gd](../../../godot/scripts/view3d/view3d.gd#L165) the warmest direction is (0.42, −0.60, −0.62). Its elevation is about 38.7°. A vertical post casts a flat-ground shadow about 1.25 times its height. The proposed 10° sun produces 5.67 times its height. Bracket 10°, 18° and 26° with identical sky fill. Reject fence stripes that conceal tile outlines. Preserve the orthographic camera. Test the existing single directional shadow projection before paying for splits.
2. **Replace flat shading selectively.** [World](../../../godot/shaders/v3/world.gdshader) and [wall](../../../godot/shaders/v3/wall.gdshader) disable specular and use custom lighting. Changing drivers alone leaves those choices intact. Start with worn wood, rough ground and thin, masked wet areas. Keep dry dirt matte. Preserve the procedural grid, damage stages and see-through rules. Use original Blender meshes with shared normal and roughness textures. Spend geometry on silhouettes, bevels and contact points.
3. **Separate material contrast from overall exposure.** In an upper-middle patch of open soil, mean grayscale changed from 68.8 to 75.1 out of 255 between the source and concept, while local standard deviation rose from 3.7 to 8.0. A second soil sample went from 5.6 to 12.3 in deviation. The pine sample stayed near 22 versus 21. Add broad tracks and patches before sharpening the whole frame. These are directional samples at different image resolutions, not a quality score. [Measurement script](../../../../bench/astra/yard-analysis.py) uses normalized rectangles and weighted RGB.
4. **Treat the forest as depth layers.** Make a few asymmetric evergreen silhouettes, vary crown density and height, instance them beyond the fence and reduce far branch complexity. Concentrate haze behind the perimeter. Keep the playable floor free of decorative occlusion. Use restrained contact shade at the stake, boots and posts before ambient occlusion everywhere.

## Measured baseline and limits

Archived Compatibility captures from d942fee before the later door and Locker fixes. RTX 3060, i5-10600KF, 1920×1080, seed 20261102. Cells give p50 / p95 wall time in ms. [240-frame samples](../../../../bench/astra/d.json) and [150-frame samples](../../../../bench/astra/e.json).

|Scene|LOW|MEDIUM|HIGH|HIGH margin to 16.7 ms|
|---|---:|---:|---:|---:|
|[Yard build](current.png)|4.70 / 6.06|5.62 / 6.45|5.68 / 6.43|10.27|
|[Six local actors, 43 enemies](../../../../bench/astra/d_six_high.png)|9.07 / 13.08|9.98 / 13.38|10.99 / 13.11|3.59|
|[City push, 46 enemies on HIGH](../../../../bench/astra/d_push_high.png)|11.61 / 16.72*|12.56 / 14.79|12.46 / 14.59|2.11|

*LOW push lost focus once. These are short synthetic samples on one machine. HIGH push averaged 7.28 ms script and 4.01 ms root GPU time. These overlap. The 2.11 ms margin is a warning about shared effects, not a transferable GPU allowance. Refresh the baseline on the same revision as the trial. No Forward+ frame time, six-client certification, GTX 1660 or integrated GPU result exists yet.*

[Earlier City effect captures](../../../../bench/living/review/7_engine_glow_ssao_test.jpg) show why every effect needs a switch. In that separate Compatibility probe, root GPU cost rose from 0.96 to 2.07 ms for subtle SSAO and to 1.35 ms for soft glow. Those deltas do not predict Vulkan performance.

## Trade-offs and fallback

|Decision|Proposed treatment|
|---|---|
|Backend|Vulkan first. Compare Direct3D 12 separately on Windows if Vulkan has driver trouble or poor frame pacing. Log the actual driver and method on every run so automatic fallback cannot masquerade as success. A future selector would take effect on restart.|
|GPU floor|Godot's exported-project minimum for Forward+ includes full Vulkan 1.0 or Windows D3D12 feature level 12_0. Compatibility targets OpenGL 3.3. These are API floors. Maintain LOW at 30+ fps on integrated graphics and require 60 fps for MEDIUM on a GTX 1660 class machine before changing defaults. [System requirements](https://docs.godotengine.org/en/4.7/about/system_requirements.html)|
|Lighting|Compare sky fill plus one warm bench light and a local reflection probe first. Try baked indirect light only on fixed, UV-prepared perimeter pieces. Runtime terrain, player walls and changing light make a whole-yard bake a poor first fit. Test limited VoxelGI or SDFGI separately if bounce is still missing. Check leaks around cover.|
|Reflections and air|Forward+ adds volumetric fog, SSIL, SSR and soft directional filtering. Enable one at a time. Check the orthographic camera, edge losses, mist around moving actors and GPU cost. Use probe reflections, masked wetness and layered depth haze if unstable. Compatibility already supports probes, glow, SSAO and baked-light playback. [Renderer matrix](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html)|
|Color|The current shaders pass authored sRGB through a no-op lin function. Audit vertex colors, constants, UI tint and texture hints against the linear Forward+ path. Preserve reference swatches and avoid double conversion. [Shader output space](https://docs.godotengine.org/en/4.7/tutorials/shaders/shader_reference/spatial_shader.html)|
|Sharpness|Use native 1080p MSAA 2× as control. Compare 4×, available spatial AA and temporal options in motion. Validate orthographic behavior before relying on temporal reconstruction. Reject tracer trails, fence shimmer or ghosted wall fades. FSR 2.2 supplies its own temporal AA. No vendor SDK required for this test. [Scaling](https://docs.godotengine.org/en/4.7/tutorials/3d/resolution_scaling.html)|
|Startup and export|Measure cold and warm launch, first effect and scene transition separately. Configure quality and environment first. During loading, instantiate representative meshes, materials, actor skins, particles and damage variants inside the tree. Exercise canvas draws behind a loading screen. Record pipeline compilation counters and frame spikes. The optional shader baker adds a few MB to a PCK and cannot prebuild every driver pipeline. Compare total export folders including DLLs in separate scratch locations before reporting a size delta. [Compilation guidance](https://docs.godotengine.org/en/4.7/tutorials/performance/pipeline_compilations.html)|

## Next approval covers a test only

Run the unchanged Yard under Compatibility and Forward+ Vulkan via separate launches, with identical camera, tick, seed, match ID and isolated saves. Check chapter opening and six-actor stress, including all three preset baselines. Compare colors, HUD, walls, team markers, build grid and state snapshots. Record p50, p95, maximum, frames above 50 ms, draw calls, primitives, texture memory and pipeline spikes. If the backend alone changes color, correct that in a separately reviewed step before assessing new lighting.

Retain only effects that improve the moving scene. For the eventual slice require a 30-second motion comparison, far zoom, all applicable brightness settings and Reduce Motion both ways. Reject lost gameplay cues or state differences. Require HIGH p95 below 16.7 ms on the heaviest connected raid and no new hitch over 50 ms before rollout. Changing the default renderer remains a separate decision.
