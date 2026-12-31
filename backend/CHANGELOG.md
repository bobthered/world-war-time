# Backend changelog

Only backend changes are recorded here. See the [root changelog](../CHANGELOG.md) for project-wide history.

## Unreleased

### 2026-12-31

#### Changed

- Update the mobile playtest to check the revised merchant dialogue and absence of the outfitter repair shortcut.
- Set new sector danger to the discovering player’s level plus 2. Keep Bellmarch at danger 1 and existing sectors unchanged.
- Set newly generated sectors outside Bellmarch to the discovering player’s level plus 10%, rounded up. Keep the origin at danger 1 and preserve stored sector levels.
- Placed towns two sectors out from Bellmarch and every three steps farther out, with extra coverage for blocked inward routes and gaps beside older wilderness. Preserved existing sectors.
- Handled the same-origin localhost rewrite for both private playtest ports. Tested rejected origins, stale IDs and confirmed resets with mobile WebKit.
- Stored seeded landmark positions and translated town features in new mountain-passes-v3 recipes. Preserved the starter location and earlier recipes.
- Added a loopback bridge for the owner-only tunnel with an HTTPS origin check for reset confirmation and a disposable WebKit test.
- Added a development reset that switches all discovery, diagnostics and atlas views to an empty world. It archives previous recipes and boundary sites, preserves assets and rejects stale confirmations and discovery requests.
- Enabled reset through the private LAN playtest and the loopback development and demo hosts. Added HTTP, restart, simultaneous reset and touch coverage using disposable worlds.

### 2026-12-30

#### Changed

- Added mountain-passes-v2 with detours on the four central roads and expanded settlement lots. Retained the original placement and route validators for existing records. Tested connectivity with both generations.
- New nonstarter sectors roll hue shifts of 16–32 degrees in either direction. Documented the biome fade, pass policy and local level requirements.
- New frontier-v6 sectors sample wider signed biome offsets and favor different dominant habitats and hues among their neighbors. Persisted optional hueShift in degrees, checked its bounds and displayed it in the atlas tooltip and inspector. Preserved recipes that predate the field. Updated the API contract and acquisition tests.
- Archived the former world identity, 33 sector recipes and 336 boundary sites in Atlas. Seeded a new level-one starting neighborhood with nine sectors and 144 sites. Kept all 17 published assets and local saves. Verified desktop and phone terrain, seeds and all 212 boundary samples.
- Updated the mobile playtest to leave town for combat, enter the outfitter's shop, browse the recipe catalog and return outside before opening the map.
- Set danger 1 at the origin and rounded 150% of the first discoverer's level up elsewhere, including prefetched neighbors. Added reciprocal mountain passes with a guaranteed route home. Updated persistence, validation, the API contract and tests while keeping existing recipes unchanged.
- Updated the browser playtest to check the full device-pixel canvas, tap and sample inventory slots in design coordinates, and wait for the slot list and overwrite confirmation before choosing a save.
- Archived the previous world identity, 53 sector recipes and 464 boundary sites together in Atlas for the XP rebalance. Activated a new world identity and verified zero active recipes and sites through the read-only API. No content collections or client saves were cleared.

### 2026-12-29

#### Removed

- Removed Broken Hours routing, generation, boss definitions and asset pack. Restored the original world API and moved the mobile cheat checks to the original game.

### 2026-12-28

#### Changed

- Extended the mobile WebKit playtest to cover temporary cheats, both training screens and restoring the original character by touch.
- Added a separate Broken Hours world with immutable v7 recipes, regional climate bands, ten district plans, selective banks, sixteen roadside placements per sector and a verified Blender model pack. Added campaign boss definitions and timeline variants, per-world API reads, contract checks and mobile coverage.

- Extended the mobile browser playtest to open Waypoints from the map and Enhance from the bag, select a crystal by touch and return to the previous screens.
- Extended the mobile playtest to cover sorting and the separate Stats, Armor, Skills and Recipes screens. Adjusted movement input for the faster sprint and the approach to Mira.
- Updated the mobile playtest to verify one bestiary and meadow pack download and exclude the inactive forest pack and legacy wildlife catalog.

- Published v3 boss definitions with increasing travel distances, gate positions 250 metres from sector centers after tier 1 and ordered search, supply, guard and time-of-day requirements. The endpoint continues to work without creating world terrain.
- Documented route fields and extended unit and HTTP checks for milestones, long routes and world limits. Added mobile browser coverage for opening and paging through the materials catalog.

- Raised the discovery level limit from 100 to 1,000,000 in the acquisition handler, shared types, response schema and documentation. The first stored difficulty remains permanent. Added request validation and an HTTP test for a level-100,000 crossing and revisit.
- Updated the mobile browser test to navigate the branching Skills screen.

- Updated the mobile browser test to check full canvas coverage and centered menu taps across resizes. Trigger the primary action at spawn before moving near the bank and check persisted save keys before reloading.

#### Added

- Made the browser test host select an available loopback port and validate the resulting host and origin. Kept the regular playtest port unchanged. Added checks for fullscreen controls, the reduced enemy downloads and touch navigation through save deletion.

### 2026-12-27

#### Added

- Extended the mobile playtest suite to cover opening previews without sector acquisition, prologue navigation, skipping, cancellation, slot deletion across reloads, slot reuse and overwrite confirmation in disposable browser storage.

- Added frontier-v6 generation, persistence and validation for a single biome value per sector, derived from neighboring values with signed variation. Kept previous recipes intact. Updated the management atlas, inspector and API documentation to show the resulting habitat proportions.
- Published a 256-entry enemy catalog and eight versioned Blender GLB packs. Each new recipe lists only the roaming species and mesh packs for its one or two habitats. Extended contract, generation, HTTP and mobile download tests.

- Added frontier-v5 inserts with normalized shares for eight habitats, including older-neighbor conversion. Kept the original terrain field and v1–v4 readers. Added the lamp wick quest to new town recipes.
- Published the regions/1 palette and wildlife catalog for acquisition and download. Updated the storage model, validators, response schema and API guide.
- Extended generator, HTTP and mobile browser checks for regional shares, required asset bytes, new content versions and navigation of Skills and Recipes.
- Added frontier v4 with a guaranteed starting town, a 10% town chance elsewhere and a separate relic roll. Wilderness recipes omit town features and bank downloads. Added the versioned wildlife catalog and kept older recipes readable.
- Spaced later boss destinations along the spiral, added arch and hole variants and made later hunts accessible without a town. Documented the new contracts and extended generator, persistence, HTTP and touch tests.
- Extended the isolated mobile playtest to capture and select the journal route and check that Web Audio fades overlap for more than 1.5 seconds during the switch to battle music in Chromium.
- Added the versioned `enemies/1` catalog to the asset store and frontier-v3 recipes. Profiles select local bite, charge and volley attacks with authored stats and timings. Updated the acquisition schema and API guide and preserved all earlier recipe versions.
- Extended recipe and HTTP tests for the new dependency and prior encounters. The mobile playtest now checks battle music, the single action button, conversation replies and shop access after death.

- Extended the isolated phone playtest to check music startup and toggling, combat death with a held pointer, unarmed respawn and navigation after a resize.

- Added a playtest launcher with a private per-installation path, local subnet checks, a limited game API, compressed exports and automatic Godot rebuilds after local pushes. Added isolated browser tests and host instructions.

- Acquisition publishes each required asset once in MongoDB's `asset_revisions` collection. Downloads verify the stored media type, size and digest and support repairs for older worlds.
- Added four curated encounters and the read-only `GET /api/bosses/{tier}` route. The server assigns a stable identity, level, entrance, requirements and arena details to each tier without seeding sectors.
- Added tests for concurrent asset publication, binary downloads, corruption handling, server restarts and the outward spiral of boss entrances.

- New frontier-v2 recipes store normalized neighboring biome shares with signed variation, explicit bank locations, content dependencies and first-discovery levels from 0 to 100. The atlas and game retain the original boundary field.
- Added a versioned biome file, bank and rare sunstone pedestal under backend/content. Added validation and tests for mixed recipe versions, asset selection, downloaded bytes and persistence.

- Acquisition accepts a bounded `X-WWT-Level` header while keeping the coordinate-only request body. First inserts lock difficulty independently per sector. Existing recipes and support sites are preserved.
- Added `frontier-v1` plans for settlements, ruins, merchant and wolf encounters, optional sunstones and quest references. Schema validation, MongoDB storage, the atlas and diagnostics now support the fourth biome, fen.
- Updated the API and recovery guidance for mixed content versions. Extended unit, MongoDB and HTTP tests for simultaneous discoveries at different levels, invalid inputs, settlement constraints and unchanged legacy terrain.
- A navigable 3×3 through 9×9 atlas with coordinate entry, draggable map, biome and elevation layers, landmark markers, a missing-coordinate preview and a read-only recipe inspector.
- Read-only world identity and aggregate statistics APIs, plus diagnostics for stored site consistency, shared edges and diagonal corners.
- A v1 JSON response schema, a terrain reference example for Godot, a five-milestone roadmap and recovery instructions.
- A disposable MongoDB test runner and Chrome checks covering read-only navigation, requests for nine then three coordinates, restart persistence and failure handling.
- An explicit `npm run demo` command that serves a labeled temporary world on loopback and leaves the persistent Atlas configuration intact.

#### Changed

- The phone playtest suite now checks startup without AudioWorklet, supports testing browser audio on loopback and reports startup errors directly.
- `npm run dev` binds to `127.0.0.1:43126` and stops if the port is occupied.
- Acquisition batches coordinate lookups and shared support cells, validates stored recipes and refuses inconsistent discovery without replacing existing records.
- Mongoose now validates typed nested recipes, boundary sites and world identities on insert while preserving the stored v1 format.
- The asset catalog pins revision hashes, checks placement dependencies and deduplicates the response manifest by the assets each recipe uses.
- Backend instructions now follow the project workflow for automatic commits and verified GitHub pushes.

### 2026-10-31

#### Added

- SvelteKit 3 / Svelte 5 TypeScript application using npm, Sveltewind, Tailwind CSS 4, and the Node adapter.
- Private Atlas environment configuration, a reusable Mongoose connection, and a setup page with an explicit database ping action.
- Component conventions: prefer `sveltewind/components`, place shared application components in `src/lib/components/`, and keep route-specific components beside their routes.
- Insert-only Mongoose models for quadrant recipes, shared boundary sites, and world identity, with unique-key arbitration for concurrent discovery.
- Acquisition API accepting 1–9 explicit missing coordinates without expanding requests into a neighborhood; moving east from an acquired 3×3 requests only three new quadrants.
- Discovery-driven weighted meadow, forest, and rare heath sites, continuous biome and elevation fields, and stable nonblocking landmarks. Prototype settings are 800-meter quadrants and difficulty 1.
- Asset manifest and immutable revision download endpoint with SHA-256 identity checks.
- Read-only management map and recipe inspector, plus explicit generation of missing coordinates.
- Godot-facing API documentation, JSON request schema, public recipe types, and reference terrain evaluator.
- Unit tests, isolated Atlas integration tests, and production HTTP tests, including full server restart persistence.
- This backend-specific changelog.

#### Changed

- Backend instructions require maintaining both this changelog and the project-wide changelog.
- Backend instructions require a suggested Git commit message prefixed with `fix: `, `feat: `, or `refactor: ` when finishing work, without committing.

#### Fixed

- Oversized request bodies are discarded without cancelling the incoming stream, preserving clean validation responses.
- Production form origin configuration uses SvelteKit 3's `paths.origin`.
- Explicitly installed `@lucide/svelte`, required by Sveltewind's public component exports.
