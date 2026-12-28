extends RefCounted
## Joint pivots are authored in Blender. Stride advances only on accepted ground motion.
var legs: Array[Node3D] = []
var rest: Array[Vector3] = []
var head: Node3D
var tail: Node3D
var heights := Vector2.ZERO
var jaws: Array[Node3D] = []
var plates: Array[Node3D] = []
var stride := 0.0
var weight := 0.0


func bind(body: Node3D) -> void:
	if not body.has_node("Leg0"):
		return
	head = body.get_node_or_null("Head")
	if head:
		tail = body.get_node("Tail")
		heights = Vector2(head.position.y,tail.position.y)
	else:
		for side in 2:
			jaws.append(body.get_node("Jaw%d" % side))
			plates.append(body.get_node("Plate%d" % side))
			heights[side] = plates[side].position.y
	for i in (4 if head else 6):
		legs.append(body.get_node("Leg%d" % i))
		rest.append(legs[i].position)


func animate(delta: float, travel: float, time: float, move: String, preparing: bool, alert: bool) -> void:
	if legs.is_empty():
		return
	var airborne := move in ["jump","dive"] and not preparing
	var running := move == "rush" and not preparing
	var length := (4.6 if running else 2.65) if head else 1.65
	if not airborne:
		stride = fmod(stride + travel*TAU/length,TAU)
	weight = move_toward(weight,1.0 if travel > 0.001 and not airborne else 0.0,delta*13)
	for i in legs.size():
		# Alternate diagonal pairs or tripods. In a gallop the front feet land together.
		var beat := stride + (PI if i in [1,2,5] else 0.0)
		if running and head:
			beat = stride + i/2*PI + i%2*0.48
		var lift := maxf(0,sin(beat))*weight
		var swing := cos(beat)*weight
		var leg := legs[i]
		leg.position = rest[i]
		if head:
			leg.rotation.x = swing*(0.98 if running else 0.65)
			leg.position.y += 0.2*lift
			if airborne:
				leg.rotation.x = -0.8 if i < 2 else 0.85
		else:
			var side := signf(rest[i].x)
			leg.rotation.y = side*0.51*swing
			leg.rotation.z = side*(0.5 if airborne else 0.33*lift)
	if head:
		var bounce := absf(sin(stride))*weight*0.13
		head.position.y = heights.x+bounce
		tail.position.y = heights.y+bounce
		head.rotation.x = 0.42 if preparing else (0.10*sin(2*stride)*weight if alert else 0.23+0.18*sin(time*3))
		head.rotation.y = 0.0 if alert else 0.26*sin(time*2)
		tail.rotation.x = -0.52 if preparing else 0.12*cos(stride)*weight
		tail.rotation.y = 0.42*sin(time*4+stride) * (0.25 if alert else 1.0)
	else:
		for i in 2:
			var side := signf(plates[i].position.x)
			plates[i].position.y = heights[i]+0.08*side*sin(stride)*weight
			var spread := (0.7+0.16*sin(time*55)) if move in ["jump","dive"] else 0.0
			plates[i].rotation.z = move_toward(plates[i].rotation.z,side*spread,delta*9)
			var gape := (0.74 if preparing else -0.55) if move == "snap" else 0.12*sin(time*5)
			jaws[i].rotation.y = move_toward(jaws[i].rotation.y,side*gape,delta*19)
