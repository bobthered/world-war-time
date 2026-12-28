extends RefCounted
## Trusted decoder table only. Bytes stay on the server until a recipe needs them.
const Regions := preload("res://scripts/regions.gd")
const INDEX := {
	"regions": ["ad7eeb72c424c2674194749c9e44cc89a2ba1b53c4171bddcdfd9869b789b103", 1117, ".json", "application/json"],
	"wildlife": ["d3198bbabfede85da58554217ae6f28686bc1b9073f8f04f02739cb757a4d591", 624, ".json", "application/json"],
	"enemies": ["98083bbb8cbf07c13dd7eeb58b34397bc84c3c911463efc75f9491087aa39b5b", 374, ".json", "application/json"],
	"prototype-landmark": ["115e34bb68193da3af00eb38a1df6f7176fa663a11d269200292208d3e298ba5", 220, ".svg", "image/svg+xml"],
	"biomes": ["1c098ddd89e8c8cd3d5e2d1baa41593b8815762bf823750bfc616bc734a96598", 587, ".json", "application/json"],
	"bank": ["28c4e6e13b228fe269ae267797fea337475df919a20003549254f82d1a51a2de", 24120, ".glb", "model/gltf-binary"],
	"sun-dais": ["2005dcd2799ecb03adc2fb24b6815ce7d8e200dc3e21c9bc1be03dc7789cf0c1", 25772, ".glb", "model/gltf-binary"]
}


static func url(id: String) -> String:
	return "/api/assets/" + id + "/1"


static func matches(ref: Variant, id: String) -> bool:
	return ref is Dictionary and ref.get("id") == id and ref.get("revision") == 1 \
		and ref.get("sha256") == INDEX[id][0]


static func valid_recipe(recipe: Dictionary) -> bool:
	var ids := ["prototype-landmark"]
	if recipe.contentVersion in ["frontier-v2", "frontier-v3", "frontier-v4","frontier-v5"]:
		var mix: Variant = recipe.terrain.get("mix")
		if not mix is Dictionary or mix.size() != 4:
			return false
		var total := 0.0
		for biome in ["meadow", "forest", "heath", "fen"]:
			if not mix.get(biome) is float or mix[biome] < 0 or mix[biome] > 1:
				return false
			total += mix[biome]
		if not is_equal_approx(total, 1.0):
			return false
		ids.append("biomes")
		if recipe.features.any(func(f): return f.kind == "bank"):
			ids.append("bank")
		if recipe.contentVersion in ["frontier-v3","frontier-v4","frontier-v5"]:
			ids.append("enemies")
		if recipe.contentVersion in ["frontier-v4","frontier-v5"]:
			ids.append("wildlife")
		if recipe.features.any(func(f): return f.kind == "relic"):
			ids.append("sun-dais")
	elif recipe.terrain.has("mix"):
		return false
	if recipe.contentVersion == "frontier-v5":
		var shares: Variant = recipe.terrain.get("regions")
		if not shares is Dictionary or shares.size() != 8:
			return false
		var sum := 0.0
		for key in Regions.TYPES:
			if not shares.get(key) is float or shares[key] < 0 or shares[key] > 1:
				return false
			sum += shares[key]
		if not is_equal_approx(sum,1):
			return false
		ids.append("regions")
	elif recipe.terrain.has("regions"):
		return false
	if not recipe.get("assets") is Array or recipe.assets.size() != ids.size():
		return false
	for i in ids.size():
		if not matches(recipe.assets[i], ids[i]):
			return false
	return true


static func manifest_valid(entries: Array, recipes: Array) -> bool:
	var required := {}
	for recipe in recipes:
		for ref in recipe.assets:
			required[ref.id] = true
	for entry in entries:
		if not entry is Dictionary or not required.erase(entry.get("id")):
			return false
		var id: String = entry.id
		if not matches(entry, id) or entry.get("url") != url(id) \
				or entry.get("bytes") != INDEX[id][1] or entry.get("mediaType") != INDEX[id][3]:
			return false
	return required.is_empty()


static func decode(id: String, bytes: PackedByteArray) -> Variant:
	if bytes.size() != INDEX[id][1]:
		return null
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	if ctx.finish().hex_encode() != INDEX[id][0]:
		return null
	match INDEX[id][2]:
		".svg":
			var image := Image.new()
			if image.load_svg_from_buffer(bytes) == OK:
				return ImageTexture.create_from_image(image)
		".json":
			var data: Variant = JSON.parse_string(bytes.get_string_from_utf8())
			if id == "regions" and data != Regions.STARTER:
				return null
			if id == "enemies" and not valid_roster(data):
				return null
			if id == "wildlife" and not valid_roster(data,true):
				return null
			return data
		".glb":
			# Extract only the reviewed static mesh. Never attach a downloaded scene.
			var document := GLTFDocument.new()
			var state := GLTFState.new()
			if document.append_from_buffer(bytes, "", state) == OK:
				var root := document.generate_scene(state)
				if root:
					var meshes := root.find_children("*", "MeshInstance3D", true, false)
					if root is MeshInstance3D:
						meshes.append(root)
					var mesh: Mesh = meshes[0].mesh if meshes.size() == 1 else null
					root.free()
					return mesh
	return null


static func valid_roster(data: Variant, wild := false) -> bool:
	var keys := ["jack","hart","kite","toad"] if wild else ["ember", "fang", "rime"]
	if not data is Dictionary or not data.has_all(keys) or data.size() != keys.size():
		return false
	for key in data:
		var row: Variant = data[key]
		if not row is Dictionary:
			return false
		if wild:
			if row.get("model") != key or row.get("behavior") not in ["bound","gore","swoop","ambush"] \
					or row.get("biome") not in ["meadow","forest","heath","fen"] or not row.get("name") is String:
				return false
		elif row.get("model") not in ["beetle", "wolf"] or row.get("behavior") not in ["bite","charge","volley"]:
			return false
		for field in ["hp", "attack", "speed", "notice", "windup", "recovery"]:
			var value: Variant = row.get(field)
			if not value is float or not is_finite(value) or value < 0.2 or value > 100:
				return false
	return true
