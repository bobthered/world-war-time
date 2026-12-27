extends Node3D

const MAPLE := preload("res://assets/maple.glb")
const ROCK := preload("res://assets/rock.glb")
const LANTERN := preload("res://assets/lantern.glb")
const WALL := preload("res://assets/wall.glb")
const LAMPS := [Vector2(-3, -6), Vector2(3, -6), Vector2(5, 6), Vector2(-5, 9)]
var paint := ShaderMaterial.new()


func _ready() -> void:
	get_window().min_size = Vector2i(640, 480)
	$Interface/Backdrop/Close.pressed.connect(_toggle_diagnostics)
	# Leave both paths open, with a clear view of the starting position.
	for point in [Vector2(-8, -9), Vector2(9, -8), Vector2(-11, 5), Vector2(12, 7),
			Vector2(-12, -12), Vector2(14, -14), Vector2(8, 14), Vector2(-9, 15),
			Vector2(-18, 9), Vector2(18, 1), Vector2(17, 12), Vector2(-18, -5),
			Vector2(-5, -13), Vector2(2, -20), Vector2(11, -18), Vector2(0, 20),
			Vector2(-9, 21), Vector2(16, 23), Vector2(-19, -18), Vector2(20, -10)]:
		_prop(MAPLE, point, Vector2(1.3, 1.3))
	for point in [Vector2(6, -3), Vector2(-5, 4), Vector2(8, 5), Vector2(-9, -3),
			Vector2(-7, 11), Vector2(4, -12), Vector2(-12, 1), Vector2(13, 2)]:
		_prop(ROCK, point, Vector2(2.05, 1.8))
	for point in LAMPS:
		_prop(LANTERN, point, Vector2(1.6, 1.6))
	for side in [-1, 1]:
		for i in range(5, 16, 2):
			_prop(WALL, Vector2(side * i, -6), Vector2(2, 1.2))
		for i in range(-14, 15, 2):
			_prop(WALL, Vector2(i, side * 16), Vector2(2, 1.2))
		for i in range(-16, 17, 2):
			_prop(WALL, Vector2(side * 16, i), Vector2(2, 1.2), PI / 2)

	paint.shader = preload("res://assets/paint.gdshader")
	paint.set_shader_parameter("lamps", PackedVector2Array(LAMPS))
	var fabric := paint.duplicate()
	fabric.set_shader_parameter("is_player", true)
	for mesh in find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = fabric if $Player.is_ancestor_of(mesh) else paint

	var shadow := MeshInstance3D.new()
	shadow.mesh = CylinderMesh.new()
	shadow.mesh.height = 0.01
	shadow.position = Vector3(0.09, 0.1, 0.06)
	shadow.scale = Vector3(1.63, 1, 1.21)
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color("242043")
	shadow.material_override = ink
	$Player.add_child(shadow)


func _process(_delta: float) -> void:
	paint.set_shader_parameter("traveler", $Player.global_position + Vector3.UP * 1.2)


func _prop(scene: PackedScene, point: Vector2, footprint: Vector2, yaw := 0.0) -> void:
	var body := StaticBody3D.new()
	body.position = Vector3(point.x, 0, point.y)
	body.rotation.y = yaw
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = Vector3(footprint.x, 2, footprint.y)
	collider.position.y = 1
	body.add_child(collider)
	var model := scene.instantiate() as Node3D
	if scene == MAPLE:
		model.rotation.y = point.x * 1.75
		model.scale *= 1.0 + 0.19 * sin(point.x + point.y)
	body.add_child(model)
	add_child(body)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_F2:
		_toggle_diagnostics()


func _toggle_diagnostics() -> void:
	$Interface/Backdrop.visible = not $Interface/Backdrop.visible
	$Player.controls_enabled = not $Interface/Backdrop.visible
