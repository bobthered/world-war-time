extends RefCounted
## Each explored 32 m chunk stores 16×16 terrain samples. Empty cells stay
## unknown. The journal can display distant places without reopening recipes.
const Chunk := preload("res://scripts/world_chunk.gd")
const Discovery := preload("res://scripts/quadrant_discovery.gd")
const SIZE := Chunk.Terrain.SIZE
const STEP := 2
const SIDE := SIZE / STEP
const ENCODED_SIZE := ((SIDE * SIDE + 2) / 3) * 4
const RADIUS := 26
enum { UNKNOWN, MEADOW, FOREST, HEATH, WATER, TRAIL, HOUSE, SHRINE, ARCH, FEN }
const LAND := 10 # 10–73 encode the eight families and their eight palettes.
const RIDGE := LAND + 64
var tiles := {}
var sectors := {}
var hues := {}
var layouts := {}
var last_cell: Vector2i
var last_region: Vector2i
var has_position := false
var encoded := {}


static func _name(key: Vector2i) -> String:
	return "%d,%d" % [key.x, key.y]


static func _point(key: String) -> Vector2i:
	var parts := key.split(",")
	return Vector2i(parts[0].to_int(), parts[1].to_int())


static func valid(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for name in data:
		if not name is String or name.count(",") != 1 or _name(_point(name)) != name:
			return false
		if not data[name] is String or data[name].length() != ENCODED_SIZE:
			return false
		var cells := Marshalls.base64_to_raw(data[name])
		if cells.size() != SIDE * SIDE:
			return false
		for cell in cells:
			if cell > RIDGE:
				return false
	return true


func restore(data: Dictionary) -> void:
	tiles.clear()
	sectors.clear()
	hues.clear()
	layouts.clear()
	has_position = false
	encoded = data.duplicate()
	for name in data:
		var key := _point(name)
		tiles[key] = Marshalls.base64_to_raw(data[name])
		var cells: PackedByteArray = tiles[key]
		# Interior tiles overwhelmingly belong to one region. Only inspect
		# individual explored pixels if a Voronoi edge intersects the tile.
		var first := Discovery.region(Vector3.ZERO,key*SIZE)
		if [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE].all(func(dir):return Discovery.region(Vector3.ZERO,(key+dir)*SIZE)==first):
			sectors[first] = true
			continue
		for i in cells.size():
			if cells[i] != UNKNOWN:
				var p := Vector2i(i % SIDE, i / SIDE) * STEP + Vector2i.ONE
				sectors[Discovery.region(Vector3.ZERO,key*SIZE+p)] = true


# Recover tints from the local immutable recipes, including distant regions.
# No network calls or new chart samples are needed to reopen an old map.
func load_hues(cache) -> void:
	for owner in sectors:
		if hues.has(owner): continue
		var recipe: Variant = cache.recipes.get(owner)
		if not recipe:
			var path: String = cache.recipe_path(owner)
			if not FileAccess.file_exists(path): continue
			recipe = JSON.parse_string(FileAccess.get_file_as_string(path))
			if not cache._valid(recipe,owner): continue
		hues[owner] = Chunk.Terrain.Regions.display_hue(recipe)
		layouts[owner] = Chunk.Terrain.Regions.layout(owner,Chunk.Terrain.Regions.value(recipe))


# Repaint only explored land from older saves. Do not reveal cells, move
# landmarks or fetch anything. A missing local recipe leaves its pixels alone.
func recolor(cache) -> void:
	var palettes := {}
	for owner in sectors:
		var path: String = cache.recipe_path(owner)
		if not FileAccess.file_exists(path):
			continue
		var recipe: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if cache._valid(recipe,owner):
			palettes[owner] = Chunk.Terrain.Regions.layout(owner,Chunk.Terrain.Regions.value(recipe))
	for key: Vector2i in tiles:
		var cells: PackedByteArray = tiles[key]
		var first := Discovery.region(Vector3.ZERO,key*SIZE)
		var single := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE].all(func(dir):return Discovery.region(Vector3.ZERO,(key+dir)*SIZE)==first)
		for i in cells.size():
			if cells[i] == RIDGE or cells[i] < LAND and cells[i] not in [MEADOW,FOREST,HEATH,FEN]:
				continue
			var pos := key*SIZE+Vector2i(i%SIDE,i/SIDE)*STEP+Vector2i.ONE
			var owner := first if single else Discovery.region(Vector3.ZERO,pos)
			if palettes.has(owner):
				cells[i] = LAND + Chunk.Terrain.Regions.classify(palettes[owner],Vector2(pos-owner*800))
		encoded.erase(_name(key))


func snapshot() -> Dictionary:
	for key in tiles:
		var name := _name(key)
		if not encoded.has(name):
			encoded[name] = Marshalls.raw_to_base64(tiles[key])
	return encoded


func revealed(metres: Vector2i) -> bool:
	var local := Vector2i(posmod(metres.x, SIZE), posmod(metres.y, SIZE))
	var key := (metres - local) / SIZE
	return tiles.has(key) and tiles[key][local.y / STEP * SIDE + local.x / STEP] != UNKNOWN


static func _sample(chunk: Chunk, local: Vector2) -> int:
	var p := chunk.base + local
	if p == chunk.hub+Vector2(1, 1):
		return SHRINE
	if chunk.gate and p == (chunk.ruin / 2).floor() * 2 + Vector2.ONE:
		return ARCH
	for house: Vector2 in chunk.houses:
		var offset := (p - house).abs()
		if offset.x <= 3 and offset.y <= 2:
			return HOUSE
	if chunk.passes.obstructed(p):
		return RIDGE
	if chunk.on_bridge(p):
		return TRAIL
	if chunk.water(p):
		return WATER
	if chunk._path(p) < 1.85 or p.distance_to(chunk.hub) < 5.6:
		return TRAIL
	if chunk.lane(p):
		return TRAIL
	return LAND + chunk.field.regions.code_at(local)


func explore(origin: Vector2i, position: Vector3, sector: Vector2i, chunks: Dictionary) -> bool:
	# Keep global coordinates integral even far from the starting sector.
	var center := Vector2i(floori(position.x / STEP), floori(-position.z / STEP))
	var cell := origin / STEP + center
	if has_position and last_cell == cell and sectors.has(sector) and last_region == sector:
		return false
	last_region = sector
	has_position = true
	last_cell = cell
	var first := not sectors.has(sector)
	sectors[sector] = true
	var anchor := origin / SIZE
	for y in range(-1, 2):
		for x in range(-1, 2):
			var key := anchor + Vector2i(x, y)
			if not chunks.has(key):
				continue
			var chunk: Chunk = chunks[key]
			var cells: PackedByteArray = tiles.get(key, PackedByteArray())
			if cells.is_empty():
				cells.resize(SIDE * SIDE)
			if chunk.map_samples.is_empty():
				chunk.map_samples.resize(SIDE*SIDE)
			var focus := center - Vector2i(x, y) * SIDE
			var changed := false
			for j in SIDE:
				for i in SIDE:
					var index := j * SIDE + i
					var delta := Vector2i(i, j) - focus
					if delta.length_squared() > (RADIUS / STEP) ** 2:
						continue
					var sample := Vector2i(i,j) * STEP + Vector2i.ONE
					if cells[index] == UNKNOWN:
						if not chunk.map_owners.has(index):
							chunk.map_owners[index] = Discovery.region(Vector3.ZERO,key*SIZE+sample)
						if chunk.map_owners[index] != sector:
							continue
					var code := chunk.map_samples[index]
					if code==UNKNOWN:
						code = _sample(chunk,Vector2(sample))
						chunk.map_samples[index] = code
					if cells[index] == code:
						continue
					cells[index] = code
					changed = true
			if changed:
				tiles[key] = cells
				encoded.erase(_name(key))
	return first
