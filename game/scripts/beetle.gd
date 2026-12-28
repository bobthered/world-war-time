extends CharacterBody3D
## Local attack patterns for both bundled encounters and reviewed enemy profiles.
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
var behavior: String
var speed: float
var notice: float
var preparation: float
var recovery: float
var shards: Array[MeshInstance3D] = []


func setup(key: String, start: Vector3, paint: ShaderMaterial, danger := 1, is_wolf := false, profile := {}) -> void:
	id = key
	wolf = is_wolf
	level = danger
	# Recipes predating the catalog keep their original stats and attacks.
	behavior = profile.get("behavior", "charge" if wolf else "bite")
	speed = profile.get("speed", 3.9 if wolf else 2.65)
	notice = profile.get("notice", 10.0 if wolf else 7.5)
	preparation = profile.get("windup", 0.62 if wolf else 0.51)
	recovery = profile.get("recovery", 1.38 if wolf else 0.85)
	max_hp = int(profile.get("hp", 84 if wolf else MAX_HP)) + (level - 1) * (21 if wolf else 14)
	attack = int(profile.get("attack", 46 if wolf else 32)) + (level - 1) * (6 if wolf else 5)
	health = max_hp
	position = start
	home = start
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	body = (WOLF if profile.get("model", "wolf" if wolf else "beetle") == "wolf" else MODEL).instantiate()
	if behavior == "volley":
		paint.set_shader_parameter("frost", true)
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
	if behavior == "charge" and (charge > 0 or windup > 0):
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


func _volley() -> void:
	for angle in [-0.32, 0.0, 0.32]:
		var shard := MeshInstance3D.new()
		var ice := BoxMesh.new()
		ice.size = Vector3(0.32, 0.32, 0.92)
		var blue := StandardMaterial3D.new()
		blue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		blue.albedo_color = Color("58faff")
		ice.material = blue
		shard.mesh = ice
		add_child(shard)
		shard.top_level = true
		shard.global_position = global_position + Vector3.UP * 0.9
		shard.look_at(shard.global_position + aim.rotated(Vector3.UP, angle))
		shards.append(shard)


func _fly(delta: float, world: Node3D) -> void:
	for shard in shards.duplicate():
		var velocity_dir: Vector3 = -shard.global_basis.z
		var next: Vector3 = shard.global_position + velocity_dir * 11.0 * delta
		var diff: Vector3 = next - world.player.global_position
		var hit := Vector2(diff.x,diff.z).length() < 0.78 and absf(diff.y-0.9) < 1.35
		var ray := PhysicsRayQueryParameters3D.create(shard.global_position, next, 1)
		if next.distance_to(global_position) < 17 and get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			if not hit:
				shard.global_position = next
				continue
			world.player.hit(attack, velocity_dir, self)
		shard.queue_free()
		shards.erase(shard)


func tick(delta: float, world: Node3D) -> void:
	if not shards.is_empty():
		_fly(delta, world)
		if world.respawn:
			return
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
	elif distance < notice and from_home.length() < 13:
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
			cooldown = recovery
			if behavior == "volley":
				_volley()
			elif behavior == "charge":
				charge = 0.44
			elif distance <= REACH and aim.dot(to_player.normalized()) > 0.3 \
					and world.clear_path(global_position, target.global_position):
				target.hit(attack, aim, self)
	elif alerted:
		warning.text = ""
		var ranged := behavior == "volley"
		var range_limit := 9.0 if ranged else (5.2 if behavior == "charge" and cooldown == 0 else 1.6)
		if distance > range_limit:
			velocity = to_player.normalized() * speed
		elif ranged and cooldown > 0 and distance < 5.0 and from_home.length() < 10:
			velocity = -to_player.normalized() * speed
		elif cooldown == 0:
			aim = to_player.normalized()
			body.rotation.y = atan2(aim.x, aim.z)
			windup = preparation - minf(0.18, (level - 1) * 0.01)
			warning.text = "❄" if ranged else ("!!" if behavior == "charge" else "!")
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
