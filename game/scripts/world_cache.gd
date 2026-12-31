extends RefCounted
## Immutable v1 content only. Player state belongs outside this directory.
signal requesting(points: Array[Vector2i])

const Discovery := preload("res://scripts/quadrant_discovery.gd")
const Content := preload("res://scripts/content.gd")
signal downloading(id: String)

var root: String
var world_id := ""
var archived := false
var recipes := {}
var content := {}
var required := {}
var bosses := {}
var fetching := {}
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
	return value.length() == 36 and value[8] == "-" and value[13] == "-" and value[18] == "-" \
		and value[23] == "-" and value.replace("-", "").length() == 32 \
		and value.replace("-", "").is_valid_hex_number(false)


# New game and confirmed development resets can select a fresh world. Existing
# slots keep their original world ID and can still load cached terrain offline.
func select_server_world() -> bool:
	if world_id.is_empty() or not api.has_method("get_world"):
		return true
	var response: Dictionary = await api.get_world()
	if not response.ok:
		return true # Offline play uses the last known world.
	return adopt_world(response.data)


func adopt_world(data: Dictionary) -> bool:
	var id: Variant = data.get("worldId")
	if data.get("schemaVersion") != 1 or data.get("boundaryVersion") != "discovery-sites-v1" \
			or not id is String or not _valid_id(id):
		return false
	if id == world_id:
		return true
	if not _write(root + "/identity",id.to_utf8_buffer()):
		return false
	world_id = id
	error = ""
	recipes.clear()
	content.clear()
	required.clear()
	bosses.clear()
	fetching.clear()
	return true


func _folder() -> String:
	return root + "/" + world_id + "/v1/"


func recipe_path(point: Vector2i) -> String:
	return _folder() + "%d_%d.json" % [point.x, point.y]


func boss(rank: int) -> Dictionary:
	if bosses.has(rank):
		return bosses[rank]
	if not _valid_id(world_id):
		return {}
	for version in [3,2,1]:
		var path := _folder() + "warden-%d-%d.json" % [version,rank]
		if not FileAccess.file_exists(path):
			continue
		var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if preload("res://scripts/story.gd").valid(value, world_id, rank):
			bosses[rank] = value
			return value
	return {}


func fetch_boss(rank: int) -> void:
	var previous := boss(rank)
	if archived or previous.get("version",0)>=3 or fetching.has(rank) or not api.has_method("get_boss"):
		return
	fetching[rank] = true
	var result: Dictionary = await api.get_boss(rank)
	fetching.erase(rank)
	if not result.ok or not preload("res://scripts/story.gd").valid(result.data, world_id, rank):
		return
	var path := _folder() + "warden-%d-%d.json" % [result.data.version,rank]
	if _write(path, JSON.stringify(result.data).to_utf8_buffer()):
		bosses[rank] = result.data


func asset_path(id: String) -> String:
	return _folder() + Content.INDEX[id][0] + Content.INDEX[id][2]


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
	if not Content.valid_recipe(recipe) or not recipe.get("placements") is Array \
			or recipe.placements.size() != 1:
		return false
	var item: Variant = recipe.placements[0]
	return item is Dictionary and item.get("kind") == "landmark" and item.get("blocking") == false \
		and item.has_all(["x","y"]) and (recipe.traversal.policy=="mountain-passes-v3" or (item.x==400 and item.y==400)) \
		and Content.matches(item.get("asset"), "prototype-landmark") \
		and item.get("id") == recipe.id + ":landmark:0"


static func _content_valid(recipe: Dictionary) -> bool:
	var d: Variant = recipe.get("difficulty")
	if not d is Dictionary or not d.get("level") is float or d.level != floorf(d.level) \
			or d.level < (0 if recipe.get("contentVersion") in ["frontier-v2","frontier-v3","frontier-v4","frontier-v5","frontier-v6"] else 1) or d.level > Discovery.MAX_DANGER:
		return false
	if d.get("policy") in ["discoverer-v2","discoverer-v3","discoverer-v4"]:
		var traversal: Variant = recipe.get("traversal")
		if recipe.get("contentVersion") != "frontier-v6" or not traversal is Dictionary or traversal.get("policy") not in ["mountain-passes-v1","mountain-passes-v2","mountain-passes-v3"] or not traversal.get("obstacles") is Array:
			return false
		if not recipe.get("coordinate") is Dictionary or not recipe.coordinate.has_all(["x","y"]):
			return false
		var origin: bool = recipe.coordinate.x == 0 and recipe.coordinate.y == 0
		if origin:
			if d.level != 1:
				return false
		elif d.policy == "discoverer-v4":
			if d.level < 3 or d.level > Discovery.MAX_LEVEL + 2:
				return false
		else:
			var tenth: bool = d.policy == "discoverer-v3"
			if tenth and d.level > 1_100_000:
				return false
			if d.level < 2 or int(d.level) % (11 if tenth else 3) == 1:
				return false
		if traversal.obstacles.size() > (0 if origin else 3):
			return false
		for side in traversal.obstacles:
			if side not in ["north","east","south","west"] or traversal.obstacles.count(side) != 1:
				return false
	elif d.level > Discovery.MAX_LEVEL or recipe.get("traversal") != {"policy":"open-ground-v1","obstacles":[]}:
		return false
	if recipe.get("contentVersion") == "prototype-v1":
		return d.get("policy") == "fixed-prototype" and d.level == 1 and not recipe.has("features") \
			and recipe.get("npcs") == [] and recipe.get("enemies") == [] and recipe.get("quests") == []
	if not recipe.get("contentVersion") is String:
		return false
	var version: String = recipe.contentVersion
	var wild := version in ["frontier-v4","frontier-v5","frontier-v6"]
	var enemies := ["ember","fang","rime"] if version in ["frontier-v3","frontier-v4","frontier-v5","frontier-v6"] else ["ember","fang"]
	if wild:
		enemies.append_array(["jack","hart","kite","toad"])
	if version == "frontier-v6":
		if not recipe.get("terrain") is Dictionary or not recipe.terrain.get("biome") is float or not (recipe.terrain.biome >= 0 and recipe.terrain.biome <= 7):
			return false
		for family in Content.Regions.families(recipe.terrain.biome):
			for move in Content.MOVES:
				enemies.append(family+"-"+move)
	if version not in ["frontier-v1","frontier-v2","frontier-v3","frontier-v4","frontier-v5","frontier-v6"] or d.get("policy") not in ["discoverer-v1","discoverer-v2","discoverer-v3","discoverer-v4"] \
			or recipe.get("enemies") != enemies or not recipe.get("features") is Array:
		return false
	var known := {
		"house-0": ["cottage", 385, 410], "house-1": ["cottage", 394, 412],
		"house-2": ["cottage", 386, 419], "house-3": ["cottage", 377, 410],
		"house-4": ["cottage", 378, 419], "mira": ["merchant", 395, 400],
		"fang": ["wolf", 372, 394], "sunstone": ["relic", 411, 425], "bank": ["bank", 406, 397]
	}
	var hub := Vector2.ZERO
	if recipe.traversal.policy=="mountain-passes-v3":
		if not recipe.get("placements") is Array or recipe.placements.size()!=1:
			return false
		var marker: Variant = recipe.placements[0]
		if not marker is Dictionary or not marker.get("x") is float or not marker.get("y") is float:
			return false
		hub = Discovery.hub(recipe)
		var area := Vector2i(recipe.coordinate.x,recipe.coordinate.y)
		if not hub.is_finite() or maxf(absf(hub.x),absf(hub.y))>96 or hub!=hub.snapped(Vector2(16,16)):
			return false
		if area==Vector2i.ZERO:
			if hub!=Vector2.ZERO: return false
		elif hub.length()<56 or (hub+Vector2(400,400)).distance_to(Vector2(Discovery.site(area)))>180:
			return false
	if recipe.traversal.policy in ["mountain-passes-v2","mountain-passes-v3"]:
		known["house-1"] = ["cottage",393,426]
		known["house-2"] = ["cottage",377,422]
		known["house-3"] = ["cottage",370,410]
		known["house-4"] = ["cottage",377,423]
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
				or obj.get("x") != known[obj.key][1]+hub.x or obj.get("y") != known[obj.key][2]+hub.y:
			return false
		seen[obj.key] = true
	seen.erase("sunstone")
	if wild:
		if seen.is_empty():
			var coord: Variant = recipe.get("coordinate")
			return coord is Dictionary and (coord.get("x") != 0 or coord.get("y") != 0) \
				and recipe.get("npcs") == ["scout"] and recipe.get("quests") == []
		var expected := ["wolf-bounty","satchel","patrol"]
		if version in ["frontier-v5","frontier-v6"]:
			expected.append("lamp-wick")
		if recipe.get("npcs") != preload("res://scripts/people.gd").ROLES or recipe.get("quests") != expected:
			return false
		for lots in [["house-0","house-1","house-2"],["house-0","house-3"],["house-0","house-1","house-3","house-4"]]:
			if seen.has_all(["bank","mira","fang"] + lots) and seen.size() == lots.size()+3:
				return true
		return false
	if recipe.get("npcs") != ["mira"] or recipe.get("quests") != ["wolf-bounty"]:
		return false
	if seen.erase("bank") != (recipe.contentVersion in ["frontier-v2","frontier-v3"]):
		return false
	return seen.has_all(["gate", "mira", "fang"] + layout) and seen.size() == layout.size() + 3


# Keep the immutable declarations intact. The starter woodland set replaces
# fauna-forest. Pre-v6 areas can use the same verified optional habitat packs.
static func _active(recipe: Dictionary) -> Array:
	var ids := []
	for ref in recipe.assets:
		if ref.id not in ["wildlife","bestiary"] and not ref.id.begins_with("fauna-"):
			ids.append(ref.id)
	for family in Content.Regions.families(Content.Regions.value(recipe)):
		if family != "forest":
			if not ids.has("bestiary"):
				ids.append("bestiary")
			ids.append("fauna-"+family)
	return ids


func ready_at(point: Vector2i) -> bool:
	if not recipes.has(point):
		return false
	if not required.has(point):
		required[point] = _active(recipes[point])
	for id in required[point]:
		if not content.has(id):
			return false
	return true


func _dependencies(center: Vector2i) -> Array:
	var needed := {}
	for point in [center] + Discovery.missing(center, {}):
		if recipes.has(point):
			for id in _active(recipes[point]):
				if not content.has(id):
					needed[id] = true
	return needed.keys()


func _restore_assets(center: Vector2i) -> void:
	for id in _dependencies(center):
		var path := asset_path(id)
		if FileAccess.file_exists(path):
			var value: Variant = Content.decode(id, FileAccess.get_file_as_bytes(path))
			if value != null:
				content[id] = value


func _fetch_assets(center: Vector2i) -> String:
	var failure := ""
	for id in _dependencies(center):
		downloading.emit(id)
		var bytes: PackedByteArray = await api.get_asset_bytes(Content.url(id), Content.INDEX[id][1])
		var value: Variant = Content.decode(id, bytes)
		if value == null:
			failure = "Missing or damaged content • " + id
		elif not _write(asset_path(id), bytes):
			failure = "Cannot save content • " + id
		else:
			content[id] = value
	return failure


func load_local(center: Vector2i) -> void:
	# Retain at most the active neighborhood in RAM, with all older sectors on disk.
	var nearby := Discovery.missing(center, {})
	for key in recipes.keys():
		if key not in nearby:
			recipes.erase(key)
			required.erase(key)
	if not _valid_id(world_id):
		return
	error = ""
	for point in nearby:
		var path := recipe_path(point)
		if recipes.has(point) or not FileAccess.file_exists(path):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) != OK or not _valid(json.data, point):
			error = "Cannot read local terrain for %s." % Discovery.Names.at(point)
			continue
		recipes[point] = json.data
	_restore_assets(center)


func acquire(center: Vector2i, level := 1) -> String:
	# A previous run can have saved recipes before its asset transfer failed.
	# Restore access to these even when fetching new sectors is unavailable.
	var asset_error := await _fetch_assets(center)
	if not asset_error.is_empty():
		return asset_error
	if not error.is_empty():
		return error
	var points := Discovery.missing(center, recipes)
	if not points.is_empty():
		if archived:
			return "Previous world. Only cached sectors are available."
		if not world_id.is_empty():
			var identity: Dictionary = await api.get_world()
			if not identity.ok:
				return identity.error.message
			if identity.data.get("worldId") != world_id:
				return "Server world changed. Choose New game at the title for new sectors."
		requesting.emit(points)
		var result: Dictionary = await api.acquire_quadrants(points, level, world_id)
		if not result.ok:
			return result.error.message
		var data: Dictionary = result.data
		if data.get("schemaVersion") != 1 or not data.get("worldId") is String \
				or not _valid_id(data.worldId) or not data.get("recipes") is Array \
				or data.recipes.size() != points.size() or not data.get("assets") is Array:
			return "Unsupported discovery response."
		if world_id.is_empty():
			if not _write(root + "/identity", data.worldId.to_utf8_buffer()):
				return "Cannot save world identity."
			world_id = data.worldId
		if data.worldId != world_id:
			return "Server world changed. Choose New game at the title for new sectors."
		for i in points.size():
			var point := points[i]
			var recipe: Variant = data.recipes[i]
			if not _valid(recipe, point):
				return "Invalid terrain for %s." % Discovery.Names.at(point)
		if not Content.manifest_valid(data.assets, data.recipes):
			return "Invalid asset manifest."
		for i in points.size():
			var point := points[i]
			var recipe: Dictionary = data.recipes[i]
			var bytes := JSON.stringify(recipe, "", true, true).to_utf8_buffer()
			if FileAccess.file_exists(recipe_path(point)) or not _write(recipe_path(point), bytes):
				return "Cannot save %s." % Discovery.Names.at(point)
			recipes[point] = recipe
	_restore_assets(center)
	return await _fetch_assets(center)
