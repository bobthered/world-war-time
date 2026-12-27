# World War Time — Godot client

Open `project.godot` in the standard Godot 4.7 editor (validated with 4.7.2; GDScript, no .NET required), then press **F6** for the open main scene or **F5** for the project. The Compatibility renderer is an initial setup default; the gameplay rendering/art approach is still undecided.

On Windows, install the standard editor with `winget install --id GodotEngine.GodotEngine --exact --source winget --scope user`. Restart your terminal after installation to pick up PATH changes; if command aliases are unavailable, run the executable from the installation directory.

## Local backend

From `backend/`, run `npm run dev -- --port 5175 --strictPort`. Backend database setup is documented in [the backend README](../backend/README.md).

The client defaults to `http://127.0.0.1:5175`. Press **Test API connection** to read `/api/assets`. The check does not generate quadrants or change server data, and the project opens with no backend running.

Change `world_api/base_url` in `project.godot`, or launch Godot with the `WWT_API_BASE_URL` environment variable set. Restart Godot after changing its inherited environment. `world_api/timeout_seconds` controls the request timeout.

## API client

The `WorldApi` autoload provides asynchronous methods:

- `await WorldApi.get_asset_manifest()` — read available asset metadata.
- `await WorldApi.get_quadrant(Vector2i(x, y))` — read an existing recipe; a missing recipe returns 404.
- `await WorldApi.acquire_quadrants(missing_coordinates)` — POST only the supplied 1–9 unique `Vector2i` coordinates; this may permanently create server recipes. The caller must compute missing coordinates from local availability. Skip the call when none are missing.

Each returns `{ok, status, data, error}`. Errors contain `code` and `message`; transport failures use status 0 when there is no HTTP response. There are no automatic retries or background refreshes. Native Godot HTTP requests do not require browser CORS configuration or an Origin header. See the [backend API contract](../backend/docs/api.md) and [Godot HTTPRequest reference](https://docs.godotengine.org/en/stable/classes/class_httprequest.html).

This is project initialization and JSON transport only. Asset downloading/hash verification, durable recipe caches, 3×3 acquisition orchestration, local timelines, terrain, movement, and combat are not implemented. A successful HTTP response alone does not make a quadrant playable offline.

## Validation

With the Godot executable on PATH, from the repository root:

```powershell
godot --headless --path game --editor --quit
godot --headless --path game --quit-after 2
```

Run the project and press **Test API connection** with the backend running; repeat with it stopped to check the recoverable error state. Generated `.godot/` files are ignored by the root Git configuration; keep script `.uid` files if your editor creates them.
