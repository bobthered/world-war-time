---
name: wwt-environment
description: Build and review World War Time isometric pixel-art environments in Godot, including water, ground, buildings, bank, props, interiors, vegetation, sector hue shifts, biome variety, destructible terrain props, biome landmarks and arena entrances. Use for visual audits, asset replacements and scenery shader work. For the traveler, NPC meshes or wearable equipment, use wwt-characters.
---

# World War Time environment

Work from the World War Time repository root. Read the applicable project instructions and the rendering section of `game/README.md`. Compare an in-game view from `game/docs/lantern-vale.png`, `pond.png`, `ford.png`, `outfitter.png` or `arena.png` with the family sheet `game/docs/scenery.png`. The sheet fits individual silhouettes into each cell. Judge scale and detail in gameplay.

## Trace the visible object

- Find the actual placement and material in `game/scripts/world_chunk.gd`, `interior.gd`, `people.gd`, `courtyard.gd` or `boss_arena.gd`. A matching name in a historical Blender export is insufficient to identify the running asset.
- Use `landscape.gd` for vegetation, cliffs and stone. Use `scenery.gd` for buildings, prop families and furnishings. Choose one strong identifying shape such as a roof crest, gold vault lock, striped shop awning or cross-braced case. Differentiate pickups by silhouette as well as color.
- Preserve the generator's random draws, placement keys, sector coordinates, interaction targets, collision sizes, door thresholds, light positions, loot and harvest states. Seed decorative variations independently, bound variant counts and cache meshes. Keep verified GLBs, their manifest identities and old-world fallbacks usable. Fit new trim around an existing downloaded landmark.
- If a design needs both player-scale objects and a human, follow `wwt-characters` for the human. Compare a live scene with the objects equipped or the merchant in place.

## Build for the gameplay camera

- Check a 480-pixel-high world at 21 pixels per metre, 45° yaw and 35.264° downward tilt. Keep antialiasing off, nearest scaling and the full-resolution UI separate. The player is roughly 2.3 metres tall. Aim for at least a two-pixel sample across a defining feature. Use a few large masses and stepped edges with smaller, uneven groups of highlights.
- Reuse the existing stone, wood, brass and roof ramps. Use deep plum in shadow, cool violet stone, peach caps on warm wood, teal and rose accents. Give a bright face a cooler, darker side. Save pale lemon and bright cyan for focus points. Check the silhouette in shadow, daylight and lantern light.
- Batch triangles in one cached ArrayMesh with flat vertex colors. Use the display-color pigment branch of `game/assets/paint.gdshader` for procedural inks. Verified glTF colors use the linear path. Keep vertical decals clear of their surface and avoid coplanar faces. Place front-facing details along local +Z with a rotation of PI/4 about Y in the world. Cottages and doors retain their collision-aligned orientation.
- Keep the terrain and props locked to the world, the traveler locked to the feet and the outline mask synchronized with the foreground cutaway. Inspect a walking sequence at a doorway and behind a canopy. Check that the mask clears when the player steps away.

## Water and ground

Use `game/assets/brush.gdshaderinc` for grouped 1×1, 2×1 and 2×2 strokes. In `ground.gdshader` the sector coordinates are east and north in metres. Project the brush along the sum and difference of these axes. Keep periodic detail continuous over 800 metres. Avoid screen-space randomness and slowly sliding noise.

Match physical water in `WorldChunk._wet`, `water` and `_path`. Keep foam and rock chips within the shore margin. Roads stop at water. Only a player-built bridge may render planks and open passage. Keep deck rows aligned across chunk seams and test both banks, unbuilt water, map changes and reload. Preserve the safe lava margin, fishing checks and ice behavior. Animate only grouped glints in whole time steps. Check both pond formulas, the river, crossings and negative coordinates. Style explored map cells in `world_map.gd` without revealing new cells.

## Sector art and harvesting

Compare the eight panels and paired meadow views in `game/docs/biomes.png`. On a fixed camera and light, each family should read from its ground marks and silhouette. Use raspberry crowns on teal meadow, stepped jade cedars on deep forest, dune ribbons with cacti, ice shelves with blue shards, reed beds with trailing yellow willows, dark lava crust with glowing vents, chipped masonry with marked pillars and slate faults with ore crags. Keep hot ground and attack warnings unmistakable.

- Keep one float per Voronoi sector. An integer is pure. Use the smaller share as fade depth from each actual Voronoi edge toward the site. With 0.75 the border is meadow, 12.5% inward is an even mix and 25% inward is solid forest. Test every edge and both dominant families. The origin keeps the tutorial woods to the west. Keep each habitat's base color stable inside a sector. Use Regions.display_hue for the whole sector. New nonstarter shifts have magnitude 16–32 degrees. Boost faint stored angles only at draw time. Keep missing angles and the starter neutral. Never draw fresh colors per chunk or frame.
- Read `game/CONTENT.md` and `backend/docs/api.md` before editing generation. Preserve the signed variation around the neighbor mean, including diagonals, and old records. Use Regions.blend for surfaces and explored map tint. Use Regions.growth for stable mixed specimens. Keep wildlife on its dominant habitat. Use the same site weights for terrain color and CUSTOM0. Check the map, vegetation, banks, rivers, ponds and ridges. Apply the shift just once per color. Keep downloaded palettes intact.
- For resource sites, connect WorldChunk.HARVEST, the scatter rule, interaction label, reward, durability and collision. Preserve IDs and random draw order. Use /cuts for trees and /hits for formations. Check partial progress, bag space, depletion after reload and death. Keep pass barriers, town entrances and decorative ridge caps intact.
- Compare two angles of the same scene with the same seed. Inspect the full gallery and an explored seam for hue jumps or changed reachability. Update the sheet, harvest tests, guide and skill together when expanding the catalog.

## Streets and interiors

Keep the same orthographic scale indoors and out, including zoom overrides. Keep the market doorstep, resident IDs and clear aisles. Match the lot keys to the server placements. Keep Terrain.lane_edge and the ground shader in sync, and test doors and quest arrows at all three town sizes. Anchor walls, trim, firelight, furnishings and collision to the same seeded room dimensions. Check the four room types in game/docs/interiors.png.

## Irregular 2D silhouettes

Use the **meadow oak** in the first panel of `game/docs/biomes.png` as the visual standard for every destructible environment item. Compare it with the isolated oak in `game/docs/scenery.png`. Preserve the oak itself. At the default gameplay zoom each prop should read as a flat pixel illustration on the ground, even though the scene uses 3D meshes.

- Sketch the outer contour in large, uneven steps. Break symmetry with an off-center high point, chipped corners, overhangs, short gaps and clusters of different sizes. Use broad connected patches of light, middle tone and deep shadow. Let a few bright pixels describe the material. Avoid smooth cones, cylinders, repeated rings, evenly spaced teeth, scattered noise and gradients.
- Let the material determine the outline. Build cedar boughs in overlapping sprays, cactus pads in lobes, ice in broken fans, willows in hanging curtains, lava in a cracked lip, ruins in chipped slabs, and ore in a low fractured mass. Keep the shapes recognizable without color or action text.
- Draw new harvest designs in `game/scripts/harvest_art.gd` with dots for negative space and digits for palette indices. Use the existing horizontal runs, pitch compensation, placement variant and shared ink shader. For trees keep the trunk, root and stump alignment. For other props bring the bottom pixels to the ground. Preserve wind, hue, foot shadows, interaction outlines and the cutaway around the player.
- Review all three variants beside the oak at 21 pixels per metre in `game/docs/harvest.png`. The scenery gallery script renders the lineup as well as the isolated props. Check gaps at the root, clipped edges and distracting repeat patterns. Run both gallery scripts below and inspect the actual Godot renders before accepting the art.

## Verify

Run these from the repository root with the installed Godot executable and a graphical Compatibility renderer. The gallery rewrites its checked-in preview. Inspect the result before staging.

```powershell
godot --path game --rendering-driver opengl3 --script res://tests/biome_gallery.gd
godot --path game --rendering-driver opengl3 --script res://tests/scenery_gallery.gd
godot --path game --rendering-driver opengl3 --script res://tests/settlement_gallery.gd
godot --path game --rendering-driver opengl3 --script res://tests/shoreline.gd
godot --path game --rendering-driver opengl3 --script res://tests/character_pixels.gd
godot --headless --path game --fixed-fps 60 --script res://tests/courtyard.gd
godot --headless --path game --script res://tests/expeditions.gd
```

Add new prop families to the gallery. Capture the changed area in a disposable playthrough. For shared shaders or streaming changes, run the exploration and phone checks in `game/README.md`. Inspect logs for shader compilation errors as well as the exit status. Keep test worlds and temporary captures out of commits.
