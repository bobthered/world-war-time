extends Node3D
## Stable local prop identities are independent of load order and save slot.
const Terrain := preload("res://scripts/terrain.gd")
const MAPLE := preload("res://assets/maple.glb")
const ROCK := preload("res://assets/rock.glb")
const LANTERN := preload("res://assets/lantern.glb")
const COTTAGE := preload("res://assets/cottage.glb")
const ARCH := preload("res://assets/arch.glb")
const STUMP := preload("res://assets/stump.glb")
const CHEST := preload("res://assets/chest.glb")
const HERB := preload("res://assets/herb.glb")
const Beetle := preload("res://scripts/beetle.gd")
const HOUSES := [Vector2(-15, 10), Vector2(-6, 12), Vector2(-14, 19)]
const RUIN := Vector2(11, 9)
const FLOWERS := [Color("ffc766"), Color("fe7b66"), Color("67ffdf"), Color("ebabe7")]

var field: Terrain
var rng := RandomNumberGenerator.new()
var paint: ShaderMaterial
var base: Vector2
var changes: Dictionary
var prefix: String


func build(key: Vector2i, recipe: Dictionary, material: ShaderMaterial,
		ground: ShaderMaterial, grass: StandardMaterial3D, marker: Texture2D,
		history: Dictionary) -> void:
	changes = history
	prefix = "%d,%d/" % [key.x, key.y]
	field = Terrain.new(key, recipe)
	paint = material
	var local := Vector2i(posmod(field.start.x, 800), posmod(field.start.y, 800))
	base = Vector2(local) - Vector2(400, 400)
	rng.seed = ("%s/%d/%d" % [recipe.seed, key.x, key.y]).hash()
	_mesh(field.mesh(), ground)
	_scatter_props()
	_scatter_grass(grass)
	_village()
	_wildlife()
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
	_interactive(shrine, "Rest", id)
	_glow(shrine, Vector3(0, 3, 0))
	var symbol := Sprite3D.new()
	symbol.texture = texture
	symbol.position.y = 5.45
	symbol.pixel_size = 0.032
	symbol.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	symbol.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	symbol.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	shrine.add_child(symbol)
	for side in [-1, 1]:
		var lamp := _prop(LANTERN, p + Vector2(side * 4.9, 3.5), 0.56, PI / 4)
		_solid(lamp, Vector2(0.85, 0.85))
		_glow(lamp, Vector3(0, 3, 0))


func _solid(model: Node3D, footprint: Vector2, offset := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	body.position = model.position + offset
	var shape := CollisionShape3D.new()
	if footprint.y == 0:
		var cylinder := CylinderShape3D.new()
		cylinder.radius = footprint.x
		cylinder.height = 2.5
		shape.shape = cylinder
	else:
		var box := BoxShape3D.new()
		box.size = Vector3(footprint.x, 2.5, footprint.y)
		shape.shape = box
	shape.position.y = 1
	body.add_child(shape)
	add_child(body)
	model.set_meta("obstacle", body)


func _interactive(model: Node3D, action: String, id: String) -> void:
	model.set_meta("action", action)
	model.set_meta("id", id)
	model.add_to_group("interactions")


func _gatherable(scene: PackedScene, p: Vector2, size: float, yaw: float, key: String) -> void:
	var id := prefix + key
	if changes.has(id):
		if scene == MAPLE:
			_prop(STUMP, p, size, yaw)
		return
	var model := _prop(scene, p, size, yaw)
	if scene == MAPLE:
		_solid(model, Vector2(0.62 * size, 0))
		_interactive(model, "Chop tree", id)
	elif scene == CHEST:
		_solid(model, Vector2(1.6, 1.1))
		_interactive(model, "Open chest", id)
	else:
		_interactive(model, "Gather herb", id)


func collect(model: Node3D) -> void:
	model.remove_from_group("interactions")
	if model.has_meta("obstacle"):
		model.get_meta("obstacle").queue_free()
	if model.get_meta("action") == "Chop tree":
		_prop(STUMP, Vector2(model.position.x, -model.position.z), model.scale.x, model.rotation.y)
		var tween := model.create_tween()
		tween.set_parallel()
		tween.tween_property(model, "rotation:z", 1.45, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(model, "scale", Vector3.ZERO, 0.29).set_delay(0.32)
		tween.chain().tween_callback(model.queue_free)
	else:
		model.queue_free()


func _owns(p: Vector2) -> bool:
	return Rect2(base, Vector2.ONE * Terrain.SIZE).has_point(p)


func _village() -> void:
	for point: Vector2 in HOUSES:
		if _owns(point):
			var house := _prop(COTTAGE, point - base, 1, 0)
			_solid(house, Vector2(6.1, 5.1))
			_glow(house, Vector3(1.5, 2, 3))
	if _owns(RUIN):
		var arch := _prop(ARCH, RUIN - base, 1, 0)
		for side in [-1, 1]:
			_solid(arch, Vector2(1.4, 1.4), Vector3(side * 2.12, 0, 0))
	for entry in [[MAPLE, Vector2(-6, -5), "grove"], [CHEST, Vector2(7, 4), "cache"],
			[HERB, Vector2(3, -6), "healing"], [HERB, Vector2(-9, 5), "garden"]]:
		if _owns(entry[1]):
			_gatherable(entry[0], entry[1] - base, 0.88, 0.0, entry[2])


func _glow(node: Node3D, offset: Vector3) -> void:
	var light := Node3D.new()
	light.position = offset
	light.add_to_group("lights")
	node.add_child(light)


func _wildlife() -> void:
	# The two beetles by the stream and pond supply the first shell vest.
	var pond := Vector2(-12, -17)
	var p := (pond if _owns(pond) else Vector2(10, -10)) - base
	var in_village := base.length() < 45
	if not in_village and not _owns(pond):
		var local_rng := RandomNumberGenerator.new()
		local_rng.seed = ("%s/wild" % prefix).hash()
		var herb := Vector2(local_rng.randf_range(2, 30), local_rng.randf_range(2, 30))
		if not _wet(base + herb):
			_gatherable(HERB, herb, 1.0, 0, "herb")
		if local_rng.randf() > 0.48 or _path(base + Vector2(16,16)) < 3.0:
			return
		p = Vector2(16, 16)
	if not Rect2(Vector2.ZERO, Vector2.ONE * Terrain.SIZE).has_point(p):
		return
	var id := prefix + "ember"
	if not changes.has(id):
		var foe := Beetle.new()
		# The scenery cutaway would hide an attacking beetle in front of the player.
		var shell := paint.duplicate()
		shell.set_shader_parameter("is_player", true)
		foe.setup(id, Vector3(p.x, field.at(p.x, p.y).w, -p.y), shell)
		add_child(foe)


static func _wet(p: Vector2) -> bool:
	var brook := 19 + 4 * sin(p.y * TAU / 100) + 1.8 * sin(p.y * TAU / 40)
	var pool := (p + Vector2(15, 10)) / Vector2(6.6, 4.8)
	var pools := (p.posmod(100) - Vector2(55, 56)) / Vector2(8, 6)
	return absf(p.x - brook) < 3.2 or pool.length() < 1.12 or pools.length() < 1.12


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
			var reserved := _wet(offset) or Rect2(-20, 5, 19, 19).has_point(offset) \
				or Rect2(4, 2, 11, 11).has_point(offset) or offset.distance_to(Vector2(-6, -5)) < 3 \
				or offset.distance_to(Vector2(10, -10)) < 3 or offset.distance_to(Vector2(-12, -17)) < 3 \
				or p.distance_to(Vector2(16, 16)) < 2
			if roll < chance and not in_front:
				var size := rng.randf_range(0.7, 1.16)
				var yaw := rng.randf() * TAU
				if not reserved:
					_gatherable(MAPLE, p, size, yaw, "tree%d" % (i * 4 + j))
			elif roll < chance + 0.14:
				var size := rng.randf_range(0.55, 1.3)
				var yaw := rng.randf() * TAU
				if not reserved:
					var rock := _prop(ROCK, p, size, yaw)
					_solid(rock, Vector2(size, 0))


func _scatter_grass(material: StandardMaterial3D) -> void:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for i in 900:
		var p := Vector2(rng.randf(), rng.randf()) * Terrain.SIZE
		if _path(base + p) < 1.9 or (base + p).length() < 5.7 or _wet(base + p):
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
