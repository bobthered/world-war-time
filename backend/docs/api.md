# World content API v1

This is the shared contract for the backend and a future Godot client. The executable TypeScript definitions and terrain reference evaluator are in `src/lib/world.ts`. The acquisition request schema is `docs/acquire.schema.json`.

## Acquisition: request only missing coordinates

The client computes the centered 3×3 neighborhood on entry and subtracts its locally acquired recipe coordinates. Send only that difference, not the full neighborhood plus a `known` list. Do not send a request when the difference is empty. The backend never expands the submitted list.

`POST /api/quadrants/acquire` with `Content-Type: application/json`:

```json
{"coordinates":[{"x":2,"y":-1},{"x":2,"y":0},{"x":2,"y":1}]}
```

Example: the client has X=-1..1, Y=-1..1 and moves from (0,0) to (1,0). These three X=2 coordinates are the entire request. Initial acquisition can send all nine missing coordinates. Requests accept 1–9 unique coordinates in any order; they need not be adjacent. Response recipes preserve request order. The server returns existing recipes unchanged and creates only requested recipes that do not exist. A retry can request the same coordinates safely.

Success (`200`):

```json
{
  "schemaVersion": 1,
  "worldId": "persistent-world-uuid",
  "recipes": ["three complete recipe objects; see structure below"],
  "assets": [{
    "id": "prototype-landmark", "revision": 1,
    "sha256": "64-character lowercase SHA-256 of downloaded bytes",
    "url": "/api/assets/prototype-landmark/1",
    "mediaType": "image/svg+xml", "bytes": 218
  }]
}
```

The example's byte count is illustrative; use the actual manifest. Asset metadata is deduplicated across the response. The server does not know which assets the client already has; download only missing exact identities/revisions and verify their hashes. Never overwrite an old revision with new bytes.

Input is bounded to 4096 UTF-8 bytes, integer X/Y in [-1000000,1000000], and at most nine unique entries. Fractional/string coordinates, duplicates, unknown fields, empty arrays, invalid JSON and oversized bodies return `400`. This coordinate limit is a prototype arithmetic/abuse bound, not an implemented world edge in gameplay. Management inspection is limited to radius 4 (81 quadrants).

Errors use `{ "error": { "code": "...", "message": "..." } }`. Codes: `INVALID_REQUEST` (400), `FORBIDDEN` (403), `NOT_GENERATED` (404), `WORLD_UNAVAILABLE` (503). On 503 or interruption a subset may already be persisted; retry missing recipes. Do not interpret failure as permission to regenerate or reset local state. The batch is intentionally not an all-or-nothing transaction.

Native clients need no Origin header. Browser acquisition requires same-origin JSON requests; cross-origin browser generation is rejected. No accounts or progression uploads are involved. The unauthenticated management server is for local use.

## Read-only endpoints

- `GET /api/quadrants?x=0&y=0&radius=2`: bounded list of generated quadrant summaries, ordered by Y then X. Defaults are 0,0,2. Response contains `center`, `radius`, `quadrants`; each summary has `id`, `coordinate`, `generator`, `createdAt`, `difficulty`. Empty space is omitted.
- `GET /api/quadrants/{x}/{y}`: complete stored recipe, or 404. Never generates.
- `GET /api/assets`: manifest with `schemaVersion: 1` and `assets`.
- `GET /api/assets/{id}/{revision}`: exact asset bytes, SHA-256 ETag, content type, and immutable cache headers. Unknown revisions return 404.
- `/world`: management viewport. Panning and inspecting do not generate. The explicit generation button submits only the ungenerated coordinates in the centered 3×3. This development UI tracks server existence; a game client must instead track its own acquired recipes.
- `/world/{x}/{y}`: read-only JSON inspector.

## Recipe structure

All fields below are required in schema v1. Empty gameplay lists are intentional prototype placeholders, not implemented combat or quest content.

| Field | Type / meaning |
| --- | --- |
| `schemaVersion` | Integer 1 |
| `id` | Stable string `worldId:x,y` |
| `worldId` | Persistent UUID scoped to this database's world |
| `coordinate` | `{x: integer, y: integer}`; +X east, +Y north |
| `dimensions` | `{width:800,height:800,unit:"meter"}`; prototype size |
| `seed` | Persisted UUID available for reproducible client decoration; does not alone reconstruct authoritative sites |
| `generator` | `"discovery-sites-v1"` |
| `contentVersion` | `"prototype-v1"` |
| `createdAt` | UTC ISO-8601 creation timestamp |
| `difficulty` | `{level:1,policy:"fixed-prototype"}` |
| `terrain` | `{algorithm:"compact-kernel-v1",radius:1000,sites:[...]}` |
| `placements` | One nonblocking landmark; stable `id`, `kind:"landmark"`, local `x:400,y:400`, `blocking:false`, and `asset` reference |
| `traversal` | `{policy:"open-ground-v1",obstacles:[]}` |
| `npcs`, `enemies`, `quests` | Empty arrays in this prototype |
| `assets` | Required `{id,revision,sha256}` references |

Each terrain site is `{id:string,x:number,y:number,biome:"meadow"|"forest"|"heath",elevation:number}`. Positions and elevations are in meters. Site coordinates are global; placement coordinates are local to the quadrant's southwest corner. Client global position is `(quadrant.x*800+local.x, quadrant.y*800+local.y)`. Site elevation is between 0 and 8 meters. The client uses double precision for global terrain sampling, then converts to its rendering coordinate system (Godot's axes need not match these API axes).

## Branching, persistence and offline use

The working assumption is that acquiring the recipe through the neighborhood establishes the playthrough's initial snapshot, even before first physical entry. Treat an area as playable only when its recipe and all required verified assets have been durably stored. If only asset download is interrupted, keep the recipe and retry only missing assets. Never request its initial state to replace a modified local instance.

Cache by world identity, quadrant identity and schema, with exact asset revisions. A different `worldId` is a different world, not an update to an existing timeline. Keep player actions, defeated enemies, inventory, quests and environmental changes exclusively in local saves. Keep modifications keyed to stable placement IDs. No refresh schedule, save upload, or continuous gameplay connection is required. This backend does not implement or test the Godot save system.

## Generator and boundary compatibility

Sites are random on discovery, not derived from a globally predetermined world seed. A jittered 400-meter support lattice supplies at least one site per cell. Site positions are jittered within 15–85% of their cell; biome selection probabilities are meadow 55%, forest 40%, rare heath 5%. These are probabilities for sites, not guarantees of exact map-area percentages.

When a quadrant is requested, materialize any missing support sites in its bounding box expanded by the 1000-meter influence radius. This reserves some boundary information outside requested quadrants but **does not create their recipes or acquire them for a client**. This is the deliberate tradeoff that makes future boundaries stable while leaving further-away areas undiscovered. Each recipe embeds the required sites, so the client needs no separate boundary download.

At world position p, for every recipe site s compute:

```text
t = max(0, 1 - squared_distance(p, s) / radius²)
w = t⁴
biome_weight[b] = sum(w for sites with biome b) / sum(w)
elevation = sum(w * site.elevation) / sum(w)
```

Iterate sites in ascending string-ID order, as stored. Blend independent categorical weights; never interpolate numeric biome IDs. The finite-support kernel and its vanishing derivatives at its support boundary create smooth blends and gentle terrain. Render the mixed weights continuously; choosing only the maximum-weight biome would introduce hard visual transitions.

All sites influencing a shared edge or corner occur in both recipes, with identical immutable values. Extra sites have zero weight there. Thus all existing neighbors constrain the same field simultaneously, including diagonal neighbors. Storage quadrant boundaries are absent from the field formula. The map's thin grid lines are inspection overlays. This is a small inspectable blended-field prototype, not the final biome algorithm.

The open-ground traversal policy has no blocking obstacles or entrances; the marker has no collision. Client decoration must remain nonblocking under this policy. Future building/road/quest generation must introduce explicit route and clearance constraints before adding obstacles.

MongoDB stores insert-only recipes, sites and world identity. Coordinate/site keys are unique `_id` values. Competing inserts read and return the winning record; no upsert that mutates an existing record is used. A recipe is saved only after all required sites exist. Mongoose rejects updates, replacements, deletes, bulk mutations and saves of existing records. Database administrators with direct database access can bypass application safeguards; no claim of database-level tamper-proof storage is made.

Existing recipes and boundary records must survive generator releases. Retain readers and the `compact-kernel-v1` boundary interpretation. The world identity pins its boundary provider to `discovery-sites-v1`; an unsupported provider stops new generation rather than silently reseeding. A future interior algorithm may use a new generator ID only while preserving established boundary influence. Changing spacing/radius/edge interpretation requires a deliberate compatibility design, not a version bump alone. Client detail algorithms likewise need their own versioned, reproducible interpretation of `seed`.

Fixed difficulty 1 and exactly 800 meters are explicit prototype simplifications. Discoverer-level difficulty, final dimensions, richer weighted content, and rendering decisions remain open. Do not retrofit changes into existing recipes.
