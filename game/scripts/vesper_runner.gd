extends "res://scripts/player.gd"
## Encounter-specific movement. Classic and Broken Hours retain the roll controller.
const RUN := 13.4
const RUSH := 20.5
const TRAVEL := 7.6
const BURST := .15
const REFILL := .72
const LINK := .19
var charges := 2
var recharge := 0.
var lockout := 0.
var dash := 0.
var rush := false
var dash_dir := Vector3.ZERO
var request := 0.
var strike_input := 0.
var dash_held := false
var strike_held := false
var dash_latched := false
var strike_latched := false
var dash_cut := false
var step_phase := 0.
var footfalls := []
var torso: MeshInstance3D
var head: MeshInstance3D
var sash: MeshInstance3D
var thighs := []
var calves := []
var arms := []
var wrists := []


func dress(w, mat: Material) -> void:
	for node in model.get_children():
		if node is MeshInstance3D:
			node.hide()
	model.scale = Vector3.ONE
	torso = w.part(model,"ZTorso",mat,Vector3.UP*.976)
	head = w.part(torso,"ZHead",mat,Vector3(0,.585,.01))
	sash = w.part(torso,"ZSash",mat,Vector3(.18,.066,-.06))
	for i in 2:
		var side := -1. if i==0 else 1.
		var thigh = w.part(model,"ZThigh",mat,Vector3(side*.109,.965,0))
		thighs.append(thigh)
		calves.append(w.part(thigh,"ZShin",mat,Vector3.DOWN*.46))
		var upper = w.part(torso,"ZUpper%d"%i,mat,Vector3(side*.253,.42,0))
		arms.append(upper)
		wrists.append(w.part(upper,"ZFore%d"%i,mat,Vector3.DOWN*.31))
		tools[i].queue_free()
		tools[i] = w.part(hand,["Sabre","Cleaver"][i],mat)
	hand.reparent(wrists[0],false)
	hand.position = Vector3(0,-.321,.014)
	direction = w.point(Vector2(-.58,.82)).normalized()
	_pose(0.,false)


func clear_buffer() -> void:
	super.clear_buffer()
	request = 0.
	strike_input = 0.


func hit(amount: int, push: Vector3, attacker: CharacterBody3D = null, ground_attack := false) -> void:
	# Committing to a dash strike ends evasion early.
	if dash<=0. or dash_cut:
		super.hit(amount,push,attacker,ground_attack)


func _dash(heading: Vector3) -> void:
	dash_dir = heading.normalized() if heading else direction
	direction = dash_dir
	dash = BURST
	charges -= 1
	recharge = REFILL
	lockout = LINK
	request = 0.
	dash_cut = false
	swing_time = 0.
	chain_time = 0.
	guarding = false
	parry_time = 0.
	impulse = Vector3.ZERO
	footfalls.clear()
	footfalls.append([position,0.])


func _input(event: InputEvent) -> void:
	# Preserve a press and release that both arrive before the next tick.
	if get_parent().paused or get_parent().finished:
		return
	if event.is_action_pressed("roll"):
		dash_latched = true
	if event.is_action_pressed("attack"):
		strike_latched = true


func _physics_process(delta: float) -> void:
	if not journey or not torso:
		return
	var world = get_parent()
	if world.paused or world.finished:
		return
	# Capture short presses even during the contact freeze.
	var roll_down := Input.is_action_pressed("roll")
	var strike_down := Input.is_action_pressed("attack")
	if dash_latched or (roll_down and not dash_held):
		request = .14
	if (strike_latched or (strike_down and not strike_held)) and not wait_for_release:
		strike_input = .11
	if not strike_down:
		wait_for_release = false
	dash_held = roll_down
	strike_held = strike_down
	dash_latched = false
	strike_latched = false
	if not controls_enabled:
		return
	for i in range(footfalls.size()-1,-1,-1):
		footfalls[i][1] += delta
		if footfalls[i][1]>.23:
			footfalls.remove_at(i)
	var axis := Input.get_vector("move_left","move_right","move_up","move_down")
	var heading: Vector3 = world.point(axis)
	if Input.is_action_just_pressed("sprint"):
		auto_run = not auto_run
	recharge = maxf(0.,recharge-delta)
	if recharge==0.:
		charges = 2
	lockout = maxf(0.,lockout-delta)
	if request>0 and charges>0 and lockout==0:
		_dash(heading)
	request = maxf(0.,request-delta)
	invulnerable = maxf(0.,invulnerable-delta)
	guard_delay = maxf(0.,guard_delay-delta)
	parry_time = maxf(0.,parry_time-delta)
	recovery = maxf(0.,recovery-delta)
	counter_time = maxf(0.,counter_time-delta)
	chain_time = maxf(0.,chain_time-delta)
	if dash<=0 and swing_time<=0 and axis:
		direction = heading.normalized()
	guarding = dash<=0 and swing_time<=0 and Input.is_action_pressed("guard") and _spend(5.*delta)
	if guarding:
		chain_time = 0.
		if Input.is_action_just_pressed("guard") and guard_delay<=0:
			parry_time = .17
			guard_delay = .64
	else:
		parry_time = 0.
	if strike_input>0. and not guarding and swing_time<=0 and (chain_time<=0. or link_ready()):
		dash_cut = dash>0.
		# On stick release, turn into a nearby target in the forward hemisphere.
		# Held movement and active dashes keep full control of attack direction.
		if not axis and not dash_cut:
			var nearest := INF
			var heading_at_press := direction
			for foe in world.foes:
				var diff: Vector3 = world.point(foe.at)-position
				var gap: float = diff.length()-foe.radius
				if foe.hp>0 and gap<nearest and gap<=reach_for(next_strike()) and diff.dot(heading_at_press)>.0:
					direction = diff.normalized()
					nearest = gap
		primary.emit()
		strike_input = 0.
	strike_input = maxf(0.,strike_input-delta)
	_advance_swing(delta)
	if recovery<=0.:
		journey.restore_stamina(delta*35.)
	rush = Input.is_action_pressed("roll") or auto_run or Input.is_action_pressed("stick_sprint")
	var speed := RUSH if rush else RUN
	if guarding:
		speed = 5.
	elif swing_time>0:
		speed = 7.4
	velocity = heading*speed+impulse
	impulse = impulse.move_toward(Vector3.ZERO,52.*delta)
	var bursting := dash>0.
	if bursting:
		# Integrate the distance curve over this tick, including the last partial tick.
		var a := dash/BURST
		dash = maxf(0.,dash-delta)
		if dash<.00001:
			dash = 0.
		var b := dash/BURST
		velocity = dash_dir*TRAVEL*(a-b)*(.64+.36*(a+b))/delta
	var before := position
	move_and_slide()
	if before!=position:
		moved.emit(before)
	if bursting:
		footfalls.append([position,0.])
	var travel := position.distance_to(before)
	if not bursting:
		step_phase = fmod(step_phase+travel*(1.43 if rush else 1.78),TAU)
	_pose(delta,travel>.001)


func _pose(delta: float, walking: bool) -> void:
	if not torso:
		return
	idle += delta
	var quick := dash>0.
	var step := sin(step_phase) if walking else 0.
	var t := 1.-swing_time/swing_length if swing_time>0 else 0.
	var angle := blade_angle(combo,t) if t>0. and combo!=2 else 0.
	var extend := sin(t*PI)
	var lean := .85 if quick else (.37 if walking else .045)
	var breath := sin(idle*3.7)
	model.rotation.y = atan2(direction.x,direction.z)+(angle if combo==3 else 0.)
	model.position.y = -.17 if quick else (absf(step)*.09 if walking else -.012)
	torso.rotation = Vector3(lean+.22*extend,angle*.34 if combo==1 else step*.26,step*.06)
	torso.position.y = .975+.014*breath
	head.rotation.x = -.62*lean-.19
	head.rotation.y = -.57*torso.rotation.y
	sash.rotation.x = (1.08 if walking else .12)+.18*breath
	sash.rotation.y = .35*step
	for i in 2:
		var side := -1. if i==0 else 1.
		var phase := step*side
		var bend := maxf(0.,cos(step_phase)*side) if walking else 0.
		thighs[i].rotation = Vector3(-.32-.89*phase if walking else -.21+side*.19,0.,side*.16)
		calves[i].rotation.x = .27+1.36*bend if walking else .31
		arms[i].rotation = Vector3(.74*phase if walking else -.14,0.,side*.23)
		wrists[i].rotation.x = -1.18 if walking else -.42
		if quick:
			thighs[i].rotation.x = -.13+side*1.03
			calves[i].rotation.x = .7
			arms[i].rotation.x = .99
			wrists[i].rotation.x = -.43
	if guarding:
		arms[0].rotation = Vector3(-.78,-.05,-.24)
		wrists[0].rotation.x = -1.29
		arms[1].rotation.x = -.9
		wrists[1].rotation.x = -1.63
	elif swing_time>0:
		arms[0].rotation = Vector3(-1.4,angle*.68 if combo==1 else 0.,-.14)
		wrists[0].rotation.x = -.2
		arms[1].rotation.x = .72
	hand.rotation = Vector3(.26,-1.36,0.)
	for i in 3:
		tools[i].visible = journey.weapon==i
