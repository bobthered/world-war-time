extends Node3D
## Detached encounter. The overworld is unloaded and the return position stays in the save.
const Enemy := preload("res://scripts/beetle.gd")
const Scenery := preload("res://scripts/scenery.gd")
var ink: ShaderMaterial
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


func _prop(kind: String, point: Vector3, size: float, variant := 0) -> Node3D:
	var model := MeshInstance3D.new()
	model.mesh = Scenery.prop(kind,variant)
	model.rotation.y = PI/4
	model.position = point
	model.scale *= size
	model.material_override = ink
	add_child(model)
	return model


func build(data: Dictionary, paint: ShaderMaterial) -> void:
	definition = data
	var color := Color(data.color)
	_disc(65,-1.0,Color("101024"))
	var floor_art := ShaderMaterial.new()
	floor_art.shader = preload("res://assets/court.gdshader")
	floor_art.set_shader_parameter("stone",Vector3(color.r,color.g,color.b))
	_disc(14.6,-.018,color).material_override = floor_art
	ink = paint.duplicate()
	ink.set_shader_parameter("pigment",true)
	for i in 24:
		var radial := Vector3(sin(i*TAU/24),0,cos(i*TAU/24))
		if i % 3 == 0 and i != 3:
			var lamp := _prop("beacon",radial*14,0.74,i/3%3)
			var flame := Node3D.new()
			flame.position.y = 4.42
			flame.add_to_group("lights")
			lamp.add_child(flame)
		var grove: bool = data.gate=="grove"
		_prop("willow" if grove else "rock",radial*(17+i%4),.81 if grove else 1.4+i%3,i%3)
	ring = _prop("arch",Vector3(7.8,0,7.8),.86)
	ring.set_meta("action","Leave arena")
	ring.set_meta("id",data.id + "/exit")
	ring.add_to_group("interactions")
	var fabric := paint.duplicate()
	fabric.set_shader_parameter("is_player", true)
	guardian = Enemy.new()
	guardian.setup(data.id, Vector3(-2,0,-2), fabric, int(data.level), data.beast == "wolf")
	guardian.elite(data.gate)
	add_child(guardian)
	timer = maxf(2.1,data.hazardSeconds*0.72)
	pulse = _disc(3.75,0.03,Color("ed5546"),24)
	pulse.visible = false


func tick(delta: float, player: CharacterBody3D) -> void:
	ink.set_shader_parameter("traveler",player.global_position+Vector3.UP*.93)
	if not is_instance_valid(guardian) or guardian.health == 0:
		pulse.hide()
		return
	timer -= delta
	if timer < 0.89 and not pulse.visible:
		epicenter = player.position
		pulse.position = epicenter - Vector3.UP * 0.01
		pulse.show()
	if timer <= 0:
		if player.position.distance_to(epicenter) <= 3.75:
			player.hit(37 + guardian.level * 5, player.position - epicenter,null,true)
		timer = maxf(2.1,definition.hazardSeconds*0.72)
		pulse.hide()
	elif pulse.visible:
		var mat := pulse.material_override as StandardMaterial3D
		mat.albedo_color = Color("fa6546") if int(timer * 10) % 2 else Color("a02454")
