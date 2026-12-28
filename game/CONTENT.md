# Adding world content

## What happens when a player explores

The backend selects and stores terrain samples and significant features once. It returns compact data to Godot. Every playthrough uses those starting conditions while keeping its own changes. Opening a map never creates content. A player's level affects the difficulty of newly inserted recipes, including the surrounding sectors requested in advance.

The [API contract](../backend/docs/api.md) describes the content versions. `prototype-v1` retains its original level, three biome types, landmark and settlement layout. Godot supplies a local merchant and wolf encounter in those villages so existing saves can access the quest. `frontier-v1` adds the fen biome, three settlement plans, per-sector roads, wilderness wolves and a possible relic. `frontier-v2` adds a bank, floating-point biome shares and downloadable dependencies. Player actions stay local.

Frontier v4 rolls for a settlement once per new recipe. Only town recipes include the bank and local errands. A boss entrance belongs to the active tier. Keep the 800-metre storage grid and stable object keys when changing the [Voronoi cells](scripts/quadrant_discovery.gd). The player map and wildlife sample the same [local habitats](scripts/terrain.gd) over the server terrain field.

## Adding an enemy

Frontier v3 adds the [enemy catalog](../backend/content/enemies-1.json). Its first revision is stored as `enemies/1` in MongoDB's `asset_revisions` collection. Earlier sectors use built-in definitions. [Local attack sequences](scripts/beetle.gd) turn the approved bite, charge and volley profiles into combinations. Wardens select a sequence from the gate kind in the server definition. The Ashwing guards a local quest site. Each sequence has a recovery window and uses local collision checks.

Frontier v4 also pins [wildlife/1](../backend/content/wildlife-1.json). Its `biome` selects a habitat for roaming encounters. Godot supplies local equivalents for cached worlds. The four models and two landscape props can be rebuilt from the repository root with `blender --background --factory-startup --python game/art/build_models.py -- --wildlife`.

1. Create a new catalog revision. Keep existing IDs and use a permanent key for each new enemy. Choose a reviewed model and attack behavior, then set the [combat parameters](../backend/docs/api.md#enemy-definitions). New behavior code and models must ship with Godot first.
2. Pin the new revision and hash on both sides using the downloadable asset steps below. Add a content version with the new roster in the generator, validator, schema and client reader. Keep the older catalogs available by revision.
3. In [world_chunk.gd](scripts/world_chunk.gd), assign stable spawn and loot keys for that version. Check attacks, tells, evasion, defeat and saved drops in a temporary world. Return to an older sector offline and verify its encounters are unchanged.

## Villagers and side quests

[People](scripts/people.gd) uses settlement coordinates and the placement role for each resident. Keep the original placement keys, including `mira`, so older saves retain their bounties and previous conversations. Only the origin uses the founder names. The [portrait atlases](art/portraits.md) use four rows and four columns each. Review new road positions against the water and road functions before adding them.

[Errands](scripts/errands.gd) saves accepted work, completed tasks, payment and the tracked job in the existing per-life changes dictionary. Quest items such as the receipt are represented by progress flags. Herbs are consumed from the bag. Keep the paid flag and rewards atomic when adding tasks. The journal reads the active objective and preserves the separate ten-percent whisper system.

## Adding a biome

Use Cypress Fen as a worked example.

1. Give the biome a permanent key, map color, terrain palette and weight. Register it in [world.ts](../backend/src/lib/world.ts), [the response schema](../backend/docs/acquire-response.schema.json), [the generator](../backend/src/lib/server/generator.ts) and the supported content versions on both sides of the API. The atlas uses the category list to blend its colors.
2. Define the names, base weights, vegetation and ground colors in a new revision of the [biome definitions](../backend/content/biomes-1.json). The server averages the shares of up to eight known neighbors, adds signed variation and normalizes the result. Without neighbors it uses the authored weights as the starting point. A site can be reserved during generation of an earlier neighbor, including outside its footprint. Keep its category, elevation, position and ID unchanged. The 16% fen weight applies to new sites. A player may travel several sectors before finding a fen.
3. Keep the existing kernel, sample ordering and elevation calculation for compatible boundaries. In [terrain.gd](scripts/terrain.gd), four normalized weights sum to one. The fourth weight is the remainder after the first three. Mesh vertex RGBA carries the four weights into [ground.gdshader](assets/ground.gdshader). For a fifth category, add an explicit weight channel such as a second UV set and preserve the old sampler. Do not repurpose a biome ID or the elevation component.
4. Update the cache reader, scenery, vegetation, HUD and fog-of-war map together. Append new map codes so existing saves still decode. Use the dominant biome for a name or tree choice and continuous weights for ground colors. Give generated objects stable keys. Keep major routes, doors and quest destinations clear.
5. Ship readers and models before enabling a new generator version. Keep readers for all previously shipped versions. Validate mixed old/new neighbors at edges and corners, reload a second playthrough, and cross back offline. Use a disposable world to force specific weights for visual tests. Never clear the live database to preview a biome.

## Building and shipping models

Create reviewed, original low-poly meshes in [build_models.py](art/build_models.py). Use a unique fixed random seed per new model, flat vertex colors and a ground-level pivot. Export a GLB with the [Blender command](README.md#rendering-and-models). Inspect it in Godot at 640×480. Check silhouettes, placement, collision, interactions, daylight and night lighting. Review the Git diff to confirm prior GLBs are unchanged. Commit the generator, GLB and Godot import file together.

The current frontier set ships with the client. The recipe's content version selects the supported feature keys and their bundled scenes. For example, `wolf` selects `res://assets/wolf.glb`. The game creates actors from reviewed local code. A downloaded recipe cannot name a script or an arbitrary file. Give incompatible replacements a new identity and retain the old files for existing worlds.

## Downloadable assets

The configured MongoDB database stores published downloads in `asset_revisions`. Filter by `{ "_id": "bank/1" }` to inspect the bank GLB or `{ "_id": "biomes/1" }` for the biome JSON. Each document holds the file bytes in `payload`, plus `sha256` and `mediaType`. Keep the editable Blender source and generation tools in the development workflow. Only the reviewed exports go into this collection.

An explicit sector acquisition publishes the revisions its recipes require. For example, `sun-dais/1` appears after an acquisition that includes a relic. A previously cached neighborhood can play without contacting MongoDB. The [asset endpoint](../backend/docs/api.md#published-assets) can also repair pre-upgrade worlds from the approved catalog when a row is absent.

The server prepares assets before exploration. [assets.ts](../backend/src/lib/server/assets.ts) pins their immutable identities. The client ships a small trusted index in [content.gd](scripts/content.gd). [world_cache.gd](scripts/world_cache.gd) reads only the dependencies of acquired sectors and checks local bytes before requesting missing files. It verifies size and SHA-256 before decoding and saves the verified bytes under their digest. Fully acquired sectors work offline.

1. Build and review each model with Blender. The bank and sunstone pedestal are exported into `game/.godot/content/` for review. Copy each approved single-mesh GLB into `backend/content/` under a new ID and revision. Keep published bytes immutable, including JSON whitespace.
2. Register the filename, format and digest in the backend catalog. Declare exact dependencies in the recipe generator and validation rules. For example, only recipes with a sunstone request its pedestal.
3. Add the approved digest, size, format and revision to the client reader before generating new recipes. Retain readers for existing content. Only the verified static mesh is used from GLB. Scripts and behavior stay local. Existing settlements use a labeled bundled chest as the bank.
4. Test new and mixed worlds, check disk reuse offline, and corrupt a disposable copy to verify asset-only recovery. Ship the catalog directory alongside the backend build. Public uploads and automatic approval of new content are outside this pipeline.
