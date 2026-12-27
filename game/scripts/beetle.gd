extends CharacterBody3D
## Ember beetles patrol a short circuit and telegraph each directional lunge.
const MODEL := preload("res://assets/beetle.glb")
const MAX_HP := 44
const REACH := 2.3

var id: String
var home: Vector3
var body: Node3D
var health := MAX_HP
var phase := 0.0
var cooldown := 0.0
var windup := 0.0
var stagger := 0.0
var push := Vector3.ZERO
var aim := Vector3.ZERO
var bar: Sprite3D
var warning: Label3D
var alerted := false


func setup(key: String, start: Vector3, paint: ShaderMaterial) -> void:
	id = key
	position = start
	home = start
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	body = MODEL.instantiate()
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = paint
	add_child(body)
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.68
	shape.position.y = 0.68
	add_child(shape)
	add_to_group("enemies")
	warning = Label3D.new()
	warning.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	warning.pixel_size = 0.075
	warning.font_size = 18
	warning.outline_size = 5
	warning.position.y = 2.8
	warning.no_depth_test = true
	warning.modulate = Color("ffcf74")
	add_child(warning)
	bar = Sprite3D.new()
	bar.position.y = 2.0
	bar.pixel_size = 1.0 / 12.0
	bar.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.no_depth_test = true
	add_child(bar)
	_health_bar()


func _health_bar() -> void:
	var image := Image.create(28, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color("241a36"))
	image.fill_rect(Rect2i(1, 1, ceili(26.0 * health / MAX_HP), 2), Color("ff5d56"))
	bar.texture = ImageTexture.create_from_image(image)
	bar.visible = alerted


func damage(amount: int, away: Vector3) -> bool:
	health = maxi(health - amount, 0)
	if health == 0:
		remove_from_group("enemies")
		queue_free()
		return true
	stagger = 0.23
	push = away.normalized() * 6
	windup = 0
	warning.text = ""
	cooldown = 0.35
	alerted = true
	_health_bar()
	return false


func tick(delta: float, world: Node3D) -> void:
	var target: CharacterBody3D = world.player
	var to_player := target.global_position - global_position
	to_player.y = 0
	var distance := to_player.length()
	if distance > 40:
		return
	var from_home := position - home
	from_home.y = 0
	phase += delta
	cooldown = maxf(0, cooldown - delta)
	stagger = maxf(0, stagger - delta)
	if distance > 13 or from_home.length() > 14:
		alerted = false
	elif distance < 7.5 and from_home.length() < 13:
		alerted = true
	bar.visible = alerted
	body.visible = stagger == 0 or int(stagger * 25) % 2 == 0
	velocity = Vector3.ZERO
	if stagger > 0:
		velocity = push
		push = push.move_toward(Vector3.ZERO, delta * 32)
	elif windup > 0:
		windup = maxf(0, windup - delta)
		if windup == 0:
			warning.text = ""
			cooldown = 1.16
			velocity = aim * 6
			if distance <= REACH and aim.dot(to_player.normalized()) > 0.3 \
					and world.clear_path(global_position, target.global_position):
				target.hit(18, aim)
	elif alerted:
		if distance > 1.6:
			velocity = to_player.normalized() * 2.25
		elif cooldown == 0:
			aim = to_player.normalized()
			windup = 0.54
			warning.text = "!"
	else:
		var route := Vector3(1.6 * sin(phase * 0.6), 0, 1.2 * cos(phase * 0.6))
		velocity = (route - from_home).limit_length(1.1)
	if velocity.length_squared() > 0.01 and stagger == 0:
		body.rotation.y = atan2(velocity.x, velocity.z)
	body.position.y = absf(sin(phase * 8)) * velocity.length() * 0.05
	body.scale.y = 0.68 if windup > 0 else 1.0 + 0.06 * sin(phase * 5)
	body.rotation.z = sin(phase * 52) * 0.12 if windup > 0 else 0.0
	var previous := global_position
	move_and_slide()
	var height: float = world.height_at(global_position)
	if is_nan(height):
		global_position = previous
	else:
		global_position.y = height
