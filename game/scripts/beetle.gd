extends CharacterBody3D
## Local attack patterns for both bundled encounters and reviewed enemy profiles.
const MODEL := preload("res://assets/beetle.glb")
const WOLF := preload("res://assets/wolf.glb")
const Woodland := preload("res://scripts/woodland_moves.gd")
var woods: Woodland
const FORMS := {"fox":preload("res://assets/fox.glb"),"bear":preload("res://assets/bear.glb"),
	"deer":preload("res://assets/deer.glb"),"hawk":preload("res://assets/hawk.glb"),
	"bobcat":preload("res://assets/bobcat.glb"),"wolverine":preload("res://assets/wolverine.glb"),
	"beetle":MODEL,"wolf":WOLF,"jack":preload("res://assets/jack.glb"),
	"hart":preload("res://assets/hart.glb"),"kite":preload("res://assets/kite.glb"),
	"toad":preload("res://assets/toad.glb")}
var species := ""
var habitat := ""
var signature := preload("res://scripts/signature.gd").new()
var signature_name := ""
var effect := ""
var hue := Color.WHITE
var moves: Array = []
var hovering := false
const MAX_HP := 44
const REACH := 2.3
const BODY_RADIUS := 0.68
var body_paint: ShaderMaterial
var flash := 0.0

var id: String
var home: Vector3
var body: Node3D
var health := MAX_HP
var max_hp := MAX_HP
var attack := 32
var fanged := false
var wolf := false
var level := 1
var charge := 0.0
var phase := 0.0
var pose := preload("res://scripts/animal_pose.gd").new()
var patrol := RandomNumberGenerator.new()
var waypoint := Vector3.ZERO
var rest := 0.0
var flank_side := 1.0
var burst := 0.0
var heading := Vector3.ZERO
var lane: MeshInstance3D
var cooldown := 0.0
var windup := 0.0
var stagger := 0.0
var push := Vector3.ZERO
var aim := Vector3.ZERO
var bar_height: float
var signal_ring: MeshInstance3D
var contact: MeshInstance3D
static var contact_mesh: CylinderMesh
var ring_paint: StandardMaterial3D
var chilled := 0.0
var venom := 0
var pulses := 0
var poison_clock := 0.0
var alerted := false
var behavior: String
var speed: float
var notice: float
var preparation: float
var recovery: float
var shards: Array[MeshInstance3D] = []


# The roster selects the normal attack family. Wardens use the gate kind from the
# immutable encounter definition. Every sequence ends in an exposed window.
const CHAINS := {
	"bound":["jump","step","jump"],
	"gore":["step","rush","snap"],
	"swoop":["fan","dive","step"],
	"ambush":["burrow","snap","fan"],
	"bite":["snap","jump"],
	"charge":["rush","step","rush"],
	"volley":["fan","step","fan"],
	"ashwing":["dive","fan","dive"],
	"cave":["rush","step","rush","jump"],
	"arch":["rush","step","jump","rush"],
	"hole":["burrow","fan","burrow","jump"],
	"grove":["burrow","fan","jump"],
	"lift":["step","rush","step","rush","rush"],
	"well":["fan","dive","burrow","fan"]
}
const DURATIONS := {"snap":0.16,"rush":0.43,"step":0.3,"retreat":0.25,"fan":0.12,"jump":0.46,"burrow":0.64,"dive":0.52}
var pattern := ""
var move := ""
var index := 0
var cycle := 0
var duration := 0.0
var landed := false
var marker: MeshInstance3D
var destination := Vector3.ZERO
var wings: Array[MeshInstance3D] = []
var tough := false
var warden := false
var punished := 0


func setup(key: String, start: Vector3, paint: ShaderMaterial, danger := 1, drops_fangs := false, profile := {}) -> void:
	id = key
	body_paint = paint
	fanged = drops_fangs
	wolf = profile.get("model","wolf" if drops_fangs else "beetle") == "wolf"
	level = danger
	# Recipes predating the catalog keep their original stats and attacks.
	behavior = profile.get("behavior", "charge" if wolf else "bite")
	pattern = behavior
	speed = profile.get("speed", 3.9 if wolf else 2.65)
	notice = profile.get("notice", 10.0 if wolf else 7.5)
	preparation = profile.get("windup", 0.62 if wolf else 0.51)
	recovery = profile.get("recovery", 1.38 if wolf else 0.85)
	max_hp = int(profile.get("hp", 84 if wolf else MAX_HP)) + (level - 1) * (21 if fanged else 14)
	attack = int(profile.get("attack", 46 if wolf else 32)) + (level - 1) * (6 if fanged else 5)
	health = max_hp
	position = start
	home = start
	waypoint = start
	patrol.seed = key.hash()
	flank_side = -1.0 if patrol.randf() < 0.5 else 1.0
	rest = patrol.randf_range(0.05,0.9)
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	species = profile.get("name","Wolf" if wolf else ("Rime beetle" if behavior == "volley" else "Ember beetle"))
	habitat = profile.get("habitat","")
	if profile.has("mesh"):
		effect = profile.effect
		hue = Color(profile.color)
		pattern = profile.model
		moves = profile.sequence
		signature_name = moves[1]
		hovering = signature_name in ["flight","spiral","swarm","wake","eclipse","orbit","lance","hex","flutter"]
	if profile.has("duelist"):
		body = profile.duelist
	elif profile.has("mesh") or profile.has("appearance"):
		body = Node3D.new()
		var shell := MeshInstance3D.new()
		shell.mesh = profile.get("mesh",profile.get("appearance"))
		body.add_child(shell)
	else:
		body = FORMS[profile.get("model", "wolf" if wolf else "beetle")].instantiate()
	if behavior == "volley":
		paint.set_shader_parameter("frost", true)
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = paint
	add_child(body)
	if profile.has("duelist"):
		bar_height = 2.6
	elif behavior in Woodland.CHAINS:
		woods = Woodland.new()
		woods.bind(body)
	else:
		pose.bind(body)
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = BODY_RADIUS
	shape.position.y = 0.68
	add_child(shape)
	add_to_group("enemies")
	signal_ring = MeshInstance3D.new()
	var circle := TorusMesh.new()
	circle.inner_radius = 1.12
	circle.outer_radius = 1.35
	circle.rings = 24
	circle.ring_segments = 6
	signal_ring.mesh = circle
	ring_paint = _glow(Color("ff9b3a"))
	signal_ring.material_override = ring_paint
	signal_ring.position.y = 0.16
	signal_ring.hide()
	add_child(signal_ring)
	# Keep the contact patch on the ground as the body leaps or dives.
	if not contact_mesh:
		contact_mesh = CylinderMesh.new()
		contact_mesh.radial_segments = 12
		contact_mesh.height = .012
		contact_mesh.material = _glow(Color("151939"))
	contact = MeshInstance3D.new()
	contact.name = "GroundShadow"
	contact.mesh = contact_mesh
	contact.position = Vector3(-.22,.047,.08)
	contact.scale = Vector3(1.68,1.,1.36)
	add_child(contact)
	if not profile.has("duelist"):
		bar_height = 3.1 if habitat else (2.32 if wolf else 2.0)
	if behavior == "deer":
		bar_height = 3.95
	elif behavior == "hawk":
		bar_height = 2.13
	elif profile.has("mesh") or profile.has("appearance"):
		# Tall crests and forward-leaning heads need space in the tilted view.
		var shell := body.get_child(0) as MeshInstance3D
		var bounds := shell.get_aabb()
		bar_height = maxf(bar_height,bounds.end.y + 0.35 * maxf(bounds.size.x,bounds.size.z))


func _volley() -> void:
	var spread := [-0.32,0.0,0.32]
	if tough:
		spread = [-0.82,-0.55,-0.28,0.0,0.28,0.55,0.82]
	for angle in spread:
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
		var next: Vector3 = shard.global_position + velocity_dir * (16.0 if tough else 13.5) * delta
		var diff: Vector3 = next - world.player.global_position
		var hit := Vector2(diff.x,diff.z).length() < 0.78 and absf(diff.y-0.9) < 1.35
		var ray := PhysicsRayQueryParameters3D.create(shard.global_position, next, 1)
		if not world.in_town(next) and (habitat.is_empty() or world.habitat_at(next)==habitat) and next.distance_to(global_position) < (30 if warden else 18) and get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			if not hit:
				shard.global_position = next
				continue
			world.player.hit(attack, velocity_dir, self)
		shard.queue_free()
		shards.erase(shard)


func elite(kind: String, arena_guard := true) -> void:
	pattern = kind
	tough = true
	warden = arena_guard and kind != "ashwing"
	if not warden:
		species = "Ashwing"
	max_hp *= 5 if warden else 4
	health = max_hp
	attack += 16 if warden else 10
	scale = Vector3.ONE * (1.55 if warden else 1.3)
	alerted = warden
	notice = 15.0
	if "dive" in CHAINS[pattern]:
		for side in [-1,1]:
			var wing := MeshInstance3D.new()
			var blade := PrismMesh.new()
			blade.size = Vector3(1.45,0.13,0.72)
			wing.mesh = blade
			wing.material_override = _glow(Color("ffbd55"))
			wing.position = Vector3(0.9*side,0.82,0)
			body.add_child(wing)
			wings.append(wing)


static func _glow(color: Color) -> Material:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat


func opening() -> bool:
	return stagger > 0 or cooldown > 0


func reachable() -> bool:
	if health <= 0:
		return false
	if woods and woods.evading(self):
		return false
	if move in ["burrow","dive"] and (windup > 0 or charge > 0):
		return false
	return not (move == "jump" and charge > 0.08)


func _signal() -> void:
	signal_ring.visible = alerted and (opening() or windup > 0 or charge > 0)
	if not signal_ring.visible:
		return
	var radius := 1.0
	if opening():
		ring_paint.albedo_color = Color("50ffce")
		radius += 0.12*sin(phase*13)
	else:
		ring_paint.albedo_color = Color("ff4929") if charge > 0 or windup < 0.15 else Color("ffb134")
		radius += windup * 0.86
	signal_ring.scale = Vector3(radius,0.72,radius)


func _length() -> int:
	if woods:
		return Woodland.CHAINS[behavior].size()
	return (moves.size() if moves else CHAINS[pattern].size()) + (1 if tough and health * 2 <= max_hp else 0)


func _expose(seconds: float) -> void:
	signature.clear()
	index = 0
	cycle += 1
	move = ""
	windup = 0
	charge = 0
	cooldown = seconds
	punished = 0
	body.position.y = 0
	if lane:
		lane.hide()
	if marker:
		marker.hide()


func parried() -> void:
	_expose(1.28 if tough else 1.55)
	stagger = 1.25
	push = -aim * 3


func infuse(crystals: Array, dealt: int, finisher: bool) -> void:
	if dealt<=0 or health<=0:
		return
	if "Rime" in crystals and not tough:
		chilled = 2.0
		if finisher:
			_expose(0.6)
			stagger = 0.6
	if "Venom" in crystals:
		# Hits refresh the dose. Rapid hits must not postpone the next tick.
		if pulses==0:
			poison_clock = 1.0
		venom = maxi(1,roundi(dealt*0.10))
		pulses = 3


func poison_tick(delta: float) -> bool:
	if pulses<=0 or health<=0:
		return false
	poison_clock -= delta
	if poison_clock>0.00001:
		return false
	poison_clock += 1.0
	pulses -= 1
	# Guarded phases still block damage. Poison never interrupts an attack.
	if not reachable() or (tough and not opening()):
		return false
	health = maxi(0,health-venom)
	if not health:
		_die(Vector3.UP)
		return true
	flash = 0.15
	body_paint.set_shader_parameter("impact",Color(0.47,1.0,0.12,0.85))
	return false


func damage(amount: int, away: Vector3, element := "") -> bool:
	if not reachable():
		return false
	var exposed := opening()
	alerted = true
	# A guarded flurry cannot be stun-locked or skipped with over-levelled gear.
	flash = 0.1
	if tough and not exposed:
		body_paint.set_shader_parameter("impact",Color(1.0,0.43,0.02,0.65))
		return false
	body_paint.set_shader_parameter("impact",Color(1,0.94,0.83,0.83))
	if element == "Ember":
		amount += 6 + level
	elif element == "Frost":
		chilled = 1.5
	if not exposed and (windup > 0 or charge > 0):
		amount = maxi(1,amount / 5)
	if tough:
		amount = mini(amount,ceili(max_hp * (0.09 if warden else 0.16)))
	health = maxi(health - amount,0)
	if health == 0:
		_die(away)
		return true
	if exposed:
		punished += 1
		if tough and punished >= 3:
			cooldown = 0
			stagger = 0
			push = Vector3.ZERO
	elif windup == 0 and charge == 0:
		# One strike can catch a patrol, but repeated strikes cannot pin it.
		push = away.normalized() * 3
		stagger = 0.10
	return false


func _die(away: Vector3) -> void:
	body_paint.set_shader_parameter("impact",Color.TRANSPARENT)
	signature.clear()
	remove_from_group("enemies")
	contact.hide()
	collision_layer = 0
	velocity = Vector3.ZERO
	signal_ring.hide()
	if lane:
		lane.hide()
	if marker:
		marker.hide()
	for shard in shards:
		shard.queue_free()
	shards.clear()
	body.visible = true
	var time := 0.78 if tough else 0.5
	var fall := create_tween().set_parallel()
	fall.tween_property(body,"rotation:z",1.58 if away.x > 0 else -1.58,time*0.62).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(body,"position",away.normalized()*0.65 + Vector3.UP*0.3,time*0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall.tween_property(body,"scale",Vector3.ZERO,time*0.48).set_delay(time*0.52)
	var spark := BoxMesh.new()
	spark.size = Vector3.ONE * 0.14
	spark.material = _glow(Color("ffd37a"))
	for i in 10:
		var mote := MeshInstance3D.new()
		mote.mesh = spark
		mote.position = Vector3.UP * 0.65
		add_child(mote)
		var offset := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/10) * (0.8+i%3*0.3)
		fall.tween_property(mote,"position",offset+Vector3.UP*(1+i%4*0.48),time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fall.tween_property(mote,"scale",Vector3.ZERO,time*0.6).set_delay(time*0.4)
	fall.chain().tween_callback(queue_free)


func _mark(radius: float) -> void:
	if not marker:
		marker = MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.87
		ring.outer_radius = 1
		ring.rings = 28
		ring.ring_segments = 6
		marker.mesh = ring
		marker.material_override = _glow(Color("ff603c"))
		add_child(marker)
	marker.visible = true
	marker.scale = Vector3(radius,0.8,radius) / scale.x


func _animal() -> bool:
	return not tough and moves.is_empty() and behavior in ["bite","charge"]


# Show where the wolf has committed. The lane stays fixed while the player dodges.
func _show_lane(length: float) -> void:
	if not lane:
		lane = MeshInstance3D.new()
		lane.mesh = BoxMesh.new()
		lane.material_override = ring_paint
		add_child(lane)
	lane.position = aim*length*0.5 + Vector3.UP*0.15
	lane.rotation.y = atan2(aim.x,aim.z)
	lane.scale = Vector3(0.19,0.08,length)
	lane.show()


func _windup(to_player: Vector3, world: Node3D) -> void:
	if woods:
		woods.prepare(self,to_player,world)
		return
	var sequence: Array = moves if moves else CHAINS[pattern]
	move = sequence[index] if index < sequence.size() else ("rush" if wolf else "dive")
	if _animal() and cycle%2 == 1:
		# The return pass becomes a pounce. Beetles reverse the bite/leap order.
		if wolf and index == 2:
			move = "jump"
		elif not wolf:
			move = "jump" if index == 0 else "snap"
	aim = to_player.normalized() if to_player.length() > 0.01 else Vector3.FORWARD
	landed = false
	body.rotation.y = atan2(aim.x,aim.z)
	var quicker := minf(0.14,maxi(0,level-1)*0.009)
	var first := index == 0
	windup = maxf(0.26,(preparation if first else 0.45) - quicker)
	if move == signature_name:
		windup = maxf(0.56,preparation+0.11-quicker)
		duration = signature.prepare(self,move,aim,to_player.length(),hue,world)
		return
	duration = DURATIONS[move]
	match move:
		"retreat":
			aim = -aim
			windup = 0.14
		"step":
			windup = 0.12
			aim = aim.rotated(Vector3.UP,1.35 if cycle%2 == 0 else -1.35)
		"rush":
			if tough:
				duration = clampf((to_player.length()+2.3)/23.0,0.22,1.22)
			elif _animal():
				duration = clampf((to_player.length()+2.1)/17.0,0.25,0.55)
				_show_lane(17.0*duration)
		"jump","burrow","dive":
			windup = maxf(windup,0.44 if move == "jump" else 0.59)
			var limit := 28.0 if warden else 11.0
			destination = position + to_player.limit_length(limit)
			var floor_y: float = world.height_at(get_parent().to_global(destination))
			if is_nan(floor_y):
				destination = position
			else:
				destination.y = floor_y - get_parent().global_position.y
			_mark(impact_radius())
			marker.position = (destination-position+Vector3.UP*0.18)/scale.x


func impact_radius() -> float:
	if move=="crush":
		return 3.85
	return 3.3 if tough else 2.45


func signature_hit(target: CharacterBody3D, direction: Vector3) -> void:
	if landed or target.invulnerable > 0 or not target.controls_enabled:
		return
	var hp: int = target.journey.health
	target.hit(attack,direction,null,true)
	if target.journey.health >= hp or not target.controls_enabled:
		return
	landed = true
	if effect == "rebloom":
		health = mini(max_hp,health+ceili(max_hp*0.22))
	else:
		target.affliction(effect,direction)


func _finish() -> void:
	signature.clear()
	if lane:
		lane.hide()
	if marker:
		marker.hide()
	body.position.y = 0
	move = ""
	index += 1
	if index >= _length():
		_expose(recovery if woods else (1.05 if tough else clampf(recovery,0.78,1.15)))


func _perform(delta: float, world: Node3D, offset: Vector3) -> void:
	var target: CharacterBody3D = world.player
	if woods:
		woods.perform(self,delta,world,offset)
		return
	var fraction := minf(1.0,1.0 - (charge-delta)/duration)
	var distance := offset.length()
	var hit := false
	match move:
		"step","retreat": velocity = aim * 13
		"fan":
			if not landed:
				_volley()
				landed = true
		"snap","rush":
			var rush := move == "rush"
			velocity = aim * ((23.0 if tough else 17.0) if rush else 6.0)
			hit = distance <= (2.05 if rush else REACH) and aim.dot(offset.normalized()) > 0.15
		"jump","burrow","dive":
			velocity = (destination-position) / maxf(delta,charge)
			velocity.y = 0
			if move == "jump":
				body.position.y = 3.0*sin(fraction*PI)
			elif move == "dive":
				body.position.y = 4.3*(1.0-fraction*fraction)
			else:
				body.position.y = -1.8 if fraction < 0.78 else -1.8*(1.0-fraction)/0.22

		_:
			if move == signature_name:
				signature.tick(delta,self,world)
				body.rotation.y = atan2(aim.x,aim.z)+TAU*fraction
				body.position.y = sin(PI*fraction)*0.51
	charge = maxf(0,charge-delta)
	if hit and not landed and world.clear_path(global_position,target.global_position):
		landed = true
		var direction := offset.normalized() if distance > 0.01 else aim
		target.hit(attack,direction,self)
	if charge == 0 and not opening() and move not in ["jump","burrow","dive"]:
		_finish()


func _land(world: Node3D) -> void:
	# Resolve the impact at the accepted position after collisions and water checks.
	var offset: Vector3 = world.player.global_position-global_position
	offset.y = 0
	if offset.length() <= impact_radius() and world.clear_path(global_position,world.player.global_position):
		world.player.hit(attack,offset.normalized() if offset else aim,null,true)
	_finish()


func _patrol(delta: float, homeward: Vector3) -> Vector3:
	if homeward.length() > 5:
		waypoint = home
		rest = 0
	if rest > 0:
		rest -= delta
		if rest <= 0:
			var reach := patrol.randf_range(2.4,4.8) if wolf or woods else patrol.randf_range(0.9,2.6)
			waypoint = home + Vector3.RIGHT.rotated(Vector3.UP,patrol.randf()*TAU)*reach
		return Vector3.ZERO
	var path := waypoint-position
	path.y = 0
	if path.length() < 0.18:
		rest = patrol.randf_range(0.45,1.7)
		return Vector3.ZERO
	return path.limit_length(speed*0.66)


func _pursue(delta: float, offset: Vector3) -> Vector3:
	# Flank in straight runs. Each scuttle locks its direction and has a short pause.
	burst -= delta
	if burst <= 0:
		heading = offset.normalized().rotated(Vector3.UP,flank_side*(0.55 if wolf else 0.72))
		flank_side *= -1
		burst = 0.44 if wolf else 0.34
	if not wolf and burst < 0.09:
		return Vector3.ZERO
	return heading*speed*(1.85 if wolf else 2.45)


func tick(delta: float, world: Node3D, safe := false) -> void:
	if health <= 0:
		return
	if flash>0:
		flash = maxf(0,flash-delta)
		if flash==0:
			body_paint.set_shader_parameter("impact",Color.TRANSPARENT)
	if safe:
		for shard in shards:
			shard.queue_free()
		shards.clear()
	elif not shards.is_empty():
		_fly(delta,world)
		if world.respawn:
			return
	var target: CharacterBody3D = world.player
	var offset := target.global_position-global_position
	offset.y = 0
	var distance := offset.length()
	var homeward := home-position
	homeward.y = 0
	if distance > 40 and not alerted:
		return
	phase += delta
	chilled = maxf(0,chilled-delta)
	cooldown = maxf(0,cooldown-delta)
	stagger = maxf(0,stagger-delta)
	var outside: bool = not habitat.is_empty() and distance < 23 and world.habitat_at(target.global_position) != habitat
	if safe or (not warden and (outside or distance > (21 if tough else 16) or homeward.length() > (23 if tough else 17))):
		if alerted:
			_expose(0)
			stagger = 0
			alerted = false
			waypoint = home
			rest = 0
			burst = 0
	elif distance < notice and homeward.length() < 14:
		alerted = true
	body.visible = true
	velocity = Vector3.ZERO
	if stagger > 0:
		velocity = push
		push = push.move_toward(Vector3.ZERO,delta*32)
	elif charge > 0:
		_perform(delta,world,offset)
	elif windup > 0:
		windup = maxf(0,windup-delta)
		if move == "dive":
			body.position.y = minf(4.3,body.position.y+delta*12)
		elif move == "burrow":
			body.position.y = maxf(-1.8,body.position.y-delta*8)
		if windup == 0:
			if lane:
				lane.hide()
			charge = duration
	elif cooldown > 0:
		if pattern == "volley" and distance < 4.0:
			velocity = -offset.normalized()*speed
	elif alerted:
		var range_limit := 10.0 if behavior in ["volley","swoop","ambush","bound"] else (6.5 if wolf else 2.0)
		if woods:
			range_limit = Woodland.RANGE[behavior]
		if _animal() and not wolf and cycle%2 == 1:
			range_limit = 5.0
		if moves:
			range_limit = {"snap":2.25,"rush":7.6}.get(moves[0],9.5)
		var approach := index == 1 and signature_name in ["shell","wheel","cleave","burst"] and distance > 3.65
		if not approach and (tough or index > 0 or distance <= range_limit):
			_windup(offset,world)
			burst = 0
		elif woods:
			velocity = woods.approach(self,delta,offset)
		elif _animal():
			velocity = _pursue(delta,offset)
		else:
			var flank := offset.normalized().rotated(Vector3.UP, sin(phase*6)*0.4)
			velocity = flank * (speed * 1.75)
	else:
		velocity = _patrol(delta,homeward)
	if velocity.length_squared() > 0.01 and stagger == 0:
		var facing := atan2(velocity.x,velocity.z)
		body.rotation.y = facing if charge > 0 else lerp_angle(body.rotation.y,facing,minf(1,delta*15))
	if hovering and windup == 0 and charge == 0:
		body.position.y = sin(phase*4)*0.14
	if not woods:
		body.scale.y = 0.68 if windup > 0 else 1.0 + 0.06*sin(phase*5)
		body.rotation.z = sin(phase*52)*0.12 if windup > 0 else 0.0
	for wing in wings:
		wing.rotation.z = signf(wing.position.x)*sin(phase*30)*0.65
	if chilled > 0 and not tough and charge == 0:
		velocity *= 0.52
	var previous := global_position
	move_and_slide()
	var height: float = world.height_at(global_position)
	if is_nan(height) or world.in_town(global_position) or (not habitat.is_empty() and world.habitat_at(global_position) != habitat):
		global_position = previous
	else:
		global_position.y = height
	var travel := Vector2(global_position.x-previous.x,global_position.z-previous.z).length()
	if not alerted and velocity.length_squared() > 0.1 and travel < delta*0.08:
		rest = 0.25
	if move in ["jump","burrow","dive","stoop","crush"] and windup == 0 and charge == 0:
		_land(world)
	_signal()
	contact.visible = body.position.y>-.6
	var size := 1.-.38*smoothstep(.35,4.,body.position.y)
	contact.scale = Vector3(1.68*size,1.,1.36*size)
	if woods:
		woods.animate(self,delta,travel)
	else:
		pose.animate(delta,travel,phase,move,windup > 0,alerted)
	if marker and marker.visible:
		marker.position = (destination-position+Vector3.UP*0.18)/scale.x
