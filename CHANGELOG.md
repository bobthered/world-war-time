# Changelog

Project-wide changes are recorded here. Component histories: [game](game/CHANGELOG.md), [backend](backend/CHANGELOG.md), and [frontend](frontend/CHANGELOG.md).

## Unreleased

### 2026-12-31

#### Changed

- Move wolf bounty acceptance, reminders and payout into the opening conversation. Reserve paid weapon repairs for blacksmiths and remove the outfitter repair shortcut on desktop and mobile.
- Set new sector danger to the discovering player’s level plus 2. Keep Bellmarch at danger 1 and existing sectors unchanged.
- Set newly generated sectors outside Bellmarch to the discovering player’s level plus 10%, rounded up. Keep the origin at danger 1 and preserve stored sector levels.
- Credit each new lantern link to all accepted requests currently awaiting one, preserve the tracked route, and show compass guidance, next steps and revisit hints at shrines.
- Restored gathering while enemies are alert and added a separate combat pickup action for keyboard and touch.
- Moved town contacts indoors. Added a keeper beside each wilderness shrine who marks 3–10 scattered travelers without uncovering terrain.
- Replaced new shrine searches with personal requests for every resident. Chains draw from 20 objectives, save progress and scale coins and XP with length and danger. Existing shrine searches remain finishable.
- Enabled 3 Wood bridges along clear river and pond banks, including off-road locations. Raised the plank deck and walking surface together, retained existing crossings and added a separate Build button for anglers.
- Placed towns two sectors out from Bellmarch and every three steps farther out, with extra coverage for blocked inward routes and gaps beside older wilderness. Preserved existing sectors.
- Added six field quest stories at lantern shrines. Search three off-road areas, resume from the journal and return for coins and XP once per life. Added map search circles and nearby town directions in Fast Travel.
- Removed gameplay stack limits for resources, consumables, trophies, crystals and coins. Existing saves merge split stacks within each grid, and banks transfer the full quantity. Equipment retains its individual footprint.
- Added quantity entry and Sell all at outfitters, including a touch keypad, price preview and confirmation. Invalid quantities and failed payouts leave goods intact.
- Added a signed blacksmith in each town with a forge, weapon sales, repairs and a free worn axe for travelers without a carried weapon. Kit runs the Lantern Vale smithy.
- Reduced repeated work at locked sector boundaries by reusing map samples, Time Veil geometry and drawing commands. Map samples stay local to loaded chunks and refresh when bridges and gates change.
- Guaranteed one Echo per death and added one immediate Echo per Fallen defeat alongside elite XP. Version 11 saves receive credit for past wins and any shortfall below the lifetime death minimum, including spent Echoes in the calculation.
- Added permanent Echo upgrades for Attack, Defense, HP, Stamina, XP, Luck and Second Wind. Each save tracks its own death rewards, independent rank costs and purchases through the pause menu.
- Death now leaves a Fallen opponent with the former character's build at the death site or in the corresponding arena. Fighters react to attacks, guard, flank, evade and chain telegraphed strikes. Defeating one awards elite XP and retires it from that save.
- Removed automatic water crossings. Use three Wood at a river road to build a bridge in either direction. Decks update collision, terrain and the explored map and persist per save until death.
- Fixed private tunnel world resets blocked by the Dev Tunnel origin rewrite. The title shows the new world ID after success and identifies rejected requests.
- Added a Godot exploration check that loads fresh server recipes, checks rock collision shapes due south of spawn and verifies the southern shrine is off center.
- Randomized shrine and town locations beyond the starting sector. New roads bend through gaps in solid ridges. Existing sectors keep their layouts.
- Enabled the title-screen Development menu and confirmed sector resets on the owner-only phone tunnel. The private LAN key stays on the PC.
- Added **Development → Reset server sectors** to the debug title screen and private Wi-Fi playtest. The menu previews the world and sector count, defaults to Cancel and keeps previous saves available offline.
- Added a development reset that switches all discovery, diagnostics and atlas views to an empty world. It archives previous recipes and boundary sites, preserves assets and rejects stale confirmations and discovery requests.
- Redrew all seven non-meadow harvestables with irregular pixel silhouettes, stepped shading and three variants each. Preserved the meadow oak, harvest progress, loot and collisions. Updated the environment skill and added a gameplay-scale lineup to the Godot galleries.

### 2026-12-30

#### Changed

- Replaced the straight biome split with a fade from every irregular edge. Mixed ground colors, vegetation, ice, lava and explored map colors now follow the same depth. Strengthened faint saved hues without modifying recipes.
- Added gold Time Veils, pass levels on the map and a travel check before payment. Entries require the destination level, up to the player cap. Mira and the road scout explain how to cross.
- Spread cottages along lantern-lined streets and moved quest directions with the doors. Kept outdoor zoom inside, added four furnished floor plans with seeded dimensions, and verified doors, collision and room previews.
- Added mountain-passes-v2 with detours on the four central roads and expanded settlement lots. Retained the original placement and route validators for existing records. Tested connectivity with both generations.
- New nonstarter sectors roll hue shifts of 16–32 degrees in either direction. Documented the biome fade, pass policy and local level requirements.
- Varied new sectors around the neighboring biome average and saved a hue shift per sector. Gave all eight habitats distinct scenery and harvesting rewards. Added a [Godot comparison sheet](game/docs/biomes.png) and expanded the environment skill.
- Moved fishing behind Robin's quest after the Bell Hound. Documented the guaranteed weapon in each town chest.
- Archived the former world identity, 33 sector recipes and 336 boundary sites in Atlas. Seeded a new level-one starting neighborhood with nine sectors and 144 sites. Kept all 17 published assets and local saves. Verified desktop and phone terrain, seeds and all 212 boundary samples.
- Matched river and pond edges, reflections, crossings and explored map water to the irregular pixel art of the landscape.
- Restyled the bank, settlement buildings, interiors, crates, gatherables, biome landmarks, boss entrances and arena. Added a shared environment art skill, a 36-family preview and graphical shoreline checks.
- Added seven equipment slots. Worn gear frees bag space. Spare armor occupies multiple cells in the bag and vault, and replacing armor keeps the old piece. Older saves retain equipped gear and its upgrades.
- Added direct deposits of worn gear, repairs for the weapon in hand and keyboard and touch controls for managing equipment. Swaps that would overflow storage leave the original gear in place.
- Rebuilt all 32 resident models with the traveler's proportions, eye geometry, pixel shading and indoor ground shadows. Updated the character skill and rendered comparisons.
- Stabilized eye widths and compass directions during movement, enlarged the opening through foreground scenery and added regression tests for rendering and equipment.
- Reshaped the 3D traveler for a flatter face, shorter limbs, a red scarf and a readable armored silhouette. Enlarged the smallest trees and broke up grass, roads and shoreline edges with larger, irregular pixel clusters.
- Moved town residents inside signed buildings and routed quest markers to their doors. Enemies now spawn and stay outside the 34-metre town boundary. The two starter mantises live along the south and east roads.
- Moved recipe learning to the outfitter. Purchases use rarity-based prices and survive death. Kills award XP and a species trophy. Salvage selected trophies in the bag for shells or fangs, or trade a Warden seal for a shield.
- Updated the character creation skill with the new player proportions, palette and in-game pixel checks.
- Updated the mobile playtest to leave town for combat, enter the outfitter's shop, browse the recipe catalog and return outside before opening the map.
- Rebuilt the Godot overworld presentation with shallow walkable tracks, stepped cliffs, layered magenta foliage, animated water, shifting daylight and crystal light. The new native-resolution HUD groups vitals, equipment, directions and location at the edges and opens Stats and Skills directly.
- Spread scenery streaming across frames while retaining existing sector recipes, object identities, combat rules and save data. Added regression checks for ground contact, shared edges and HUD input.
- Set new sectors to 150% of the discovering player's level rounded up, with danger 1 at the origin. Preserved older sectors and added connected mountain passes, winding roads, variable outcrops and current-sector exits on the map.
- Added 320 armor patterns across five slots, material colors, rolled stat combinations and recipe discovery from chests, kills and quests. Learned recipes persist per save and worn gear is lost on death.
- The [game interface](game/docs/hud-1080p.png) now renders at display resolution over the pixel-art world, including menus, the map, signs, NPC names and health bars. Updated the browser playtest and its touch checks for high-density displays.
- Slowed leveling and limited XP to defeats and completed quests. A Danger 1 basic enemy pays 5 XP and a simple quest pays 250 XP. Archived the old server world and verified the new world has no generated sectors. New game uses the current world while Continue retains older cached adventures.
- Restyled [Lantern Vale](game/docs/vale.png) as a colorful isometric pixel-art adventure. The compact 3D traveler has interchangeable gear and simpler [movement and combat poses](game/docs/motion.gif). Updated the character creation skill, villagers, wolf, beetle, scenery and camera to match.
- Rebuilt the traveler's walk, sprint, attacks and defenses. A sprinting dodge now slides feet first. Refined the plain clothes and plate armor, added moving shadows and published a [nine-action preview](game/docs/motion.gif).
- Moved camera zoom to a separate Development menu. Slowed the traveler's walk and sprint animations and added independent, live cadence previews.
- Added a session-only camera zoom preview with keyboard and touch controls. Zoom leaves saving enabled.
- New travelers start in plain clothes with an empty bag and fight with fists until equipped. Kept existing save equipment and reduced the player and weapon model sizes.
- Added the `wwt-characters` skill for building and reviewing human-proportioned Blender characters in Godot.
- Replaced the player with a human-proportioned 3D knight and added an eight-direction isometric gallery. Kept the existing camera, collision size and combat rules.

### 2026-12-29

#### Removed

- Removed Vesper Hollow and Broken Hours from the game and backend. Restored the original world and title screen while retaining temporary playtest cheats. Existing save files and stored worlds remain untouched.

#### Added

- Added Vesper Hollow, a standalone forest combat trial on the title screen. A masked traveler faces three woodland guardians and the Gilded Hart in a clearing with day and night lighting. The trial uses a temporary character and leaves both campaign timelines intact.
- Added original Blender assets, layered terrain, animated water, combat lighting, a compact HUD, touch controls, a repeatable rendering test and gameplay captures for the forest benchmark.

#### Changed

- Reframed Vesper Hollow with a wider camera, a painted observatory clearing, inked enemies and an articulated Zagreus model based on the supplied turnaround. Added faster running, two chained dashes, sprinting and dash strikes in this trial. Added captures and a movement clip.

### 2026-12-28

#### Changed

- Added temporary cheats in Classic and Broken Hours with F3 and touch controls. Players can change movement speed, switch off damage and stamina costs, grant levels and separate training points, spend them or master all 60 skills. Tests checkpoint the slot, pause saving and preserve the original discovery level.
- Extended the mobile WebKit playtest to cover temporary cheats, both training screens and restoring the original character by touch.
- Added a separate Broken Hours world with immutable v7 recipes, regional climate bands, ten district plans, selective banks, sixteen roadside placements per sector and a verified Blender model pack. Added campaign boss definitions and timeline variants, per-world API reads, contract checks and mobile coverage.
- Added a title-screen world switch with separate slots, a four-act campaign with two endings, returning characters, branching missions, local town changes and continued play after the finale.
- Added biome hazards and exploration rewards, discovered map markers, district services, six puzzle chambers with guards and socketed caches, and seven Chronos powers for desktop and touch. Preserved Classic saves and generation.

- Added a live FPS counter to the lower-right corner during play. The location panel now shows the sector name above its town or biome.
- Replaced grid labels with stable place names on the map, compass, travel screen, waypoint notifications, journal, boss gates, NPC clues and terrain error messages. Added names for the early story route and a deterministic naming system for the rest of the world. Existing saves, map discovery and server recipes keep their addresses.
- Added checks for unique sector names, long labels and offline destinations. Isolated the fare checks from random wildlife near the eastern shrine while retaining the combat restriction test.
- Added fast travel between lantern shrines visited during the current life. The map marks linked shrines and lists fares and destination levels. Travel checks combat and local terrain before saving the charge and arrival together. Unexplored ground stays hidden.
- Added zero to five sockets by weapon rarity, five craftable crystals, colored swing trails, poison, cold and branching lightning. Crystals work alongside rolled elements and upgrades. Players can extract, refit, sell and bank them.
- Added keyboard, mouse and touch controls for both menus. Expanded gameplay checks for offline travel, payment failures, death, vaults, old saves, crystal effects and kill rewards.
- Extended the mobile browser playtest to open Waypoints from the map and Enhance from the bag, select a crystal by touch and return to the previous screens.
- Added shoreline fishing with a visible float, a timed reel and eight edible, tradable catches. Each of the 64 roaming species now drops a distinct trophy. Added elite trophies and recovery for full bags.
- Added five craftable armor pieces that appear on the traveler. Preserved existing shell vests and reinforcement. Bag and vault sorting now consolidates stacks and keeps the selected weapon equipped. Separated stat spending from the skill trees on desktop and touch.
- Increased sprint speed from 8.6 to 15.5 m/s at the existing stamina drain. Kept rolling unchanged.
- Added furnished cottage interiors, conversations with household residents and a closer indoor camera. Built 32 Blender villagers to match the portrait atlases, with counters only for outfitters. Saves made indoors resume outside the door.
- Extended the mobile playtest to cover sorting and the separate Stats, Armor, Skills and Recipes screens. Adjusted movement input for the faster sprint and the approach to Mira.
- Applied the shared 50% to 0.01% rarity curve to eight roaming species per habitat. The game loads the seven non-forest rosters from verified catalog packs and keeps nest, loot and sector difficulty keys stable.
- Built six articulated Blender animals with distinct pursuit, attack, evasion and recovery patterns. Added a woodland field guide, combat checks and a 100,000-nest distribution test.
- Moved Mira's gold-collared wolf to the woods 132 metres west of the shrine. Updated quest guidance, species-specific contracts, starter shell encounters and explored map colors while preserving the shared recipes.
- Updated the mobile playtest to verify one bestiary and meadow pack download and exclude the inactive forest pack and legacy wildlife catalog.

- Replaced doubling odds with one rarity curve for 256 gathering materials, eight weapon grades and eight chest coin payouts. Each table ranges from 50% to 0.01%. Existing equipment keeps its rolls.
- Scaled material buy and sell prices by inverse drop probability, added weapon rarity premiums and raised coin stacks to 50,000. The outfitter shows gathering odds, buy and sale prices and offers a separate trade for each finished commission item.
- Updated the guide and added checks for every rarity boundary, purchase, sale, barter and large vault payment.

- Gave trees three analogous canopy tones per palette while keeping bark and shadows distinct. Blended ground, grass and surface effects at habitat and Voronoi edges without changing saved sector ownership or explored areas.
- Extended ordinary weapon reach to 3.45 metres and tested each swing against enemy bodies along the blade's path. Added distinct flashes for damage and guarded blows. Multiple contacts cost one durability point per swing.
- Added ice momentum and a slippery ground indicator. Glowing lava patches warn for a second before dealing repeated damage. Dark rock, main paths and town centers stay safe.
- Added terrain screenshots and regression tests for fades, palettes, braking, burn timing, blocked attacks and enemies entering a swing late.

- Added winding trails, impassable rock spurs and broken ridges in the wilderness. The map records outcrops on explored ground. Old saves inside new rocks move to clear ground.
- Added 248 distinct town commissions with individual stories, field sequences, crafting orders, outcomes and rewards. Jobs stay reserved across reloads and cannot repeat in another town during the same life. Kept existing accepted jobs and the starting village's errands.
- Extended the global 1/2ⁿ gathering table to 256 materials. Added 248 recipes, paged shopping and crafting lists, direct access to tracked ingredients and a fang-and-shell exchange for sunstones outside Lantern Vale.
- Added version 3 boss routes with longer journeys each tier, wilderness entrances and up to nine ordered tasks. The journal and compass lead to the next investigation, supply run, timed visit or guard fight. Existing cached routes remain available offline.
- Expanded backend, offline gameplay and mobile browser coverage for the routes and catalogs. Updated the player guide and API documentation.

- Each level now grants one stat point and one skill point. The four branching trees offer 60 skills and 180 ranks with increasing costs. Existing purchases carry over. Leveling leaves current health, stamina and stats unchanged.
- Raised the discovery limit to level 1,000,000 and extended local progression, equipment saves and reward handling for high levels. Previously generated sectors retain their original difficulty.
- Each biome in a sector now has a single base color on the ground and the player's map. The sector's original float still determines the area of up to two contiguous biomes.

- Extended the isometric world to fill widescreen windows and fullscreen on desktop and web. Kept the HUD centered and documented proportional scaling in the project instructions.
- Removed the movement cutoff during camera lag. The camera now catches up in larger whole-pixel steps during sprints, rolls and frame stalls.
- Replaced the bottom controls strip with a clickable Menu and a Controls page. Added Back buttons and Backspace for fullscreen navigation and refreshed the phone screenshots.
- Expanded the phone playtest to check canvas coverage, menu hit targets and browser save persistence before reloading.

#### Added

- Added fullscreen controls, a Shift sprint toggle, and a timed slash, thrust and spin with on-screen cues. Right click still guards.
- Rebuilt the beetle and wolf in Blender with moving legs and distinct attack patterns. Limited ordinary encounters to this pair while preserving quest fights, wardens, saved nest keys and archived content.
- Updated the phone playtest to check fullscreen, asset requests and save deletion across reloads. It now uses an available loopback port alongside a live tunnel.

### 2026-12-27

#### Added

- Added Delete save and confirmed overwrites from New game. Both protect unrelated slots and cached content. An overwrite keeps the old save through the prologue and loading, then replaces both recovery copies.
- Added a four-scene illustrated account of the missing truce bell and Mira’s wolf bounty. New adventures include the opening. Existing players can replay it from How to play. Added desktop and mobile tests for these flows.

- Added 256 biome-exclusive roaming enemies built in Blender. Each has a four-move sequence and a distinctive timed ground attack. Added downloadable model packs, an illustrated field guide and automated checks across the full roster.
- Replaced small habitat patches with a single floating-point value per new sector. The game and management atlas now agree on one or two contiguous habitats per sector. Updated the project rules and preserved older recipes. Existing maps recolor explored land without revealing any new ground.

- Introduced 64 landscape variants across meadow, forest, desert, ice, marsh, lava, ruins and rocky terrain. Frontier v5 stores new regional shares and publishes palettes and habitat rosters. Earlier sectors remain readable offline.
- Added a stat point and a separate skill point per level, four skill paths, faster combat and movement, buffered dodges, visual enemy cues, stamina berries and touch controls.
- Added eight gathering tiers, weapon quality with halving odds and elemental effects, field recipes, repairs, upgrades and the lamplighter delivery. Added illustrated guides and checks for persistence, boundary continuity, combat, crafting, odds and phone navigation.
- Changed the playable sectors and map to Voronoi cells while preserving server storage, existing towns and save addresses. New sectors beyond Lantern Vale have a 10% town chance.
- Added distinct meadow, forest, heath and fen scenery, four habitat-specific enemies and roadside encounters. Added item sales, weapon repairs and visible crafting costs at outfitters and in the bag.
- Reworked the opening around the Bell Hound and the missing ceasefire. Only the current warden has an entrance. Later destinations are farther apart and can use six entrance types.
- Reworked conversations around the missing hour, the current warden and completed tasks. Added 32 pixel portraits and distinct residents in each settlement and on the roads.
- Added two saved quest chains with medicine deliveries, a winged field miniboss, reports and rewards that scale with danger. The journal and compass track a selected job or the next story entrance, even without a random clue. Cleared arches point onward.
- Gave enemies attack sequences, visible warnings, recovery windows and animated deaths. Wardens pursue across the arena, guard between openings, add an attack at half health and trigger more frequent hazards.
- Crossfaded music on desktop and web. Expanded Godot and mobile browser tests for dialogue, quest progress, the route after the second boss, combat timing, journal controls and overlapping music fades.
- Shortened player attacks by a third, extended rolls to about eight metres and combined striking and nearby interactions on one button. Added white outlines and increased interaction range to 4.2 metres while keeping melee reach unchanged.
- Published a versioned enemy catalog for new frontier-v3 sectors. Added ranged rime beetles alongside biting beetles and charging wolves. Existing sectors keep their encounters.
- Added portrait conversations with selectable replies, menu fades and a death screen before returning to Lantern Vale. Added original exploration, battle and boss music with crossfades and tier-specific arrangements.
- Updated content and playtest guides and expanded backend, Godot and mobile browser tests for the new encounters, audio and controls.

- Added a compass, quest bearings and explored map flags. Increased walk and sprint speeds and blocked water outside paved crossings.
- Added weapon durability, saved tree damage, tool-specific chopping, automatic weapon switching on breakage and visible unarmed punches. Existing weapons start at full durability.
- Added original music and impact sounds, a saved audio setting and browser playback on the Wi-Fi playtest. Updated touch handling across death, scene changes and resizes, with regression tests for audio, menus and gameplay.

- Added an iPhone browser playtest with landscape controls, simultaneous movement and combat, a home screen icon and separate browser saves. A private home-network host serves the Godot export and the game API, and rebuilds the game after local pushes. Added mobile browser checks and setup instructions.

- Expanded the bag to 64 cells and the bank to 96. Weapons and shields use contiguous cells in both grids. Old inventories migrate on load.
- Added a skippable splash, title menu, settings, instructions, protected save slots and a return to the title from the bag.
- Added The Stolen Hours, evolving village stories, 10% boss leads, a journal and an endless series of gated encounters. The server places entrances in a spiral. Godot handles entry checks, off-map combat, shields, local progress and death.
- Sector acquisition publishes required Blender exports and biome data to MongoDB. Asset downloads check stored bytes against the approved catalog. Added coverage for publication, corruption, boss routing, offline play, menus and inventory migration.

- Death now returns the player to the starting sector at level 0, empty-handed. Banks protect a separate vault per slot. Added a limited bag, procedural weapons, recoverable overflow loot, migration of old inventories and updated project rules.
- New sectors average neighboring biome shares with signed variation and keep established edges. The backend publishes reviewed biome definitions and Blender models. Godot downloads only required files and verifies them for offline use.

- New sectors permanently inherit the first discoverer's level, bounded to 1–100. The backend and Godot support both legacy and frontier recipes, with Cypress Fen, three settlement layouts, varied roads and rare sunstones.
- Added charging wolves, stronger beetles, directional guard, timed parries, three-hit combinations, death costs and danger-scaled rewards. Mira offers a local bounty, healing supplies, weapon upgrades and armor reinforcement. Three fighting styles unlock at level two.
- Added four original Blender models, a content authoring guide, mixed-version terrain and persistence checks, and offline combat, trade and save tests.
- Documented very hard gameplay as a core design requirement in `AGENTS.md`. The first discovering player's level determines a new sector's permanent difficulty. The rule applies to newly generated neighbors and is separate from personal map exploration.
- Added an offline Godot world map for each playthrough. The traveler reveals nearby ground by walking, while prefetched areas stay hidden. Added map navigation, save compatibility and boundary tests.
- The Godot adventure now supports three local playthroughs with autosave, offline resume and recovery from an interrupted write. Harvests, opened chests, defeated enemies, inventory and progression persist independently of server recipes.
- Added sprinting, obstacle collisions, harvesting, sword and axe combat, dodge rolls, ember beetles, experience, equipment and crafting. The starter settlement includes a shrine, cottages, a ruined arch, winding paths, shallow water and a day/night cycle.
- Expanded the Godot exploration test to cover the path from chopping a tree and defeating two beetles to crafting a shell vest, respawning and reloading offline.
- Godot now opens a streamed 3D world with server-defined terrain, automatic sector discovery, local recipe and landmark storage, and offline travel through acquired areas. The fixed courtyard remains available for movement tests.
- A live Godot exploration test walks the player east and back against a temporary MongoDB world, checking that discovery adds only three sectors and preserves the original nine.
- Playable 3D Godot courtyard with original Blender assets, eight-direction movement, collisions and F2 API diagnostics. The game and UI render at 640×480 with integer scaling, antialiasing disabled and an orthographic camera that tracks in whole pixels.
- A backend world atlas with zoom, drag navigation, biome and elevation views, placement details and an explicit preview of missing coordinates.
- An optional temporary world for trying the backend locally without Atlas credentials or persistent world changes.
- Read-only world identity, statistics and boundary diagnostics APIs, a Godot acquisition response schema, and a backend roadmap and recovery guide.
- Automated browser and isolated MongoDB checks for discovery, restart persistence, asset downloads and damaged boundary data.

#### Changed

- Fixed the iPhone playtest startup failure on home-network HTTP links. Godot starts silently when the browser restricts AudioWorklet. Added browser coverage for both startup paths.

- Corrected the death reset to level 1 with zero XP. Existing level 0 characters resume at level 1 with their banked items intact.

- Godot now connects to port 43126 and checks database access through world statistics in the F2 panel.
- The backend development server now uses a fixed Godot API base URL of `http://127.0.0.1:43126`.
- Clarified that every completed task requires a commit and a verified GitHub push before the final response.
- The isometric camera shows four times as much ground. The courtyard now spans 64 metres, with taller maples, a human-sized traveler and clearer paths beneath the trees.
- The backend batches acquisition, validates immutable records and returns only the asset revisions referenced by the requested recipes. Missing or conflicting shared sites block affected generation.
- Typed Mongoose schemas validate backend world records and their storage keys before insertion.
- The courtyard uses an isometric orthographic view with screen-relative controls and whole-pixel tracking. Camera tests check equal axis lengths and movement direction.
- Project and backend instructions now require automatically committing verified task changes, pushing to GitHub, and reporting the result.

### 2026-10-31

#### Added

- Godot game project with a startup connection screen, configurable local backend URL (port 5175), and asynchronous JSON API access with request validation and recoverable errors.
- Game setup documentation covering API usage and the remaining acquisition, persistence, and gameplay work.
- Shared project instructions covering local gameplay, immutable world recipes, acquisition, offline availability, and component responsibilities.
- Backend foundation using SvelteKit 3, Svelte 5, TypeScript, npm, Sveltewind, and MongoDB Atlas through Mongoose, with private environment configuration and an explicit connection test.
- Backend acquisition API accepting only explicit missing coordinates, insert-only recipe and boundary-site storage, discovery-driven biome blending, stable landmark identities, and versioned fixture asset downloads.
- Read-only backend management map and recipe inspector, with an explicit action for generating missing quadrants.
- Backend API documentation and acquisition JSON schema for the Godot client.
- Backend unit, Atlas integration, and HTTP tests covering exact-coordinate acquisition, continuity, immutability, validation, assets, and restart persistence.
- Root and component changelogs, including initial changelog files for the game and frontend directories. Game and frontend applications have not been implemented.

#### Changed

- All existing AGENTS.md files now require a suggested Git commit message beginning with `fix: `, `feat: `, or `refactor: ` after completing work, without creating a commit.
- Project instructions now require updates to the root changelog and each affected component changelog, keeping component entries scoped to that component.

#### Fixed

- Backend oversized-request handling now discards excess bytes without cancelling the incoming stream, allowing a clean validation response instead of closing the socket.
- Backend production form origin configuration uses SvelteKit 3's `paths.origin`.
- Backend explicitly installs the icon dependency needed by Sveltewind's component exports.
