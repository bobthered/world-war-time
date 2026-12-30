---
name: wwt-characters
description: Build or revise compact 3D player characters, humanoid NPCs and wearable gear in World War Time's isometric pixel-art style. Use for Blender modeling, Godot rigging and eight-direction in-game previews. Skip for standalone portraits, terrain and gameplay-only changes.
---

# World War Time characters

Work from the World War Time repository root. Inspect `game/docs/traveler.png` for anatomy and plain clothing, `game/docs/knight.png` for equipment and `game/art/traveler.py` for the current mesh builder. Read the relevant project instructions. Preserve existing assets and the default player when adding a new character.

## Define a silhouette

- Pick a role, build, posture, recognizable haircut, dominant garment and one small contrasting accent. Match any supplied portrait in age, hair, complexion, clothing and accessories. Carry those cues around the back and sides. Make the character recognizable at gameplay size.
- Build a compact silhouette about two heads tall with expressive eyes, broad hair shapes, short tapered limbs, distinct mitts and chunky boots. Keep enough room between the boots to see the step from above. Tilt the face toward the camera and check the back of the head for a distinctive silhouette.
- Use clear value changes where hair meets face, shirt meets trousers and boots meet the floor. Keep large areas quiet. Use vertex colors and the faceted lighting in `game/assets/knight.gdshader`. Set low gloss for skin and cloth. Reserve strong highlights for metal.

## Build the model

1. Build villagers in `game/art/people.py` with the `--people` export. Use `game/art/traveler.py` for articulated player meshes. Check the export path in `game/art/build_models.py` before running it.
2. Author in metres with Y up and +Z forward. `Part.ring` maps to Blender (x, -z, y). Build continuous contours with `Part.profile` sections ordered as height, half width, half depth, optional forward and side offsets. Start around 12 segments on major contours, 6 to 9 on small details. Use offsets to shape anatomy and fabric. Remove invisible detail and redundant loops first. Preserve silhouette, expression and bend clearance.
3. Follow the pivots in `game/scripts/knight.gd`. Keep hips at 0.58 m, shoulders at 0.961 m, ankle targets at 0.15 m, the face pivot at 1.677 m and crown near 2.3 m. Limbs extend down local Y. Both leg segments measure 0.24 m, the upper arm 0.235 m and the forearm 0.251 m. Keep feet grounded and grips at the wrists. Preserve name and side conventions.
4. Start the player in plain clothes with empty hands. Keep weapons, shield and armor separate. Pair each clothing mesh with the corresponding equipment at the same pivot. Swap only the worn slots and animate the visible mesh. Preserve collision, movement, saves and combat timing unless requested.
5. Animate the live 3D rig in eight poses per two-step cycle, with opposing arms and legs and a readable contact pose. Use the current walk and sprint defaults of 3.6 and 5.6 steps per second. Check the cadence and a full change of equipment in Godot.

## Render and check

Run the relevant commands from the repository root with the installed executables. The following commands rebuild and verify the player.

```sh
blender --background --factory-startup --python-exit-code 1 --python game/art/build_models.py -- --traveler
godot --headless --path game --import
godot --headless --path game --fixed-fps 60 --script res://tests/courtyard.gd
godot --path game --script res://tests/knight_gallery.gd
godot --path game --script res://tests/knight_gallery.gd -- --armored
```

For another model, point a separate gallery scene or script at the new asset and use distinct output paths. Keep a fixed orthographic camera at 45 degrees yaw and 35.264 degrees downward tilt. Turn the same posed mesh through eight 45-degree steps with a grounded shadow. Use a graphical renderer for previews.

Inspect every angle enlarged and in the 640 by 480 game at 21 pixels per metre with nearest scaling. Check idle, stride extremes, both elbows, weapon contact, mixed gear and any special poses. Correct floating, clipping, missing faces and lost silhouette in the model. Compare GLB bytes and visible triangle counts with the previous asset. Report measurements separately from any measured frame rates. Show the rendered sheet and state what was tested.
