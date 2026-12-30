extends "res://scripts/stage.gd"

const Scenery := preload("res://scripts/scenery.gd")
const MAPLE := "oak"
const ROCK := "rock"
const LANTERN := "beacon"
const WALL := "wall"
const WALL_DISTANCE := 32
const LAMPS := [Vector2(-4, -9), Vector2(4, -9), Vector2(8, 4), Vector2(-5, 9)]


func _ready() -> void:
	var floor_art := ShaderMaterial.new()
	floor_art.shader = preload("res://assets/court.gdshader")
	floor_art.set_shader_parameter("stone",Vector3(.07,.84,.66))
	floor_art.set_shader_parameter("arena",false)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2.ONE*192
	$Ground.mesh = floor_mesh
	$Ground.material_override = floor_art
	paint.shader = preload("res://assets/paint.gdshader")
	paint.set_shader_parameter("pigment",true)
	# Keep the crossing and its sightline through the foreground canopy open.
	for point in [Vector2(-15, 7), Vector2(-19, -16), Vector2(7, -19), Vector2(18, -6),
			Vector2(-7, -25), Vector2(-10, 19), Vector2(8, 28), Vector2(25, 8),
			Vector2(-25, 24), Vector2(16, 24), Vector2(28, 27), Vector2(-27, -5),
			Vector2(-28, -22), Vector2(22, -23), Vector2(27, -14), Vector2(-21, 14)]:
		_prop(MAPLE, point, Vector2(1.3, 1.3))
	_add_distant_trees()
	for point in [Vector2(8, -4), Vector2(-6, 5), Vector2(12, 8), Vector2(-9, -4),
			Vector2(-7, 12), Vector2(5, -13), Vector2(-14, 9), Vector2(16, 5),
			Vector2(-20, 20), Vector2(24, -6), Vector2(9, 26), Vector2(-10, -20)]:
		_prop(ROCK, point, Vector2(2.05, 1.8))
	for point in LAMPS:
		_prop(LANTERN, point, Vector2(1.6, 1.6), 0.0, 0.68)
	for side in [-1, 1]:
		for i in range(6, 19, 2):
			_prop(WALL, Vector2(side * i, -9), Vector2(2, 1.2))
		for i in range(2 - WALL_DISTANCE, WALL_DISTANCE, 2):
			_prop(WALL, Vector2(i, side * WALL_DISTANCE), Vector2(2, 1.2))
		for i in range(-WALL_DISTANCE, WALL_DISTANCE + 1, 2):
			_prop(WALL, Vector2(side * WALL_DISTANCE, i), Vector2(2, 1.2), PI / 2)

	super()


func _lamps() -> Array:
	return LAMPS


func _add_distant_trees() -> void:
	# The distant forest is scenery only. Keep the roads clear beyond the walls.
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for x in range(-78, 79, 13):
		for z in range(-78, 79, 13):
			if x == 0 or z == 0 or maxi(absi(x), absi(z)) < WALL_DISTANCE:
				continue
			var tree := MeshInstance3D.new()
			tree.mesh = Scenery.prop(MAPLE,posmod(x+z,3))
			tree.position = Vector3(x + rng.randf_range(-3, 3), 0, z + rng.randf_range(-3, 3))
			tree.rotation.y = PI/4
			tree.scale *= rng.randf_range(0.7, 1.08)
			add_child(tree)


func _prop(scene: String, point: Vector2, footprint: Vector2, yaw := 0.0, model_scale := 1.0) -> void:
	if scene == MAPLE:
		model_scale *= 1.0 + 0.19 * sin(point.x + point.y)
	footprint *= model_scale
	var body := StaticBody3D.new()
	body.position = Vector3(point.x, 0, point.y)
	body.rotation.y = yaw
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = Vector3(footprint.x, 2, footprint.y)
	collider.position.y = 1
	body.add_child(collider)
	var model := MeshInstance3D.new()
	model.name = "Maple" if scene == MAPLE else scene.capitalize()
	model.mesh = Scenery.prop(scene,posmod(hash(point),3))
	model.scale *= model_scale
	if scene != WALL:
		model.rotation.y = PI/4
	body.add_child(model)
	add_child(body)
