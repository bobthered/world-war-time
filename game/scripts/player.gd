extends CharacterBody3D

signal moved(previous: Vector3)
signal strike(start: float, finish: float)
signal interact
signal primary
signal fallen
signal revived
signal defense_feedback(text: String)
signal parry_landed

const Knight := preload("res://scripts/knight.gd")
const SPEED := 5.35
const SPRINT_SPEED := 15.5
const SWING_SCALE := 0.60
const ROLL_DURATION := 0.42
const ROLL_SPEED := 19.0
const Journey := preload("res://scripts/journey.gd")
const Training := Journey.Training
const INPUT_WINDOW := 0.16
var buffered := ""
var buffer_time := 0.0
var counter_time := 0.0
var attack_reach := 3.45
var struck := {}
var swing_weapon := -1
var element := ""
var sockets := []
var arced := false
# Full-speed animation rates in footsteps per second. Kept out of the journey.
const WALK_CADENCE := 3.6
const SPRINT_CADENCE := 5.6
var walk_cadence := WALK_CADENCE
var sprint_cadence := SPRINT_CADENCE
var sprinting := false
var sliding := false
var reaction := 0.0
var move_blend := 0.0
var stride := 0.0
var controls_enabled := true
var journey: Journey
var direction := Vector3(1, 0, 1).normalized()
var roll_time := 0.0
var swing_time := 0.0
var swing_length := 0.0
# This part of the animation can be interrupted immediately by another input.
const FOLLOW_THROUGH := .075
var follow_time := 0.0
var invulnerable := 0.0
var recovery := 0.0
var impulse := Vector3.ZERO
var exhausted := false
var auto_run := false
var snared := 0.0
var frost := 0.0
var scorched := 0.0
const HEAT_GRACE := 1.0
const HEAT_PERIOD := 0.75
var traction_loss := 0.0
var glide := Vector3.ZERO
var heat_time := 0.0
var burning := false
var idle := 0.0
var chopping := false
var guarding := false
var guard_blend := 0.0
var wait_for_release := false
var parry_time := 0.0
var guard_delay := 0.0
var combo := 0
const LINK_WINDOW := 0.20
var chain_time := 0.0
var chain_length := 0.0
var swing_power := 0
var slash := ImmediateMesh.new()
var edge := StandardMaterial3D.new()
var trail: MeshInstance3D

@export var camera: Camera3D
@onready var model: Knight = $Traveler
var fishing := false


func refresh_armor() -> void:
	model.armor(journey)
	_pose(0,false)


func equip(data: Journey) -> void:
	journey = data
	if not trail:
		trail = MeshInstance3D.new()
		trail.mesh = slash
		edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		edge.cull_mode = BaseMaterial3D.CULL_DISABLED
		edge.vertex_color_use_as_albedo = true
		edge.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		edge.vertex_color_is_srgb = true
		trail.material_override = edge
		add_child(trail)
	model.armor(journey)
	model.rotation.y = journey.yaw
	direction = Vector3(sin(journey.yaw), 0, cos(journey.yaw))
	stop_action()


func clear_buffer() -> void:
	buffered = ""
	buffer_time = 0


func stop_action() -> void:
	fishing = false
	clear_buffer()
	counter_time = 0
	wait_for_release = false
	guarding = false
	guard_blend = 0
	parry_time = 0
	guard_delay = 0
	combo = 0
	struck.clear()
	chain_time = 0
	roll_time = 0
	swing_time = 0
	follow_time = 0
	chopping = false
	impulse = Vector3.ZERO
	invulnerable = 0
	recovery = 0
	exhausted = false
	auto_run = false
	sprinting = false
	sliding = false
	reaction = 0
	move_blend = 0
	stride = 0
	snared = 0
	frost = 0
	scorched = 0
	traction_loss = 0
	glide = Vector3.ZERO
	heat_time = 0
	burning = false
	model.visible = true
	_pose(0, false)


func _spend(cost: float) -> bool:
	if journey.cheats.free_stamina:
		return true
	if journey.stamina < cost:
		return false
	journey.stamina -= cost
	recovery = 0.38 - journey.training.effect(Training.RECOVER)/1000.0
	return true


func swing_duration(item: Dictionary) -> float:
	return item.ms * SWING_SCALE * (1.0-journey.training.effect(Training.QUICK)/100.0)/1000.0


func link_window() -> float:
	return LINK_WINDOW + journey.training.effect(Training.TIMING)/1000.0


func link_ready() -> bool:
	return swing_time <= 0 and chain_time > 0 and chain_time <= link_window() and combo in [1,2]


func next_strike() -> int:
	if swing_time > 0:
		return combo
	return combo+1 if link_ready() else 1


func reach_for(step: int) -> float:
	var extra := 0
	if step == 2:
		extra = journey.training.effect(Training.LUNGE)
	elif step == 3:
		extra = journey.training.effect(Training.SPIN)
	return Journey.Inventory.reach(journey.inventory.held()) * (1.32 if step == 2 else 1.0) + extra/100.0


# Shared by the trail and the swept hit test. Angles run continuously
# through the spin so the last segment across +/- PI cannot get lost.
static func blade_angle(step: int, t: float) -> float:
	if step==3:
		return TAU*smoothstep(0.04,0.94,t)
	return lerpf(-1.7,1.45,smoothstep(0.13,0.72,t))


func touches(diff: Vector3, radius: float, start := 0.0, finish := 1.0) -> bool:
	var step := next_strike()
	var reach := attack_reach if swing_time>0 else reach_for(step)
	if diff.length_squared()>(reach+radius)*(reach+radius):
		return false
	var first := blade_angle(step,start)
	var last := blade_angle(step,finish)
	if step==2:
		# Use the furthest extension reached during this physics step.
		reach *= sin(PI*clampf(0.5,start,finish))
		first = -0.52
		last = 0.52
	var extra := deg_to_rad(journey.training.effect(Training.CLEAVE)*0.5)
	var mid := (first+last)*0.5
	var angle := atan2(diff.x,diff.z)-atan2(direction.x,direction.z)
	var gap := maxf(0,absf(wrapf(angle-mid,-PI,PI))-(last-first)*0.5-extra)
	# Closest point on the swept sector to the enemy's collision disc.
	var distance := diff.length()
	var along := distance*cos(gap)
	var closest := clampf(along,0,reach)
	return distance*distance+closest*(closest-2*along) <= radius*radius+0.0001


func swing(chop := false) -> bool:
	var weapon := journey.inventory.held()
	if swing_time > 0 or (chain_time > 0 and not link_ready() and not chop):
		chain_time = 0
		return false
	if guarding or roll_time > 0 or not _spend(maxi(1,weapon.cost-journey.training.effect(Training.GRIP))):
		return false
	combo = 0 if chop else next_strike()
	chopping = chop
	swing_length = swing_duration(weapon)
	if combo == 2:
		swing_length *= 0.9
	elif combo == 3:
		swing_length *= 1.55
	attack_reach = reach_for(combo)
	struck.clear()
	swing_weapon = journey.weapon
	element = weapon.get("element","")
	# A broken weapon can auto-equip its replacement partway through this swing.
	sockets = weapon.get("sockets",[]).duplicate()
	arced = false
	swing_time = swing_length
	follow_time = 0
	# A quick second beat, then a deliberate pause before committing to the spin.
	chain_length = swing_length + (0.055 if combo == 1 else 0.145) + link_window()
	chain_time = chain_length if combo in [1,2] else 0.0
	var training := journey.training
	var finish := training.effect(Training.FINISH,180)/100.0
	var thrust := training.effect(Training.THRUST,125)/100.0
	var specialty := training.effect(Training.BRAWL if journey.weapon<0 else (Training.SWORD if journey.weapon==0 else Training.AXE))
	swing_power = roundi(journey.power() * [0.0,1.0,thrust,finish][combo] * (1.0+specialty/100.0))
	if not chop and counter_time > 0:
		swing_power = roundi(swing_power*(1.0+training.effect(Training.RIPOSTE)/100.0))
		counter_time = 0
	return true


func hit(amount: int, push: Vector3, attacker: CharacterBody3D = null, ground_attack := false) -> void:
	if invulnerable > 0 or not controls_enabled:
		return
	var training := journey.training
	if not ground_attack and guarding and direction.dot(-push.normalized()) > 0.35:
		if parry_time > 0:
			parry_time = 0
			if attacker:
				attacker.parried()
			invulnerable = 0.25+training.effect(Training.COUNTER)/1000.0
			journey.restore_stamina(12+training.effect(Training.FOCUS))
			if training.learned(Training.RIPOSTE):
				counter_time = 1.1+training.effect(Training.REVERSAL)/1000.0
			journey.heal(training.effect(Training.WIND)+roundi(journey.max_health()*training.effect(Training.MEND)/100.0))
			defense_feedback.emit("Parry!   Strike now")
			parry_landed.emit()
			return
		if _spend(training.effect(Training.BRACE,22)):
			invulnerable = 0.22
			impulse = push.normalized() * 3 * (1.0-training.effect(Training.ANCHOR)/100.0)
			defense_feedback.emit("Blocked")
			return
		guarding = false
		guard_delay = 0.8*(1.0-training.effect(Training.BREAKER)/100.0)
		defense_feedback.emit("Guard broken")
	# Keep successful blocks and parries available for timing tests.
	if journey.cheats.no_damage:
		return
	chain_time = 0
	clear_buffer()
	var reduction := training.effect(Training.WARD) if ground_attack else 0
	if journey.armored:
		reduction += training.effect(Training.PLATE)
	if training.learned(Training.WALL) and journey.inventory.shield_defense():
		reduction += training.effect(Training.WALL)
	if journey.health*10 < journey.max_health()*3:
		reduction += training.effect(Training.SHELTER)
	var damage := roundi((amount-journey.defense())*(1.0-reduction/100.0)/(1.+journey.echoes.boost(Journey.Echoes.DEFENSE)))
	journey.health = maxi(0, journey.health - maxi(1,damage))
	follow_time = 0
	reaction = .24
	invulnerable = 0.95+training.effect(Training.REBOUND)/1000.0
	impulse = push.normalized() * 7.5*(1.0-training.effect(Training.GRIT)/100.0)
	if journey.health == 0:
		_lethal()


func _lethal() -> void:
	if journey.second_wind(randf()):
		invulnerable = 1.6
		heat_time = 0
		burning = false
		defense_feedback.emit("Second Wind   •   25% HP")
		revived.emit()
	else:
		fallen.emit()


func affliction(effect: String, push: Vector3) -> void:
	# Only an unavoided signature can apply its effect. A roll stays available.
	match effect:
		"snare": snared = 1.45*(1.0-journey.training.effect(Training.ESCAPE)/100.0)
		"gust": impulse = push*19
		"chill": frost = 2.4*(1.0-journey.training.effect(Training.FLOW)/100.0)
		"siphon":
			if not journey.cheats.free_stamina:
				journey.stamina = maxf(0,journey.stamina-27)
		"ignition": scorched = 2.5*(1.0-journey.training.effect(Training.PURIFY)/100.0)
		"gravity": impulse = -push*15
		"rupture":
			guarding = false
			guard_delay = 1.6*(1.0-journey.training.effect(Training.BREAKER)/100.0)
			parry_time = 0


func _actions(delta: float, walking: bool) -> float:
	var was_running := sprinting
	sprinting = false
	reaction = maxf(reaction-delta,0.0)
	follow_time = maxf(follow_time-delta,0.0)
	snared = maxf(0,snared-delta)
	frost = maxf(0,frost-delta)
	if scorched > 0:
		var previous := scorched
		scorched = maxf(0,scorched-delta)
		if roll_time > 0:
			scorched = 0
		elif not journey.cheats.no_damage and floori(previous) != floori(scorched):
			journey.health = maxi(1,journey.health-6)
	if not Input.is_action_pressed("interact") and not Input.is_action_pressed("attack") and not Input.is_action_just_pressed("attack"):
		wait_for_release = false
	counter_time = maxf(0,counter_time-delta)
	buffer_time -= delta
	if buffer_time <= 0:
		buffered = ""
	if Input.is_action_just_pressed("sprint"):
		auto_run = not auto_run
	if Input.is_action_just_pressed("roll"):
		buffered = "roll"
		buffer_time = INPUT_WINDOW
	elif Input.is_action_just_pressed("attack") and not wait_for_release and buffered != "roll":
		# Early taps invalidate the link and never queue a higher-damage swing.
		if chain_time > 0 and not link_ready():
			chain_time = 0
			defense_feedback.emit("Too early")
		elif roll_time == 0 and (swing_time == 0 or chopping):
			buffered = "attack"
			buffer_time = INPUT_WINDOW
	invulnerable = maxf(0, invulnerable - delta)
	recovery = maxf(0, recovery - delta)
	guard_delay = maxf(0, guard_delay - delta)
	parry_time = maxf(0, parry_time - delta)
	roll_time = maxf(0, roll_time - delta)
	if swing_time > 0:
		var start := 1.0-swing_time/swing_length
		var finish := minf(1.0,start+delta/swing_length)
		if chopping:
			if start<0.45 and finish>=0.45:
				strike.emit(start,finish)
		else:
			var first := 0.04 if combo==3 else (0.10 if combo==2 else 0.13)
			var last := 0.94 if combo==3 else (0.85 if combo==2 else 0.72)
			if start<last and finish>=first:
				strike.emit(maxf(start,first),minf(finish,last))
			if finish>=last and struck.is_empty():
				chain_time = 0
		swing_time = maxf(0, swing_time - delta)
		if swing_time == 0:
			if combo in [1,2] and not chopping:
				follow_time = maxf(0,FOLLOW_THROUGH+swing_length*(1.0-start)-delta)
			chopping = false
	# A dodge can cancel only the recovery after contact. It cannot skip a hit.
	var training := journey.training
	var roll_cost := training.effect(Training.ROLL,23)
	if buffered == "roll" and roll_time == 0 and swing_time <= swing_length*0.45 and _spend(roll_cost):
		chain_time = 0
		# Sprint dodges slide feet first. Both use the same collision and cost.
		sliding = walking and (was_running or ((auto_run or Input.is_action_pressed("stick_sprint")) and not exhausted))
		roll_time = ROLL_DURATION
		snared = 0
		scorched = 0
		swing_time = 0
		chopping = false
		invulnerable = maxf(invulnerable,0.33)
		clear_buffer()
	guarding = roll_time == 0 and swing_time == 0 and Input.is_action_pressed("guard") and _spend((5-training.effect(Training.STEADY))*delta)
	if guarding or roll_time>0:
		follow_time = 0
	if guarding:
		chain_time = 0
		clear_buffer()
		if Input.is_action_just_pressed("guard") and guard_delay == 0:
			parry_time = training.effect(Training.PARRY,170)/1000.0
			guard_delay = 0.64-training.effect(Training.RESET)/1000.0
		return 0.94*(1.0+training.effect(Training.GUARD_STEP)/100.0)
	parry_time = 0
	if roll_time == 0 and swing_time == 0:
		if Input.is_action_just_pressed("interact") and not wait_for_release:
			interact.emit()
			if not controls_enabled:
				return 0
		elif buffered == "attack" and not wait_for_release:
			clear_buffer()
			primary.emit()
			if not controls_enabled:
				return 0
	chain_time = maxf(0, chain_time - delta)
	if roll_time > 0:
		return ROLL_SPEED*(1.0+training.effect(Training.DRIVE)/100.0)
	if journey.cheats.free_stamina or journey.stamina >= 53:
		exhausted = false
	if walking and (auto_run or Input.is_action_pressed("stick_sprint")) and not exhausted and swing_time <= 0:
		var drain := training.effect(Training.PACE,10)*delta
		if journey.cheats.free_stamina or (journey.stamina >= roll_cost + drain and _spend(drain)):
			sprinting = true
			return SPRINT_SPEED*journey.pace()*(1.0+training.effect(Training.STRIDE)/100.0)
		exhausted = true
	if recovery <= 0 and frost <= 0:
		journey.restore_stamina(delta*(training.effect(Training.BREATH,32)+journey.max_stamina()*training.effect(Training.RESERVE)/100.0))
	return 2.6 if swing_time > 0 else SPEED*journey.pace()*(1.0+training.effect(Training.DASH)/100.0)


# Ground heat has its own clock. It never grants combat immunity or
# knocks the player back into a vent. Leaving it ends the burn immediately.
func terrain_tick(delta: float, surface: Vector2) -> void:
	traction_loss = clampf(surface.x,0,1)
	if surface.y==0 or journey.cheats.no_damage:
		heat_time = 0
		burning = false
		return
	heat_time += delta
	if heat_time+0.000001 >= (HEAT_PERIOD if burning else HEAT_GRACE):
		heat_time -= HEAT_PERIOD if burning else HEAT_GRACE
		burning = true
		var ward := journey.training.effect(Training.WARD)
		var amount := ceili(journey.max_health()*0.12*(1.0-ward/100.0))
		journey.health = maxi(0,journey.health-amount)
		if journey.health==0:
			_lethal()


func ground_velocity(requested: Vector3, delta: float) -> Vector3:
	if roll_time>0:
		glide = Vector3.ZERO
		return requested
	if traction_loss<=0.01:
		glide = requested
	else:
		# About half a second to coast to a stop at walking speed.
		var rate := 10.0 if requested.is_zero_approx() else 17.0
		glide = glide.move_toward(requested,delta*rate/maxf(0.01,traction_loss*traction_loss))
	return glide


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = Vector3.ZERO
	if input or journey:
		# Rotate the movement axes with the view, keeping speed on the ground plane.
		var right := camera.global_basis.x
		var down := right.cross(Vector3.UP)
		if input and roll_time == 0 and swing_time == 0:
			direction = (right * input.x + down * input.y).normalized()
			model.rotation.y = atan2(direction.x, direction.z)
		var speed := SPEED
		if journey:
			if not controls_enabled:
				return
			speed = _actions(delta, input != Vector2.ZERO)
			if snared > 0 and roll_time <= 0:
				speed *= 0.46
			if not controls_enabled:
				return
			if roll_time > 0:
				input = Vector2(direction.dot(right), direction.dot(down))
			else:
				speed *= journey.cheats.speed
		velocity = ground_velocity((right * input.x + down * input.y) * speed,delta) + impulse
		impulse = impulse.move_toward(Vector3.ZERO, 42 * delta)
	var previous := position
	move_and_slide()
	if traction_loss>0:
		for i in get_slide_collision_count():
			var normal := get_slide_collision(i).get_normal()
			normal.y = 0
			normal = normal.normalized()
			if glide.dot(normal)<0:
				glide = glide.slide(normal)
	if previous != position:
		moved.emit(previous)

	var distance := get_position_delta().length()
	var walking := distance > .0001 and roll_time <= 0 and not input.is_zero_approx()
	move_blend = move_toward(move_blend,1.0 if walking else 0.0,delta*20.0)
	if walking:
		# Partial stick or obstruction slows the cycle. Speed boosts never
		# turn a walk into a sprint or push the rate past its setting.
		var elapsed := minf(delta, distance / (SPRINT_SPEED if sprinting else SPEED))
		stride = advance_stride(stride,elapsed,sprinting)
	elif move_blend==0:
		stride = 0.0
	_pose(delta,move_blend>0)


func advance_stride(phase: float, elapsed: float, run: bool) -> float:
	# Each full rotation of the leg cycle contains two footfalls.
	return fmod(phase + PI * elapsed * (sprint_cadence if run else walk_cadence), TAU)


func _pose(delta: float, walking: bool) -> void:
	idle += delta
	var breath := sin(idle*3.6)
	var weapon := journey.weapon if journey else -1
	var shield := journey != null and journey.inventory.shield_defense() > 0
	model.rotation = Vector3(0,atan2(direction.x,direction.z),0)
	guard_blend = move_toward(guard_blend,1.0 if guarding else 0.0,delta*11)
	model.pose(stride,breath,walking,sprinting,smoothstep(0,1,guard_blend),weapon,shield,fishing,move_blend)
	if not journey:
		return
	model.visible = reaction>0 or invulnerable < 0.3 or roll_time > 0 or int(invulnerable * 16) % 3 != 0
	if slash.get_surface_count() > 0:
		slash.clear_surfaces()
	if roll_time > 0:
		model.evade(1.0-roll_time/ROLL_DURATION,sliding)
	elif swing_time > 0 or (follow_time>0 and weapon==swing_weapon):
		var t := 1.0 - swing_time / swing_length
		var angle := blade_angle(combo,t)
		var pose_time := t
		if combo in [1,2] and not chopping:
			# Keep the strike frame intact. Let the shoulder and elbow settle
			# after the active hit instead of snapping back to idle.
			var contact := .72 if combo==1 else .56
			if t>contact:
				var elapsed := swing_length*(t-contact)
				if swing_time==0:
					elapsed += FOLLOW_THROUGH-follow_time
				pose_time = lerpf(contact,1,elapsed/(swing_length*(1-contact)+FOLLOW_THROUGH))
		model.attack(combo,pose_time,angle,chopping,swing_weapon<0)
		if combo == 3:
			model.rotation.y += angle
		if not chopping and t > (0.04 if combo==3 else 0.10) and t < 0.95:
			_sweep(t)
	elif reaction>0:
		model.recoil(sin(PI*pow(clampf(1.0-reaction/.24,0,1),.6)))


# Trace the leading edge of the weapon in the same plane as the melee hit.
func _sweep(t: float) -> void:
	var yaw := atan2(direction.x,direction.z)
	var tint := Color("b2c5e4") if swing_weapon==0 else Color("ffd5a3")
	if swing_weapon<0:
		tint = Color("f1dabf")
	if sockets:
		var crystal := Journey.Inventory.Crystals.TYPES.find(sockets[(combo-1)%sockets.size()])
		tint = Color(Journey.Inventory.Crystals.COLORS[crystal])
	elif element:
		tint = {"Ember":Color("ff7036"),"Frost":Color("84daff"),"Storm":Color("c79afe")}[element]
	elif combo == 3:
		tint = Color("ff5381")
	slash.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var fade := smoothstep(.08,.24,t)*(1-smoothstep(.64,.94,t))
	var opacity := (.38 if swing_weapon<0 else .81)*fade
	for i in 17:
		var f := i/16.0
		var sample_time := t-(1.0-f)*.28
		var a := yaw+blade_angle(combo,sample_time)
		var height := .94+.24*(1.-sin(PI*sample_time))
		var radius := attack_reach
		var width := radius*.68*sin(f*2.38)
		var intensity := sqrt(f)
		if combo==3:
			height = .92
		elif combo==2:
			a = yaw+(f-.5)*.16
			height = .91
			radius *= sin(PI*t)*(1.0-absf(f-.5)*.38)
			width = radius*.72
			intensity = sin(f*PI)
		elif swing_weapon<0:
			height = .9
		var radial := Vector3(sin(a),0,cos(a))
		var tip := radial*radius+Vector3.UP*height
		slash.surface_set_color(Color(tint,.04*opacity))
		slash.surface_add_vertex(tip-radial*width)
		slash.surface_set_color(Color(tint.lerp(Color.WHITE,.62),opacity*intensity))
		slash.surface_add_vertex(tip)
	slash.surface_end()
