extends Node3D
## A standalone, repeatable encounter. Hollow-local X/Z are screen right/down.
const Journey = preload("res://scripts/journey.gd")
const Beast = preload("res://scripts/vesper_beast.gd")
const Grove = preload("res://scripts/vesper_grove.gd")
const KIT = preload("res://assets/vesper.glb")
const WATER = Vector2(17.4,18.65)
const SHRINE = Vector2(-1.,-21.)
const STARTS = [Vector2(-8.16,-.51),Vector2(-5.87,7.71),Vector2(6.71,7.36),Vector2(8.13,-5.48)]
const MENU = Rect2(522,12,102,39)
@onready var hero = $Player
@onready var camera = $Camera
@onready var stage = $Hollow
@onready var ui = $Interface/Vignette
@onready var sound = get_node("/root/GameSound")
var data := Journey.new()
var kit := {}
var terrain := Grove.new()
var foes := []
var bolts := []
var bursts := []
var time := 0.0
var stopped := 0.0
var shake := 0.0
var hurt := 0.0
var sun := 0.0
var bloom := 1.0
var shake_enabled := true
var day := false
var paused := false
var finished := ""
var selection := 0
var started := false
var previous_hp := 100
var wash := ShaderMaterial.new()
var blade := ShaderMaterial.new()
var dust := 0.0
var light := Vector4.ZERO
var color := Color.WHITE
var riposte := 0.0
var delay := 0.0
var note := ""
var note_time := 0.0


func _ready() -> void:
	var pack = KIT.instantiate()
	for mesh in pack.find_children("*","MeshInstance3D",true,false):
		kit[str(mesh.name)] = mesh.mesh
	pack.free()
	wash.shader = preload("res://assets/vesper_wash.gdshader")
	wash.set_shader_parameter("lite",OS.has_feature("web"))
	$Interface/Wash.material = wash
	get_viewport().size_changed.connect(layout)
	layout()
	terrain.build(self)
	var contour := MeshInstance3D.new()
	contour.mesh = QuadMesh.new()
	contour.mesh.size = Vector2(2,2)
	contour.position.z = -1.
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://assets/vesper_contour.gdshader")
	ink.set_shader_parameter("far_plane",camera.far)
	ink.render_priority = 12
	contour.material_override = ink
	camera.add_child(contour)
	blade.shader = preload("res://assets/vesper_ink.gdshader")
	blade.set_shader_parameter("actor",true)
	hero.equip(data,blade)
	hero.dress(self,blade)
	hero.primary.connect(attack)
	hero.strike.connect(contact)
	hero.fallen.connect(func(): finish("The hour slips away"))
	hero.parry_landed.connect(parry)
	hero.moved.connect(moved)
	hero.position = point(Vector2(0,.81))
	hero.wait_for_release = true
	camera.snap_to_target()
	terrain.shadow(hero,Vector2(1.66,1.13))
	for i in 4:
		var enemy := Beast.new()
		foes.append(enemy)
		stage.add_child(enemy)
		enemy.setup(self,i,STARTS[i])
	sound.score("field")
	ui.init()


func layout() -> void:
	var extent = get_viewport().get_visible_rect().size
	camera.size = extent.y/camera.pixels_per_metre
	$Interface.offset = ((extent-Vector2(640,480))*.5).floor()
	$Interface/Wash.position = -$Interface.offset
	$Interface/Wash.size = extent


func part(parent, key: String, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = kit[key]
	obj.material_override = mat
	obj.position = pos
	parent.add_child(obj)
	return obj


func point(pos: Vector2, height := 0.0) -> Vector3:
	return stage.transform * Vector3(pos.x,height,pos.y)


func here() -> Vector2:
	var p: Vector3 = stage.transform.affine_inverse()*hero.position
	return Vector2(p.x,p.z)


func constrain(pos: Vector2, margin: float) -> Vector2:
	return terrain.constrain(pos,margin)


func moved(_before: Vector3) -> void:
	hero.position = point(constrain(here(),.32))


func attack() -> void:
	if not hero.swing():
		return
	sound.effect("chop",1.25 if data.weapon==0 else .84)
	if hero.dash_cut:
		hero.swing_power = roundi(hero.swing_power*1.45)
	if riposte>0:
		hero.swing_power *= 2
		riposte = 0
	if hero.combo==3:
		hero.swing_power += 16
	if data.weapon==1:
		hero.swing_length *= 1.14
		hero.swing_time = hero.swing_length
		hero.chain_time += hero.swing_length*.14/1.14
		hero.chain_length = hero.chain_time


func parry() -> void:
	riposte = 1.3
	burst(here(),Color("ffd866"),1.25)
	tell("Parry   /   Riposte ready")


func tell(s: String) -> void:
	note = s
	note_time = 1.0


func burst(at: Vector2, tint: Color, force := 1.0) -> void:
	bursts.append([at,tint,force,0.,randf()*TAU])
	if force>=.8:
		light = Vector4(at.x,at.y,force,0)
		color = tint
		shake = maxf(shake,force*.115)


func contact(first: float, last: float) -> void:
	for foe in foes:
		if foe.hp<=0 or hero.struck.has(foe.index):
			continue
		var delta: Vector3 = point(foe.at)-hero.position
		if not hero.touches(delta,foe.radius,first,last):
			continue
		hero.struck[foe.index] = true
		var critical: bool = hero.dash_cut or hero.combo==3 or hero.swing_power>=2*data.power()
		var damage: int = hero.swing_power
		var tint := Color("48faff") if data.weapon==0 else Color("ff753d")
		if critical:
			tint = Color("ff3474")
		if foe.mode=="recover":
			damage = roundi(damage*1.45)
		if data.weapon==0 and hero.combo==2:
			foe.frost = 1.5
		if data.weapon==1:
			foe.fire = 1.2
			foe.ember = .37
		foe.wound(damage)
		stopped = .058 if critical or foe.hp==0 else .032
		hero.controls_enabled = false
		burst(foe.at,tint,1.7 if foe.hp==0 else (1.3 if critical else .9))
		sound.effect("hit",.72 if critical else 1.12)


func end_stop() -> void:
	hero.controls_enabled = not paused and not finished and stopped<=0
	hero.clear_buffer()


func finish(result: String) -> void:
	finished = result
	selection = 0
	hero.controls_enabled = false
	delay = .76


func toggle() -> void:
	if finished:
		return
	paused = not paused
	selection = 0
	end_stop()
	hero.wait_for_release = true


func menu_rows() -> Array:
	if finished:
		return ["Fight again","Title screen"]
	return ["Resume","Light     /     "+("Day" if day else "Night"),"Bloom     /     %d%%"%roundi(bloom*100),
		"Camera shake     /     "+("On" if shake_enabled else "Off"),"Restart encounter","Title screen"]


func choose(i: int) -> void:
	if delay>0:
		return
	if finished:
		i += 4
	match i:
		0: toggle()
		1: day = not day
		2: bloom = fposmod(bloom+.5,2.)
		3: shake_enabled = not shake_enabled
		4: get_tree().reload_current_scene()
		5: get_tree().change_scene_to_file("res://scenes/title.tscn")


func hollow_controls() -> String:
	return "pause" if paused or finished else "hollow"


func touch_press(action: String) -> void:
	if not paused and not finished:
		if action=="roll":
			hero.dash_latched = true
		if action=="attack":
			hero.strike_latched = true


func tap_game(p: Vector2) -> bool:
	if paused or finished:
		for i in menu_rows().size():
			if ui.button(i).has_point(p):
				choose(i)
		return true
	if MENU.has_point(p):
		toggle()
		return true
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not PlaytestControls.touch:
		if tap_game(event.position-$Interface.offset):
			get_viewport().set_input_as_handled()
	if not event is InputEventKey or not event.pressed or event.echo or PlaytestControls.display_shortcut(event):
		return
	match event.keycode:
		KEY_F1,KEY_BACKSPACE,KEY_ESCAPE: toggle()
		KEY_N: day = not day
		KEY_Q:
			if not paused and not finished and hero.swing_time<=0:
				data.inventory.cycle()
				tell("Tide blade" if data.weapon==0 else "Ember axe")
		KEY_UP,KEY_DOWN:
			selection = posmod(selection+(1 if event.keycode==KEY_DOWN else -1),menu_rows().size())
		KEY_ENTER,KEY_KP_ENTER:
			if paused or finished:
				choose(selection)


func _physics_process(delta: float) -> void:
	if paused or finished:
		return
	if stopped>0:
		stopped = maxf(0,stopped-delta)
		hero.controls_enabled = stopped<=0
		if stopped>0:
			return
	if not started and (hero.velocity.length()>.2 or hero.swing_time>0 or hero.dash>0):
		started = true
		sound.score("battle")
	var alive := 0
	for foe in foes:
		foe.animate(self,delta)
		if foe.hp>0:
			alive += 1
		elif foe.mode=="fall":
			alive += 1
		if finished:
			return
	if alive==0:
		finish("The hollow is still")
		return
	for i in range(bolts.size()-1,-1,-1):
		var b: Array = bolts[i]
		b[0] += b[1]*delta
		b[2] -= delta
		if b[0].distance_to(here())<.65:
			hero.hit(16,point(b[1]))
			b[2] = 0.
		if b[2]<=0:
			burst(b[0],Color("fa559a"),.55)
			bolts.remove_at(i)
	if data.health<previous_hp:
		hurt = .42
		burst(here(),Color("ff375f"))
		sound.effect("hit",.65)
	previous_hp = data.health


func align_weapon() -> void:
	# The exported blade runs up local Y. Carry it low and align the point
	# with the same arc used by the swept collision check during an attack.
	var weapon = hero.tools[data.weapon]
	var aim := Vector3(-.85,.24,.44)
	if hero.guarding:
		aim = Vector3(.64,.96,0.)
	elif hero.velocity.length()>.01:
		aim = Vector3(-.51,.12,-1.)
	var line: Vector3 = hero.model.basis*aim.normalized()*(1.53 if data.weapon==0 else 1.24)
	if hero.swing_time>0:
		var t: float = 1.-hero.swing_time/hero.swing_length
		var axis: float = atan2(hero.direction.x,hero.direction.z)
		if hero.combo!=2:
			axis += hero.blade_angle(hero.combo,t)
		var reach: float = hero.attack_reach*(sin(PI*t) if hero.combo==2 else 1.)
		var h := .96 if hero.combo==2 else 1.3-t*.95
		var tip: Vector3 = hero.position+Vector3(sin(axis)*reach,h,cos(axis)*reach)
		line = tip-weapon.global_position
	if line.length()>.1:
		var length := 2.57 if data.weapon==0 else 2.12
		var grip := Basis.looking_at(-line,Vector3.RIGHT if absf(line.normalized().y)>.98 else Vector3.UP)
		var tilt := Basis(Vector3.RIGHT,PI*.5)
		weapon.global_basis = (grip*tilt).scaled_local(Vector3(.69,line.length()/length,.76))


func _process(delta: float) -> void:
	align_weapon()
	hero.model.visible = true
	blade.set_shader_parameter("flash",hurt*.87)
	delay = maxf(0,delay-delta)
	if not paused:
		time += delta
		sun = move_toward(sun,1. if day else 0.,delta*.9)
		shake = maxf(0,shake-delta)
		hurt = maxf(0,hurt-delta)
		dust -= delta
		note_time -= delta
		riposte = maxf(0.,riposte-delta)
		light.z = maxf(0,light.z-delta*6.)
		if dust<=0 and hero.velocity.length()>.5 and not finished:
			burst(here(),Color("9c9adb"),.28)
			dust = .087
		for i in range(bursts.size()-1,-1,-1):
			bursts[i][3] += delta
			if bursts[i][3]>.38:
				bursts.remove_at(i)
	var kick := roundi(shake*15.) if shake_enabled and not paused else 0
	camera.h_offset = roundf(randf_range(-kick,kick))/camera.pixels_per_metre if kick else 0.
	camera.v_offset = roundf(randf_range(-kick,kick))/camera.pixels_per_metre if kick else 0.
	var cam: Vector2 = here()*camera.pixels_per_metre*Vector2(1.,.57735)/get_viewport().get_visible_rect().size
	wash.set_shader_parameter("sun",sun)
	wash.set_shader_parameter("drift",cam)
	wash.set_shader_parameter("glow",bloom)
	wash.set_shader_parameter("hurt",hurt)
	blade.set_shader_parameter("sun",sun)
	terrain.update(self)
	ui.queue_redraw()
