# World War Time backend

SvelteKit 3 + Svelte 5 + TypeScript, npm, Sveltewind, Tailwind CSS 4, and MongoDB Atlas through Mongoose.

[Backend roadmap and delivery checks](docs/roadmap.md) · [Godot API contract](docs/api.md) · [Request schema](docs/acquire.schema.json) · [Response schema](docs/acquire-response.schema.json)

## Home-network playtest

Use a trusted LAN. Install the matching Godot web export templates, set up the backend dependencies and `.env` as below, then run this from `backend/` in PowerShell. Substitute the PC's home-network IPv4 address. Set `GODOT` to the Godot executable path if it is outside the standard project installation or PATH.

```powershell
npm.cmd run playtest -- 192.168.1.74
```

Open the printed link in Safari. See [touch controls and browser saves](../game/README.md#playtesting-on-iphone). Without an address the launcher uses loopback. Stop a foreground host with Ctrl+C. The host binds to the selected interface on TCP 43129, serves compressed exports, checks the local subnet and request origin, and exposes only game files and the required API routes. It loads the built backend directly and can run alongside port 43126. Discovery can create permanent recipes in the configured database. This is plain HTTP for local testing. Keep the link private and do not forward the port.

The launch key and export live under the ignored `game/.godot/` directory. Keep `playtest-key` to reuse the same URL and save namespace. While running, the host watches the local Git tracking ref every 15 seconds. When a push updates it to match HEAD, the host exports the current working game again and swaps the in-memory files after a successful export. Save and reload on the phone to pick up changes. Restart the host after backend changes.

`npm.cmd run test:playtest` builds the browser-test backend, exports Godot and exercises touch input and reload in Chrome with a temporary local MongoDB database on an isolated game origin. By default the test removes AudioWorklet to reproduce the phone's HTTP environment and checks that the game skips worklet downloads. Use `npm.cmd run test:playtest -- --normal-audio` to exercise the browser's default audio support on loopback.

For WebKit, install the matching Playwright browser with `node node_modules/playwright-core/cli.js install webkit` and run `npm.cmd run test:playtest -- --webkit`. The tests use port 43130 and save screenshots under `game/.godot/`.

## Local development

Use Node 22.18 or newer (Node 22+ is required by this framework stack).

```powershell
cd backend
npm ci
if (-not (Test-Path -LiteralPath .env)) { Copy-Item .env.example .env }
npm run dev
```

Keep your Atlas connection string in the ignored `.env` under `MONGODB_URI`. `MONGODB_DB` defaults to `world_war_time`. Restart the server after changing configuration. Keep the connection string out of commits and client code.

Use `http://127.0.0.1:43126` as the Godot API base URL. If port 43126 is occupied, startup fails so the game and backend stay on the same port.

The [home page](http://127.0.0.1:43126/) works without credentials. Once configured, use **Test Atlas connection** to ping Atlas. Browsing the page does not connect or write data. A configured URI is not proof of a working connection. Atlas must allow your machine's IP and the URI must use a database user with the appropriate permissions.

## Try a temporary world without Atlas

Run `npm run demo` in `backend/` after installing dependencies. Open [the temporary atlas](http://127.0.0.1:43128/world) after the server prints its URL. The banner identifies the temporary session. It starts empty, so use **Generate missing quadrants** to begin. The demo binds to loopback and uses a separate local MongoDB instance. The first launch may download MongoDB 7.0.24.

**Ctrl+C discards the demo world.** Each launch has a new world identity. Keep regular playthroughs on the persistent Atlas database. Demo mode is always an explicit command. A connection failure during normal development never switches the database. Stop the demo before running browser or local tests because they share port 43128.

## Commands

```powershell
npm run check
npm test
npm run build
npm run test:local
npm start
```

`npm run test:local` is optional for startup. See [verification](#verification) for browser and database prerequisites.

`npm start` runs the Node adapter build, loads `.env`, and binds to `127.0.0.1:3000` using the example configuration. `ORIGIN` is read at build time into SvelteKit 3's `paths.origin`; rebuild when changing it, and use that exact origin for production form submissions. Keep this unauthenticated prototype local. For development use `npm run dev`; the development origin is inferred automatically.

## Organization

- `src/lib/components/`: shared application components.
- `src/routes/`: pages and components unique to those routes.
- `src/lib/server/database.ts`: lazy, reusable Mongoose connection with bounded connection time and retry after failure.
- `src/lib/server/models/`: insert-only quadrant, boundary-site, and world-identity Mongoose models.
- `src/lib/server/world-service.ts`: exact-coordinate acquisition and generation orchestration.
- `src/lib/world.ts`: public recipe types, missing-neighborhood planner, and reference terrain evaluation.
- `src/lib/server/contract.ts` validates persisted recipes, identity fields and support sites.
- `src/lib/server/assets.ts` holds the immutable asset catalog and computes the manifest for each acquisition.
- `src/lib/server/diagnostics.ts` checks visible recipes against the stored sites and samples adjoining boundaries.
- `src/env.ts`: private runtime configuration; Atlas credentials are not bundled into browser code.
- `src/app.css` and the root layout: Tailwind source scanning, palettes, and Sveltewind theme.

Use `sveltewind/components` when an appropriate component is available. A native form is used for SvelteKit's `use:enhance` action, which attaches to a DOM element. Shared wrappers should add application behavior rather than duplicate library components. See [Sveltewind installation](https://sveltewind.com/getting-started/installation) and [upstream setup examples](https://github.com/sveltewind/sveltewind).

Sveltewind 4.15.0 imports `@lucide/svelte` but lists it only as a development dependency. This application installs it explicitly so the public component exports can be bundled.

## Explore the atlas

1. Open the [world atlas](http://127.0.0.1:43126/world). Browsing, zooming, following inspection links and reading diagnostics are read-only. Only use the generation button if you intend to persist discoveries in the configured world.
2. Navigate by dragging the map, using the direction buttons or entering signed coordinates. North is positive Y. The URL preserves the center, zoom and terrain layer. The solid outline marks the center and the dashed outline marks its 3×3 neighborhood. The 3×3 through 9×9 zoom levels change the view only.
3. On an empty world, **Generate missing quadrants** at (0, 0) saves nine recipes. Move east once. Check that the three proposed points have X=2 and Y from −1 to 1. Generating again adds only those three. When the list is empty, the action is disabled.
4. Switch between blended biomes and the elevation scale from 0 to 8 meters. Hide the grid, coordinates and landmark markers to look for discontinuities. Select a generated square for its discovery time, difficulty, stable placement IDs, sample values, exact asset revision and raw recipe.
5. Compare the visible diagnostic report with global statistics. A 4×3 rectangle has 12 recipes covering 7.68 km². When all 12 are visible, the report checks 17 shared edges and 12 diagonal pairs for a total of 301 terrain samples. An isolated quadrant has no comparable pair. Widen the view to include a neighbor. The JSON links provide the values for further investigation.

The management UI checks which recipes exist on the server. The game computes its own difference from local storage. Read [the API contract](docs/api.md) for the acquisition model, level header, request limits and biome sampling. Each new 800 m quadrant permanently takes the first discoverer's level, bounded to 0–1,000,000. **Generating in the atlas sets level 1 for those sectors.** Use the disposable demo to experiment. Gameplay and personal saves belong to the game.

Keep `content/` alongside the Node build and start the server from `backend/`. Its published biome definitions and GLBs are checked against pinned hashes. See [the content guide](../game/CONTENT.md) before adding revisions.

## Verification

From `backend/`, install dependencies with `npm ci`. Run checks sequentially so the SvelteKit tools can finish generating types and build files.

| Command | Coverage |
| --- | --- |
| `npm run check` | Svelte and TypeScript diagnostics |
| `npm test` | Unit tests, contract validation, boundary continuity and interrupted discovery. Skips live integration by default. |
| `npm run build` | Node production build in `build/`. Run before the local or HTTP suite. |
| `npm run test:local` | Disposable local MongoDB, concurrent discovery, fresh-process reads, HTTP restart tests and browser suite. No Atlas credentials required. |
| `npm run test:integration` | Persistence and concurrency against the MongoDB URI in `.env` |
| `npm run test:http` | Built production server on 127.0.0.1 port 43127, using the URI in `.env` |
| `npm run test:browser` | Dedicated browser build and HTTP checks including Chrome on 127.0.0.1 port 43128, using the URI in `.env` |

The local runner starts MongoDB 7.0.24 on loopback at a temporary port. The first run may need to download the MongoDB binary. Install Chrome or set `$env:WWT_BROWSER = 'msedge'` in PowerShell for installed Edge. Both browser commands automatically build `build-browser/` with the test origin. Keep ports 43127 and 43128 free. The normal production build keeps its own origin.

Each database test uses a separate randomly named `wwt_test_*` database. The HTTP suite deliberately removes a support record **only in that disposable database** to check failure handling. Cleanup drops only the matching test database. Atlas tests require permission to create and remove these temporary databases. If you terminate the process forcibly, check for the exact temporary database left by that run. Never delete a gameplay database as test cleanup.

## Development world reset

**Title → Development → Reset server sectors** previews the active map. Confirmation switches the database to an empty world. The next discovery generates its first sectors. Earlier recipes and boundary sites remain archived and continue to use storage. The reset leaves asset revisions and local saves intact. All running hosts for one database should use this version before the first reset.

This action is available to the loopback native client during development and to anyone with the private home-network playtest link on the allowed subnet. Keep the link private. The owner-only tunnel bridge also enables this menu on the root game URL. The regular production server and management pages omit this control. See the [reset contract](docs/api.md#development-world-reset).

### Owner-only phone tunnel

Verify the tunnel and port are restricted to the owner before starting the bridge. Keep anonymous access disabled. From `backend/`, run `node scripts/playtest-bridge.cjs <tunnel-pid> <LAN-IP>:43129 <tunnel-hostname>` alongside the private LAN playtest. Supply the exact Dev Tunnel hostname without a scheme. Its port suffix selects loopback port 43129 or 43130. Use the same bridge for both. For new tunnels prefer `--origin-header unchanged`. The default localhost rewrite also works when the browser sends `Sec-Fetch-Site: same-origin`. The bridge binds loopback only, exits with the tunnel process and checks the tunnel origin or the same-origin localhost rewrite and requires the reviewed world ID on reset. To verify the live bridge without changing worlds, use a deliberately stale world UUID. Expect HTTP 409 WORLD_CHANGED. HTTP 403 means the request was blocked before the world check. Stop the bridge before sharing the tunnel or changing access. After building the browser backend and exporting Web, run `node scripts/test-playtest-bridge.mjs` for a disposable WebKit check.

## Recovery and compatibility

- **Interrupted acquisition.** Reload the atlas to see any persisted subset. A game client retries only its remaining missing coordinates or asset revisions. Duplicate requests return the original recipes. Preserve local changes and any verified downloads.
- **Unavailable storage (503).** Use **Test Atlas connection** on the home page. Check the configured cluster hostname against Atlas, cluster availability, DNS, network access and database permissions. Check SRV resolution for a `mongodb+srv` URI. Keep credentials private. Restart after an environment change and retry inspection.
- **Integrity failure (409 or failed diagnostics).** Pause discovery, save the diagnostic JSON and identify the affected coordinates and site IDs. Compare the world identity, supported versions, placement references and canonical sites with a known good snapshot. A broken identity or storage key can prevent even a local report. Do not delete conflicting records or reroll a site.
- **Consistent backups.** Pause writes and take a consistent snapshot of `world_identity`, `active_world` (when present), `quadrant_recipes` and `boundary_sites` together. Preserve the corresponding code revision, schemas, generator interpretation, asset catalog and exact bytes. Restore to a separate database first. Check world ID, counts, affected areas, shared edges, asset hashes and newer discoveries before switching connections. Keep the original database until every acquired recipe is accounted for.
- **New assets.** Give changed bytes a new revision, compute and pin the SHA-256 and byte count independently, then append an entry in `src/lib/server/assets.ts`. Keep old bytes and URLs available. Update compatible schema readers and tests before referencing the new revision in future recipes. Verify the download digest and that the same old recipe still resolves its original dependencies.
