extends RefCounted
## Trusted decoder table only. Bytes stay on the server until a recipe needs them.
const Regions := preload("res://scripts/regions.gd")
const MOVES := ["cross","horns","pincer","flight","drill","blades","web","hunt",
	"spores","stampede","shell","coil","spiral","fault","swarm","wake",
	"petals","antlers","eclipse","wheel","ricochet","cleave","talons","scissors",
	"burst","thrust","orbit","mortar","lance","hex","staff","flutter"]
const EFFECTS := ["rebloom","snare","gust","chill","siphon","ignition","gravity","rupture"]
const COMMON := ["rush","snap","step","fan","jump","burrow","dive","retreat"]
const INDEX := {
	"hours": ["6450397f433c7576f8457f9dbe0152ac68963067414c525b5b33355385fc12b3", 222848, ".glb", "model/gltf-binary"],
	"bestiary": ["a08a05a06980bc55224f928fbc61ea0aa78c2cd0c51fa24bef62e41a2e05ccb4", 92575, ".json", "application/json"],
	"fauna-desert": ["21b34dd74b9ff9c4b0c29d14c029371be2c47a176568a6de0c93c9e8aee479be", 802648, ".glb", "model/gltf-binary"],
	"fauna-forest": ["43e5f7d6d77ed8773f524dfa1b73f3a1bd8e6e60561d8769fb8eafe7d0db7457", 897068, ".glb", "model/gltf-binary"],
	"fauna-ice": ["351c30710da432176e797721fa9213ae3f7672005d2a0923c3658cb94d1bc645", 835456, ".glb", "model/gltf-binary"],
	"fauna-lava": ["55dbf765a7737431ddd41b05a41ca399d20fef412d6a4de22725a7ff9700f0fe", 837808, ".glb", "model/gltf-binary"],
	"fauna-marsh": ["ee557389588efd79209f08e072a6cd1b18581f68164dd79d0ff604c737821f21", 1014664, ".glb", "model/gltf-binary"],
	"fauna-meadow": ["425e9a6b8782a81a4a56e8178310058d1f0f4226cf92e512856b14a25c01315d", 908064, ".glb", "model/gltf-binary"],
	"fauna-rocky": ["f1fc2f5b49d5d43eb76af9573d1c7cfdd88fb6c6bad05149f4a3379446d76602", 852928, ".glb", "model/gltf-binary"],
	"fauna-ruins": ["105885fd0724660906cb8888f8910c5b48d3a32360ad5d18485b78ebe54b4583", 813536, ".glb", "model/gltf-binary"],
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
	if recipe.contentVersion in ["frontier-v2", "frontier-v3", "frontier-v4","frontier-v5","frontier-v6","frontier-v7"]:
		if recipe.contentVersion not in ["frontier-v6","frontier-v7"]:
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
		if recipe.contentVersion in ["frontier-v3","frontier-v4","frontier-v5","frontier-v6","frontier-v7"]:
			ids.append("enemies")
		if recipe.contentVersion in ["frontier-v4","frontier-v5","frontier-v6","frontier-v7"]:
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
	if recipe.contentVersion in ["frontier-v6","frontier-v7"]:
		var value: Variant = recipe.terrain.get("biome")
		if not value is float or not is_finite(value) or value < 0 or value > 7 or recipe.terrain.has("mix"):
			return false
		if recipe.coordinate.x == 0 and recipe.coordinate.y == 0 and value != 0:
			return false
		ids.append_array(["regions","bestiary"])
		for family in Regions.families(value):
			ids.append("fauna-"+family)
		if recipe.contentVersion == "frontier-v7":
			ids.append("hours")
	elif recipe.terrain.has("biome"):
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
			if id == "bestiary" and not valid_book(data):
				return null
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
					if id == "hours" or id.begins_with("fauna-"):
						var pack := {}
						for part in meshes:
							pack[str(part.name)] = part.mesh
						root.free()
						if id == "hours":
							return pack if pack.has_all(["farm","fishery","mine","fort","market","abbey","refuge","outlaws","ghost","college","wagon","canvas","lintel","bell","dial"]) else null
						if pack.size() != MOVES.size():
							return null
						for move in MOVES:
							if not pack.get(id.trim_prefix("fauna-")+"-"+move) is Mesh:
								return null
						return pack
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


static func valid_book(data: Variant) -> bool:
	if not data is Dictionary or data.size() != Regions.TYPES.size():
		return false
	var unique := {}
	var chains := {}
	for i in Regions.TYPES.size():
		var family: String = Regions.TYPES[i]
		if not data.get(family) is Array or data[family].size() != MOVES.size():
			return false
		for k in MOVES.size():
			var row: Variant = data[family][k]
			if not row is Dictionary or row.get("model") != family+"-"+MOVES[k] or row.get("effect") != EFFECTS[i] \
					or not row.get("name") is String or unique.has(row.name) or not row.get("fanged") is bool \
					or not row.get("color") is String or not Color.html_is_valid(row.color):
				return false
			var sequence: Variant = row.get("sequence")
			if not sequence is Array or sequence.size()!=4 or sequence[1]!=MOVES[k] or chains.has(str(sequence)):
				return false
			for j in [0,2,3]:
				if sequence[j] not in COMMON:
					return false
			for key in ["hp","attack","speed","notice","windup","recovery"]:
				if not row.get(key) is float or not is_finite(row[key]) or row[key] < 0.2 or row[key] > 100:
					return false
			unique[row.name] = true
			chains[str(sequence)] = true
	return true
