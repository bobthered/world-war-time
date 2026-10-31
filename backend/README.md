# World War Time backend

SvelteKit 3 + Svelte 5 + TypeScript, npm, Sveltewind, Tailwind CSS 4, and MongoDB Atlas through Mongoose.

## Local development

Use Node 22.18 or newer (Node 22+ is required by this framework stack).

```powershell
cd backend
npm ci
# On a fresh checkout, copy the example; do not overwrite an existing .env.
Copy-Item .env.example .env
npm run dev -- --host 127.0.0.1
```

Keep your Atlas connection string in the ignored `.env` under `MONGODB_URI`. `MONGODB_DB` defaults to `world_war_time`. Restart the server after changing configuration. Keep the connection string out of commits and client code.

The home page works without credentials. Once configured, use **Test Atlas connection** to ping Atlas. Browsing the page does not connect or write data. A configured URI is not proof of a working connection. Atlas must allow your machine's IP and the URI must use a database user with the appropriate permissions.

## Commands

```powershell
npm run check
npm test
npm run build
npm run test:integration
npm run test:http
npm start
```

`npm start` runs the Node adapter build, loads `.env`, and binds to `127.0.0.1:3000` using the example configuration. `ORIGIN` is read at build time into SvelteKit 3's `paths.origin`; rebuild when changing it, and use that exact origin for production form submissions. Keep this unauthenticated prototype local. For development use `npm run dev`; the development origin is inferred automatically.

## Organization

- `src/lib/components/`: shared application components.
- `src/routes/`: pages and components unique to those routes.
- `src/lib/server/database.ts`: lazy, reusable Mongoose connection with bounded connection time and retry after failure.
- `src/lib/server/models/`: insert-only quadrant, boundary-site, and world-identity Mongoose models.
- `src/lib/server/world-service.ts`: exact-coordinate acquisition and generation orchestration.
- `src/lib/world.ts`: public recipe types, missing-neighborhood planner, and reference terrain evaluation.
- `docs/api.md` and `docs/acquire.schema.json`: Godot handoff and JSON request contract.
- `src/env.ts`: private runtime configuration; Atlas credentials are not bundled into browser code.
- `src/app.css` and the root layout: Tailwind source scanning, palettes, and Sveltewind theme.

Use `sveltewind/components` when an appropriate component is available. A native form is used for SvelteKit's `use:enhance` action, which attaches to a DOM element. Shared wrappers should add application behavior rather than duplicate library components. See [Sveltewind installation](https://sveltewind.com/getting-started/installation) and [upstream setup examples](https://github.com/sveltewind/sveltewind).

Sveltewind 4.15.0 imports `@lucide/svelte` but lists it only as a development dependency. This application installs it explicitly so the public component exports can be bundled.

## Try the prototype

1. Start the development server and open `/world`.
2. Inspect center (0,0). Browsing does not generate anything.
3. Click **Generate missing quadrants** to acquire the nine initial coordinates.
4. Click **East**. The generation button now lists only the three new eastern coordinates. Its POST contains only those three.
5. Click a generated quadrant to inspect its immutable recipe. Restart the backend and inspect again to see the same stored recipe.

Recipes use 800-meter quadrants, fixed difficulty 1, weighted meadow/forest/heath sites, gentle hills, and one nonblocking landmark fixture. These are explicit prototype choices. There is no gameplay simulation, player-save storage, public submission system, or Godot implementation. Read [the API and generator contract](docs/api.md) before implementing the game consumer.

## Verification

`npm test` runs 26 unit tests without Atlas access. The integration test is skipped unless explicitly enabled by `npm run test:integration`. It checks real Atlas concurrency, insert-only safeguards, boundaries, and exact persistence through a fresh OS process.

`npm run test:http` requires `npm run build` first. It launches the built server on loopback port 43127, checks exact-coordinate requests, read-only map/recipe inspection, validation, asset download hashes, and identical acquisition results after a full server restart.

Both live test commands use the existing URI but override the database with a fresh random `wwt_test_*` name, then remove only that test database in cleanup. The Atlas database user must have permission to create and drop that temporary database. Neither command modifies the configured world database. If a test is forcibly terminated, its temporary database may require manual cleanup. Runtime database errors sent to clients omit credentials and driver details.

Verified 2026-10-31: type checking passed with no errors or warnings; all 26 unit tests passed; the live Atlas integration test passed; the production build passed; HTTP checks passed, including exact 9-then-3 acquisition and identical results after a complete server restart. Temporary databases were cleaned up. Management pages were checked through HTTP server rendering; browser interaction and Godot offline/save behavior were not tested.
