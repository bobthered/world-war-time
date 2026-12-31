## Exercise the world and title scenes against a fresh disposable demo only.
extends SceneTree

const World := preload("res://scripts/world.gd")
const Cache := preload("res://scripts/world_cache.gd")
const Terrain := preload("res://scripts/terrain.gd")
const DEMO := "http://127.0.0.1:43128"
const EAST_STRIP := [Vector2i(2, -1), Vector2i(2, 0), Vector2i(2, 1)]

var directory := "user://tests/%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var game: World
var requests := []
var downloads := []
var api: Node


class Disconnected extends Node:
	var calls := 0
	var changed_world := false

	func get_base_url() -> String:
		return DEMO

	func unavailable() -> Dictionary:
		calls += 1
		return {"ok": false, "error": {"message": "Offline"}}

	func get_world() -> Dictionary:
		if changed_world:
			return {"ok": true, "data": {"worldId": "another-world"}}
		return unavailable()

	func acquire_quadrants(_points: Array, _level := 1, _world_id := "") -> Dictionary:
		return unavailable()

	func get_asset_bytes(_path: String, _size: int) -> PackedByteArray:
		unavailable()
		return PackedByteArray()


func _initialize() -> void:
	_run.call_deferred()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)


func _open(transport: Node, spawn: Vector2i) -> bool:
	if game:
		game.queue_free()
		await process_frame
	game = load("res://scenes/world.tscn").instantiate()
	game.spawn = spawn
	game.saves_enabled = false
	game.cache = Cache.new(transport, directory)
	game.cache.requesting.connect(func(points): requests.append(points))
	game.cache.downloading.connect(func(id): downloads.append(id))
	root.add_child(game)
	for frame in 900:
		await process_frame
		if not game.busy and game.pending.is_empty():
			return game.started
	return false


func _walk(east: bool) -> bool:
	var start := game.sector
	var horizontal := "move_right" if east else "move_left"
	var vertical := "move_down" if east else "move_up"
	var camera: Camera3D = game.camera
	var marker := game.origin + Vector2i(16, 16)
	var last := camera.unproject_position(game._local(marker))
	Input.action_press(horizontal)
	Input.action_press(vertical)
	for frame in 240:
		await process_frame
		var now := camera.unproject_position(game._local(marker))
		var step := now - last
		if step.distance_to(step.round()) > 0.002 or step.length() > 12:
			_fail("Camera jumped during streaming: %s" % step)
			return false
		last = now
		if game.sector != start or game.blocked:
			break
	Input.action_release(horizontal)
	Input.action_release(vertical)
	for frame in 900:
		await process_frame
		if not game.busy and game.pending.is_empty():
			return game.sector != start
	return false


# Check acquired recipes and instantiated solids, not just synthetic curve data.
func _south_route() -> bool:
	var recipes := game.cache.recipes
	if World.Discovery.hub(recipes[Vector2i.UP]).length()<56:
		return false
	var crossings := 0
	for row in range(12,-1,-1):
		var tile := World.Chunk.new()
		tile.prepare(Vector2i(12,row),recipes[Vector2i.ZERO],game.paint,game.ground,
			game.cache.content,{},recipes,{})
		tile._outcrops()
		for body in tile.get_children():
			if body is StaticBody3D and body.collision_layer & game.player.collision_mask:
				var shape := body.get_child(0) as CollisionShape3D
				if shape.shape is CylinderShape3D and not shape.disabled \
						and absf(tile.base.x+body.position.x)<shape.shape.radius:
					crossings += 1
					break
		tile.free()
	return crossings>=2


func _run() -> void:
	api = root.get_node("WorldApi")
	if api.get_base_url() != DEMO:
		return _fail("Use the temporary demo and explicitly set WWT_API_BASE_URL to " + DEMO)
	var before: Dictionary = await api.get_world_stats()
	if not before.ok or before.data.recipes != 0:
		return _fail("This test requires a fresh empty demo. No coordinates requested.")
	# At northing 400 the first Voronoi edge is at x=886, across the
	# storage seam. Both sides lie in the same 32 m render chunk.
	var start := Vector2i(882,400)
	if not await _open(api, start):
		return _fail("Starting acquisition failed: " + game.problem)
	var initial: Dictionary = await api.get_world_stats()
	if not initial.ok or initial.data.recipes != 9 or requests.size() != 1 or requests[0].size() != 9:
		return _fail("Expected exactly nine starting recipes")
	if not _south_route():
		return _fail("Expected solid barriers due south of spawn and an off-center southern shrine")
	print("PASS: starting road has solid crossings and southern shrine is displaced")
	var chart := game.journey.chart
	if game.sound.current != ("battle" if game.battle_hold > 0 else "field"):
		return _fail("Incorrect music away from town " + game.sound.current)
	if chart.sectors.keys() != [Vector2i.ZERO] or chart.revealed(Vector2i(889,401)):
		return _fail("Prefetched eastern sector leaked onto the map")
	if chart.tiles.has(Vector2i(12, 12)) or not chart.tiles.has(Vector2i(27, 12)):
		return _fail("The map must show only explored ground within the sector")
	var recipes := game.cache.recipes.duplicate(true)
	var world_id := game.cache.world_id
	var first := game.chunks[Vector2i(27, 12)] as Node3D
	var layout := _layout(first)
	var expected := ["prototype-landmark", "biomes", "bank", "enemies","regions"]
	for recipe in recipes.values():
		if recipe.difficulty.level != (1 if recipe.coordinate.x == 0 and recipe.coordinate.y == 0 else 3) or recipe.contentVersion != "frontier-v6":
			return _fail("Unexpected initial difficulty or content")
		if recipe.terrain.has("mix") or recipe.terrain.has("regions"):
			return _fail("Multiple sources of habitat")
		if recipe.assets.any(func(a):return a.id == "sun-dais") and not expected.has("sun-dais"):
			expected.append("sun-dais")
		for ref in recipe.assets:
			if (ref.id=="bestiary" or ref.id.begins_with("fauna-")) and ref.id!="fauna-forest" and not expected.has(ref.id):
				expected.append(ref.id)
	expected.sort()
	downloads.sort()
	if downloads != expected or not game.cache.content.bank is Mesh:
		return _fail("Did not download exactly the required content once " + str(downloads))
	var before_gate := game.player.position
	game.player.position.x += 9.
	game._moved(before_gate)
	if game.player.position!=before_gate or not game.veil or game.veil.level!=3 or chart.revealed(Vector2i(889,401)) or requests.size()!=1:
		return _fail("Time Veil admitted an underlevel roll, revealed land or requested recipes")
	if game.veil.points.size()<2:
		return _fail("Time Veil missing from the loaded border")
	for p: Vector3 in game.veil.points:
		var h := game.height_at(p)
		if not is_nan(h) and not is_equal_approx(h,p.y):
			return _fail("Time Veil detached from the ground")
	var drawn := game.veil
	game._find_veil()
	if not is_same(game.veil,drawn):
		return _fail("Stationary border rebuilt geometry")
	game.journey.level = 2
	game._find_veil()
	if not game.veil:
		return _fail("Level 2 bypassed danger 3")
	game.journey.level = 3
	game._find_veil()
	if game.veil:
		return _fail("Stale Time Veil after leveling")
	game.journey.level = 1
	game._find_veil()
	print("PASS: level 1 blocked at the level 3 Time Veil")
	if "--veil-preview" in OS.get_cmdline_user_args():
		game.hud.remaining = 0.
		for frame in 45:
			await RenderingServer.frame_post_draw
		quit(root.get_texture().get_image().save_png("res://.godot/time-veil.png"))
		return
	game.journey.level = 18
	if not await _walk(true) or game.sector != Vector2i.RIGHT:
		return _fail("Eastward discovery failed at %s in %s" % [game.player.position,game.origin])
	if chart.sectors.size() != 2 or not chart.revealed(Vector2i(889,401)):
		return _fail("Crossing the boundary did not chart the new sector")
	recipes.merge(game.cache.recipes)
	for point in EAST_STRIP:
		if recipes[point].difficulty != {"level":20.0,"policy":"discoverer-v4"}:
			return _fail("New neighbors must use the discovering player's level")
	var probe: Dictionary = recipes[EAST_STRIP[0]].duplicate(true)
	probe.difficulty.level = 12.0
	if not Cache._content_valid(probe):
		return _fail("Rejected level 10 discovery at danger 12")
	probe.difficulty.level = 2.0
	if Cache._content_valid(probe):
		return _fail("Accepted below-minimum flat danger")
	probe.difficulty.policy = "discoverer-v3"
	probe.difficulty.level = 7.0
	if not Cache._content_valid(probe):
		return _fail("Rejected level 6 discovery at danger 7")
	probe.difficulty.level = 12.0
	if Cache._content_valid(probe):
		return _fail("Accepted impossible 10% danger")
	probe.difficulty.policy = "discoverer-v2"
	if not Cache._content_valid(probe):
		return _fail("Rejected existing 50% danger")
	print("PASS: origin 1, neighbors 3, level 18 strip 20 and legacy danger")
	var east: Dictionary = await api.get_world_stats()
	if not east.ok or east.data.recipes != 12 or east.data.areaKm2 != 7.68 \
			or requests.size() != 2 or requests[1] != EAST_STRIP or game.chunks.size() != 25:
		return _fail("Expected exactly three new sectors and a bounded chunk window")
	print("Crossed east, requested ", requests[1], " for ", east.data.areaKm2, " km²")
	if not await _walk(false) or game.sector != Vector2i.ZERO:
		return _fail("Return trip failed")
	if chart.sectors.size() != 2 or not chart.revealed(Vector2i(889,401)):
		return _fail("Backtracking lost a previously visited sector")
	var after: Dictionary = await api.get_world_stats()
	if requests.size() != 2 or recipes.size() != 12 or not after.ok or after.data != east.data:
		return _fail("Backtracking should reuse the acquired recipes")
	for point in recipes:
		var stored: Dictionary = await api.get_quadrant(point)
		if not stored.ok or stored.data != recipes[point]:
			return _fail("Stored recipe changed at " + str(point))
	var result: Dictionary = await api.get_world_diagnostics(Vector2i.ZERO, 2)
	if not result.ok:
		return _fail(str(result.error))
	var report: Dictionary = result.data
	if report.worldId != world_id or report.status != "passed" or report.generated != 12 \
			or report.edges != 17 or report.corners != 12 or report.samples != 301:
		return _fail("Unexpected seam report: " + str(report))
	if not _seams_match(recipes):
		return _fail("Client terrain seam mismatch")
	if not _regions(recipes):
		return _fail("Irregular region or wildlife mismatch")

	var offline := Disconnected.new()
	root.add_child(offline)
	if not await _open(offline, start) or _layout(game.chunks[Vector2i(27, 12)]) != layout:
		return _fail("Cached layout did not survive a reload")
	game.journey.experience({},World.Journey.Progression.quest(1)*3)
	if game.journey.level!=3 or not await _walk(true) or offline.calls != 0:
		return _fail("Cached crossing should require no network calls")
	if not await _open(offline, Vector2i(2000, 394)):
		return _fail("Failed to open level 20 sector offline")
	var high := false
	for enemy in get_nodes_in_group("enemies"):
		if game.is_ancestor_of(enemy) and enemy.habitat != "" and enemy.habitat == game.habitat_at(enemy.global_position):
			high = enemy.level == 20 and enemy.max_hp > 160 and enemy.attack >= 84
			if high:
				break
	if not high or game.journey.level != 1:
		return _fail("Offline visitor rescaled a high-level encounter")
	var old := recipes[Vector2i.ZERO].duplicate(true) as Dictionary
	for lot in old.features:
		if lot.key=="house-1":
			lot.x = 394.
			lot.y = 412.
		if lot.key=="house-2":
			lot.x = 386.
			lot.y = 419.
	old.traversal.policy = "mountain-passes-v1"
	if not Cache._content_valid(old):
		return _fail("Legacy town or mountain routes rejected")
	old.difficulty.policy = "discoverer-v1"
	old.traversal = {"policy":"open-ground-v1","obstacles":[]}
	old.difficulty.level = 100000.0
	if not Cache._content_valid(old):
		return _fail("Rejected high-level sector")
	old.difficulty.level = 1000001.0
	if Cache._content_valid(old):
		return _fail("Accepted excessive difficulty")
	old.difficulty.level = 13.0
	old.features[0].x = 400.0
	if Cache._content_valid(old):
		return _fail("Unsupported house placement accepted")
	print("PASS: offline level 1 visitor faces the original level 20 wildlife")
	if not await _open(offline, Vector2i(2399, 400)) or await _walk(true) or not game.blocked:
		return _fail("Missing terrain should stop the player")
	if not game.player.controls_enabled or game.sector != Vector2i(2, 0):
		return _fail("Unavailable neighbors must leave existing terrain playable")
	if game.journey.chart.sectors.keys() != [Vector2i(2, 0)] or game.journey.chart.tiles.has(Vector2i(75, 12)):
		return _fail("Offline boundary revealed unavailable ground")
	offline.changed_world = true
	game._refresh()
	if not game.problem.contains("world changed") or requests.size() != 2:
		return _fail("A new server identity must stop further acquisition")
	offline.changed_world = false
	if not await _open(offline, Vector2i(-400, -400)):
		return _fail("Could not load negative coordinates for map check")
	var restored := World.Journey.Cartography.new()
	restored.restore(game.journey.chart.snapshot())
	if restored.sectors.keys() != [Vector2i(-1, -1)] or not restored.tiles.has(Vector2i(-13, -13)):
		return _fail("Negative map coordinates did not round-trip")
	print("PASS: map reveals only visited ground, including offline and negative coordinates")
	# Simulate damaged bytes only in this run's private cache.
	var path := game.cache.asset_path("bank")
	var damaged := FileAccess.get_file_as_bytes(path)
	damaged[20] ^= 1
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(damaged)
	file.close()
	if await _open(offline, Vector2i(400, 394)) or game.cache.ready_at(Vector2i.ZERO) \
			or game.player.controls_enabled:
		return _fail("Unverified asset accepted")
	game.cache.api = api
	downloads.clear()
	game._refresh()
	for frame in 600:
		await process_frame
		if game.started:
			break
	if not game.started or requests.size() != 2 or downloads != ["bank"]:
		return _fail("Asset retry should restore play without requesting recipes")
	for tier in range(1, 5):
		await game.cache.fetch_boss(tier)
		while game.cache.fetching.has(tier):
			await process_frame
		if game.cache.boss(tier).is_empty():
			return _fail("Boss definition missing at tier " + str(tier))
	print("PASS: two POSTs, 12 original recipes, 301 boundary samples, offline replay and asset repair")
	# Cache the two new journeys before the offline playthrough.
	var route_cache := Cache.new(api,directory)
	for destination in [Vector2i(3,0),Vector2i(3,2),Vector2i(3,4)]:
		route_cache.load_local(destination)
		var error := await route_cache.acquire(destination,1)
		if error:
			return _fail("Could not cache the warden route. "+error)
	game.cache.api = offline
	var gameplay := preload("res://tests/gameplay.gd").new()
	if not await gameplay.run(game):
		return _fail("Gameplay checks failed")
	if not await gameplay.wardens():
		return _fail("Boss encounter checks failed")
	if not await _launch(gameplay.game):
		return _fail("Title navigation failed")
	if not await _fresh_slot(gameplay):
		return _fail("New game or riddle failed")
	print("PASS: two timelines, chopping, combat, leveling, crafting, respawn and backup recovery")
	quit(0)


func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _launch(scene: World) -> bool:
	var source := scene.cache
	scene.queue_free()
	await process_frame
	var title = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	title.cache = source
	title.settings_file = directory + "/display.cfg"
	root.add_child(title)
	current_scene = title
	if title.screen != "splash" or title.last_slot != 2:
		return false
	_key(KEY_SPACE)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	if title.screen != "settings" or title.motion or not FileAccess.file_exists(title.settings_file):
		return false
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	if title.audio.enabled:
		return false
	_key(KEY_ESCAPE)
	_key(KEY_UP)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	if title.screen != "overwrite" or title.cursor != 0:
		return false
	_key(KEY_ESCAPE)
	if title.screen != "new":
		return false
	_key(KEY_ESCAPE)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	await scene_changed
	var resumed := current_scene as World
	for i in 150:
		await process_frame
		if resumed and resumed.started:
			print("PASS: splash, settings, overwrite protection, continue from title")
			return resumed.journey.slot == 2 and resumed.journey.story.tier == 2
	return false


func _fresh_slot(gameplay) -> bool:
	# Share only immutable files with a new save directory.
	var source: Cache = current_scene.cache
	var fresh := Cache.new(source.api,directory + "-new")
	fresh.world_id = source.world_id
	if not fresh._write(fresh.root + "/identity",fresh.world_id.to_utf8_buffer()):
		return false
	for path in DirAccess.get_files_at(source._folder()):
		if not fresh._write(fresh._folder() + path,FileAccess.get_file_as_bytes(source._folder() + path)):
			return false
	var title = load("res://scenes/title.tscn").instantiate()
	title.cache = fresh
	title.settings_file = directory + "/display.cfg"
	change_scene_to_node(title)
	await scene_changed
	if title.last_slot or title.motion or title.audio.enabled:
		return false
	_key(KEY_SPACE)
	_key(KEY_ENTER)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	await scene_changed
	gameplay.game = current_scene as World
	var opening = gameplay.game.prologue
	if not opening or opening.card != 0 or opening.motion or gameplay.game.started:
		return false
	_key(KEY_ENTER)
	_key(KEY_LEFT)
	if opening.card != 0:
		return false
	for i in 4:
		if opening.card != i:
			return false
		_key(KEY_SPACE)
	if gameplay.game.prologue:
		return false
	if not await gameplay._loaded() or gameplay.game.journey.slot != 3:
		return false
	print("PASS: new game in slot 3 and saved menu settings")
	if not await gameplay.riddle():
		return false
	# Slot 3 now has post-death gear in its vault. Replace it with a clean
	# timeline through the real title menu, sharing the same offline cache.
	var cache: Cache = gameplay.game.cache
	var prior: int = gameplay.game.journey.revision
	current_scene = gameplay.game
	var menu = load("res://scenes/title.tscn").instantiate()
	menu.cache = cache
	menu.settings_file = directory + "/display.cfg"
	change_scene_to_node(menu)
	await scene_changed
	menu.tap(Vector2(120,220))
	menu.tap(Vector2(120,220))
	menu.tap(Vector2(228,275))
	if menu.screen != "overwrite" or menu.selected_slot != 3:
		return false
	menu.tap(Vector2(252,351))
	await scene_changed
	var replacement := current_scene as World
	if not replacement or not replacement.prologue or replacement.started:
		return false
	var disk := World.Journey.new()
	if not disk.open(replacement._folder(),3) or disk.inventory.vault.count(null) != 94:
		return false
	_key(KEY_ESCAPE)
	gameplay.game = replacement
	if not await gameplay._loaded():
		return false
	var data := replacement.journey
	if data.revision < prior+2 or data.slot != 3 or data.weapon != -1 or data.inventory.pack.count(null)!=64 or data.inventory.vault.count(null) != 96:
		return false
	if replacement.sector != Vector2i.ZERO or replacement.player.position.distance_to(replacement._local(replacement.spawn)) > 10:
		return false
	print("PASS: overwrite held during intro, both snapshots reset at the shrine with a clean vault")
	return true


func _layout(chunk: Node3D) -> Array:
	var result := []
	for child in chunk.get_children():
		if child is World.Beetle:
			# Live patrols can move between the last mesh load and this check.
			result.append([child.id, child.home, child.species, child.habitat])
			continue
		result.append(child.transform)
		if child is MeshInstance3D:
			result.append(child.mesh.get_aabb())
	return result


func _regions(recipes: Dictionary) -> bool:
	var shapes := {}
	for x in range(-4,5):
		for y in range(-4,5):
			var point := Vector2i(x,y)
			var poly := World.Discovery.polygon(point)
			shapes[poly.size()] = true
			for i in poly.size():
				var edge := poly[i].lerp(poly[(i+1)%poly.size()],0.5)
				var center := Vector2(World.Discovery.site(point))
				for inside in [false,true]:
					var sample := edge.lerp(center,0.01 if inside else -0.01)
					if (World.Discovery.region(Vector3(sample.x,0,-sample.y),point*800) == point) != inside:
						return false
	if shapes.size() < 3:
		return false
	# Measure the route in the player's screenshot, including both diagonals.
	var simulated := {}
	var counts := {}
	var markers := [Vector2i(400,400),Vector2i(1200,400),Vector2i(1200,-400),Vector2i(400,400)]
	var field := Terrain.Regions.new()
	var unique_colors := {}
	for color in field.colors:
		unique_colors[color.to_html(false)] = true
	if unique_colors.size()!=64:
		return false
	for point in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.UP,Vector2i(1,-1)]:
		var r: Dictionary = recipes[point].duplicate(true)
		r.terrain.biome = 1.25 if point != Vector2i.ZERO else 0.0
		simulated[point] = r
		counts[point] = {}
	field.prepare(Vector2i.ZERO,simulated[Vector2i.ZERO],simulated)
	for i in range(1,markers.size()):
		for step in 801:
			var pos := Vector2(markers[i-1]).lerp(Vector2(markers[i]),step/800.0)
			var owner := World.Discovery.region(Vector3(pos.x,0,-pos.y),Vector2i.ZERO)
			var code := field.code_at(pos)
			counts[owner][code] = true
			if counts[owner].size()>2 or field.habitat(pos) not in (["forest","meadow"] if owner==Vector2i.ZERO else Terrain.Regions.families(simulated[owner].terrain.biome)):
				return false
	for number in [.75,.25]:
		var cell := Terrain.Regions.layout(Vector2i.RIGHT,number)
		var poly := World.Discovery.polygon(Vector2i.RIGHT)
		for i in poly.size():
			var edge := (poly[i]+poly[i-1])*.5
			for depth: float in [0.,.125,.25,.5,1.]:
				var actual := Terrain.Regions.blend(cell,edge.lerp(cell.center,depth))
				var expected := minf(depth*4.,1.)
				if absf(actual-(expected if number==.75 else 1.-expected))>.001:
					return false
	# Sample the actual adjacent recipes on all cardinal borders, including
	# natural spawns. A pure meadow must stay meadow up to the boundary.
	var owner := Vector2i(4,4)
	var neighborhood := {}
	for offset in World.Discovery.missing(owner,{}):
		var r := {"coordinate":{"x":offset.x,"y":offset.y},"terrain":{"biome":.75 if offset==owner else 0.}}
		neighborhood[offset] = r
	var woods := Terrain.Regions.layout(owner,.75)
	for dir in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
		var other: Vector2i = owner+dir
		var center: Vector2 = woods.center
		var seam := center.lerp(Vector2(World.Discovery.site(other)+dir*800),.5)
		var sample := Terrain.Regions.new()
		sample.prepare(owner*800+Vector2i(seam.floor()),neighborhood[owner],neighborhood)
		var local := seam-seam.floor()
		var core := local+(center-seam)*.25
		if sample.growth(local)!=0 or sample.growth(core)!=1 or sample.habitat(local)!="meadow" or sample.habitat(core)!="forest":
			return false
	var meadow: Dictionary = simulated[Vector2i.RIGHT]
	for degrees in [-4,-1,0,1,32]:
		meadow.terrain.hueShift = degrees
		if absi(Terrain.Regions.display_hue(meadow))<16:
			return false
	var chart := World.Journey.Cartography.new()
	var cells := PackedByteArray()
	cells.resize(256)
	cells[0] = chart.LAND + 57
	cells[1] = chart.LAND + 35
	cells[2] = chart.WATER
	cells[3] = chart.SHRINE
	chart.restore({"12,12":Marshalls.raw_to_base64(cells),"8,12":Marshalls.raw_to_base64(cells)})
	chart.recolor(game.cache)
	var saved: PackedByteArray = chart.tiles[Vector2i(12,12)]
	if chart.tiles[Vector2i(8,12)][0]!=chart.LAND+8 or chart.tiles[Vector2i(8,12)].count(0)!=252:
		return false
	if saved[0]!=chart.LAND or saved[1]!=chart.LAND or saved[2]!=chart.WATER or saved[3]!=chart.SHRINE or saved.count(0)!=252:
		return false
	var wild := recipes[Vector2i.RIGHT].duplicate(true) as Dictionary
	wild.features = []
	wild.quests = []
	wild.npcs = ["scout"]
	wild.assets = wild.assets.filter(func(a):return a.id not in ["bank","sun-dais"])
	if not Cache._content_valid(wild) or not Cache.Content.valid_recipe(wild):
		return false
	var block := World.Chunk.new()
	block.build(Vector2i(37,12),wild,game.paint,game.ground,game.grass,game.cache.content,{})
	var clear := not block.town and block.houses.is_empty() and not block.gate
	for obj in block.get_children():
		if obj.has_meta("action") and obj.get_meta("action") in ["Open vault","Inspect arch"]:
			clear = false
	block.free()
	wild.coordinate = {"x":0.0,"y":0.0}
	for foe in get_nodes_in_group("enemies"):
		if game.is_ancestor_of(foe) and not foe.tough and foe.habitat != game.habitat_at(foe.global_position):
			return false
	if not clear or Cache._content_valid(wild):
		return false
	print("PASS: 81 Voronoi cells, shared edges, 64 colors, four-sided 75/25 and 25/75 fades and explored map recoloring")
	return true


func _seams_match(recipes: Dictionary) -> bool:
	var fen := Terrain.sample_field({"radius": 1000, "sites": [
		{"x": 0, "y": 0, "biome": "fen", "elevation": 5},
		{"x": 0, "y": 0, "biome": "forest", "elevation": 3}
	]}, 0, 0)
	if not is_equal_approx(Terrain.fen_weight(fen), 0.5) or fen.w != 4:
		return false
	for bend in [-8, 0, 8]:
		var block := World.Chunk.new()
		block.bend = bend
		for seam in [Vector2(-400, 0), Vector2(400, 0), Vector2(0, -400), Vector2(0, 400)]:
			if block._path(seam) > 0.0001:
				block.free()
				return false
		block.free()
	var sample := Terrain.sample_field({"radius": 1000, "sites": [
		{"x": 0, "y": 0, "biome": "meadow", "elevation": 2},
		{"x": 600, "y": 0, "biome": "forest", "elevation": 6}
	]}, 0, 0)
	if not sample.is_equal_approx(Vector4(0.85633143, 0.14366857, 0, 2.57467429)):
		return false
	for point: Vector2i in recipes:
		for direction in [Vector2i.RIGHT, Vector2i.DOWN]:
			var neighbor: Vector2i = point + direction
			if not recipes.has(neighbor):
				continue
			var left := Terrain.Regions.new()
			var right := Terrain.Regions.new()
			left.prepare(point*800,recipes[point],recipes)
			right.prepare(neighbor*800,recipes[neighbor],recipes)
			for i in range(0, 801, 4):
				var p := neighbor * 800 + Vector2i(direction.y, direction.x) * i
				var a := Terrain.sample_field(recipes[point].terrain, p.x, p.y)
				var b := Terrain.sample_field(recipes[neighbor].terrain, p.x, p.y)
				left.append(p.x,p.y)
				right.append(p.x,p.y)
				if left.tones[-1] != right.tones[-1] or left.effects[-1] != right.effects[-1] or left.codes[-1] != right.codes[-1]:
					push_error("Landscape seam mismatch at " + str(p))
					return false
				if a != b or Terrain.local_cover(a,p.x,p.y) != Terrain.local_cover(b,p.x,p.y):
					return false
	return true
