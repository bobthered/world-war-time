# World War Time — Godot client

Open `project.godot` in the standard Godot 4.7 editor (tested with 4.7.2) and press **F5** to play the 3D courtyard. Move with **WASD** or **arrow keys**. **F2** toggles backend diagnostics. The courtyard runs locally without a server.

On Windows, install the standard editor with `winget install --id GodotEngine.GodotEngine --exact --source winget --scope user`. Restart your terminal after installation to pick up PATH changes; if command aliases are unavailable, run the executable from the installation directory.

## Rendering and models

Both 3D and UI render at 640×480. The window starts at 1280×960 and keeps the largest integer scale that fits, with borders as needed. The Compatibility renderer uses flat vertex colors and stepped lantern light. Scene and font antialiasing are disabled.

The orthographic camera looks diagonally across the courtyard at 45° yaw and 35.264° downward tilt. This gives all three axes equal scale in the isometric view. WASD and the arrow keys follow the screen, so holding two directions follows the diagonal paths.

The view spans 40 metres vertically in the image plane (12 pixels per metre). The camera rounds the target in that plane and moves at most one native pixel on each axis per rendered frame. At 30 fps this matches the traveler's horizontal speed of 2.5 m/s. At lower frame rates the camera can trail behind. Movement away from the camera center is limited at 15% of the viewport width or height so the traveler stays visible.

The courtyard measures 64 metres between opposing wall centers. The traveler stands about 1.86 metres tall, the stone lanterns reach 3 metres and the maples inside the walls range from roughly 11 to 17 metres. Foreground branches cut away around the traveler to reveal the path. The forest beyond the walls is scenery.

The [Dead Cells art breakdown](https://www.gamedeveloper.com/production/art-design-deep-dive-using-a-3d-pipeline-for-2d-animation-in-i-dead-cells-i-) inspired the small silhouettes and sharp edges. This project renders original 3D models in real time.

Godot imports the checked-in GLBs from `assets/`. Edit `art/build_models.py` to regenerate all six models with Blender 5.3.1. Run this from the repository root, then let Godot reimport the assets.

```powershell
& 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe' --background --factory-startup --python-exit-code 1 --python game/art/build_models.py
```

## Local backend

From `backend/`, run `npm run dev -- --port 5175 --strictPort`. Backend database setup is documented in [the backend README](../backend/README.md).

The client defaults to `http://127.0.0.1:5175`. Press **F2**, then **Test API connection** to read `/api/assets`. The check does not generate quadrants or change server data.

Change `world_api/base_url` in `project.godot`, or launch Godot with the `WWT_API_BASE_URL` environment variable set. Restart Godot after changing its inherited environment. `world_api/timeout_seconds` controls the request timeout.

## API client

The `WorldApi` autoload provides asynchronous methods:

- `await WorldApi.get_asset_manifest()` — read available asset metadata.
- `await WorldApi.get_world_stats()` — read server-wide discovery totals.
- `await WorldApi.get_world_diagnostics(center, radius)` — check existing terrain boundaries within a radius of 0–4 quadrants.
- `await WorldApi.get_quadrant(Vector2i(x, y))` — read an existing recipe; a missing recipe returns 404.
- `await WorldApi.acquire_quadrants(missing_coordinates)` — POST only the supplied 1–9 unique `Vector2i` coordinates; this may permanently create server recipes. The caller must compute missing coordinates from local availability. Skip the call when none are missing.

Each returns `{ok, status, data, error}`. Errors contain `code` and `message`; transport failures use status 0 when there is no HTTP response. There are no automatic retries or background refreshes. Native Godot HTTP requests do not require browser CORS configuration or an Origin header. See the [backend API contract](../backend/docs/api.md) and [Godot HTTPRequest reference](https://docs.godotengine.org/en/stable/classes/class_httprequest.html).

The normal courtyard uses a fixed layout and makes no discovery requests. The exploration test below acquires 3×3 neighborhoods in memory. Asset downloading and verification, durable recipe caches, local timelines, recipe terrain and combat remain future work.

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

The test maps the courtyard spawn to (794, 400) metres, acquires nine recipes and walks the player east across X = 800 using movement inputs. Entry into (1, 0) requests only (2, −1), (2, 0) and (2, 1). The player walks back without a third POST. The test reads all twelve stored recipes back and checks the boundary report. [Inspect the result](http://127.0.0.1:43128/world?x=1&y=0&radius=2) before stopping the demo. Stopping it discards the temporary world.
