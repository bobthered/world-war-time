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
var half_width: float
var back: float


func confine(pos: Vector3) -> Vector3:
	return pos.clamp(Vector3(.6-half_width,0,back+.6),Vector3(half_width-.6,0,5.6))


func _display(at: Vector3, kind: int, rug: Color) -> void:
	# Outfitter's cloth bolts, apothecary bottles, dispatch map or lamp bench.
	_block(at+Vector3.UP*.48,Vector3(4.3,.96,1.65),WOOD,true)
	_block(at+Vector3.UP*.98,Vector3(4.55,.12,1.82),OAK)
	match kind:
		0:
			for i in 5:
				for layer in 1+i%3:
					_block(at+Vector3((i-2)*.82,1.13+.17*layer,.05),Vector3(.76,.17,1.25),RUGS[(i+layer)%4])
		1:
			for i in 7:
				var jar := at+Vector3((i-3)*.55,1.04,.26 if i%2 else -.29)
				var h := .33+.14*(i%3)
				_block(jar+Vector3.UP*h*.5,Vector3(.38,h,.38),[BRASS,Color("48dbb4"),rug][i%3])
				_block(jar+Vector3.UP*(h+.08),Vector3(.19,.16,.19),LINEN)
		2:
			_block(at+Vector3.UP*1.055,Vector3(3.7,.025,1.45),LINEN)
			for i in 9:
				_block(at+Vector3((i-4)*.34,1.08,.34*sin(i)),Vector3(.31,.045,.28),rug if i<6 else WOOD)
			for side in [-1,1]:
				_block(at+Vector3(1.64*side,1.2,0),Vector3(.23,.23,1.56),BRASS)
		3:
			for i in 3:
				var lamp := at+Vector3(1.2*(i-1),1.04,0)
				_block(lamp+Vector3.UP*.5,Vector3(.6,1.,.6),BRASS).add_to_group("lights")
				for h in [.08,.92]:
					_block(lamp+Vector3.UP*h,Vector3(.72,.18,.72),WOOD)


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


func _partition(anchor: Vector3, span: float, panel: Color, along_z := false) -> void:
	# A low dividing screen keeps the walkable aisle visible from above.
	var width := .24 if along_z else span
	var depth := span if along_z else .24
	_block(anchor+Vector3.UP*.76,Vector3(width,1.52,depth),panel,true)
	_block(anchor+Vector3.UP*1.55,Vector3(width+.06,.12,depth+.06),WOOD)
	for sign_x in [-1,1]:
		var end: Vector3 = anchor+(Vector3.BACK if along_z else Vector3.RIGHT)*(sign_x*span*.5)
		_block(end+Vector3.UP*.86,Vector3(.28,1.72,.28),WOOD)
		_block(end+Vector3.UP*1.77,Vector3(.29,.14,.29),BRASS)


func _cot(bed: Vector3, rug: Color) -> void:
	_block(bed+Vector3.UP*.41,Vector3(2.6,.82,4.2),WOOD,true)
	_block(bed+Vector3.UP*.89,Vector3(2.43,.18,4.08),LINEN)
	_block(bed+Vector3(0,1.03,.64),Vector3(2.48,.17,2.88),rug)
	_block(bed+Vector3(0,1.1,-1.31),Vector3(1.77,.3,.8),LINEN)


func build(site: String, role: String, paint: ShaderMaterial, count: int) -> void:
	settlement = site
	var index := role.trim_prefix("home").to_int()
	var seed_value := (site+"/"+role).hash()
	half_width = 9.+index+posmod(seed_value,9)*.1
	var boards := 27+index*2+posmod(seed_value/37,6)
	back = 6.-boards*.6
	var mid := (back+6.)*.5
	var side := 1. if seed_value%2 else -1.
	var rug: Color = RUGS[index%4]
	var bed := Vector3(side*(half_width-2.),0,back+3.6+index*.9)
	var trim: Color = [Color("d17883"),Color("c28a75"),Color("667a9a"),Color("955173")][index]
	var hearth := Vector3(-side*(half_width-3.),0,back+.83)
	var stores := Vector3(-side*(half_width-3.8),0,4.35)
	var shelf := Vector3(-half_width+.85,0,3.74)
	_block(Vector3(0,-0.6,0),Vector3(125,0.1,125),Color("100f20"))
	_block(Vector3(0,-.24,mid),Vector3(half_width*2+.2,.42,boards*.6+.2),INK)
	for i in boards:
		_block(Vector3(0,-.05,i*.6+back+.3),Vector3(half_width*2,.1,.58),OAK.darkened(.12+.04*(i%3)))
	for i in 2:
		var wall := Node3D.new()
		add_child(wall)
		wall.rotation.y = i*PI/2
		if i:
			wall.position.z = mid
		var edge := -half_width if i else back
		var span := boards*.6 if i else half_width*2
		var blocks := [
			[0,1.9,edge,span,3.8,0.3,trim],
			[0,0.43,edge+0.16,span,0.86,0.23,WOOD],
			[0,3.74,edge,span+0.4,0.35,0.55,WOOD],
			[0,2.25,edge+0.2,2.65,2.25,0.2,WOOD],
			[0,2.25,edge+0.34,2.35,1.96,0.12,BRASS],
			[0,2.25,edge+0.46,0.14,2.1,0.12,WOOD],
			[0,2.25,edge+0.46,2.5,0.14,0.12,WOOD],
			[0,1.15,edge+0.4,3.0,0.19,0.66,WOOD]]
		for x in [-span/2,-span*.32,-2.,2.,span*.32,span/2]:
			blocks.append([x,1.85,edge+0.12,0.33,3.7,0.41,WOOD])
		for b in blocks:
			var piece := _block(Vector3(b[0],b[1],b[2]),Vector3(b[3],b[4],b[5]),b[6])
			piece.reparent(wall,false)
	# Woven carpet, blanket, pillow and timber bed.
	for i in 4:
		_block(Vector3(0,0.01+i*0.01,0),Vector3(7-i*0.37,0.015,6-i*0.37),[WOOD,rug,BRASS,rug][i])
	for end in [-1,1]:
		for j in range(-3,4):
			_block(Vector3(j*0.75,0.056,end*2.0),Vector3(0.23,0.015,0.23),LINEN).rotation.y = PI/4
	_cot(bed,rug)
	_block(hearth+Vector3.UP*1.22,Vector3(3.12,2.44,1.35),WOOD,true)
	_block(hearth+Vector3(0,.85,.69),Vector3(2.35,1.7,.15),INK)
	_block(hearth+Vector3(0,2.39,.1),Vector3(3.46,.25,1.73),OAK)
	for i in 5:
		var flame := _block(hearth+Vector3(-.64+.32*i,.44,.82),Vector3(.32,.65+i%2*.56,.24),BRASS if i%2 else Color("fe683e"))
		flame.rotation.z = .2
		flame.add_to_group("lights")
	_block(shelf+Vector3.UP*.59,Vector3(1.16,1.18,2.96),WOOD,true)
	for i in 8:
		_block(shelf+Vector3(.1,1.55,-.99+i*.264),Vector3(.71,.83+.19*(i%3),.22),[rug,BRASS,INK,LINEN][i%4])
	# Every building has a separate work area, storage and a clear front aisle.
	match index:
		0:
			_partition(Vector3(side*(half_width-2.6),0,back+6.),5.2,WOOD)
			_display(Vector3(-side*(half_width-3.45),0,mid+.5),0,rug)
			_display(Vector3(side*(half_width-3.45),0,1.45),0,rug)
			# Short lengths of dyed cloth drying behind the till.
			for i in 5:
				var post := Vector3((i-2)*.78,0,back+2.35)
				_block(post+Vector3.UP*1.05,Vector3(.71,1.88,.14),RUGS[i%4],true)
				_block(post+Vector3.UP*.43,Vector3(.71,.13,.15),BRASS)
			_block(Vector3(0,2.03,back+2.35),Vector3(4.3,.16,.25),WOOD)
		1:
			_partition(bed-Vector3.RIGHT*side*2.1,5.,rug,true)
			# Keep the forge on the hearth side, away from the door and residents.
			var anvil := hearth+Vector3(side*1.3,0,3.45)
			_block(anvil+Vector3.UP*.34,Vector3(1.38,.68,1.18),WOOD,true)
			for j in 4:
				var rack := Vector3(side*(3.+j*.84),0,back+.52)
				_block(rack+Vector3.UP*1.15,Vector3(.14,2.3,.14),OAK)
				_block(rack+Vector3(.17,2.07,0),Vector3(.74,.53,.22),Color("a591be"))
			_block(Vector3(side*4.3,.39,back+.52),Vector3(4.2,.78,.92),WOOD,true)
		2:
			var table := Vector3(0,0,back+4.3)
			_display(table,2,rug)
			for x in [-1.45,0.,1.45]:
				for z in [-1.75,1.75]:
					_block(table+Vector3(x,.32,z),Vector3(.88,.64,.88),WOOD,true)
					_block(table+Vector3(x,.68,z),Vector3(.94,.12,.94),rug)
			_partition(Vector3(side*(half_width-5.),0,bed.z),7.,Color("766391"),true)
			_partition(Vector3(-side*(half_width-3.),0,mid+.5),6.,Color("766391"))
			_display(Vector3(-side*(half_width-3.4),0,2.),2,rug)
		3:
			_partition(Vector3(0,0,mid-1.8),8.6,WOOD)
			for i in [-1,1]:
				_display(Vector3(i*(half_width-4.),0,1.85),3,rug)
				_display(Vector3(i*2.2,0,back+4.),3,rug)
			for i in range(-3,4):
				_block(Vector3(i*1.15,1.98,mid-1.8),Vector3(.58,.76,.55),BRASS)
				_block(Vector3(i*1.15,2.4,mid-1.8),Vector3(.72,.14,.72),WOOD)
	var details := MeshInstance3D.new()
	var art := People.Scenery.new()
	art.rng.seed = seed_value
	art.furnish(index,half_width,back,bed,hearth,stores)
	if index==1:
		art.smithy(hearth+Vector3(side*1.3,0,3.45))
	details.mesh = art.finish()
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
	crates.position = stores+Vector3.UP*.95
	crates.add_child(bounds)
	add_child(crates)
	var residents := People.tenants(index,count)
	residents.append(role)
	var places := [Vector3(-2.4,0,-1.5) if index==0 else Vector3(-side*2.6,0,mid+.7),
		Vector3(2.1,0,-2.7) if index==0 else Vector3(side*3.1,0,-1.8),
		Vector3(2.85,0,1.45),Vector3(-3.6,0,1.65),Vector3(.1,0,-5.4)]
	for i in residents.size():
		var npc := People.resident(site,residents[i],paint)
		npc.position = places[i]
		# Clear the raised carpet as well as the floorboards.
		Knight.project_shadow(npc,.05)
		add_child(npc)
	# A brass arrow marks the threshold even when the camera clips its label.
	for i in 3:
		_block(Vector3(0,.1,5.1+i*.24),Vector3(1.53-i*.5,.025,.18),BRASS)
	var door := _block(Vector3(0,0.045,5.38),Vector3(3,0.09,1.15),WOOD)
	door.set_meta("id",site+"/"+role+"/exit")
	door.set_meta("action","Leave house")
	door.add_to_group("interactions")
	door.add_child(People.WorldLabel.new("Outside",0.56,BRASS,0.54))
