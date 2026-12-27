# Adding world content

## What happens when a player explores

The backend selects and stores terrain samples and significant features once. It returns compact data to Godot. Every playthrough uses those starting conditions while keeping its own changes. Opening a map never creates content. A player's level affects the difficulty of newly inserted recipes, including the surrounding sectors requested in advance.

The [API contract](../backend/docs/api.md) describes both content versions. `prototype-v1` retains its original level, three biome types, landmark and settlement layout. Godot supplies a local merchant and wolf encounter in those villages so existing saves can access the quest. `frontier-v1` adds the fen biome, three settlement plans, per-sector roads, wilderness wolves and a possible relic. Neither version stores player actions on the server.

## Adding a biome

Use Cypress Fen as a worked example.

1. Give the biome a permanent key, map color, terrain palette and weight. Register it in [world.ts](../backend/src/lib/world.ts), [the response schema](../backend/docs/acquire-response.schema.json), [the generator](../backend/src/lib/server/generator.ts) and the supported content versions on both sides of the API. The atlas uses the category list to blend its colors.
2. Choose weights for newly created support sites. A site can be reserved during generation of an earlier neighbor, including outside its footprint. Keep its category, elevation, position and ID unchanged. The 16% fen weight applies to new sites. A player may travel several sectors before finding a fen.
3. Keep the existing kernel, sample ordering and elevation calculation for compatible boundaries. In [terrain.gd](scripts/terrain.gd), four normalized weights sum to one. The fourth weight is the remainder after the first three. Mesh vertex RGBA carries the four weights into [ground.gdshader](assets/ground.gdshader). For a fifth category, add an explicit weight channel such as a second UV set and preserve the old sampler. Do not repurpose a biome ID or the elevation component.
4. Update the cache reader, scenery, vegetation, HUD and fog-of-war map together. Append new map codes so existing saves still decode. Use the dominant biome for a name or tree choice and continuous weights for ground colors. Give generated objects stable keys. Keep major routes, doors and quest destinations clear.
5. Ship readers and models before enabling a new generator version. Keep readers for all previously shipped versions. Validate mixed old/new neighbors at edges and corners, reload a second playthrough, and cross back offline. Use a disposable world to force specific weights for visual tests. Never clear the live database to preview a biome.

## Building and shipping models

Create reviewed, original low-poly meshes in [build_models.py](art/build_models.py). Use a unique fixed random seed per new model, flat vertex colors and a ground-level pivot. Export a GLB with the [Blender command](README.md#rendering-and-models). Inspect it in Godot at 640×480. Check silhouettes, placement, collision, interactions, daylight and night lighting. Review the Git diff to confirm prior GLBs are unchanged. Commit the generator, GLB and Godot import file together.

The current frontier set ships with the client. The recipe's content version selects the supported feature keys and their bundled scenes. For example, `wolf` selects `res://assets/wolf.glb`. The game creates actors from reviewed local code. A downloaded recipe cannot name a script or an arbitrary file. Give incompatible replacements a new identity and retain the old files for existing worlds.

## Downloadable assets

The live server catalog currently publishes the landmark SVG. [assets.ts](../backend/src/lib/server/assets.ts) verifies its immutable ID, revision, length and SHA-256. [world_cache.gd](scripts/world_cache.gd) accepts that exact revision and saves the verified bytes offline. Repairing the marker does not regenerate recipes.

To ship additional models independently of the client, extend the registry, schema and reader together. Give each approved file an immutable ID, revision, digest, type and size limit. List only the dependencies of each recipe, fetch missing revisions, verify bytes before decoding and keep compatible older revisions locally. Restrict decoding to reviewed data formats with resource limits. Keep a sector unavailable while required files are missing and retry only those files. Test interruption, damaged bytes, unknown revisions, offline travel and restored saves. General remote GLB loading and public asset uploads remain future work.
