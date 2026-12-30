# World War Time — project instructions

## Scope and workflow

- **Commit and publish completed work to GitHub before the final response.** After updating changelogs and verifying the work, automatically commit the task's changes and push the current branch to `origin`. A suggested commit message alone does not complete the task.
- Leave unrelated edits and staging intact. Start each commit message with `fix: `, `feat: `, or `refactor: `. Never force-push.
- Verify that the remote branch contains the commit and report the hash, message and push result. If blocked, preserve local work and report the specific blocker.
- Maintain `CHANGELOG.md` at the repository root and in each first-level component directory (`game/`, `backend/`, `frontend/`). Record every completed change in the root changelog and in each affected component's changelog. The root covers the whole project; component changelogs contain only changes for that component. Preserve existing history and add entries under `Unreleased`, grouped by date. Do not describe planned work as completed.
- This repository is the project root. Keep game, backend, and public website work here, not in a temporary chat workspace.
- Preserve the distinction between agreed requirements and proposals below. Do not treat an earlier assistant suggestion as user approval.
- Work on the task requested. Creating these instructions does not authorize scaffolding or implementing the prototype.
- Keep the initial project small: one developer/player, local gameplay, and server-provided world content. Do not introduce multiplayer infrastructure or server gameplay simulation.
- Read relevant nested AGENTS.md files before editing a subdirectory. Keep shared architecture rules here and component-specific commands and conventions in those files. Do not duplicate this entire document in each component.
- Verify behavior appropriate to each change and report what was actually tested. For world generation, prioritize boundary continuity, immutable recipes, persistence, offline play, and repeatable initial layouts.

## Game concept

- PC isometric action RPG with Zelda-like fighting mechanics; detailed combat design is still open.
- Windows is the primary platform; macOS and Linux are desirable secondary targets.
- The provided demo screenshots establish the elevated camera angle, not a required art style.
- Use a 640×480 design area with antialiasing disabled. Fill widescreen displays by showing more world on the sides. Scale the world and UI proportionally with nearest filtering. Keep the isometric orthographic camera on whole pixels and accelerate its follow without limiting player movement. Use original low-poly assets with strong silhouettes and crisp color separation.
- Gameplay occurs on essentially one ground plane, with possible gentle hills. No overlapping floors, bridges with traversal underneath, cliffs, or second floors are currently planned.
- The world expands indefinitely through discovery. Co-op is a future possibility, not initial scope.

## Core difficulty and discovery

- **World War Time should be very hard.** Keep exploration and combat demanding as the player levels up. Treat this as a core design requirement.
- Leveling grants points to spend on stats and branching skills. Keep stats unchanged until the player invests points. Increase skill costs with depth and keep meaningful choices through level 100,000.
- Death returns the player to the starting sector at level 1 with zero XP. Lose all carried and equipped items. Keep banked items safe within that playthrough. Never clear immutable recipes, verified assets or another slot.
- Limit carried items through a finite inventory grid. Allow vault transfers at banks. Roll the type and combat stats of every weapon drop procedurally and preserve those rolls across saves.
- Keep the origin at danger 1. Give every other new sector 150% of the discovering player's level rounded up, including newly seeded neighbors in the 3x3 acquisition. At player level 1 the eight new neighbors have danger 2. Never rescale an existing sector.
- Preserve the initial difficulty in the immutable shared recipe for all playthroughs. Keep combat and progression local. Preserve legacy recipes when adding support.
- Every new sector needs a reciprocal path to the starting sector. Keep access to quest posts, boss entrances and water crossings clear when placing mountains and winding roads.
- New characters start without crafting recipes. Use the shared rarity curve for discoveries and rolled armor benefits. Provide required recipes through the relevant quest.
- Track the player's map separately in each local playthrough. Reveal terrain through physical exploration. Fetching a neighborhood, generating a recipe, or exploring in another save must never reveal territory on the player's map. Keep discovered areas visible offline.

## World addressing and acquisition

- Address quadrants using a uniform two-dimensional integer X/Y grid, including negative coordinates.
- Target approximately half a mile by half a mile per quadrant. An exact internal size such as 800 meters is still a proposal.
- On entering a quadrant, ensure its centered 3x3 neighborhood is available locally.
- Request only missing definitions/assets. The server looks up those quadrants and creates any that have never been seeded.
- Acquisition requests contain only an explicit list of missing quadrant coordinates; the server must not expand that list to a full 3x3. Moving east from a fully acquired 3x3 requests only the three new eastern quadrants.
- Server generation is triggered for missing members of the requested neighborhood, even if the player never physically enters them.
- Persist successfully acquired content locally. Previously acquired quadrants do not require periodic refresh or repeated server fetching during normal play.
- Offline, fully acquired areas remain playable. Restrict access to areas whose recipes or required assets are unavailable until they can be fetched.
- Interrupted acquisition can retry; it must not replace an existing server recipe or lose a player's saved state.
- Large server quadrants may be subdivided into smaller client rendering/simulation chunks. Acquisition does not require simulating all nine quadrants at once.

## Immutable recipes and personal timelines

- Once a quadrant is initially generated on the server, its recipe is permanent and must never be silently regenerated, reseeded, or overwritten.
- The client generates a playthrough's local instance from the initial recipe. All subsequent gameplay and state persist on the client.
- Each playthrough branches into its own timeline: actions, defeated enemies, inventory, quests, and environmental changes do not modify another player's instance or the shared server recipe.
- Preserve acquired player areas across game and content updates. New generation strategies apply to ungenerated areas, not existing recipes or local instances.
- Use sufficient recipe/schema/generator and asset identity information to interpret immutable content correctly after updates. This is compatibility bookkeeping, not an ongoing synchronization system.
- Important generated objects need stable identities so saved changes continue to refer to the same objects.
- Do not replace a locally modified quadrant by fetching its initial server state again.
- The proposed acquisition-time branch point is receipt through the 3x3 neighborhood; confirm the distinction from first physical entry if a feature depends on it.

## Generation and biomes

- The server stores compact recipes/data, not compiled maps or fully rendered terrain.
- Store significant placements such as buildings and obstructions explicitly, together with relevant NPC, enemy, quest, and asset references.
- The client may procedurally generate terrain detail, grass, road appearance, hills, and decoration under reproducible rules and placement constraints.
- Do not allow generated obstacles or terrain to invalidate required routes, entrances, or quest destinations.
- Biomes, NPCs, enemies, quests, and other predefined content have weighted probabilities, including rare content.
- Store one floating-point biome value per sector. Average known adjacent values, including diagonals, add positive or negative random variation and clamp. Represent at most two biomes in contiguous areas within a sector. Give each biome in that sector one fixed base color from the sector's palette. Use the same colors on the explored map. Keep existing recipes permanent and preserve old readers and shared edges.
- Visible biome boundaries should not expose the square storage grid. Regions can be designed independently of quadrant addressing.
- New generation must honor previously established neighbor edges and corners without altering existing quadrants. Include connectivity and terrain continuity in validation.
- Perlin noise, wave function collapse, and other algorithms are candidates, not mandated choices.

## Client/server responsibilities and anti-cheat

- Run movement, combat, enemy AI, quest logic, inventory, progression, and saves locally. Do not move those to the server as an anti-cheat solution.
- The server exists to provide initial quadrant recipes and assets. Player saves/progression uploads and continuous gameplay connections are not required.
- Keep all persistent playthrough state on the client; server storage should not duplicate each player's world.
- Reduce cheating through proportionate local measures such as save integrity checks, validation, robust reward logic, and release-build hygiene. Do not claim local anti-tampering eliminates determined cheating.
- A client-reported level is not cryptographically proven progression. Address its eventual impact on shared generation with bounded rules if needed, without expanding the initial prototype into an authoritative online game.
- Initial scale is one person testing locally. Avoid premature hosting, distributed systems, account, or concurrency complexity.

## Assets and submissions

- Prepare reviewed biome definitions and assets in advance on the backend. A client can ship a starter set. Download only missing dependencies of acquired recipes, verify exact identities and bytes before decoding, and retry missing assets independently.
- Retain required assets locally for offline play and existing timelines. Avoid silently replacing old asset identities with incompatible content.
- Long-term intent includes user submissions for biomes, NPCs, enemies, quests, and related assets through a public website.
- AI-assisted submissions are an idea to explore, not a required provider or approved integration.
- Submission formats, validation/review, behavior templates, and publishing workflow remain to be designed. Do not load arbitrary unreviewed contributor code as game content.

## Intended repository organization and stack

- game/: Godot development project; GDScript is the intended learning/development direction.
- backend/: Authorized SvelteKit 3 / Svelte 5 TypeScript backend prototype, using npm, Sveltewind components, and MongoDB Atlas through Mongoose. The JSON contract lives in backend/docs/api.md.
- frontend/: Separate public website, including eventual user submissions. Folder name may be adjusted when scaffolding is requested; website/ was an earlier proposal.
- The user knows JavaScript/TypeScript and previously used PHP. Prefer TypeScript for web/backend code.
- The user requested SvelteKit 3; verify available compatible versions before setup rather than silently assuming or substituting a version.
- Shared contracts, content definitions, tools, and design docs may receive separate folders when needed. These are proposed additions, not existing scaffolding.
- The game uses Godot and GDScript with Blender for 3D assets. Production hosting remains open.

## Proposed first prototype (not yet authorized by this file)

- Placeholder player movement and elevated camera.
- Large quadrants with several placeholder biomes and seamless edges.
- Persistent initial recipes, 3x3 acquisition, and manageable local rendering chunks.
- Local playthrough saves and one persistent interaction to demonstrate branching state.
- Offline movement in acquired areas and clear restriction at unavailable areas.
- Verify reload persistence and a second playthrough receiving the same initial content while the first retains its changes.
- Defer public submissions, production hosting, co-op, elaborate anti-tampering, and full combat until the foundation is proven.
- The initial 3D sandbox covers movement and camera testing. Keep further world and gameplay milestones scoped to the current request.
