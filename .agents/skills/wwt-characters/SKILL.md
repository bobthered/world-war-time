---
name: wwt-characters
description: Build or revise human-proportioned 3D player characters, humanoid NPCs and wearable gear in World War Time's isometric pixel-art style. Use for Blender modeling, Godot rigging and eight-direction in-game previews. Skip for standalone portraits, terrain and gameplay-only changes.
---

# World War Time characters

Work from the World War Time repository root. Inspect `game/docs/traveler.png` for anatomy and plain clothing, `game/docs/knight.png` for equipment and `game/art/traveler.py` for the current mesh builder. Read the relevant project instructions. Preserve existing assets and the default player when adding a new character.

## Define a silhouette

- Pick a role, build, posture, recognizable haircut, dominant garment and one small contrasting accent. Match any supplied portrait in age, hair, complexion, clothing and accessories. Carry those cues around the back and sides. Make the character recognizable at gameplay size.
- Keep natural adult proportions, roughly seven to eight heads tall. Taper the torso, forearms, calves and ankles. Shape the jaw, hairline, shoulders, elbows, thumbs, heels and toes. Leave space between arms and ribs and between feet, even from above. Avoid box limbs and inflated heads.
- Use clear value changes where hair meets face, shirt meets trousers and boots meet the floor. Keep large areas quiet. Use vertex colors and the faceted lighting in `game/assets/knight.gdshader`. Set low gloss for skin and cloth. Reserve strong highlights for metal.

## Build the model

1. For a new NPC, make a separate source and scoped export using the helpers in `game/art/traveler.py`. Check the export path in `game/art/build_models.py` before running it. Use the existing traveler export only for player work.
2. Author in metres with Y up and +Z forward. `Part.ring` maps to Blender (x, -z, y). Build continuous contours with `Part.profile` sections ordered as height, half width, half depth, optional forward and side offsets. Start around 12 segments on major contours, 6 to 9 on small details. Use offsets to shape anatomy and fabric. Remove invisible detail and redundant loops first. Preserve silhouette, expression and bend clearance.
3. For a compatible rig, follow `game/scripts/knight.gd`. Keep hips at 0.948 m, shoulders at 1.448 m, ankle targets at 0.086 m and the crown near 1.86 m. Place origins at the joints. Limbs extend down local Y. The thigh and shin measure 0.455 and 0.475 m, upper arm and forearm 0.320 and 0.318 m. Keep feet on the ground and grips at the wrists. Check the current rig for name and side conventions.
4. Start the player in plain clothes with empty hands. Keep weapons, shield and armor separate. Pair each clothing mesh with the corresponding equipment at the same pivot. Swap only the worn slots and animate the visible mesh. Preserve collision, movement, saves and combat timing unless requested.

## Render and check

Run the relevant commands from the repository root with the installed executables. For the player use:

```sh
blender --background --factory-startup --python-exit-code 1 --python game/art/build_models.py -- --traveler
godot --headless --path game --import
godot --headless --path game --fixed-fps 60 --script res://tests/courtyard.gd
godot --path game --script res://tests/knight_gallery.gd
godot --path game --script res://tests/knight_gallery.gd -- --armored
```

For another model, point a separate gallery scene or script at the new asset and use distinct output paths. Keep a fixed orthographic camera at 45 degrees yaw and 35.264 degrees downward tilt. Turn the same posed mesh through eight 45-degree steps with a grounded shadow. Use a graphical renderer for previews.

Inspect every angle enlarged and in the 640 by 480 game at 12 pixels per metre with nearest scaling. Check idle, stride extremes, both elbows, weapon contact, mixed gear and any special poses. Correct floating, clipping, missing faces and lost silhouette in the model. Compare GLB bytes and visible triangle counts with the previous asset. Report measurements separately from any measured frame rates. Show the rendered sheet and state what was tested.
