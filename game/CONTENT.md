# Adding world content

## What happens when a player explores

The backend selects and stores terrain samples and significant features once. It returns compact data to Godot. Every playthrough uses those starting conditions while keeping its own changes. Opening a map never creates content. A player's level affects the difficulty of newly inserted recipes, including the surrounding sectors requested in advance.

The [API contract](../backend/docs/api.md) describes the content versions. `prototype-v1` retains its original level, three biome types, landmark and settlement layout. Godot supplies a local merchant and wolf encounter in those villages so existing saves can access the quest. `frontier-v1` adds the fen biome, three settlement plans, per-sector roads, wilderness wolves and a possible relic. `frontier-v2` adds a bank, floating-point biome shares and downloadable dependencies. Player actions stay local.

Frontier v4 through v6 roll for a settlement once per new recipe. Only town recipes include the bank and local errands. A boss entrance belongs to the active tier. Keep the 800-metre storage grid and stable object keys when changing the [Voronoi cells](scripts/quadrant_discovery.gd). The player map and wildlife sample the same [local habitats](scripts/terrain.gd) over the server terrain field.

## Active enemies

[Wildlife](scripts/wildlife.gd) uses the same eight-rank distribution as weapons and treasure. A dedicated seed combines the recipe seed with the original nest ID. The resolved Voronoi habitat chooses the roster. Each non-forest list selects eight indices from the immutable server book. Keep the old key suffixes for slain enemies and overflow loot. Tutorial fights, bounties, trial guards, Ashwing and wardens have fixed encounters. Only forest wolves and Ember beetles count for species-specific contracts.

The eight forest models ship with the starter set. Run `blender --background --factory-startup --python game/art/build_models.py -- --woods` for [six new models](art/woods.py) or use `--duo` for the original wolf and beetle. Keep the joint names and pivots aligned with [woodland moves](scripts/woodland_moves.gd) and [animal poses](scripts/animal_pose.gd). Run `godot --path game --script res://tests/woodland_gallery.gd` to render the forest plate.

Keep validating the original manifest. Download and verify the bestiary and only the non-forest packs represented in the neighborhood, including equivalent packs for older projected habitats. The original forest and wildlife files remain available to older readers. A client moving up from the two-enemy build needs an online visit to acquire previously unused packs. The server's starter recipe stays unchanged. The client reserves the west side of the origin cell for forest, using the same split for ground, map and encounters. Version 8 recolors explored pixels on load from earlier saves.

## Catalog history

Frontier v3 adds the [enemy catalog](../backend/content/enemies-1.json). Its first revision is stored as `enemies/1` in MongoDB's `asset_revisions` collection. Earlier sectors use built-in definitions. [Local attack sequences](scripts/beetle.gd) turn the approved bite, charge and volley profiles into combinations. Wardens select a sequence from the gate kind in the server definition. The Ashwing guards a local quest site. Each sequence has a recovery window and uses local collision checks.

Frontier v4 also pins [wildlife/1](../backend/content/wildlife-1.json). Its `biome` is the original habitat. The original regional spawn lists remain in the v5 catalog for compatibility. The four models and two landscape props can be rebuilt from the repository root with `blender --background --factory-startup --python game/art/build_models.py -- --wildlife`.

Frontier v6 pins [bestiary/1](../backend/content/bestiary-1.json) and one or two `fauna-<family>/1` GLBs per recipe. The [Blender source](art/bestiary.py) builds 32 body plans with habitat-specific proportions, ornaments and equipment. Each of the 256 entries pairs a mesh with a four-move sequence. Its second move combines one of 32 [attack shapes](scripts/signature.gd) with the local hazard and hit effect. Ground warnings and collision use the same timed circles. Spawn selection uses the actual Voronoi habitat at the nest. The original nest key still owns the kill and any unclaimed loot.

From the repository root, run `blender --background --factory-startup --python game/art/build_models.py -- --bestiary` to stage the catalog and eight model packs in `game/.godot/bestiary/`. Review them before publishing. Test the pinned server copies with `godot --headless --path game --script res://tests/bestiary.gd`. Render the eight [field guide](BESTIARY.md) sheets with `godot --path game --script res://tests/bestiary_gallery.gd`.

1. Create a new catalog revision. Keep existing IDs and use a permanent key for each new enemy. Choose a reviewed model and attack behavior, then set the [combat parameters](../backend/docs/api.md#enemy-definitions). Ship new behavior code in Godot first. Download reviewed meshes by their pinned identities.
2. Pin the new revision and hash on both sides using the downloadable asset steps below. Add a content version with the new roster in the generator, validator, schema and client reader. Keep the older catalogs available by revision.
3. In [world_chunk.gd](scripts/world_chunk.gd), assign stable spawn and loot keys for that version. Check attacks, tells, evasion, defeat and saved drops in a temporary world. Return to an older sector offline and verify its encounters are unchanged.

## Villagers and side quests

[People](scripts/people.gd) uses settlement coordinates and the placement role for each resident. Keep the original placement keys, including `mira`, so older saves retain their bounties and previous conversations. Only the origin uses the founder names. The [portrait atlases](art/portraits.md) use four rows and four columns each. Review new road positions against the water and road functions before adding them.

[Errands](scripts/errands.gd) saves accepted work, completed tasks, payment and the tracked job in the existing per-life changes dictionary. Quest items such as the receipt are represented by progress flags. Herbs and crafted lamp wicks are consumed from the bag. Keep the paid flag and rewards atomic when adding tasks. The journal reads the active objective and preserves the separate ten-percent whisper system.

## Adding a biome

Frontier v6 stores one [biome value](../backend/docs/api.md#frontier-v6-sector-biome) per Voronoi sector. The atlas shows the resulting proportions by recipe address. The game reads [regions/1](../backend/content/regions-1.json) for eight palettes per habitat. Cached sectors without this dependency use the starter colors in [regions.gd](scripts/regions.gd).

1. Preserve the original sites, elevations and kernel. Average the scalar values of up to eight known neighbors, apply signed variation and clamp. Keep the legacy projection and ordering stable when expanding the catalog. Update the generator, storage model, contract, response schema and client reader together.
2. Give new colors and spawn tables a new asset revision. Keep the old file and hash available. Pin the revision in the reader before enabling the corresponding generator. Never reorder published habitat or palette IDs. Map values 10–73 store eight families of eight palettes. Reserve new values for future additions.
3. Use global positions for ownership. Compute fade depth from the smaller share along every radius from the Voronoi boundary to the site. Use Regions.blend for terrain and explored map color and Regions.growth for the mix of whole plants and harvestables. Keep one palette per cell and one base color per habitat in that cell. Blend neighboring palettes and surface effects over the 16-metre seam. At sector edges weight nearby sites by their distance difference from the nearest site. Keep the exact habitat codes for the map and spawn rules. Use Regions.display_hue to project the owner's immutable hueShift into visible degrees. Shift both ground endpoints before mixing. Interpolate the hue and desert, marsh and rocky weights in CUSTOM0. Apply the corresponding hue to plant and stone inks once per material, with a shared cache by style and angle. Keep map samples tied to the exact owner. Preserve existing feature IDs, scatter draws, tree /cuts and formation /hits. Award materials only on successful collection. Review the [habitat sheet](docs/biomes.png) with the repository wwt-environment skill. For gameplay, interpolate ice and lava weights on the rendered triangles. Keep the hot patch mask and safe margins in `WorldChunk.heat`, `footing` and `ground.gdshader` aligned. Keep shared samples consistent in [terrain.gd](scripts/terrain.gd), [ground.gdshader](assets/ground.gdshader), scenery, roaming encounters and charting.
4. Build the cactus, glacier, vent, column, crag and berry models with `blender --background --factory-startup --python game/art/build_models.py -- --landscapes` at the repository root. Preserve stable keys for resources and obstacles. Keep roads, entrances and destinations accessible.
5. Test mixed-version edges and corners, an offline return, a second save and old map colors. Use disposable worlds for visual tests. Never clear a live database to preview changes.

## Building and shipping models

Create reviewed, original low-poly meshes in [build_models.py](art/build_models.py). Use a unique fixed random seed per new model, flat vertex colors and a ground-level pivot. Export a GLB with the [Blender command](README.md#rendering-and-models). Inspect it in Godot at 640×480. Check silhouettes, placement, collision, interactions, daylight and night lighting. Review the Git diff to confirm prior GLBs are unchanged. Commit the generator, GLB and Godot import file together.

The current frontier set ships with the client. The recipe's content version selects the supported feature keys and their bundled scenes. For example, `wolf` selects `res://assets/wolf.glb`. The game creates actors from reviewed local code. A downloaded recipe cannot name a script or an arbitrary file. Give incompatible replacements a new identity and retain the old files for existing worlds.

## Downloadable assets

The configured MongoDB database stores published downloads in `asset_revisions`. Filter by `{ "_id": "bank/1" }` to inspect the bank GLB or `{ "_id": "biomes/1" }` for the original biome JSON. The palette and spawn catalog uses `regions/1`. Each document holds the file bytes in `payload`, plus `sha256` and `mediaType`. Keep the editable Blender source and generation tools in the development workflow. Only the reviewed exports go into this collection.

An explicit sector acquisition publishes the revisions its recipes require. For example, `sun-dais/1` appears after an acquisition that includes a relic. A previously cached neighborhood can play without contacting MongoDB. The [asset endpoint](../backend/docs/api.md#published-assets) can also repair pre-upgrade worlds from the approved catalog when a row is absent.

The server prepares assets before exploration. [assets.ts](../backend/src/lib/server/assets.ts) pins their immutable identities. The client ships a small trusted index in [content.gd](scripts/content.gd). [world_cache.gd](scripts/world_cache.gd) reads only the dependencies of acquired sectors and checks local bytes before requesting missing files. It verifies size and SHA-256 before decoding and saves the verified bytes under their digest. Fully acquired sectors work offline.

1. Build and review each model with Blender. The bank and sunstone pedestal are exported into `game/.godot/content/` for review. Copy each approved single-mesh GLB into `backend/content/` under a new ID and revision. Keep published bytes immutable, including JSON whitespace.
2. Register the filename, format and digest in the backend catalog. Declare exact dependencies in the recipe generator and validation rules. For example, only recipes with a sunstone request its pedestal.
3. Add the approved digest, size, format and revision to the client reader before generating new recipes. Retain readers for existing content. Only the verified static mesh is used from GLB. Scripts and behavior stay local. Existing settlements use a labeled bundled chest as the bank.
4. Test new and mixed worlds, check disk reuse offline, and corrupt a disposable copy to verify asset-only recovery. Ship the catalog directory alongside the backend build. Public uploads and automatic approval of new content are outside this pipeline.
