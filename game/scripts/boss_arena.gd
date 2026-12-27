extends Node3D
## Detached encounter. The overworld is unloaded and the return position stays in the save.
const Enemy := preload("res://scripts/beetle.gd")
const RADIUS := 13.0
const START := Vector3(5, 0, 5)
var definition: Dictionary
var guardian: Enemy
var pulse: MeshInstance3D
var timer := 0.0
var epicenter := Vector3.ZERO
var ring: Node3D


func _disc(radius: float, y: float, tint: Color, sides := 48) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.08
	mesh.radial_segments = sides
	node.mesh = mesh
	node.position.y = y - 0.04
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	node.material_override = mat
	add_child(node)
	return node


func _prop(scene: PackedScene, point: Vector3, size: float, paint: Material) -> Node3D:
	var model := scene.instantiate() as Node3D
	model.position = point
	model.scale *= size
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = paint
	add_child(model)
	return model


func build(data: Dictionary, paint: ShaderMaterial) -> void:
	definition = data
	var color := Color(data.color)
	_disc(65,-1.0,Color("101024"))
	_disc(14.6,-0.24,color.darkened(0.5))
	_disc(13.7,-0.08,Color("e9a449"))
	_disc(13.4,-0.06,color.darkened(0.35))
	_disc(11.6,-0.05,color.lightened(0.12))
	_disc(11.4,-0.04,color.darkened(0.32))
	_disc(5.0,-0.03,Color("cd855c"),12)
	_disc(4.8,-0.02,color.darkened(0.2),12)
	_disc(2.5,-0.01,color.darkened(0.4),4)
	for i in 24:
		var radial := Vector3(sin(i*TAU/24),0,cos(i*TAU/24))
		var tick := _disc(0.34 if i%2 == 0 else 0.14,0,Color("f2b875"),4)
		tick.position += radial * 12.5
		if i % 3 == 0 and i != 3: # Leave a clear view of the exit.
			var lamp := _prop(preload("res://assets/lantern.glb"),radial*14,0.74,paint)
			lamp.add_to_group("lights")
		var scenery := preload("res://assets/cypress.glb") if data.gate == "grove" else preload("res://assets/rock.glb")
		_prop(scenery,radial*(17+i%4),0.85 if data.gate == "grove" else 1.4+i%3,paint)
	ring = _prop(preload("res://assets/arch.glb"), Vector3(7.8,0,7.8),0.86,paint)
	ring.rotation.y = PI / 4
	ring.set_meta("action","Leave arena")
	ring.set_meta("id",data.id + "/exit")
	ring.add_to_group("interactions")
	var fabric := paint.duplicate()
	fabric.set_shader_parameter("is_player", true)
	guardian = Enemy.new()
	guardian.setup(data.id, Vector3(-2,0,-2), fabric, int(data.level), data.beast == "wolf")
	guardian.max_hp *= 3
	guardian.health = guardian.max_hp
	guardian.scale = Vector3.ONE * 1.5
	guardian.alerted = true
	guardian._health_bar()
	add_child(guardian)
	timer = data.hazardSeconds
	pulse = _disc(3.75,0.03,Color("ed5546"),24)
	pulse.visible = false


func tick(delta: float, player: CharacterBody3D) -> void:
	if not is_instance_valid(guardian) or guardian.is_queued_for_deletion():
		pulse.hide()
		return
	timer -= delta
	if timer < 1.25 and not pulse.visible:
		epicenter = player.position
		pulse.position = epicenter - Vector3.UP * 0.01
		pulse.show()
	if timer <= 0:
		if player.position.distance_to(epicenter) <= 3.75:
			player.hit(25 + guardian.level * 4, player.position - epicenter)
		timer = definition.hazardSeconds
		pulse.hide()
	elif pulse.visible:
		var mat := pulse.material_override as StandardMaterial3D
		mat.albedo_color = Color("fa6546") if int(timer * 10) % 2 else Color("a02454")
