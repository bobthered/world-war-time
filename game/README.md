# World War Time — Godot client

Start the [local backend](#local-backend) for first discovery. Open `project.godot` in Godot 4.7 (tested with 4.7.2) and press **F5** to explore the world. Move with **WASD** or **arrow keys**. Hold **D + S** for east or **D + W** for north. **F2** toggles diagnostics. **R** retries interrupted discovery. Open `scenes/courtyard.tscn` and press **F6** for the standalone movement sandbox.

## Exploring the world

A new playthrough starts six metres south of the landmark in sector (0, 0). The game resumes the last active slot on subsequent launches. The first visit requests a 3×3 neighborhood. Starting the game and exploring can permanently create missing server recipes. The client uses only local content when the neighborhood is already complete. Walking east into (1, 0) with the first nine sectors cached requests only (2, −1), (2, 0) and (2, 1).

Recipes and verified content live under `user://worlds/`, grouped by backend URL, world identity and schema. The reader supports prototype-v1, frontier-v1 and frontier-v2. New sectors use server-authored biome definitions and bank meshes. Sectors with a relic also use a downloadable pedestal. A damaged or missing asset can be downloaded independently. An unexpected server world identity stops new discovery and preserves existing local content. Cached ground remains playable offline. Mist marks missing sectors. Reconnect and press **R** to continue. Player position, inventory and timeline changes are outside this cache.

The server's 800-metre sectors are split into 32-metre chunks. A moving 5×5 window renders terrain sampled every four metres from the same weighted biome and elevation field as the atlas. The player follows the mesh surface. Nearby chunks share an integer origin to keep movement precise far from spawn.

The landmark stays passable. Godot adds local obstacles, pickups and wildlife using stable chunk coordinates and object keys. New sectors have one of three settlement plans, varied roads, a ruined arch and a chance of a sunstone. Cypress Fen joins meadow, forest and heath. Cottages have solid exteriors, streams and ponds are shallow, and the main trails stay open. An in-game day lasts eight minutes of play. See [Adding world content](CONTENT.md) for biome, model and versioning details.

**Danger** shows the stored sector level. New sectors take the discovering player's level at acquisition, including prefetched neighbors. The first insert wins and the level is bounded to 0–100. The atlas defaults to level 1. Prototype sectors stay at level 1. Returning at a different level or switching playthroughs leaves that difficulty unchanged.

### World map

Press **M** during play to pause and open the north-up map. The arrow shows the traveler's position and facing. Pan with **WASD**, the arrow keys or a mouse drag. Zoom with **+** and **−** or the mouse wheel. Press **Space** to center on the traveler. **M** or **Esc** returns to play.

Each slot charts terrain within roughly 26 metres of the traveler in two-metre cells. Entering a sector starts charting its nearby ground. The rest stays hidden until you explore it. Zoom out to see the coordinates of sectors you have entered. The map records paths, water, biomes, houses, shrines and ruins as you discover them. Opening or panning the map never requests recipes.

Map history lives in the playthrough's local saves and stays available offline, even for distant areas. A save made before the map existed begins charting at its saved position. Previously downloaded sectors are shared across slots and cannot establish where that traveler walked.

## Your first playthrough

Approach the red maple just above and left of the starting spot. Press **E** when the prompt appears to chop it for three wood. Open the gold chest to the right of the shrine for coins, healing herbs and a weapon. Fight the two ember beetles near the stream and pond. When a beetle shows **!**, roll clear or interrupt it with a hit. Each drops a shell. Press **I** and then **C** to turn the wood and both shells into a vest.

| Input | Action |
| --- | --- |
| WASD or arrows, hold Shift | Walk or sprint |
| Space | Roll in the movement or facing direction with brief damage immunity |
| J or left click | Swing in the direction the traveler faces. Chain up to three strikes |
| K or right click | Hold to guard against frontal attacks. Press just before contact to parry |
| Q | Cycle through weapons in the bag |
| WASD or arrows in a grid | Select a cell |
| Enter or E in the bag | Equip a weapon or consume an herb |
| Delete twice in the bag | Discard the selected stack. Another key cancels. |
| Tab at a bank | Switch between bag and vault |
| Enter or E at a bank | Deposit or withdraw the selected item or stack |
| E | Chop, gather, open a chest, talk to Mira or rest at a shrine |
| 1–4 at Mira's stall | Accept or collect the bounty, buy an herb, improve the equipped weapon or reinforce armor |
| B in inventory | Switch fighting style from level 2 |
| H | Consume an herb to restore up to 35 HP |
| M | Open or close the world map |
| I or Esc | Pause and open or close the inventory and playthrough menu |
| C in inventory | Craft and equip the shell vest for five extra defense |
| 1, 2 or 3 in inventory | Save and switch playthroughs |
| F5 while playing | Save immediately |

### Inventory, banks and death

A new slot starts at level 1 with a sword and an axe. **I** opens the 4×4 bag. Each weapon uses one cell, including your equipped weapon. A stack holds up to 99 coins, 20 wood or shells, 10 herbs or fangs, or 5 sunstones. A full bag leaves unclaimed resources and chests in place. Enemy loot that won't fit stays at the enemy's home until collected or the life ends.

Look for the **Bank** sign just southeast of each shrine. Press **E** nearby. All banks in a slot share one 6×4 vault. Use **Tab** to select the other grid and **Enter** to move a stack. Press **Esc** to leave. A deposited weapon retains its exact stats and upgrades. Old saves automatically move excess resources to the vault.

**Death returns you to sector (0, 0) at level 1 with zero XP, full health and stamina, an empty bag and fists. Banked items survive.** Armor, styles, quests, map exploration and changes to the world reset for this life. Other slots, cached assets and sector danger stay intact. Recover a banked weapon or open the starter chest to rearm.

Every chest rolls a weapon. Each enemy has a 25% weapon chance. The sector seed and loot source determine sword or axe, damage, stamina cost, swing duration and rank. The roll survives reloads. Inspect each item before equipping it.

### The Western Hunt

Find Mira just west of the starting shrine. Press **E** and **1** for her bounty. Follow the western road toward the pond. The wolf signals its charge with **!!** and commits to its original direction. Sidestep or face it and press **K** just before impact. The first 0.17 seconds of guard can parry, stunning the attacker for 1.25 seconds. Repeated taps have a 0.64-second cooldown. Holding guard drains stamina and a regular block costs 22 stamina. Attacks from behind bypass guard.

Tap **J** again within 0.45 seconds after each swing ends. The second and third hits deal 125% and 180% damage. Taking damage or changing weapons breaks the chain. Higher danger increases enemy health, damage, XP and coins, and shortens warnings.

Return to the same Mira for 20 coins, a sunstone and 30 XP. Each village pays once per life. A kill before accepting still counts. Use fangs, wood and coins to temper the active weapon (Rare, +7 attack). A sunstone and coins upgrade it to Sunforged (Epic, +18 total). Each weapon improves independently. A shell vest can gain another 9 defense with two fangs and 20 coins. Roaming wolves in new sectors provide additional fangs.

At level 2, open the inventory and press **B** to cycle through Duelist (+20% attack), Warden (+8 defense) and Scout (+40 maximum stamina). Only one bonus applies at a time. Changing styles does not refill stamina.

### Local saves

Three independent playthroughs share the downloaded world. Each stores position, facing, time, stats, equipment, inventory, harvested objects, opened chests and defeated enemies. Living enemies return to full health and their patrols when their chunk loads again. Switch to an unused slot to see the original tree and the starter weapons. Switch back to see the stump and your own inventory.

Saves live in `user://worlds/<backend hash>/<world ID>/journeys/`, alongside the immutable `v1/` cache. Godot saves every ten seconds of play, on rewards, rest, equipment or inventory changes, slot switches, loss of focus and normal exit. Each slot alternates between two checksummed snapshots. The newest readable revision wins. If both are damaged, choose another slot while preserving the affected files. Back up the entire world directory to keep both progress and offline content.

On Windows, install the standard editor with `winget install --id GodotEngine.GodotEngine --exact --source winget --scope user`. Restart your terminal after installation to pick up PATH changes; if command aliases are unavailable, run the executable from the installation directory.

## Rendering and models

Both 3D and UI render at 640×480. The window starts at 1280×960 and keeps the largest integer scale that fits, with borders as needed. The Compatibility renderer uses flat vertex colors and stepped lantern light. Scene and font antialiasing are disabled.

The orthographic camera looks across the world at 45° yaw and 35.264° downward tilt. This gives all three axes equal scale in the isometric view. WASD and the arrow keys follow the screen.

The view spans 40 metres vertically in the image plane (12 pixels per metre). The camera rounds the target in that plane and moves at most one native pixel on each axis per rendered frame. At 30 fps this matches the traveler's horizontal speed of 2.5 m/s. At lower frame rates the camera can trail behind. Movement away from the camera center is limited at 15% of the viewport width or height so the traveler stays visible.

The courtyard measures 64 metres between opposing wall centers. The traveler stands about 1.86 metres tall, the stone lanterns reach 3 metres and the maples inside the walls range from roughly 11 to 17 metres. Foreground branches cut away around the traveler to reveal the path. The forest beyond the walls is scenery.

The [Dead Cells art breakdown](https://www.gamedeveloper.com/production/art-design-deep-dive-using-a-3d-pipeline-for-2d-animation-in-i-dead-cells-i-) inspired the small silhouettes and sharp edges. This project renders original 3D models in real time.

Godot imports the checked-in GLBs from `assets/`. Edit `art/build_models.py` to regenerate the models with Blender 5.3.1. Run this from the repository root, then let Godot reimport the assets.

```powershell
& 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe' --background --factory-startup --python-exit-code 1 --python game/art/build_models.py
```

## Local backend

From `backend/`, run `npm run dev`. Backend database setup is documented in [the backend README](../backend/README.md).

The client defaults to `http://127.0.0.1:43126`. Press **F2**, then **Test API connection** to check the asset manifest and read sector count and area from `/api/world/stats`. Both checks are read-only.

Change `world_api/base_url` in `project.godot`, or launch Godot with the `WWT_API_BASE_URL` environment variable set. Restart Godot after changing its inherited environment. `world_api/timeout_seconds` controls the request timeout.

## API client

The `WorldApi` autoload provides asynchronous methods:

- `await WorldApi.get_asset_manifest()` — read available asset metadata.
- `await WorldApi.get_world()` — check world identity before expanding an existing cache.
- `await WorldApi.get_world_stats()` — read server-wide discovery totals.
- `await WorldApi.get_world_diagnostics(center, radius)` — check existing terrain boundaries within a radius of 0–4 quadrants.
- `await WorldApi.get_quadrant(Vector2i(x, y))` — read an existing recipe; a missing recipe returns 404.
- `await WorldApi.acquire_quadrants(missing_coordinates, level)` — POST only the supplied 1–9 unique `Vector2i` coordinates. The level travels in the `X-WWT-Level` header. This may permanently create server recipes. Skip the call when no coordinates are missing.

Each returns `{ok, status, data, error}`. Errors contain `code` and `message`; transport failures use status 0 when there is no HTTP response. There are no automatic retries or background refreshes. Native Godot HTTP requests do not require browser CORS configuration or an Origin header. See the [backend API contract](../backend/docs/api.md) and [Godot HTTPRequest reference](https://docs.godotengine.org/en/stable/classes/class_httprequest.html).

`await WorldApi.get_asset_bytes(path, byte_count)` returns a bounded byte array for local verification. The client checks the exact size and SHA-256 before decoding each asset.

## Validation

With the Godot executable on PATH, from the repository root:

```powershell
godot --headless --path game --import
godot --headless --path game --fixed-fps 60 --script res://tests/courtyard.gd
godot --headless --path game --fixed-fps 30 --script res://tests/courtyard.gd
```

Run the project and press **Test API connection** with the backend running; repeat with it stopped to check the recoverable error state. Generated `.godot/` files are ignored by the root Git configuration; keep script `.uid` files if your editor creates them.

### Walk across a sector boundary

Start a fresh [temporary backend](../backend/README.md#try-a-temporary-world-without-atlas) with `npm run demo` from `backend/`. Leave the demo empty. In a separate PowerShell terminal at the repository root, run the following after importing the project. Use real time for HTTP so the request timeout runs at normal speed.

```powershell
$previous = $env:WWT_API_BASE_URL
try {
    $env:WWT_API_BASE_URL = 'http://127.0.0.1:43128'
    godot --headless --path game --max-fps 60 --script res://tests/exploration.gd
} finally {
    $env:WWT_API_BASE_URL = $previous
}
```

The test starts the F5 scene at (794, 400) metres using an isolated test cache and walks across X = 800 and back. It checks the two POSTs, all twelve stored recipes, terrain seams, camera steps, repeatable layout, offline travel, missing-sector restrictions, world identity and damaged asset recovery. [Inspect the result](http://127.0.0.1:43128/world?x=1&y=0&radius=2) before stopping the demo. Stopping it discards the temporary world.

The same run invokes `tests/gameplay.gd` offline with isolated saves. It checks tree collision, chopping, independent slots and restart, chest loot, sprinting, dodging, damage immunity, both weapons, two beetle encounters, leveling, crafting, respawn, shrine rest, autosave and recovery after an interrupted write.

The map checks cover hidden prefetched terrain, sector entry and backtracking, blocked boundaries, negative coordinates, keyboard navigation, pause behavior, independent slots, offline reload and pre-map save compatibility.

The same run checks a level-13 crossing and a level-one offline visitor, road alignment, fen weights, a wolf charge and parry, the three-hit combination, merchant transactions, bounty and gear persistence, fighting styles, level 1 resets, bag limits, vault transfers, migration, procedural stats and save isolation. Combat tests reposition the traveler between checks and supply extra crafting materials for the final upgrades.
