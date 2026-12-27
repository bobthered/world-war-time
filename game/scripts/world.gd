extends "res://scripts/stage.gd"

const Cache := preload("res://scripts/world_cache.gd")
const Discovery := preload("res://scripts/quadrant_discovery.gd")
const Chunk := preload("res://scripts/world_chunk.gd")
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

@onready var player: CharacterBody3D = $Player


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
	origin = _key(Vector3.ZERO, spawn) * SIZE
	player.position = _local(spawn)
	player.visible = false
	player.controls_enabled = false
	player.moved.connect(_moved)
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
	var failure := await cache.acquire(requested)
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
	chunk.build(key, cache.recipes[point], paint, ground, grass, cache.marker)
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
			_status()
	super(delta)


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


func _status() -> void:
	visible = started
	player.visible = started
	player.controls_enabled = started and not $Interface/Backdrop.visible
	var label := "Sector  %d, %d" % [sector.x, sector.y]
	if busy:
		label += "     •     Fetching nearby sectors…"
	elif not problem.is_empty():
		label += "     •     R   Retry\n" + problem
	elif not started:
		label = "Preparing terrain…"
	if blocked and not busy:
		label = "Unexplored ground     •     R   Retry"
	$Interface/Status.text = label


func _toggle_diagnostics() -> void:
	super()
	_status()


func _unhandled_key_input(event: InputEvent) -> void:
	super(event)
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_R and not busy:
		blocked = false
		_refresh()
