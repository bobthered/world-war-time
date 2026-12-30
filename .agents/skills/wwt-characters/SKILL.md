---
name: wwt-characters
description: Build or revise flat-shaded, compact 3D player characters, humanoid NPCs and wearable gear in World War Time's isometric pixel-art style. Use for Blender modeling, Godot rigging and eight-direction in-game previews. Skip for standalone portraits, terrain and gameplay-only changes.
---

# World War Time characters

Work from the World War Time repository root. Use the equipped hero in `game/docs/dawn-meadow.png` and the unarmed hero in `game/docs/lantern-vale.png` as the gameplay-size reference. Compare the residents and their portraits in `game/docs/villagers.png` and the live shop in `game/docs/outfitter.png`. Inspect `game/docs/traveler.png` for anatomy and plain clothing, `game/docs/knight.png` for equipment and `game/art/traveler.py` for the current mesh builder. Read the relevant project instructions. Preserve existing assets and the default player when adding a new character.

## Define a silhouette

- Pick a role, build, posture, recognizable haircut, dominant garment and one small contrasting accent. Match any supplied portrait in age, hair, complexion, clothing and accessories. Carry those cues around the back and sides. Make the character recognizable at gameplay size.
- Build a compact silhouette roughly 2.4 heads tall, excluding the plume. At 21 world pixels per metre aim for a head about 21 pixels wide and an equipped figure about 50 pixels high. Use a square face, two short dark vertical eyes, a broad hair or helmet shape, short tapered limbs, distinct mitts and chunky boots. Keep the eyes clear of the brim. Omit tiny facial features, catchlights and cheek dots. Keep enough room between the boots to see the step from above. Tilt the face toward the camera and check the back of the head for a distinctive silhouette.
- Use clear value changes where hair meets face, shirt meets trousers and boots meet the floor. Keep large areas quiet. Use vertex colors and the two-tone shading in `game/assets/knight.gdshader`. Keep skin and cloth matte. Reserve a single narrow highlight for metal. On the traveler, keep the red scarf and its free end visible against a navy torso. For the equipped version use a blue steel cap, thin gold brow, upright red plume, small teal shield with a gold diamond and a bright blade.

## Build the model

1. Build villagers in `game/art/people.py` with the `--people` export. Use `game/art/traveler.py` for articulated player meshes. Both use `Part` and `face()` in `game/art/character_parts.py`. Reuse the traveler's cheek shape, eye spacing, proportions, glove and boot scale. Reserve pure black for the two eye panels. Their vertices are identified by color in `knight.gdshader`. Check the export path in `game/art/build_models.py` before running it.
2. Author in metres with Y up and +Z forward. `Part.ring` maps to Blender (x, -z, y). Build continuous contours with `Part.profile` sections ordered as height, half width, half depth, optional forward and side offsets. Start around 12 segments on major contours, 6 to 9 on small details. Use offsets to shape anatomy and fabric. Remove invisible detail and redundant loops first. Preserve silhouette, expression and bend clearance.
3. Follow the pivots in `game/scripts/knight.gd`. Keep hips at 0.58 m, shoulders at 0.961 m, ankle targets at 0.15 m, the face pivot at 1.677 m and crown near 2.3 m. Limbs extend down local Y. Both leg segments measure 0.24 m, the upper arm 0.235 m and the forearm 0.251 m. Keep feet grounded and grips at the wrists. Preserve name and side conventions.
4. Start the player in plain clothes with empty hands. Keep weapons, shield and armor separate. Pair each clothing mesh with the corresponding equipment at the same pivot. Follow the seven slots in `Inventory.SLOTS` for weapon, shield, head, chest, hands, legs and feet. Show only worn gear on the model. Carried items and banked spares have no visual effect. Preserve collision, movement, saves and combat timing unless requested.
5. Animate the live 3D rig in eight poses per two-step cycle, with opposing arms and legs and a readable contact pose. Use the current walk and sprint defaults of 3.6 and 5.6 steps per second. Check the cadence and a full change of equipment in Godot.

## Match residents to the player

- Preserve the existing Face00 through Face31 portrait indices and settlement keys. Vary hair, build, tunic, mantle and silhouette using `LOOKS` in `people.py`. Keep the same expressive two-bar face under braids, hoods, hats and brows. Check that each face matches its dialogue portrait. Keep shop counters separate.
- Bake the idle head tilt around the 1.677 m pivot using −0.285 radians about X and a final pivot height of 1.65 m. Keep the eye anchor in `People.character()` in sync with this transform. Use that function for gameplay and gallery renders so residents share the player's shader and scale.
- Inspect a resident beside the player, both indoors and outdoors. Check the contact shadow and interaction outline. Verify the full portrait sheet after changing any shared geometry.

## Render and check

Run the relevant commands from the repository root with the installed executables. The following commands rebuild and verify the player.

```sh
blender --background --factory-startup --python-exit-code 1 --python game/art/build_models.py -- --traveler
blender --background --factory-startup --python-exit-code 1 --python game/art/build_models.py -- --people
godot --headless --path game --import
godot --headless --path game --fixed-fps 60 --script res://tests/courtyard.gd
godot --path game --script res://tests/knight_gallery.gd
godot --path game --script res://tests/knight_gallery.gd -- --armored
godot --path game --script res://tests/villager_gallery.gd
godot --path game --script res://tests/character_pixels.gd
```

For another model, point a separate gallery scene or script at the new asset and use distinct output paths. Keep a fixed orthographic camera at 45 degrees yaw and 35.264 degrees downward tilt. Turn the same posed mesh through eight 45-degree steps with a grounded shadow. Use a graphical renderer for previews.

The gallery checks the underlying geometry. Also capture the live world at its native pixel density. The blue silhouette channel in `outlines.gd` marks characters for 2 by 2 samples in `daylight.gdshader`. Pure blue follows the traveler's feet. Cyan and magenta align residents to the world grid while retaining their interaction outlines. Check that both eyes hold equal whole pixel widths as the head bobs. The graphical pixel test measures walking and sprinting with and without a hat at three zoom settings. Check the face and scarf while walking, turning and standing still. Keep the HUD at display resolution.

Inspect every angle enlarged and in the 640 by 480 game at 21 pixels per metre with nearest scaling. Check idle, stride extremes, both elbows, weapon contact, mixed gear and any special poses. Correct floating, clipping, missing faces and lost silhouette in the model. Compare GLB bytes and visible triangle counts with the previous asset. Report measurements separately from any measured frame rates. Show the rendered sheet and state what was tested.
