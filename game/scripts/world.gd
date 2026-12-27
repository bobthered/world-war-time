extends "res://scripts/stage.gd"

const Cache := preload("res://scripts/world_cache.gd")
const Discovery := preload("res://scripts/quadrant_discovery.gd")
const Chunk := preload("res://scripts/world_chunk.gd")
const Journey := preload("res://scripts/journey.gd")
const Beetle := preload("res://scripts/beetle.gd")
const SIZE := Chunk.Terrain.SIZE
const RADIUS := 2

# Spawn south of the landmark. Positions are metres east and north.
var spawn := Vector2i(400, 394)
var cache: Cache
var origin: Vector2i
var sector: Vector2i
var chunks := {}
var pending: Array[Vector2i] = []
var ground := ShaderMaterial.new()
var grass := StandardMaterial3D.new()
var busy := false
var problem := ""
var blocked := false
var started := false
var journey := Journey.new()
var saves_enabled := true
var save_timer := 0.0
var respawn := false
var interaction: Node3D
var save_blocked := false
var remember_slot := false
var paused := false
var prompt_interval := 0.0

@onready var player: CharacterBody3D = $Player
@onready var hud := $Interface/Hud
@onready var atlas := $Interface/Map


func _ready() -> void:
	super()
	visible = false
	$Mist.visible = false
	ground.shader = preload("res://assets/ground.gdshader")
	grass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grass.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass.vertex_color_use_as_albedo = true
	grass.vertex_color_is_srgb = true
	if cache == null:
		cache = Cache.new(get_node("/root/WorldApi"))
	$Interface/Hint.hide()
	player.moved.connect(_moved)
	player.strike.connect(_strike)
	player.interact.connect(_interact)
	player.fallen.connect(_fallen)
	player.defense_feedback.connect(hud.notify)
	var slot := 1
	if saves_enabled and Cache._valid_id(cache.world_id) and FileAccess.file_exists(_folder() + "/active"):
		slot = clampi(FileAccess.get_file_as_string(_folder() + "/active").to_int(), 1, Journey.SLOTS)
	_start(slot)


func _folder() -> String:
	if not saves_enabled or not Cache._valid_id(cache.world_id):
		return ""
	return cache.root.path_join(cache.world_id).path_join("journeys")


func _start(slot: int) -> void:
	var next := Journey.new()
	if not next.open(_folder(), slot):
		hud.info = next.fault
		if not started:
			journey = next
			save_blocked = true
			player.controls_enabled = false
			$Interface/Status.text = next.fault + "    I   Slots"
		return
	_enter(next)


func _enter(next: Journey) -> void:
	journey = next
	save_blocked = false
	remember_slot = true
	started = false
	interaction = null
	blocked = false
	hud.menu = false
	hud.banking = false
	hud.withdraw = false
	hud.cell = 0
	hud.discard_pending = false
	hud.shop = ""
	atlas.hide()
	hud.remaining = 0
	hud.prompt = ""
	for chunk in chunks.values():
		chunk.queue_free()
	chunks.clear()
	pending.clear()
	player.visible = false
	player.controls_enabled = false
	var fabric := paint.duplicate()
	fabric.set_shader_parameter("is_player", true)
	player.equip(journey, fabric)
	player.collision_mask = 3
	if journey.revision > 0:
		origin = journey.anchor
		player.position = Vector3(journey.offset.x, 0, journey.offset.y)
	else:
		origin = _key(Vector3.ZERO, spawn) * SIZE
		player.position = _local(spawn)
	sector = Discovery.coordinate(player.position, origin)
	_refresh()


static func _key(pos: Vector3, anchor: Vector2i) -> Vector2i:
	return Vector2i(floori((anchor.x + pos.x) / SIZE), floori((anchor.y - pos.z) / SIZE))


func _local(metres: Vector2i) -> Vector3:
	var offset := metres - origin
	return Vector3(offset.x, 0, -offset.y)


func _refresh() -> void:
	if busy:
		return
	busy = true
	problem = ""
	var requested := sector
	cache.load_local(requested)
	_plan()
	_status()
	var failure := await cache.acquire(requested, journey.level)
	if not is_inside_tree():
		return
	busy = false
	if sector != requested:
		_refresh()
		return
	problem = failure
	_plan()
	_status()


func _plan() -> void:
	var center := _key(player.position, origin)
	pending.clear()
	$Mist.visible = false
	for key in chunks.keys():
		var d: Vector2i = (key - center).abs()
		if maxi(d.x, d.y) > RADIUS:
			chunks[key].queue_free()
			chunks.erase(key)
	for y in range(-RADIUS, RADIUS + 1):
		for x in range(-RADIUS, RADIUS + 1):
			var key := center + Vector2i(x, y)
			var point := Discovery.coordinate(Vector3.ZERO, key * SIZE)
			if not cache.ready_at(point):
				$Mist.visible = cache.ready_at(sector)
			elif not chunks.has(key):
				pending.append(key)
	pending.sort_custom(func(a, b): return a.distance_squared_to(center) < b.distance_squared_to(center))


func _build(key: Vector2i) -> void:
	if chunks.has(key):
		return
	var point := Discovery.coordinate(Vector3.ZERO, key * SIZE)
	var chunk := Chunk.new()
	chunk.position = _local(key * SIZE)
	chunk.build(key, cache.recipes[point], paint, ground, grass, cache.content, journey.changes)
	chunks[key] = chunk
	add_child(chunk)


func _process(delta: float) -> void:
	# Stream the fringe over successive frames. Never hold up walking for HTTP.
	if not pending.is_empty():
		_build(pending.pop_front())
		if not started and pending.is_empty() and cache.ready_at(sector):
			started = true
			_follow_ground()
			$Camera.snap_to_target()
			journey.folder = _folder()
			journey.chart.explore(origin, player.position, sector, chunks)
			if not journey.folder.is_empty():
				_save()
			_status()
	super(delta)
	if not started or paused:
		return
	journey.hour = fposmod(journey.hour + delta / 20.0, 24.0)
	save_timer += delta
	if save_timer >= 10:
		_save()
	prompt_interval -= delta
	if prompt_interval <= 0:
		prompt_interval = 0.12
		_nearest()
		_region()


func _follow_ground() -> void:
	var key := _key(player.position, origin)
	if not chunks.has(key):
		pending.erase(key)
		_build(key)
	var chunk: Chunk = chunks[key]
	var offset := player.position - chunk.position
	player.position.y = chunk.field.at(offset.x, -offset.z).w


func _moved(previous: Vector3) -> void:
	var next := Discovery.coordinate(player.position, origin)
	if not cache.ready_at(next):
		player.position = previous
		if not blocked:
			blocked = true
			_status()
		return
	if blocked:
		blocked = false
		_status()
	var anchor := _key(player.position, origin) * SIZE
	if anchor != origin:
		# Recenter every chunk. Global metre and sector indices stay integers.
		var delta := -_local(anchor)
		origin = anchor
		player.position += delta
		for chunk in chunks.values():
			chunk.position += delta
		$Camera.shift_origin(delta)
		_plan()
	if next != sector:
		sector = next
		_refresh()
		_status()
	_follow_ground()
	if journey.chart.explore(origin, player.position, sector, chunks):
		_save()


func _status() -> void:
	visible = started
	player.visible = started
	paused = $Interface/Backdrop.visible or hud.menu or not hud.shop.is_empty() or atlas.visible or respawn
	player.controls_enabled = started and not paused
	var label := ""
	if save_blocked:
		label = journey.fault + "    I   Slots"
	elif busy:
		label = "Fetching nearby sectors…"
	elif not problem.is_empty():
		label = "R   Retry     " + problem
	elif not started:
		label = "Preparing terrain…"
	if blocked and not busy:
		label = "Unexplored ground     •     R   Retry"
	$Interface/Status.text = label
	$Interface/Status.visible = not paused


func _toggle_diagnostics() -> void:
	if hud.menu or atlas.visible or not hud.shop.is_empty():
		return
	super()
	hud.visible = not $Interface/Backdrop.visible
	_status()


func _unhandled_key_input(event: InputEvent) -> void:
	super(event)
	if not event.is_pressed() or event.is_echo() or $Interface/Backdrop.visible or respawn:
		return
	if event.keycode != KEY_DELETE:
		hud.discard_pending = false
	if not hud.shop.is_empty():
		if event.keycode in [KEY_ESCAPE, KEY_E]:
			hud.shop = ""
			player.wait_for_release = event.keycode == KEY_E
			_status()
		elif event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4]:
			hud.info = journey.trade(hud.shop, event.keycode - KEY_1 + 1)
			if not _save():
				hud.info = journey.fault
		return
	if atlas.visible:
		if event.keycode in [KEY_M, KEY_ESCAPE]:
			atlas.hide()
			_status()
		else:
			atlas.handle_key(event.keycode)
		return
	if event.keycode == KEY_M and started and not hud.menu:
		atlas.open(journey, sector, origin, player.position, player.direction)
		_status()
		return
	if event.keycode == KEY_R and not busy and not hud.menu and not save_blocked:
		blocked = false
		_refresh()
	if not started and (not save_blocked and (busy or _folder().is_empty())):
		return
	if event.keycode == KEY_I or event.keycode == KEY_ESCAPE:
		hud.info = ""
		if hud.menu:
			hud.menu = false
			hud.banking = false
			hud.withdraw = false
		else:
			_save()
			hud.cell = maxi(0, journey.inventory.equipped)
			hud.show_slots()
		_status()
		return
	if started and hud.menu:
		if event.keycode == KEY_DELETE and not hud.banking:
			var storage := journey.inventory
			if player.swing_time > 0 or storage.pack[hud.cell] == null:
				return
			if hud.discard_pending:
				storage.pack[hud.cell] = null
				if storage.equipped == hud.cell:
					storage.equipped = -1
					player.chain_time = 0
				hud.discard_pending = false
				_feedback("Discarded.")
			else:
				hud.discard_pending = true
			return
		if hud.navigate(event.keycode):
			return
		if event.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
			player.wait_for_release = event.keycode == KEY_E
			_use_cell()
			return
		if hud.banking:
			return
	if hud.menu and event.keycode in [KEY_1, KEY_2, KEY_3]:
		var number: int = event.keycode - KEY_1 + 1
		if busy:
			hud.info = "Finish discovery before switching."
		elif not started or _save():
			_start(number)
		return
	if not started:
		return
	match event.keycode:
		KEY_B:
			if hud.menu:
				_feedback(journey.change_style())
		KEY_Q:
			if player.swing_time == 0:
				journey.inventory.cycle()
				hud.cell = maxi(0, journey.inventory.equipped)
				player.chain_time = 0
				_feedback(journey.gear() + " equipped")
		KEY_H:
			if journey.bag.Herbs > 0 and journey.health < journey.max_health():
				journey.pay({"Herbs": 1})
				journey.health = mini(journey.health + 35, journey.max_health())
				_feedback("Herb used")
			else:
				_feedback("Full health" if journey.health == journey.max_health() else "No herbs")
		KEY_C:
			if hud.menu and not journey.armored:
				if journey.pay({"Wood": 3, "Shells": 2}):
					journey.armored = true
					_feedback("Shell vest equipped")
				else:
					hud.info = "Need 3 wood and 2 shells"
		KEY_F5:
			_feedback("Saved to slot %d" % journey.slot)


func _use_cell() -> void:
	var storage := journey.inventory
	if hud.banking:
		_feedback(storage.transfer(hud.cell, hud.withdraw))
		player.chain_time = 0
		return
	var item: Variant = storage.pack[hud.cell]
	if not item:
		hud.info = "Empty cell."
	elif item.kind in Journey.Inventory.WEAPONS and player.swing_time == 0:
		storage.equipped = hud.cell
		player.chain_time = 0
		_feedback(journey.gear() + " equipped")
	elif item.kind == "Herbs" and journey.health < journey.max_health():
		journey.pay({"Herbs": 1})
		journey.health = mini(journey.health + 35, journey.max_health())
		_feedback("Herb used")
	else:
		hud.info = "Visit a bank to store this item."


func _save() -> bool:
	save_timer = 0
	if not started or save_blocked or respawn or journey.health <= 0:
		return false
	journey.anchor = origin
	journey.offset = Vector2(player.position.x, player.position.z)
	journey.yaw = atan2(player.direction.x, player.direction.z)
	if not journey.save():
		return false
	if remember_slot and not journey.folder.is_empty():
		if not cache._write(journey.folder + "/active", str(journey.slot).to_utf8_buffer()):
			journey.fault = "Saved. Could not remember the active slot."
			return false
		remember_slot = false
	return true


func _exit_tree() -> void:
	_save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_save()


func _feedback(text: String) -> void:
	if not _save():
		text = journey.fault
	if hud.menu:
		hud.info = text
		hud.show_slots()
	else:
		hud.notify(text)


func _physics_process(delta: float) -> void:
	if not started or paused:
		return
	for enemy: Beetle in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_queued_for_deletion() or not is_ancestor_of(enemy):
			continue
		enemy.tick(delta, self)
		if respawn:
			break


func height_at(pos: Vector3) -> float:
	var key := _key(pos, origin)
	if not chunks.has(key):
		return NAN
	var chunk: Chunk = chunks[key]
	var local := pos - chunk.position
	return chunk.field.at(local.x, -local.z).w


func clear_path(a: Vector3, b: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(a + Vector3.UP, b + Vector3.UP, 1, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _region() -> void:
	var key := _key(player.position, origin)
	if not chunks.has(key):
		return
	var chunk: Chunk = chunks[key]
	var pos: Vector3 = player.position - chunk.position
	var s := chunk.field.at(pos.x, -pos.z)
	var p := chunk.base + Vector2(pos.x, -pos.z)
	if p.length() < 25:
		hud.biome = "Lantern Vale"
		return
	var key_name := "forest" if s.y > s.x else "meadow"
	if Chunk.Terrain.is_fen(s):
		key_name = "fen"
	elif s.z > maxf(s.x, s.y):
		key_name = "heath"
	hud.biome = chunk.biomes[key_name].name if not chunk.biomes.is_empty() else \
		("Cypress Fen" if key_name == "fen" else key_name.capitalize())


func _nearest() -> void:
	interaction = null
	var best := 2.55
	for obj: Node3D in get_tree().get_nodes_in_group("interactions"):
		if not is_ancestor_of(obj):
			continue
		var distance := obj.global_position.distance_to(player.position)
		if distance < best:
			best = distance
			interaction = obj
	hud.prompt = interaction.get_meta("action") if interaction else ""


func _interact() -> void:
	_nearest()
	if not interaction:
		hud.notify("Move closer to interact")
		return
	var action: String = interaction.get_meta("action")
	var id: String = interaction.get_meta("id")
	var chunk := interaction.get_parent() as Chunk
	var facing: Vector3 = interaction.global_position - player.position
	facing.y = 0
	if facing.length() > 0.01:
		player.direction = facing.normalized()
	if action == "Open vault":
		hud.banking = true
		hud.withdraw = false
		hud.cell = 0
		hud.info = ""
		hud.show_slots()
		_status()
		return
	if action == "Talk to Mira":
		hud.shop = chunk.settlement
		hud.info = ""
		_status()
		return
	if action == "Rest":
		journey.health = journey.max_health()
		journey.stamina = journey.max_stamina()
		journey.hour = 20.0 if journey.hour >= 6 and journey.hour < 18 else 8.0
		_feedback("Rested until dusk" if journey.hour == 20 else "Rested until morning")
		return
	if journey.changes.has(id):
		return
	var text := ""
	match action:
		"Chop tree":
			if not player.swing(true):
				hud.notify("Recover stamina to chop")
				return
			text = journey.reward(id, {"Wood": 3}, 5)
		"Gather herb":
			text = journey.reward(id, {"Herbs": 1}, 3)
		"Open chest":
			var drop := Journey.Inventory.roll(chunk.sector_seed + id, chunk.danger, true)
			text = journey.reward(id, {"Coins": 12, "Herbs": 2}, 10, drop)
		"Collect loot":
			var source := id.trim_suffix("/loot")
			text = _claim(chunk, source, interaction.get_meta("wolf"))
		"Take sunstone":
			text = journey.reward(id, {"Sunstones": 1}, 40)
		_:
			return
	if not journey.changes.has(id):
		hud.notify(text)
		return
	chunk.collect(interaction)
	interaction = null
	hud.prompt = ""
	_feedback(text)


func _claim(chunk: Chunk, id: String, wolf: bool) -> String:
	var loot := {"Fangs": 1, "Coins": 12} if wolf else {"Shells": 1, "Coins": 4}
	loot.Coins += maxi(0, chunk.danger - 1)
	if wolf and not id.ends_with("/fang") and posmod(id.hash(), 12) == 0:
		loot.Sunstones = 1
	var drop := Journey.Inventory.roll(chunk.sector_seed + id, chunk.danger)
	var key := id + "/loot"
	var text := journey.reward(key, loot, 0, drop)
	if journey.changes.has(key):
		journey.changes.erase(id + "/unclaimed")
	else:
		journey.changes[id + "/unclaimed"] = true
	return text


func _strike() -> void:
	for enemy: Beetle in get_tree().get_nodes_in_group("enemies"):
		if not is_ancestor_of(enemy) or journey.changes.has(enemy.id):
			continue
		var diff: Vector3 = enemy.global_position - player.position
		diff.y = 0
		if diff.length() > (1.9 if journey.weapon < 0 else 3.0) or player.direction.dot(diff.normalized()) < 0.18:
			continue
		if not clear_path(player.position, enemy.global_position):
			continue
		if enemy.damage(player.swing_power, diff):
			var chunk := enemy.get_parent() as Chunk
			var xp := (38 if enemy.wolf else 25) + (enemy.level - 1) * 6
			var earned := journey.reward(enemy.id, {}, xp)
			var loot := _claim(chunk, enemy.id, enemy.wolf)
			if journey.changes.has(enemy.id + "/unclaimed"):
				chunk.loot_chest(Vector2(enemy.home.x, -enemy.home.z), enemy.id, enemy.wolf)
				loot = "Bag full. Loot left at the nest."
			_feedback(loot + "   " + earned)


func _fallen() -> void:
	respawn = true
	_status()
	hud.notify("Fallen    •    Carried items lost    •    Vault safe")
	journey.restart_life()
	journey.anchor = _key(Vector3.ZERO, spawn) * SIZE
	journey.offset = Vector2(spawn.x - journey.anchor.x, journey.anchor.y - spawn.y)
	# Replace both recovery snapshots before the fade. The vault survives.
	if journey.save():
		journey.save()
	await get_tree().create_timer(1.3).timeout
	while busy:
		await get_tree().process_frame
	respawn = false
	_enter(journey)
