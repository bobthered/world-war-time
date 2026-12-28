extends RefCounted
## Windup, action duration, maximum travel. An attack fixes its direction
## before its active frames. The second pass changes the escape side.
const CHAINS := {
	"fox":["jink","nip","spring","nip"],
	"deer":["gore","buck","bound"],
	"bear":["swat","brace","crush"],
	"hawk":["bank","stoop","rake"],
	"bobcat":["vault","left_claw","right_claw","recoil"],
	"wolverine":["lunge","tumble","whirl","lunge"]
}
const RANGE := {"fox":5.0,"deer":8.8,"bear":3.5,"hawk":10.0,"bobcat":6.8,"wolverine":4.8}
const BEATS := {
	"jink":[0.12,0.24,2.5],"nip":[0.29,0.34,6.7],"spring":[0.09,0.24,3.1],
	"gore":[0.72,0.51,11.0],"buck":[0.41,0.25,0.0],"bound":[0.15,0.42,3.3],
	"swat":[0.68,0.42,1.8],"brace":[0.22,0.33,1.6],"crush":[0.73,0.46,2.8],
	"bank":[0.26,0.44,4.3],"stoop":[0.56,0.52,13.0],"rake":[0.23,0.28,3.0],
	"vault":[0.61,0.43,8.3],"left_claw":[0.22,0.19,1.2],"right_claw":[0.16,0.22,1.5],"recoil":[0.14,0.31,2.8],
	"lunge":[0.39,0.27,5.5],"tumble":[0.12,0.27,2.6],"whirl":[0.31,0.42,1.7]
}
const DODGES := ["jink","spring","bound","brace","bank","vault","recoil","tumble"]
var side := 1.0
var speed := 0.0
var tell := 0.0
var flight_height := 1.35
var stride := 0.0
var gait := 0.0
var parts := {}
var rest := {}


func bind(body: Node3D) -> void:
	for part in body.get_children():
		if part is MeshInstance3D:
			parts[part.name] = part
			rest[part.name] = part.transform


func approach(actor, delta: float, offset: Vector3) -> Vector3:
	var forward := offset.normalized()
	var flank: float = actor.flank_side
	var pace: float = actor.speed
	var time: float = actor.phase
	match actor.behavior:
		"fox": # Cut across the trail, then accelerate on the return.
			return forward.rotated(Vector3.UP,sin(time*9.0)*0.92)*pace*(1.6+0.55*cos(time*9.0))
		"deer":
			return forward.rotated(Vector3.UP,0.25*flank)*pace*(1.8+0.51*sin(time*12))
		"bear":
			return forward*pace*(1.3+0.55*absf(sin(time*4)))
		"hawk":
			return forward.rotated(Vector3.UP,flank*0.88)*pace*1.85
		"bobcat": # Hold still between short stalking steps.
			if fmod(time,0.76)<0.24:
				return Vector3.ZERO
			return forward.rotated(Vector3.UP,0.49*flank)*pace*1.6
		_: # Wolverine commits to short straight lines, then reacquires.
			actor.burst -= delta
			if actor.burst<=0:
				actor.burst = 0.3
				actor.heading = forward
			return actor.heading*pace*2.25


func prepare(actor, offset: Vector3, world: Node3D) -> void:
	var name: String = CHAINS[actor.behavior][actor.index]
	var beat: Array = BEATS[name]
	actor.move = name
	actor.landed = false
	side = actor.flank_side * (1 if actor.cycle%2==0 else -1)
	actor.aim = offset.normalized() if offset.length()>0.01 else Vector3.FORWARD
	actor.body.rotation.y = atan2(actor.aim.x,actor.aim.z)
	tell = beat[0]
	actor.windup = tell
	actor.duration = beat[1]
	var reach: float = beat[2]
	match name:
		"jink","bank","tumble": actor.aim = actor.aim.rotated(Vector3.UP,side*1.25)
		"spring","recoil": actor.aim = actor.aim.rotated(Vector3.UP,-side*2.27)
		"bound": actor.aim = actor.aim.rotated(Vector3.UP,side*2.0)
		"brace": actor.aim = -actor.aim
		"buck": actor.body.rotation.y += PI
		"nip","lunge","swat","left_claw","right_claw","whirl":
			reach = clampf(offset.length()-0.8,0.0,reach)
		"gore":
			reach = minf(reach,offset.length()+2.0)
			actor._show_lane(reach)
		"crush","stoop","vault":
			reach = minf(reach,offset.length()+(1.4 if name=="vault" else 0.0))
			actor.destination = actor.position+actor.aim*reach
			var dest: Vector3 = actor.get_parent().to_global(actor.destination)
			var height: float = world.height_at(dest)
			if is_nan(height) or world.habitat_at(dest)!=actor.habitat:
				actor.destination = actor.position
				reach = 0
			else:
				actor.destination.y = height-actor.get_parent().global_position.y
			if name!="vault":
				actor._mark(actor.impact_radius())
				actor.marker.position = actor.destination-actor.position+Vector3.UP*0.18
	speed = reach/actor.duration


func evading(actor) -> bool:
	if actor.charge<=0:
		return false
	var t: float = 1.0-actor.charge/actor.duration
	return (actor.move in DODGES and t>0.1 and t<0.78) or (actor.move=="stoop" and t<0.68)


func perform(actor, delta: float, world: Node3D, offset: Vector3) -> void:
	var t: float = minf(1.0,1.0-(actor.charge-delta)/actor.duration)
	var name: String = actor.move
	actor.velocity = actor.aim*speed*(minf(1,actor.charge/delta))
	var hit := false
	var distance := offset.length()
	var dot: float = actor.aim.dot(offset.normalized())
	match name:
		"bank","jink","tumble":
			actor.velocity = actor.velocity.rotated(Vector3.UP,side*(0.5-t)*1.9)
		"swat","left_claw","right_claw":
			var handed := -1 if name=="right_claw" else 1
			var arc: Vector3 = actor.aim.rotated(Vector3.UP,handed*(0.5-t)*2.5)
			hit = distance<=(3.4 if name=="swat" else 2.65) and arc.dot(offset.normalized())>0.53 and t>0.18
		"gore": hit = distance<=2.5 and dot>0.42
		"buck": hit = t>0.22 and distance<=3.55 and dot>0.42
		"whirl": hit = distance<=2.82 and t>0.12
		"nip","rake","lunge": hit = distance<=(2.1 if name!="rake" else 2.55) and dot>0.18 and t>0.26
	actor.charge = maxf(0,actor.charge-delta)
	if hit and not actor.landed and world.clear_path(actor.global_position,world.player.global_position):
		actor.landed = true
		world.player.hit(actor.attack,offset.normalized(),actor)
	if actor.charge==0 and not actor.opening() and name not in ["crush","stoop"]:
		actor._finish()


func animate(actor, delta: float, travel: float) -> void:
	var body: Node3D = actor.body
	var kind: String = actor.behavior
	var name: String = actor.move
	var time: float = actor.phase
	var active: bool = actor.charge>0
	var t: float = (1.0-actor.charge/actor.duration) if active else 0.0
	var wind: float = 1.0-actor.windup/tell if actor.windup>0 else 0.0
	var arc := sin(PI*t)
	var prep := wind if not active else (1.0-t)
	for part in parts:
		parts[part].transform = rest[part]
	body.rotation.x = 0
	body.rotation.z = 0
	body.position.y = 0
	body.scale.y = 1
	if name:
		body.rotation.y = atan2(actor.aim.x,actor.aim.z)
		if name in ["buck","brace"]:
			body.rotation.y += PI
	var head: Node3D = parts.Head
	var tail: Node3D = parts.Tail
	head.rotation.y = 0 if actor.alerted else sin(time*2)*0.32
	tail.rotation.y = sin(time*4)*0.32
	if kind=="hawk":
		var altitude := 0.35 if actor.opening() else 1.35+0.1*sin(time*8)
		var beat := 0.64*sin(time*13)
		if name=="bank":
			body.rotation.z = side*arc*0.96
			altitude += t*2.65
			beat = -0.17
		elif name=="stoop":
			altitude = 4.0-3.82*t*t
			body.rotation.x = 0.63*arc
			beat = -1.09*arc
		elif name=="rake":
			altitude = 0.24+arc*0.55
			beat = 0.91*arc
		flight_height = move_toward(flight_height,altitude,delta*18)
		body.position.y = flight_height
		for i in 2:
			var wing: Node3D = parts["Wing%d"%i]
			wing.rotation.z = (2*i-1)*beat
			wing.rotation.y = (2*i-1)*arc*(0.78 if name=="stoop" else 0.2)
			parts["Foot%d"%i].rotation.x = -1.04*arc if name=="rake" else 0.74
		head.rotation.x = 0.35 if actor.alerted else 0.14
		tail.rotation.x = 0.28*sin(time*4)
		actor.bar.position.y = flight_height+2.13
		return
	var length: float = {"fox":2.3,"deer":4.8,"bear":3.8,"bobcat":2.85,"wolverine":2.1}[kind]
	stride = fmod(stride+travel*TAU/length,TAU)
	gait = move_toward(gait,1.0 if travel>0.001 else 0.0,delta*15)
	var bounce := absf(sin(stride))*gait
	body.position.y = bounce*(0.23 if kind=="deer" else 0.075)
	for i in 4:
		var leg: Node3D = parts["Leg%d"%i]
		var foot := stride+(PI if i in [1,2] else 0.0)
		if kind=="bear":
			foot = stride+PI*(i%2)+0.87*(i/2)
		elif kind=="deer" or name in ["nip","lunge"]:
			foot = stride+PI*(i/2)+0.59*(i%2)
		leg.rotation.x = cos(foot)*gait*(0.39 if kind=="bear" else 0.73)
		leg.position.y += maxf(0,sin(foot))*gait*0.21
	if not actor.alerted:
		head.rotation.x = (0.51 if kind=="deer" else 0.19)*(1+sin(time*2.8))
	match kind:
		"fox":
			tail.rotation.y = sin(time*7)*0.47+arc*side*0.82
			tail.rotation.x = 0.25*sin(stride)*gait
			if name in ["jink","spring"]:
				body.rotation.z = side*0.47*arc
				body.position.y += arc*(0.84 if name=="spring" else 0.35)
				head.rotation.y = -side*0.89
			elif name=="nip":
				body.scale.y = 1.0-0.33*prep
				head.position.z += 0.43*arc
				head.rotation.x = 0.37*arc
		"deer":
			if name=="gore":
				head.rotation.x = 1.24*(wind if not active else 1.0-0.38*t)
				parts.Leg0.rotation.x += 0.46*sin(29*time)*wind
			elif name=="buck":
				body.rotation.x = 0.33*arc
				body.position.y += 0.67*arc
				for i in [2,3]:
					parts["Leg%d"%i].rotation.x = 1.37*arc
			elif name=="bound":
				body.position.y += 1.55*arc
				for i in 4:
					parts["Leg%d"%i].rotation.x = (-1.12 if i<2 else 1.1)*arc
		"bear":
			body.rotation.z = 0.095*sin(stride)*gait
			if name=="swat":
				body.rotation.y += (prep-arc)*0.82
				parts.Leg0.rotation.x = -1.97*prep-0.96*arc
				parts.Leg0.rotation.z = 1.27*(arc-prep)
			elif name=="brace":
				body.scale.y = 1-0.31*arc
				head.rotation.x = 0.51*arc
			elif name=="crush":
				var rear := wind if not active else 1.0-t*t
				body.rotation.x = -0.86*rear
				body.position.y = 0.95*rear
				for i in 2:
					parts["Leg%d"%i].rotation.x = -1.54*rear
		"bobcat":
			body.scale.y = 0.8 if actor.alerted and not name else 1.0
			if name in ["vault","recoil"]:
				body.scale.y = 1.0-0.43*wind
				body.position.y += arc*(1.9 if name=="vault" else 0.64)
				body.rotation.y += PI*t if name=="vault" else PI
				body.rotation.z = side*arc*0.41
				for i in 4:
					parts["Leg%d"%i].rotation.x = (-1.0 if i<2 else 1.18)*arc
			elif name:
				var left := name=="left_claw"
				var paw: Node3D = parts.Leg0 if left else parts.Leg1
				paw.rotation.x = -1.52*arc
				paw.rotation.z = (1.0 if left else -1.0)*prep
				body.rotation.y += (1 if left else -1)*(0.5-t)*1.28
		"wolverine":
			if name=="tumble":
				body.rotation.z = TAU*side*t
				body.position.y += (1-cos(TAU*t))*0.59
				body.scale.y = 1.0-0.31*arc
			elif name=="whirl":
				body.rotation.y += TAU*side*t
				for i in 2:
					parts["Leg%d"%i].rotation.z = (2*i-1)*1.53*arc
			elif name=="lunge":
				head.position.z += 0.37*arc
				head.rotation.x = -0.48*arc
				body.position.y += 0.51*arc
