# World War Time — Godot client

[Title screen](docs/title.png) · [Prologue](docs/intro.png) · [Talking to Mira](docs/talk.png) · [Journal](docs/journal.png) · [Bag and vault](docs/bank.png) · [The Sunken Belfry](docs/boss.png)

Start the [local backend](#local-backend) for first discovery. Open `project.godot` in Godot 4.7 (tested with 4.7.2) and press **F5**. Click or press a key to skip the hourglass splash. Choose **New game** to start in an empty slot or confirm an overwrite. **Continue** resumes an existing adventure. See [local saves](#local-saves) before replacing or deleting a slot. The title menu accepts mouse clicks or the arrow keys and Enter. **Settings** remembers fullscreen and menu motion. **How to play** lists the controls. During play, click **Menu → Controls** or press **F1** and choose **Controls**. Click **Back** or use **Backspace** to step back through menus. Browsers can use Escape to exit fullscreen. Move with **WASD** or **arrow keys**. Hold **D + S** for east or **D + W** for north. **F2** toggles diagnostics. **R** retries interrupted discovery. Open `scenes/courtyard.tscn` and press **F6** for the standalone movement sandbox.

## Vesper Hollow

[Movement clip](docs/vesper-dash.webm) · [Previous trial](docs/vesper-original.png) · [New framing](docs/vesper-wide.png) · [Zagreus close-up](docs/vesper-zagreus.png) · [Night](docs/vesper-night.png) · [Day](docs/vesper-day.png) · [Impact](docs/vesper-hit.png) · [Dash](docs/vesper-fight.png) · [Touch](docs/vesper-phone.png)

Choose **Vesper Hollow** on the right of the title screen. This combat trial starts with a temporary character and needs no backend or open save slot. Classic and Broken Hours keep their own characters, controls, scenery and saves.

### How to play

Move with WASD or the arrows. The first movement, dash or strike wakes the guardians. Press **Space** or tap **Dash** to evade in the direction of movement. From a standstill, Zagreus dashes where he faces. Press again to chain a second dash. Two gold diamonds indicate availability. Keep Dash held to sprint out of the dash, toggle sprint with Shift, or push the touch stick to its outer edge.

- **Strike** with J or left click. Attacking during a dash adds 45% damage and ends the dodge protection. With the stick released, Zagreus turns toward a nearby target ahead of him. Keep moving to aim manually. Time your next two inputs to the thrust and spin prompts.
- **Guard** with K or right click just before impact to parry and double the next hit within 1.3 seconds. **Q** or **Switch** swaps between the Tide blade, whose thrust slows enemies, and the slower Ember axe, which burns them.
- Press **N** for daylight or open **Menu** with F1 or a tap for lighting, bloom, shake, retry and exit. Turn the phone to landscape to use the touch controls.

| Guardian | Tell and counter |
| --- | --- |
| Glasswing | Three pink lines lock in a fan. Sidestep after it takes aim. |
| Cinder tusk | A red lane marks its charge. Guard at the last moment or dash across it. |
| Veil reaper | A violet ring marks the landing. Leave it and punish the recovery. |
| The Gilded Hart | Evade the red landing circle, then move inside or beyond the gold shock ring. |

Mint bars indicate extra damage during recovery. A gold marker locates Zagreus when enemies overlap him. The edge follows the painted roots, pond and steps. Retry restarts the encounter after either outcome.

### Movement and art

The [trial controller](scripts/vesper_runner.gd) combines quick repeat dashes with [hold-to-sprint and dash strikes](https://hades.wiki.gg/wiki/Hades_2%3ACombat). These are World War Time tuning values. An exact timing match to either reference game has not been established.

| Action | Trial setting |
| --- | --- |
| Run | 13.4 m/s with immediate stops and turns |
| Sprint | 20.5 m/s |
| Dash | 7.6 m over 150 ms with a faster start |
| Follow-up | 190 ms between starts, both charges refill 720 ms after the last dash |
| Input buffer | 140 ms for a dash, 110 ms for a strike |

The pixel-snapped camera uses 17 pixels per metre, down from 26, showing about 53% more distance at the same viewport size. The character occupies about 6% of the 480-pixel view. The [Blender generator](art/vesper.py) adapts the supplied Supergiant Games *Zagreus 2.0* turnaround into a jointed test model and builds the weapons and four guardians. Run `blender --background --python game/art/vesper.py` from the repository root and then `godot --headless --path game --import`. Tested with Blender 5.3.1 and Godot 4.7.2.

The [scene](scenes/vesper.tscn) projects a continuous illustration onto the ground plane. The walkable contour and lamp positions use the same coordinates. The real-time characters have depth-based ink outlines, shadow hatching and contact shadows. The Web build uses fewer particles and four glow samples instead of twelve. Captures are from the game. The close-up uses a separate inspection camera. The impact shot holds a staged contact frame. The silent clip uses scripted movement at a fixed 30 FPS with damage disabled.

### Rendering and measurement

Run the native benchmark from the repository root with a graphics device available.

```powershell
godot --path game --rendering-driver opengl3 --windowed --resolution 960x540 --disable-vsync --script res://tests/vesper.gd -- --capture
```

After warm-up, this measures 900 rendered frames per phase and saves captures under `game/.godot/` outside the timed sections. The test checks run speed, reversals, dash distance, recharge, sprint, strike timing, evasion, 72 boundary approaches and a real sword hit. It forces the remaining damage to exercise victory, defeat and cleanup.

| Windows test | Idle | Combat |
| --- | ---: | ---: |
| Godot Compatibility, Radeon RX 580, 960×540 window, VSync off | 236.3 FPS | 202.7 FPS |
| Chrome WebGL, simulated landscape touch viewport | 59.9 FPS | 60.0 FPS |
| WebKit WebGL, simulated landscape touch viewport | 13.5 FPS | 12.2 FPS |

Native 95th percentile frame times were 6.98 ms idle and 7.38 ms fighting. The browser figures count animation callbacks over 3.2 seconds at 844×390 CSS pixels with a device scale factor of 3. Measurements vary with host load. Windows WebKit fell below the 30 FPS mobile target. A physical iPhone remains unmeasured.

### Observatory painting

The built-in image generator produced [the clearing](assets/vesper_observatory.png) with this prompt.

> Create one exquisite finished environment painting for the actual playable floor and background of an original isometric dark fantasy action RPG. Landscape 3:2. A very high downward elevated orthographic view (no horizon at all), straight down into the scene from the south. Entire frame is the art, no margins. A forgotten Persian astrolabe observatory being reclaimed by a wild moonlit forest. Like a French fantasy graphic novel with expressive, razor sharp dark indigo nib outlines and beautiful cel-inked gouache washes. Designed shapes, intentional sharp shadows, elegant inking with fine cracks and hatching, hand painted scumbling and overpaint. Deep palette of saturated cool petrol blue, emerald teal, luminous periwinkle, bruised purple shade, electric turquoise glints, isolated warm vermilion leaves and amber. Make the ground a beautiful painting.
> Layout: at this very distant view, the middle 58% of the picture is one broad EMPTY, quiet, WALKABLE, oval slate blue and muted lilac earthen floor. Side to side from x 21% through 79%, top to bottom from y 21% to 79%. Detailed subtle changes in value. The center is mostly smooth, soft pools of moonlight, tufts and shadows. A fine patinated, partially buried and interrupted faint bronze line astronomical instrument inlaid into eroded blue-grey flagstones offset a bit to the left, engraved tiny brass arcs and radial ticks, overgrown and broken in gaps, scattered fallen red leaves. Asymmetric canted broken paths of cracked stone lead off toward the upper right and lower left. No central object or raised obstacle, no busy pattern, no beams in center.
> The OUTER 20% border on every side frames this clearing with exceptionally beautiful richly detailed lush, dark, overlapping wilderness as far as the picture extends. Dense ancient gnarled blue black trees, exposed winding roots, sweeping boughs, drooping moss, deep dark leaves, masses of ferns, small ruined stonework, broken steps, lichen, drifts of brilliant scarlet and orange maple leaves. Only at the very top edge a half collapsed brass astrolabe on a ruined stone terrace among trees, tiny glowing lanterns. Only in lower right corner around x 83%, y 76%, a small jewel green pool fading to near black with lotus pads, slivers of turquoise reflections and mossy edge, weave it into the environment. Overlapping dark navy foreground foliage in lower corners. Hand-drawn comic line quality throughout. Small lyrical details. Clear enough to fight on. No characters, no people, no animals, no words, no text, no UI, no lettering, no borders, no panels, no pixel art, no photo, no 3D render.

## Broken Hours

[Lantern Vale](docs/broken-hours-farm.png) · [Belfry puzzle](docs/broken-hours-belfry.png) · [Opening mission on mobile](docs/broken-hours-mobile.png)

Select **Classic** on the title screen or press **Tab** to switch worlds. **Broken Hours → New game** opens three independent slots. You can switch back to Classic at any time from the title. The server, world cache, journal, bank, map and characters for each world stay separate. The same level 1 death reset applies in both worlds. Banked equipment survives death within the slot. Unbanked gear, campaign decisions, powers and dungeon checkpoints belong to the current life.

1. Start in Bellmarch. Follow the compass west to the red wagon, defeat the attacker and check the wagon. Tess returns to Lantern Vale. Talk to Mira for the keeper’s key quest.
2. Watch for the district bell and local supplies. Lantern Vale has a bank. Outside it, look for a trading city, fort or college to deposit valuables. Approach discoveries to record their locations on your explored map. Zoom in for names. Dim squares mark resolved sites.
3. **Journal** tracks campaign objectives. Your actions in the orchard change the people you meet at home. Follow the veterans to the lift and decide what the last hour is worth. Further fractures remain playable after the ending.
4. Each gate opens onto a detached puzzle chamber before the warden. Dodge the warning circles. Solve the mechanism, beat the guard and search for the socketed weapon before taking the upper arch. The lower arch returns to the surface. Reloading puts you outside the entrance and keeps completed locks, slain guards and claimed caches.
5. Tap **Chronos** or press **Z** to pause and select an unlocked power. Rewind restores up to three seconds of movement and health while alive. Echo repeats recent hits. Time Stop freezes ordinary foes. Acceleration doubles movement speed. Decay exposes nearby enemies and breaks seals. Restoration repairs and heals. Time Shift opens seals and grants eight seconds of protection. Recharge at lanterns, by parrying or by killing enemies.

The first trip east crosses several climate bands. Watch for tall grass, woodland ambushes, dust storms, blizzards, bogs, eruptions, pressure plates and rockfalls. Some discoveries require nightfall, supplies, a fight or a time power. The same events can reappear in different sectors.

To exercise the campaign against a disposable database, start `npm run demo` from `backend/`, set `WWT_API_BASE_URL=http://127.0.0.1:43128` and run Godot with `--headless --path game --script res://tests/campaign.gd` from the project root. The test uses isolated local slots and scripted victories. It refuses other API URLs.

## Temporary cheats

In Classic or Broken Hours, use **Menu → Cheats** or press **F3** during play. Tap a button or use the arrow keys and Enter. **Resume** returns to the game with your changes active.

![Testing a level 101 character in mobile WebKit](docs/phone-cheats.png)

- **No damage** blocks hits, traps, burns and hot ground. You can still practice guards and parries.
- **Infinite stamina** refills stamina and stops drains from movement, actions and enemy siphons.
- **Move speed** sets a multiplier from 0.5× to 5× for walking, sprinting and moving while guarding or attacking. The multiplier leaves rolls and attack timing alone.
- Use the **Level**, **Stat points** and **Skill points** rows to add 1 to 100,000 at a time. Each added level also grants one of each point. Level caps at 1,000,000. **Spend stats** and **Spend skills** open the normal screens. Back returns to Cheats. **Max all skills** instantly learns all 60 skills at rank 3.

The game saves a checkpoint when you start a test. As long as the **TEST • NO SAVES** indicator is on, all character progress, including vault changes and deaths, stays in memory. Switching off both toggles keeps the test active. Choose **End test → Confirm restore** to reload the checkpoint and resume saving. Switching slots, returning to the title or reloading also discards the test. Inside a building or dungeon, the checkpoint uses the usual surface return point.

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
- Touch a cell to select gear or use the side arrows. **Equip / use** activates it. At a bank, select a cell in either grid and tap **Move**. **Drop** asks for a second tap.
- Open **Map** to drag the map or use the zoom and center buttons. **Journal** opens collected clues. Use the numbered buttons for shops and riddles.
- **Bag → Title** saves before you leave. Safari holds its own playthroughs and cached sectors in browser storage. Clearing site data or changing origin can make that progress unavailable. Keep the PC running to open or reload the game and discover new ground.

Godot exports a single-threaded WebGL build. The world fills the canvas. Touch controls overlay the extra scenery at the sides, leaving room for the centered menus. The web build uses the page's own API base. Windows retains the existing keyboard, mouse and port 43126 defaults.

## Exploring the world

A new playthrough starts six metres south of the lantern in Lantern Vale, a town in **Bellmarch**. Continue highlights the last active slot. Press **T** in the bag to save and return to the title. The first visit requests a 3×3 neighborhood. Starting the game and exploring can permanently create missing server recipes. Complete neighborhoods load from disk. Missing boss definitions are fetched separately. Walking east into **Orchard End** with the first nine sectors cached requests only the three new sectors along the eastern edge.

Recipes and verified content live under `user://worlds/`, grouped by backend URL, world identity and schema. The reader supports prototype-v1 and frontier-v1 through frontier-v6. New sectors use server-authored biome and enemy definitions and download bank meshes only for towns. Sectors with a relic also use a downloadable pedestal. A damaged or missing asset can be downloaded independently. An unexpected server world identity stops new discovery and preserves existing local content. On the first visit after the wildlife update, connect to fetch any missing habitat packs. Fully cached ground remains playable offline. Mist marks missing sectors. Reconnect and press **R** to continue. Player position, inventory and timeline changes are outside this cache.

Each sector you walk through is a Voronoi cell. The closest sector site determines your location, danger and the neighborhood to acquire. The map draws the same irregular boundaries. Underneath, the server still stores 800-metre squares so every cached recipe and placement keeps its address. A moving 5×5 window of 32-metre chunks draws the terrain. Nearby chunks share an integer origin to keep movement precise far from spawn.

Bellmarch always contains Lantern Vale. Each other new recipe has a 10% chance of a town on first generation. Existing towns stay put, including those acquired before you visited. The lantern, trails, scouts and occasional sunstones also appear in the wilderness. Look for paved crossings at streams. An in-game day lasts eight minutes of play. See [Adding world content](CONTENT.md) for biome, model and versioning details.

The upper-right panel shows the current sector name above the local town or biome. The lower-right counter shows the frame rate in frames per second (FPS) while playing. [See the gameplay screen](docs/bellmarch.png).

**Danger** shows the stored sector level. New sectors take the discovering player's level at acquisition, including prefetched neighbors. The first insert wins and the level is bounded to 0–1,000,000. The atlas defaults to level 1. Prototype sectors stay at level 1. Returning at a different level or switching playthroughs leaves that difficulty unchanged.

### World map

Press **M** during play to pause and open the north-up map. The arrow shows the traveler's position and facing. Pan with **WASD**, the arrow keys or a mouse drag. Zoom with **+** and **−** or the mouse wheel. Press **Space** to center on the traveler. Click **Back** or press **M** or **Backspace** to return to play.

In the isometric view, north is up-right and east is down-right. The gold needle points toward the current objective. Follow it to Mira, the wolf den, a reward or a known gate. The map adds a labeled flag only when you have charted the local destination. The bearing is a straight line. Look for paved crossings to get past water.

Each slot charts terrain within roughly 26 metres of the traveler in two-metre cells. Entering a sector starts charting its nearby ground. The rest stays hidden until you explore it. [Zoom out to see the names of sectors you have entered](docs/sectors.png). Your current sector appears in mint. A quest can mention a distant place without revealing it on the map. The map records paths, water, biomes, houses, shrines and the current boss entrance as you discover them. Opening or panning the map never requests recipes.

[Sector names](scripts/sector_names.gd) stay the same across slots, deaths and offline visits. Their internal addresses still identify cached terrain, quests and discoveries. Map history lives in the playthrough's local saves and stays available offline, even for distant areas. A save made before the map existed begins charting at its saved position. Previously downloaded sectors are shared across slots and cannot establish where that traveler walked.

### Fast travel

Walk within 4.2 metres of a lantern shrine to link it. Try the lantern just north of your starting position, then find one in another sector. Each sector has a shrine near its center. Gold shrine diamonds turn mint when linked. Links belong to the current life in this save slot. After dying, visit the lanterns again.

Choose **Map → Waypoints** or press **F** to review linked destinations, their levels and fares. To depart, stand by a linked lantern outside combat, choose **Travel**, select a destination and confirm with **Travel** or **Enter**. Rest remains available as a separate interaction. A trip costs 3 coins plus 2 for every 800 metres of straight-line distance, rounding the distance up. One sector east costs 5 coins. One east and one north costs 7.

Travel works offline when the destination and its surrounding sectors are fully cached. Missing terrain or a failed save cancels the fare. The trip reveals no terrain between the two shrines.

![Linked shrines with danger levels and fares in a test save](docs/waypoints.png)

## Your first playthrough

Three strokes of the bell were supposed to end the war. Only two rang. In the [illustrated prologue](art/prologue.md), Orrin, Vale, Nell and Mira tell you what happened in Lantern Vale. Your first lead is Mira’s wolf bounty, west of the starting shrine.

Tap the picture or **Next**, click, or press **Enter**, **Space** or **→** to advance. **Back** or **←** returns to the previous scene. **Skip intro** or **End** goes straight to play. The game waits for you on each scene. Turn off **Menu motion** to remove the animated effects.

The prologue plays on a new adventure, including when you switch to an empty slot from the bag. Continuing or respawning skips it. Select **How to play → Watch intro** on the title screen to replay it without changing a save or contacting the server.

Look for a two-pixel white outline around the traveler, villagers and enemies. Objects and villagers within 4.2 metres get a four-pixel outline. Enemies get the thicker line when their bodies are within the next attack's arc and reach. A common sword or axe reaches 3.45 metres, rare drops reach up to 4.43 metres and fists reach 1.9 metres. The near edge of an enemy counts, so a common blade can touch an ordinary foe centered about 4.13 metres away. The button names the nearest interaction when no enemy is in your swing.

Approach the maple just above and left of the starting spot. Press **Q** to equip the axe. Press **J** or tap **Chop** six times, allowing each chop to land. A fallen tree gives three wood. Open the gold chest to the right of the shrine for coins, healing herbs, two berries and a weapon. Fight the two Straw mantises near the stream and pond. Parry the bite or sidestep the bite and roll away from the marked leap. Strike when the mint ring pulses. Each drops a shell and a mantis blade. Press **I** and then **C** to turn the wood and both shells into a vest.

| Input | Action |
| --- | --- |
| F11 or Alt+Enter | Toggle fullscreen from any screen. The desktop game remembers the setting |
| WASD or arrows | Move |
| Shift | Toggle sprint. The HUD shows **RUN** while enabled |
| Space | Roll about 8 metres on open ground with brief damage immunity |
| J or left click | Attack or perform the indicated action. Time follow-ups to the mint band |
| K or right click | Hold to guard against frontal attacks. Press just before contact to parry |
| Q | Cycle through weapons in the bag |
| WASD or arrows in a grid | Select a cell |
| Enter or E in the bag | Equip a weapon or use a consumable |
| Delete twice in the bag | Discard the selected stack. Another key cancels. |
| Tab at a bank | Switch between bag and vault |
| Enter or E at a bank | Deposit or withdraw the selected item or stack |
| E | Optional shortcut for the nearest interaction |
| Arrows and Enter, 1–4 or click | Choose a reply in a conversation |
| L | Read the field journal, or talk to Mira at her stall |
| Left or Right in journal | Turn the page |
| T in inventory | Save and return to the title |
| 5 or 6 at an outfitter | Sell items or repair weapons |
| 1–4 at Mira's stall | Accept or collect the bounty, buy an herb, improve the equipped weapon or reinforce armor |
| B in inventory | Switch fighting style from level 2 |
| H / V | Use an herb for 35 HP or blue berries for 55 stamina |
| U / P / G / R in the bag | Open Stats, Skills, Armor or Recipes |
| O in the bag or bank | Sort the selected grid |
| X in the bag | Enhance the equipped weapon or remove a crystal |
| M | Open or close the world map |
| F | Review waypoints and travel from a linked lantern |
| F1 | Pause or resume. Choose Controls for the keyboard and mouse guide |
| Backspace | Go back without leaving fullscreen |
| I | Pause and open or close the inventory and playthrough menu |
| C in inventory | Craft and equip the shell vest for five extra defense |
| 1, 2 or 3 in inventory | Save and switch playthroughs |
| F5 while playing | Save immediately |

A base sprint covers 15.5 metres per second for 10 stamina. Running eight metres costs about 5.2 stamina on open ground. A roll costs 23 stamina and grants brief immunity.

### Fishing and visiting houses

Stand on dry ground within 3.4 metres of open water. When **Cast** appears, use the primary action. No rod purchase is required. Wait for the float to dip, then press again during the 1.15-second **Reel** window. Moving away, guarding, rolling or engaging an enemy ends the cast. Try the river southeast of the shrine, beyond the mantis. [See the bite indicator](docs/fishing.png).

Eight fish use the shared rarity curve, from river perch (50%) to crown koi (0.01%). Eat one in the bag to restore health and stamina, store it or sell it to an outfitter. If your bag is full, you release the catch.

Approach the steps of a cottage, choose **Enter**, and walk toward the [resident inside](docs/cottage.png) to talk. The door marked **Outside** returns you to the street. Cottages have their own camera and stay off the map. Saving inside keeps your progress and resumes at the outdoor doorway. [Compare the 32 models with their dialogue portraits](docs/villagers.png).

### Inventory, banks and death

A new slot starts at level 1 with a sword and an axe. **I** opens the 8×8 bag. Swords occupy 1×2 cells. Axes and shields occupy 2×2. These footprints also apply in the bank. Selecting any covered cell selects the entire item. Your equipped weapon stays in the grid. Only your strongest carried shield adds defense. Examples of full stacks include 50,000 coins, 20 wood or shells, 10 herbs or fangs, or 5 sunstones. A full bag leaves unclaimed resources and chests in place. Enemy loot that won't fit stays at the enemy's home until collected or the life ends.

Use **Sort bag** or **Sort vault** to pack large gear first and merge partial stacks alphabetically. At a bank, tap the desired grid or use **Tab** first. Sorting keeps the same weapon equipped.

Look for the **Bank** sign just southeast of a town shrine. Press **E** nearby. All banks in a slot share one 12×8 vault. Use **Tab** to select the other grid and **Enter** to move a stack. Click **Back** or press **Backspace** to leave. A deposited weapon retains its exact stats and upgrades. Older grids expand on load, preserving every item and the equipped weapon even when both grids were full.

**Death returns you to Lantern Vale in Bellmarch at level 1 with zero XP, full health and stamina, an empty bag and fists. Banked items survive.** Armor, styles, quests, map exploration and changes to the world reset for this life. Other slots, cached assets and sector danger stay intact. Recover a banked weapon or open the starter chest to rearm.

Each swing that hits an enemy costs one durability, even if it hits multiple enemies. Misses cost stamina only. Check the remaining durability on the HUD or select a weapon in the bag or vault. A broken weapon frees its grid cells and equips the next available weapon. With empty hands, use **J** or **Punch** at close range.

| Weapon | Full durability | Hits to fell a tree | Wear per chop |
| --- | ---: | ---: | ---: |
| Axe | 100 | 6 | 1 |
| Sword | 80 | 18 | 3 |

Partial cuts survive saving and reloading. Fists cannot harvest wood.

### Selling, repairs and crafting

Ask Mira to **Show me your wares and bounties**. Outside Lantern Vale, choose **Show me supplies and trades**. [See the shop on mobile](docs/shop.png).

- **Sell (5)** lets you select any cell of a carried item. Check the offer and confirm twice. Each sale takes one item from a stack. Worn weapons fetch less.
- **Repair (6)** restores a sword or axe for one coin per five missing durability, rounded up. Confirm the quote to keep its stats and upgrades. At zero durability the weapon breaks permanently.
- **Bag → Armor → Shell vest** (shortcut **I**, then **C**) consumes 3 wood and 2 shells to make and equip a shell vest (+5 defense). At the outfitter, **4** adds 9 defense for 20 coins and 2 fangs.
- **3** improves the equipped weapon. Tempering costs 10 coins, 3 wood and 1 fang. Sunforging a tempered weapon costs 25 coins and 1 sunstone.

### Weapon crystals

Equip a sword or axe. Open **Bag → Enhance** (**I**, then **X**) to see how many crystals it holds. Common weapons have no sockets. Fine has one, Rare two, Epic and Legendary three, Mythic and Astral four, and Eternal five. The weapon keeps its original rolls, element, honing and other upgrades.

Choose a crystal and select **Craft & fit**. Each weapon accepts one of each type. If you have a loose crystal, **Fit** uses it first.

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

Find Mira just west of the starting shrine. Talk to her, choose **Show me your wares and bounties**, then choose **1** for her bounty. Take the west road around the first ridge, pass Flint and look for the gold-collared wolf in the pines 132 m west of the shrine. The wolf flanks you, crouches and commits to the marked line. After a sidestep it alternates between a second charge and a pounce. Sidestep or face it and press **K** just before impact. The first 0.17 seconds of guard can parry, stunning the attacker for 1.25 seconds. Repeated taps have a 0.64-second cooldown. Holding guard drains stamina and a regular block costs 22 stamina. Attacks from behind bypass guard.

Watch the enemy's motion and ground ring. Orange signals a windup, red signals imminent danger and mint marks the opening. Roll input stays queued for up to 0.16 seconds. A roll can cut short recovery after contact. Sprinting spends 10 stamina per second and leaves enough for one roll. Regeneration resumes after 0.38 seconds at 32 per second. A parry restores 12 stamina.

### Timing a combo

Land a **slash** with **J**, left click or the main touch button. Press again when the moving mark reaches the mint band and **NOW** lights up. The **thrust** has 32% more reach, a narrower arc and 125% damage. Wait for the second **NOW** to trigger the **spin**, which hits all around you for 180% damage. Walls still stop all three attacks. The blade checks for contact throughout each attack. A swing can catch several enemies, damaging each once and costing just one point of durability. A pale flash means damage. An amber flash means an elite guarded the blow. Wait for the mint ring.

Each window lasts 0.20 seconds. With the starting sword, aim for about 0.37 seconds after the first press and 0.44 seconds after the second. Weapon speed and Quick edge change the rhythm. Timing widens the combo window. Pressing early, missing, taking damage, guarding, rolling, pausing or changing weapons breaks the chain. Each strike consumes stamina. The same rhythm works with fists at shorter range.

Higher danger increases enemy health, damage and XP, and shortens warnings. Coin rewards from enemies and errands stop growing at danger 100 so even a late-game payout can fit in the bag.

Return to Mira for 20 coins, a sunstone and 30 XP. Mira pays once per life. Outside Lantern Vale, outfitters trade a sunstone for two fangs and one shell. Previously accepted wolf bounties remain payable. A kill before accepting still counts. Use fangs, wood and coins to temper the active weapon (+7 attack). A sunstone and coins upgrade it to Sunforged (+18 total). Each weapon improves independently. A shell vest can gain another 9 defense with two fangs and 20 coins. Forest wolves and meadow rams provide additional fangs.

At level 2, open the inventory and press **B** to cycle through Duelist (+20% attack), Warden (+8 defense) and Scout (+40 maximum stamina). Only one bonus applies at a time. Changing styles does not refill stamina.

### Hunting trophies and armor

Every roaming species has its own trophy, including wolf pelts and hawk feathers. Outfitter prices reflect the species' rarity within its habitat. Existing shell, fang and weapon drops still apply. When your bag is full, return to the nest for normal drops or visit a shrine for elite rewards.

Open **Bag → Armor** (**I**, then **G**) and choose **Craft & equip**. One fitted piece per slot stays on the character for this life. The [five pieces together](docs/armor.png) add 16 defense before reinforcement.

| Slot | Piece | Materials | Defense |
| --- | --- | --- | ---: |
| Head | Hunter's hat | 1 wolf pelt, 2 flax | 3 |
| Chest | Shell vest | 3 wood, 2 shells | 5 |
| Hands | Claw gloves | 2 mantis blades, 2 flax | 2 |
| Legs | Horn leggings | 2 beetle horns, 1 resin | 4 |
| Feet | Trail shoes | 1 wolf pelt, 1 iron | 2 |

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

Roaming enemies, gathering spots, weapon grades and chest coin rewards use the [same rarity curve](scripts/market.gd). Each list starts at 50%, ends at 0.01% (one in 10,000) and sums to 100%. The curve adapts to the list length. A spot selects one of 256 materials. A chest awards 12, 18, 30, 60, 120, 240, 480 or 960 coins and always rolls a weapon. An ordinary enemy has a separate 25% chance to drop a weapon, so an Eternal weapon drops from about one in 40,000 ordinary enemies. Existing carried and banked weapons retain their rolls, including legacy Eternal + grades.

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

Rock spurs cut across the direct line between shrines. Follow the winding trail around the ends or scout a shortcut between the broken ridges off the road. The map records outcrops as you walk past them. Paths straighten at field posts, mission sites and sector crossings.

![A trail bending around a rocky pass](docs/passes.png)

### Biomes and wildlife

Each sector has one biome or a single split between two. A value of 1.25 means 75% forest and 25% desert by area. Walk straight across that sector and you will cross at most one internal boundary. The sector picks one palette from Dawn, Dusk, Pale, Rose, Jade, Rust, Iris and Ash. Each habitat keeps one base color throughout its part of the sector. Ground and grass fade into the next palette near the dividing line and across sector edges. Each tree picks one of three related hues. Bark and deep shadows keep their original colors. The map shows the 64 distinct habitat and palette combinations.

![Forest fading into desert in a test sector](docs/biome-fade.png)

**Ice** carries momentum. Start turning or braking early, especially after sprinting. At normal walking speed it takes about half a second to coast to a stop. Steering becomes easier as you leave the ice. Rolls still give a quick escape.

![Ice crystals and the slippery ground indicator](docs/slippery-ice.png)

**Lava** has walkable dark rock and glowing orange patches with yellow rims. When the heat meter appears, get off the glowing patch within one second. Staying costs 12% of maximum health, rounded up, then the same amount every 0.75 seconds. Ward reduces the damage. Moving to cool ground immediately clears the meter. Main trails and town centers stay cool. Rivers and deep pools still block movement.

![Burning on a hot patch with a safe route across the dark rock](docs/hot-ground.png)

**Continue** keeps the same playthrough. Older sectors use their strongest recorded habitat, with meadow at the origin. Previously explored land is recolored once. Unexplored ground stays hidden.

![Example of an explored four-sector loop with meadow, desert and rocky ground](docs/sector-route.png)

This test traced a synthetic loop through an older world. Both eastern sectors show desert. The return leg passes through rocky terrain before reaching meadow.

Every habitat has [eight roaming species](BESTIARY.md). The roll is per nest, so returning to the same spot or reloading a save keeps the same opponent. Wolves and Ember beetles live only in forests. The west side of Lantern Vale becomes forest 90 metres west of the shrine. The gold-collared quest wolf always appears at its den until defeated. The two Straw mantises near town always drop shells.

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

Roll out of the red circle before it flashes. Winning unlocks the next tier and awards a shield. If the bag is full, free a 2×2 space and collect it at any lantern shrine. Press **E** by the arena arch to leave. Arena travel never charts overworld terrain. If you quit during a fight, Continue returns you to the entrance and the unfinished fight resets. Death clears the journal and boss progress along with the rest of that life. Cached definitions work offline. If one is missing, reconnect and press **R** in the journal or at the entrance.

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

Look for **!** above the nurse, veteran and lamplighter. Accepting work tracks the next task on your compass. Open **Journal** or press **L**, page left or right, then choose **Select** or **Enter** to track another job. The first page returns you to the main story. Lantern Vale offers three starting jobs.

- **The torn satchel** starts with Nell in Lantern Vale. Take two herbs to the courier east of the shrine, carry the satchel north to the medic and bring back a receipt. A level-one sector pays 20 coins and 45 XP.
- **The missing patrol** starts with Orrin. Find the miner on the west road, hunt the winged Ashwing at the nest, report to the southern scout and bring the report back. A level-one sector pays 55 coins, 100 XP and a sunstone in addition to the kill XP.
- **Keep the lamps lit** starts with Vale. Gather two flax and one resin, make a lamp wick in Recipes and deliver it for coins and XP.

Other towns draw up to three jobs from a book of **248 commissions**. Meeting a client reserves that job for the rest of the life, even if you defer it. When all 248 have been offered, new clients have no further orders until the next life. Accepted jobs from older saves retain their original tasks.

Check the journal for the current step. For field challenges such as a parry or a third-strike finisher, track that order and perform the action in any sector. For a dawn or dusk watch, rest at the specified sector's lantern. Deliver the finished item to the named recipient and return to the client for payment.

Each commission has its own recipe in addition to the seven above. Tracking a commission takes you to its ingredient in **Materials** and product in **Recipes**. Page through the lists with the arrows. You can also use finished supplies to heal, recover stamina, repair a weapon or sell for coins, depending on the item.

Rewards increase with sector danger. A full bag leaves the payment available. Quest steps and tracking persist with the current life.

### Local saves

From the bag, use **Title** or **T** to save and return to the title screen.

- **Delete save** lets you choose a slot, check its details and confirm deletion. Continue highlights a remaining readable slot.
- **New game** highlights an empty slot when one is available. Select an occupied slot and [confirm Overwrite](docs/overwrite.png) to start fresh. The old save stays on disk through the prologue and initial loading. The first successful save writes the new adventure to both recovery copies.
- Both actions default to **Cancel** and work on damaged slots. Confirming permanently clears that slot’s map, quests, progress, carried items and **bank vault**. Other slots, settings and downloaded world content stay intact.

Three independent playthroughs share the downloaded world. Each stores position, facing, time, stats, equipment, inventory, harvested objects, opened chests and defeated enemies. Living enemies return to full health and their patrols when their chunk loads again. Switch to an unused slot to see the original tree and the starter weapons. Switch back to see the stump and your own inventory.

Saves live in `user://worlds/<backend hash>/<world ID>/journeys/`, alongside the immutable `v1/` cache. Godot saves every ten seconds of play, on rewards, rest, equipment or inventory changes, slot switches, loss of focus and normal exit. Each slot alternates between two checksummed snapshots. The newest readable revision wins. If both are damaged, choose another slot while preserving the affected files. Back up the entire world directory to keep both progress and offline content.

On Windows, install the standard editor with `winget install --id GodotEngine.GodotEngine --exact --source winget --scope user`. Restart your terminal after installation to pick up PATH changes; if command aliases are unavailable, run the executable from the installation directory.

## Rendering and models

The window starts at 1280×960. The 640×480 design area stays centered. A widescreen display reveals more world on each side, about 853×480 logical pixels at 16:9. Nearest filtering and proportional scaling fill the display even when a whole-number scale would leave borders. The Compatibility renderer uses flat vertex colors and stepped lantern light. Scene and font antialiasing are disabled.

The orthographic camera looks across the world at 45° yaw and 35.264° downward tilt. This gives all three axes equal scale in the isometric view. WASD and the arrow keys follow the screen.

At 480 logical pixels high the view spans 40 metres vertically in the image plane (12 pixels per metre). The camera tracks in whole pixels and takes larger steps as the traveler moves farther from center. After a stall it closes the gap to within 12% of each viewport dimension on the next rendered frame. The traveler walks at 5.35 m/s and sprints at 8.6 m/s regardless of camera lag.

The courtyard measures 64 metres between opposing wall centers. The traveler stands about 1.86 metres tall, the stone lanterns reach 3 metres and the maples inside the walls range from roughly 11 to 17 metres. Foreground branches cut away around the traveler to reveal the path. The forest beyond the walls is scenery.

The [Dead Cells art breakdown](https://www.gamedeveloper.com/production/art-design-deep-dive-using-a-3d-pipeline-for-2d-animation-in-i-dead-cells-i-) inspired the small silhouettes and sharp edges. This project renders original 3D models in real time.

Godot imports the checked-in GLBs from `assets/`. Edit `art/build_models.py` to regenerate the models with Blender 5.3.1. Run this from the repository root, then let Godot reimport the assets. Append `-- --duo` to rebuild just the wolf and beetle, `-- --woods` to rebuild the six other woodland species, or `-- --people` to rebuild the villagers, counter and fitted armor. Use `res://tests/villager_gallery.gd` with a graphical Godot renderer to refresh the portrait comparison.

```powershell
& 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe' --background --factory-startup --python-exit-code 1 --python game/art/build_models.py
```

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

The test starts the world scene at (794, 400) metres using an isolated test cache and walks across X = 800 and back. It checks the initial two POSTs and twelve stored recipes before acquiring additional neighborhoods for the boss routes. It also checks terrain seams, camera steps, repeatable layout, offline travel, missing-sector restrictions, world identity and damaged asset recovery. [Inspect the result](http://127.0.0.1:43128/world?x=1&y=0&radius=2) before stopping the demo. Stopping it discards the temporary world.

The same run invokes `tests/gameplay.gd` offline with isolated saves. It checks tree collision, chopping, independent slots and restart, chest loot, sprinting, dodging, damage immunity, both weapons, two meadow encounters, leveling, crafting, respawn, shrine rest, autosave and recovery after an interrupted write.

The expedition checks cover 42,025 sector names, signed world limits and the available space for long labels. The map checks cover hidden prefetched terrain, sector entry and backtracking, blocked boundaries, negative coordinates, keyboard navigation, pause behavior, independent slots, offline reload and pre-map save compatibility.

The gameplay checks also visit two lanterns, travel in both directions offline and verify fare rollback, hidden terrain and death resets. They exercise all socket counts, removal with a full bag, vault persistence, malformed saves and kill rewards from lightning and poison.

The same run checks a level-13 crossing and a level-one offline visitor, road alignment, fen weights, a wolf charge and parry, the three-hit combination, merchant transactions, bounty and gear persistence, fighting styles, level 1 resets, bag limits, vault transfers, migration, procedural stats and save isolation. The progression checks simulate levels 1,000, 10,000 and 100,000, spend points, reload gear and verify every skill rank. Combat tests reposition the traveler between checks and supply extra crafting materials for the final upgrades.

The suite also tests multi-cell gear and migration of completely full grids. It checks the 10% cutoff and clue sequence with controlled rolls, gate location and requirements, journal persistence, all four warden patterns, the Ashwing, recovery windows, the damage cap, a simulated arena victory, resident uniqueness and errand persistence, shield rewards, map isolation, riddle answers and death in the arena. Title checks cover preview, prologue navigation, Continue, saved settings, cancellation, delete, overwrite, damaged copies and recovery.
