extends RefCounted
## The gate first opens onto a detached mechanism room. Progress is keyed
## by immutable warden ID so leaving, saving and returning is safe.
const Enemy := preload("res://scripts/beetle.gd")
const NAMES := ["Sunken Belfry","Ash Orchard","Last Lift","Hollow Dial","Frozen Cathedral","Ember Catacombs"]
const DEVICES := [
	["Low","Middle","High"],["Canal","Spillway","Roots"],["Brake","Winch","Lever"],
	["Dawn","Noon","Dusk"],["West glass","Rose glass","East glass"],["Bone","Crown","Dust"]
]
const HINTS := ["Ring low, high, then middle. Wrong notes sound the alarm.",
	"Feed the roots. Open Canal and Roots, close the Spillway.",
	"Release Brake. Wind Winch, then pull Lever on the green beat.",
	"Light every mirror. The middle switch also flips both ends.",
	"Match the mirror angles to the three numbers above.",
	"Light all three torches before the first flame dies."]
const SEALS := ["cave","grove","lift","well","arch","hole"]
const TINT := ["654567","97512e","486479","694881","619dbc","764044"]
const GUARDS := ["Bell keeper","Cinder scout","Chain breaker","Hour thief","Glass canon","Ash sexton"]
var world
var room
var kind := 0
var code := ""
var marks := [0,0,0]
var labels := []
var beat := 0.0
var gate: Node3D
var pad: MeshInstance3D
var trap: MeshInstance3D
var hazard := 3.0
var flame := 0.0
var stage := 0
var key := ""
var guard
var exit: Node3D
var trails := []
var lights := []


func _device(model: String, p: Vector3, label: String, index: int) -> Node3D:
	var obj := MeshInstance3D.new()
	obj.mesh = world.cache.content.hours[model]
	obj.material_override = world.paint
	obj.position = p
	obj.set_meta("id",key+"/device%d"%index)
	obj.set_meta("action",label)
	obj.set_meta("device",index)
	obj.add_to_group("interactions")
	room.add_child(obj)
	return obj


func build(w, arena, boss: Dictionary) -> void:
	world = w
	room = arena
	room.definition = boss
	key = boss.id+"/descent"
	var tier := int(boss.tier)
	kind = tier-1 if tier<=6 else posmod(tier+int(tier/6),6)
	var color := Color(TINT[kind])
	room._disc(65,-1,Color("0b0c20"))
	room._disc(14.5,-.21,Color("f8bd6a"),12)
	room._disc(14,-.12,color.darkened(.54),12)
	room._disc(12,-.09,color.darkened(.28),12)
	room._disc(8,-.06,color,12)
	room._disc(7.6,-.04,color.darkened(.22),12)
	var foliage := preload("res://assets/cypress.glb") if kind==1 else preload("res://assets/rock.glb")
	for i in 32:
		var radial := Vector3(sin(i*TAU/32),0,cos(i*TAU/32))
		if absf(radial.x+radial.z)<1.24:
			room._prop(foliage,radial*(17+i%3),.68 if kind==1 else 1.0+i%3,world.paint)
		var tick = room._disc(.2,0,Color("dfb879"),4)
		tick.position += radial*12.8
	for i in 3:
		var p: Vector3 = [Vector3(-8,0,2),Vector3(0,0,-7),Vector3(8,0,-2)][i]
		var device := _device(["bell","dial","wagon","dial","dial","bell"][kind],p,DEVICES[kind][i],i)
		var path := []
		for n in range(1,7):
			var spot = room._disc(.25 if kind!=1 else .6,.005,color,6)
			spot.position += p*float(n)/8.0
			path.append(spot)
		trails.append(path)
		var lamp := room._disc(.39,.02,color,6) as MeshInstance3D
		lamp.position = p+Vector3.UP*2.6
		lamp.scale.y = 5
		lights.append(lamp)
		var tag := Label3D.new()
		device.add_child(tag)
		tag.position.y = 3.7
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.pixel_size = .055
		tag.font_size = 19
		labels.append(tag)
		room._disc(2.1,-.01,color.lightened(.2),8).position += p
		if kind==5:
			device.scale *= .65
			tag.position.y = 5.0
		elif kind==4 or kind==3:
			var mirror := BoxMesh.new()
			mirror.size = Vector3(1.7,1.65,.14)
			world.Chunk._gate_piece(device,mirror,Vector3(0,1.75,0),Color("a1ebff"))
		elif kind==1:
			room._prop(preload("res://assets/maple.glb"),p*1.43,.47,world.paint)
		elif kind==2:
			device.scale *= .74
	for i in 8:
		var radial := Vector3(sin(i*PI/4),0,cos(i*PI/4))
		var piece = room._disc(.62,.02,Color("d7af72"),4)
		piece.position += radial*4
	gate = _device("lintel",Vector3(-8,0,-8),"Face warden",3)
	gate.rotation.y = PI/4
	exit = _device("lintel",Vector3(8,0,8),"Leave descent",4)
	exit.rotation.y = PI/4
	if not world.journey.changes.has(key+"/secret"):
		var secret := _device("dial",Vector3(-1,0,11),"Hidden cache",5)
		secret.scale *= .55
	pad = room._disc(2.3,.01,Color("ffab55"),8)
	pad.visible = kind==2
	trap = room._disc(2.65,.04,Color("f05438"),16)
	trap.hide()
	if world.journey.changes.has(key+"/guard"):
		stage = 2
	elif world.journey.changes.has(key):
		summon()
	elif kind==1:
		marks[1] = 1
		if world.journey.changes.get("hours/ash")=="pursue":
			marks[0] = 1
	elif kind==3:
		marks = [1,0,0]
	update()


func summon() -> void:
	stage = 1
	guard = Enemy.new()
	var skin: ShaderMaterial = world.paint.duplicate()
	skin.set_shader_parameter("is_player",true)
	guard.setup(key+"/guard",Vector3(-3,0,-3),skin,maxi(1,int(room.definition.level)-2),kind%2==1)
	guard.elite(SEALS[kind],false)
	guard.species = GUARDS[kind]
	guard.set_meta("descent",true)
	room.add_child(guard)


func update() -> void:
	for i in labels.size():
		var label: Label3D = labels[i]
		label.text = DEVICES[kind][i]+("  %d"%marks[i] if kind==4 else "")
		label.modulate = Color("7afde0") if marks[i] or stage else Color("ffc37b")
		for disc in trails[i]:
			disc.material_override.albedo_color = (Color("4ec1ec") if kind==1 else Color("74e5ca")) if marks[i] or stage else Color("533646")
		lights[i].visible = (marks[i] or stage) and kind==5
		lights[i].material_override.albedo_color = Color("ff8835")
	gate.visible = stage==2
	if stage!=2:
		if gate.is_in_group("interactions"):
			gate.remove_from_group("interactions")
	elif not gate.is_in_group("interactions"):
		gate.add_to_group("interactions")


func hint() -> String:
	if stage==2:
		return "Cross the upper arch to face the warden."
	if stage==1:
		return "Defeat "+GUARDS[kind]+"   •   Strike during the mint flash."
	return HINTS[kind]


func status() -> String:
	if stage==2:
		return "Seal broken" if world.journey.changes.has(key+"/secret") else "Seal broken    /    Find the hidden cache"
	if stage==1:
		return GUARDS[kind]
	if kind==4:
		return "West 2    •    Rose 1    •    East 3"
	if kind==5:
		return "Torchlight     %.1f s"%flame
	if kind==2 and marks[1]:
		return "PULL" if green() else "Wait for green"
	return "%d   •   %d   •   %d"%marks


func green() -> bool:
	return fposmod(beat,3.0)<1.3


func use(i: int, obj: Node3D) -> void:
	if i==4:
		if world._save():
			world._enter(world.journey)
		return
	if i==3 and stage==2:
		world.enter_arena(room.definition,true)
		return
	if i==5:
		if stage!=2:
			world.hud.notify("Break the seal to recover this weapon.")
			return
		var id := key+"/secret"
		if world.journey.changes.has(id):
			return
		var weapon: Dictionary = world.journey.Inventory.roll(id,room.definition.level,true)
		weapon.grade = maxi(3,weapon.grade)
		weapon.sockets = [["Force"],["Blaze"],["Arc"],["Venom"],["Rime"],["Blaze","Force"]][kind].duplicate()
		var result: String = world.journey.reward(id,{},25,weapon)
		if world.journey.changes.has(id):
			obj.queue_free()
			world.interaction = null
		world._feedback(result)
		return
	if stage or i>=3:
		world.hud.notify(hint())
		return
	world.sound.effect("hit",.7+i*.32)
	var solved := false
	match kind:
		0:
			code += str(i)
			if not "021".begins_with(code):
				code = ""
				marks = [0,0,0]
				hazard = 1.0
				world.hud.notify("Alarm! Start with Low.")
			else:
				marks[i] = 1
				solved = code=="021"
		1:
			marks[i] = 1-marks[i]
			solved = marks==[1,0,1]
		2:
			if i==0 or (i==1 and marks[0]):
				marks[i] = 1
			elif i==2 and marks[1] and green():
				solved = true
			else:
				world.hud.notify("Wait for the green beat after winding.")
		3:
			marks[i] = 1-marks[i]
			if i==1:
				marks[0] = 1-marks[0]
				marks[2] = 1-marks[2]
			solved = marks==[1,1,1]
		4:
			marks[i] = (marks[i]+1)%4
			obj.rotation.y = marks[i]*PI/2
			solved = marks==[2,1,3]
		5:
			if flame<=0:
				flame = 9.0
			marks[i] = 1
			solved = marks==[1,1,1]
	if solved:
		world.journey.changes[key] = true
		summon()
		world._feedback("The locks release. "+GUARDS[kind]+" approaches.")
	update()


func tick(delta: float, player) -> void:
	beat += delta
	if stage==2:
		player.traction_loss = 0
		trap.hide()
		return
	if kind==2:
		pad.position.x = 5*sin(beat*TAU/3)
		pad.material_override.albedo_color = Color("73ffe1") if green() else Color("d6714a")
	if kind==4:
		player.traction_loss = .85
	if kind==1:
		for i in 3:
			if marks[i]:
				var trail: Array = trails[i]
				for n in trail.size():
					trail[n].scale.x = 1.0+.3*sin(beat*6-n)
	if kind==5 and flame>0 and stage==0:
		flame -= delta
		if flame<=0:
			marks = [0,0,0]
			update()
	hazard -= delta
	if hazard<=1 and not trap.visible:
		trap.position = player.position+Vector3.UP*.06
		trap.show()
	if hazard<=0:
		if player.position.distance_to(trap.position)<2.65 and not (kind==2 and player.position.distance_to(pad.position)<2.3):
			player.hit(18+int(room.definition.level)*2,player.position-trap.position,null,true)
		hazard = 4.5 if stage==0 else 3.6
		trap.hide()
