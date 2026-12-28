# World content API v1

This is the shared contract for the backend and the Godot client. The executable TypeScript definitions and terrain reference evaluator are in `src/lib/world.ts`. Validate [requests](acquire.schema.json) and [responses](acquire-response.schema.json) with JSON Schema 2020-12. The server also checks relationships between fields, IDs, timestamps and asset digests.

## Acquisition: request only missing coordinates

The client computes the centered 3×3 neighborhood on entry and subtracts its locally acquired recipe coordinates. Send only that difference, not the full neighborhood plus a `known` list. Do not send a request when the difference is empty. The backend never expands the submitted list.

`POST /api/quadrants/acquire` with `Content-Type: application/json`:

```json
{"coordinates":[{"x":2,"y":-1},{"x":2,"y":0},{"x":2,"y":1}]}
```

For a player moving east from (0,0) to (1,0) with the first nine sectors cached, those three X=2 coordinates are the entire request body. Requests accept 1–9 unique coordinates in any order. Response recipes preserve request order. The server returns existing recipes unchanged and creates only requested recipes that do not exist.

### Selecting a world

The optional `X-WWT-World: broken-hours` header selects a second persistent world for identity, quadrant reads, diagnostics, statistics, acquisition and boss data. Omission or `classic` selects the original world. Unknown values are rejected. The management UI continues to open Classic. Forward this header as well as `X-WWT-Level` through any private playtest proxy. Keep the request body coordinate-only. Asset URLs and catalog entries are shared across worlds.

Broken Hours uses `hours_world_identity`, `hours_boundary_sites` and `hours_quadrant_recipes` with the same insert-only rules as Classic. Its `frontier-v7` recipes retain the v6 scalar and shared boundary sites. Starting from the mean of known adjacent sectors, including diagonals, generation moves 78% toward a broad folded climate band and adds signed noise up to 0.37 before clamping and snapping. At most two contiguous families are drawn with one palette per sector.

The starting farm has a vault. Other settlements still occur on a 10% roll. Their `district` placement selects a fixed set of building lots and a specialty. Only forts, markets and colleges outside the start have banks. Sixteen `discovery` placements per recipe use numbered keys with stable footprints. The eight random event weights follow the client's 100 million ticket rarity curve. Starting scenes and habitat sites have reserved placements. Server validation recomputes the expected features from the recipe. Changes to those rules require a new content version.

The pinned `hours/1` pack contains 15 static meshes exported by [Blender](../../game/art/hours.py). A v7 recipe references up to eleven assets and its acquisition envelope up to seventeen. Boss version 3 retains its route format. Tier four introduces the Architect and later tiers select alternate timelines. No dialogue choice, character state or combat goes to the server.

Godot sends the discovering player's current level in the `X-WWT-Level` HTTP header. It clamps the value to 0–1,000,000. The server accepts canonical decimal integers in that range and rejects invalid values with HTTP 400 before database access. The atlas and callers omitting the header default to level 1. This is a bounded client report. There is no server verification of progression.

Each successful first insert locks that sector's level, including neighbors requested ahead of player entry. Overlapping requests return the winning stored record for each coordinate. Retries after a partial batch can only set difficulty for the remaining missing records. The client uses the stored value for local enemy stats and loot.

Success (`200`):

```json
{
  "schemaVersion": 1,
  "worldId": "persistent-world-uuid",
  "recipes": ["three complete recipe objects; see structure below"],
  "assets": [{
    "id": "prototype-landmark", "revision": 1,
    "sha256": "115e34bb68193da3af00eb38a1df6f7176fa663a11d269200292208d3e298ba5",
    "url": "/api/assets/prototype-landmark/1",
    "mediaType": "image/svg+xml", "bytes": 220
  }]
}
```

This abbreviated envelope uses a placeholder for the recipe list. Use the response schema for validation and the returned manifest for downloads. Asset metadata is deduplicated across the response. The server does not know which assets the client already has; download only missing exact identities/revisions and verify their hashes. Never overwrite an old revision with new bytes.

Input is bounded to 4096 UTF-8 bytes, integer X/Y in [-1000000,1000000], and at most nine unique entries. Fractional/string coordinates, duplicates, unknown fields, empty arrays, invalid JSON and oversized bodies return `400`. This coordinate limit is a prototype arithmetic/abuse bound, not an implemented world edge in gameplay. Management inspection is limited to radius 4 (81 quadrants).

Errors use `{ "error": { "code": "...", "message": "..." } }`. Codes: `INVALID_REQUEST` (400), `FORBIDDEN` (403), `NOT_GENERATED` (404), `WORLD_INTEGRITY` (409), `WORLD_UNAVAILABLE` (503). On 503 or interruption a subset may already be persisted; retry missing recipes. Do not interpret failure as permission to regenerate or reset local state. A batch can partially succeed. On 409, keep existing local content and investigate the world identity, recipe format, references and support records before continuing discovery. The server never heals a conflict by rerolling a site.

Native clients need no Origin header. Browser acquisition requires same-origin JSON requests; cross-origin browser generation is rejected. No accounts or progression uploads are involved. The unauthenticated management server is for local use.

## Read-only endpoints

- `GET /api/world` returns `{schemaVersion:1,worldId,boundaryVersion}`. Both identity fields are null before the first discovery. Treat this as an optional check while online. Fully cached gameplay has no dependency on it.
- `GET /api/world/stats` returns database-wide `recipes`, `sites`, `placements`, `areaKm2`, `minX`, `maxX`, `minY`, `maxY`, `first` and `latest`. Area counts generated squares only (0.64 km² each), including disconnected regions. Bounds and UTC timestamps are null for an empty world. Support sites count independently and may exist after an interrupted POST. Totals are live aggregates and can change during a concurrent discovery.
- `GET /api/world/diagnostics?x=0&y=0&radius=2` checks generated recipes in a square, clipped at the coordinate limits. The defaults are shown. Radius 0–4 is allowed. The response includes `worldId`, `center`, `radius`, `capacity` (in-bounds slots), `generated`, `edges`, `corners`, `samples`, `maxWeightDelta`, `maxElevationDelta`, `tolerance`, `status` and `issues`. Each issue identifies a point, an optional neighbor and a reason. A successful read returns HTTP 200 even if issues exist. Broken storage keys or identity can prevent inspection and return 409.
- Each edge pair contributes 17 samples, 50 m apart including endpoints. Each diagonal pair contributes one corner. Pairs are counted once inside the requested square. A difference above 1e-8 in any weight or elevation (meters) fails. The report also compares each embedded support site to its stored value exactly and checks open-ground traversal and asset identity. Malformed recipes are reported and excluded from sampling. `passed` means all checks passed with at least one pair, `insufficient` means no comparable pairs and no problems, and `failed` means at least one issue. Checks are local to the requested square.

- `GET /api/quadrants?x=0&y=0&radius=2`: bounded list of generated quadrant summaries, ordered by Y then X. Defaults are 0,0,2. Response contains `center`, `radius`, `quadrants`; each summary has `id`, `coordinate`, `generator`, `createdAt`, `difficulty`. Empty space is omitted.
- `GET /api/quadrants/{x}/{y}`: complete stored recipe, or 404. Never generates.
- `GET /api/assets`: manifest with `schemaVersion: 1` and `assets`.
- `GET /api/assets/{id}/{revision}`: exact asset bytes, SHA-256 ETag, content type, and immutable cache headers. Unknown revisions return 404.
- `/world`: management viewport. Panning and inspecting do not generate. The explicit generation button submits only the ungenerated coordinates in the centered 3×3. This development UI tracks server existence; a game client must instead track its own acquired recipes.
- `/world/{x}/{y}` shows the discovery time, difficulty, center sample, placements, asset revisions and raw JSON. It is read-only.

## Published assets

An explicit `POST /api/quadrants/acquire` inserts the required catalog revisions into the configured database's `asset_revisions` collection. Each document has an `_id` of `{id}/{revision}`, a binary `payload`, `mediaType` and `sha256`. All sectors that need that revision share one document. Examples include `bank/1` (Blender GLB), `biomes/1` and `regions/1` (JSON) and `sun-dais/1` (GLB). Publish a changed file under a new revision and keep the old catalog entry and source file.

The download route checks the media type, size and digest against the approved [catalog](../src/lib/server/assets.ts). An absent row falls back to its approved bytes to support repairs before a legacy world's next acquisition. Conflicting data returns HTTP 409. GET requests leave the collection untouched.

## Boss definitions

`GET /api/bosses/{tier}` returns a world-specific definition for a positive tier. It returns 404 before world creation and 400 for an invalid tier in an existing world. Reading a definition never generates terrain or reveals it on a map.

- The server uses [four authored encounters](../content/wardens-1.json) and a [versioned route](../src/lib/server/bosses.ts). Version 3 starts at (0, 0). The next legs run three sectors east to (3, 0), four north to (3, 4), five east to (8, 4) and so on. Coordinates reflect at the last valid centered neighborhood. Level increases by two per tier and the interval between hazards decreases to a floor of 2.4 seconds. Later Hound encounters require two fangs.
- Each response includes `worldId`, `version`, `tier`, `id`, `level`, `entrance` with sector coordinates and feature key, `gate`, `arena`, `color`, `beast`, `hazardSeconds`, `name`, `lore`, `warning`, `hint` and `requirement`. Riddles also include a question, three choices and a zero-based answer. Gate types are cave, grove, lift, well, arch and hole.
- Godot caches each definition by world, version and tier. Talks, quest progress, inventory checks, riddle answers, arena combat and rewards stay in the playthrough. Only the active tier has an entrance. The first cave remains near the original lantern. From tier 2, `entrance.east` and `entrance.north` offset the gate by 250 metres from the sector center, independent of town generation. Previously cached v1 and v2 definitions remain readable offline.
- `trials` contains the required stops in order. Tier 1 uses the existing hunt with an empty list. Tier 2 starts with three stops and each subsequent tier adds one up to nine. Each stop has `kind`, `label`, `detail`, sector `x` and `y`, and metre offsets `east` and `north`. `supply` consumes `amount` of `item`, `hunt` selects a field guard by `guard`, `day` and `night` require the corresponding time of day and `search` requires visiting the marker. After the last stop the gate still checks its own requirement.

## Recipe structure

All eight content versions use the schema v1 envelope. Frontier recipes include `features`. Frontier v2 through v5 include `terrain.mix`. Frontier v5 also includes `terrain.regions`. Frontier v6 and v7 use one number, `terrain.biome`, in place of both weight tables. The server stores square quadrants. Godot uses deterministic Voronoi boundaries for exploration, the map and danger while keeping the same integer addresses for neighborhood requests.

| Field | Type / meaning |
| --- | --- |
| `schemaVersion` | Integer 1 |
| `id` | Stable string `worldId:x,y` |
| `worldId` | Persistent UUID scoped to this database's world |
| `coordinate` | `{x: integer, y: integer}`; +X east, +Y north |
| `dimensions` | `{width:800,height:800,unit:"meter"}`; prototype size |
| `seed` | Persisted UUID available for reproducible client decoration; does not alone reconstruct authoritative sites |
| `generator` | `"discovery-sites-v1"` |
| `contentVersion` | `"frontier-v6"` on new Classic inserts and `"frontier-v7"` on Broken Hours inserts. Existing prototype and frontier v1–v5 records remain unchanged. |
| `createdAt` | UTC ISO-8601 creation timestamp |
| `difficulty` | New sectors use `{level:0..1000000,policy:"discoverer-v1"}`. Frontier v1 retains 1–100. Prototype sectors retain `{level:1,policy:"fixed-prototype"}` |
| `terrain` | `{algorithm:"compact-kernel-v1",radius:1000,sites:[...]}` plus a `mix` object for frontier v2 through v5, `regions` in v5 or `biome` in v6 and v7 |
| `placements` | One nonblocking landmark; stable `id`, `kind:"landmark"`, local `x:400,y:400`, `blocking:false`, and `asset` reference |
| `traversal` | `{policy:"open-ground-v1",obstacles:[]}` |
| `features` | Stored local `{key,kind,x,y}` entries scoped to the recipe. Frontier v4 through v6 towns have cottages, merchant, bounty wolf and bank. Wilderness omits those features. Both can have a sunstone. Earlier frontier recipes also store an arch. |
| `npcs`, `enemies`, `quests` | Frontier v4 through v6 have a scout in the wilderness. Towns add residents, the wolf bounty and two errands. Frontier v5 and v6 towns also list `lamp-wick`. V6 lists the seven legacy enemy IDs followed by the 32 or 64 model IDs for its habitats. Frontier v3 has ember, fang and rime. Earlier frontier versions omit rime. Prototype lists remain empty. |
| `assets` | Required `{id,revision,sha256}` references |

Each terrain site is `{id:string,x:number,y:number,biome:"meadow"|"forest"|"heath"|"fen",elevation:number}`. Positions and elevations are in meters. Site coordinates are global. Placement coordinates are local to the quadrant's southwest corner. Client global position is `(quadrant.x*800+local.x, quadrant.y*800+local.y)`. Site elevation is between 0 and 8 meters. The client uses double precision for global terrain sampling.

Prototype and frontier v1 require only `prototype-landmark/1`. Frontier v2 through v7 require `biomes/1` (JSON ground colors, vegetation, display names and generation weights). In those versions only towns with a bank need `bank/1` and only sectors with relics need `sun-dais/1` (both GLB). Frontier v3 through v7 require `enemies/1` (JSON). Frontier v4 through v7 also require `wildlife/1` (JSON). Frontier v5 through v7 also use `regions/1` (JSON). V6 and v7 add `bestiary/1` and the GLB packs for its one or two habitats. The envelope includes each required revision once. Use the listed byte length, SHA-256, MIME type and canonical URL. Clients reject unknown revisions and verify trusted bytes before decoding.

### Enemy definitions

`GET /api/assets/bestiary/1` returns the [roaming catalog](../content/bestiary-1.json). Each of the eight habitat keys maps to 32 profiles with a unique name, mesh ID, four-move sequence, hit effect, tint, stat group and combat parameters. The second move names a ground pattern. Godot interprets these patterns and hit effects locally. `GET /api/assets/fauna-<family>/1` returns 32 named meshes in one GLB, for example `/api/assets/fauna-marsh/1`. A v6 recipe has at most ten asset references. A Classic acquisition envelope has at most sixteen distinct assets. Older recipes keep their original references. The client may cache optional packs matching those sectors.

`GET /api/assets/wildlife/1` returns the [habitat catalog](../content/wildlife-1.json). Each species has a `biome`, a display name and the combat fields below. The client implements bound, gore, swoop and ambush behaviors for the Sunjack, Thornhart, Glass kite and Miretoad respectively.

`GET /api/assets/enemies/1` returns the [published catalog](../content/enemies-1.json) keyed by enemy ID. Each record selects a bundled `model` (beetle or wolf) and a local `behavior` (bite, charge or volley). It sets base `hp`, `attack`, movement `speed` in metres per second, `notice` in metres and `windup` and `recovery` in seconds. Godot applies sector difficulty, chooses stable spawns and runs combat locally. No scripts are downloaded. See [adding an enemy](../../game/CONTENT.md#adding-an-enemy) for publication steps.

## Branching, persistence and offline use

The working assumption is that acquiring the recipe through the neighborhood establishes the playthrough's initial snapshot, even before first physical entry. Treat an area as playable only when its recipe and all required verified assets have been durably stored. If only asset download is interrupted, keep the recipe and retry only missing assets. Never request its initial state to replace a modified local instance.

Cache by world identity, quadrant identity and schema, with exact asset revisions. A different `worldId` is a different world, not an update to an existing timeline. Keep player actions, defeated enemies, inventory, quests and environmental changes exclusively in local saves. Keep modifications keyed to stable placement IDs. No refresh schedule, save upload, or continuous gameplay connection is required. This backend does not implement or test the Godot save system.

## Generator and boundary compatibility

New sites use a jittered 400-meter support lattice. Site positions are jittered within 15–85% of their cell. New site weights are meadow 44%, forest 35%, fen 16% and rare heath 5%. Actual land coverage depends on nearby sites. Legacy sites retain their original categories and positions.

When a quadrant is requested, materialize any missing support sites in its bounding box expanded by the 1000-meter influence radius. This reserves some boundary information outside requested quadrants but **does not create their recipes or acquire them for a client**. This is the deliberate tradeoff that makes future boundaries stable while leaving further-away areas undiscovered. Each recipe embeds the required sites, so the client needs no separate boundary download.

At world position p, for every recipe site s compute:

```text
t = max(0, 1 - squared_distance(p, s) / radius²)
w = t⁴
biome_weight[b] = sum(w for sites with biome b) / sum(w)
elevation = sum(w * site.elevation) / sum(w)
```

For a small evaluator test, take p=(0,0), radius 1000 m and just two contributing sites. Place a meadow at (0,0) with elevation 2 and forest at (600,0) with elevation 6. Any sites at or beyond 1000 m contribute zero. The two raw weights are 1 and 0.64⁴. Expect meadow 0.856331426843, forest 0.143668573157, heath 0 and elevation 2.574674292629 m. This is an arithmetic example. A persisted v1 recipe includes all 64 support cells.

Iterate sites in ascending string-ID order, as stored. Blend the original categorical weights independently. The finite-support kernel and its vanishing derivatives at its support boundary create smooth blends and gentle terrain. Keep this support field separate from the sector biome below.

All sites influencing a shared edge or corner occur in both recipes, with identical immutable values. Extra sites have zero weight there. Thus all existing neighbors constrain the same field simultaneously, including diagonal neighbors. The map's thin grid lines are inspection overlays.

### Frontier v2 through v5 biome shares

For the first insert, take the arithmetic mean of each named share across known neighbors one sector away, including diagonals and winners of earlier inserts in this batch. Use the center sample for a neighbor that predates mixtures. With no neighbors, use the published weights. Add independent uniform variation in [−0.20, +0.20) to each share, floor at zero and divide by their sum. The stored `terrain.mix` contains meadow, forest, heath and fen floats summing to one. Existing sectors never recalculate their mix.

For the legacy field, use local coordinates u and v in [0, 1]. Blend the support field toward the stored mix with influence `(16 u (1−u) v (1−v))²`. The sector center has the exact mix. The influence and its slope vanish on all four edges. Elevation keeps the original kernel everywhere.

### Frontier v5 regional shares

`terrain.regions` stores normalized floats for meadow, forest, desert, ice, marsh, lava, ruins and rocky. Average each key across known adjacent recipes, diagonals included. With no neighbors start at 1/8 per key. For older neighbors, split meadow equally between meadow and desert, forest between forest and ruins, fen between marsh and ice, heath between rocky and lava. Use the original center sample when `mix` is absent. Add independent variation in [−0.105, +0.105) per key, clamp at zero and normalize. Compute these shares only on insertion.

`GET /api/assets/regions/1` supplies [eight palette names, eight colors per family and legacy spawn tables](../content/regions-1.json).

### Frontier v6 sector biome

`terrain.biome` is a single number from 0 to 7. The order is meadow, forest, desert, ice, marsh, lava, ruins and rocky. An integer indicates one habitat. A fraction assigns that share of the Voronoi cell to the next habitat. For example, 1.25 gives 75% forest and 25% desert. The game clips the polygon once along a deterministic direction to match those areas. Each part is contiguous. The atlas shows the proportions by storage address. The game uses the Voronoi owner for ground, wildlife and exploration. Each owner selects a fixed palette. Each habitat in that cell has one base color on both the ground and the explored map.

At insertion, set (0, 0) to meadow. Else average the values of all known adjacent recipes, diagonals included. Without neighbors, start at 0 in the first ring and a uniform random value in [0, 7) farther away. Add uniform variation in [−1.65, +1.65), clamp to [0, 7] and snap to an integer when less than 0.20 away. Otherwise retain four decimal places. These values never rescale on later discoveries.

For old records, use meadow at the origin and the dominant regional share elsewhere. When only the original four shares exist, map meadow, forest, heath and fen to 0, 1, 7 and 4 respectively. When shares are absent, count stored support sites in each category. Resolve ties in catalog order. The projection is read-only. No legacy recipe, placement or edge data is rewritten.

### Storage and traversal

The open-ground field and landmark are passable. The Godot scene adds local collision for scenery and structures. Classic frontier records use three validated settlement plans with clear main trails, shrine access and stable feature keys. The origin uses the three-house plan. Each other new recipe has a 10% chance of a town, rolled once on insertion. Sunstones have an independent 12% chance near the lantern. Roads return to the same alignment over the last 30 meters before sector boundaries. The server counts the original landmark in `placements` and stores the new features separately.

MongoDB stores insert-only recipes, sites and world identity. Coordinate/site keys are unique `_id` values. Competing inserts read and return the winning record; no upsert that mutates an existing record is used. The batch reads requested keys together, skips creation on hits, and unions support cells across missing points. Before inserting new sites it checks shared values against stored recipes within three quadrants (eight support cells per axis, stepping two cells per quadrant). Only requested recipe keys can be created. A recipe is saved only after all required sites exist. Mongoose rejects updates, replacements, deletes, bulk mutations and saves of existing records. Database administrators with direct database access can bypass application safeguards; no claim of database-level tamper-proof storage is made.

Existing recipes and boundary records must survive generator releases. Retain readers and the `compact-kernel-v1` boundary interpretation. The world identity pins its boundary provider to `discovery-sites-v1`; an unsupported provider stops new generation rather than silently reseeding. A future interior algorithm may use a new generator ID only while preserving established boundary influence. Changing spacing/radius/edge interpretation requires a deliberate compatibility design, not a version bump alone. Client detail algorithms likewise need their own versioned, reproducible interpretation of `seed`.

The [content guide](../../game/CONTENT.md) covers adding biomes and models, preserving old asset revisions and testing mixed-version seams.
