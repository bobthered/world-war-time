extends Node3D
## Geometry is authored in metres. All pose targets are relative to the facing
## direction, so neither the physics capsule nor the hit sectors are rotated.
const THIGH := 0.455
const SHIN := 0.475
const ARM := 0.32
const FOREARM := 0.318
const MATERIAL := preload("res://assets/knight.gdshader")

class Limb:
	var upper: Node3D
	var lower: Node3D

	func _init(first: Node3D, second: Node3D) -> void:
		upper = first
		lower = second

	# Two rigid links. The pole specifies the outside of the knee or elbow.
	func place(start: Vector3, goal: Vector3, pole: Vector3, a: float, b: float) -> Vector3:
		var axis := (goal-start).normalized()
		var distance := clampf(start.distance_to(goal),absf(a-b)+0.001,a+b-0.001)
		var along := (a*a-b*b+distance*distance)/(2.0*distance)
		var bend := pole.slide(axis).normalized()
		var middle := start+axis*along+bend*sqrt(maxf(0,a*a-along*along))
		var end := start+axis*distance
		upper.position = start
		lower.position = middle
		upper.quaternion = Quaternion(Vector3.DOWN,(middle-start).normalized())
		lower.quaternion = Quaternion(Vector3.DOWN,(end-middle).normalized())
		return end

@onready var sword_arm := Limb.new($LeftArm,$LeftWrist)
@onready var guard_arm := Limb.new($RightArm,$RightWrist)
@onready var legs := [Limb.new($LeftThigh,$LeftShin),Limb.new($RightThigh,$RightShin)]
@onready var feet := [$LeftFoot,$RightFoot]
# Each armor slot swaps its base meshes. Both variants use the same pivots.
@onready var clothes := [[$Head],[$TravelerBody,$LeftArm,$RightArm],[$LeftWrist,$RightWrist],
	[$LeftThigh,$RightThigh,$LeftShin,$RightShin],[$LeftFoot,$RightFoot]]
@onready var gear := [[$Hat],[$Vest,$LeftPlatedArm,$RightPlatedArm,$Cloak],
	[$LeftPlatedWrist,$RightPlatedWrist],
	[$LeftPlatedThigh,$RightPlatedThigh,$LeftPlatedShin,$RightPlatedShin],
	[$LeftPlatedFoot,$RightPlatedFoot]]
@onready var grip := Node3D.new()
@onready var sword := preload("res://assets/sword.glb").instantiate()
@onready var axe := preload("res://assets/axe.glb").instantiate()


func _ready() -> void:
	add_child(grip)
	grip.add_child(sword)
	grip.add_child(axe)
	for slot in gear:
		for item in slot:
			item.visible = false
	var paint := ShaderMaterial.new()
	paint.shader = MATERIAL
	for mesh in find_children("*","MeshInstance3D",true,false):
		mesh.material_override = paint
	var matte := paint.duplicate()
	matte.set_shader_parameter("gloss",0.085)
	for slot in clothes:
		for item in slot:
			item.material_override = matte
	pose(0,0,false,false,false,false,-1,false)


func armor(data) -> void:
	for i in gear.size():
		var worn: bool = data.wearing(i)
		for item in gear[i]:
			item.visible = worn
		for item in clothes[i]:
			item.visible = not worn
	# Keep the moving joints as direct references to the visible meshes.
	var arms: Array = gear[1] if data.wearing(1) else clothes[1]
	var wrists: Array = gear[2] if data.wearing(2) else clothes[2]
	var legs_now: Array = gear[3] if data.wearing(3) else clothes[3]
	sword_arm = Limb.new(arms[1],wrists[0])
	guard_arm = Limb.new(arms[2],wrists[1])
	for i in 2:
		legs[i] = Limb.new(legs_now[i],legs_now[i+2])
	feet = gear[4] if data.wearing(4) else clothes[4]


func pose(phase: float, breath: float, walking: bool, run: bool, guard: bool,
		tuck: bool, weapon: int, shield: bool, fishing := false) -> void:
	var pace := sin(phase) if walking else 0.0
	var dip := -0.073 if guard else -0.032
	if walking:
		dip += .025*absf(pace)-.037
	else:
		dip += 0.008*breath
	if tuck:
		dip = -0.16
	position.y = dip
	# Pitch the upper body from the hip. Keep the soles planted and grips
	# independent, including during a shield raise or a thrust.
	var lean := .105 if shield else .045
	if walking:
		lean = .26 if run else .1
	if tuck or guard:
		lean = .29
	var pivot := Vector3.UP*.948
	var tilt := Basis(Vector3.RIGHT,lean)
	var torso := Transform3D(tilt,pivot-tilt*pivot)
	$TravelerBody.transform = torso
	# Lift the gaze a little from the high camera, pivoting at the neck.
	var neck := Vector3.UP*1.56
	var look := Basis(Vector3.RIGHT,-.17)
	$Head.transform = torso*Transform3D(look,neck-look*neck)
	$Vest.transform = torso
	$Hat.transform = torso
	$Cloak.position = torso*Vector3(0,1.553,-.122)

	for i in 2:
		var side := float(2*i-1)
		var swing := side*pace
		var lift := maxf(0,side*cos(phase)) if walking else 0.0
		var spread := .392 if weapon>=0 or guard else .298
		var step := Vector3(side*spread,0.086-dip,side*0.195)
		if walking:
			step = Vector3(side*.127,.086-dip+lift*(.31 if run else .17),swing*(.42 if run else .32))
		if tuck:
			step = Vector3(side*.166,.59,-.26)
		feet[i].position = legs[i].place(Vector3(side*.105,.948,0),step,
			Vector3(side*(.13 if walking else .63),0,1),THIGH,SHIN)
		feet[i].rotation = Vector3(lift*.5,side*(.12 if walking else .41),0)
	$Cloak.rotation.x = .12+.08*breath+absf(pace)*.22+(.64 if run else 0.0)
	sword.visible = weapon==0
	axe.visible = weapon==1
	grip.visible = not tuck and not fishing
	$Shield.visible = shield and not tuck and not fishing
	var offhand := Vector3(.401,1.205,.425-.14*pace)
	$Shield.rotation = Vector3(-.19,.53,-.095)
	if guard:
		offhand = Vector3(.065,1.377,.59)
		$Shield.rotation = Vector3(-.19,.05,0)
	elif tuck or fishing:
		offhand = Vector3(.139,1.19,.32)
	elif not shield:
		offhand = Vector3(.291,1.18,.316-.22*pace)
	$Shield.position = guard_arm.place(torso*Vector3(.231,1.448,0),offhand,Vector3(.6,-.5,-1),ARM,FOREARM)
	var target := Vector3(-.46,1.077+.012*breath,.273+.18*pace)
	var angle := Vector3(1.845+.038*breath,-.465,0)
	if guard:
		target = Vector3(-.41,1.24,.281)
		angle = Vector3(.52,-.68,0)
	elif tuck or fishing:
		target = Vector3(-.13,1.16,.34)
	elif weapon<0:
		target = Vector3(-.288,1.142,.309+.18*pace)
	reach(target,angle)


func reach(target: Vector3, angle: Vector3) -> void:
	grip.position = sword_arm.place($TravelerBody.transform*Vector3(-.231,1.448,0),target,Vector3(-.67,-.55,-1),ARM,FOREARM)
	grip.rotation = angle


func attack(combo: int, t: float, angle: float, chopping: bool, unarmed: bool) -> void:
	var extend := sin(PI*t)
	if chopping:
		var arc := smoothstep(.13,.72,t)
		reach(Vector3(-.31,1.685-.626*arc,.401),Vector3(lerpf(-.4,2.0,arc),0,0))
	elif combo==2 or unarmed:
		reach(Vector3(-.22,1.289,.225+.39*extend),Vector3(1.55,0,0))
	elif combo==3:
		reach(Vector3(-.22,1.282,.61),Vector3(1.55,0,0))
		$Cloak.rotation.x += extend*.72
	else:
		reach(Vector3(-.21+sin(angle)*.533,1.275, .092+cos(angle)*.476),
			Vector3(1.55,angle,0))
