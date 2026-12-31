# Game changelog

Only game changes are recorded here. See the [root changelog](../CHANGELOG.md) for project-wide history.

## Unreleased

### 2026-12-31

#### Changed

- Move wolf bounty acceptance, reminders and payout into the opening conversation. Reserve paid weapon repairs for blacksmiths and remove the outfitter repair shortcut on desktop and mobile.
- Accept flat +2 danger for new sectors and preserve earlier levels. Fresh worlds now require level 3 to leave Bellmarch.
- Accept the new 10% sector danger curve alongside earlier saved levels.
- Credit each new lantern link to all accepted requests currently awaiting one, preserve the tracked route, and show compass guidance, next steps and revisit hints at shrines.
- Restored gathering while enemies are alert and added a separate combat pickup action for keyboard and touch.
- Moved town contacts indoors. Added a keeper beside each wilderness shrine who marks 3–10 scattered travelers without uncovering terrain.
- Replaced new shrine searches with personal requests for every resident. Chains draw from 20 objectives, save progress and scale coins and XP with length and danger. Existing shrine searches remain finishable.
- Enabled 3 Wood bridges along clear river and pond banks, including off-road locations. Raised the plank deck and walking surface together, retained existing crossings and added a separate Build button for anglers.
- Added six field quest stories at lantern shrines. Search three off-road areas, resume from the journal and return for coins and XP once per life. Added map search circles and nearby town directions in Fast Travel.
- Removed gameplay stack limits for resources, consumables, trophies, crystals and coins. Existing saves merge split stacks within each grid, and banks transfer the full quantity. Equipment retains its individual footprint.
- Added quantity entry and Sell all at outfitters, including a touch keypad, price preview and confirmation. Invalid quantities and failed payouts leave goods intact.
- Added a signed blacksmith in each town with a forge, weapon sales, repairs and a free worn axe for travelers without a carried weapon. Kit runs the Lantern Vale smithy.
- Reduced repeated work at locked sector boundaries by reusing map samples, Time Veil geometry and drawing commands. Map samples stay local to loaded chunks and refresh when bridges and gates change.
- Guaranteed one Echo per death and added one immediate Echo per Fallen defeat alongside elite XP. Version 11 saves receive credit for past wins and any shortfall below the lifetime death minimum, including spent Echoes in the calculation.
- Added permanent Echo upgrades for Attack, Defense, HP, Stamina, XP, Luck and Second Wind. Each save tracks its own death rewards, independent rank costs and purchases through the pause menu.
- Death now leaves a Fallen opponent with the former character's build at the death site or in the corresponding arena. Fighters react to attacks, guard, flank, evade and chain telegraphed strikes. Defeating one awards elite XP and retires it from that save.
- Removed automatic water crossings. Use three Wood at a river road to build a bridge in either direction. Decks update collision, terrain and the explored map and persist per save until death.
- Show the new world ID after a development reset and distinguish a blocked reset from a lost connection.
- Added a Godot exploration check that loads fresh server recipes, checks rock collision shapes due south of spawn and verifies the southern shrine is off center.
- Routed new roads through narrow ridge crossings and moved town lanes, map markers, travel, field posts and safe zones with the shrine. Added tests for 256 approaches.
- Show Development at the root URL served by the private tunnel bridge, in addition to keyed Wi-Fi links. Normalize outgoing API paths while keeping the existing save directory.
- Added **Development → Reset server sectors** to the debug title screen and private Wi-Fi playtest. The menu previews the world and sector count, defaults to Cancel and keeps previous saves available offline.
- Redrew all seven non-meadow harvestables with irregular pixel silhouettes, stepped shading and three variants each. Preserved the meadow oak, harvest progress, loot and collisions. Updated the environment skill and added a gameplay-scale lineup to the Godot galleries.

### 2026-12-30

#### Changed

- Replaced the straight biome split with a fade from every irregular edge. Mixed ground colors, vegetation, ice, lava and explored map colors now follow the same depth. Strengthened faint saved hues without modifying recipes.
- Added gold Time Veils, pass levels on the map and a travel check before payment. Entries require the destination level, up to the player cap. Mira and the road scout explain how to cross.
- Spread cottages along lantern-lined streets and moved quest directions with the doors. Kept outdoor zoom inside, added four furnished floor plans with seeded dimensions, and verified doors, collision and room previews.
- Applied stored sector hues to blended terrain, water, paths, natural props and the explored map. Added cedar and willow silhouettes, habitat-specific surface patterns and a [comparison sheet](docs/biomes.png). Updated the scenery gallery and the environment skill.
- Made cacti, ice formations, vents, pillars and ore crags harvestable. Added distinct wood, resin and fiber yields for trees. Preserved tool wear, partial hits, depleted sites and per-life saves. Documented where to get weapons.
- Added A line for tomorrow after the first boss. Robin sends the player to Jory for a hook and accepts wood and flax in exchange for a fishing pole and XP. The journal tracks each step. Death removes the pole. Added gameplay, reload and map color checks.
- Grouped river and pond strokes with the grass and paths. Added stepped water colors, animated glints, broken stone banks, plank crossings and matching explored map colors. Kept existing water, fishing and crossing rules.
- Rebuilt settlement and wilderness props with cached meshes, including the vault surround, cottages, stall, chests, supplies, pickups and biome formations. Added interior details and solid stacked crates. Kept verified bank and sun dais assets and existing placement identities.
- Updated six boss entrances, the arena and courtyard. Aligned scenery, creatures and effects to the world pixel grid, matched interaction outlines to cutaways and refreshed shadows when gates, trial items and loot appear.
- Added the environment skill, an asset audit, gameplay screenshots, a 36-family gallery and a graphical test comparing water, cartography and crossings for both road layouts.
- Added seven equipment slots. Worn gear frees bag space. Spare armor occupies multiple cells in the bag and vault, and replacing armor keeps the old piece. Older saves retain equipped gear and its upgrades.
- Added direct deposits of worn gear, repairs for the weapon in hand and keyboard and touch controls for managing equipment. Swaps that would overflow storage leave the original gear in place.
- Rebuilt all 32 resident models with the traveler's proportions, eye geometry, pixel shading and indoor ground shadows. Refreshed the portrait comparison, player galleries and inventory screenshots.
- Stabilized eye widths and compass directions during movement, enlarged the opening through foreground scenery and added regression tests for rendering and equipment.
- Reshaped the 3D traveler for a flatter face, shorter limbs, a red scarf and a readable armored silhouette. Enlarged the smallest trees and broke up grass, roads and shoreline edges with larger, irregular pixel clusters.
- Moved town residents inside signed buildings and routed quest markers to their doors. Enemies now spawn and stay outside the 34-metre town boundary. The two starter mantises live along the south and east roads.
- Moved recipe learning to the outfitter. Purchases use rarity-based prices and survive death. Kills award XP and a species trophy. Salvage selected trophies in the bag for shells or fangs, or trade a Warden seal for a shield.
- Refreshed the character galleries, gameplay captures and crafting guide. Added checks for indoor quests, safe towns, shop prices, duplicate purchases, trophy salvage and full bags.
- Added a shared terrain surface for movement, scenery and rendering with a 16 cm road cut, rolling ground, exposed turf edges, broken paving, animated water and banks. Kept collision, heat and ice rules intact.
- Added cached landscape meshes for stepped crags, pink tree crowns, roots, stumps, faceted stone, crystal clusters and inscribed standards. Batched flowers, reeds and grass per chunk and spread distant scenery creation over four frames.
- Matched the map to new meadow, woodland and marsh colors. Added directional indigo shadows across chunk edges, grounded shadows for villagers and leaping enemies, crystal glows, stepped sunlight, drifting leaves, sparks and foliage motion.
- Replaced the gameplay HUD with a native pixel typeface, equipment-aware portrait, segmented vitals, XP and durability strips, compass, objective, clock, danger and direct Stats and Skills buttons. Added grounding, seam and widescreen input tests.
- Read new danger levels up to 1,500,000 and retain legacy terrain. Added winding roads, sparse and dense outcrops, faceted mountains, collision at closed Voronoi borders and open directions on the map.
- Added an initially empty recipe book for field crafts, crystals and armor. Chests, enemies and quests teach recipes. Required jobs teach their own patterns. Saved knowledge survives death alongside the bank.
- Added 320 craftable armor patterns, eight material palettes and rolled attack, defense, HP, stamina and speed bonuses. Added keyboard and touch comparisons, replacement confirmation, save migration and checks for every pattern.
- Moved the world, lighting and outlines into a nearest-filtered viewport. Drew the HUD, [inventory](docs/inventory-1080p.png), map, dialog and floating markers at display resolution. Kept click and touch positions aligned through resizing, fullscreen and phone rotation. Added desktop checks for both 4:3 and widescreen layouts.
- Set the first level cost to 250 XP with a 150 XP increase per level. Limited XP to kills and completed quests. A basic Danger 1 kill gives 5 XP. Simple quests pay 50 basic kills, with larger payouts for extra steps, minibosses, vigils and warden trials. Updated offers, gate rewards and level progress.
- Made New game check the current server world before displaying slots. Continue and Delete save can open earlier worlds separately. Added checks for the 50-kill threshold, zero pickup XP, commissions, full bags, level limits and save isolation after a world reset.
- Rebuilt the 3D traveler with a large expressive face, short limbs, a scarf and swappable armor and weapons. The walk and sprint now use eight poses at 3.6 and 5.6 steps per second. Kept movement speeds, hit timing and dodge mechanics intact.
- Restyled 32 villager models, the wolf and beetle, cottages, trees, flowers, lamps, herbs, chests and courtyard. Added stepped shading, dark character edges, animated water and plank crossings. Kept white highlights for nearby targets.
- Set the camera to 21 pixels per metre outdoors and 30 indoors. Increased follow speed and made labels hide over the traveler. Updated development previews, movement and camera checks, Blender export options and [gameplay screenshots](docs/vale.png).
- Gave the traveler separate walk and sprint cycles at 2.2 and 4.0 steps per second, with heel lift, hip rotation and shoulder movement. Updated the Blender clothing, armor, shield and weapons. The playfield and Development previews now project the equipped silhouette onto the ground.
- Reworked the slash, thrust, spin, chop, punches, guard, hit reaction and fall. Sprinting dodges slide feet first. Other dodges use a tucked roll. Kept travel speed, hit windows, dodge distance, stamina costs and immunity unchanged.
- Added a [motion preview](docs/motion.gif), refreshed both eight-direction galleries and added checks for weapon alignment, ground clearance, dodging and falling.
- Added a Development menu (F4) with camera zoom and live, equipped walk and sprint previews. Reduced default cadence to 3.0 and 4.2 steps per second. Keyboard and touch adjustments leave movement speed, combat, cheats and saves unchanged.
- Added 65% to 400% camera zoom with a live preview in Cheats, keyboard shortcuts and touch buttons. Preserved pixel snapping, map zoom and saving.
- Gave new travelers a plain shirt, trousers, boots and empty hands. Kept existing inventory migrations and swapped clothing per equipped armor slot.
- Simplified small details in the player and weapon meshes. Added plain-clothes and armored gallery modes, a camera preview and regression tests for zoom, equipment and old saves.
- Rebuilt the knight, weapons and fitted gear in Blender. Added articulated arm and leg poses, shaded armor, a carried shield and an eight-view Godot gallery. Added checks for foot placement, equipment changes and grip alignment during combos.

### 2026-12-29

#### Removed

- Removed the Vesper Hollow trial and Broken Hours campaign, including their assets, menus and gameplay systems. Restored the original title screen and kept the F3 playtest tools.

#### Added

- Added the Vesper Hollow title screen encounter with a temporary character, four independently animated enemies, a winding path, a pond and the Meridian shrine. Players can retry or return to the title without accessing campaign saves.
- Added a Blender geometry generator, instanced vegetation, layered forest soil, moving light and mist, pixel cutaways around combatants, adjustable glow, daylight and camera shake, and a lighter Web rendering path.
- Added weapon trails that follow the melee sweep, enemy attack warnings, parries, elemental hits and defeat effects. Added a compact HUD and touch layout, gameplay captures and a desktop benchmark with regression checks.

#### Changed

- Gave Vesper Hollow its own 17-pixel-per-metre camera and a painted forest observatory with a traced walkable perimeter, lantern pools and water glints. Added depth outlines, shadow hatching and more detail on the guardians.
- Adapted the supplied Zagreus turnaround into jointed Blender parts with separate run, guard, dash and attack poses. Aligned the weapon with the swing and added short input buffering, limited forward target assistance on release, two dash charges, hold-to-sprint, dash strikes and a touch Dash button.
- Shared the melee sweep between the trial and campaigns while preserving the campaign roll. Added movement, timing and boundary checks, gameplay captures and an eight-second movement clip.

### 2026-12-28

#### Changed

- Added temporary cheats in Classic and Broken Hours with F3 and touch controls. Players can change movement speed, switch off damage and stamina costs, grant levels and separate training points, spend them or master all 60 skills. Tests checkpoint the slot, pause saving and preserve the original discovery level.
- Added a title-screen world switch with separate slots, a four-act campaign with two endings, returning characters, branching missions, local town changes and continued play after the finale.
- Added biome hazards and exploration rewards, discovered map markers, district services, six puzzle chambers with guards and socketed caches, and seven Chronos powers for desktop and touch. Preserved Classic saves and generation.

- Added a live FPS counter to the lower-right corner during play. The location panel now shows the sector name above its town or biome.
- Replaced grid labels with stable place names on the map, compass, travel screen, waypoint notifications, journal, boss gates, NPC clues and terrain error messages. Added names for the early story route and a deterministic naming system for the rest of the world. Existing saves, map discovery and server recipes keep their addresses.
- Added checks for unique sector names, long labels and offline destinations. Isolated the fare checks from random wildlife near the eastern shrine while retaining the combat restriction test.
- Added fast travel between lantern shrines visited during the current life. The map marks linked shrines and lists fares and destination levels. Travel checks combat and local terrain before saving the charge and arrival together. Unexplored ground stays hidden.
- Added zero to five sockets by weapon rarity, five craftable crystals, colored swing trails, poison, cold and branching lightning. Crystals work alongside rolled elements and upgrades. Players can extract, refit, sell and bank them.
- Added keyboard, mouse and touch controls for both menus. Expanded gameplay checks for offline travel, payment failures, death, vaults, old saves, crystal effects and kill rewards.
- Added shoreline fishing with a visible float, a timed reel and eight edible, tradable catches. Each of the 64 roaming species now drops a distinct trophy. Added elite trophies and recovery for full bags.
- Added five craftable armor pieces that appear on the traveler. Preserved existing shell vests and reinforcement. Bag and vault sorting now consolidates stacks and keeps the selected weapon equipped. Separated stat spending from the skill trees on desktop and touch.
- Increased sprint speed from 8.6 to 15.5 m/s at the existing stamina drain. Kept rolling unchanged.
- Added furnished cottage interiors, conversations with household residents and a closer indoor camera. Built 32 Blender villagers to match the portrait atlases, with counters only for outfitters. Saves made indoors resume outside the door.
- Added a villager comparison gallery and gameplay checks for fishing, equipment, sorting, house visits, drops and sprint efficiency.
- Applied the shared 50% to 0.01% rarity curve to eight roaming species per habitat. The game loads the seven non-forest rosters from verified catalog packs and keeps nest, loot and sector difficulty keys stable.
- Built six articulated Blender animals with distinct pursuit, attack, evasion and recovery patterns. Added a woodland field guide, combat checks and a 100,000-nest distribution test.
- Moved Mira's gold-collared wolf to the woods 132 metres west of the shrine. Updated quest guidance, species-specific contracts, starter shell encounters and explored map colors while preserving the shared recipes.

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
- Added offline checks for all commissions, material ranks, trading, save recovery and road clearance. Updated the gameplay tests, player guide and mobile screenshots.

- Replaced automatic stat gains and level-up refills with player spending. The Skills screen has four branching trees, 60 skills with three ranks each, prerequisites, previews and bulk stat purchases. The new save format keeps previously purchased stats and skills at their original cost.
- Added large XP awards, gear validation and HUD support through level 1,000,000. Capped the growth of coin piles and sale offers to fit the finite inventory. Added progression and save checks through level 100,000 and purchase tests for every rank.
- Gave each habitat one fixed color per sector across the terrain, foliage and explored map. Preserved the single float, Voronoi boundaries and proportional split. Verified all 64 base colors and refreshed the gameplay guide and screenshots.

- Expanded the world and title landscape to fill the display while keeping the 640×480 interface centered. Adjusted terrain streaming, lighting, outlines, transitions and pointer coordinates for wider views.
- Removed the camera-based movement limit. Added faster whole-pixel tracking and regression tests for sprinting and rolling during camera stalls.
- Moved the control strip into Menu → Controls with separate touch and keyboard guides. Added F1, clickable Back buttons, Backspace navigation and protection against accidental strikes when resuming. Updated the phone screenshots.

#### Added

- Added F11 and Alt+Enter fullscreen shortcuts, browser controls and iPhone Home Screen guidance. Shift toggles sprint while right click still guards and the touch stick still sprints at its rim.
- Added a timing meter for slash, thrust and spin. Early taps invalidate a follow-up. Tested attack reach, rear hits, timing and interruptions.
- Rebuilt the Ember beetle and wolf with articulated Blender models. Added distance-based walking, varied patrols, zigzags, flanks, charge lines and alternating attack sequences. Preserved story encounters and saved nest keys and skipped archived creature downloads.
- Requested browser storage sync after deleting a save and documented the new controls and archived roster.

### 2026-12-27

#### Added

- Added title-screen deletion and overwriting for occupied and unreadable slots, with Cancel selected by default and an explicit warning about the vault. Refreshed Continue after deletion and verified both replacement copies, interrupted recovery and isolation in disposable slots.
- Added four illustrated scenes with accounts from Orrin, Vale, Nell and Mira, existing music cues and optional animation. Added keyboard, mouse and touch navigation, skip and replay from How to play. Continued saves and respawns bypass the opening. Updated the play guide and screenshots.

- Built 256 original roaming models in Blender across 32 body plans, with 32 species per biome. Added verified mesh loading, local habitat checks for spawning and pursuit, four-move sequences, timed impact warnings, eight hit effects and an [illustrated field guide](BESTIARY.md). Tested each model, attack sequence, hit area and dodge.
- Added frontier-v6 support and one area-based split per mixed Voronoi sector. Ground, scenery, wildlife and map now use the same habitat. Continuing older saves recolors only known land and can download matching wildlife without replacing existing recipes. Added coverage for four-sector routes, mixed-version seams and offline play.

- Rendered eight habitats in eight palettes with blended terrain, chart colors, local wildlife, ice, tiled ruins and glowing lava. Added original Blender models for cacti, spires, vents, columns, crags and berries. Preserved older chart codes and offline access.
- Added one stat and one skill point per level, twelve linked skills, older-save credit, spending checks and per-life reset. Added keyboard and touch controls for Skills, Recipes and stamina berries.
- Accelerated movement and swings, buffered attacks and rolls, allowed dodges during swing recovery and reserved sprint stamina for a roll. Replaced enemy action words with animated warning and opening rings.
- Added eight wild resource tiers, halving weapon grades, reach, speed, stamina and damage bonuses, three elements, consumables, field repairs, honing, awakening and a lamp wick quest. Saved rolled and crafted properties in the bag and vault.
- Added gameplay screenshots and tests for region sampling and seams, rolling through recovery, prerequisites, save migration, crafting, rewards and rarity boundaries.
- Used Voronoi cells for sector borders, acquisition, danger and the exploration map. Added wilderness without town services, local habitat changes, firs, amethyst and four new Blender creatures with distinct attacks and roadside spawns.
- Added sale quotes, confirmation and weapon repairs to outfitters on desktop and touch. Showed the shell vest recipe and upgrade costs. Added mobile and gameplay coverage for inventory transactions.
- Gave the Bell Hound a visible opening objective, witness accounts and a key tied to Mira's bounty. Added six entrance designs and their encounter patterns, hid inactive gates and moved unclaimed shields to lantern shrines.
- Documented trading, crafting, the story route and habitats with gameplay captures. Tested both sides of Voronoi boundaries, the route east and cached play.
- Gave each resident a persistent identity and a name tied to one location. Added roadside couriers, medics, miners and scouts, 32 painted pixel portraits, chapter-specific accounts of the war and dialogue that responds to completed tasks.
- Added The torn satchel and The missing patrol, with chained handoffs, a diving Ashwing, scaled coin and XP payouts, a sunstone reward for the hunt and saved task tracking. Added journal selection for the compass and updated the illustrated play guide.
- Routed the main objective to each next entrance independently of random whispers. A cleared arch identifies the next gate and sector, including the lift after the Cinder Regent.
- Added timed bite, leap, flank, rush, volley, burrow and dive sequences with impact markers, counterattack windows and death animations. Wardens stay engaged throughout the arena, guard outside openings, limit damage per opening and extend their attacks at half health.
- Added 1.65-second music crossfades in Godot and the phone player. Expanded gameplay tests for residents, quest order and saves, boss progression, attack patterns, recovery and death.
- Shortened swing times by 33% and extended the roll to about eight metres with 0.38 seconds of damage immunity. The main button now attacks or performs the nearby action. Increased interaction range to 4.2 metres and kept weapon and fist reach unchanged.
- Added two-pixel white outlines to the traveler, villagers and enemies, with four-pixel highlights for nearby interactions and enemies in striking range.
- Loaded verified enemy profiles for frontier-v3 sectors and added rime beetles that retreat and fire three ice shards. Existing sectors retain their original encounters.
- Added blinking portraits, speech bubbles and selectable replies for the four villagers, including story, warden clues and Mira's shop. Menus fade between states. A death screen explains the loss of carried gear and return to level 1.
- Added crossfades between the town, wilderness, fight and warden scores for desktop and web. Four original boss themes supply distinct arrangements for later tiers. Updated gameplay tests, playtest screenshots and the content guide.

- Added a compass and objective arrow with flags on explored terrain. Increased walking to 4.5 m/s and sprinting to 7.5 m/s. Aligned river and pond collision with visible water and paved crossings, including recovery for older saves in water.
- Added durability to the HUD, bag and vault with migration for existing weapons. A tree takes six axe chops or eighteen sword cuts. Partial cuts persist. Broken weapons free their grid cells and switch to another weapon or fists. Added a punch animation and a touch label for unarmed attacks.
- Added an original looping theme and combat and tree impacts. A saved setting controls audio. The web build starts playback on a gesture without requiring AudioWorklet. Updated touch coordinates and pointer release through respawn and viewport changes.

- Added a single-threaded web export, landscape phone layout, hourglass shortcut icon, virtual stick and touch controls for combat, exploration, inventory, banks, maps, conversations and menus. The web client connects through the playtest URL and stores its own saves in the browser.

- Added an animated hourglass splash, illustrated title, New game, Continue, saved display settings, How to play and a way to save and return to the title.
- Expanded the bag to 8×8 and vault to 12×8. Added multi-cell equipment, item icons, shield defense, contiguous placement and migration for full older inventories.
- Added The Stolen Hours, four villagers' changing accounts, a 10% chance per villager to record a boss lead, journal paging and offline access to downloaded encounters.
- Added cave, grove, lift and well entrances at server-selected arches, quest, item and riddle checks, off-map fights with marked hazards, shield rewards and return travel. Added tests for title navigation, saves, clues, gates, arena combat and death.

- Added a 4×4 inventory with stack limits, equipment selection, confirmed discard, a 6×4 bank vault per slot and migration of old saves. Death clears the current life and returns the player to sector (0, 0) at level 0 with the vault intact.
- Chests and enemies roll weapon type, damage, stamina, swing time and rank. Full bags leave unclaimed rewards available. Added tests for carrying limits, banking, equipment and death recovery.
- Godot blends neighboring biome shares and loads reviewed terrain definitions and Blender models on demand. Added digest verification, asset-only repairs, offline checks and content authoring instructions.

- Godot sends a bounded level on discovery and reads the permanent danger level from local sector recipes. Added Cypress Fen, cypress trees, settlement variants, road bends, rare sunstones, map support and a biome and asset authoring guide.
- Added wolf charges, stronger beetles, directional blocks, timed parries, attack combinations, scaled enemy stats and rewards, and a 25% death cost on coins and current-level XP.
- Mira's stall offers a village bounty, herbs, weapon forging and armor reinforcement. Each slot tracks quests, fangs, sunstones, weapon rarity and a choice of three level-two fighting styles.
- Added four Blender models and expanded tests for offline danger, mixed content, road continuity, combat timing, trade, progression, legacy saves and slot isolation.
- Press M to pause and view a north-up world map with terrain, landmarks, player position and facing. Pan, zoom, recenter and view coordinates for visited sectors.
- Each playthrough saves its own explored ground offline. Earlier saves begin charting at the traveler's saved position. Tests cover map controls, independent slots, legacy saves, sector boundaries and negative coordinates.
- Three independent local save slots track position, facing, time, stats, equipment, inventory and permanent object changes. Autosave, manual save, last-slot resume and alternating checksummed snapshots support offline play and recovery.
- Added sprinting, idle and movement poses, collisions, interaction prompts, falling trees and stumps, herb gathering, chests, shrine rest and respawn.
- The traveler can swing a sword or axe, dodge and fight patrolling ember beetles. The combat system tracks stamina, health, attack warnings, knockback, damage immunity, loot, XP and level bonuses.
- A native 640×480 HUD and inventory show health, stamina, XP, region, time, playthroughs and gear. Two shells and three wood craft a protective vest.
- Eight new Blender models, stronger biome colors, animated shallow water, village paths, cottages, a ruined arch and changing daylight with lamp and window lighting.
- Added a guide to controls and local saves. The exploration suite now tests independent timelines, harvesting, both weapons, crafting, death, offline reload and interrupted save recovery.
- F5 opens an explorable world with rolling hills, blended biomes, seeded scenery, paths and verified landmark markers. A moving window loads up to 25 nearby chunks and preserves whole-pixel camera movement across origin shifts.
- The game caches recipes and verified landmark bytes locally, requests missing neighbors on sector entry, and supports offline traversal, mist at unavailable boundaries and manual retry with R.
- The live exploration suite now drives the main scene and verifies client terrain seams, repeatable reloads, offline restrictions, changed world identity and asset recovery. The standalone courtyard shares its player, camera and diagnostics with the main scene.
- Quadrant coordinate and missing-neighbor calculations, read-only world statistics and diagnostics, and a temporary-world integration test that crosses the 800-metre boundary, backtracks and verifies all twelve recipes and 301 boundary samples.
- A playable 3D courtyard with eight-direction movement, collisions, an animated traveler, and a cutaway for foreground obstacles.
- Blender source and six original low-poly GLBs with vertex colors and stepped lantern lighting.
- Checks for viewport scaling, camera movement, wall collisions and the diagnostics overlay at 30 and 60 fps.

#### Changed

- Fixed the web startup crash when AudioWorklet is unavailable. The game selects Godot's silent driver on home-network HTTP links and preserves normal audio on supported secure origins.

- Death now restores level 1, zero XP and full health and stamina. Old level 0 saves advance to level 1 on load while retaining their items and any health or stamina deficit. Added checks for both recovery snapshots and old saves.

- Updated the default API port to 43126. The F2 connection test checks world storage and displays sector count and area when connected.
- Doubled the orthographic camera span to 40 metres and the courtyard width to 64 metres. Extended terrain and forest scenery beyond the walls.
- Rescaled the traveler, lanterns and collisions, rebuilt the maple model with taller trunks and wider crowns, and widened the canopy cutaway to show the road ahead. Tests now check zoom, model scale and the longer route to the perimeter.
- The courtyard uses an isometric orthographic view with screen-relative controls and whole-pixel tracking. Camera tests check equal axis lengths and movement direction.
- The game and UI render at 640×480 with integer scaling and antialiasing disabled. The elevated orthographic camera steps one native pixel at a time per axis.
- F5 opens the courtyard and F2 toggles the existing API connection test.

### 2026-10-31

#### Added

- Godot 4 GDScript project with a runnable startup scene and a read-only API connection test.
- Configurable backend connection defaulting to port 5175, with asynchronous asset-manifest, recipe-read, and explicit-coordinate acquisition methods, input validation, timeouts, and structured errors.
- Setup and API usage documentation, including the boundary between transport and future local acquisition/persistence systems.
- Initialized the game-specific changelog. No Godot application has been implemented yet.
