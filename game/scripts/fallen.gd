extends "res://scripts/beetle.gd"
## A human opponent. Decisions sample the visible pose, not input or buffered actions.
const Journey := preload("res://scripts/journey.gd")
const Fighter := preload("res://scripts/player.gd")
const Knight := preload("res://scripts/knight.gd")
const Training := Journey.Training
var loadout := Journey.new()
var energy := 0.0
var guard := 0.0
var dodge := 0.0
var reflex := 0.0
var seen_swing := 0.0
var guard_time := 0.0
var stride := 0.0
var facing := Vector3.BACK
var step := 0
var reach := 0.0
var committed := false
var feint := false
var follow := 0
var retreat := 0.0
var pressure := 0.0
var detour := 0.0
var weapon: Dictionary
var arena_duel := false
var sanctuary := false


func summon(key: String, entry: Dictionary, start: Vector3, paint: ShaderMaterial) -> void:
	arena_duel = not entry.arena.is_empty()
	loadout.level = int(entry.level)
	loadout.style = int(entry.style)
	loadout.echoes.ranks = entry.ranks.duplicate()
	loadout.training.restore(entry.training,loadout.level)
	loadout.inventory.weapon = entry.gear[0].duplicate(true)
	loadout.inventory.shield = entry.gear[1].duplicate(true)
	for i in 5:
		loadout._fit(i,entry.gear[i+2])
	weapon = loadout.inventory.held()
	var model := preload("res://assets/traveler.glb").instantiate()
	model.set_script(Knight)
	setup(key,start,paint.duplicate(),loadout.level,false,{"duelist":model,"behavior":"duel","name":"Fallen  •  Lv %d"%loadout.level})
	max_hp = loadout.max_health()
	health = max_hp
	attack = loadout.power()
	energy = loadout.max_stamina()
	speed = Fighter.SPEED*loadout.pace()*(1.+loadout.training.effect(Training.DASH)/100.)
	reach = Journey.Inventory.reach(weapon)
	rest = patrol.randf_range(.55,1.05)
	ready.connect(_dress,CONNECT_ONE_SHOT)


func _dress() -> void:
	body.armor(loadout)
	for part in body.find_children("*","MeshInstance3D",true,false):
		part.material_override.set_shader_parameter("fallen",true)
	body.pose(0,0,false,false,0,loadout.weapon,not loadout.inventory.shield.is_empty())


func reachable() -> bool:
	return health>0 and dodge<=0 and not sanctuary


func parried() -> void:
	super()
	guard = 0
	follow = 0
	energy = maxf(0,energy-24)
	retreat = .35


func damage(amount: int, away: Vector3, element := "") -> bool:
	if not reachable():
		return false
	alerted = true
	if guard>0 and facing.dot(-away.normalized())>.35:
		guard = 0
		if energy>=20:
			energy -= 20
			rest = .05
			follow = 2
			return false
		parried()
	if element=="Ember":
		amount += 6+level
	elif element=="Frost":
		chilled = 1.5
	var resistance := 1.+loadout.echoes.boost(Journey.Echoes.DEFENSE)
	# A weak build can still win by baiting and punishing a whiff.
	var tree := loadout.training
	var reduction := tree.effect(Training.PLATE) if loadout.armored else 0
	if loadout.inventory.shield_defense():
		reduction += tree.effect(Training.WALL)
	if health*10<max_hp*3:
		reduction += tree.effect(Training.SHELTER)
	var armor := loadout.defense()*(.25 if opening() else 1.)
	var dealt := maxi(ceili(amount*.15),roundi((amount-armor)*(1.-reduction*.01)/resistance))
	health = maxi(0,health-dealt)
	if health==0:
		_die(away)
		return true
	pressure = minf(3.,pressure+1.)
	flash = .12
	if windup<=0 and charge<=0 and not opening():
		stagger = .12
		push = away.normalized()*4
		retreat = .27
	return false


func _prepare(which: int, toward: Vector3, bait: bool) -> void:
	step = which
	facing = toward
	aim = facing
	feint = bait
	committed = false
	energy -= maxi(1,weapon.cost-loadout.training.effect(Training.GRIP))
	duration = maxf(.24,weapon.ms*.0006*(1.-loadout.training.effect(Training.QUICK)/100.))
	windup = [.0,.35,.27,.53][step]+duration*.25
	duration *= [1.,1.,.95,1.6][step]
	guard = 0
	follow = 0


func _impact(world, offset: Vector3) -> void:
	var target = world.player
	var tree := loadout.training
	var radius := reach
	if step==2:
		radius = reach*1.32+tree.effect(Training.LUNGE)*.01
	elif step==3:
		radius += tree.effect(Training.SPIN)*.01
	var angle := facing.dot(offset.normalized())
	if offset.length()>radius+.32 or angle<[0.,.12,.80,-1.01][step] or not world.clear_path(global_position,target.global_position):
		return
	var bonus := tree.effect(Training.BRAWL if loadout.weapon<0 else (Training.SWORD if loadout.weapon==0 else Training.AXE))
	var scale_hit: float = [100,100,tree.effect(Training.THRUST,125),tree.effect(Training.FINISH,180)][step]*.01
	var gems: Array = weapon.get("sockets",[])
	var power := roundi(attack*scale_hit*(1.+bonus*.01)*(1.25 if "Blaze" in gems else 1.))
	var before: int = target.journey.health
	target.hit(power,offset.normalized(),self)
	if not world.respawn and target.journey.health<before:
		if weapon.get("element")=="Frost" or "Rime" in gems:
			target.affliction("chill",aim)
		if weapon.get("element")=="Ember" or "Blaze" in gems:
			target.affliction("ignition",aim)
		if "Venom" in gems:
			target.affliction("siphon",aim)


func _decide(delta: float, target, toward: Vector3, distance: float, clear: bool) -> Vector3:
	var lateral := toward.cross(Vector3.UP)*flank_side
	facing = toward
	guard_time = minf(1.5,guard_time+delta) if target.guarding else maxf(0,guard_time-delta*.65)
	seen_swing = seen_swing+delta if target.swing_time>0 and not target.chopping else 0.
	if guard>0:
		return lateral*speed*.33
	if not clear:
		return lateral*speed
	if (seen_swing>.105 or pressure>=1.55) and reflex<=0 and distance<target.attack_reach+1.4 and energy>=22:
		pressure = 0
		retreat = 0
		reflex = patrol.randf_range(1.1,1.8)
		flank_side *= -1
		if not loadout.inventory.shield.is_empty() and patrol.randf()<.68:
			guard = .46
			return Vector3.ZERO
		energy -= 22
		dodge = .26
		heading = (lateral-toward*.6).normalized()
		return heading*14
	if retreat>0 or energy<mini(loadout.max_stamina(),maxi(12,weapon.cost)):
		return (lateral*.55-toward).normalized()*speed
	if target.roll_time>.18 and distance<reach+1.35:
		return lateral*speed
	if guard_time>.48 and distance<reach+1.2 and reflex<=0 and rest<=0:
		# Circle a held guard, then commit to the exposed flank.
		if guard_time<.92:
			return lateral*speed*1.28
		reflex = 1.3
		_prepare(3,toward,false)
	elif rest<=0 and distance<reach+1.35:
		var choice := follow if follow else (2 if distance>reach or target.roll_time>0 else 1)
		_prepare(choice,toward,choice==1 and guard_time>.16 and patrol.randf()<.6)
	elif distance>reach*.92:
		return (toward+lateral*.3).normalized()*speed*(1.65 if distance>6 else 1.)
	else:
		return lateral*speed*.6
	return Vector3.ZERO


# Probe both sides of cover, keeping a chosen side briefly to avoid jitter.
func _steer(world, desired: Vector3) -> Vector3:
	if desired.is_zero_approx():
		return desired
	var direction := desired.normalized()
	for angle in [0.,.68,-.68,1.34,-1.34,1.95,-1.95]:
		var probe := direction.rotated(Vector3.UP,angle*flank_side)
		var point := global_position+probe*1.1
		if not is_nan(world.height_at(point)) and not world.in_town(point) and world.clear_path(global_position,point):
			if angle<0 and detour<=0:
				flank_side *= -1
				detour = .5
			return probe*desired.length()
	return Vector3.ZERO


func tick(delta: float, world: Node3D, safe := false) -> void:
	if health<=0:
		return
	sanctuary = world.in_town(home+get_parent().global_position)
	collision_layer = 0 if sanctuary else 2
	if sanctuary:
		alerted = false
		return
	var target = world.player
	var offset: Vector3 = target.global_position-global_position
	offset.y = 0
	var distance := offset.length()
	var toward := offset.normalized() if distance>.01 else facing
	var back := home-position
	back.y = 0
	phase += delta
	chilled = maxf(0,chilled-delta)
	flash = maxf(0,flash-delta)
	guard = maxf(0,guard-delta)
	dodge = maxf(0,dodge-delta)
	stagger = maxf(0,stagger-delta)
	rest = maxf(0,rest-delta)
	retreat = maxf(0,retreat-delta)
	cooldown = maxf(0,cooldown-delta)
	reflex = maxf(0,reflex-delta)
	pressure = maxf(0,pressure-delta*.5)
	detour = maxf(0,detour-delta)
	velocity = Vector3.ZERO
	var clear: bool = distance<22 and world.clear_path(global_position,target.global_position)
	if safe or distance>22 or (not arena_duel and back.length()>22):
		alerted = false
		windup = 0
		charge = 0
		follow = 0
	elif clear and distance<14:
		alerted = true
	if not alerted:
		if back.length()>.4:
			velocity = back.normalized()*speed
	elif stagger>0:
		velocity = push
		push = push.move_toward(Vector3.ZERO,delta*30)
	elif dodge>0:
		velocity = heading*14
	elif windup>0:
		windup = maxf(0,windup-delta)
		if windup>.2:
			var lead: Vector3 = offset+target.velocity*.12
			lead.y = 0
			aim = lead.normalized()
			facing = aim if not aim.is_zero_approx() else toward
		if windup<=0:
			if feint and not loadout.inventory.shield.is_empty():
				guard = .31
				follow = 2
				rest = .24
			else:
				charge = duration
	elif charge>0:
		charge = maxf(0,charge-delta)
		var t := 1.-charge/duration
		if step==2 and t<.5 and distance>1.1:
			velocity = facing*minf(9,3./duration)
		if not committed and t>=.42:
			committed = true
			_impact(world,offset)
			if world.respawn or stagger>0:
				return
		if charge<=0:
			if step<3 and distance<reach+1.5 and energy>weapon.cost+12 and (step==1 or target.guarding or patrol.randf()<.58):
				follow = step+1
				rest = .13 if step==1 else .22
			else:
				cooldown = .78 if step==3 else .55
				retreat = cooldown+.24
				flank_side *= -1
	elif cooldown<=0:
		velocity = _decide(delta,target,toward,distance,clear)
	if windup<=0 and charge<=0 and dodge<=0 and guard<=0:
		energy = minf(loadout.max_stamina(),energy+delta*18)
	if windup<=0 and charge<=0 and dodge<=0 and stagger<=0:
		velocity = _steer(world,velocity)
	if chilled>0:
		velocity *= .55
	if windup>0 and step==2:
		_show_lane(reach*1.32+1.5)
	elif lane:
		lane.hide()
	if windup>0 and step==3:
		_mark(reach+loadout.training.effect(Training.SPIN)*.01)
	elif marker:
		marker.hide()
	var previous := global_position
	move_and_slide()
	var h: float = world.height_at(global_position)
	if is_nan(h) or world.in_town(global_position) or get_slide_collision_count()>0 and global_position.distance_squared_to(previous)<.000001:
		global_position = previous
		if detour<=0:
			flank_side *= -1
			detour = .5
	else:
		global_position.y = h
	_signal()
	stride += velocity.length()*delta*2.7
	body.rotation.y = atan2(facing.x,facing.z)
	body.pose(stride,phase,velocity.length()>.1,velocity.length()>7,float(guard>0),loadout.weapon,not loadout.inventory.shield.is_empty())
	if dodge>0:
		body.evade(1.-dodge/.26,true)
	elif stagger>0 or flash>0:
		body.recoil(minf(1.,stagger*3+flash*4))
	elif windup>0 or charge>0:
		var t := 0. if windup>0 else 1.-charge/duration
		body.attack(step,t,Fighter.blade_angle(step,t),false,loadout.weapon<0)
