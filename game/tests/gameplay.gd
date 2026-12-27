extends RefCounted
## Runs in the exploration test's isolated cache. Never uses real playthroughs.
const World := preload("res://scripts/world.gd")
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
	game._follow_ground()
	game.get_node("Camera").snap_to_target()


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
	var initial_map := game.journey.chart.snapshot().duplicate()
	var initial_hour := game.journey.hour
	game.journey.change_style()
	check(game.journey.style == 0, "Styles unlock at level 2")
	_key(KEY_M)
	check(game.paused and game.atlas.visible and not game.player.controls_enabled, "Map must pause play")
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
	await _action("interact")
	await _frames(42)
	check(game.journey.bag.Wood == 3 and not _find("interactions", prefix + "grove"), "Chop tree")
	check(game.journey.reward(prefix + "grove", {"Wood": 3}, 5).is_empty(), "Duplicate reward")
	var saved := game.player.position
	var walked_map := game.journey.chart.snapshot().duplicate()
	check(walked_map != initial_map, "Walking should reveal new ground")
	var facing: Vector3 = game.player.direction
	_key(KEY_I)
	check(game.paused and game.hud.menu, "Inventory must pause the game")
	_key(KEY_2)
	if not await _loaded():
		return false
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
	check(game.journey.chart.snapshot() == walked_map, "Offline reload lost explored ground")
	check(game.journey.slot == 1 and game.journey.bag.Wood == 3 and
		not _find("interactions", prefix + "grove"), "First timeline lost wood or regrew tree")
	check(game.player.position.is_equal_approx(saved) and game.player.direction.is_equal_approx(facing),
		"Saved position or facing changed")
	var chest := _find("interactions", prefix + "cache")
	_place(chest.global_position + Vector3.BACK * 1.5)
	await _action("interact")
	check(game.journey.bag.Coins == 12 and game.journey.bag.Herbs == 2, "Chest loot")
	_place(start)
	game.journey.stamina = 100
	Input.action_press("sprint")
	Input.action_press("move_up")
	await _frames(21)
	Input.action_release("sprint")
	Input.action_release("move_up")
	check(game.player.position.distance_to(start) > 1.38 and game.journey.stamina < 99, "Sprint")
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
	if not foe:
		push_error("Missing beetle")
		return false
	_place(foe.global_position + Vector3.LEFT * 1.45)
	await _frames(53)
	check(game.journey.health < 100, "Beetle did not land its telegraphed attack")
	_place(foe.global_position + Vector3.LEFT * 1.6)
	game.player.direction = Vector3.RIGHT
	await _action("attack")
	await _frames(10)
	check(foe.health == foe.MAX_HP - 16 and game.player.slash.get_surface_count() == 1,
		"Sword contact or slash missing")
	await _frames(14)
	check(foe.health == foe.MAX_HP - 16 and game.player.slash.get_surface_count() == 0,
		"One swing must only hit once")
	_key(KEY_Q)
	check(game.journey.weapon == 1, "Weapon switch")
	for i in 2:
		if not is_instance_valid(foe):
			break
		_place(foe.global_position + Vector3.LEFT * 1.6)
		game.player.direction = Vector3.RIGHT
		await _action("attack")
		await _frames(34)
	check(not _find("enemies", prefix + "ember") and game.journey.bag.Shells == 1,
		"Melee combat and enemy reward")
	check(game.journey.level == 2 and game.journey.max_health() == 110, "Level up")
	var pond := _find("enemies", "12,11/ember")
	if not pond:
		push_error("Missing pond beetle")
		return false
	await _frames(34)
	for i in 2:
		if not is_instance_valid(pond):
			break
		_place(pond.global_position + Vector3.LEFT * 1.6)
		game.player.direction = Vector3.RIGHT
		await _action("attack")
		await _frames(34)
	check(game.journey.bag.Shells == 2, "The pond beetle must drop the second shell")
	_key(KEY_I)
	_key(KEY_C)
	_key(KEY_C)
	check(game.journey.armored and game.journey.bag.Wood == 0 and game.journey.bag.Shells == 0,
		"Crafting resources must be consumed exactly once")
	_key(KEY_I)
	await _frames(70)
	_place(start + Vector3.FORWARD * 5)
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
	legacy.version = 1
	legacy.weapon = 0
	legacy.bag = {"Wood": 9, "Herbs": 0, "Shells": 0, "Coins": 2400}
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
	check(upgraded.bag.Coins + upgraded.inventory.vault[0].count == 2400, "Legacy overflow lost coins")
	check(upgraded.save() and upgraded.open(test.folder, 3), "Migrated inventory did not reload")
	# Simulate a character who died under the previous level-zero rule.
	upgraded.level = 0
	upgraded.health = upgraded.max_health() - 7
	upgraded.stamina = upgraded.max_stamina() - 3
	check(upgraded.save() and upgraded.open(test.folder, 3) and upgraded.level == 1
		and upgraded.health == 93 and upgraded.stamina == 97 and upgraded.bag.Wood == 9
		and upgraded.bag.Coins + upgraded.inventory.vault[0].count == 2400, "Level-zero save migration")
	return not failed


func _hunt() -> bool:
	var site: String = game.cache.recipes[Vector2i.ZERO].id
	var merchant := _find("interactions", site + "/mira")
	var wolf := _find("enemies", site + "/fang")
	if not merchant or not wolf or not wolf.wolf:
		push_error("Missing outfitter or wolf")
		return false
	var stall := merchant.global_position + Vector3.BACK * 1.3
	_place(stall)
	await _action("interact")
	check(game.paused and game.hud.shop == site, "Merchant dialogue failed")
	_key(KEY_1)
	check(game.journey.bounty(site) == 1, "Quest should be active")
	_key(KEY_3)
	check(game.journey.inventory.held().rank == 0, "Cannot forge without materials")
	Input.action_press("interact")
	_key(KEY_E)
	await _frames(2)
	check(not game.paused and game.hud.shop.is_empty(), "Leaving the stall reopened it")
	Input.action_release("interact")
	game.player.direction = Vector3.RIGHT
	Input.action_press("guard")
	await _frames(16)
	game.player.hit(40, Vector3.LEFT)
	check(game.player.guarding and game.journey.health == 110 and game.journey.stamina < 85,
		"Front block must spend stamina")
	Input.action_release("guard")
	await _frames(62)
	_place(wolf.global_position + Vector3.LEFT * 2.6)
	game.player.direction = Vector3.RIGHT
	for i in 90:
		await _frames(1)
		if wolf.windup > 0 and wolf.windup < 0.065:
			break
	Input.action_press("guard")
	await _frames(13)
	Input.action_release("guard")
	check(game.journey.health == 110 and wolf.stagger > 0.7, "Timed parry failed to stun charging wolf")
	await _frames(1)
	for i in 3:
		if not is_instance_valid(wolf):
			break
		_place(wolf.global_position + Vector3.LEFT * 1.6)
		game.player.direction = Vector3.RIGHT
		await _action("attack")
		check(game.player.combo == i + 1, "Combo sequence reset")
		await _frames(32)
	check(game.journey.bounty(site) == 2 and game.journey.bag.Fangs == 1, "Wolf kill or fang missing")
	_place(stall)
	await _action("interact")
	_key(KEY_1)
	var coins: int = game.journey.bag.Coins
	_key(KEY_1)
	check(game.journey.bounty(site) == 3 and game.journey.bag.Coins == coins and
		game.journey.bag.Sunstones == 1, "Bounty should pay once")
	var herbs: int = game.journey.bag.Herbs
	_key(KEY_2)
	check(game.journey.bag.Herbs == herbs + 1 and game.journey.bag.Coins == coins - 6, "Herb trade")
	# Isolate the remaining recipes from random tree and roaming wolf placement.
	game.journey.inventory.exchange({}, {"Wood": 3})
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
	_key(KEY_I)
	if not await _restart():
		return false
	check(game.journey.style == 3 and game.journey.bounty(site) == 3 and game.journey.reinforced and game.journey.inventory.held().rank == 2
		and not _find("enemies", site + "/fang"), "Offline quest and equipment persistence")
	_key(KEY_I)
	_key(KEY_2)
	if not await _loaded():
		return false
	check(game.journey.bounty(site) == 0 and game.journey.inventory.held().rank == 0 and
		_find("enemies", site + "/fang") != null, "Bounty or equipment leaked into another slot")
	print("PASS: block, wolf parry, combo, merchant, bounty and gear persistence")
	return not failed

func _bank_and_death(start: Vector3, initial_map: Dictionary) -> bool:
	check(game.journey.inventory.vault.count(null) == 24, "Another vault leaked into slot 2")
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
	var blade: Dictionary = inv.pack[5].duplicate()
	check(blade.kind in inv.WEAPONS, "Chest weapon missing")
	_key(KEY_I)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	check(inv.equipped == 5, "Cannot equip rolled weapon")
	_key(KEY_I)
	var energy := game.journey.stamina
	check(game.player.swing() and is_equal_approx(game.player.swing_length, blade.ms / 1000.0)
		and game.journey.stamina == energy - blade.cost and game.player.swing_power == game.journey.power(),
		"Rolled swing or stamina ignored")
	await _frames(45)
	await _action("interact")
	check(game.hud.banking and game.paused, "Cannot open bank")
	_key(KEY_RIGHT)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	check(inv.vault[0] == blade and inv.pack[5] == null and inv.equipped == -1, "Equipped deposit")
	_key(KEY_TAB)
	_key(KEY_ENTER)
	check(inv.pack.has(blade) and inv.vault[0] == null, "Withdrawal failed")
	_key(KEY_TAB)
	var index := inv.pack.find(blade)
	for i in index:
		_key(KEY_RIGHT)
	_key(KEY_ENTER)
	_key(KEY_I)
	if not await _restart():
		return false
	check(game.journey.inventory.vault[0] == blade, "Offline vault did not persist")
	_place(start + Vector3.LEFT * 5)
	game.player.hit(1000, Vector3.LEFT)
	var immediate := Journey.new()
	check(immediate.open(game.journey.folder, 1) and immediate.level == 1 and
		immediate.inventory.vault[0] == blade, "Death did not save immediately")
	for i in 2:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(immediate._path(1, i)).substr(65))
		check(data.level == 1 and data.xp == 0 and data.health == 100 and data.stamina == 100
			and data.pack.count(null) == 16, "Backup did not capture the level 1 reset")
	await _frames(90)
	if not await _loaded() or not await _restart():
		return false
	var fresh := game.journey
	check(game.sector == Vector2i.ZERO and game.player.position.is_equal_approx(start)
		and fresh.health == fresh.max_health() and fresh.stamina == fresh.max_stamina()
		and fresh.level == 1 and fresh.xp == 0 and fresh.target_xp() == 30
		and fresh.inventory.pack.count(null) == 16 and fresh.weapon == -1 and not fresh.armored
		and not fresh.reinforced and fresh.style == 0 and fresh.changes.is_empty()
		and fresh.chart.snapshot() == initial_map and _find("interactions", "12,12/cache") != null
		and _find("enemies", site + "/fang") != null, "Death failed to reset this life")
	check(fresh.inventory.vault[0] == blade and game.cache.recipes[Vector2i.ZERO].id == site,
		"Death lost banked items or changed recipe")
	_place(counter)
	await _action("interact")
	_key(KEY_TAB)
	_key(KEY_ENTER)
	_key(KEY_ESCAPE)
	_key(KEY_Q)
	check(fresh.inventory.held() == blade and fresh.inventory.vault.count(null) == 24, "Post-death withdrawal")
	_key(KEY_I)
	_key(KEY_DELETE)
	_key(KEY_RIGHT)
	check(fresh.inventory.held() == blade and not game.hud.discard_pending, "Discard cancellation")
	_key(KEY_LEFT)
	_key(KEY_DELETE)
	_key(KEY_DELETE)
	check(fresh.weapon == -1 and fresh.inventory.pack.count(null) == 16, "Discard confirmation")
	_key(KEY_2)
	if not await _loaded():
		return false
	check(game.journey.level == 1 and game.journey.inventory.vault.count(null) == 24,
		"Death crossed playthroughs")
	print("PASS: deposit, withdrawal, weapon stats, level 1 reset, vault and both backups")
	return not failed


func _full_bag() -> void:
	var test := Journey.new()
	var inv := test.inventory
	var variants := {}
	for i in 14:
		var weapon := inv.roll(str(i), 4, true)
		variants[weapon.kind] = true
		check(weapon == inv.roll(str(i), 4, true) and inv.exchange({}, {}, weapon), "Unstable loot")
	check(variants.size() == 2, "Weapon types never varied")
	check(test.reward("chest", {"Wood": 2}, 10).contains("full") and not test.changes.has("chest")
		and test.xp == 0, "Full bag consumed a chest")
	inv.transfer(0, false)
	check(inv.exchange({}, {"Coins": 7}), "Should fit coins")
	test.trade("site", 2)
	check(test.bag.Coins == 7 and test.bag.Herbs == 0, "Full bag charged for failed purchase")
	check(inv.transfer(0, true).contains("full") and inv.vault[0] != null, "Full bag lost deposit")
	check(inv.exchange({"Coins": 7}, {"Wood": 20}) and not inv.exchange({}, {"Wood": 1}),
		"Stack cap or exchange failed")
	for i in inv.vault.size():
		inv.vault[i] = inv.roll(str(i), 3, true)
	check(inv.transfer(1, false).contains("full") and inv.pack[1] != null, "Full vault ate a weapon")
	print("PASS: capacity, capped stacks, failed trades and repeatable weapon rolls")


func _recover_loot() -> bool:
	var id := "12,12/ember"
	var foe := _find("enemies", id)
	if not foe:
		return false
	var storage := game.journey.inventory
	for i in 14:
		storage.exchange({}, {}, storage.roll("full" + str(i), 1, true))
	_place(foe.global_position + Vector3.LEFT * 1.6)
	game.player.direction = Vector3.RIGHT
	game.player.swing_power = 999
	game._strike()
	check(game.journey.changes.has(id + "/unclaimed") and game.journey.xp == 25,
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
	for index in 3:
		game.journey.inventory.transfer(index, false)
	await _action("interact")
	check(game.journey.bag.Shells == 1 and game.journey.bag.Coins == 4 and game.journey.xp == 25
		and not game.journey.changes.has(id + "/unclaimed") and not _find("interactions", id + "/loot"),
		"Overflow loot duplicated XP or lost drops")
	print("PASS: full-bag enemy loot persists and pays XP once")
	return not failed
