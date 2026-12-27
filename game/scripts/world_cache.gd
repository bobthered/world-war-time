extends RefCounted
## Immutable v1 content only. Player state belongs outside this directory.
signal requesting(points: Array[Vector2i])

const Discovery := preload("res://scripts/quadrant_discovery.gd")
# Only this reviewed revision is supported by the v1 landmark renderer.
const MARKER := "115e34bb68193da3af00eb38a1df6f7176fa663a11d269200292208d3e298ba5"
const MARKER_PATH := "/api/assets/prototype-landmark/1"
const MARKER_BYTES := 220

var root: String
var world_id := ""
var recipes := {}
var marker: ImageTexture
var error := ""
var api: Node


func _init(transport: Node, directory := "user://worlds") -> void:
	api = transport
	root = directory.path_join(str(api.get_base_url()).sha256_text())
	if FileAccess.file_exists(root + "/identity"):
		world_id = FileAccess.get_file_as_string(root + "/identity").strip_edges()
		if not _valid_id(world_id):
			error = "Invalid local world identity."


static func _valid_id(value: String) -> bool:
	return value.length() == 36 and value.replace("-", "").length() == 32 \
		and value.replace("-", "").is_valid_hex_number(false)


func _folder() -> String:
	return root + "/" + world_id + "/v1/"


func recipe_path(point: Vector2i) -> String:
	return _folder() + "%d_%d.json" % [point.x, point.y]


func marker_path() -> String:
	return _folder() + MARKER + ".svg"


func _write(path: String, bytes: PackedByteArray) -> bool:
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
		return false
	var temp := path + ".part"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(bytes)
	file.close()
	if FileAccess.get_file_as_bytes(temp) != bytes:
		return false
	return DirAccess.rename_absolute(temp, path) == OK


static func _marker_ref(ref: Variant) -> bool:
	return ref is Dictionary and ref.get("id") == "prototype-landmark" \
		and ref.get("revision") == 1 and ref.get("sha256") == MARKER


func _valid(recipe: Variant, point: Vector2i) -> bool:
	if not recipe is Dictionary or recipe.get("worldId") != world_id \
			or recipe.get("id") != "%s:%d,%d" % [world_id, point.x, point.y] \
			or recipe.get("schemaVersion") != 1 or not _content_valid(recipe) \
			or recipe.get("generator") != "discovery-sites-v1" or not recipe.get("seed") is String \
			or not _valid_id(recipe.seed):
		return false
	var coord: Variant = recipe.get("coordinate")
	var size: Variant = recipe.get("dimensions")
	var terrain: Variant = recipe.get("terrain")
	if not coord is Dictionary or coord.get("x") != point.x or coord.get("y") != point.y \
			or not size is Dictionary or size.get("width") != Discovery.METRES \
			or size.get("height") != Discovery.METRES or size.get("unit") != "meter" \
			or not terrain is Dictionary or terrain.get("algorithm") != "compact-kernel-v1" \
			or terrain.get("radius") != 1000 or not terrain.get("sites") is Array \
			or terrain.sites.size() != 64:
		return false
	var cells := {}
	for site in terrain.sites:
		if not site is Dictionary or not site.get("x") is float or not site.get("y") is float \
				or not site.get("elevation") is float or site.elevation < 0 or site.elevation > 8 \
				or not site.get("biome") in ["meadow", "forest", "heath", "fen"] \
				or (site.biome == "fen" and recipe.contentVersion == "prototype-v1"):
			return false
		var cell := Vector2i(floori(site.x / 400), floori(site.y / 400))
		var offset := cell - point * 2
		if cells.has(cell) or site.get("id") != "%d,%d" % [cell.x, cell.y] \
				or offset.x < -3 or offset.x > 4 or offset.y < -3 or offset.y > 4:
			return false
		cells[cell] = true
	if not recipe.get("assets") is Array or recipe.assets.size() != 1 \
			or not _marker_ref(recipe.assets[0]) or not recipe.get("placements") is Array \
			or recipe.placements.size() != 1:
		return false
	var item: Variant = recipe.placements[0]
	return item is Dictionary and item.get("kind") == "landmark" and item.get("blocking") == false \
		and item.get("x") == 400 and item.get("y") == 400 and _marker_ref(item.get("asset")) \
		and item.get("id") == recipe.id + ":landmark:0"


static func _content_valid(recipe: Dictionary) -> bool:
	var d: Variant = recipe.get("difficulty")
	if not d is Dictionary or not d.get("level") is float or d.level != floorf(d.level) \
			or d.level < 1 or d.level > 100:
		return false
	if recipe.get("contentVersion") == "prototype-v1":
		return d.get("policy") == "fixed-prototype" and d.level == 1 and not recipe.has("features") \
			and recipe.get("npcs") == [] and recipe.get("enemies") == [] and recipe.get("quests") == []
	if recipe.get("contentVersion") != "frontier-v1" or d.get("policy") != "discoverer-v1" \
			or recipe.get("npcs") != ["mira"] or recipe.get("enemies") != ["ember", "fang"] \
			or recipe.get("quests") != ["wolf-bounty"] or not recipe.get("features") is Array:
		return false
	var known := {
		"house-0": ["cottage", 385, 410], "house-1": ["cottage", 394, 412],
		"house-2": ["cottage", 386, 419], "house-3": ["cottage", 377, 410],
		"house-4": ["cottage", 378, 419], "mira": ["merchant", 395, 400],
		"fang": ["wolf", 372, 394], "sunstone": ["relic", 411, 425]
	}
	var seen := {}
	var layout: Array
	for obj in recipe.features:
		if not obj is Dictionary or not obj.get("key") is String or seen.has(obj.key):
			return false
		if obj.key == "gate":
			if obj.get("kind") != "arch" or obj.get("x") != 411:
				return false
			match obj.get("y"):
				409.0: layout = ["house-0", "house-1", "house-2"]
				414.0: layout = ["house-0", "house-3"]
				420.0: layout = ["house-0", "house-1", "house-3", "house-4"]
				_: return false
		elif not known.has(obj.key) or obj.get("kind") != known[obj.key][0] \
				or obj.get("x") != known[obj.key][1] or obj.get("y") != known[obj.key][2]:
			return false
		seen[obj.key] = true
	seen.erase("sunstone")
	return seen.has_all(["gate", "mira", "fang"] + layout) and seen.size() == layout.size() + 3


func _load_marker(bytes: PackedByteArray) -> bool:
	if bytes.size() != MARKER_BYTES:
		return false
	var hash_context := HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	hash_context.update(bytes)
	if hash_context.finish().hex_encode() != MARKER:
		return false
	var image := Image.new()
	if image.load_svg_from_buffer(bytes) != OK:
		return false
	marker = ImageTexture.create_from_image(image)
	return true


func ready_at(point: Vector2i) -> bool:
	return marker != null and recipes.has(point)


func load_local(center: Vector2i) -> void:
	# Retain at most the active neighborhood in RAM, with all older sectors on disk.
	var nearby := Discovery.missing(center, {})
	for key in recipes.keys():
		if key not in nearby:
			recipes.erase(key)
	if not _valid_id(world_id):
		return
	error = ""
	if marker == null and FileAccess.file_exists(marker_path()):
		_load_marker(FileAccess.get_file_as_bytes(marker_path()))
	for point in nearby:
		var path := recipe_path(point)
		if recipes.has(point) or not FileAccess.file_exists(path):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) != OK or not _valid(json.data, point):
			error = "Unreadable or unsupported local recipe at %s." % point
			continue
		recipes[point] = json.data


func acquire(center: Vector2i, level := 1) -> String:
	# A previous run can have saved recipes before its asset transfer failed.
	# Restore access to these even when fetching new sectors is unavailable.
	if not recipes.is_empty() and marker == null:
		var asset_error := await _download_marker()
		if not asset_error.is_empty():
			return asset_error
	if not error.is_empty():
		return error
	var points := Discovery.missing(center, recipes)
	if points.is_empty() and marker != null:
		return ""
	if not points.is_empty():
		if not world_id.is_empty():
			var identity: Dictionary = await api.get_world()
			if not identity.ok:
				return identity.error.message
			if identity.data.get("worldId") != world_id:
				return "Server world changed. Keeping cached sectors."
		requesting.emit(points)
		var result: Dictionary = await api.acquire_quadrants(points, level)
		if not result.ok:
			return result.error.message
		var data: Dictionary = result.data
		if data.get("schemaVersion") != 1 or not data.get("worldId") is String \
				or not _valid_id(data.worldId) or not data.get("recipes") is Array \
				or data.recipes.size() != points.size() or not data.get("assets") is Array \
				or data.assets.size() != 1 or not _marker_ref(data.assets[0]) \
				or data.assets[0].get("url") != MARKER_PATH or data.assets[0].get("bytes") != MARKER_BYTES:
			return "Unsupported discovery response."
		if world_id.is_empty():
			if not _write(root + "/identity", data.worldId.to_utf8_buffer()):
				return "Cannot save world identity."
			world_id = data.worldId
		if data.worldId != world_id:
			return "Server world changed. Keeping cached sectors."
		for i in points.size():
			var point := points[i]
			var recipe: Variant = data.recipes[i]
			if not _valid(recipe, point):
				return "Invalid recipe at %s." % point
			var bytes := JSON.stringify(recipe, "", true, true).to_utf8_buffer()
			if FileAccess.file_exists(recipe_path(point)) or not _write(recipe_path(point), bytes):
				return "Cannot save sector %s." % point
			recipes[point] = recipe
	if marker == null:
		return await _download_marker()
	return ""


func _download_marker() -> String:
	var bytes: PackedByteArray = await api.get_asset_bytes(MARKER_PATH, MARKER_BYTES)
	if not _load_marker(bytes):
		return "Landmark missing or verification failed."
	if not _write(marker_path(), bytes):
		marker = null
		return "Cannot save landmark."
	return ""
