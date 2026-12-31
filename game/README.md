# World War Time — Godot client

[Dawn Meadow](docs/dawn-meadow.png) · [Lantern Vale](docs/lantern-vale.png) · [Night in the woods](docs/dusk-forest.png) · [Movement and combat](docs/motion.gif)

[Title screen](docs/title.png) · [Prologue](docs/intro.png) · [Talking to Mira](docs/talk.png) · [Journal](docs/journal.png) · [Bag and vault](docs/bank.png) · [The Sunken Belfry](docs/boss.png)

Start the [local backend](#local-backend) for first discovery. Open `project.godot` in Godot 4.7 (tested with 4.7.2) and press **F5**. Click or press a key to skip the hourglass splash. Choose **New game** to start in an empty slot or confirm an overwrite. **Continue** resumes an existing adventure. See [local saves](#local-saves) before replacing or deleting a slot. The title menu accepts mouse clicks or the arrow keys and Enter. **Settings** remembers fullscreen and menu motion. **How to play** lists the controls. During play, click **Menu → Controls** or press **F1** and choose **Controls**. Click **Back** or use **Backspace** to step back through menus. Browsers can use Escape to exit fullscreen. Move with **WASD** or **arrow keys**. Hold **D + S** for east or **D + W** for north. **F2** toggles diagnostics. **R** retries interrupted discovery. Open `scenes/courtyard.tscn` and press **F6** for the standalone movement sandbox.

## Development

On the title screen, choose **Development → Reset server sectors** in a desktop debug build or the private Wi-Fi or owner-only tunnel playtest. Review the server world ID and sector count. **Cancel** is selected by default. Choose **Reset all server sectors** to clear the active map for everyone using that database, then **New game** to generate the starting neighborhood. Starting a new slot alone reuses the server’s existing sectors. To test a new road generator from the starting town, reset the server world first. Existing saves, vaults and maps stay on the device. Use **Continue** to play in previously cached areas of an older world. The new pixel art also appears in existing worlds without a reset.

Open **Menu → Development** or press **F4** during play. The game pauses while two live previews show your current outfit and equipment. Use the arrows and Enter, click a button or tap it. **Resume** applies the current settings in play. Adjustments last until you return to the title or close the game. They leave the save and any active cheat test alone.

- **Walk** starts at 3.6 steps per second and **Sprint** at 5.6. Adjust either by 0.1 or 0.5 steps per second, from 0.5 to 12.0. **Reset** restores just that gait. The animation slows for partial movement. The settings leave travel speed, stamina, roll duration and attack timing unchanged.
- Choose **Camera zoom** or press **Z** to see the playfield. Adjust the camera by 5 or 25 percentage points from 65% to 400%. **Reset** restores 100% (21 pixels per metre indoors and outdoors). **Back** returns to the previews. While playing, **+** and **-** adjust by five points and **0** resets. The map has separate zoom controls.

![Walk and sprint previews with touch controls](docs/development.png)

[Camera preview at 200%](docs/zoom.png)

## Temporary cheats

Use **Menu → Cheats** or press **F3** during play. Tap a button or use the arrow keys and Enter. **Resume** returns to the game with your changes active.

![Testing a level 101 character in mobile WebKit](docs/phone-cheats.png)

- **No damage** blocks hits, traps, burns and hot ground. You can still practice guards and parries.
- **Infinite stamina** refills stamina and stops drains from movement, actions and enemy siphons.
- **Move speed** sets a multiplier from 0.5× to 5× for walking, sprinting and moving while guarding or attacking. The multiplier leaves rolls and attack timing alone.
- Use the **Level**, **Stat points** and **Skill points** rows to add 1 to 100,000 at a time. Each added level also grants one of each point. Level caps at 1,000,000. **Spend stats** and **Spend skills** open the normal screens. Back returns to Cheats. **Max all skills** instantly learns all 60 skills at rank 3.

The game saves a checkpoint when you start a test. As long as the **TEST • NO SAVES** indicator is on, all character progress, including vault changes and deaths, stays in memory. Switching off both toggles keeps the test active. Choose **End test → Confirm restore** to reload the checkpoint and resume saving. Switching slots, returning to the title or reloading also discards the test. Inside a building, the checkpoint uses the usual surface return point.

Exploration can still create permanent sectors on the server. The server receives the level from the checkpoint for those requests. The local map rolls back with the character.

To run the isolated checks, start a fresh disposable demo with `npm run demo` in `backend/`, set `WWT_API_BASE_URL=http://127.0.0.1:43128` and run `godot --headless --path game --script res://tests/cheats.gd` from the repository root.

## Playtesting on iPhone

![Landscape playtest in mobile WebKit with side controls](docs/phone.png)

Tap **Menu** below the sector name to pause. Choose [Controls](docs/phone-controls.png) for the touch guide, **Back** to return to the menu, then **Resume** to play.

Tap the title screen to start the music. Music changes overlap for 1.65 seconds as the new track comes in. **Settings → Music and effects** toggles the score, combat impacts and chopping sounds. The browser plays the same clips as the desktop game without requiring AudioWorklet on the home-network link.

The town theme gives way to exploration music outside the village. Alerted enemies bring in battle music, with a short delay before it fades back. The first four wardens each have an original theme. Later tiers combine parts of those recordings in a sequence determined by the tier.

Use the [home-network playtest host](../backend/README.md#home-network-playtest) on the development PC. Open the private link in Safari on the same Wi-Fi. Rotate to landscape and tap **New game** and an empty slot. Tap **Full screen** beside the title or map. Where Safari cannot expand the page, use **Share → Add to Home Screen**, enable **Open as Web App** if offered, and launch the icon. Use the same launch method and address each time to keep your browser save available.

- Drag the left stick to walk and push it to the edge to sprint. Face an enemy and tap **Strike**. Tap once on each **NOW** prompt to chain a thrust and spin. Hold **Guard** to block or tap **Roll** to evade.
- The main button changes to **Talk**, **Chop**, **Gather**, **Open** and other actions as you approach. An enemy in your swing takes priority. In a conversation, tap the reply you want or use the arrows and **Select**.
- Tap a bag item or an equipped slot, then **Equip / use** to equip or remove it. At a bank, select a cell in either grid or an equipped slot and tap **Move**. **Drop** asks for a second tap.
- Open **Map** to drag the map or use the zoom and center buttons. **Journal** opens collected clues. Use the numbered buttons for shops and riddles.
- **Bag → Title** saves before you leave. Safari holds its own playthroughs and cached sectors in browser storage. Clearing site data or changing origin can make that progress unavailable. Keep the PC running to open or reload the game and discover new ground.

Godot exports a single-threaded WebGL build. The world fills the canvas. Touch controls overlay the extra scenery at the sides, leaving room for the centered menus. The web build uses the page's own API base. Windows retains the existing keyboard, mouse and port 43126 defaults.

## Exploring the world

A new playthrough starts six metres south of the lantern in Lantern Vale, a town in **Bellmarch**. Continue highlights the last active slot. Press **T** in the bag to save and return to the title. The first visit requests a 3×3 neighborhood. Starting the game and exploring can permanently create missing server recipes. Complete neighborhoods load from disk. Missing boss definitions are fetched separately. Walking east into **Orchard End** with the first nine sectors cached requests only the three new sectors along the eastern edge.

Recipes and verified content live under `user://worlds/`, grouped by backend URL, world identity and schema. The reader supports prototype-v1 and frontier-v1 through frontier-v6. New sectors use server-authored biome and enemy definitions and download bank meshes only for towns. Sectors with a relic also use a downloadable pedestal. A damaged or missing asset can be downloaded independently. An unexpected server world identity stops new discovery and preserves existing local content. On the first visit after the wildlife update, connect to fetch any missing habitat packs. Fully cached ground remains playable offline. Mist marks missing sectors. Reconnect and press **R** to continue. Player position, inventory and timeline changes are outside this cache.

Each sector you walk through is a Voronoi cell. The closest sector site determines your location, danger and the neighborhood to acquire. The map draws the same irregular boundaries. Underneath, the server still stores 800-metre squares so every cached recipe and placement keeps its address. A moving 5×5 window of 32-metre chunks draws the terrain. Nearby chunks share an integer origin to keep movement precise far from spawn.

Every resident offers a personal request. Town residents live inside the houses. In wilderness sectors talk to the keeper beside the lantern to mark 3–10 travelers on your map. The **!** marks show their approximate positions without revealing terrain. Previously accepted shrine searches can still be finished.

Track a request in the journal with **L**. Only the current step advances. Field actions count anywhere while tracked. A new lantern link counts for **every** accepted request currently asking for one, even when tracking another quest. Return to the person who asked for help to hand over requested supplies and collect payment. Danger 1 offers 1–3 steps. The limit increases by one every two danger levels up to 20 distinct objectives. Fishing enters the pool once you have a pole. At Danger 1, one step earns 250 base XP, two earn 300 and three earn 350.

| Theme | Possible objectives |
| --- | --- |
| Defense | Thin a pack, fight at night, parry twice, land a combo finisher, fight unarmed, hit with an axe |
| Wilderness | Gather three plants, fell a tree, build a bridge, catch two fish |
| Workshop | Make a bandage, craft armor, repair a weapon, salvage a trophy |
| Relief | Treat an injury, sell goods, supply wood, supply herbs |
| Exploration | Link a new lantern, cross a sector boundary on foot |

During combat use **Z** or tap **Pick up** to gather, open a chest or collect loot while keeping the attack button available. An enemy outside striking range no longer blocks the normal pickup action.

Bellmarch always contains Lantern Vale. New towns appear two sectors out, then every three steps farther from home (count north/south plus east/west distance). Extra towns cover blocked inward roads. Fast Travel lists a direction and level for an unlinked town when a direct road leads there. Existing towns stay put, including those acquired before you visited. The 34 metres around a town shrine are safe from enemies. Door signs identify the shop and the residents who give quests. The lantern, trails, scouts and occasional sunstones also appear in the wilderness. Roads end at the water. Chop an oak or cedar for **3 Wood**, approach a clear riverbank or pond edge anywhere, then tap **Build** or press **B**. Walk up and over the arched planks to cross. The bridge appears on the explored map and remains in that save until death. With a fishing pole, the main action stays available to cast. An in-game day lasts eight minutes of play. See [Adding world content](CONTENT.md) for biome, model and versioning details.

The upper-right panel shows the current sector name above the local town or biome. The lower-right counter shows the frame rate in frames per second (FPS) while playing. [See the gameplay screen](docs/bellmarch.png).

**Danger** shows the stored sector level. A fresh world starts at danger 1 in Bellmarch. Elsewhere, newly generated sectors take the discovering player's level plus 2. At level 1 the eight neighbors are danger 3. At level 6 new sectors are danger 8. The server locks danger on first generation, including prefetched neighbors, up to 1,000,002. Previously generated sectors keep their danger across visits, deaths and new saves.

### World map

Press **M** during play to pause and open the north-up map. The arrow shows the traveler's position and facing. Pan with **WASD**, the arrow keys or a mouse drag. Zoom with **+** and **−** or the mouse wheel. Press **Space** to center on the traveler. Click **Back** or press **M** or **Backspace** to return to play.

In the isometric view, north is up-right and east is down-right. The gold needle points toward the current objective. Follow it to Mira, the wolf den, a reward or a known gate. The map adds a labeled flag only when you have charted the local destination. The bearing is a straight line. Bring three Wood to build a bridge at a clear river or pond bank.

Each slot charts terrain within roughly 26 metres of the traveler in two-metre cells. Entering a sector starts charting its nearby ground. The rest stays hidden until you explore it. [Zoom out to see the names of sectors you have entered](docs/sectors.png). Your current sector appears in mint. A quest can mention a distant place without revealing it on the map. The map records paths, water, biomes, houses, shrines and the current boss entrance as you discover them. Opening or panning the map never requests recipes.

[Sector names](scripts/sector_names.gd) stay the same across slots, deaths and offline visits. Their internal addresses still identify cached terrain, quests and discoveries. Map history lives in the playthrough's local saves and stays available offline, even for distant areas. A save made before the map existed begins charting at its saved position. Previously downloaded sectors are shared across slots and cannot establish where that traveler walked.

### Fast travel

Walk within 4.2 metres of a lantern shrine to link it. Try the lantern just north of your starting position, then find one in another sector. Each sector has a shrine near its center. Gold shrine diamonds turn mint when linked. Track a lantern request to point the compass at the current sector's unlinked shrine. Rest or open Travel beside it to check progress. Revisiting a mint diamond cannot earn another link. Links belong to the current life in this save slot. After dying, visit the lanterns again.

Choose **Map → Waypoints** or press **F** to review linked destinations, their levels and fares. To depart, stand by a linked lantern outside combat, choose **Travel**, select a destination and confirm with **Travel** or **Enter**. Rest remains available as a separate interaction. A trip costs 3 coins plus 2 for every 800 metres of straight-line distance, rounding the distance up. One sector east costs 5 coins. One east and one north costs 7.

Travel works offline when the destination and its surrounding sectors are fully cached. Missing terrain or a failed save cancels the fare. The trip reveals no terrain between the two shrines.

![Linked shrines with danger levels and fares in a test save](docs/waypoints.png)

## Your first playthrough

Three strokes of the bell were supposed to end the war. Only two rang. In the [illustrated prologue](art/prologue.md), Orrin, Vale, Nell and Mira tell you what happened in Lantern Vale. Your first lead is Mira’s wolf bounty. Enter the [shop northwest of the starting shrine](docs/outfitter.png).

Tap the picture or **Next**, click, or press **Enter**, **Space** or **→** to advance. **Back** or **←** returns to the previous scene. **Skip intro** or **End** goes straight to play. The game waits for you on each scene. Turn off **Menu motion** to remove the animated effects.

The prologue plays on a new adventure, including when you switch to an empty slot from the bag. Continuing or respawning skips it. Select **How to play → Watch intro** on the title screen to replay it without changing a save or contacting the server.

The traveler uses flat colors and larger pixels. A thin dark outline separates villagers and enemies from the scenery. Objects and villagers within 4.2 metres get a four-pixel white outline. Floating labels hide when they would cover the traveler. Enemies get the thicker line when their bodies are within the next attack's arc and reach. A common sword or axe reaches 3.45 metres, rare drops reach up to 4.43 metres and fists reach 1.9 metres. The near edge of an enemy counts, so a common blade can touch an ordinary foe centered about 4.13 metres away. The button names the nearest interaction when no enemy is in your swing.

Open the red chest with gold trim just right of the shrine. Each town has one per life with coins, healing herbs, two berries and a guaranteed sword or axe. Its stats and type are rolled once. Press **Q** or tap **Switch** to equip it, or select it with **I** and **Enter**. Enemies drop trophies. For a replacement, visit the building marked **Blacksmith**. Buy the shell vest pattern for 3 coins from Mira in the shop northwest of the shrine. Approach the maple just above and left of the starting spot. Press **J** or tap **Chop**, allowing each chop to land. An axe takes six hits and a sword takes eighteen. A fallen tree gives three wood. Follow the south and east roads about 42 metres from the shrine to find two Straw mantises outside town. Parry the bite or sidestep the bite and roll away from the marked leap. Strike when the mint ring pulses. Each drops a mantis blade. Select a blade in the bag and use it to salvage one shell. Repeat for the second blade. Press **I** and then **C** to turn the wood and both shells into a vest.

| Input | Action |
| --- | --- |
| F11 or Alt+Enter | Toggle fullscreen from any screen. The desktop game remembers the setting |
| WASD or arrows | Move |
| Shift | Toggle sprint. The HUD shows **RUN** while enabled |
| Space | Dodge about 8 metres with brief immunity. Slide when sprinting or roll otherwise |
| J or left click | Attack or perform the indicated action. Time follow-ups to the mint band |
| K or right click | Hold to guard against frontal attacks. Press just before contact to parry |
| Q | Cycle through weapons in the bag |
| WASD or arrows in a grid | Select a cell |
| Tab in the bag or repair shop | Switch between carried and equipped gear |
| Enter or E in the bag | Equip or remove gear, or use a consumable |
| Delete twice in the bag | Discard the selected stack. Another key cancels. |
| Tab at a bank | Switch between bag and vault |
| G at a bank | Select worn gear to store directly in the vault |
| Enter or E at a bank | Deposit or withdraw the selected item or stack |
| E | Optional shortcut for the nearest interaction |
| Arrows and Enter, 1–4 or click | Choose a reply in a conversation |
| L | Read the field journal, or talk to Mira at her shop |
| Left or Right in journal | Turn the page |
| T in inventory | Save and return to the title |
| 1–4 at a blacksmith | Buy a sword, buy an axe, request a free worn axe or repair a weapon |
| 5 or 6 at an outfitter | Sell items or repair weapons |
| 7, 8 or 9 at an outfitter | Order materials, buy recipes or trade a Warden seal for a shield |
| 1–4 at Mira's shop | Accept or collect the bounty, buy an herb, improve the equipped weapon or reinforce armor |
| B in inventory | Switch fighting style from level 2 |
| H / V | Use an herb for 35 HP or blue berries for 55 stamina |
| U / P / G / R in the bag | Open Stats, Skills, Armor or Recipes |
| O in the bag or bank | Sort the selected grid |
| X in the bag | Enhance the equipped weapon or remove a crystal |
| M | Open or close the world map |
| F | Review waypoints and travel from a linked lantern |
| F1 | Pause or resume. Choose Controls for the keyboard and mouse guide |
| F3 | Open or close temporary cheats |
| F4 | Open or close Development to tune camera zoom and walk or sprint cadence |
| Backspace | Go back without leaving fullscreen |
| I | Pause and open or close the inventory and playthrough menu |
| C in inventory | Craft and equip the shell vest for five extra defense |
| 1, 2 or 3 in inventory | Save and switch playthroughs |
| F5 while playing | Save immediately |

A base sprint covers 15.5 metres per second for 10 stamina. Running eight metres costs about 5.2 stamina on open ground. Press **Space** or tap **Roll** while sprinting to slide feet first. Otherwise the traveler tucks into a roll. Both dodges cost 23 stamina before upgrades and grant the same brief immunity.

### Fishing and visiting houses

Defeat the Bell Hound, then speak to **Robin** inside Mira's shop in Lantern Vale. Accept **A line for tomorrow**. Ask **Jory** in town for the missing hook. Return to Robin with **2 wood and 2 flax** for the pole and quest XP. The hook and pole are quest tools tracked for this life without using bag space. Death resets the quest. Use the journal to switch between the hook and the satchel if both need Jory.

Once you have the pole, stand on dry ground within 3.4 metres of open water. When **Cast** appears, use the primary action. Wait for the float to dip, then press again during the 1.15-second **Reel** window. Moving away, guarding, rolling or engaging an enemy ends the cast. Try the river southeast of the shrine, beyond the mantis. [See the bite indicator](docs/fishing.png).

Eight fish use the shared rarity curve, from river perch (50%) to crown koi (0.01%). Eat one in the bag to restore health and stamina, store it or sell it to an outfitter. If your bag is full, you release the catch.

Approach the steps of a cottage, choose **Enter**, and walk toward the [resident inside](docs/cottage.png) to talk. The door marked **Outside** returns you to the street. The shop stays on the square. Follow the longer lantern-lined streets to the other houses. The [four interior layouts](docs/interiors.png) vary in size and furnishing by building. They stay off the map and keep the same zoom you use outdoors. Saving inside keeps your progress and resumes at the outdoor doorway. [Compare the 32 models with their dialogue portraits](docs/villagers.png).

### Echoes and fallen fighters

Open **Menu → Echoes** to see your balance and the reward for your current life. Every death earns 1 Echo, even at zero XP. Earn another for each full 250 base XP, and 2 for each boss defeated. Bonus XP does not increase this payout. The balance and ranks belong to this save slot and survive death. Overwriting the slot starts fresh.

Select **Buy** or use the arrows and Enter. Each upgrade starts at 1 Echo and costs its next rank, with no designed rank cap. Buying three Attack ranks costs 6 Echoes total and leaves the first Defense rank at 1.

- Attack, maximum HP, maximum stamina and XP gain each add 5% of the base value per rank. Fractional XP carries forward within a life.
- Defense divides incoming damage after armor and skills by 1 + 0.05 × rank. A damaging hit still deals at least 1 HP.
- Luck adds 5% per rank to the chance of an extra trophy. Each full 100% guarantees another trophy.
- Second Wind cuts the remaining chance of dying from a lethal hit by 5% per rank. It can rescue you once per life with 25% health and 1.6 seconds of protection.

Each death leaves a **Fallen** fighter at the death site, including inside the corresponding boss arena. It carries a copy of your equipment, level, training and Echo ranks at death. Later purchases do not strengthen existing opponents. Multiple fighters can remain in the same area. They stay in your local timeline until defeated.

Watch the amber warning and dodge across a thrust after the fighter commits. A green ring marks an opening. Repeated attacks invite a block or dodge, and holding guard can provoke a flanking spin. Defeating a Fallen immediately awards 1 Echo and elite XP. When loading a version 11 save, the game credits past Fallen defeats and brings lifetime Echo earnings up to at least one per recorded death before adding the defeat rewards. Lost equipment stays lost.

### Blacksmith

Look for the **Blacksmith** sign in any town. In Lantern Vale, talk to **Kit** inside and choose **Show me weapons and repairs**. Tap the row or press its number.

1. Buy a sword for 12 coins.
2. Buy an axe for 15 coins.
3. If you have no weapon equipped or in your bag, take a free worn axe. It equips even with a full bag. Its 12 durability is enough for two oaks or cedars, yielding six wood. You can replace it when it breaks. It has no resale value.
4. Repair a damaged weapon for one coin per five missing durability, rounded up. Visit before it breaks. Outfitters still offer repairs.

Each smith stocks common weapons with stable local stats. Purchases equip if your hands are empty. Otherwise the weapon must fit in your bag. The shop displays each weapon's stats before purchase.

### Inventory, banks and death

A new slot starts at level 1 in plain clothes with an empty bag. Use your fists until you equip a weapon. **I** opens the 8×8 bag. Select a piece of gear and press **Enter** to wear it. The [seven equipped slots](docs/equipment.png) hold a weapon, shield, headgear, chest armor, gloves, leg armor and boots. Equipped gear uses no bag space. Only worn gear grants its bonuses. Press **Tab**, select a slot with the arrows and press **Enter** to put the item back in the bag.

| Gear in the bag or vault | Cells across × down |
| --- | --- |
| Sword | 1×2 |
| Headgear, gloves, boots | 2×1 |
| Axe, shield, chest armor, leg armor | 2×2 |

Selecting any covered cell selects the entire item. An equipment swap needs room for the outgoing piece after freeing the new piece's cells. If it won't fit, both items stay where they are.

Each resource, consumable, trophy, crystal or currency uses one cell per kind in the bag and one in the vault. Existing stacks accept more even when every cell is occupied. Older saves merge duplicate stacks in each grid separately. Select a cell to see the exact count. A full bag leaves new resource types and chests that need extra space in place. Enemy loot that won't fit stays at the enemy's home until collected or the life ends.

Use **Sort bag** or **Sort vault** to pack large gear first and arrange resources alphabetically. At a bank, tap the desired grid or use **Tab** first. Sorting keeps the same weapon equipped.

Look for the **Bank** sign just southeast of a town shrine. Press **E** nearby. All banks in a slot share one 12×8 vault. Use **Tab** to select the other grid and **Enter** to move a stack. Click **Back** or press **Backspace** to leave. Press **G** to select worn gear and **Enter** to deposit it directly, even with a full bag. Deposited gear retains its stats, quality and upgrades. Older saves move the active weapon and strongest carried shield into their slots and keep existing armor equipped.

**Death returns you to Lantern Vale in Bellmarch at level 1 with zero XP, full health and stamina, an empty bag and fists. Banked items and learned recipes survive.** Armor, styles, quests, map exploration and changes to the world reset for this life. Other slots, cached assets and sector danger stay intact. Recover a banked weapon or open the starter chest to rearm.

Each swing that hits an enemy costs one durability, even if it hits multiple enemies. Misses cost stamina only. Check the remaining durability on the HUD or select a weapon in the bag or vault. When a weapon breaks, you automatically equip the next available weapon from your bag. With empty hands, use **J** or **Punch** at close range.

| Weapon | Full durability | Hits to fell a tree | Wear per chop |
| --- | ---: | ---: | ---: |
| Axe | 100 | 6 | 1 |
| Sword | 80 | 18 | 3 |

Partial hits survive saving and reloading. Equip a sword or axe to harvest. An axe does three times the work per swing and wears at one third the rate. Free bag space if the finishing blow cannot grant the whole yield. Clearing a site removes its collision for this life. Only trees count for woodcutting contracts.

| Habitat | Target | Axe hits | Yield |
| --- | --- | ---: | --- |
| Meadow | Pink tree | 6 | 3 wood |
| Forest | Cedar | 6 | 3 wood, 1 resin |
| Desert | Cactus | 3 | 2 berries, 1 flax |
| Ice | Ice formation | 5 | 2 salt |
| Marsh | Willow | 5 | 2 wood, 2 flax |
| Lava | Vent | 7 | 1 quartz |
| Ruins | Pillar | 6 | 1 iron, 1 quartz |
| Rocky | Ore crag | 6 | 2 iron |

### Selling, repairs and crafting

Ask Mira to **Show me your wares and bounties**. Outside Lantern Vale, choose **Show me supplies and trades**. [See the shop on mobile](docs/shop.png) and [browse recipes](docs/outfitter-recipes.png).

- **Sell (5)** lets you select any cell of a carried item. For resources, type the quantity, tap the on-screen number pad, or select **Sell all** (End on desktop). Check the total, choose **Review sale**, then **Confirm sale**. Enter also reviews and confirms. Selecting another cell clears the quantity. Each piece of gear sells individually. Damaged weapons fetch less. Put equipped gear in the bag before selling it.
- **Repair (6)** restores a sword or axe for one coin per five missing durability, rounded up. Confirm the quote to keep its stats and upgrades. At zero durability the weapon breaks permanently.
- **Bag → Armor → Shell vest** (shortcut **I**, then **C**) consumes 3 wood and 2 shells to make and equip a shell vest (+5 defense). At the outfitter, **4** adds 9 defense for 20 coins and 2 fangs.
- **3** improves the equipped weapon. Tempering costs 10 coins, 3 wood and 1 fang. Sunforging a tempered weapon costs 25 coins and 1 sunstone.

### Weapon crystals

Equip a sword or axe. Open **Bag → Enhance** (**I**, then **X**) to see how many crystals it holds. Common weapons have no sockets. Fine has one, Rare two, Epic and Legendary three, Mythic and Astral four, and Eternal five. The weapon keeps its original rolls, element, honing and other upgrades.

Buy the crystal recipe at the outfitter, then select **Craft & fit**. Each weapon accepts one of each type. If you have a loose crystal, **Fit** uses it first, even without its recipe.

| Crystal | Ingredients | Effect |
| --- | --- | --- |
| Force | 1 Iron, 1 Mantis blade from a straw mantis | Adds 20% attack before style and combo bonuses. |
| Blaze | 1 Resin, 1 Sunstone | Adds 25% fire damage to a direct strike. |
| Rime | 1 Salt, 1 Quartz | Slows ordinary foes for 2 seconds. The third combo hit also stuns them for 0.6 seconds. |
| Venom | 2 Herbs, 1 Fang | Deals 10% of the hit each second for 3 seconds. Another hit refreshes the dose. |
| Arc | 1 Moonstone, 1 Iron | Once per swing, lightning can jump to two more foes within 8 metres per jump, dealing 50% then 25% of swing power. Obstacles stop the bolt. |

Elite guards still block damage. **Remove** costs 3 coins and needs room in the bag. You can reuse loose crystals, sell them for 6 coins each or bank them. Fitted crystals stay with banked weapons and are lost when a weapon breaks. Remove valuable crystals before selling a weapon.

![Three crystals fitted to an Eternal sword in a test save](docs/enhance.png)

### The Western Hunt

Find Mira inside the shop northwest of the starting shrine. Talk to her, choose **Show me your wares and bounties**, then choose **1** for her bounty. Take the west road and look for the gold-collared wolf in the pines 132 m west of the shrine. The wolf flanks you, crouches and commits to the marked line. After a sidestep it alternates between a second charge and a pounce. Sidestep or face it and press **K** just before impact. The first 0.17 seconds of guard can parry, stunning the attacker for 1.25 seconds. Repeated taps have a 0.64-second cooldown. Holding guard drains stamina and a regular block costs 22 stamina. Attacks from behind bypass guard.

Watch the enemy's motion and ground ring. Orange signals a windup, red signals imminent danger and mint marks the opening. Roll input stays queued for up to 0.16 seconds. A roll can cut short recovery after contact. Sprinting spends 10 stamina per second and leaves enough for one roll. Regeneration resumes after 0.38 seconds at 32 per second. A parry restores 12 stamina.

### Timing a combo

Land a **slash** with **J**, left click or the main touch button. Press again when the moving mark reaches the mint band and **NOW** lights up. The **thrust** has 32% more reach, a narrower arc and 125% damage. Wait for the second **NOW** to trigger the **spin**, which hits all around you for 180% damage. Walls still stop all three attacks. The blade checks for contact throughout each attack. A swing can catch several enemies, damaging each once and costing just one point of durability. A pale flash means damage. An amber flash means an elite guarded the blow. Wait for the mint ring.

Each window lasts 0.20 seconds. With a 360 ms sword, aim for about 0.37 seconds after the first press and 0.44 seconds after the second. Weapon speed and Quick edge change the rhythm. Timing widens the combo window. Pressing early, missing, taking damage, guarding, rolling, pausing or changing weapons breaks the chain. Each strike consumes stamina. The same rhythm works with fists at shorter range.

Higher danger increases enemy health, damage and XP, and shortens warnings. Coin rewards from errands stop growing at danger 100 so even a late-game payout can fit in the bag.

Return to Mira for 20 coins, a sunstone and 250 XP at Danger 1. Mira pays once per life. Outside Lantern Vale, outfitters trade a sunstone for two fangs and one shell. Previously accepted wolf bounties remain payable. A kill before accepting still counts. Use fangs, wood and coins to temper the active weapon (+7 attack). A sunstone and coins upgrade it to Sunforged (+18 total). Each weapon improves independently. A shell vest can gain another 9 defense with two fangs and 20 coins. Use wolf pelts in the bag to salvage fangs.

At level 2, open the inventory and press **B** to cycle through Duelist (+20% attack), Warden (+8 defense) and Scout (+40 maximum stamina). Only one bonus applies at a time. Changing styles does not refill stamina.

### Hunting trophies and armor

Every roaming species has its own trophy, including wolf pelts and hawk feathers. Outfitter prices reflect the species' rarity within its habitat. Kills award XP and a species trophy. In the bag, select a trophy to see whether you can salvage a fang or shell from it. **Equip / use** consumes one trophy. Keep it intact if you need it for a different recipe. When your bag is full, return to the nest for normal drops or visit a shrine for elite rewards.

Start with an empty recipe book. Visit an outfitter inside the shop and choose **Recipes (8)**. The seven tabs cover basics (including crystal plans), orders and each armor slot. Tap a tab or press **1-7**, select a recipe, then choose **Buy recipe**. **Tracked order** or **Tab** jumps to the current commission. Prices follow the rarity of the recipe or its signature material. A purchased plan stays in its slot through death. Worn gear is lost.

Open **Bag → Armor** (**I**, then **G**). Choose a slot, browse with the left and right arrows and compare the minimum bonuses to your current gear. **Craft & equip** consumes the listed materials. **Craft & swap** puts your previous piece in the bag. If it won't fit after consuming the materials, you keep the materials and the original equipment. Recrafting rolls quality again.

[Eight material families](docs/armor-patterns.png) combine with eight grades of lining in five slots for 320 new patterns. Common patterns give one small bonus, such as +1 attack. Eternal pieces improve attack, defense, maximum HP, maximum stamina and walking and sprinting speed together. For example, a Starlit Reed Hood gives at least +26 attack, +20 defense, +80 HP, +60 stamina and +20% speed. Roll distance and stamina cost stay the same.

The shop sells every pattern grade. The [shared rarity curve](scripts/market.gd) sets prices and rolls workmanship when crafting. The most common workmanship has a 50% chance and the rarest has 0.01%. Workmanship can double the minimum bonuses. The game saves the result when you craft.

The five original patterns still give fixed defense. Wearing the whole set gives 16 defense before reinforcement.

| Slot | Piece | Materials | Defense |
| --- | --- | --- | ---: |
| Head | Hunter's hat | 1 wolf pelt, 2 flax | 3 |
| Chest | Shell vest | 3 wood, 2 shells | 5 |
| Hands | Claw gloves | 2 mantis blades, 2 flax | 2 |
| Legs | Horn leggings | 2 beetle horns, 1 resin | 4 |
| Feet | Trail shoes | 1 wolf pelt, 1 iron | 2 |

### Earning XP

Only kills and completed quests earn XP. Gathering materials, cutting trees, fishing, opening chests, taking sunstones, crafting and claiming stored loot give zero XP. Gathering can still advance an objective. The quest pays on completion.

| Danger 1 activity | XP |
| --- | ---: |
| Basic enemy | 5 |
| Fanged enemy, including the road wolf | 8 |
| Ashwing or trial guard | 15 |
| Mira's bounty or Keep the lamps lit | 250 |
| The torn satchel | 350 |
| The missing patrol | 550 |

A basic kill earns 5 XP plus 1 per danger level above 1. Fanged kills start at 8. Elite kills start at 15 and add 2 per danger level. A simple quest pays 50 basic kills at the issuing sector's danger. Each additional step adds 10 kills. A miniboss objective adds another 30 and a timed vigil adds 10. A warden victory pays once for the whole chapter, starting at 80 basic kills at the boss tier and adding 10 per trial.

The first level takes 250 XP. Each following level costs 150 more than the previous one. Surplus XP carries forward. Existing characters keep their level, XP and points. See [the progression rules](scripts/progression.gd) for the formulas.

### Stats, skills and recipes

Each level after the first gives **one stat point and one skill point**. Leveling leaves your stats, current HP and stamina unchanged. Open **Bag → Stats** (**I**, then **U**) to choose a stat and quantity. Open **Bag → Skills** (**I**, then **P**) to choose a tree and preview a skill. Tap **Spend** or press **Enter** to buy the selection.

| Stat | Gain per point | Examples from its tree |
| --- | ---: | --- |
| Attack | +4 attack | Extend the combo window or specialize in finishing blows |
| Defense | +3 defense | Parry more easily or reduce damage from ground attacks |
| Health | +18 HP | Heal on kills or craft more bandages |
| Stamina | +15 stamina | Reduce roll cost or recover faster |

The four trees each have 15 skills. Each skill has three ranks, marked by bars. From left to right, a first rank costs **1, 4, 64 or 3,000** skill points. The second rank costs three times that amount and the third costs six times as much. Moving into the second, third or fourth column requires rank 1, 2 or 3 respectively in the connected parent. A fresh character needs 970,600 points to buy all 180 ranks. The current level cap is 1,000,000.

Use **Tab** to change trees, **Left/Right** to move between columns and **Up/Down** to browse choices in a column. On the Stats screen, **1–5** selects 1, 10, 100, 1,000 or 10,000 points per purchase. Stats and skills have separate budgets and both reset on death.

Older saves keep purchased stats and skills. Each old skill counts as rank one at its original cost. Previously automatic level bonuses drop away, so current HP and stamina may be capped at lower maximums.

![Level 100,000 attack tree with the Reaper skill selected](docs/skills.png)

Open **Bag → Recipes** (**I**, then **R**). Highlight a recipe to see your supplies, then press **Enter** or tap **Make**. Use consumables from the bag. Equip a weapon before honing, awakening or using a repair kit.

| Recipe | Supplies | Effect |
| --- | --- | --- |
| Shell vest | 3 wood, 2 shells | Equip for +5 defense |
| Bandage | 1 herb, 1 flax | Heal 80 HP |
| Tonic | 2 berries, 1 salt | Refill stamina |
| Repair kit | 1 iron, 1 flax, 1 resin | Restore 40 durability |
| Hone edge | 2 iron, 1 quartz | Add 6 damage once per weapon |
| Awaken | 1 moonstone, 1 quartz | Grant an element to a weapon that lacks one |
| Lamp wick | 2 flax, 1 resin | Supply the lamplighter |

![Checking bandage ingredients on a phone](docs/recipes.png)

### Gathering and weapon rarity

Roaming enemies, gathering spots, weapon grades and chest coin rewards use the [same rarity curve](scripts/market.gd). Each list starts at 50%, ends at 0.01% (one in 10,000) and sums to 100%. The curve adapts to the list length. A spot selects one of 256 materials. A chest awards 12, 18, 30, 60, 120, 240, 480 or 960 coins and always rolls a weapon. Weapon rolls come from chests. Sell hunting trophies to earn coins. Existing carried and banked weapons retain their rolls, including legacy Eternal + grades.

| Gathering material | Chance per spot | Buy | Sell |
| --- | ---: | ---: | ---: |
| Herbs | 50% | 6 | 2 |
| Berries | 5.94488% | 50 | 17 |
| Flax | 3.97226% | 76 | 25 |
| Moonstone | 1.56387% | 192 | 64 |
| Lambswool | 0.04452% | 6,739 | 2,246 |
| Dawn crystal | 0.01% | 30,000 | 10,000 |

Prices scale with the inverse of the chance per spot. The outfitter multiplies the herb prices by 50% divided by the material's chance and rounds to the nearest coin. Fixed supplies, species drops, quest rewards and finished goods have their own values. Weapon resale adds a rarity premium to the value of its damage, upgrades and remaining durability.

**Outfitter → Materials** (**7**) shows the chance and purchase price. Select a row for the resale value. For commission goods, **Trade** (**T**) takes coins and a second ingredient in exchange for the finished product. For example, select Lambswool to trade 22 coins and 2 Wood for Boot liners. You can still craft them from 1 Lambswool and 2 Wood.

Every tier above Common adds 4 damage up to +28 for new weapons. Every two tiers reduce the stamina cost by one, down to a minimum cost of 5 and a maximum discount of 6. The first seven increases also add 0.14 metres of reach and subtract 16 ms from base swing time each, before the combat speed multiplier. Inspect the actual swing time, reach and damage in the bag.

Epic or better drops roll one element. **Ember** adds fire damage equal to 6 plus the target's level. **Frost** slows pursuit for 1.5 seconds. **Storm** recovers 5 stamina per enemy damaged.

![Choosing materials from an outfitter](docs/materials.png)

### Finding a pass

Open **M** and check **Pass Lv** under the current sector name. **S2** means there is a south road and its destination requires level 2. A missing direction marks a closed road. In newly generated sectors beyond Bellmarch, follow the bends to find the shrine and any town. Look for gaps between the rocks where the trail cuts through a ridge. Walking parallel to the trail can leave you facing a long detour.

The broken bell left [Time Veils](docs/time-veil.png) between eras. Gold hourglasses mark an open road into a higher-level sector. Match or exceed the level shown to walk, roll or travel by shrine into it. In a fresh world the first crossings require level 3 (650 total XP). Mira’s wolf bounty pays 250 XP. Complete more local requests or hunt in Bellmarch for the rest. The barrier disappears as soon as you reach the required level. No coins are spent on a blocked trip. A traveler at the level cap can cross every open road, even when the danger is higher.

Some sectors have just one approach. A continuous ridge marks a closed border, including diagonal shortcuts. Follow the winding trails to another exit. Roads keep field posts, mission sites and water crossings accessible. Some hillsides have scattered stones and others have mountain ranges up to 58 metres across. Every new sector has a route back toward Bellmarch. Older trails still connect across sector boundaries. Rivers require construction in existing saves too.

![A trail bending around a rocky pass](docs/passes.png)

### Biomes and wildlife

Each sector stores one biome number. Integers give a single habitat. With a value of 0.75, the sector starts as meadow at the border, reaches an even mix 12.5% of the way to the center and becomes fully wooded at 25%. This works on all sides, including irregular corners. The ground, plant mix, ice, lava and explored map follow the transition. The sector picks one palette from Dawn, Dusk, Pale, Rose, Jade, Rust, Iris and Ash. Each habitat keeps one base color throughout its part of the sector. Ground and grass fade into the next palette near the dividing line and across sector edges. [Compare the eight habitats and two shifts of the same meadow](docs/biomes.png). Look for pink crowns, stepped conifers, drooping gold willows, rippled sand, ice shelves, ember cracks, broken masonry and slate. New sectors rotate their palette by 16° to 32° in either direction, including trees, stones, ground, rivers, ponds and the explored map. The shift stays fixed across reloads. The starter meadow and older sectors without a stored angle use 0°. Subtle stored angles on other sectors get a stronger tint for visibility. Bright warning colors still mark burning ground.

![Forest fading into desert in a test sector](docs/biome-fade.png)

**Ice** carries momentum. Start turning or braking early, especially after sprinting. At normal walking speed it takes about half a second to coast to a stop. Steering becomes easier as you leave the ice. Rolls still give a quick escape.

![Ice crystals and the slippery ground indicator](docs/slippery-ice.png)

**Lava** has walkable dark rock and glowing orange patches with yellow rims. When the heat meter appears, get off the glowing patch within one second. Staying costs 12% of maximum health, rounded up, then the same amount every 0.75 seconds. Ward reduces the damage. Moving to cool ground immediately clears the meter. Main trails and town centers stay cool. Rivers and deep pools still block movement.

![Burning on a hot patch with a safe route across the dark rock](docs/hot-ground.png)

**Continue** keeps the same playthrough. Older sectors use their strongest recorded habitat, with meadow at the origin. Previously explored land is recolored once. Unexplored ground stays hidden.

![Example of an explored four-sector loop with meadow, desert and rocky ground](docs/sector-route.png)

This test traced a synthetic loop through an older world. Both eastern sectors show desert. The return leg passes through rocky terrain before reaching meadow.

Every habitat has [eight roaming species](BESTIARY.md). The roll is per nest, so returning to the same spot or reloading a save keeps the same opponent. Wolves and Ember beetles live only in forests. The west side of Lantern Vale becomes forest 90 metres west of the shrine. The gold-collared quest wolf always appears at its den until defeated. The two Straw mantises outside town drop blades that can be salvaged for shells.

![Eight forest animals and their chances per roaming nest](docs/woods.png)

- **Ember beetle** scuttles in bursts, opens its jaws to bite, then spreads its shell plates to leap. Get clear of the marked landing circle. Next time it leaps first.
- **Wolf** runs across your approach. Dodge across the charge line or parry head-on. Watch for a second line or a landing circle after it sidesteps.
- **Fox** cuts from side to side. Let it make the first feint, then parry the nip. Expect a second bite after its backward spring.
- **Deer** lowers its antlers before a straight charge. Move sideways and keep away from its rear hooves until it bounds away.
- **Hawk** banks and folds its wings. Leave the landing circle, then turn to face the talons. Counter when it drops low.
- **Bobcat** stalks in short bursts and vaults over you. Turn around to parry its alternating claws.
- **Bear** sweeps one paw across the path, rocks back and rears up. Roll beyond the slam circle before its paws come down.
- **Wolverine** lunges, rolls sideways and spins with both claws extended. Save stamina to dodge the last lunge.

### The Stolen Hours

The warring armies agreed to lay down their weapons at noon. Someone stole the hour. In Lantern Vale, talk to Mira, Nell, Orrin and Vale to piece together what happened. Their accounts change as you free each hour. Other settlements have their own residents with persistent names, jobs and clothing. Towns draw on 32 [portraits](art/portraits.md), with separate casts for adjacent towns. Each villager gets one 10% chance per life to share a boss lead. Returning to the same villager repeats the outcome. Only successful leads advance the sequence. For lead number *n*, start at tier 1 and add one for every time you can divide *n* evenly by two. That gives **1, 2, 1, 3, 1, 2, 1, 4** for the first eight. **L** opens the journal. Clues can point ahead, and hearing one is optional.

The Bell Hound silenced the third bell, the signal for a ceasefire. The hospital is still under fire. Claim Mira's wolf bounty to recover the bell keeper's key, then follow the compass to [the Hound's cave](docs/cave.png) near the starting shrine. Press **E** and **Enter** to enter the Sunken Belfry. Only the current entrance appears. Look for a grove, lift, well, arch or hole on later hunts. The next gates require a sunstone, a riddle answer (**1–3**) and two shells in turn. Later Hound encounters require two fangs. Required items stay in the bag. Previously cached routes still work offline. Connect to get the new routes.

Roll out of the red circle before it flashes. Winning unlocks the next tier and awards a Warden seal. Recover overflow at any shrine. Trade the seal at the outfitter for a shield. It fills an empty shield slot automatically. A spare needs a 2×2 space in the bag. Press **E** by the arena arch to leave. Arena travel never charts overworld terrain. If you quit during a fight, Continue returns you to the entrance and the unfinished fight resets. Death clears the journal and boss progress along with the rest of that life. Cached definitions work offline. If one is missing, reconnect and press **R** in the journal or at the entrance.

After victory, open **Journal → Main story** to follow the next stop. The four warden stories repeat with harder fights, longer journeys and more tasks, up to nine stops before the gate. The compass guides you without revealing unvisited terrain.

- **Tier 2** travels east. Read the Ash register in Orchard End, leave a bandage for a witness in Mercy Ford and kill the Firebreak guard in Cinderwake. Take a sunstone to the grove 250 metres east of the Cinderwake shrine.
- **Tier 3** heads four sectors north. Read the shift card in Shifters' Rest, break the patrol in Ironrail, repair the winch in Winch Hollow and punch in after dark in Morrowdeep. Look for the lift north of the Morrowdeep shrine and solve the riddle.
- **Tier 4** takes five sectors east to the well in Stillnoon. Watch the shadows, fight a sentry, bring tonics and reset the dial. Rest at a lantern to change the hour.

| Warden | Watch for |
| --- | --- |
| Bell Hound | A rush, a sidestep, another rush and a leap |
| Cinder Regent | A burrowing ambush, a fan of projectiles and a leap |
| Lost Watch | Two flanking moves and three rushes |
| Keeper of Noon | Two volleys around a dive and an eruption |

Wardens stay engaged across the arena. Their guard breaks after a sequence or a timed parry. Land up to three blows while the mint ring pulses, then get clear. At half health each gains another attack. Red ground impacts bypass guard. Move or roll away from the marked area.

### Field work

Check the signs at the houses. Look for **!** above residents with work. Accepting work tracks the next task on your compass. Open **Journal** or press **L**, page left or right, then choose **Select** or **Enter** to track another job. The first page returns you to the main story. Lantern Vale offers three starting jobs.

- **The torn satchel** starts with Nell in Lantern Vale. Take two herbs to the courier in town, carry the satchel to the medic and bring back a receipt. A level-one sector pays 20 coins and 350 XP.
- **The missing patrol** starts with Orrin. Find the miner in town, hunt the winged Ashwing at the nest, report to the scout in town and bring the report back. A level-one sector pays 55 coins, 550 XP and a sunstone in addition to the kill XP.
- **Keep the lamps lit** starts with Vale. Buy the lamp wick plan for 5 coins, gather two flax and one resin, make a lamp wick in Recipes and deliver it for 31 coins and 250 XP at Danger 1.

Other towns draw up to three jobs from a book of **248 commissions**. Meeting a client reserves that job for the rest of the life, even if you defer it. When all 248 have been offered, new clients have no further orders until the next life. Accepted jobs from older saves retain their original tasks.

Check the journal for the current step. For field challenges such as a parry or a third-strike finisher, track that order and perform the action in any sector. For a dawn or dusk watch, rest at the specified sector's lantern. Deliver the finished item to the named recipient and return to the client for payment.

Each commission has its own recipe in addition to the seven above. Tracking a commission takes you to its ingredient in **Materials** and product in **Recipes**. Page through the lists with the arrows. You can also use finished supplies to heal, recover stamina, repair a weapon or sell for coins, depending on the item.

Rewards increase with sector danger. A full bag leaves the payment available. Quest steps and tracking persist with the current life.

### Local saves

From the bag, use **Title** or **T** to save and return to the title screen.

After a server reset, select **New game** while connected. The three slots belong to the new world. **Continue** and **Delete save** can switch between current and previous worlds when you have older saves. Previous adventures retain their local gear, vaults, maps and downloaded sectors. They cannot discover new sectors in the replacement world. Starting offline uses the last known world.

- **Delete save** lets you choose a slot, check its details and confirm deletion. Continue highlights a remaining readable slot.
- **New game** highlights an empty slot when one is available. Select an occupied slot and [confirm Overwrite](docs/overwrite.png) to start fresh. The old save stays on disk through the prologue and initial loading. The first successful save writes the new adventure to both recovery copies.
- Both actions default to **Cancel** and work on damaged slots. Confirming permanently clears that slot’s map, quests, progress, carried items and **bank vault**. Other slots, settings and downloaded world content stay intact.

Three independent playthroughs share the downloaded world. Each stores position, facing, time, stats, equipment, inventory, harvested objects, opened chests and defeated enemies. Living enemies return to full health and their patrols when their chunk loads again. Switch to an unused slot to see the original tree and an empty bag. Switch back to see the stump and your own inventory.

Saves live in `user://worlds/<backend hash>/<world ID>/journeys/`, alongside the immutable `v1/` cache. Godot saves every ten seconds of play, on rewards, rest, equipment or inventory changes, slot switches, loss of focus and normal exit. Each slot alternates between two checksummed snapshots. The newest readable revision wins. If both are damaged, choose another slot while preserving the affected files. Back up the entire world directory to keep both progress and offline content.

On Windows, install the standard editor with `winget install --id GodotEngine.GodotEngine --exact --source winget --scope user`. Restart your terminal after installation to pick up PATH changes; if command aliases are unavailable, run the executable from the installation directory.

## Rendering and models

The [HUD](docs/dawn-meadow.png), [inventory](docs/inventory-1080p.png), map, menus and floating labels render at the window's full resolution. The status panels follow the edges of the window on desktop and stay inside the touch controls on phones. Menus stay centered on a 640×480 design area. At the default 1280×960 window size the world renders at 640×480. At 1920×1080 the world expands to 853×480, revealing more on each side.

Select **Stats** or **Skills** to open the corresponding page directly. Amber edges mark unspent points. The thin amber line below stamina tracks XP. The line below the weapon shows durability and turns pink at ten durability remaining.

[Terrain](scripts/terrain.gd) subdivides the original four-metre field into a shared one-metre triangle grid. The traveler, creatures and scenery sample those triangles. The road drops 16 cm through a graded shoulder. A player can step off anywhere the underlying ground permits. [Landscape](scripts/landscape.gd) builds shared tree, cliff, stone, crystal and ruin meshes. [Chunks](scripts/world_chunk.gd) place them using the saved layout and use a separate deterministic stream for flowers and reeds. A distant chunk joins the world after its ground, props, ground cover and encounters are ready.

The camera, lighting and outlines render in the `Pixels` SubViewport. `WorldImage` scales that texture with nearest filtering below the interface. The Compatibility renderer combines flat vertex colors, projected indigo shadows, warm lanterns and cool crystal light. The outdoor pass adds drifting leaves and shafts of light in whole pixel steps. Scene and font antialiasing are disabled. The browser sizes its drawing buffer in device pixels and reserves room for thumb controls in the logical layout.

The orthographic camera looks across the world at 45° yaw and 35.264° downward tilt. This gives all three axes equal scale in the isometric view. WASD and the arrow keys follow the screen.

At 480 logical pixels high the view spans about 22.9 metres vertically in the image plane (21 pixels per metre). The camera tracks in whole pixels and takes larger steps as the traveler moves farther from center. After a stall it closes the gap to within 12% of each viewport dimension on the next rendered frame. The traveler walks at 5.35 m/s and sprints at 15.5 m/s regardless of camera lag.

The courtyard measures 64 metres between opposing wall centers. The traveler stands about 2.3 metres tall including the hair. The layered maple crowns rise to about six metres. Foreground branches cut away around the traveler to reveal the path. The forest beyond the walls is scenery.

![The traveler at the shrine in Lantern Vale](docs/lantern-vale.png)

The traveler, villagers, weapons, armor and scenery are 3D meshes rendered in real time. The traveler is roughly 2.4 heads tall without the plume. The face, scarf and boots use flat color shapes. The silhouette pass anchors 2×2 pixel samples to the moving traveler’s feet. Residents, creatures and scenery share a world-aligned grid. The traveler and residents share eye geometry and shading. The [cutaway](docs/cutaway.png) clears a larger circle through foreground scenery. Compass directions use the camera's orientation and stay fixed as it follows the traveler. The ground uses larger, irregular clusters of cells anchored to world coordinates. The [completed bridge](docs/ford.png) and [west road](docs/west-road.png) show the same camera with the HUD hidden.

### Environment art and asset audit

Use the [environment skill](../.agents/skills/wwt-environment/SKILL.md) when adding terrain, props or scenery. The [36-family gallery](docs/scenery.png) shows live meshes fitted to each cell. Use the [town](docs/lantern-vale.png), [outfitter](docs/outfitter.png) and [arena](docs/arena.png) for their scale in play.

| Asset group | Live source and visual checks |
| --- | --- |
| [River](docs/river.png), [ponds](docs/pond.png), banks and crossings | `assets/ground.gdshader` uses the same [grouped strokes](assets/brush.gdshaderinc) as the grass and trails. The shore varies around the physical edge, and the [pond bridge](docs/pond-bridge.png) uses the same arch for its planks and walking height. Ice and volcanic areas keep their own colors. The [map](docs/water-map.png) colors only explored cells. |
| Homes, shops, doors and vaults | [Scenery](scripts/scenery.gd) builds tiled roofs, three roof palettes, awnings, brass locks and a vault surround. Doorways still face the original thresholds. The bank and sun dais retain the verified downloads where present. Older towns have a complete local vault. |
| Caches, ingredients and furnishings | Red chests, mint loot boxes and braced supply crates distinguish their purposes. Herbs have petals, berries cluster and flax has tall seed heads. [Interiors](scripts/interior.gd) combine the room mesh with solid furniture, window boxes, stacked crates and a shop counter. |
| Plants, rock and ruins | [Landscape](scripts/landscape.gd) supplies canopies, stumps, grass, reeds, stones, crystals, shrines and ridges. [Harvest art](scripts/harvest_art.gd) gives cedars, willows, cacti, ice, vents, broken pillars and ore the meadow oak’s uneven pixel silhouette. Compare [all three variants at gameplay scale](docs/harvest.png). The shared paint shader breaks up large cliff surfaces. |
| Entrances, combat spaces and courtyard | Six entrance frames use the server-selected type and color. The arena and courtyard share the [floor shader](assets/court.gdshader) and world props. Attack warnings retain their combat colors. Foreground meshes and their interaction outlines use the same cutaway. |
| Characters and overlays | Existing traveler, equipment, resident and wildlife meshes keep their rigs. The world pass pixelates 3D effects and creatures, while UI, dialogue portraits, title art and illustrated story cards retain their own resolution. |

Run these with a graphical renderer from the repository root. The gallery command refreshes the PNG. The shoreline test checks a top-down projection of the actual ground shader against movement, map sampling and both road generators, skipping the narrow decorative shore. It also checks that water colors survive a redraw and unexplored cells stay transparent.

```powershell
godot --path game --rendering-driver opengl3 --script res://tests/scenery_gallery.gd
godot --path game --rendering-driver opengl3 --script res://tests/shoreline.gd
```

### Blender sources

Godot imports the checked-in GLBs from `assets/`. The earlier village, glade, fir and counter exports remain for reference. Edit `art/build_models.py` to regenerate the models with Blender 5.3.1. Run this from the repository root, then let Godot reimport the assets. Use these options for a smaller rebuild.

| Blender arguments | Models |
| --- | --- |
| `-- --village` | Legacy cottage, maple, cypress, lantern, rock, herb and chest |
| `-- --glade` | Legacy courtyard floor |
| `-- --wildlife --fir` | Legacy forest fir |
| `-- --duo` | Wolf and beetle |
| `-- --woods` | Six other woodland species |
| `-- --people` | Villagers and legacy counter |

Use `res://tests/villager_gallery.gd` with a graphical Godot renderer to refresh the [portrait comparison](docs/villagers.png). Compare the characters in the [outfitter](docs/outfitter.png). Run `godot --path game --script res://tests/character_pixels.gd` to test eye widths and compass stability during movement.

```powershell
& 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe' --background --factory-startup --python-exit-code 1 --python game/art/build_models.py
```

### Player model

![Walking, sprinting, sliding, attacking, guarding, rolling and falling in Godot](docs/motion.gif)

This close-up shows the in-game poses at 30 fps. The figures stay centered and the combat range effects are hidden so you can see the blade and feet. The walk and sprint use eight held 3D poses per two-step cycle. The first two combo strikes can ease back into stance for up to 0.075 seconds after their active animations. The next action can interrupt that recovery immediately.

Compare the [plain-clothes traveler](docs/traveler.png) and the [fully equipped knight](docs/knight.png) in eight directions. These galleries use the same player rig at inspection scale. Each armor piece replaces the corresponding clothing. The shield appears when equipped.

Append `-- --traveler` to the Blender command above to rebuild just the player and weapons from `art/traveler.py`. The meshes use metres. The elbow and knee targets, foot placement, and attachment points are in `scripts/knight.gd`. After Godot reimports the models, run `godot --path game --script res://tests/knight_gallery.gd` with a graphical renderer to refresh the plain-clothes gallery. Append `-- --armored` for the knight. Individual frames go to `game/.godot/`. Run `godot --path game --script res://tests/motion_gallery.gd` to render the 90 animation frames as `action-000.png` through `action-089.png` in the same directory.

Use the [World War Time character skill](../.agents/skills/wwt-characters/SKILL.md) when adding humanoids or equipment in the same style.

## Local backend

From `backend/`, run `npm run dev`. Backend database setup is documented in [the backend README](../backend/README.md).

The client defaults to `http://127.0.0.1:43126`. Press **F2**, then **Test API connection** to check the asset manifest and read sector count and area from `/api/world/stats`. Both checks are read-only.

Change `world_api/base_url` in `project.godot`, or launch Godot with the `WWT_API_BASE_URL` environment variable set. Restart Godot after changing its inherited environment. `world_api/timeout_seconds` controls the request timeout.

## API client

The `WorldApi` autoload provides asynchronous methods:

- `await WorldApi.get_asset_manifest()` — read available asset metadata.
- `await WorldApi.get_boss(tier)` — get the server's entrance, lore, requirements and arena for one tier.
- `await WorldApi.get_world()` — check world identity before expanding an existing cache.
- `await WorldApi.get_world_stats()` — read server-wide discovery totals.
- `await WorldApi.get_world_diagnostics(center, radius)` — check existing terrain boundaries within a radius of 0–4 quadrants.
- `await WorldApi.get_quadrant(Vector2i(x, y))` — read an existing recipe; a missing recipe returns 404.
- `await WorldApi.acquire_quadrants(missing_coordinates, level)` — POST only the supplied 1–9 unique `Vector2i` coordinates. The level travels in the `X-WWT-Level` header. This may permanently create server recipes. Skip the call when no coordinates are missing.

Each returns `{ok, status, data, error}`. Errors contain `code` and `message`; transport failures use status 0 when there is no HTTP response. There are no automatic retries or background refreshes. Native Godot HTTP requests do not require browser CORS configuration or an Origin header. See the [backend API contract](../backend/docs/api.md) and [Godot HTTPRequest reference](https://docs.godotengine.org/en/stable/classes/class_httprequest.html).

`await WorldApi.get_asset_bytes(path, byte_count)` returns a bounded byte array for local verification. The client checks the exact size and SHA-256 before decoding each asset.

## Validation

With the Godot executable on PATH, from the repository root:

```powershell
godot --headless --path game --import
godot --headless --path game --script res://tests/save_slots.gd
godot --headless --path game --fixed-fps 60 --script res://tests/courtyard.gd
godot --headless --path game --fixed-fps 30 --script res://tests/courtyard.gd
```

Run the project and press **Test API connection** with the backend running; repeat with it stopped to check the recoverable error state. Generated `.godot/` files are ignored by the root Git configuration; keep script `.uid` files if your editor creates them.

Run `godot --headless --path game --script res://tests/expeditions.gd` to exercise all 248 commissions, the extended gathering table, shop purchases, crafting, vault transfers, both paths across 64 sector seeds, canopy colors, ice movement and lava damage.

### Walk across a sector boundary

Start a fresh [temporary backend](../backend/README.md#try-a-temporary-world-without-atlas) with `npm run demo` from `backend/`. Leave the demo empty. In a separate PowerShell terminal at the repository root, run the following after importing the project. Use real time for HTTP so the request timeout runs at normal speed.

```powershell
$previous = $env:WWT_API_BASE_URL
try {
    $env:WWT_API_BASE_URL = 'http://127.0.0.1:43128'
    godot --headless --path game --max-fps 60 --script res://tests/exploration.gd
} finally {
    $env:WWT_API_BASE_URL = $previous
}
```

The test starts at (882, 400) metres in an isolated test cache and walks across the eastern Voronoi boundary and back. It checks the initial two POSTs and twelve stored recipes before acquiring additional neighborhoods for the boss routes. It also checks terrain seams, camera steps, repeatable layout, offline travel, missing-sector restrictions, world identity and damaged asset recovery. [Inspect the result](http://127.0.0.1:43128/world?x=1&y=0&radius=2) before stopping the demo. Stopping it discards the temporary world.

The same run invokes `tests/gameplay.gd` offline with isolated saves. It checks tree collision, chopping, independent slots and restart, chest loot, sprinting, dodging, damage immunity, both weapons, two meadow encounters, leveling, crafting, respawn, shrine rest, autosave and recovery after an interrupted write.

The expedition checks cover 42,025 sector names, 320 armor crafts, recipe locks, fitted stats, 64 legacy and 32 new trail layouts, and a west-only pass. The map checks cover hidden prefetched terrain, sector entry and backtracking, blocked boundaries, negative coordinates, keyboard navigation, pause behavior, independent slots, offline reload and pre-map save compatibility.

The gameplay checks also visit two lanterns, travel in both directions offline and verify fare rollback, hidden terrain and death resets. They exercise all socket counts, removal with a full bag, vault persistence, malformed saves and kill rewards from lightning and poison.

The same run checks a level-13 crossing and a level-one offline visitor, road alignment, fen weights, a wolf charge and parry, the three-hit combination, merchant transactions, bounty and gear persistence, fighting styles, level 1 resets, bag limits, vault transfers, migration, procedural stats and save isolation. The progression checks simulate levels 1,000, 10,000 and 100,000, spend points, reload gear and verify every skill rank. Combat tests reposition the traveler between checks and supply extra crafting materials for the final upgrades.

The suite also tests multi-cell gear and migration of completely full grids. It checks the 10% cutoff and clue sequence with controlled rolls, gate location and requirements, journal persistence, all four warden patterns, the Ashwing, recovery windows, the damage cap, a simulated arena victory, resident uniqueness and errand persistence, seal exchanges, map isolation, riddle answers and death in the arena. Title checks cover preview, prologue navigation, Continue, saved settings, cancellation, delete, overwrite, damaged copies and recovery.
