extends CharacterBody3D

signal moved(previous: Vector3)

const SPEED := 2.5
var stride := 0.0
var controls_enabled := true

@onready var model: Node3D = $Traveler
@onready var left_leg: Node3D = $Traveler/LeftBoot
@onready var right_leg: Node3D = $Traveler/RightBoot
@onready var cloak: Node3D = $Traveler/Cloak


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = Vector3.ZERO
	if input:
		var camera := get_viewport().get_camera_3d()
		# Rotate the movement axes with the view, keeping speed on the ground plane.
		var right := camera.global_basis.x
		var down := right.cross(Vector3.UP)
		var direction := right * input.x + down * input.y
		model.rotation.y = atan2(direction.x, direction.z)
		# At low FPS a one-pixel camera step can be slower than the player.
		# Keep a margin on screen while still allowing immediate turns back.
		var screen := get_viewport().get_visible_rect()
		var projected := camera.unproject_position(global_position + direction * SPEED * delta)
		var ahead := (projected - screen.get_center()) / screen.size
		if absf(ahead.x) > 0.15 and ahead.x * input.x > 0:
			input.x = 0
		if absf(ahead.y) > 0.15 and ahead.y * input.y > 0:
			input.y = 0
		velocity = (right * input.x + down * input.y) * SPEED
	var previous := position
	move_and_slide()
	if previous != position:
		moved.emit(previous)

	var distance := get_position_delta().length()
	if distance > 0.0001:
		stride = fmod(stride + distance * 5.0, TAU)
	elif not input or is_on_wall():
		stride = 0.0
	left_leg.rotation.x = sin(stride) * 0.65
	right_leg.rotation.x = -left_leg.rotation.x
	model.position.y = absf(sin(stride)) * 0.07
	cloak.rotation.x = absf(sin(stride)) * 0.18
