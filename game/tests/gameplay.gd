extends RefCounted
## Runs in the exploration test's isolated cache. Never uses real playthroughs.
const World := preload("res://scripts/world.gd")
const Stock := preload("res://tests/stock_fixture.gd")
const Journey := preload("res://scripts/journey.gd")

var game: World
var tree: SceneTree
var failed := false


func check(condition: bool, detail: String) -> void:
	if not condition:
		failed = true
		push_error(detail)


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	tree.root.push_input(event)
	event.pressed = false
	tree.root.push_input(event)


func _action(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)


func _find(group: StringName, id: String) -> Node3D:
	for obj in tree.get_nodes_in_group(group):
		if game.is_ancestor_of(obj) and (obj.id if group == &"enemies" else obj.get_meta("id")) == id:
			return obj
	return null


func _place(pos: Vector3) -> void:
	game.player.position = pos
	if not game.room:
		game._follow_ground()
	game.camera.snap_to_target()


func _loaded() -> bool:
	for i in 120:
		await tree.process_frame
		if game.started and game.pending.is_empty():
			return true
	push_error("Load failed: %s / %s / %s" % [game.problem, game.hud.info, game.journey.fault])
	return false


func _restart() -> bool:
	var source := game.cache
	game.queue_free()
	await tree.process_frame
	await tree.process_frame
	game = load("res://scenes/world.tscn").instantiate()
	game.cache = World.Cache.new(source.api, source.root.get_base_dir())
	tree.root.add_child(game)
	return await _loaded()


func run(scene: World) -> bool:
	game = scene
	tree = scene.get_tree()
	game.saves_enabled = true
	game._start(1)
	if not await _loaded():
		return false
	var start := game.player.position
	check(game.journey.weapon == -1 and game.journey.inventory.pack.count(null)==64 and
		game.journey.defense()==0,"New timeline must start unarmed")
	# Supply fixed legacy weapons for exact wear, timing and save checks.
	game.journey.inventory = Journey.Inventory.new(true)
	check(game._save(),"Save fixed test loadout")
	if not await _fast_travel() or not await _crystals():
		return false
	if not await _fieldcraft(start):
		return false
	_harvest_sites()
	if not await _errands():
		return false
	_place(start)
	await _swept_hits(start)
	if not await _encounters(start):
		return false
	game._start(1)
	if not await _loaded():
		return false
	var initial_map := game.journey.chart.snapshot().duplicate()
	var initial_hour := game.journey.hour
	var river := game._local(Vector2i(415, 390))
	var shore := river + Vector3.LEFT * 4
	check(game._water(river) and game._water(game._local(Vector2i(385,390))), "River and pond must block walking")
	game.player.position = river + Vector3.RIGHT * 4
	game._moved(shore)
	check(game.player.position == shore, "Knockback crossed water")
	game.player.position = river
	game._restore_dry_ground()
	var landed := game.player.position
	var displacement := Vector2(landed.x - river.x, landed.z - river.z)
	check(not game._water(landed) and displacement.length() < 6 and is_equal_approx(landed.y, game.height_at(landed)),
		"Expected a nearby shore at ground height, got %s from %s" % [landed,river])
	_place(start)
	game.journey.change_style()
	check(game.journey.style == 0, "Styles unlock at level 2")
	_key(KEY_F1)
	check(game.paused and game.hud.pause_page == "pause" and not game.player.controls_enabled, "Menu must pause play")
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	check(game.hud.pause_page == "controls", "Controls must open from the pause menu")
	_key(KEY_BACKSPACE)
	check(game.hud.pause_page == "pause", "Back should return to the pause menu")
	_key(KEY_BACKSPACE)
	check(not game.paused and game.player.controls_enabled, "Back should resume play")
	game.tap_game(game.hud.MENU_BUTTON.get_center())
	game.tap_game(game.hud._menu_rect(3).get_center())
	check(game.paused and game.atlas.visible, "Pointer menu should open world map")
	game.tap_game(game.atlas.BACK.get_center())
	check(not game.paused and not game.atlas.visible, "Pointer Back should resume play")
	_key(KEY_M)
	check(game.paused and game.atlas.visible and not game.player.controls_enabled, "Map must pause play")
	check(game.atlas.goal.label == "Talk to Mira" and not game.journey.chart.revealed(Vector2i(-800,0)), "Explored goal marker")
	var zoom: int = game.atlas.zoom
	_key(KEY_MINUS)
	check(game.atlas.zoom == zoom - 1, "Map zoom")
	_key(KEY_EQUAL)
	Input.action_press("move_up")
	await _frames(10)
	Input.action_release("move_up")
	check(game.atlas.focus != game.atlas.traveler and game.atlas.zoom == zoom, "Map panning")
	_key(KEY_SPACE)
	_key(KEY_Q)
	_key(KEY_I)
	check(game.atlas.focus == game.atlas.traveler and not game.hud.menu and game.journey.weapon == 0,
		"Map recenter or input isolation")
	check(game.player.position == start and game.journey.hour == initial_hour and
		game.journey.chart.snapshot() == initial_map, "Viewing the map advanced play or revealed terrain")
	_key(KEY_ESCAPE)
	check(not game.atlas.visible and game.player.controls_enabled, "Map should close with Escape")
	_key(KEY_M)
	_key(KEY_M)
	check(not game.atlas.visible and game.atlas.journal == null, "Closing the map should release the chart")
	var crossing := game._local(Vector2i(417,397))
	check(game._water(crossing),"Road crossed the river for free")
	_place(game._local(Vector2i(414,397)))
	game._nearest()
	check(game.primary_label=="Build","No bridge action on west bank: "+game.primary_label)
	game._primary()
	check(game._water(crossing),"Built without Wood")
	game.journey.inventory.exchange({},{"Wood":3})
	game._primary()
	check(not game._water(crossing) and game.journey.bag.Wood==0,"Bridge cost or deck")
	check(game._water(crossing+Vector3.BACK*2),"Bridge opened unrelated water")
	var ground := game.height_at(crossing)
	_place(crossing)
	check(absf(game.player.position.y-ground)<.001 and ground>game.height_at(game._local(Vector2i(414,397)))+.25,"Player did not climb deck")
	var after_bridge := Journey.new()
	check(after_bridge.open(game.journey.folder,1) and after_bridge.changes.has("bridge/0/397"),"Bridge not saved")
	game.player.position = game._local(Vector2i(421,397))
	game._moved(game._local(Vector2i(414,397)))
	check(game.player.position.distance_to(game._local(Vector2i(421,397))+Vector3.UP*game.player.position.y)<.01,"Deck not traversable")
	game._nearest()
	check(game.primary_label!="Build","Charged twice from east bank")
	game.player.position = game._local(Vector2i(414,397))
	game._moved(game._local(Vector2i(421,397)))
	check(game.player.position.x==game._local(Vector2i(414,397)).x,"Return over bridge")
	# Build beyond the road and across the village pond from its north bank.
	for bank in [Vector2i(419,414),Vector2i(385,396)]:
		_place(game._local(bank))
		var site := game._bridge_site()
		check(not site.is_empty(),"Missing shore crossing "+str(bank))
		if not site.is_empty():
			game.journey.inventory.exchange({},{"Wood":3})
			game._build_bridge()
			check(game.journey.bag.Wood==0 and game._bridge_site().is_empty(),"Charge or overlap")
			var target := Vector2i(385,390) if bank.x==385 else Vector2i(424,414)
			check(not game._water(game._local(target)),"Unwalkable crossing "+str(target))
	_place(start)
	var prefix := "12,12/"
	var grove := _find("interactions", prefix + "grove")
	if not grove:
		push_error("Missing starting grove")
		return false
	var trunk := grove.global_position
	_place(trunk + Vector3.RIGHT * 2.0)
	Input.action_press("move_left")
	Input.action_press("move_up")
	await _frames(46)
	Input.action_release("move_left")
	Input.action_release("move_up")
	check(game.player.position.x - trunk.x > 0.76, "Tree should stop the player")
	await _action("attack")
	await _frames(25)
	var cuts := prefix + "grove/cuts"
	check(game.journey.changes.get(cuts) == 1 and game.journey.inventory.held().durability == 77
		and game.journey.bag.Wood == 0, "The sword must wear faster and barely cut")
	var partial := Journey.new()
	check(partial.open(game.journey.folder, 1) and partial.changes.get(cuts) == 1
		and partial.inventory.held().durability == 77, "Save lost tree progress or tool wear")
	_key(KEY_Q)
	for i in 6:
		check(game.journey.bag.Wood == 0, "Tree fell early")
		await _action("interact")
		await _frames(34)
	check(game.journey.inventory.held().durability == 94 and not game.journey.changes.has(cuts), "Axe wear or cut cleanup")
	_key(KEY_Q)
	check(game.journey.bag.Wood == 3 and not _find("interactions", prefix + "grove"), "Chop tree")
	check(game.journey.xp == 0 and game.journey.collect(prefix + "grove", {"Wood": 3}).is_empty(), "Tree XP or duplicate reward")
	var saved := game.player.position
	var walked_map := game.journey.chart.snapshot().duplicate()
	check(walked_map != initial_map, "Walking should reveal new ground")
	var facing: Vector3 = game.player.direction
	_key(KEY_I)
	check(game.paused and game.hud.menu, "Inventory must pause the game")
	_key(KEY_2)
	check(game.prologue != null and game.paused and not game.player.controls_enabled,"Bag skipped the new slot prologue")
	_key(KEY_ESCAPE)
	if not await _loaded():
		return false
	check(game._water(game._local(Vector2i(417,397))),"Bridge leaked across slots")
	check(game.journey.slot == 2 and game.journey.bag.Wood == 0 and
		_find("interactions", prefix + "grove") != null, "Second timeline lost its tree")
	check(game.journey.chart.snapshot() == initial_map, "Another slot's map leaked into a new playthrough")
	if not await _restart():
		return false
	check(game.journey.slot == 2 and game.journey.bag.Wood == 0, "Restart forgot active slot")
	_key(KEY_I)
	_key(KEY_1)
	if not await _loaded():
		return false
	if game.journey.slot != 1:
		push_error("Slot 1 could not be reopened: " + game.hud.info)
		return false
	check(not game._water(game._local(Vector2i(417,397))),"Lost bridge on reload")
	check(game.journey.chart.snapshot() == walked_map, "Offline reload lost explored ground")
	check(game.journey.slot == 1 and game.journey.bag.Wood == 3 and
		not _find("interactions", prefix + "grove"), "First timeline lost wood or regrew tree")
	check(game.player.position.is_equal_approx(saved) and game.player.direction.is_equal_approx(facing),
		"Saved position or facing changed")
	var chest := _find("interactions", prefix + "cache")
	_place(chest.global_position + Vector3.BACK * 1.5)
	await _action("attack")
	check(game.journey.book.learned.is_empty(),"Starter chest taught recipes")
	check(game.journey.xp == 0 and game.journey.bag.Coins >= 12 and game.journey.bag.Herbs == 2 and game.journey.bag.Berries == 2, "Chest loot")
	game.journey.stamina = 1
	_key(KEY_V)
	check(game.journey.stamina == 56 and game.journey.bag.Berries == 1,"Quick stamina control")
	_place(start)
	game.journey.stamina = 100
	await _action("sprint")
	Input.action_press("move_up")
	await _frames(21)
	Input.action_release("move_up")
	check(game.player.auto_run and game.player.position.distance_to(start) > 4.9 and game.journey.stamina < 99, "Sprint after releasing Shift")
	var per_metre := (100-game.journey.stamina)/game.player.position.distance_to(start)
	check(per_metre < 23/(game.player.ROLL_DURATION*game.player.ROLL_SPEED),"Sprint costs more than a roll per metre")
	print("Sprint stamina per metre = ",per_metre)
	await _action("sprint")
	check(not game.player.auto_run, "Second Shift didn't cancel sprint")
	await _action("stick_sprint")
	check(not game.player.auto_run, "Joystick sprint switched on automatic running")
	await _action("roll")
	game.player.hit(20, Vector3.RIGHT)
	check(game.player.roll_time > 0 and game.journey.health == 100, "Dodge failed")
	await _frames(30)
	game.player.hit(20, Vector3.RIGHT)
	game.player.hit(20, Vector3.RIGHT)
	check(game.journey.health == 80 and game.player.impulse.length() > 0, "Damage immunity or push")
	_key(KEY_H)
	check(game.journey.health == 100 and game.journey.bag.Herbs == 1, "Herb use")
	await _frames(60)
	var foe := _find("enemies", prefix + "ember")
	if not foe or foe.species!="Straw mantis" or foe.habitat!="meadow":
		push_error("Missing mantis")
		return false
	var before_coins: int = game.journey.bag.Coins
	var before_weapons: int = game.journey.inventory.pack.filter(func(v): return v is Dictionary and v.kind in Journey.Inventory.WEAPONS).size()
	_place(foe.global_position + Vector3.LEFT * 1.45)
	await _frames(53)
	check(game.journey.health < 100, "Beetle did not land its telegraphed attack")
	# Its next move is a leap. Step away from the locked impact point.
	_place(foe.global_position + Vector3.RIGHT * 4)
	for frame in 90:
		await _frames(1)
		if foe.cooldown > 0:
			break
	check(foe.opening() and foe.signal_ring.visible and foe.ring_paint.albedo_color.is_equal_approx(Color("50ffce")),
		"The bite and leap must signal an opening")
	_place(foe.global_position + Vector3.LEFT * 1.6)
	game.player.direction = Vector3.RIGHT
	await _action("attack")
	await _frames(8)
	check(foe.health == foe.MAX_HP - 16 and game.player.slash.get_surface_count() == 1,
		"Sword contact or slash missing")
	await _frames(14)
	check(foe.health == foe.MAX_HP - 16 and game.player.slash.get_surface_count() == 0,
		"One swing must only hit once")
	check(game.journey.inventory.held().durability == 76, "One unit of wear per connected swing")
	_key(KEY_Q)
	check(game.journey.weapon == 1, "Weapon switch")
	for i in 2:
		if not is_instance_valid(foe) or foe.health == 0:
			break
		_place(foe.global_position + Vector3.LEFT * 1.6)
		game.player.direction = Vector3.RIGHT
		await _action("attack")
		await _frames(34)
	check(not _find("enemies", prefix + "ember") and game.journey.bag.Shells == 0 and game.journey.bag.get("Mantis blade")==1,
		"Melee combat and enemy reward")
	check(game.journey.level == 1 and game.journey.xp == 5 and game.journey.max_health() == 100, "First defeat XP")
	var pond := _find("enemies", "12,11/ember")
	if not pond:
		push_error("Missing pond mantis")
		return false
	await _frames(34)
	_place(pond.global_position + Vector3.LEFT * 1.6)
	game.player.direction = Vector3.RIGHT
	for frame in 100:
		await _frames(1)
		if pond.windup > 0 and pond.windup < 0.07:
			break
	Input.action_press("guard")
	await _frames(10)
	Input.action_release("guard")
	check(pond.stagger > 0, "Parry the pond mantis before counterattacking")
	for i in 2:
		if not is_instance_valid(pond) or pond.health == 0:
			break
		_place(pond.global_position + Vector3.LEFT * 1.6)
		game.player.direction = Vector3.RIGHT
		await _action("attack")
		await _frames(34)
	check(game.journey.bag.Coins==before_coins and game.journey.book.learned.is_empty(),"Enemy gave coins or plans")
	check(game.journey.inventory.pack.filter(func(v): return v is Dictionary and v.kind in Journey.Inventory.WEAPONS).size()==before_weapons,"Enemy dropped gear")
	await _visit("mira")
	_key(KEY_1)
	game.tap_game(game.hud.PLANS.get_center())
	check(game.hud.service=="plans","Recipe counter inaccessible")
	var ids := {}
	for i in game.hud.PLAN_TABS.size():
		game.tap_game(game.hud._plan_tab_rect(i).get_center())
		for j in game.hud._catalog_count(true):
			var plan: int = game.hud.plan_id(j)
			check(not ids.has(plan) and Journey.Patterns.valid_id(plan),"Shop plan ID")
			ids[plan] = true
	check(ids.size()==584,"Incomplete recipe catalog")
	_key(KEY_1)
	game.tap_game(game.hud.MAKE.get_center())
	_key(KEY_ENTER)
	check(game.journey.book.learned.has(0) and game.journey.bag.Coins==before_coins-3,"Vest recipe purchase or duplicate charge")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	await _outside()
	check(game.journey.bag.Shells == 0 and game.journey.bag.get("Mantis blade")==2,"Only mantis blades should drop")
	_key(KEY_I)
	game.hud.cell = game.journey.inventory.pack.find({"kind":"Mantis blade","count":2})
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	check(game.journey.bag.Shells==2 and not game.journey.bag.get("Mantis blade"),"Trophy salvage failed")
	_key(KEY_C)
	_key(KEY_C)
	check(game.journey.armored and game.journey.bag.Wood == 0 and game.journey.bag.Shells == 0,
		"Crafting resources must be consumed exactly once")
	_key(KEY_I)
	await _frames(70)
	_place(game._local(game.spawn)+Vector3.FORWARD*5)
	await _action("interact")
	check(game.journey.hour >= 20, "Shrine rest")
	var revision := game.journey.revision
	game.save_timer = 10
	await _frames(4)
	check(game.journey.revision > revision, "Periodic autosave")
	if not await _restart():
		return false
	check(game.journey.slot == 1 and game.journey.hour >= 20 and game.journey.armored and
		not _find("interactions", prefix + "cache"), "Reopening offline lost the playthrough")
	if not await _hunt():
		return false
	if not await _bank_and_death(start, initial_map):
		return false
	_growth()
	_long_progression()
	_full_bag()
	if not await _recover_loot():
		return false
	var test := Journey.new()
	test.open(game.journey.folder, 3)
	test.inventory.exchange({}, {"Wood": 9})
	test.save()
	test.inventory.exchange({}, {"Wood": 2})
	test.save()
	var damaged := FileAccess.open(test._path(3, test.revision % 2), FileAccess.WRITE)
	damaged.store_string("interrupted")
	damaged.close()
	var backup := Journey.new()
	check(backup.open(test.folder, 3) and backup.bag.Wood == 9, "Save backup unavailable")
	var original := test._path(3, 1)
	var legacy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(original).substr(65))
	# Read an actual pre-tree snapshot, then save and reload its replacement.
	var previous := legacy.duplicate(true)
	previous.version = 6
	previous.erase("patterns")
	previous.changes["legacy:3,4/errand-1/index"] = 9
	previous.changes["legacy:3,4/errand-1"] = 4
	previous.armored = true
	previous.level = 10
	previous.health = 190
	previous.stamina = 145
	previous.training = {"stats":[1,1,0,0],"paths":[3,2,1,3]}
	var raw := JSON.stringify(previous)
	var old_file := FileAccess.open(original,FileAccess.WRITE)
	old_file.store_string(raw.sha256_text()+"\n"+raw)
	old_file.close()
	var migrated := Journey.new()
	check(migrated.open(test.folder,3) and migrated.health==100 and migrated.stamina==100
		and migrated.book.learned.has(16) and migrated.book.learned.has(0) and migrated.training.spent==9 and migrated.training.learned(Journey.Training.FINISH)
		and migrated.training.stats==[1,1,0,0] and migrated.bag.Wood==9,"Version 6 training migration")
	# Use a separate directory to leave both original backup fixtures in place.
	migrated.folder = test.folder.path_join("migrated-training")
	var reloaded := Journey.new()
	check(migrated.save() and reloaded.open(migrated.folder,3) and reloaded.training.spent==9
		and reloaded.training.learned(Journey.Training.MOMENTUM),"Migrated rank costs did not persist")
	legacy.version = 1
	legacy.weapon = 0
	legacy.bag = {"Wood": 9, "Herbs": 0, "Shells": 0, "Coins": 8000}
	for key in ["pack", "vault", "equipped"]:
		legacy.erase(key)
	legacy.erase("map")
	legacy.erase("reinforced")
	legacy.erase("style")
	legacy.erase("ranks")
	var payload := JSON.stringify(legacy)
	var file := FileAccess.open(original, FileAccess.WRITE)
	file.store_string(payload.sha256_text() + "\n" + payload)
	file.close()
	var upgraded := Journey.new()
	check(upgraded.open(test.folder, 3) and upgraded.bag.Wood == 9 and upgraded.chart.tiles.is_empty(),
		"Pre-map saves must open without inheriting charted areas")
	check(upgraded.bag.Coins == 8000 and upgraded.inventory.vault[0]==null, "Pre-grid coin stack lost or split")
	check(upgraded.save() and upgraded.open(test.folder, 3), "Migrated inventory did not reload")
	# Simulate a character who died under the previous level-zero rule.
	upgraded.level = 0
	upgraded.health = upgraded.max_health() - 7
	upgraded.stamina = upgraded.max_stamina() - 3
	check(upgraded.save() and upgraded.open(test.folder, 3) and upgraded.level == 1
		and upgraded.health == 93 and upgraded.stamina == 97 and upgraded.bag.Wood == 9
		and upgraded.bag.Coins == 8000 and upgraded.inventory.vault[0]==null, "Level-zero save migration")
	return not failed


func _fast_travel() -> bool:
	const W := World.Waypoints
	var original := game.journey
	game.saves_enabled = false
	var data := Journey.new()
	game._enter(data)
	if not await _loaded(): return false
	var home := Vector2i.ZERO
	var east := Vector2i.RIGHT
	check(W.destinations(data,home).is_empty() and not W.nearby(game),"Spawn linked unseen shrines")
	for invalid in ["1,2",{"1,2":{}},{"1,2":{"town":true,"danger":-1}},{"x,0":{"town":false,"danger":1}}]:
		check(not W.valid(invalid),"Invalid waypoint data accepted")
	check(W.fare(home,east)==5 and W.fare(home,Vector2i(-3,-4))==13,"Waypoint pricing")
	const R := World.Errands.Requests
	var site: String = game.cache.recipes[home].id
	R.answer(data,site,"home0",1,["link","hunt"],Vector2.INF)
	check(game.objective().get("metres")==W.CENTER,"Compass missed new lantern")
	_place(game._local(W.CENTER)+Vector3.BACK*2)
	check(game.survey_stage()==-1,"Unexpected shrine search")
	game.tap_game(game.hud.TRAVEL.get_center())
	check(game.hud.page=="travel" and W.known(data,home) and game.hud.routes.is_empty(),"First lantern link")
	_key(KEY_BACKSPACE)
	check(R.task(data,R.id(site,"home0")).code=="hunt","Travel panel missed first link")
	R.answer(data,site,"home1",1,["link"],Vector2.INF)
	R.answer(data,site,"home2",1,["link","night"],Vector2.INF)
	R.answer(data,site,"home3",1,["hunt","link"],Vector2.INF)
	var pinned := R.id(site,"home3")
	var request := R.id(site,"home1")
	_key(KEY_F)
	check(game.hud.info.contains("Already linked"),"Missing revisit hint: "+game.hud.info)
	check(R.task(data,request).code=="link","Old lantern credited")
	_key(KEY_BACKSPACE)
	check(W.travel(game,east).contains("linked"),"Unseen shrine allowed")
	# Simulate a separate physical visit to the other cached shrine.
	var east_landing := W.location(east,game.cache.recipes[east])+Vector2i(0,-2)
	data.anchor = game._key(Vector3.ZERO,east_landing)*game.SIZE
	data.offset = Vector2(east_landing-data.anchor)*Vector2(1,-1)
	game._enter(data)
	if not await _loaded(): return false
	# Cold caches can still be acquiring the eastern strip after the shrine loads.
	for frame in 300:
		if not game.busy: break
		await tree.process_frame
	# A randomly rolled predator can notice the traveler from the eastern
	# lantern. Isolate the fare checks from the explicit combat check below.
	for enemy in tree.get_nodes_in_group("enemies"):
		if game.is_ancestor_of(enemy):
			enemy.notice = 0
			enemy.alerted = false
	game.battle_hold = 0
	await _frames(8)
	var folder := original.folder.path_join("travel")
	data.folder = folder
	check(game.sector==east and W.known(data,east) and W.destinations(data,east).size()==1,"Did not link east")
	check(R.task(data,request).code=="" and game._lantern_notice().contains("Report to"),"Untracked lantern request lost")
	check(R.task(data,R.id(site,"home2")).code=="night","Parallel chain missed link")
	check(data.changes[R.TRACK]==pinned and R.task(data,pinned).code=="hunt","Changed pinned or future step")
	var refusal := W.travel(game,home)
	check(refusal.contains("more coins"),"Expected an unpaid journey refusal, got " + refusal)
	data.inventory.exchange({},{"Coins":14})
	game.battle_hold = 1
	check(W.travel(game,home).contains("combat") and data.bag.Coins==14,"Combat escape")
	game.battle_hold = 0
	var old_anchor := data.anchor
	var old_offset := data.offset
	data.folder = original._path(1,original.revision%2)
	check(W.travel(game,home).contains("Save failed") and data.bag.Coins==14 and data.anchor==old_anchor and data.offset==old_offset,"Failed save charged fare or moved traveler")
	data.folder = folder
	check(data.save(),"Failed to save visited shrines")
	_key(KEY_M)
	await _frames(2)
	game.tap_game(game.atlas.ROUTES.get_center())
	check(game.paused and not game.atlas.visible and game.hud.page=="travel","Map routes did not open")
	check(game.hud.routes.size()==1 and game.hud.routes[0].label=="Bellmarch" and game.hud.routes[0].shrine=="Lantern Vale","Waypoint confused the sector with its town")
	game.tap_game(game.hud._route_rect(0).get_center())
	game.tap_game(game.hud.BUY.get_center())
	if not await _loaded(): return false
	var restored := Journey.new()
	check(restored.open(folder,1) and restored.bag.Coins==9 and W.known(restored,home) and W.known(restored,east),"Travel snapshot lost fare or destinations")
	check(R.task(restored,request).code=="" and R.lantern_notice(restored,W.key(east)).contains("Report to"),"Lantern credit lost on reload")
	check(game.sector==home and W.nearby(game) and data.bag.Coins==9 and not data.chart.revealed(Vector2i(800,400)),"Travel revealed route or failed")
	check(W.travel(game,east).contains("Time Veil") and data.bag.Coins==9 and game.sector==home,"Underlevel travel charged a fare or moved the player")
	data.experience({},Journey.Progression.quest(1)*3)
	_key(KEY_F)
	check(game.hud.routes.size()==1 and game.hud.routes[0].label=="Orchard End","Offline return lost the named destination")
	_key(KEY_ENTER)
	if not await _loaded(): return false
	check(game.sector==east and data.bag.Coins==4 and not game._water(game.player.position),"Round trip or charge")
	data.restart_life()
	check(W.destinations(data,home).is_empty() and not W.known(original,east),"Waypoint leaked across lives or slots")
	game.saves_enabled = true
	game._enter(original)
	if not await _loaded(): return false
	if not failed: print("PASS: linked shrines, price, offline round trip, unseen route, save failure, combat and death")
	return not failed


func _crystals() -> bool:
	const Gems := Journey.Inventory.Crystals
	var data := Journey.new()
	data.inventory = Journey.Inventory.new(true)
	var inv := data.inventory
	var limits := [0,1,2,3,3,4,4,5]
	for grade in 8:
		inv.held().grade = grade+1
		check(Gems.capacity(inv.held())==limits[grade],"Socket capacity")
	inv.held().grade = 1
	inv.exchange({},{"Iron":1,"Mantis blade":1,"Coins":3})
	Gems.change(inv,0,true)
	check(inv.totals().Iron==1 and not inv.held().has("sockets"),"Common blade took a crystal")
	inv.held().grade = 2
	Gems.change(inv,0,true)
	check(data.power()==19 and inv.held().damage==16 and inv.totals().Iron==0,"Force changed the base roll or paid wrong cost")
	inv.exchange({},Gems.COST[1])
	Gems.change(inv,1,true)
	check(inv.held().sockets==["Force"] and data.bag.Resin==1,"Overfilled weapon")
	inv.held().grade = 8
	inv.held().element = "Storm"
	for index in range(1,5):
		if index>1: inv.exchange({},Gems.COST[index])
		Gems.change(inv,index,true)
	check(inv.held().sockets==Gems.TYPES and inv.held().element=="Storm","Element or crystals lost")
	Gems.change(inv,2,true)
	check(data.bag.get("Rime crystal")==1 and data.bag.Coins==0 and inv.held().sockets.size()==4,"Extraction")
	Gems.change(inv,2,true)
	check(not data.bag.has("Rime crystal") and inv.held().sockets.size()==5,"Refitting")
	var previous := inv.pack
	inv.exchange({},{"Coins":4})
	Stock.fill(inv.pack)
	Gems.change(inv,2,true)
	check(inv.totals().Coins==4 and inv.held().sockets.size()==5,"Full bag ate a crystal or fee")
	inv.pack = previous
	var expected := inv.held().duplicate(true)
	check(inv.stow_hand(0,true),"Could not deposit fitted weapon")
	data.open(game.journey.folder.path_join("crystals"),1)
	check(data.save() and data.open(data.folder,1),"Socket reload")
	data.restart_life()
	inv = data.inventory
	inv.transfer(0,true)
	inv.cycle()
	check(inv.held()==expected,"Banked weapon lost gems at death")
	for bad in [["Arc","Arc"],["Fake"],"Rime",[false],["Blaze","Arc","Force","Venom","Rime","Arc"]]:
		var snapshot := {"version":8,"pack":inv.snapshot(inv.pack).duplicate(true),"vault":inv.snapshot(inv.vault),"equipped":0}
		snapshot.pack[0] = inv.held().duplicate(true)
		snapshot.pack[0].sockets = bad
		check(not Journey.Inventory.new().restore(snapshot),"Invalid crystal list loaded")
	var original := game.journey
	game.saves_enabled = false
	game._enter(data)
	if not await _loaded(): return false
	var hero = game.player
	var chunk: World.Chunk = game.chunks[game._key(hero.position,game.origin)]
	var targets := []
	for i in 3:
		var enemy := World.Beetle.new()
		enemy.setup("crystal-test-%d"%i,hero.position-chunk.position+Vector3.BACK*(2+4*i),game.paint.duplicate())
		chunk.add_child(enemy)
		enemy.stagger = 2
		targets.append(enemy)
	hero.direction = Vector3.BACK
	hero.swing_power = 20
	hero.combo = 3
	targets[1].health = 8
	game._strike()
	check(targets[0].health==19 and targets[0].chilled==2.0 and targets[0].stagger==0.6,"Blaze or Rime")
	check(targets[1].health==0 and targets[2].health==39 and data.xp==5,"Arc hops, damage or kill rewards")
	check(inv.held().durability==79,"Arc caused extra wear")
	targets[0].health = 2
	game._physics_process(1.01)
	check(targets[0].health==0 and data.level==1 and data.xp==10 and data.bag.get("Beetle horn")==2,"Poison kill or loot")
	game._defeat(targets[0])
	check(data.xp==10 and data.bag.get("Beetle horn")==2,"Rewarded kill twice")
	var guard: World.Beetle = targets[2]
	guard.tough = true
	guard.stagger = 0
	guard.cooldown = 0
	var before := guard.health
	guard.infuse(Gems.TYPES,20,true)
	guard.poison_tick(1)
	check(guard.health==before and guard.stagger==0,"Crystals bypassed elite guard")
	game.saves_enabled = true
	game._enter(original)
	if not await _loaded(): return false
	if not failed: print("PASS: all socket grades, fitting, extraction, legacy rolls, invalid saves, banking, status effects and chain kills")
	return not failed


# Exercise the same target resolution, wear and reward path as a swing.
func _harvest_sites() -> void:
	var original := game.journey
	var folder := original.folder.path_join("harvest")
	var tile := World.Chunk.new()
	game.add_child(tile)
	var point := Vector2(8,8)
	var site := game.cache.recipes[Vector2i.ZERO] as Dictionary
	tile.field = World.Chunk.Terrain.new(Vector2i(12,12),site)
	tile.paint = game.paint
	tile.position = game.player.position - Vector3(point.x,0,-point.y)
	tile.position.y -= tile.field.at(point.x,point.y).w
	var data := Journey.new()
	check(data.open(folder,1,true),"Open harvest playthrough")
	data.inventory = Journey.Inventory.new(true)
	data.inventory.cycle()
	game.journey = data
	tile.changes = data.changes
	for kind: String in World.Chunk.HARVEST:
		var spec: Dictionary = World.Chunk.HARVEST[kind]
		var id := "harvest/"+kind
		var key: String = id+game._progress_key(kind)
		tile._gatherable(kind,point,.93,id)
		var target := _find("interactions",id)
		if not target:
			check(false,"Missing site "+kind)
			continue
		var obstacle: Node3D = target.get_meta("obstacle")
		game._nearest()
		check(game.primary_label==spec.action.get_slice(" ",0),"Wrong contextual action "+kind)
		var before := data.bag
		game._cut(target)
		var loaded := Journey.new()
		check(loaded.open(folder,1) and loaded.changes.get(key)==3,"Lost partial harvest "+kind)
		for hit in range(1,spec.strength/3):
			game._cut(target)
		check(obstacle.is_queued_for_deletion() and not _find("interactions",id),"Harvest obstacle remains "+kind)
		for item in spec.yield_items:
			check(data.bag.get(item,0)==before.get(item,0)+spec.yield_items[item],"Missing yield "+kind)
		check(data.changes.has(id) and not data.changes.has(key) and data.xp==0,"Duplicate or XP "+kind)
		tile._gatherable(kind,point,.93,id)
		check(not _find("interactions",id),"Harvested site regrew "+kind)
	game.journey = original
	tile.free()
	if not failed:
		print("PASS: eight harvest actions, materials, save progress, collision removal and depleted sites")


func _smithy(site: String) -> bool:
	var original := game.journey.inventory
	var inv := Journey.Inventory.new()
	game.journey.inventory = inv
	inv.weapon = Journey.Inventory.forge(site,0)
	inv.wear(80)
	check(inv.weapon.is_empty(),"Last sword did not break")
	var door := _find("interactions",site+"/home1")
	if not door or not "Blacksmith" in door.get_meta("sign"):
		check(false,"Missing blacksmith sign")
		return false
	await _visit("home1")
	if not game.book.visible or game.book.role!="home1":
		check(false,"No blacksmith dialogue")
		return false
	_key(KEY_1)
	check(game.hud.smithing and game.hud.shop==site,"No smithy menu")
	game.tap_game(game.hud._smith_rect(2).get_center())
	check(inv.held().kind=="Axe" and inv.held().durability==12 and inv.totals().Coins==0,"Free axe")
	inv.wear(6)
	_key(KEY_3)
	check(inv.held().durability==6,"Duplicate free weapon")
	check(inv.stow_hand(0),"Stow axe")
	var slot := inv.pack.find_custom(func(item): return item is Dictionary)
	check(inv.quote(slot,false)==0,"Free axe resale")
	_key(KEY_3)
	check(inv.weapon.is_empty(),"Spare weapon ignored")
	inv.discard(slot)
	_key(KEY_1)
	check(inv.weapon.is_empty(),"Bought without coins")
	inv.exchange({},{"Coins":40})
	_key(KEY_1)
	check(inv.held()==Journey.Inventory.forge(site,0) and inv.totals().Coins==28,"Sword purchase")
	inv.wear(10)
	_key(KEY_4)
	check(game.hud.service=="repair","Smith repair")
	_key(KEY_ENTER)
	check(inv.held().durability==80 and inv.totals().Coins==26,"Repair payment")
	_key(KEY_BACKSPACE)
	game.tap_game(game.hud._smith_rect(1).get_center())
	var saved := Journey.new()
	check(saved.open(game.journey.folder,game.journey.slot) and saved.bag.Coins==11 and saved.inventory.held().kind=="Sword" and saved.inventory.pack.has(Journey.Inventory.forge(site,1)),"Smith save")
	_key(KEY_BACKSPACE)
	check(not game.paused and not game.hud.smithing,"Smith exit")
	var full := Journey.Inventory.new()
	full.exchange({},{"Coins":40})
	Stock.fill(full.pack)
	full.smith(site,2)
	full.smith(site,0)
	check(full.held().kind=="Axe" and full.totals().Coins==40 and full.pack.count(null)==0,"Full bag safety")
	game.journey.inventory = original
	await _outside()
	print("PASS: smith door, broken sword, emergency axe, no resale, stock, repair and reload")
	return not failed


func _fieldcraft(start: Vector3) -> bool:
	var data := Journey.new()
	data.inventory = Journey.Inventory.new(true)
	var inventory := data.inventory
	data.open(game.journey.folder.path_join("outfit"),1)
	const Goods := Journey.Inventory.Goods
	check(Goods.prices.size()==75,"Expected distinct trophies and fish")
	for kind in Goods.prices:
		check(not Journey.Inventory.materials.has(kind) and not Journey.Inventory.products.has(kind),"Duplicate trade good "+kind)
	var content := game.cache.content
	for family in World.Chunk.Wildlife.PICKS:
		for rank in World.Chunk.Wildlife.PICKS[family]:
			var species: String = content.bestiary[family][rank].name
			check(Goods.trophy(species)!="","Missing drop for "+species)
	for i in 32:
		var part := World.People.part("Face%02d"%i,game.paint)
		check(part.mesh.get_aabb().size.y>2,"Missing villager mesh")
		part.free()
	var sword := inventory.held()
	inventory._place(inventory.pack,28,sword.duplicate())
	check(inventory.equip_hand(28),"Equip the second sword")
	var twin := inventory.held()
	inventory._place(inventory.pack,36+5,{"kind":"Hawk feather","count":3})
	inventory._place(inventory.pack,61,{"kind":"Hawk feather","count":2})
	inventory.organize(false)
	check(is_same(twin,inventory.held()) and inventory.pack.count(null)==57,"Lost selected sword or failed to merge")
	var pos := inventory.pack.find_custom(func(item): return item is Dictionary and item.kind=="Hawk feather")
	check(inventory.quote(pos,false)>0,"Trophy has no value")
	inventory.transfer(pos,false)
	inventory.organize(true)
	check(inventory.vault[0].count==5,"Lost trophies in vault")
	inventory._place(inventory.vault,32,{"kind":"Hawk feather","count":10})
	inventory.organize(true)
	check(inventory.vault[0].count==15 and inventory.vault[1]==null,"Vault did not merge trophies")
	inventory.transfer(0,true)
	check(inventory.totals()["Hawk feather"]==15,"Incomplete withdrawal")
	inventory.transfer(inventory.pack.find({"kind":"Hawk feather","count":15}),false)
	inventory.organize(true)
	for id in Journey.Patterns.BASIC:
		data.discover(id)
	check(data.tailor(0).contains("missing"),"Free armor")
	for i in data.ARMOR.size():
		inventory.exchange({},data.ARMOR[i][2])
		data.tailor(i)
		check(data.wearing(i),"Failed to wear "+data.ARMOR[i][1])
	check(data.defense()==16 and data.save(),"Armor bonus or save")
	var loaded := Journey.new()
	check(loaded.open(data.folder,1) and loaded.defense()==16 and loaded.inventory.vault[0].count==15,"Armor reload")
	loaded.restart_life()
	check(loaded.defense()==0 and loaded.inventory.vault[0].count==15,"Death must clear armor and keep bank")
	var site: String = game.cache.recipes[Vector2i.ZERO].id
	if not await _smithy(site):
		return false
	var door := _find("interactions",site+"/home0")
	if not door:
		push_error("No front door")
		return false
	var outside := door.global_position+Vector3.BACK
	_place(outside)
	var before := game.journey.chart.snapshot().duplicate(true)
	await _action("attack")
	if not game.room:
		push_error("Could not enter cottage")
		return false
	check(game.chunks.is_empty() and game.camera.indoor,"World still active indoors")
	_key(KEY_M)
	check(not game.atlas.visible,"House appeared on world map")
	var host := _find("interactions",site+"/home0")
	game.player.position = host.global_position+Vector3.RIGHT
	await _frames(2)
	await _action("attack")
	check(game.book.visible and game.book.role=="home0" and host.has_node("Face%02d"%game.book.person.face) and not host.has_node("Counter"),"Wrong household, counter or portrait")
	var old_changes := game.journey.changes.duplicate(true)
	var actions: Array = game.book._choices().keys()
	check("request" in actions,"Cottage resident missing request")
	game.book._answer(actions.find("request"))
	check(World.Errands.tracked(game.journey).has("request"),"NPC request not tracked")
	_key(KEY_BACKSPACE)
	_key(KEY_L)
	_key(KEY_RIGHT)
	await _frames(2)
	_key(KEY_ENTER)
	_key(KEY_BACKSPACE)
	game.journey.changes = old_changes
	check(before==game.journey.chart.snapshot(),"Interior revealed new terrain")
	game.player.position = World.Interior.START
	await _frames(2)
	await _action("interact")
	if not await _loaded():
		return false
	check(not game.room and game.player.position.distance_to(outside)<0.5,"Failed to return to cottage")
	for role in World.People.INDOORS:
		check(not _find("interactions",site+"/"+role),"Town resident on street")
	for foe in tree.get_nodes_in_group("enemies"):
		if game.is_ancestor_of(foe):
			check(not game.in_town(foe.global_position),"Enemy inside town")
	# Fish downstream, clear of the tutorial mantis and its aggro radius.
	# A generated tree can take priority over fishing at any one spot.
	for north in range(380,391):
		_place(game._local(Vector2i(411,north)))
		game.player.direction = Vector3.RIGHT
		await _frames(4)
		game._nearest()
		if game.fishing.find_water(game) and not game.interaction and not game.opponent:
			break
	check(game.primary_label!="Cast" and not game.journey.has_pole(),"Free fishing pole")
	game.fishing.action(game)
	check(not game.fishing.active(),"Unlicensed cast")
	const Jobs := World.Errands
	check(not Jobs.option(loaded,site,"home0",1),"Pole before first boss")
	loaded.story.tier = 2
	check(not Jobs.option(loaded,site.trim_suffix("0,0")+"1,0","home0",1),"Wrong fishing village")
	Jobs.advance(loaded,site,"home0",1)
	check(Jobs.tracked(loaded).role=="runner" and Jobs.active(loaded).size()==1,"Hook not tracked")
	Jobs.advance(loaded,site,"runner",1)
	check(Jobs.tracked(loaded).role=="home0","Wrong fishing handoff")
	Jobs.advance(loaded,site,"home0",1)
	check(not loaded.has_pole(),"Free materials")
	loaded.inventory.exchange({},{"Wood":2,"Flax":2})
	Jobs.advance(loaded,site,"home0",1)
	check(loaded.has_pole() and not Jobs.active(loaded) and not Jobs.option(loaded,site,"home0",1) and loaded.save(),"Fishing pole payout")
	var original := game.journey
	var angler := Journey.new()
	check(angler.open(loaded.folder,1) and angler.has_pole(),"Pole not saved")
	game.journey = angler
	game._nearest()
	if game.primary_label!="Cast":
		push_error("No cast at river. Got "+game.hud.prompt)
		return false
	await _action("attack")
	check(game.fishing.active() and game._water(game.fishing.spot),"Missing cast")
	await _action("attack")
	check(not game.fishing.active(),"Early reel ignored")
	await _action("attack")
	game.fishing.elapsed = game.fishing.bite
	await _action("attack")
	var catches := Goods.FISH.filter(func(fish):return game.journey.bag.get(fish,0)==1)
	check(catches.size()==1 and not game.fishing.active(),"No fish landed")
	if catches.size()==1:
		game.journey.stamina = 1
		game.journey.consume(catches[0])
		check(game.journey.stamina>1 and not game.journey.bag.has(catches[0]),"Cannot eat catch")
	game.journey.stamina = 100
	await _action("attack")
	game.fishing.tick(game,10.0)
	check(not game.fishing.active(),"Expired bite stayed active")
	await _action("attack")
	game.player.position += Vector3.LEFT
	await _frames(2)
	check(not game.fishing.active() and not game.player.fishing,"Movement should withdraw the line")
	angler.restart_life()
	check(not angler.has_pole(),"Kept fishing pole after death")
	game.journey = original
	_place(start)
	game._save()
	if not failed:
		print("PASS: interactive cottage, portrait, fishing, trophies, sorted grids, armor reload and death")
	return not failed


func _errands() -> bool:
	var site: String = game.cache.recipes[Vector2i.ZERO].id
	var names := {}
	for x in range(-5,6):
		for y in range(-5,6):
			var village := "test:%d,%d" % [x,y]
			for role in World.People.ROLES+["home0","home1","home2","home3"]:
				var name: String = World.People.profile(village,role).name
				check(not names.has(name),"Repeated villager " + name)
				names[name] = true
	var data := Journey.new()
	data.open(game.journey.folder.path_join("quest-test"),1)
	var jobs := World.Errands
	for role in World.People.ROLES:
		check(not jobs.greeting(data,site,role).is_empty(), "Missing greeting for " + role)
		for chapter in range(1,10):
			data.story.tier = chapter
			check(not World.People.account(data,role).is_empty(),"Missing account")
	data.story.tier = 1
	check(jobs.reward(1,12).XP > jobs.reward(1,2).XP and jobs.reward(1,2).Coins > jobs.reward(0,2).Coins,
		"Payment did not scale with danger or task complexity")
	jobs.advance(data,site,"Nell",1)
	jobs.advance(data,site,"runner",1)
	check(jobs.step(data,site,0) == 0, "Courier accepted an empty bag")
	data.inventory.exchange({},{"Herbs":2})
	jobs.advance(data,site,"runner",1)
	check(data.bag.Herbs == 0 and jobs.tracked(data).role == "medic", "Herb delivery did not advance")
	check(data.save(), "Failed to save errand")
	var loaded := Journey.new()
	check(loaded.open(data.folder,1) and jobs.active(loaded).size() == 1 and jobs.tracked(loaded).role == "medic",
		"Tracked errand lost on reload")
	jobs.advance(loaded,site,"medic",1)
	jobs.advance(loaded,site,"Nell",1)
	jobs.advance(loaded,site,"Nell",1)
	check(loaded.level == 2 and loaded.xp == 100 and loaded.bag.Coins == 20 and jobs.tracked(loaded).is_empty(), "Delivery reward paid incorrectly")
	jobs.advance(loaded,site,"Orrin",1)
	jobs.advance(loaded,site,"miner",1)
	jobs.advance(loaded,site,"scout",1)
	check(jobs.tracked(loaded).role == "nest", "Scout skipped the hunt")
	loaded.changes[site+"/errand-1/nest"] = true
	jobs.advance(loaded,site,"scout",1)
	jobs.advance(loaded,site,"Orrin",1)
	check(loaded.level == 3 and loaded.xp == 250 and loaded.bag.Coins == 75 and loaded.bag.Sunstones == 1 and jobs.active(loaded).is_empty(), "Hunt reward incorrect")
	loaded.restart_life()
	check(jobs.step(loaded,site,1) == -1, "Quest survived death")
	for role in World.People.ROLES:
		var number := World.People.INDOORS.find(role)%3
		check(role in World.People.tenants(number,3),"Missing indoor contact")
	game._build(World._key(Vector3.ZERO,Vector2i(400,400)+Vector2i(World.People.LAIR)))
	check(_find("enemies",site+"/errand-1/nest")!=null,"Missing nest")
	print("PASS: 1452 unique residents, indoor contacts, saved delivery, scaled rewards and reset")
	return not failed


func _swept_hits(start: Vector3) -> void:
	var hero = game.player
	hero.stop_action()
	hero.direction = Vector3.BACK
	var blade := game.journey.inventory.held()
	var wear: int = blade.durability
	var left := World.Beetle.new()
	var right := World.Beetle.new()
	for foe in [left,right]:
		foe.setup("sweep-"+str(foe.get_instance_id()),start,game.paint.duplicate())
		foe.stagger = 2.0
		game.add_child(foe)
	left.position = start+Vector3.BACK.rotated(Vector3.UP,-1.5)*3.95
	right.position = start+Vector3.BACK*4.3
	check(game._can_hit(left) and not game._can_hit(right),"Body contact at edge of slash")
	right.position = start+Vector3.BACK*3.8
	var wall := StaticBody3D.new()
	var block := CollisionShape3D.new()
	block.shape = BoxShape3D.new()
	block.shape.size = Vector3(1,3,0.5)
	wall.add_child(block)
	wall.position = start+Vector3(0,1,2)
	game.add_child(wall)
	await _frames(2)
	check(not game._can_hit(right),"Blade passed through a wall")
	wall.queue_free()
	await _frames(2)
	check(game._can_hit(right),"Unobstructed target was unreachable")
	right.move = "burrow"
	right.windup = 0.2
	check(not game._can_hit(right),"Blade hit a hidden enemy")
	right.move = ""
	right.windup = 0
	right.position = start+Vector3.BACK*5.5
	check(hero.swing(),"Could not start sweep")
	await _frames(7)
	check(left.health==left.max_hp-16 and right.health==right.max_hp,"Sweep timing or early contact")
	# Move into the trailing half of the arc after the old one-frame check.
	right.position = start+Vector3.BACK.rotated(Vector3.UP,1.26)*3.9
	await _frames(10)
	check(right.health==right.max_hp-16 and left.health==left.max_hp-16,"Late entry or duplicate damage")
	check(blade.durability==wear-1,"Wear should be per swing")
	left.queue_free()
	right.queue_free()
	# Several physics ticks may share a frame on software renderers.
	# Wait for both temporary bodies to actually leave the scene.
	await tree.process_frame
	await _frames(1)
	hero.stop_action()
	blade.durability = wear
	game.journey.stamina = 100
	print("PASS: early and late sweep, moving target, occlusion, burrow and one wear per swing")


func _encounters(start: Vector3) -> bool:
	var roster: Dictionary = game.cache.content.enemies
	var bad := roster.duplicate(true)
	bad.rime.behavior = "unknown"
	check(not World.Cache.Content.valid_roster(bad), "Unrecognized attack accepted")
	game._nearest()
	check(game.primary_label == "Gather", "Herb should be usable at three metres")
	var gathered: int = game.journey.bag.Herbs
	var attacker := World.Beetle.new()
	attacker.setup("pickup-test",game.player.position+Vector3.RIGHT*6,game.paint.duplicate(),1,false,roster.rime)
	game.add_child(attacker)
	attacker.alerted = true
	game._nearest()
	check(game.primary_label=="Gather","An alerted enemy blocked gathering")
	var plant := game.pickup
	plant.set_meta("action","Gather herbs")
	plant.set_meta("resource","Herbs")
	game._nearest()
	check(game.primary_label=="Gather" and game.pickup==plant,"Wild forage blocked by alert")
	attacker.position = game.player.position+Vector3.RIGHT
	game.player.direction = Vector3.RIGHT
	game._nearest()
	check(game.pickup!=null,"Lost combat pickup")
	game.tap_game(game.hud.PICKUP_BUTTON.get_center())
	attacker.free()
	check(game.journey.bag.Herbs==gathered+1 and game.journey.xp==0 and game.journey.level==1,"Gathering XP")
	game.journey.pay({"Herbs":1})
	var field := game._local(Vector2i(400,439))
	_place(field)
	field = game.player.position
	var foe := World.Beetle.new()
	foe.setup("volley-test",field + Vector3.RIGHT * 5.0,game.paint.duplicate(),1,false,roster.rime)
	game.add_child(foe)
	game.player.direction = Vector3.RIGHT
	check(not game._can_hit(foe) and foe.behavior == "volley", "Melee range or enemy profile changed")
	await _frames(12)
	check(foe.signal_ring.visible and foe.find_children("*","Label3D",true,false).is_empty(),"Wordless windup missing")
	check(foe.windup > 0 and game.sound.current == "battle", "Missing ranged tell or battle music")
	await _frames(43)
	check(foe.shards.size() == 3, "Rime should launch three projectiles")
	await _frames(30)
	check(game.journey.health == 76, "A projectile should hit once")
	foe._volley()
	_place(game._local(Vector2i(400,433)))
	await _frames(5)
	check(game.in_town(game.player.position) and not foe.alerted and foe.shards.is_empty(),"Village did not break pursuit")
	foe.queue_free()
	_place(game._local(game.spawn))
	game._moved(game.player.position)
	await _loaded()
	check(game.player.position.is_equal_approx(start),"Encounter test failed to restore spawn")
	var arrangements := {}
	for tier in range(1,257):
		var signature := str(game.sound.arrangement(tier))
		check(not arrangements.has(signature), "Repeated boss arrangement")
		arrangements[signature] = true
	game.player.stop_action()
	_place(start)
	game.player.direction = Vector3.BACK
	await _action("roll")
	await _frames(28)
	check(game.player.position.distance_to(start) > 7.0, "Roll did not clear seven metres on open ground")
	game.player.stop_action()
	game.journey.stamina = 100
	check(game.player.swing(), "Failed to start a swing before dodging")
	await _frames(5)
	await _action("roll")
	await _frames(5)
	check(game.player.roll_time > 0 and game.player.swing_time == 0 and game.player.chain_time == 0,
		"Buffered roll did not cancel swing recovery")
	game.player.stop_action()
	game.journey.stamina = 100
	check(game.player.swing(), "Opening swing failed")
	await _action("attack")
	check(game.player.combo == 1 and game.player.chain_time == 0, "Early mash queued a combo")
	await _frames(24)
	check(game.player.swing() and game.player.combo == 1, "Mash advanced the next swing")
	await _frames(43)
	check(not game.player.link_ready() and game.player.swing() and game.player.combo == 1, "Expired beat linked")
	game.player.stop_action()
	# Restore the pre-test state before gameplay save assertions.
	_place(start)
	game.journey.health = 100
	game.journey.stamina = 100
	game.journey.chart = Journey.Cartography.new()
	game.journey.chart.explore(game.origin, start, game.sector, game.chunks)
	game._save()
	print("Checked contextual gathering, ranged volley, roll distance and 256 boss arrangements")
	return not failed


func _den(site: String) -> Node3D:
	var metres := Vector2i(400,400) + Vector2i(World.Chunk.DEN)
	game._build(World._key(Vector3.ZERO,metres))
	return _find("enemies", site + "/fang")


func _visit(role: String) -> void:
	var site: String = game.cache.recipes[Vector2i.ZERO].id
	var at := game._contact(Vector2i.ZERO,role)
	_place(game._local(Vector2i(400,400)+Vector2i(at))+Vector3.BACK)
	await _frames(2)
	await _action("interact")
	await _frames(3)
	var npc := _find("interactions",site+"/"+role)
	check(game.room and npc and game.room.is_ancestor_of(npc),"Missing indoor "+role)
	if role=="mira":
		check(npc.has_node("Counter") and npc.has_node("Face00"),"Missing outfitter model")
	_place(npc.global_position+Vector3.BACK)
	await _frames(2)
	await _action("attack")


func _outside() -> void:
	_place(World.Interior.START)
	await _frames(2)
	await _action("interact")
	await _loaded()
	check(not game.room,"Could not leave house")


func _hunt() -> bool:
	var site: String = game.cache.recipes[Vector2i.ZERO].id
	var wolf := _den(site)
	if not wolf or not wolf.wolf or wolf.species!="Road wolf" or game.habitat_at(wolf.global_position)!="forest" or game._water(wolf.global_position):
		push_error("Missing outfitter or wolf")
		return false
	var stall := game._local(game.objective().metres)+Vector3.BACK
	var stall_origin := game.origin
	await _visit("mira")
	check(game.book.visible and game.book.speaker == "Mira", "Primary action should start a conversation")
	_key(KEY_1)
	check(game.paused and game.hud.shop == site, "Merchant dialogue failed")
	_key(KEY_5)
	var original := game.journey.inventory
	var market := Journey.Inventory.new()
	game.journey.inventory = market
	market.exchange({},{"Herbs":130})
	game.hud.cell = 0
	_key(KEY_1)
	_key(KEY_2)
	_key(KEY_ENTER)
	check(game.hud.confirm_sale and market.totals().Herbs==130,"Sale preview changed inventory")
	_key(KEY_9)
	check(not game.hud.confirm_sale,"Edited quantity bypassed review")
	_key(KEY_DELETE)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	check(market.totals().Herbs==118 and market.totals().Coins==24,"Typed sale")
	game.tap_game(game.hud.sale_rect(1).get_center())
	game.tap_game(game.hud.sale_rect(11).get_center())
	for i in 2:
		game.tap_game(game.hud.SALE_REVIEW.get_center())
	check(market.totals().Herbs==98 and market.totals().Coins==64,"Keypad sale")
	game.tap_game(game.hud.sale_rect(7).get_center())
	for i in 2:
		game.tap_game(game.hud.SALE_REVIEW.get_center())
	check(market.totals().Herbs==0 and market.totals().Coins==260,"Sell all")
	game.journey.inventory = original
	game.hud.cell = game.journey.inventory.pack.find_custom(func(item): return item is Dictionary and item.kind!="Coins")
	_key(KEY_ENTER)
	check(game.hud.confirm_sale and game.hud.service == "sell","A sale must wait for confirmation")
	_key(KEY_RIGHT)
	check(not game.hud.confirm_sale,"Changing the selected cell did not cancel a sale")
	_key(KEY_ESCAPE)
	_key(KEY_6)
	check(game.hud.shop == site and not game.hud.service,"Outfitter offered repairs")
	_key(KEY_1)
	check(game.hud.service=="materials" and game.journey.bounty(site)==0,"Shop accepted a quest")
	_key(KEY_ESCAPE)
	_key(KEY_L)
	var options: Dictionary = game.book._choices()
	check(options.has("request") and options.has("bounty"),"Missing opening dialogue quests")
	game.tap_game(game.book._choice_rect(1,options.size()).get_center())
	check(game.journey.bounty(site)==1 and game.book.visible,"Bounty tap failed")
	_key(KEY_1)
	check(game.book._choices().bounty.contains("wolf"),"Missing bounty reminder")
	_key(KEY_1)
	_key(KEY_3)
	check(game.journey.inventory.held().rank == 0, "Cannot forge without materials")
	Input.action_press("interact")
	_key(KEY_E)
	await _frames(2)
	check(not game.paused and game.hud.shop.is_empty(), "Leaving the stall reopened it")
	Input.action_release("interact")
	await _outside()
	check(game.journey.bounty(site) == 1 and game.objective().label == "Wolf den" and game.objective().metres==Vector2i(268,400), "Quest should point west")
	game.player.direction = Vector3.RIGHT
	Input.action_press("guard")
	await _frames(16)
	game.player.hit(40, Vector3.LEFT)
	check(game.player.guarding and game.journey.health == 100 and game.journey.stamina < 85,
		"Front block must spend stamina")
	Input.action_release("guard")
	await _frames(62)
	var den := game._local(game.objective().metres)
	var prior: Vector3 = game.player.position
	game.player.position = den + Vector3.LEFT * 2.6
	game._moved(game.player.position)
	await _frames(1)
	wolf = _den(site)
	_place(wolf.global_position + Vector3.LEFT * 2.6)
	game.player.direction = Vector3.RIGHT
	for i in 90:
		await _frames(1)
		if wolf.windup > 0 and wolf.windup < 0.065:
			break
	Input.action_press("guard")
	await _frames(13)
	Input.action_release("guard")
	check(game.journey.health == 100 and wolf.stagger > 0.7, "Timed parry failed to stun charging wolf")
	await _frames(1)
	for i in 3:
		if not is_instance_valid(wolf):
			break
		_place(wolf.global_position + Vector3.LEFT * 1.6)
		game.player.direction = Vector3.RIGHT
		await _action("attack")
		check(game.player.combo == i + 1, "Combo sequence reset")
		var reach: float = game.player.reach_for(1)
		check(is_equal_approx(game.player.attack_reach,reach*(1.32 if i == 1 else 1.0)), "Incorrect reach")
		game.player.direction = Vector3.LEFT
		check(game._can_hit(wolf) == (i == 2), "Only the spinning finisher can hit behind")
		game.player.direction = Vector3.RIGHT
		if i < 2:
			for frame in 42:
				if game.player.link_ready():
					break
				await _frames(1)
			check(game.player.link_ready(), "Missing follow-up window")
		else:
			await _frames(28)
			check(not game.player.link_ready(), "Finisher should end the chain")
	check(game.journey.xp == 18 and game.journey.bounty(site) == 2 and game.journey.bag.Fangs == 0 and game.journey.bag.get("Wolf pelt")==1
		and game.objective().label == "Return to Mira", "Wolf kill, pelt or return marker missing")
	game.journey.consume("Wolf pelt")
	check(game.journey.bag.Fangs==1 and not game.journey.bag.get("Wolf pelt"),"Wolf salvage failed")
	prior = game.player.position
	game.player.position = game._local(stall_origin)+stall
	game._moved(game.player.position)
	if not await _loaded():
		return false
	await _visit("mira")
	check(game.book._choices().bounty.begins_with("Claim"),"No bounty turn-in in dialogue")
	_key(KEY_2)
	var coins: int = game.journey.bag.Coins
	_key(KEY_1)
	check(not game.book._choices().has("bounty"),"Paid bounty still offered")
	_key(KEY_1)
	check(game.journey.level == 2 and game.journey.xp == 18 and game.journey.bounty(site) == 3 and game.journey.bag.Coins == coins and
		game.journey.bag.Sunstones == 1, "Bounty should pay once")
	var herbs: int = game.journey.bag.Herbs
	_key(KEY_2)
	check(game.journey.bag.Herbs == herbs + 1 and game.journey.bag.Coins == coins - 6, "Herb trade")
	# Isolate the remaining recipes from random tree and roaming wolf placement.
	game.journey.inventory.exchange({}, {"Wood": 3,"Coins":35})
	var power := game.journey.power()
	_key(KEY_3)
	_key(KEY_3)
	check(game.journey.inventory.held().rank == 2 and game.journey.power() == power + 18 and
		game.journey.bag.Fangs == 0 and game.journey.bag.Sunstones == 0, "Weapon upgrades")
	game.journey.inventory.exchange({}, {"Coins": 20, "Fangs": 2})
	var defense := game.journey.defense()
	_key(KEY_4)
	check(game.journey.defense() == defense + 9 and game.journey.bag.Fangs == 0, "Vest reinforcement")
	_key(KEY_ESCAPE)
	await _outside()
	_key(KEY_I)
	var attack := game.journey.power()
	var stamina := game.journey.max_stamina()
	_key(KEY_B)
	check(game.journey.power() > attack, "Duelist attack bonus")
	_key(KEY_B)
	check(game.journey.power() == attack and game.journey.defense() == defense + 17, "Warden defense")
	_key(KEY_B)
	check(game.journey.max_stamina() == stamina + 40 and game.journey.defense() == defense + 9,
		"Scout bonus or exclusive fighting styles")
	_key(KEY_U)
	game.tap_game(game.hud._choice(2).get_center())
	game.tap_game(game.hud._batch_rect(4).get_center())
	game.tap_game(game.hud.BUY.get_center())
	check(game.journey.max_health()==100 and game.hud.batch==4,"Overspent stat points from the Stats screen")
	_key(KEY_1)
	game.tap_game(game.hud.BUY.get_center())
	_key(KEY_BACKSPACE)
	_key(KEY_P)
	game.tap_game(game.hud._stat_rect(2).get_center())
	game.tap_game(game.hud._node_rect(1).get_center())
	check(game.journey.max_health()==118 and game.journey.training.spent==0,"Preview spent skill points")
	_key(KEY_ENTER)
	_key(KEY_BACKSPACE)
	_key(KEY_I)
	if not await _restart():
		return false
	check(game.journey.max_health()==118 and game.journey.training.learned(Journey.Training.AID),
		"Stat and skill purchases did not persist")
	check(game.journey.style == 3 and game.journey.bounty(site) == 3 and game.journey.reinforced and game.journey.inventory.held().rank == 2
		and not _den(site), "Offline quest and equipment persistence")
	_key(KEY_I)
	_key(KEY_2)
	if not await _loaded():
		return false
	check(game.journey.bounty(site) == 0 and game.journey.inventory.held().rank == 0 and
		_den(site) != null, "Bounty or equipment leaked into another slot")
	print("PASS: block, wolf parry, combo, merchant, bounty and gear persistence")
	return not failed

func _bank_and_death(start: Vector3, initial_map: Dictionary) -> bool:
	check(game.journey.inventory.vault.count(null) == 96, "Another vault leaked into slot 2")
	_key(KEY_I)
	_key(KEY_1)
	if not await _loaded():
		return false
	var site: String = game.cache.recipes[Vector2i.ZERO].id
	var bank := _find("interactions", site + "/bank")
	if not bank:
		push_error("Missing bank")
		return false
	var counter := bank.global_position + Vector3.BACK * 1.4
	_place(counter)
	var inv := game.journey.inventory
	var index := inv.pack.find_custom(func(item): return item is Dictionary and item.has("grade"))
	if index<0:
		check(inv.held().has("grade"),"Lost rolled weapon")
		inv.cycle()
		index = inv.pack.find_custom(func(item): return item is Dictionary and item.has("grade"))
	var blade: Dictionary = inv.pack[index].duplicate()
	check(blade.kind in inv.WEAPONS, "Chest weapon missing")
	_key(KEY_I)
	for i in index:
		_key(KEY_RIGHT)
	_key(KEY_ENTER)
	check(inv.held()==blade and not inv.pack.has(blade), "Cannot equip rolled weapon")
	_key(KEY_I)
	inv.wear(7)
	blade.durability -= 7
	var durability: int = blade.durability
	var energy := game.journey.stamina
	check(game.player.swing() and is_equal_approx(game.player.swing_length, blade.ms * game.player.SWING_SCALE / 1000.0)
		and game.journey.stamina == energy - blade.cost and game.player.swing_power == game.journey.power(),
		"Rolled swing or stamina ignored")
	await _frames(45)
	check(inv.held().durability == durability, "A missed attack wore out the weapon")
	await _action("interact")
	check(game.hud.banking and game.paused, "Cannot open bank")
	_key(KEY_G)
	_key(KEY_ENTER)
	check(inv.vault[0] == blade and not inv.pack.has(blade) and not inv.weapon, "Equipped deposit")
	_key(KEY_G)
	_key(KEY_TAB)
	_key(KEY_ENTER)
	check(inv.pack.has(blade) and inv.vault[0] == null, "Withdrawal failed")
	_key(KEY_TAB)
	index = inv.pack.find(blade)
	for i in index:
		_key(KEY_RIGHT)
	_key(KEY_ENTER)
	_key(KEY_I)
	if not await _restart():
		return false
	check(game.journey.inventory.vault[0] == blade and game.journey.inventory.vault[0].durability == durability,
		"Offline vault lost weapon stats or wear")
	_place(start + Vector3.LEFT * 5)
	game.player.hit(1000, Vector3.LEFT)
	var immediate := Journey.new()
	check(immediate.open(game.journey.folder, 1) and immediate.level == 1 and
		immediate.inventory.vault[0] == blade, "Death did not save immediately")
	for i in 2:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(immediate._path(1, i)).substr(65))
		check(data.level == 1 and data.xp == 0 and data.health == 100 and data.stamina == 100
			and data.pack.count(null) == 64, "Backup did not capture the level 1 reset")
	await _frames(90)
	check(game.curtain.fallen and game.respawn and not game.player.controls_enabled, "Death screen skipped")
	await _frames(101)
	if not await _loaded():
		return false
	_key(KEY_I)
	check(game.hud.menu and game.paused, "Cannot open bag after death")
	_key(KEY_ESCAPE)
	_key(KEY_M)
	check(game.atlas.visible, "Cannot open map after death")
	_key(KEY_ESCAPE)
	check(game.player.controls_enabled, "Respawn left movement disabled")
	if not await _restart():
		return false
	var fresh := game.journey
	check(game.sector == Vector2i.ZERO and game.player.position.is_equal_approx(start)
		and fresh.health == fresh.max_health() and fresh.stamina == fresh.max_stamina()
		and fresh.level == 1 and fresh.xp == 0 and fresh.target_xp() == 250
		and fresh.inventory.pack.count(null) == 64 and fresh.weapon == -1 and not fresh.armored
		and not fresh.reinforced and fresh.style == 0 and fresh.changes.is_empty()
		and fresh.chart.snapshot() == initial_map and _find("interactions", "12,12/cache") != null
		and _den(site) != null, "Death failed to reset this life")
	check(fresh.inventory.vault[0] == blade and game.cache.recipes[Vector2i.ZERO].id == site,
		"Death lost banked items or changed recipe")
	var shade := _find("enemies","fallen/1")
	check(shade is World.Fallen and shade.global_position.distance_to(start+Vector3.LEFT*5)<1,"Fallen not at death site")
	check(fresh.echoes.balance>0,"No Echoes after bounty")
	var balance := fresh.echoes.balance
	_key(KEY_F1)
	game.tap_game(game.hud._menu_rect(7).get_center())
	check(game.hud.pause_page=="echoes","Echo menu")
	game.tap_game(game.hud._echo_button(5).get_center())
	check(fresh.echoes.balance==balance-1 and fresh.echoes.ranks[5]==1,"Touch purchase")
	_key(KEY_BACKSPACE)
	_key(KEY_BACKSPACE)
	var saved_echo := Journey.new()
	check(saved_echo.open(fresh.folder,1) and saved_echo.echoes.ranks[5]==1,"Purchase was not saved")
	var foe := _find("enemies", "12,12/ember")
	foe.parried()
	_place(foe.global_position + Vector3.LEFT * 1.35)
	game.player.direction = Vector3.RIGHT
	await _action("attack")
	await _frames(20)
	check(foe.health == foe.MAX_HP - 8, "Empty pack should allow punches")
	_place(counter)
	await _action("interact")
	_key(KEY_TAB)
	_key(KEY_ENTER)
	_key(KEY_ESCAPE)
	_key(KEY_Q)
	check(fresh.inventory.held() == blade and fresh.inventory.vault.count(null) == 96, "Post-death withdrawal")
	_key(KEY_I)
	_key(KEY_TAB)
	_key(KEY_DELETE)
	check(not game.hud.discard_pending and fresh.inventory.held()==blade,"Discarded worn item")
	_key(KEY_ENTER)
	_key(KEY_TAB)
	check(fresh.inventory.pack[0]==blade and fresh.weapon==-1,"Could not remove weapon")
	_key(KEY_DELETE)
	_key(KEY_RIGHT)
	check(fresh.inventory.pack[0]==blade and not game.hud.discard_pending, "Discard cancellation")
	_key(KEY_LEFT)
	_key(KEY_DELETE)
	_key(KEY_DELETE)
	check(fresh.weapon == -1 and fresh.inventory.pack.count(null) == 64, "Discard confirmation")
	_key(KEY_2)
	if not await _loaded():
		return false
	check(game.journey.level == 1 and game.journey.inventory.vault.count(null) == 96,
		"Death crossed playthroughs")
	print("PASS: deposit, withdrawal, weapon stats, level 1 reset, vault and both backups")
	return not failed


func _growth() -> void:
	var data := Journey.new()
	data.inventory = Journey.Inventory.new(true)
	data.open(game.journey.folder.path_join("training-test"),1)
	var inv := data.inventory
	data.experience({},650)
	check(data.level == 3 and data.training.available(3,false)==2 and data.training.available(3,true)==2,"Two level gains")
	data.learn(0,3)
	check(data.training.spent==0,"Skill skipped prerequisites")
	data.learn(0,1)
	data.learn(0,2)
	data.learn(0,3)
	data.learn(2,0)
	data.learn(3,0)
	data.learn(0,0)
	check(data.training.spent==1 and data.training.learned(Journey.Training.QUICK) and data.training.stats==[0,0,1,1] and data.health==118 and data.stamina==115,
		"Stat or skill point accounting failed")
	check(not Journey.Training.new().restore({"paths":[1,1,1,0],"stats":[0,0,0,0]},3,true),"Accepted overspent save")
	check(inv.exchange({},{"Berries":3,"Salt":1,"Iron":3,"Flax":4,"Resin":2,"Quartz":2,"Moonstone":1,"Herbs":1}),"Cannot add resources")
	data.consume("Berries")
	check(data.bag.Berries==3,"Full stamina wasted a berry")
	data.stamina=10
	data.consume("Berries")
	check(data.stamina==65 and data.bag.Berries==2,"Berry restore")
	for recipe in range(1,7):
		data.discover(recipe)
		data.craft(recipe)
	var blade := inv.held()
	check(data.bag.Tonic==1 and data.bag.Bandage==1 and data.bag["Repair kit"]==1 and blade.damage==22 and blade.element!="",
		"Field crafting did not produce goods or upgrade weapon")
	data.consume("Tonic")
	data.health=20
	data.consume("Bandage")
	inv.wear(50)
	data.consume("Repair kit")
	check(data.stamina==115 and data.health==100 and inv.held().durability==70 and data.bag.Iron==0,"Field item use")
	var site: String = game.cache.recipes[Vector2i.ZERO].id
	World.Errands.advance(data,site,"Vale",1)
	check(World.Errands.tracked(data).job==2,"Lamp quest was not tracked")
	World.Errands.advance(data,site,"Vale",1)
	World.Errands.advance(data,site,"Vale",1)
	check(data.bag.Coins==31 and not data.bag["Lamp wick"] and World.Errands.step(data,site,2)==-2,"Lamp payment or duplication")
	var spawns := {}
	var grades := {}
	var uncommon := {}
	for i in 4096:
		var source := "test-site/%d" % i
		var item := inv.roll(source,1,true)
		grades[item.grade] = true
		spawns[inv.forage(source)] = true
		if item.grade >= 4:
			check(item.element and inv.reach(item)>3 and item.damage>=26,"Missing rare gear benefits")
			uncommon = item
	check(spawns.has("Herbs") and spawns.has("Moonstone") and spawns.size()>=9 and grades.size()>=6,"Unreachable materials or quality tiers")
	check(inv.exchange({}, {},uncommon) and data.save(),"Save crafted gear")
	var loaded := Journey.new()
	check(loaded.open(data.folder,1) and loaded.training.ranks==data.training.ranks and loaded.training.stats==data.training.stats
		and loaded.inventory.held()==inv.held() and loaded.inventory.pack.has(uncommon),"Training or rolled quality lost on reload")
	loaded.restart_life()
	check(loaded.training.stats==[0,0,0,0] and loaded.training.spent==0 and loaded.training.ranks.count(0)==61,"Death retained training")
	print("PASS: skill prerequisites, both point pools, crafting, berry, wick quest, shared rarity tables, 4096 rolls and reload")


func _long_progression() -> void:
	var data := Journey.new()
	data.open(game.journey.folder.path_join("long-progression"),1)
	data.health = 42
	data.stamina = 31
	for target in [1000,10000,100000]:
		data.experience({},(target-data.level)*(75*(data.level+target)+25))
		check(data.level==target and data.xp==0 and data.target_xp()==150*target+100,"Incorrect XP threshold")
		check(data.max_health()==100 and data.max_stamina()==100 and data.defense()==0 and data.power()==8
			and data.health==42 and data.stamina==31,"Level gain changed stats or refilled resources")
		check(data.training.available(target,false)==target-1 and data.training.available(target,true)==target-1,
			"Lost points during a multi-level gain")
	data.learn(0,0,10000)
	data.learn(1,0,20000)
	data.learn(2,0,40000)
	data.learn(3,0,29999)
	data.learn(0,0)
	check(data.power()==40008 and data.defense()==60000 and data.health==720042 and data.stamina==450016
		and data.training.available(data.level,false)==0,"Bulk stat assignment or overspending")
	var item := Journey.Inventory.roll("high-test",data.level,true)
	check(item.damage>199000 and data.inventory.exchange({}, {},item),"High-level drop")
	for node in [1,2,3]:
		data.learn(0,node)
	data.learn(0,4)
	check(data.training.spent==9 and not data.training.learned(Journey.Training.FINISH),"Branch or rank requirement")
	data.learn(0,2)
	data.learn(0,4)
	check(data.training.spent==85 and data.training.learned(Journey.Training.FINISH),"Increasing skill price")
	check(data.save(),"High-level save")
	var fresh := Journey.new()
	check(fresh.open(data.folder,1) and fresh.inventory.pack.has(item) and fresh.level==data.level
		and fresh.training.spent==85 and fresh.training.stats==data.training.stats,"High-level reload")
	var tree_data := Journey.Training.new()
	for row in 4:
		for node in range(1,16):
			var id := row*15+node
			for rank_now in 3:
				tree_data.spend(Journey.MAX_LEVEL,row,node)
				check(tree_data.ranks[id]==rank_now+1 and tree_data.effect(id)>0,"Unreachable skill rank")
				var label: String = tree_data.SKILLS[id][1] % tree_data.effect(id)
				check(not label.is_empty(),"Missing rank description")
			tree_data.spend(Journey.MAX_LEVEL,row,node)
	check(tree_data.spent==970600 and tree_data.spent>100000,"All skill costs or maximum rank")
	var snapshot := tree_data.snapshot()
	check(not Journey.Training.new().restore(snapshot,100000),"Accepted completed trees too early")
	check(Journey.Training.new().restore(snapshot,970601),"Rejected earned ranks")
	snapshot.ranks[0] = 0
	check(not Journey.Training.new().restore(snapshot,Journey.MAX_LEVEL),"Accepted orphaned skill")
	var old := Journey.Training.new()
	check(old.restore({"stats":[1,1,0,0],"paths":[3,2,1,3]},10,true) and old.spent==9
		and old.learned(old.FINISH) and old.learned(old.MOMENTUM),"Lost legacy training")
	check(fresh.training.restore(old.snapshot(),10) and fresh.training.spent==9,"Repriced legacy training")
	var hero = game.player
	var previous: Journey = hero.journey
	var sample := Journey.new()
	sample.inventory = Journey.Inventory.new(true)
	sample.training = tree_data
	hero.journey = sample
	hero.stop_action()
	check(hero.swing() and hero.swing_power==19 and sample.stamina==94 and hero.reach_for(2)>4.4
		and hero.link_window()==0.25,"Weapon and timing branches")
	hero.stop_action()
	hero.hit(50,Vector3.RIGHT,null,true)
	check(sample.health==59 and hero.invulnerable>1.0,"Ward or rebound failed")
	sample.inventory.exchange({},{"Herbs":1,"Flax":2})
	sample.stamina=0
	sample.consume("Herbs")
	check(sample.health==100 and sample.stamina==30,"Remedy or healing failed")
	hero.affliction("snare",Vector3.ZERO)
	check(hero.snared<0.9 and hero._actions(0.1,false)>5.9,"Mobility upgrades failed")
	hero.journey = previous
	hero.stop_action()
	print("PASS: points only to level 100000, all 180 ranks, legacy prices, high-level loot and skill effects")


func _full_bag() -> void:
	var stock := Journey.Inventory.new(true)
	stock.wear(13)
	stock.held().rank = 1
	check(stock.quote(-1,true) == 3 and stock.service(-1,true).contains("enough") and stock.held().durability == 67,
		"Weapon should remain worn if payment fails")
	stock.exchange({},{"Coins":7,"Wood":2})
	stock.service(-1,true)
	check(stock.held().durability == 80 and stock.held().rank == 1 and stock.held().damage == 16 and stock.totals().Coins == 4,
		"Repair changed the roll or charged incorrectly")
	stock.service(-1,true)
	stock.service(0,false)
	check(stock.totals().Coins == 4,"Sold coins or paid for an undamaged item")
	stock.service(3,false)
	check(stock.totals().Coins == 5 and stock.totals().Wood == 1,"Stack sale removed too many units")
	check(not stock.quote(-1,false) and stock.stow_hand(0),"Remove before selling")
	var index := stock.pack.find_custom(func(item): return item is Dictionary and item.kind=="Sword")
	stock.service(index+8,false)
	check(not stock.weapon and stock.pack[index]==null and stock.pack[index+8]==null and stock.totals().Coins==18,
		"Selling a stored multi-cell weapon lost the payout or left a ghost")
	var crowded := Journey.Inventory.new(false)
	crowded.exchange({},{"Wood":1280})
	Stock.fill(crowded.pack)
	crowded.service(0,false)
	check(crowded.totals().Wood == 1280 and not crowded.totals().Coins,"A failed coin payout removed goods")
	if not failed:
		print("PASS: repair, sale confirmation, stack pricing, equipment coverage and failed payment rollback")
	var weapons := Journey.Inventory.new(true)
	weapons.stow_hand(0)
	var old_save := {"version": 3, "pack": weapons.snapshot(weapons.pack), "vault": weapons.snapshot(weapons.vault), "equipped": 0}
	old_save.pack[0].erase("durability")
	check(weapons.restore(old_save.duplicate(true)) and weapons.held().durability == 80, "Legacy sword durability")
	weapons.wear(80)
	check(weapons.held().kind == "Axe" and weapons.pack.count(null) == 64, "Break must free the sword and switch")
	weapons.wear(100)
	check(weapons.held().kind == "Fists" and weapons.pack.count(null) == 64, "Broken axe should leave fists")
	old_save.version = 4
	check(not weapons.restore(old_save), "Reject broken weapons in a save")
	var test := Journey.new()
	test.inventory = Journey.Inventory.new(true)
	var inv := test.inventory
	var variants := {}
	for i in 14:
		var weapon := inv.roll(str(i), 4, true)
		variants[weapon.kind] = true
		check(weapon == inv.roll(str(i), 4, true), "Unstable loot")
	check(variants.size() == 2, "Weapon types never varied")
	check(inv.pack.count(null)==60 and inv.stow_hand(0),"Held sword used bag space")
	check(inv.pack.count(null) == 58 and inv.anchor(inv.pack, 10) == 1, "Weapon coverage")
	Stock.fill(inv.pack)
	check(test.collect("chest", {"Wood": 2}).contains("full") and not test.changes.has("chest")
		and test.xp == 0, "Full bag consumed a chest")
	inv.transfer(8, false)
	check(not inv.weapon and inv.vault.count(null) == 94, "Transfer from covered cell")
	check(inv.exchange({}, {"Coins": 7, "Shells": 1}), "Should fit coins")
	test.trade("site", 2)
	check(test.bag.Coins == 7 and test.bag.Herbs == 0, "Full bag charged for failed purchase")
	check(inv.transfer(12, true).contains("full") and inv.vault[0] != null, "Full bag lost deposit")
	check(inv.exchange({"Coins": 7}, {"Wood": 20}) and inv.exchange({}, {"Wood": 1}) and inv.totals().Wood==21,
		"Full grid did not accept an existing resource")
	inv.vault.fill({"kind": "Coins", "count": 99})
	check(inv.transfer(1, false).contains("full") and inv.pack[1] != null, "Full vault ate a weapon")
	var old := {"version": 2, "pack": [], "vault": [], "equipped": 15}
	for i in 24:
		old.vault.append(inv.pack[1].duplicate())
		if i < 16:
			old.pack.append(inv.pack[1].duplicate())
	check(inv.restore(old) and inv.pack.count(null)==4 and inv.vault.count(null)==0
		and inv.held().kind=="Axe", "Full legacy grids lost gear")
	check(inv.stow_hand(0),"Former weapon cell unavailable")
	inv.discard(63)
	check(inv.pack.count(null)==4 and not inv.weapon, "Discard from covered cell")
	check(inv.exchange({}, {}, {"kind":"Shield","defense":6}) and test.defense()==0, "Carried shield gave defense")
	check(inv.equip_hand(63) and test.defense()==6 and inv.stow_hand(1),"Shield slot")
	var snapshot := {"version": 3, "pack": inv.snapshot(inv.pack), "vault": inv.snapshot(inv.vault), "equipped": -1}
	snapshot.pack[63] = {"kind": "Coins", "count": 1}
	check(not inv.restore(snapshot), "Overlapping saved items")
	print("PASS: capacity, multi-cell transfers, legacy migration and weapon rolls")


func _recover_loot() -> bool:
	var id := "12,12/ember"
	var foe := _find("enemies", id)
	if not foe:
		return false
	var storage := game.journey.inventory
	Stock.fill(storage.pack)
	_place(foe.global_position + Vector3.LEFT * 1.6)
	game.player.direction = Vector3.RIGHT
	game.player.swing_power = 999
	game._strike()
	check(game.journey.changes.has(id + "/unclaimed") and game.journey.xp == 5,
		"Defeat must grant XP and leave loot when full")
	if not await _restart():
		return false
	var chest := _find("interactions", id + "/loot")
	if not chest or _find("enemies", id):
		push_error("Overflow loot did not survive a reload")
		return false
	_place(chest.global_position + Vector3.LEFT)
	await _action("interact")
	check(game.journey.changes.has(id + "/unclaimed"), "Blocked pickup erased loot")
	for index in range(16):
		game.journey.inventory.transfer(index, false)
	await _action("interact")
	check(game.journey.bag.get("Mantis blade")==1 and game.journey.bag.Shells == 0 and game.journey.bag.Coins == 0 and game.journey.xp == 5
		and not game.journey.changes.has(id + "/unclaimed") and not _find("interactions", id + "/loot"),
		"Overflow loot duplicated XP or lost drops")
	if not failed:
		print("PASS: full-bag enemy loot persists and pays XP once")
	return not failed

func wardens() -> bool:
	var logbook := Journey.Story.new()
	for i in 8:
		check(logbook.speak("miss%d" % i, 0.1) == 0, "The ten percent cutoff must be exclusive")
		var tier: int = [1,2,1,3,1,2,1,4][i]
		check(logbook.speak("hit%d" % i, 0.099) == tier, "Wrong clue tier")
		check(logbook.speak("hit%d" % i, 0.99) == tier and logbook.count == i+1, "Repeated NPC rerolled")
	check(logbook.clue_tier(1048576) == 21 and logbook.clue_tier(1048577) == 1, "Capped clue progression")
	var site: String = game.cache.recipes[Vector2i.ZERO].id
	var gate := _find("interactions",site + "/gate")
	if not gate:
		return false
	var outside := gate.global_position + Vector3.BACK * 1.5
	game.journey.story.speak(site + "/Nell", 0.02)
	await _visit("Nell")
	check(game.book.visible and game.paused and game.book.tier == 1, "NPC did not share a clue")
	_key(KEY_2)
	check(game.book.reply == "clue", "Missing dialogue reply")
	_key(KEY_1)
	_key(KEY_1)
	check(game.book.reply == "tale", "Missing story branch")
	_key(KEY_1)
	_key(KEY_3)
	check(game.book.reply == "job","Missing job response")
	_key(KEY_ESCAPE)
	await _outside()
	check(game.objective().label == "Find Jory","Nell did not start the errand")
	gate = _find("interactions",site+"/gate")
	outside = gate.global_position + Vector3.BACK * 1.5
	_key(KEY_L)
	_key(KEY_RIGHT)
	await _frames(3)
	check(game.book._journal_pages()[game.book.page].role == "runner","Wrong first task in journal")
	_key(KEY_LEFT)
	_key(KEY_ENTER)
	check(game.objective().label != "Find Jory","Main route could not be selected")
	_key(KEY_LEFT)
	check(game.book.visible and game.book.tier == 1, "Missing journal entry")
	_key(KEY_L)
	_place(outside)
	await _action("interact")
	_key(KEY_ENTER)
	check(game.book.visible and not game.arena, "Skipped bounty gate")
	_key(KEY_ESCAPE)
	game.journey.changes[site + "/paid"] = true
	# Clear the test filler used by the capacity scenario.
	game.journey.inventory = Journey.Inventory.new(true)
	var chart := game.journey.chart.snapshot().duplicate()
	await _action("interact")
	_key(KEY_ENTER)
	await _frames(3)
	if not game.arena:
		push_error("Could not enter arena")
		return false
	check(game.sound.current == "boss1", "Arena must use this warden's score")
	_key(KEY_M)
	check(not game.atlas.visible and game.chunks.is_empty(), "Arena exposed world map")
	game._moved(game.player.position)
	check(game.journey.chart.snapshot() == chart and game._save(), "Arena revealed terrain")
	check(game.journey.offset.is_equal_approx(Vector2(outside.x,outside.z)), "Arena coordinates leaked into save")
	var foe := game.arena.guardian
	var before_victory := Journey.Progression.cost(1,game.journey.level-1)+game.journey.xp
	await _patterns(foe)
	game.player.position = foe.position + Vector3.LEFT * 1.6
	game.player.direction = Vector3.RIGHT
	game.player.swing_power = foe.max_hp
	game._strike()
	check(foe.health == foe.max_hp, "Warden guard should resist premature swings")
	# Evaluate reward handling after four separate windows, including the damage cap.
	for window in 4:
		foe.parried()
		for attack in 3:
			game._strike()
		if window < 3:
			check(foe.health > 0 and not foe.opening(), "A single flurry bypassed the warden guard")
	check(foe.health == 0 and not foe.is_in_group("enemies") and not foe.is_queued_for_deletion(),
		"Defeated warden must leave combat immediately and finish its death animation")
	await _frames(2)
	check(game.journey.story.tier == 2 and game.journey.inventory.shield_defense() == 0 and game.journey.bag.get("Warden seal")==1, "Victory trophy missing or free shield")
	game.journey.trade(site,9)
	check(game.journey.inventory.shield_defense()==6 and not game.journey.bag.get("Warden seal"),"Seal exchange failed")
	check(Journey.Progression.cost(1,game.journey.level-1)+game.journey.xp == before_victory+400, "Warden quest XP")
	await _frames(56)
	check(not is_instance_valid(foe), "Death animation leaked the guardian")
	game.player.position = game.arena.ring.position + Vector3.LEFT
	await _action("interact")
	if not await _loaded() or not await _restart():
		return false
	check(game.journey.story.tier == 2 and game.journey.inventory.shield_defense() == 6 and
		game.journey.story.clues == [1] and game.player.position.distance_to(outside) < 0.05,
		"Boss progression, shield or exit lost on restart")
	var current := game.journey.story
	check(current.speak(site + "/Nell", 0.0) == 1 and current.count == 1, "NPC rerolled after load")
	current.speak("second",0.0)
	_key(KEY_L)
	_key(KEY_LEFT)
	check(game.book.tier == 2, "Latest clue unavailable from the journal")
	_key(KEY_LEFT)
	check(game.book.tier == 1, "Journal lost old clue")
	_key(KEY_L)
	check(current.blocked(game.cache.boss(2),game.journey,site), "Sunstone check skipped")
	game.journey.inventory.exchange({}, {"Sunstones":1})
	var regent := game.cache.boss(2)
	check(current.blocked(regent,game.journey,site), "A sunstone alone bypassed the second journey")
	check(game.objective().label=="Ash register","First field objective missing")
	for i in regent.trials.size():
		var stop := Journey.Story.objective(regent,game.journey)
		var metres := Vector2i(stop.x,stop.y)*800+Vector2i(400+stop.east,400+stop.north)
		game.journey.anchor = World._key(Vector3.ZERO,metres)*32
		var offset := metres-game.journey.anchor
		game.journey.offset = Vector2(offset.x,-offset.y)
		game._enter(game.journey)
		if not await _loaded():
			return false
		var actor := _find("enemies" if stop.kind=="hunt" else "interactions",stop.id)
		if not actor:
			check(false,"Missing trial actor "+str(stop.id))
			return false
		check(not game._water(actor.global_position),"Flooded trial site")
		_place(actor.global_position+Vector3.LEFT)
		if stop.kind=="hunt":
			check(actor.tough and not actor.warden and actor.pattern=="grove","Wrong field guard")
			actor.health=1
			actor.stagger=1.0
			actor.windup=0
			game.player.stop_action()
			game.player.direction=Vector3.RIGHT
			game.player.attack_reach=3.0
			game.player.swing_power=100
			game._strike()
		else:
			if stop.kind=="supply":
				game.interaction = actor
				game._use_target()
				check(not game.journey.changes.has(stop.id),"Accepted an empty delivery")
				check(not game.journey.book.learned.has(1),"Supply objective taught a recipe")
				game.journey.inventory.exchange({},{"Herbs":1,"Flax":1,"Coins":Journey.plan_price(1)})
				game.journey.buy_plan(1)
				game.journey.craft(1)
			game.interaction = actor
			game._use_target()
		check(game.journey.changes.has(stop.id),"Trial failed "+stop.label)
		if not await _restart():
			return false
		check(game.journey.changes.has(stop.id),"Lost progress after reloading")
	check(not current.blocked(regent,game.journey,site), "Completed journey and sunstone ignored")
	game.book.open("gate","",2,site)
	_key(KEY_ENTER)
	check(not game.arena and game.book.visible, "Wrong sector opened a gate")
	_key(KEY_ESCAPE)
	print("PASS: NPC odds, clue order, journal, gate, arena, shield and offline return")
	return not failed


func _patterns(hound: World.Beetle) -> void:
	# Exercise actual physics and tells across the full arena. Put the traveler
	# beyond a roaming enemy's leash, without consuming the test save's life.
	game.player.invulnerable = 80
	hound.remove_from_group("enemies")
	await _animals()
	for pattern in ["cave","grove","lift","well","arch","hole","ashwing"]:
		var enemy := World.Beetle.new()
		var spawn := Vector3.LEFT * 10
		if pattern == "ashwing":
			spawn = Vector3.LEFT * 3
		enemy.setup("test",spawn,game.paint.duplicate(),3,pattern in ["cave","lift","arch"])
		enemy.elite(pattern)
		game.arena.add_child(enemy)
		game.player.position = Vector3.RIGHT*10
		var moves := []
		var farthest := 0.0
		for frame in 450:
			await _frames(1)
			if enemy.windup > 0 and enemy.index == moves.size():
				moves.append(enemy.move)
			if enemy.move in ["burrow","dive"]:
				check(not enemy.reachable() and enemy.marker.visible,"An evasive move lost its tell")
			farthest = maxf(farthest,spawn.distance_to(enemy.position))
			if enemy.opening():
				break
		check(moves == enemy.CHAINS[pattern] and enemy.opening() and farthest > 3, "Broken attack sequence " + pattern + str(moves))
		enemy.health = enemy.max_hp / 2
		check(enemy._length() == moves.size()+1,"No second phase for " + pattern)
		enemy.queue_free()
		await _frames(1)
	hound.add_to_group("enemies")
	game.player.invulnerable = 0
	print("PASS: all six entrance patterns and Ashwing complete attack chains and expose a recovery window")


func _animals() -> void:
	# A stationary target in the empty arena should see two distinct combinations.
	for wolf in [false,true]:
		var enemy := World.Beetle.new()
		var start := Vector3.LEFT*(9.2 if wolf else 6.8)
		enemy.setup("animal",start,game.paint.duplicate(),1,wolf)
		game.arena.add_child(enemy)
		game.player.position = Vector3.ZERO
		var expected := [["rush","step","rush"],["rush","step","jump"]] if wolf else [["snap","jump"],["jump","snap"]]
		var moves := []
		var stride := false
		var sidestep := false
		var spread := false
		var last_cycle := 0
		for frame in 580:
			await _frames(1)
			if enemy.cycle != last_cycle:
				check(moves == expected[last_cycle] and enemy.opening(),"Wrong animal chain " + str(moves))
				moves.clear()
				last_cycle = enemy.cycle
				if last_cycle >= 2:
					break
			if enemy.windup > 0 and enemy.index == moves.size():
				moves.append(enemy.move)
				if enemy.move == "rush":
					check(enemy.lane.visible,"Wolf lost its charge line")
			if enemy.move == "jump":
				check(enemy.marker.visible,"Pounce has no landing circle")
				if not wolf:
					spread = spread or absf(enemy.pose.plates[0].rotation.z) > 0.4
			if moves.is_empty() and enemy.cycle == 0:
				sidestep = sidestep or absf(enemy.position.z)>0.5
				if enemy.pose.legs.size() == (4 if wolf else 6):
					var a: Vector3 = enemy.pose.legs[0].rotation
					var b: Vector3 = enemy.pose.legs[3].rotation
					stride = stride or (absf(a.x)>0.22 and is_equal_approx(a.x,b.x) if wolf else
						absf(a.y)>0.2 and is_equal_approx(a.y,-b.y))
		check(last_cycle == 2 and sidestep and stride and (wolf or spread),"Incomplete movement or gait for "+enemy.species)
		enemy.queue_free()
		await _frames(1)
	print("PASS: wolf flank, charge and pounce, beetle zigzag, bite and leap, both walking cycles")


func riddle() -> bool:
	var player := game.journey
	var logbook := player.story
	check(logbook.tier == 1 and logbook.count == 0, "New game inherited progress")
	check(player.weapon == -1 and player.inventory.pack.count(null)==64, "New game inherited gear")
	var chest := _find("interactions","12,12/cache")
	_place(chest.global_position + Vector3.BACK * 1.5)
	await _action("attack")
	_key(KEY_Q)
	check(player.weapon >= 0, "Cannot equip a weapon from the first chest")
	player.inventory = Journey.Inventory.new(true)
	check(logbook.blocked(game.cache.boss(4),player,""), "Missing shells accepted")
	player.inventory.exchange({}, {"Shells":2})
	check(logbook.blocked(game.cache.boss(4),player,""), "Shells bypassed the well expedition")
	player.inventory.stow_hand(0,true)
	logbook.tier = 3
	# Resume an existing tier-three save where the player beat the Regent.
	player.anchor = Vector2i(1184,384)
	player.offset = Vector2(16,-16)
	game._enter(player)
	if not await _loaded():
		return false
	var route := game.objective()
	check(route.get("area") == Vector2i(3,1) and route.label == "Punch clock" and not route.local
		and route.target.z < game.player.position.z,
		"After two victories, the lift should be tracked without requiring whispers")
	var old_gate := _find("interactions",game.cache.recipes[Vector2i(1,0)].id + "/gate")
	check(not old_gate,"Cleared gate still spawned in an inactive sector")
	logbook.speak("test",0.01)
	# Jump to the wilderness lift and check both locks.
	var lift := game.cache.boss(3)
	var target := Vector2i(3,4)*800+Vector2i(400,650)
	player.anchor = World._key(Vector3.ZERO,target)*32
	player.offset = Vector2(target.x-player.anchor.x,-(target.y-player.anchor.y))
	game._enter(player)
	if not await _loaded():
		return false
	var gate := _find("interactions",game.cache.recipes[Vector2i(3,4)].id + "/gate")
	if not gate:
		return false
	_place(gate.global_position + Vector3.BACK * 1.5)
	await _action("interact")
	_key(KEY_1)
	check(game.book.visible and not game.arena,"Riddle bypassed missing trials")
	for i in lift.trials.size():
		player.changes[Journey.Story.trial_key(lift,i)] = true
	_key(KEY_2)
	check(game.book.visible and game.book.note != "" and not game.arena, "Incorrect answer accepted")
	_key(KEY_1)
	await _frames(3)
	if not game.arena:
		return false
	game.player.hit(9999,Vector3.LEFT)
	await tree.create_timer(3.2).timeout
	if not await _loaded() or not await _restart():
		return false
	player = game.journey
	check(not game.arena and game.sector == Vector2i.ZERO and player.level == 1 and
		player.story.count == 0 and player.story.tier == 1 and player.inventory.pack.count(null) == 64
		and player.inventory.vault.count(null) == 94, "Death in arena lost vault or kept a life")
	check(player.echoes.fallen.size()>0,"No arena death recorded")
	game.enter_arena(lift)
	await _frames(2)
	var shade := _find("enemies","fallen/%d"%player.echoes.deaths)
	if not shade is World.Fallen:
		check(false,"Arena Fallen missing")
		return false
	var tier := player.story.tier
	var prior_balance := player.echoes.balance
	shade.damage(1000000,Vector3.RIGHT)
	game._defeat(shade)
	check(player.echoes.balance==prior_balance+1,"Fallen kill missing immediate Echo")
	game._defeat(shade)
	check(player.echoes.balance==prior_balance+1,"Duplicate Fallen reward")
	check(not player.echoes.fallen.has(shade.id) and player.story.tier==tier,"Fallen counted as Warden")
	var saved := Journey.new()
	check(saved.open(player.folder,player.slot) and not saved.echoes.fallen.has(shade.id),"Fallen revived after reload")
	check(saved.echoes.balance==prior_balance+1,"Fallen Echo lost on reload")
	game._enter(player)
	if not await _loaded():
		return false
	print("PASS: riddle rejection, arena Fallen, permanent defeat and offline respawn")
	return not failed
