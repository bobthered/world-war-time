extends Node3D
## Decoration v1. The server's open-ground policy keeps every prop nonblocking.
const Terrain := preload("res://scripts/terrain.gd")
const MAPLE := preload("res://assets/maple.glb")
const ROCK := preload("res://assets/rock.glb")
const LANTERN := preload("res://assets/lantern.glb")
const FLOWERS := [Color("ffc766"), Color("fe7b66"), Color("67ffdf"), Color("ebabe7")]

var field: Terrain
var rng := RandomNumberGenerator.new()
var paint: ShaderMaterial
var base: Vector2


func build(key: Vector2i, recipe: Dictionary, material: ShaderMaterial,
		ground: ShaderMaterial, grass: StandardMaterial3D, marker: Texture2D) -> void:
	field = Terrain.new(key, recipe)
	paint = material
	var local := Vector2i(posmod(field.start.x, 800), posmod(field.start.y, 800))
	base = Vector2(local) - Vector2(400, 400)
	rng.seed = ("%s/%d/%d" % [recipe.seed, key.x, key.y]).hash()
	_mesh(field.mesh(), ground)
	_scatter_props()
	_scatter_grass(grass)
	for item in recipe.placements:
		var place := Vector2(item.x - local.x, item.y - local.y)
		if Rect2(0, 0, Terrain.SIZE, Terrain.SIZE).has_point(place):
			_landmark(place, item.id, marker)


func _mesh(data: ArrayMesh, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = data
	mesh.material_override = material
	add_child(mesh)


func _prop(scene: PackedScene, p: Vector2, size: float, yaw: float) -> Node3D:
	var model := scene.instantiate() as Node3D
	model.position = Vector3(p.x, field.at(p.x, p.y).w, -p.y)
	model.rotation.y = yaw
	model.scale *= size
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = paint
	add_child(model)
	return model


func _landmark(p: Vector2, id: String, texture: Texture2D) -> void:
	var shrine := _prop(LANTERN, p, 0.82, PI / 4)
	shrine.set_meta("placement_id", id)
	var symbol := Sprite3D.new()
	symbol.texture = texture
	symbol.position.y = 5.45
	symbol.pixel_size = 0.032
	symbol.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	symbol.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	symbol.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	shrine.add_child(symbol)
	for side in [-1, 1]:
		_prop(LANTERN, p + Vector2(side * 4.9, 3.5), 0.56, PI / 4)


static func _path(p: Vector2) -> float:
	return minf(absf(p.x - 4 * sin(p.y * TAU / 100)), absf(p.y + 3 * sin(p.x * TAU / 100)))


func _scatter_props() -> void:
	for i in 4:
		for j in 4:
			var p := Vector2(i * 8 + rng.randf_range(1, 7), j * 8 + rng.randf_range(1, 7))
			var offset := base + p
			if _path(offset) < 3.4 or offset.length() < 8:
				continue
			var biome := field.at(p.x, p.y)
			var roll := rng.randf()
			var chance := 0.12 + 0.66 * biome.y - 0.07 * biome.z
			# Preserve the initial view down to the landmark from the southeast.
			var in_front := offset.y < 0 and absf(offset.x + offset.y) < 11 and offset.length() < 25
			if roll < chance and not in_front:
				_prop(MAPLE, p, rng.randf_range(0.7, 1.16), rng.randf() * TAU)
			elif roll < chance + 0.14:
				_prop(ROCK, p, rng.randf_range(0.55, 1.3), rng.randf() * TAU)


func _scatter_grass(material: StandardMaterial3D) -> void:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for i in 900:
		var p := Vector2(rng.randf(), rng.randf()) * Terrain.SIZE
		if _path(base + p) < 1.9 or (base + p).length() < 5.7:
			continue
		var s := field.at(p.x, p.y)
		var tint := Color("61a078").lerp(Color("1c6671"), s.y).lerp(Color("c4709b"), s.z)
		tint *= rng.randf_range(0.6, 1.12)
		var foot := Vector3(p.x, s.w - 0.025, -p.y)
		for k in 3:
			var a := foot + Vector3((k - 1) * 0.16, 0, rng.randf_range(-0.11, 0.11))
			var tip := a + Vector3(rng.randf_range(-0.16, 0.21), rng.randf_range(0.16, 0.56), 0)
			verts.append_array([a, a + Vector3(0.09, 0, -0.07), tip])
			colors.append_array([tint, tint, tint])
		if rng.randf() < 0.12:
			var flower: Color = FLOWERS[rng.randi_range(0, FLOWERS.size() - 1)]
			var bud := foot + Vector3.UP * 0.37
			var petal := Vector3(0.105, 0, -0.105)
			verts.append_array([bud - petal, bud + petal, bud + Vector3.UP * 0.28])
			colors.append_array([flower, flower, flower])
	if not verts.is_empty():
		_mesh(Terrain.build_mesh(verts, colors), material)
