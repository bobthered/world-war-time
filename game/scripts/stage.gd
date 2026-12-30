extends Node3D

var paint := ShaderMaterial.new()
var shadow_ink: ShaderMaterial


func _layout() -> void:
	var viewport := get_viewport().get_visible_rect().size
	$Interface.offset = ((viewport-Vector2(640,480))*0.5).floor()
	$Interface/Backdrop.position = -$Interface.offset
	$Interface/Backdrop.size = viewport
	# Keep the scale and the phase of the pixel grid when extending either axis.
	$Camera.size = viewport.y/$Camera.pixels_per_metre


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()
	if not OS.has_feature("web"):
		get_window().min_size = Vector2i(640, 480)
	$Interface/Backdrop/Close.pressed.connect(_toggle_diagnostics)
	paint.shader = preload("res://assets/paint.gdshader")
	var lamps := _lamps()
	paint.set_shader_parameter("lamp_count", lamps.size())
	if not lamps.is_empty():
		paint.set_shader_parameter("lamps", PackedVector2Array(lamps))
	var fabric := paint.duplicate()
	fabric.set_shader_parameter("is_player", true)
	for mesh in find_children("*", "MeshInstance3D", true, false):
		if mesh.material_override != null:
			continue
		mesh.material_override = fabric if $Player.is_ancestor_of(mesh) else paint

	if DisplayServer.get_name() != "headless":
		shadow_ink = $Player/Traveler.add_ground_shadow($Player.global_position.y)


func _lamps() -> Array:
	return []


func _process(_delta: float) -> void:
	if shadow_ink:
		shadow_ink.set_shader_parameter("floor_y",$Player.global_position.y)
	paint.set_shader_parameter("traveler", $Player.global_position + Vector3.UP * 0.93)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_F2:
		_toggle_diagnostics()


func _toggle_diagnostics() -> void:
	$Interface/Backdrop.visible = not $Interface/Backdrop.visible
	$Player.controls_enabled = not $Interface/Backdrop.visible
