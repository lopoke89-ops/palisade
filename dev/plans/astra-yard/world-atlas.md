# World atlas · Apply the look without cloning the Yard

Translate the contrast hierarchy, readable geometry and material behavior to each setting. These are proposed appearances. Existing scene layouts and effects remain authoritative. Initials such as B02 refer to the work order. Treat every row as a separate acceptance case. Log the real scene ID, seed, camera, state, responsible artist and evidence when a row is worked.

## 1 · The shared visual rules

**First second.** With the HUD on, the player can find their character, immediate danger, objective and usable space in that order. At the second glance the surface tells the player where they are. At the third glance small details tell them what happened here. When detail competes with a cue, reduce decoration first.

- **Foreground.** Accurate silhouettes, positive contact, large identifiable top planes, restrained fabric highlights. West keeps #6fa8dc, East #e0664a. Preserve team shapes and labels in addition to hue. Never repurpose a team band or danger indicator as scenic paint.
- **Playable ground.** Soil, concrete, ice or felt has broad value variation. Local contrast drops under labels, warning lines and tiles. Paint the path of traffic through wear. Do not paint a fake traversable path. Directional lines must agree with authored ramps, roads and bridge ends.
- **Perimeter.** Highest texture density, quieter values. Props cluster by purpose with short runs of empty space between. At least one deliberate landmark per map and one recognizable material change per major area. Keep all noninteractive equipment on existing solid footprints or outside play.
- **Light.** Start with the art bible. Preserve warm/cool separation on other maps without forcing every location into sunset. Keep the darkest point behind the subject and the strongest accent near a real objective. Give each pool a visible light source. Darkness, active power and fog must respect the current information available to the player.
- **Motion.** Allow one slow ambient movement family per composition before adding more. A distant flag, vent or light change can support the place. Busy combat takes precedence. Keep decorative birds, ash, drips and paper out of hit flashes and aim lines. No noise-driven gameplay motion or extra simulation calls.

## 2 · Outdoor co-op and campaign

Build and test both 16×16 and 24×24 layouts, quiet and crowded, near and far zoom. Cover five raids, ten raids, endless and applicable modifiers. Inspect N/W/E/S boundaries and all corners. Keep buildable area, stair approach, retreat paths and resource states exact. Use out_dress.gd, v3_scenery.gd and v3_world.gd as placement authorities.

|Place|Composition, models and finish|Motion and light|Must remain clear|
|---|---|---|---|
|The Yard|Version 4. Deep spruce perimeter with amber tips, charcoal seams in compact soil, paired ruts and damp spots. Repair bench, tool rack, low split rails and weathered tarp occupy the dry far edge. Pale end grain points toward the green stake.|Warm 18° study key, cool fill, one bench lamp. Slow edge mist and restrained flag on higher settings.|Yellow band and pennant, resource count, kiln state, Delgado, crosshair and build grid. Near trees yield to original reveal rules.|
|Riverbend|Use the pine family with wet lower trunks, reed islands outside lanes, a distressed winch and graduated gauge, repaired bridge timber and sediment stripes. Mud becomes gray-brown toward the bank. Board ends have bright dry cuts.|Cool reflected sky with warm timber. Foam clings to actual edges. Flood state raises the wet line visually at the correct time. Reeds bend outside the raft route.|Every safe bank, bridge end, ford and raft approach. Check flood onset, recession and the Ferryman from each side. Never hide a submerged hazard.|
|Ashfall Quarry|Broken basalt slabs, iron-stained cut faces, spoil outside the rim, a cable headframe, site hut and low warning board. Chunky ramp caps, dry gray dust, charcoal voids with a distinct lip. Sparse amber drum light.|Ash falls in short streaks against dark faces. Distinct warm practical pools, cool upper rock faces. Fine grit emits only on confirmed terrain events.|Ramps and pits at every stage, new cracks, drilling warnings, slab edges, build targets. No fake dark pit decals on safe ground.|
|Frostpeak|Blue slate terraces, stepped white caps, exposed rock at nosings, rope cache, expedition tent, route markers and a warm summit beacon. Snow accumulates on horizontal faces with dark undersides.|Cool broad sky fill, soft peach key on ridges, localized spindrift at the far side. Wind stays consistent between flag and snow.|Exact risers and stair edges, terrace height offsets, teammate color on snow, blue boss cues, beacon and evacuation ring. Limit dazzling whites.|

### Operation Whiteout and special phases

- **Chapter 1, Yard.** Fresh cold morning version of the same supply yard. A dusting on the outside rails foreshadows the journey. Keep the actual current opening hour when the mode supplies one. Preserve first-run advice and delayed resource unlock.
- **Chapter 2, Riverbend.** Dark soaked bridge ends, frosted iron on the gauge and isolated ice rims only where they imply no extra land. Retain flood, water motion and Icebound Ferryman cues.
- **Chapter 3, Quarry.** Drift pockets on lee faces and warm dust under the headframe. Preserve every generated terrain change and warning through the Permafrost Foreman phase.
- **Chapter 4, Frostpeak.** Colder shadows and a legible beacon. Rime reads as a dark core under translucent-looking ice planes. At whiteout, move denser snow behind the active plane. Restore visibility without changing hazard logic.
- **Transitions.** Boss checkpoints are waves 3, 6, 9 and 12. Capture the actual 15-second inter-map evac and a failed evac in an isolated test. Check carried stake damage, restored supplies, chapter labels and discarded scenery. A forced chapter change proves the frame only.
- **Gauntlet 13 and Final Blitz.** Keep convoy timing, shell warnings, evacuation rings and stacked boss bars visually distinct. When multiple effects overlap, reduce additive layers before warning opacity. Inspect final countdown, victory, downed, spectator and defeat screens.
- **Modifiers and variants.** Exercise weather, NIGHTMARE, winter, seasonal appearances, elites, boss combinations, short clocks and other supported combinations from the current mode catalog. No new calendar, terrain modifier or weather authority. Test the darkest legal combination and the brightest snow scene separately.

## 3 · PvP fairness

OutDress currently skips PvP. Keep that behavior until a paired layout passes. For every candidate derive decorative partners from the actual layout's mirror or rotation. Compare two opposing spawn cameras, including a flip of the reference overlay. Reject unequal concealment, extra contrast behind one team or decorative landmarks that mimic cover.

|Map|Base Battle|Free-for-all|
|---|---|---|
|Yard|Twin work camps, identical stake bands except team tint, matched fence density and lamp coverage.|Wood-topped modular cover with white/neutral caps. Even trunk spacing at spawn approaches.|
|Riverbend|Match the number, area and luminance of shore reflections. Keep bridge access identical from both sides.|Reed detail outside travel only. Reduce sparkle near crossing lines. Distinguish cover top from walkable plank.|
|Quarry|Symmetric warm rim pools, cool slab sides. Check West and East bands in dark pockets.|Consistent value on equivalent cover. Pits, ramps and edges must read without team color. No false objective glow.|

Compare depth masks under spray, nameplates, tracers, teammate overlaps, far zoom and varied brightness. Preserve spawn safety and all existing occlusion. A pretty but biased side fails.

## 4 · City Black Out

Night remains night. Use colder street planes, warm occupied windows and restrained saturated landmark bands. Build a Blender facade kit with clean story-height anchors, corner returns, shutter, canopy, parapet, rooftop plant and sign sections. Match each generated building envelope. Batch by city chunk. Keep decals flush on existing road surfaces. Preserve 8×8 chunk behavior, lowered building logic, original lamp masks and powered-state exceptions. A sign's emissive tube and ground spill share one power source. Use original in-world typography and fictional names only.

|District|Specific art direction|Power-off and combat check|
|---|---|---|
|Main Command|Cyan-white bank frontage, stone piers, square planters on existing solids, restrained reflective plaza paving.|Keep final command silhouette and bars through the busiest push.|
|Radio Tower|Cyan and pink record-shop frontage, roof cabling, mast and insulated brackets.|Mast remains distinct in silhouette. Cable diagonals never mimic aim lines.|
|Power Station|Ochre housings, ribbed service enclosures, cable troughs and orange industrial lamps.|Power state reads at a glance. No persistent energized glow on inactive surfaces.|
|Hospital|Muted green and bone-white clinic frontage, frosted windows and lit pharmacy strip. Use original non-insignia marks.|Retain authored emergency power. No new safe-zone cue or extra revelation in darkness.|
|Armory Depot|Red and amber surplus shutters, punched-metal panels, stacked transit cases within solid footprints.|Keep entrance interact prompt and red enemy separation.|
|Gas Station|Rust-red diner canopy, warm enamel, teal window line and patches of oil-dark paving.|Control reflections and fire-like highlights. Keep road edges visible.|
|Hardware Store|Saffron and leaf green sign, awning, stacked board ends and paint-chip bands.|Avoid buildable resource silhouettes on sidewalks.|
|Brick Works|Orange kiln apertures, soot above vents and rough clay stacks embedded in frontage.|Embers never impersonate a hazard or flash.|
|Parking Garage|Violet and pink hotel/arcade spill, pale concrete decks and chipped directional striping.|Respect parking lanes and building fades. Check active attack and complete blackout from the same spot.|

Use existing district naming in CityDress unless an originality issue is found. Start with a stable sign, add roof dressing, then localized spill. Bound lit mesh count and maintain global caps. Test all nine locations with power on/off, plus camera travel and return. Do not include every light in a full-screen volumetric pass.

## 5 · The Understrip, ten independent reviews

Use the generated layout, never a hand-built replacement level. Region 1 is cold mineral water and oxidized fittings. Region 2 is faded olive enamel and amber industrial light. Region 3 is desaturated blue-white ceramic with constrained violet or green accents. Brightness options DARK, DIM, LIT and BRIGHT must preserve the rules for visibility.

**Placement contract.** Wall geometry stays on camera-visible faces and within the existing .12-tile projection allowance. Lower pipes and signs with their wall. Standing detail occupies existing T_JUNK cover at its footprint and height. Floor wear stays flat and follows UsDress exclusions. Keep starts, lift, doors, loot, ambushes, merchants, shrines, ladders where present, hazards and one-tile passages readable. Preserve gate and blast-door visuals independently of static chunks. Never reroll gameplay seeds for detail.

|Level and fixture|Hero kit and floor language|Acceptance moment|
|---|---|---|
|1 · Flood Tunnels · us0|Storm outfall, oxidized pipe saddle, wet apron, drain seams, shallow silt fans. Thin highlights lead toward the passage.|First lamp, first junction, first pickup, merchant and lift. Check that water does not flatten wall cutaways.|
|2 · Flood Tunnels · us1|Damaged pump housing, interrupted sandbag line and a dry maintenance ledge. Broken flange and scuffed inspection paint distinguish it from L1.|Test a narrow generated corridor and a pump room. This landmark is a proposal, not verified existing geometry.|
|3 · Count Room · us2|Perimeter counting cages, shuttered counter, stacked empty bins and restrained old brass. Preserve the open fighting floor.|Pit Boss wake, rush lane, card fan and clear exit. No cage bars over telegraphs.|
|4 · Shelter 7 · us3|Check-in niche, numbered bunks built into the wall kit, olive lockers, worn cream route bands and ration shelves.|Largest shelter room and darkest turn. A bunk is never rendered as a usable opening.|
|5 · Shelter 7 · us4|Generator and filter bank, vent grilles, faded inspection labels and heavy cable runs. Distinct rust path under the filter.|Show vent inactive, warning, active and clear. Gas must read against olive walls.|
|6 · Main Hall · us5|Central status board, blast-door runners, scratched enamel, service cart silhouettes in allowed recesses. Keep floor markings independent of shutters.|Custodian stage change, crush lanes and repeated opening/closing. Trace instance identity and hitches. No static rebuild for door-only changes.|
|7 · Area 67 · us6|Pale decontamination frame, repeated narrow work lights, matte charcoal cable trays and sealed laboratory benches.|First drone, lamp changes and hazard edges. Keep dark gaps behind characters.|
|8 · Area 67 · us7|Breached cell, torn seals, organic residue on sheltered surfaces and empty specimen shelving. Use a contrasting fracture silhouette.|Identify breach without revealing hidden loot. Never borrow hazard colors on safe floor.|
|9 · Loading Bay · us8|Suit gantry, service rails, freight recesses and small stenciled module codes. Quiet broad deck.|Gatekeeper suit, pilot separation, landing zone and shield timing. Preserve the pilot's independent visibility.|
|10 · Containment Hall · us9|Containment ring, observation recesses, power routes, restrained violet depth under cold rims. Keep the central negative space.|Visitor blink, gravity well, moving tanks, adds, victory, rewards and lift. Ring remains distinct from the actual warning ellipse.|

Per level capture entrance, landmark, fight, near-wall obstruction and exit with fixed seeds. Add merchant, loot, hazard and shortcut states where the generator supplies them. For a missing role use another recorded seed. Report absence rather than manufacturing a room. Sample additional seeds only within the approved test budget.

## 6 · Casino and social spaces

Retain the original room plan. Use saturated but controlled emerald felt, dark waxed floors, stained wood, brushed brass, velvet and warm practical light. Let the north/west wall signs and low pools identify the space. De-emphasize ceiling glare and floor reflections. Respect sight lines, seats, dealer positions, floating labels and table interaction. The bar, cashier, entrance, pillars, signage, shelving and service details occupy existing furniture and walls. Leave travel routes empty.

|Surface|Treatment and test|
|---|---|
|Blackjack and Hold’em|Dark rail, subdued trim and a quiet center. Preserve card corners, ranks, community cards, dealer indicators and chip counts. No unauthorized reveal of hidden cards.|
|Roulette|Red/black fields and pale separators. Keep wheel, marker, cursor and board mapping consistent. Hold wheel clock for paired shots.|
|Baccarat|Restrained felt pattern outside labeled areas, aligned shoe and trays on dealer side. Check all labels at 720p.|
|Craps|Padded rail, subtle wall texture and readable betting line. Preserve board hit areas and navigation.|
|Slots|Cabinet silhouette and light strips confined to frame. Outcomes, balances and text take priority. Reduce Motion suppresses decorative flashing.|
|Plinko|Pale pegs and dark backing, clear path and bucket labels. Keep outcomes driven by existing data.|
|Cashier and results|Never hide balance, receipt, outcome, history, fairness check, failure or exit. Test with offline fixtures. No real play, purchases or server changes.|

## 7 · People and encounter silhouettes

Use the exact ID from the register. Several bosses use the enemy: namespace. Keep the live display name and canonical silhouette. New treatments below are art direction. Existing behavior, cosmetics and warnings stay authoritative.

|Roster|Primary read and posing|
|---|---|
|Soldier|Olive rounded helmet, broad upper jacket, sturdy planted stance. Yellow team detail remains legible under the lamp.|
|Sniper|Longer lean silhouette through posture, quieter shoulder mass and narrow brim. No change to root size or visibility.|
|Grenadier|Square shoulder grouping and segmented pouch rhythm, compact weight shift.|
|Quartermaster|Boxy utility pack with pale strap breaks. Distinguish from the NPC at the stake.|
|Delgado|Weathered work layers, familiar accent and practical movement. Test follow, work, hurt, downed, revive and route changes.|
|Rifleman and Spotter|Preserve basic tan or hostile group colors from the live roster. Distinguish the standard compact outline from the Spotter's distinct head/shoulder signal.|
|Grenadier and Breacher raiders|Preserve two different top silhouettes and anticipation poses. Keep danger markers unobstructed.|
|Fire, Shieldbearer and Medic|Differentiate heat-resistant padding, broad defensive face and light medical pack. Use invented color blocks and shapes. No real insignia.|

### Boss sheet · one row per exported form

For each row render idle silhouette, the widest and shortest warning, peak action, recovery, damage and end state. The searchable register supplies every authored clip. If gameplay uses a different warning, the runtime wins. Document uncovered moves.

|Boss key|Shape, treatment and readability test|
|---|---|
|butcher|Heavy asymmetric shoulder and apron. Push weight across the hips before charge. Keep lane visible under feet.|
|bluebutcher|Cool edge over a dark core. Keep the blue sweep distinct from West teammates.|
|pumpkin|Strong segmented crown and contained amber interior. Seasonal silhouette must survive night shade.|
|demolisher|Industrial blocks with broad pale top panels. Read the braced pose and simultaneous warning patterns.|
|storm|Tall broken outline, dark cloth and brief cool highlights. Preserve lightning paths on bright ground.|
|ferryman|Low raft, weathered planks, wet gunwale and braced crew. Anchor to the platform with no land gait.|
|foreman|Strong hard-hat crown, grit-stained shoulders and pale dust edge. Keep underground travel and slab warnings exact.|
|harbinger|Heavier raft profile and salt-streaked panel rhythm. Separate crew silhouettes during boarding.|
|arsonist|Scorched dark base, controlled hot seams. Fire warnings must survive overlapping flame.|
|tempest|Frosted high planes and cool negative gaps. Keep cyclone boundary separate from ambient streaks.|
|bulldozer|Low wide mass, layered shoulder plates, broad foot contacts. Preserve slam boundary through dust.|
|rime|Dark rock core, large broken ice planes and sparse rim glints. Keep rupture and dash visible over snow.|
|whitebutcher|Frost built on upper apron folds. Preserve the base shape while distinguishing ice sweep.|
|whiteferryman|Ice caps above the raft edge, dark water gap and clear crew silhouettes.|
|whiteforeman|Frost on upper helmet and service panels. Retain the stance change and ground-warning contrast.|
|destroyer|Distinct large chassis masses with restrained material zones. Check six authored tell families plus live warnings at extreme crowding.|
|pitboss|Crisp jacket planes, rich dark fabric and warm trim. Keep card and chip arcs clear of the clothing silhouette.|
|custodian|Broad maintenance shell, olive enamel with visible cracked stage. No red spill over live gas and door markers.|
|gatekeeper|Pale load-bearing frame, dark gaps and a separate damage layer. Keep transition to pilot readable.|
|gatekeeper_pilot|Small independent silhouette, bright upper accent and distinct dive pose. Check separation at far zoom.|
|visitor|Unfamiliar but original shape, quiet cool rim and discrete phase changes. Preserve well, blink, swarm and add visibility.|

## 8 · Screens, cosmetics and finishing passes

|Area|Finish and required check|
|---|---|
|Title, home, Play and setup|Reuse the game's stencil and monospace hierarchy, dark framing and gold action. A warm 3D crew stands against a quiet painted plate. Preserve class, map, mode, modifiers, threat, save progress and focus order.|
|Lobby, friends, invitations and connection states|Test one and six silhouettes, host, guest, ready, joining, reconnect, failure, chat and long names. Preserve the feet-to-nameplate relationship across sizes. No account action needed.|
|Locker, cases and milestones|Neutral-lit preview with readable material separation. Keep thumbnails square, scrollbar gutter stable and rarity strips distinct. Test six tabs, expansion, scrolling and head replacements with fixtures. Preserve owned/equipped/locked states and duplicate explanations.|
|Class index, skills, armory and vendor|Portraits use the same approved rigs. Prioritize costs, availability, equipped state, perk effects, item comparisons, ammo and exits. No glow through disabled controls.|
|HUD and building|Preserve wave, stake, teammate, inventory counts, material costs, quick keys, invalid reasons, pickup labels, bars, minimap, boss warnings and hints. Check text stacking in 720p, split attention in the center and far-edge indicators.|
|Pause, settings, controls and backup|Unambiguous keyboard, controller and pointer focus. Retain the existing accessibility, brightness, motion, zoom and settings logic. Check conflict, reset, confirmation and cancel states without writing real saves.|
|End states|Show downed, spectator, reconnect, chapter transition, victory, failure and rewards with restrained framing. Restore camera and clear pooled effects before the next run.|
|2D fallback and browser|Keep current paths usable when models are disabled or unsupported. Share palette and silhouette lessons only through a separately approved port. Test desktop fallback on/off and actual browser HUD paths independently. Avoid increasing mobile or console memory by shipping desktop assets to the site.|

**Final life pass.** Start with rare wind and peripheral dust. Add rain streaks, dampness, drip rings, snow or ash by existing weather state. Add temporary impact marks, scorch, short-lived footprints and damage variants keyed to existing events. Keep marks off warning floors and avoid leaking unseen movement. Bound lifetimes, pool by map and clear on restarts. Preserve rating. No decorative state in the network snapshot. Audio remains outside this art assignment.
