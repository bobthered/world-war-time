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
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://assets/traveler_shadow.gdshader")
	ink.set_shader_parameter("floor_y",floor_y)
	for mesh in find_children("*","MeshInstance3D",true,false):
		var shadow := MeshInstance3D.new()
		shadow.name = "GroundShadow"
		shadow.mesh = mesh.mesh
		shadow.material_override = ink
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadow.extra_cull_margin = 2.0
		mesh.add_child(shadow)
	return ink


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


# Per-foot samples across one cycle. Each key holds forward travel, ankle
# clearance and toe pitch. During stance the foot travels back at a steady
# rate. The heel folds under the body before the next contact.
const WALK := [
	Vector3(.337,.011,-.17), Vector3(.255,0,0), Vector3(.174,0,0),
	Vector3(.091,0,0), Vector3(.007,0,0), Vector3(-.079,0,0),
	Vector3(-.162,0,0), Vector3(-.245,.015,.07), Vector3(-.32,.068,.34),
	Vector3(-.374,.147,.73), Vector3(-.285,.205,.88), Vector3(-.089,.171,.65),
	Vector3(.095,.096,.22), Vector3(.271,.063,-.11), Vector3(.349,.039,-.24)
]
const RUN := [
	Vector3(.356,.018,-.11), Vector3(.19,0,0), Vector3(.002,0,0),
	Vector3(-.197,.015,.08), Vector3(-.402,.103,.49), Vector3(-.583,.235,.97),
	Vector3(-.703,.374,1.28), Vector3(-.711,.535,1.51), Vector3(-.54,.607,1.62),
	Vector3(-.31,.566,1.41), Vector3(-.073,.421,1.0), Vector3(.182,.322,.56),
	Vector3(.389,.261,.12), Vector3(.505,.192,-.13), Vector3(.474,.103,-.22)
]
const HIP := Vector3(0,.948,0)
const NECK := Vector3(0,1.56,0)
var base := Transform3D.IDENTITY
var lead := Vector3.ZERO
var trailing := Vector3.ZERO
var blade := Vector3.ZERO
var guard_angle := Vector3.ZERO
var left_step := Vector3.ZERO
var right_step := Vector3.ZERO
var left_pitch := 0.0
var right_pitch := 0.0
var stance := 0.0


static func _foot(track: Array, cycle: float) -> Vector3:
	var f := fposmod(cycle,1.0)*track.size()
	var i := floori(f)
	var a: Vector3 = track[i]
	return a.cubic_interpolate(track[(i+1)%track.size()],track[i-1],track[(i+2)%track.size()],f-i)


func _body(hip: Vector3, tilt: Vector3, head: float, hip_yaw := 0.0) -> void:
	var turn := Basis.from_euler(tilt)
	var torso := Transform3D(turn,hip-turn*HIP)
	base = Transform3D(Basis(Vector3.UP,hip_yaw),hip)
	$TravelerBody.transform = torso
	$Vest.transform = torso
	# Head counter-rotates to track the target while the shoulders wind up.
	var look := Basis.from_euler(Vector3(head,-tilt.y*.55,-tilt.z*.58))
	$Head.transform = torso*Transform3D(look,NECK-look*NECK)
	$Hat.transform = $Head.transform
	var belt := Transform3D(base.basis,hip-base.basis*HIP)
	$Belt.transform = belt
	$Faulds.transform = belt


func _legs(left: Vector3, right: Vector3, pitch_l: float, pitch_r: float, spread: float) -> void:
	for i in 2:
		var side := float(2*i-1)
		var ankle := left if i==0 else right
		var pitch := pitch_l if i==0 else pitch_r
		# Keep the boot above ground when rolling from heel to toe.
		var floor_y := .086*cos(pitch)+(.195 if pitch>0 else -.075)*sin(pitch)
		ankle.y = maxf(floor_y,ankle.y)
		feet[i].position = legs[i].place(base*Vector3(side*.105,0,0),ankle,
			Vector3(side*spread,0,1),THIGH,SHIN)
		feet[i].rotation = Vector3(pitch,side*spread*.54,0)


func _arms(main: Vector3, other: Vector3, weapon_angle: Vector3, shield_angle: Vector3) -> void:
	var torso: Transform3D = $TravelerBody.transform
	grip.position = sword_arm.place(torso*Vector3(-.231,1.448,0),main,
		Vector3(-.68,-.64,-.82),ARM,FOREARM)
	# The long axis runs up the mesh. Twist the edge around that axis so
	# pronating the wrist never deflects a thrust away from its target.
	grip.basis = Basis(Vector3.UP,weapon_angle.y)*Basis(Vector3.RIGHT,weapon_angle.x)*Basis(Vector3.UP,weapon_angle.z)
	$Shield.position = guard_arm.place(torso*Vector3(.231,1.448,0),other,
		Vector3(.68,-.64,-.82),ARM,FOREARM)
	$Shield.rotation = shield_angle


func pose(phase: float, breath: float, walking: bool, run: bool, guard: float,
		weapon: int, shield: bool, fishing := false, weight := 1.0) -> void:
	position = Vector3.ZERO
	sword.visible = weapon==0
	axe.visible = weapon==1
	grip.visible = not fishing
	$Shield.visible = shield and not fishing
	var armed := weapon>=0 or shield
	var move := weight if walking else 0.0
	var spread := .389 if armed else lerpf(.261,.389,guard)
	var depth := .234 if armed else lerpf(.188,.234,guard)
	var hip := Vector3(-.023,.85 if armed else .906,0)
	var tilt := Vector3(.2 if armed else .061,-.32 if armed else -.11,-.033)
	tilt.x += .019*breath
	hip.y += .006*breath
	lead = Vector3(-.395,.978+.018*breath,.32) if weapon>=0 else Vector3(-.333,.962+.013*breath,.191)
	trailing = Vector3(.358,1.169,.452) if shield else Vector3(.336,1.014,.254)
	blade = Vector3(.97+.052*breath,.69,-.32)
	guard_angle = Vector3(-.08,.68,-.16)
	left_step = Vector3(-spread,.086,-depth)
	right_step = Vector3(spread,.086,depth)
	left_pitch = 0
	right_pitch = 0
	stance = .65
	var hips := .17
	if move>0.0:
		var cycle := phase/TAU
		var a := _foot(RUN if run else WALK,cycle)
		var b := _foot(RUN if run else WALK,cycle+.5)
		var drive := cos(phase-.38)
		var passing := sin(phase*2-.18)
		var sway := sin(phase+.24)
		var lean := .46 if run else .164
		var lift := .838-.083*passing if run else .898-.023*passing
		hip = hip.lerp(Vector3(-.045*sway,lift,0),move)
		hips = lerpf(hips,drive*(.286 if run else .185),move)
		tilt = tilt.lerp(Vector3(lean+.048*passing,-drive*(.38 if run else .24),-.067*sway),move)
		var track := .097 if run else .117
		left_step = left_step.lerp(Vector3(-track,.086+a.y,a.x),move)
		right_step = right_step.lerp(Vector3(track,.086+b.y,b.x),move)
		left_pitch = a.z*move
		right_pitch = b.z*move
		stance = lerpf(stance,.13,move)
		# The forward arm opposes the forward thigh. A shield is carried
		# further out, and the sword point stays high during a dash.
		var swing := .445 if run else .307
		var hand_y := 1.104 if run else .932
		var travel := .263 if run else .136
		var left := Vector3(-.352,hand_y-.176*drive+.089*drive*drive,travel-swing*drive)
		var right := Vector3(.352,hand_y+.176*drive+.089*drive*drive,travel+swing*drive)
		if weapon>=0:
			left += Vector3(-.062,.031 if run else .13,.115)
		if shield:
			right = Vector3(.446,1.154+.089*drive,.25+drive*.377)
		lead = lead.lerp(left,move)
		trailing = trailing.lerp(right,move)
		blade = blade.lerp(Vector3(.49+.25*drive,.28,-.15-.23*drive),move)
		guard_angle = guard_angle.lerp(Vector3(.19,.95-.54*drive,.48*drive),move)
	if guard>0:
		hip.y -= .068*guard
		tilt = tilt.lerp(Vector3(.31,-.42,-.12),guard)
		trailing = trailing.lerp(Vector3(.043,1.31,.58),guard)
		lead = lead.lerp(Vector3(-.422,1.03,.31) if armed else Vector3(-.187,1.413,.403),guard)
		guard_angle = guard_angle.lerp(Vector3(-.18,.084,-.08),guard)
		blade = blade.lerp(Vector3(2.03,-.46,-.33),guard)
	if fishing:
		lead = Vector3(-.114,1.145,.404)
		trailing = Vector3(.101,1.21,.45)
		tilt.x = .17
	_body(hip,tilt,-.112-tilt.x*.44,hips)
	_legs(left_step,right_step,left_pitch,right_pitch,stance)
	_arms(lead,trailing,blade,guard_angle)


# Commit the weight to the leading foot and key the wrist to the same
# unwrapped arc used by Player.touches. The off hand balances the cut.
func attack(combo: int, t: float, angle: float, chopping: bool, unarmed: bool) -> void:
	var load_up := smoothstep(0,.16,t)
	var release := smoothstep(.16,.72,t)
	var recover := smoothstep(.73,1,t)
	var mix_in := load_up*(1-recover)
	var thrust := sin(PI*t)
	var hip := Vector3(-.074,.842,-.102).lerp(Vector3(.084,.742,.189),release)
	var turn := lerpf(-.89,1.08,release)
	var tilt := Vector3(.13+.39*thrust,turn,.19-.36*release)
	var main := Vector3.ZERO
	var off := Vector3(.416,1.26,.28).lerp(Vector3(.55,1.26,-.157),release)
	var grip_angle := Vector3.ZERO
	var front := Vector3(.289,.086,.514)
	var rear := Vector3(-.349,.103,-.364)
	var shield_angle := Vector3(-.31,.61+release*1.57,.12+.57*release)
	var spin := combo==3 and not chopping
	if chopping:
		var chop := smoothstep(.26,.58,t)
		main = Vector3(-.266,1.918,.108).lerp(Vector3(-.246,.796,.764),chop)
		grip_angle = Vector3(lerpf(-.81,2.03,chop),-.12,0)
		tilt = Vector3(lerpf(-.16,.596,chop),-.37+.7*chop,.08)
		off = Vector3(.422,1.153,.135)
	elif spin:
		# The facing node supplies the full revolution. The shoulders drag
		# behind on entry and the inside knee folds under the finishing cut.
		var drop := smoothstep(.32,.67,t)
		var lift := sin(PI*drop)
		hip = Vector3(0,.88-.362*drop,.027)
		tilt = Vector3(.15+.43*drop,-.41+.64*release,-.28+.39*release)
		rear = Vector3(-.285,.095+.406*lift,-.456)
		front = Vector3(.159,.086,.322)
		main = Vector3(-.18,1.384-.55*drop,.75)
		grip_angle = Vector3(1.26+.48*drop,.028,-.34)
		off = Vector3(.376,1.118,-.272)
	elif combo==2:
		# Draw the hand past the hip, drive forward, then pull the elbow back.
		var drive := sin(PI*t)
		hip = Vector3(-.014,.866-.156*drive,.237*drive)
		tilt = Vector3(.096+.475*drive,-.54+1.18*drive,-.09)
		main = Vector3(-.347,1.19,-.18).lerp(Vector3(-.091,1.21,1.247),drive)
		grip_angle = Vector3(1.586,.025,-1.23)
		off = Vector3(.496,1.18,-.33*drive)
		front = Vector3(.234,.086,.65)
	else:
		# Raise behind the shoulder, sweep down across the lead knee,
		# and finish high on the opposite side.
		var cut := smoothstep(.13,.72,t)
		var up := 1.88-.88*sin(PI*cut)-.24*cut
		main = Vector3(sin(angle)*.692,up,cos(angle)*.734+.18)
		grip_angle = Vector3(.49+1.39*sin(PI*cut)+.38*cut,angle,-.38+cut*.81)
	if unarmed and not chopping:
		if combo==1:
			main = Vector3(-.27,1.249,.202).lerp(Vector3(-.058,1.321,1.113),thrust)
			tilt.y = -.59+1.14*thrust
		if not $Shield.visible:
			off = Vector3(.232,1.32,.429)
	var home := base.origin
	var old_tilt: Vector3 = $TravelerBody.rotation
	_body(home.lerp(hip,mix_in),old_tilt.lerp(tilt,mix_in),-.16,
		lerpf(.14,tilt.y*.34,mix_in))
	_legs(left_step.lerp(rear,mix_in),right_step.lerp(front,mix_in),
		lerpf(left_pitch,.24*release,mix_in),right_pitch*(1-mix_in),lerpf(stance,.46,mix_in))
	_arms(lead.lerp(main,mix_in),trailing.lerp(off,mix_in),blade.lerp(grip_angle,mix_in),
		guard_angle.lerp(shield_angle,mix_in))


func evade(t: float, slide: bool) -> void:
	if slide:
		var drop := smoothstep(0,.284,t)*(1-smoothstep(.642,1.0,t))
		var hip := base.origin.lerp(Vector3(.035,.173,.046),drop)
		var twist := Vector3(-.73,-.64,.49)
		_body(hip,$TravelerBody.rotation.lerp(twist,drop),.36*drop-.14)
		_legs(left_step.lerp(Vector3(-.452,.121,.301),drop),
			right_step.lerp(Vector3(.132,.1,.928),drop),left_pitch*(1-drop),right_pitch*(1-drop)-.5*drop,
			lerpf(stance,1.34,drop))
		_arms(lead.lerp(Vector3(-.515,.127,-.397),drop),
			trailing.lerp(Vector3(.45,.577,.045),drop),
			blade.lerp(Vector3(1.46,-2.24,-.18),drop),guard_angle.lerp(Vector3(-.58,1.39,1.11),drop))
		return
	# Rotate around a moving centre near the ribs. Pull the knees in before
	# going inverted, then open up early to catch the landing.
	var tuck := smoothstep(0,.32,t)*(1-smoothstep(.61,1,t))
	var roll := smoothstep(.064,.934,t)
	var pivot := Vector3(0,1.069,.137)
	var turn := Basis(Vector3.RIGHT,TAU*roll)
	var forward := rotation.y
	var centre := pivot - Vector3.BACK*.1*sin(TAU*t)
	var hip := base.origin.lerp(Vector3(0,.884,.016),tuck)
	_body(hip,$TravelerBody.rotation.lerp(Vector3(.686,-.17,.14),tuck),.515*tuck-.14)
	_legs(left_step.lerp(Vector3(-.24,.659,-.033),tuck),
		right_step.lerp(Vector3(.214,.651,.149),tuck),.68*tuck,.41*tuck,.3)
	_arms(lead.lerp(Vector3(-.417,1.121,.14),tuck),trailing.lerp(Vector3(.412,1.102,.149),tuck),
		blade.lerp(Vector3(1.48,-.31,0),tuck),guard_angle.lerp(Vector3(0,PI/2,0),tuck))
	# Keep the blade outside the shoulder and parallel to the floor.
	grip.basis = turn.inverse()*grip.basis
	basis = Basis(Vector3.UP,forward)*turn
	position = Basis(Vector3.UP,forward)*(centre-turn*pivot)
	# A fixed pivot puts the helmet through the floor when inverted.
	# Support the rotating pose on its lowest joint, never the capsule.
	var low: float = (transform*($Head.transform*Vector3(0,1.71,.038))).y-.165
	low = minf(low,(transform*base.origin).y-.165)
	for arm in [sword_arm,guard_arm]:
		low = minf(low,(transform*arm.upper.position).y-.142)
		low = minf(low,(transform*arm.lower.position).y-.09)
	for i in 2:
		low = minf(low,(transform*legs[i].lower.position).y-.09)
		var boot: Transform3D = transform*feet[i].transform
		for z in [-.075,.195]:
			low = minf(low,(boot*Vector3(0,-.086,z)).y)
			low = minf(low,(boot*Vector3(0,.044,z)).y)
	position.y -= low


# Start in the last equipped stance. Sink to one knee, fall back and settle.
func collapse(t: float) -> void:
	var sink := smoothstep(0,.62,t)
	var fall := smoothstep(.28,.94,t)
	var still := smoothstep(.65,1,t)
	var height := lerpf(.86,.395,sink)-.223*fall
	var hip := Vector3(-.045*sink,height,-.31*sink)
	var tilt := Vector3(.16+.36*sink-2.045*fall,.19*fall-.31,-.09+.15*sink)
	_body(hip,tilt,-.1+.32*sink-.22*still)
	_legs(left_step.lerp(Vector3(-.29,.095,-.31),sink).lerp(Vector3(-.3,.092,.57),fall),
		right_step.lerp(Vector3(.27,.105,.474),sink),-.99*fall,-1.01*fall,.48)
	_arms(lead.lerp(Vector3(-.625,.128,-.645),fall),
		trailing.lerp(Vector3(.582,.212,-.474),fall),
		blade.lerp(Vector3(1.5,-1.09,0),fall),guard_angle.lerp(Vector3(-1.54,.36,0),fall))


func recoil(amount: float) -> void:
	var hip := base.origin + Vector3(-.06,-.09,-.097)*amount
	_body(hip,$TravelerBody.rotation+Vector3(-.425,-.38,.186)*amount,-.16)
	_legs(left_step,right_step,left_pitch,right_pitch,stance)
	_arms(lead+Vector3(-.139,.2,-.211)*amount,trailing+Vector3(.105,.136,-.159)*amount,blade,guard_angle)
