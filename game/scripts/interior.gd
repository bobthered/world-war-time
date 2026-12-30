extends Node3D
## A cutaway with its own local coordinates. Nothing here occupies a sector.
const People := preload("res://scripts/people.gd")
const Knight := preload("res://scripts/knight.gd")
const START := Vector3(0,0,3.4)
const WOOD := Color("512448")
const OAK := Color("ab5361")
const BRASS := Color("f7b556")
const LINEN := Color("ffdcab")
const INK := Color("271e36")
const RUGS := [Color("107a80"),Color("b82257"),Color("235399"),Color("6b3998")]
var settlement := ""


func _block(center: Vector3, size: Vector3, color: Color, solid := false) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.position = center
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	mesh.material_override = material
	add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		var hit := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		hit.shape = shape
		body.add_child(hit)
		mesh.add_child(body)
	return mesh


func build(site: String, role: String, paint: ShaderMaterial, count: int) -> void:
	settlement = site
	var index := role.trim_prefix("home").to_int()
	var rug: Color = RUGS[index%4]
	_block(Vector3(0,-0.6,0),Vector3(125,0.1,125),Color("100f20"))
	_block(Vector3(0,-0.24,0),Vector3(14.2,0.42,12.2),INK)
	for i in 20:
		_block(Vector3(0,-0.05,i*0.6-5.7),Vector3(14,0.1,0.58),OAK.darkened(0.12+0.04*(i%3)))
	for i in 2:
		var wall := Node3D.new()
		add_child(wall)
		wall.rotation.y = i*PI/2
		var edge := -6.0-i
		var span := 14.0-2*i
		var blocks := [
			[0,1.9,edge,span,3.8,0.3,Color("d17883")],
			[0,0.43,edge+0.16,span,0.86,0.23,WOOD],
			[0,3.74,edge,span+0.4,0.35,0.55,WOOD],
			[0,2.25,edge+0.2,2.65,2.25,0.2,WOOD],
			[0,2.25,edge+0.34,2.35,1.96,0.12,BRASS],
			[0,2.25,edge+0.46,0.14,2.1,0.12,WOOD],
			[0,2.25,edge+0.46,2.5,0.14,0.12,WOOD],
			[0,1.15,edge+0.4,3.0,0.19,0.66,WOOD]]
		for x in [-span/2,-2.0,2.0,span/2]:
			blocks.append([x,1.85,edge+0.12,0.33,3.7,0.41,WOOD])
		for b in blocks:
			var piece := _block(Vector3(b[0],b[1],b[2]),Vector3(b[3],b[4],b[5]),b[6])
			piece.reparent(wall,false)
	# Woven carpet, blanket, pillow and timber bed.
	for i in 4:
		_block(Vector3(0,0.01+i*0.01,0),Vector3(7-i*0.37,0.015,6-i*0.37),[WOOD,rug,BRASS,rug][i])
	for side in [-1,1]:
		for j in range(-3,4):
			_block(Vector3(j*0.75,0.056,side*2.0),Vector3(0.23,0.015,0.23),LINEN).rotation.y = PI/4
	_block(Vector3(4.8,0.41,-3.1),Vector3(2.6,0.82,4.2),WOOD,true)
	_block(Vector3(4.8,0.89,-3.1),Vector3(2.43,0.18,4.08),LINEN)
	_block(Vector3(4.8,1.03,-2.46),Vector3(2.48,0.17,2.88),rug)
	_block(Vector3(4.8,1.1,-4.41),Vector3(1.77,0.3,0.8),LINEN)
	# Hearth and a shelf of the resident's books.
	_block(Vector3(-4.46,1.22,-5.2),Vector3(3.12,2.44,1.35),WOOD,true)
	_block(Vector3(-4.46,0.85,-4.51),Vector3(2.35,1.7,0.15),INK)
	_block(Vector3(-4.46,2.39,-5.1),Vector3(3.46,0.25,1.73),OAK)
	for i in 5:
		var flame := _block(Vector3(-5.1+0.32*i,0.44,-4.38),Vector3(0.32,0.65+i%2*0.56,0.24),BRASS if i%2 else Color("fe683e"))
		flame.rotation.z = 0.2
		flame.add_to_group("lights")
	_block(Vector3(-6.15,0.59,3.74),Vector3(1.16,1.18,2.96),WOOD,true)
	for i in 8:
		_block(Vector3(-6.05,1.55,2.75+i*0.264),Vector3(0.71,0.83+0.19*(i%3),0.22),[rug,BRASS,INK,LINEN][i%4])
	var details := MeshInstance3D.new()
	details.mesh = People.Scenery.prop("room",index%4)
	var pigment := paint.duplicate()
	pigment.set_shader_parameter("pigment",true)
	pigment.set_shader_parameter("is_player",true)
	details.material_override = pigment
	add_child(details)
	var crates := StaticBody3D.new()
	var bounds := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = Vector3(2.39,1.9,1.15)
	bounds.shape = solid
	crates.position = Vector3(-3.56,.95,4.35)
	crates.add_child(bounds)
	add_child(crates)
	var residents := People.tenants(index,count)
	residents.append(role)
	var places := [Vector3(-2.4,0,-1.5),Vector3(2.1,0,-2.7),Vector3(3.9,0,1.35)]
	for i in residents.size():
		var npc := People.resident(site,residents[i],paint)
		npc.position = places[i]
		# Clear the raised carpet as well as the floorboards.
		Knight.project_shadow(npc,.05)
		add_child(npc)
	var door := _block(Vector3(0,0.045,5.38),Vector3(3,0.09,1.15),WOOD)
	door.set_meta("id",site+"/"+role+"/exit")
	door.set_meta("action","Leave house")
	door.add_to_group("interactions")
	door.add_child(People.WorldLabel.new("Outside",0.56,BRASS,0.54))
