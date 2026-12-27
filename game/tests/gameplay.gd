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
	var prefix := "12,12/"
	var grove := _find("interactions", prefix + "grove")
	if not grove:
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
	var facing: Vector3 = game.player.direction
	_key(KEY_I)
	check(game.paused and game.hud.menu, "Inventory must pause the game")
	_key(KEY_2)
	if not await _loaded():
		return false
	check(game.journey.slot == 2 and game.journey.bag.Wood == 0 and
		_find("interactions", prefix + "grove") != null, "Second timeline lost its tree")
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
		return false
	for i in 2:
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
	game.player.hit(1000, Vector3.LEFT)
	await _frames(90)
	if not await _loaded():
		return false
	check(game.player.position.is_equal_approx(start) and game.journey.health == 110 and
		game.journey.armored and not _find("enemies", prefix + "ember") and
		not _find("enemies", "12,11/ember"), "Respawn or defeated enemy save")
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
	var test := Journey.new()
	test.open(game.journey.folder, 3)
	test.bag.Wood = 9
	test.save()
	test.bag.Wood = 11
	test.save()
	var damaged := FileAccess.open(test._path(3, test.revision % 2), FileAccess.WRITE)
	damaged.store_string("interrupted")
	damaged.close()
	var backup := Journey.new()
	check(backup.open(test.folder, 3) and backup.bag.Wood == 9, "Save backup unavailable")
	return not failed
