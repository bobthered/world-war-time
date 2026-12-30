---
name: wwt-environment
description: Build and review World War Time isometric pixel-art environments in Godot, including water, ground, buildings, bank, props, interiors, vegetation, biome landmarks and arena entrances. Use for visual audits, asset replacements and scenery shader work. For the traveler, NPC meshes or wearable equipment, use wwt-characters.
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

Match physical water in `WorldChunk._wet`, `water` and `_path`. Keep foam and rock chips within the shore margin. Preserve the exact plank crossing, safe lava margin, fishing checks and ice behavior. Animate only grouped glints in whole time steps. Check both pond formulas, the river, crossings and negative coordinates. Style explored map cells in `world_map.gd` without revealing new cells.

## Verify

Run these from the repository root with the installed Godot executable and a graphical Compatibility renderer. The gallery rewrites its checked-in preview. Inspect the result before staging.

```powershell
godot --path game --rendering-driver opengl3 --script res://tests/scenery_gallery.gd
godot --path game --rendering-driver opengl3 --script res://tests/shoreline.gd
godot --path game --rendering-driver opengl3 --script res://tests/character_pixels.gd
godot --headless --path game --fixed-fps 60 --script res://tests/courtyard.gd
godot --headless --path game --script res://tests/expeditions.gd
```

Add new prop families to the gallery. Capture the changed area in a disposable playthrough. For shared shaders or streaming changes, run the exploration and phone checks in `game/README.md`. Inspect logs for shader compilation errors as well as the exit status. Keep test worlds and temporary captures out of commits.
