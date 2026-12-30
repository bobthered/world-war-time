extends Node3D
## Geometry is authored in metres. All pose targets are relative to the facing
## direction, so neither the physics capsule nor the hit sectors are rotated.
const THIGH := 0.24
const SHIN := 0.24
const ARM := 0.235
const FOREARM := 0.251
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
@onready var clothes := [[$Head],[$TravelerBody,$LeftArm,$RightArm,$Belt],[$LeftWrist,$RightWrist],
	[$LeftThigh,$RightThigh,$LeftShin,$RightShin],[$LeftFoot,$RightFoot]]
@onready var gear := [[$Hat],[$Vest,$LeftPlatedArm,$RightPlatedArm,$Faulds],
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
	pose(0,0,false,false,0,-1,false)


# Flatten the live pose along one light direction. The copy shares its
# source mesh and inherits every joint transform and visibility switch.
func add_ground_shadow(floor_y: float) -> ShaderMaterial:
	return project_shadow(self,floor_y)


static func project_shadow(figure: Node3D, floor_y: float) -> ShaderMaterial:
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://assets/traveler_shadow.gdshader")
	ink.set_shader_parameter("floor_y",floor_y)
	for mesh in figure.find_children("*","MeshInstance3D",true,false):
		var shadow := MeshInstance3D.new()
		shadow.name = "GroundShadow"
		shadow.mesh = mesh.mesh
		shadow.material_override = ink
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadow.extra_cull_margin = 2.0
		mesh.add_child(shadow)
	return ink


var finishes := {}


func armor(data) -> void:
	for i in gear.size():
		var worn: bool = data.wearing(i)
		if not finishes.has(i):
			finishes[i] = gear[i][0].material_override.duplicate()
		var roll: Array = data.book.fitted.get(str(i),[])
		finishes[i].set_shader_parameter("armor_dye",Vector3.ZERO if not roll else data.Patterns.dye(roll[0]))
		for item in gear[i]:
			item.material_override = finishes[i]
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


const HIP := Vector3(0,.58,0)
const FACE := Vector3(0,1.677,0)
const ANKLE := .15
const SHOULDER := .367
# Eight poses per stride cycle on the articulated model. The two feet
# share the contact, passing, trailing and lifted poses with opposite phases.
const STEPS := [1.0,.64,0.0,-.64,-1.0,-.64,0.0,.64]
const LIFT := [0.,0.,0.,0.,0.,.55,1.,.58]
var base := Transform3D.IDENTITY
var main_hand := Vector3.ZERO
var off_hand := Vector3.ZERO
var left := Vector3.ZERO
var right := Vector3.ZERO
var blade := Vector3.ZERO
var guard_angle := Vector3.ZERO


func _body(hip: Vector3, tilt: Vector3, look_up := .24, flutter := 0.) -> void:
	var turn := Basis.from_euler(tilt)
	var torso := Transform3D(turn,hip-turn*HIP)
	base = Transform3D(Basis(Vector3.UP,-tilt.y*.24),hip)
	$TravelerBody.transform = torso
	$Vest.transform = torso
	$Belt.transform = Transform3D(base.basis,hip-base.basis*HIP)
	$Faulds.transform = $Belt.transform
	# Present the face to the high camera and keep it readable during a cut.
	var look := Basis.from_euler(Vector3(-look_up,-tilt.y*.73,-tilt.z*.35))
	$Head.transform = torso*Transform3D(look,FACE-look*FACE)
	$Hat.transform = $Head.transform
	$Scarf.transform = torso*Transform3D(Basis(Vector3.RIGHT,flutter),Vector3(0,1.158,-.354))


func _legs(a: Vector3, b: Vector3) -> void:
	for i in 2:
		var side := float(2*i-1)
		feet[i].position = legs[i].place(base*Vector3(side*.174,0,0),a if i==0 else b,
			Vector3(.2*side,0,1),THIGH,SHIN)
		feet[i].rotation = Vector3(0,.138*side,0)


func _arms(main: Vector3, other: Vector3, angle: Vector3, block: Vector3) -> void:
	var torso: Transform3D = $TravelerBody.transform
	grip.position = sword_arm.place(torso*Vector3(-SHOULDER,.961,0),main,
		Vector3(-.73,-.58,-.67),ARM,FOREARM)
	grip.basis = Basis(Vector3.UP,angle.y)*Basis(Vector3.RIGHT,angle.x)*Basis(Vector3.UP,angle.z)
	$Shield.position = guard_arm.place(torso*Vector3(SHOULDER,.961,0),other,
		Vector3(.73,-.58,-.67),ARM,FOREARM)
	$Shield.rotation = block


func pose(phase: float, breath: float, walking: bool, run: bool, guard: float,
		weapon: int, shield: bool, fishing := false, weight := 1.0) -> void:
	position = Vector3.ZERO
	sword.visible = weapon==0
	axe.visible = weapon==1
	grip.visible = not fishing
	$Shield.visible = shield and not fishing
	var move := weight if walking else 0.0
	var key := posmod(roundi(phase*8.0/TAU),8)
	var drive: float = STEPS[key]*move
	var up: float = LIFT[key]*move
	var down: float = LIFT[(key+4)%8]*move
	var bounce := (1.-absf(STEPS[key]))*move
	var lift := .24 if run else .143
	var stride := .324 if run else .237
	var height := .553+.018*breath*(1.-move)+bounce*(.087 if run else .05)-.044*move-.061*guard
	var lean := (.312 if run else .115)*move+.067*guard
	var sway := (.114 if run else .078)*drive
	_body(Vector3(sway,height,0),Vector3(lean,-.153*drive-.24*guard,-sway),.285+lean*.4,
		.11*breath+move*(.96 if run else .45)+bounce*.18)
	left = Vector3(-.223,ANKLE+lift*up,stride*drive-.063*guard)
	right = Vector3(.223,ANKLE+lift*down,-stride*drive+.105*guard)
	_legs(left,right)
	var swing := (.369 if run else .265)*drive
	var hand := .638+.081*absf(drive)+.141*move*float(run)-.028*guard
	main_hand = Vector3(-.489,hand,.134-swing)
	off_hand = Vector3(.489,hand,.134+swing)
	if weapon>=0:
		main_hand += Vector3(-.042,.133,.081)
	if shield:
		off_hand = Vector3(.513,.864,.353+.44*swing)
	main_hand = main_hand.lerp(Vector3(-.552,.827,.267) if weapon>=0 else Vector3(-.22,.961,.413),guard)
	off_hand = off_hand.lerp(Vector3(.094,.992,.545),guard)
	blade = Vector3(1.775+.22*drive,-.59+.18*drive,.13)
	guard_angle = Vector3(-.12,.57-.14*drive,-.08).lerp(Vector3(-.16,.025,0),guard)
	if fishing:
		main_hand = Vector3(-.11,.848,.39)
		off_hand = Vector3(.13,.891,.393)
	_arms(main_hand,off_hand,blade,guard_angle)


# Hit windows remain continuous. The body holds its windup and follow-through
# while the sword follows the exact angle passed by the hit test.
func attack(combo: int, t: float, angle: float, chopping: bool, unarmed: bool) -> void:
	var weight := smoothstep(0,.115,t)*(1-smoothstep(.76,1,t))
	var cut := smoothstep(.13,.72,t)
	var push := sin(t*PI)
	var hip := Vector3(.085*push,.545-.111*push,.109*push)
	var tilt := Vector3(.14*push,lerpf(-.79,.86,cut),.163-.26*cut)
	var off := Vector3(.511,.881,.313-.58*cut)
	var main := Vector3(sin(angle)*.65,.899+.199*(1-push),cos(angle)*.69)
	var wrist := Vector3(1.48-.28*(1-push),angle,.17)
	if chopping:
		var chop := smoothstep(.22,.61,t)
		main = Vector3(-.563,1.296,.126).lerp(Vector3(-.412,.574,.628),chop)
		tilt = Vector3(lerpf(-.17,.42,chop),-.14+.56*chop,0)
		wrist = Vector3(lerpf(-.33,1.918,chop),-.18,0)
	elif combo==3:
		hip = Vector3(0,.494+.112*push,0)
		tilt = Vector3(.16,.26*push,-.17)
		main = Vector3(-.291,.913,.654)
		off = Vector3(.439,.786,-.355)
		wrist = Vector3(1.57,.08,0)
	elif unarmed and combo==1:
		# Hook with the lead hand, then drive straight on the second strike.
		tilt.y = -.84+1.64*cut
		main = Vector3(-.578+.67*cut,.86+.11*push,.18+.58*push)
		off = Vector3(.31,.91,.31)
	elif combo==2:
		tilt.y = -.62+1.46*push
		main = Vector3(-.417,.786,.048).lerp(Vector3(-.072,.91,.96),push)
		wrist = Vector3(PI/2,0,.65)
		off = Vector3(.507,.87,-.243*push)
	_body(base.origin.lerp(hip,weight),$TravelerBody.rotation.lerp(tilt,weight),.245,.56*weight)
	_legs(left.lerp(Vector3(-.301,ANKLE,-.14),weight),right.lerp(Vector3(.253,ANKLE,.259),weight))
	_arms(main_hand.lerp(main,weight),off_hand.lerp(off,weight),blade.lerp(wrist,weight),
		guard_angle.lerp(Vector3(-.22,1.18+cut,.07),weight))


func evade(t: float, slide: bool) -> void:
	var crouch := smoothstep(0,.26,t)*(1-smoothstep(.66,1,t))
	if slide:
		_body(base.origin.lerp(Vector3(0,.202,.07),crouch),Vector3(-.68,-.36,.19)*crouch,.25-.54*crouch)
		_legs(left.lerp(Vector3(-.433,.152,.234),crouch),right.lerp(Vector3(.163,.177,.532),crouch))
		_arms(main_hand.lerp(Vector3(-.581,.258,-.397),crouch),off_hand.lerp(Vector3(.514,.584,.102),crouch),
			blade.lerp(Vector3(1.525,-2.18,0),crouch),guard_angle.lerp(Vector3(-.36,1.14,.83),crouch))
		return
	var turn := Basis(Vector3.RIGHT,TAU*smoothstep(.078,.925,t))
	var facing := Basis(Vector3.UP,rotation.y)
	var pivot := Vector3(0,1.064,.21)
	_body(base.origin.lerp(Vector3(0,.582,0),crouch),Vector3(.54,0,.08)*crouch,.26-.71*crouch)
	_legs(left.lerp(Vector3(-.284,.432,.187),crouch),right.lerp(Vector3(.281,.45,.28),crouch))
	_arms(main_hand.lerp(Vector3(-.529,.996,.363),crouch),off_hand.lerp(Vector3(.573,.91,.298),crouch),
		blade.lerp(Vector3(1.543,-.47,0),crouch),guard_angle.lerp(Vector3(0,PI/2,0),crouch))
	grip.basis = turn.inverse()*grip.basis
	basis = facing*turn
	position = facing*(pivot-turn*pivot)
	var low: float = (transform*($Head.transform*FACE)).y-(.678 if $Hat.visible else .594)
	low = minf(low,(transform*base.origin).y-.33)
	for i in 2:
		var boot: Transform3D = transform*feet[i].transform
		low = minf(low,(transform*legs[i].lower.position).y-.17)
		for z in [-.139,.311]:
			low = minf(low,(boot*Vector3(0,-ANKLE,z)).y)
			low = minf(low,(boot*Vector3(0,.076,z)).y)
	position.y -= low


func collapse(t: float) -> void:
	var sink := smoothstep(0,.49,t)
	var fall := smoothstep(.2,.93,t)
	var height := .55-.254*sink+.215*fall
	_body(Vector3(0,height,-.184*sink),Vector3(.269*sink-1.789*fall,0,.07*sink),.18)
	_legs(left.lerp(Vector3(-.28,.247,.098),sink),right.lerp(Vector3(.263,.258,.145),sink))
	_arms(main_hand.lerp(Vector3(-.628,.23,-.56),fall),off_hand.lerp(Vector3(.529,.342,-.561),fall),
		blade.lerp(Vector3(1.54,-1.36,0),fall),guard_angle.lerp(Vector3(-1.54,.06,0),fall))


func recoil(amount: float) -> void:
	_body(base.origin+Vector3(0,-.062,-.087)*amount,Vector3(-.365,-.24,.19)*amount)
	_legs(left,right)
	_arms(main_hand+Vector3(-.085,.249,-.135)*amount,off_hand+Vector3(.1,.172,-.125)*amount,blade,guard_angle)
