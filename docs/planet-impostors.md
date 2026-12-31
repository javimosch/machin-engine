# Planet impostors: plan

Status: **built for trees (2026-12-30), see "What was built" at the end**; rocks, the orbit cube map and the extra far rings were not needed (the cube-sphere planner already covers orbit to ground). Context: `spikes/planet` renders an Earth-sized planet two ways (ray march, orbit to ground; splat cache, ground flight). This plan says what impostors we need so one world can be drawn from orbit to eye height at 352x192 without a mode switch or a popping horizon.

## Why
- Splat rings stop at ~9 km and trees stop at 300 m. Beyond that the world is empty sky or a flat colour. Extending rings costs ~70k splats per doubling; extending trees by splats costs ~5 splats per pixel of forest. Impostors give the far field at about one cheap quad per object or one texture per region.
- Orbit and high altitude currently need the 1-3 s/frame ray march. A cached planet impostor makes them cheap.

## What counts as an impostor here (four kinds, built in this order)
1. **Tree and rock billboards (far objects, 300 m to ~5 km).** Bake each tree species/size variant from the splat generator into an atlas: 8 azimuths x 2 elevations, ~48 px per view (colour + alpha + depth offset), through the same splat renderer drawing to an offscreen target. Runtime: one camera-facing sprite per tree, the nearest atlas view picked by the angle, z-tested at the tree base, fog applied per pixel like splats. Software cost: a tree at 1 km is ~3 px, so ~tens of ns each; 70k trees to 3 km is ~3-5 ms. The engine already has flipbook sprites (mesh mode 7) and etincelle bakes atlases; reuse the sprite path and the PNG atlas format. Mid band (300-800 m): a 30-splat low tree so the hand-off is not a flat card.
2. **Forest as terrain colour (beyond ~5 km).** Bake tree density into the albedo of the coarse splat rings (darker, rougher canopy tone, small vertical relief) so forests read at the horizon with zero objects.
3. **Far terrain ring (to ~100-400 km at low altitude).** Not an impostor but the cheap first step: add three more splat levels (spacing 200 m, 400 m, 800 m). Measure first; only if still too slow, replace levels above ~10 km by a baked panorama (height + colour in an octahedral map around the camera, rebuilt when the camera moves > 1 km, same idea as mote's depth hull).
4. **Planet impostor (orbit).** Bake the ray-marched planet into a cube map (6 x 256^2, colour + height) per sun direction; from orbit each pixel is a cube-map lookup plus atmosphere limb (analytic, already cheap). Blend into the splat ground between ~200 km and ~20 km altitude. This removes the 1-3 s/frame orbit cost.

## Rules for every impostor (the engine contract)
- Pure function of (planet seed, sun, camera): atlases and cube maps are baked deterministically, hashed, and the hash is part of the frame hash; Linux server and Windows desktop must agree (the splat frame hash already does).
- Distance bands overlap by one brick/ring and fade by dithered coverage (deterministic hash dither), never a hard switch. The popping metric below decides pass/fail.
- No per-frame allocation; caches are bounded (existing splat cache resets at 3.2M splats; impostor atlases are fixed size).
- Built with `machin build --safe` first; the Windows safe build already found two bugs in the splat code that release builds hid.

## Stages and what to measure
| Stage | Deliverable | Measure |
|---|---|---|
| I1 | Tree atlas baker (`planet bake-trees`), atlas PNG + hash | bake time, atlas size, hash equal across machines |
| I2 | Billboard trees 300 m-3 km + fade band to the splat trees | ms/frame added, splat count saved, popping score |
| I3 | Forest tone in coarse rings; rocks as a second atlas | horizon looks forested without objects; ms |
| I4 | Extra far rings; decide on panorama impostor from numbers | ms/frame, visible range at 1.8 m and 600 m altitude |
| I5 | Cube-map planet impostor + blend to ground | orbit frame ms (target < 40 ms), seam score in a descent replay |
Popping score = mean absolute pixel difference between consecutive frames of a slow replay at the band edge, divided by the same measure on a band-free stretch (target < 1.5).

## Risks
- Billboard parallax at grazing views (trees seen from above during descent): use the elevation views and cross-fade to splats under ~400 m altitude.
- Atlas colour must match baked splat lighting and the haze; bake with the same sun and fog function, apply fog at runtime.
- Memory: far-field trees need positions only (a hash of the cell), not stored geometry; keep it that way.
- The ground height is a ray-march-grade field; cell tree tests call it once per candidate (0.7 us), fine to ~100k cells per frame only if cached per cell like today.

## Not in scope
Buildings, roads, clouds as volumes, water reflections. Mote's own GPU brick pipeline. Anything needing a window or GPU.

## What was built (games/planet/trees.src, sphere mode)
The plan above said billboards from a baked atlas. In this engine the splat pipeline already is a point-sprite system, so an impostor became a **coarser splat set of the same tree**, with no new primitive, no atlas and no extra draw path:
- A tree is a pure function of its cell on the cube face (level 20, ~9.5 m cells): position, height and species come from the same height/moisture/slope rules at every distance, so it is the same tree whichever level draws it.
- Each terrain brick of level >= 15 (splats <= 10 m) owns the trees inside its patch in a tree slot of 512 splats beside it (unused entries have radius 0 and are skipped by the draw). The detail follows the brick level, which follows the distance: level >= 20 (< ~150 m) full tree (trunk 28 + canopy 164), 19-18: 24 splats, 17: 6, 16: 2, 15: 1 (to ~2.6 km). Planning cost stays tied to the brick count (about 1,400 bricks at ground level), not to the number of cells (millions within a few km).
- Beyond ~2.6 km forests are carried by the terrain: canopy height (+9 m) and darker tone once splats are tree-sized (>3 m).
Measured: a ground frame with trees 33 ms cached on the Linux server (1,433 bricks, 8 threads); the scripted flight 28.4 ms mean / 61 ms worst on the Windows desktop (26.7 / 54 without trees); frames are identical on 1 and 8 threads and under `--safe` (pinned in `tests/planet.sh`). Orbit-to-ground still never switches modes.
Not done: dithered cross-fade between detail levels (trees pop when a brick changes level), rocks, tree shadows on the ground, species variety, `planet-impostors` popping score.
