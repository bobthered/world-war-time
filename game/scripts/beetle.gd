extends CharacterBody3D
## Shared enemy controller. Wolves commit to a long charge, beetles bite up close.
const MODEL := preload("res://assets/beetle.glb")
const WOLF := preload("res://assets/wolf.glb")
const MAX_HP := 44
const REACH := 2.3

var id: String
var home: Vector3
var body: Node3D
var health := MAX_HP
var max_hp := MAX_HP
var attack := 32
var wolf := false
var level := 1
var charge := 0.0
var phase := 0.0
var cooldown := 0.0
var windup := 0.0
var stagger := 0.0
var push := Vector3.ZERO
var aim := Vector3.ZERO
var bar: Sprite3D
var warning: Label3D
var alerted := false


func setup(key: String, start: Vector3, paint: ShaderMaterial, danger := 1, is_wolf := false) -> void:
	id = key
	wolf = is_wolf
	level = danger
	max_hp = (84 if wolf else MAX_HP) + (level - 1) * (21 if wolf else 14)
	attack = (46 if wolf else 32) + (level - 1) * (6 if wolf else 5)
	health = max_hp
	position = start
	home = start
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	body = (WOLF if wolf else MODEL).instantiate()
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
	bar.position.y = 2.32 if wolf else 2.0
	bar.pixel_size = 1.0 / 12.0
	bar.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.no_depth_test = true
	add_child(bar)
	_health_bar()


func _health_bar() -> void:
	var image := Image.create(28, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color("241a36"))
	image.fill_rect(Rect2i(1, 1, ceili(26.0 * health / max_hp), 2), Color("ff5d56"))
	bar.texture = ImageTexture.create_from_image(image)
	bar.visible = alerted


func parried() -> void:
	charge = 0
	windup = 0
	stagger = 1.25
	cooldown = 1.45
	push = -aim * 4
	warning.text = "*"


func damage(amount: int, away: Vector3) -> bool:
	health = maxi(health - amount, 0)
	if health == 0:
		remove_from_group("enemies")
		queue_free()
		return true
	if wolf and (charge > 0 or windup > 0):
		_health_bar()
		return false
	stagger = maxf(stagger, 0.14 if wolf else 0.23)
	push = away.normalized() * 6
	windup = 0
	warning.text = ""
	cooldown = maxf(cooldown, 0.35)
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
	elif distance < (10.0 if wolf else 7.5) and from_home.length() < 13:
		alerted = true
	bar.visible = alerted
	body.visible = stagger == 0 or int(stagger * 25) % 2 == 0
	velocity = Vector3.ZERO
	if stagger > 0:
		velocity = push
		push = push.move_toward(Vector3.ZERO, delta * 32)
	elif charge > 0:
		charge = maxf(0, charge - delta)
		velocity = aim * 12
		if distance <= 1.85 and aim.dot(to_player.normalized()) > 0.25 \
				and world.clear_path(global_position, target.global_position):
			charge = 0
			target.hit(attack, aim, self)
	elif windup > 0:
		windup = maxf(0, windup - delta)
		if windup == 0:
			warning.text = ""
			cooldown = 1.38 if wolf else 0.85
			if wolf:
				charge = 0.44
			elif distance <= REACH and aim.dot(to_player.normalized()) > 0.3 \
					and world.clear_path(global_position, target.global_position):
				target.hit(attack, aim, self)
	elif alerted:
		warning.text = ""
		if distance > (5.2 if wolf and cooldown == 0 else 1.6):
			velocity = to_player.normalized() * (3.9 if wolf else 2.65)
		elif cooldown == 0:
			aim = to_player.normalized()
			body.rotation.y = atan2(aim.x, aim.z)
			windup = (0.62 if wolf else 0.51) - minf(0.18, (level - 1) * 0.01)
			warning.text = "!!" if wolf else "!"
	else:
		warning.text = ""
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
