extends RefCounted
## The same discs drive the visible warning, impact animation and damage test.
## Place them under the attacker’s chunk so rebasing never shifts the aim.
var discs: Array[Dictionary] = []
var elapsed := 0.0
var length := 0.0
var origin: Vector3
var forward: Vector3
var side: Vector3
var parent: Node3D
var warning: StandardMaterial3D
var flash: StandardMaterial3D
var fired := 0


func clear() -> void:
	for disc in discs:
		if is_instance_valid(disc.node):
			disc.node.queue_free()
	discs.clear()
	parent = null


func _disc(x: float, z: float, radius: float, delay := 0.0) -> void:
	var node := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = maxf(0.1,radius-0.17)
	ring.outer_radius = radius
	ring.rings = 22
	ring.ring_segments = 4
	node.mesh = ring
	node.material_override = warning
	node.position = origin + side*x + forward*z
	node.position.y += 0.13
	node.scale.y = 0.48
	parent.add_child(node)
	discs.append({"node":node,"radius":radius,"delay":delay,"fired":false})
	length = maxf(length,delay+0.19)


func _arc(z: float, radius: float, start: float, span: float, count: int, size: float, beat: float) -> void:
	for i in count:
		var angle := start+span*i/count
		_disc(sin(angle)*radius,z+cos(angle)*radius,size,beat*i)


func _line(x: float, z: float, dx: float, dz: float, n: int, radius: float, beat: float, delay := 0.0) -> void:
	for i in n:
		_disc(x+dx*i,z+dz*i,radius,delay+beat*i)


func prepare(actor: Node3D, move: String, aim: Vector3, distance: float, tint: Color, world: Node3D) -> float:
	clear()
	parent = actor.get_parent()
	origin = actor.position
	forward = aim
	side = forward.cross(Vector3.UP)
	elapsed = 0
	length = 0
	fired = 0
	warning = StandardMaterial3D.new()
	warning.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	warning.albedo_color = Color("ff6b36").lerp(tint,0.3)
	flash = warning.duplicate()
	flash.albedo_color = tint.lightened(0.46)
	var d := clampf(distance,0.0,12.0)
	match move:
		"cross":
			_line(-3,d,1.5,0,5,0.96,0)
			_line(0,d-3,0,1.5,5,0.96,0,0.35)
		"horns":
			for s in [-1,1]:
				_line(2.3*s,d-3,-0.53*s,1,5,1.0,0.09)
		"pincer":
			for s in [-1,1]:
				_line(4*s,d,-s,0,5,1.12,0.11)
		"flight":
			_line(-3,d-3,1,1,7,1.13,0.06)
		"drill":
			_line(0,0,0,maxf(1.0,d/7.0),9,1.16,0.058)
		"blades":
			for s in [-1,1]:
				_line(0,d,1.2*s,0.85,4,1.01,0.085)
		"web":
			_arc(d,2.7,0,TAU,7,1.21,0)
			_disc(0,d,1.69,0.45)
		"hunt":
			_disc(0,d,2.36)
			_disc(0,d-3.7,1.53,0.32)
		"spores":
			for i in range(-2,3):
				_disc(i*1.75,d+(i%2)*1.64,1.43,absf(i)*0.2)
		"stampede":
			for s in [-1,0,1]:
				_line(s*2.06,d-3,0,1.65,4,1.19,0.11,0.13*absf(s))
		"shell": _arc(0,3.2,0,TAU,10,1.31,0)
		"coil": _arc(d,1.95,-PI*0.5,TAU,10,1.11,0.075)
		"spiral":
			for i in 11:
				_disc(sin(i*.81)*i*.39,d+cos(i*.81)*i*.39,1.24,i*.073)
		"fault":
			for i in 8:
				_disc(0.61 if i%2 else -0.61,d-4.5+1.5*i,1.31,i*.079)
		"swarm":
			_arc(d,1.8,0,TAU,3,1.74,.18)
			_disc(0,d,1.5,.61)
		"wake":
			for s in [-1,1]:
				_line(s*1.4,d+3,0,-1.6,5,1.54,.08)
		"petals":
			_disc(0,d,1.5)
			_arc(d,2.72,0,TAU,5,1.36,.072)
		"antlers":
			_line(0,d-3,0,1.4,3,1.1,.11)
			for s in [-1,1]:
				_line(s*1.38,d+1,s*.78,.98,3,1.03,.10,.27)
		"eclipse":
			_disc(0,d,2.03)
			_arc(d,3.76,0,TAU,10,1.42,0)
		"wheel": _arc(0,3.5,0,TAU,12,1.49,.052)
		"ricochet":
			_line(-3,d+2,1,-.68,4,1.15,.055)
			_line(1,d+.69,1,.69,3,1.15,.055,.22)
		"cleave": _arc(0,2,-1.44,3.6,6,1.67,.048)
		"talons":
			for s in [-1,0,1]:
				_line(2.66*s,d-1.8,0,1.2,4,.8,.06,(s+1)*.14)
		"scissors":
			_line(2.8,d+2.8,-1.4,-1.4,5,1.16,.06)
			_line(-2.8,d+2.8,1.4,-1.4,5,1.16,.06,.31)
		"burst": _disc(0,0,4.4)
		"thrust":
			_line(0,1.3,0,1.54,6,.93,0)
			_disc(0,10.4,1.77,.21)
		"orbit":
			for i in range(6):
				for s in [-1,1]:
					_disc(s*cos(i*.52)*2.7,d+s*sin(i*.52)*2.7,1.58,i*.108)
		"mortar":
			_disc(0,d,2.11)
			_disc(-2.9,d-1.6,1.76,.32)
			_disc(2.9,d+1.6,1.76,.64)
		"lance": _line(0,1,0,1.6,9,.9,.019)
		"hex":
			_arc(d,3,PI/6,TAU,6,1.54,.08)
			_disc(0,d,1.64,.57)
		"staff":
			_disc(0,d,1.73)
			_line(0,d,0,-maxf(.93,d/6),7,1.19,.095,.16)
		"flutter":
			for i in 9:
				_disc(2.24*sin(i*PI*.25),d+(i-4)*.92,1.21,.081*i)
	# Each habitat changes the footprint and beat as well as the hit effect.
	# These tell the player which escape routes will close during the cast.
	match actor.habitat:
		"forest": # Tangled roots pinch the two lateral exits.
			for s in [-1,1]:
				_disc(s*3.55,d,1.33,0.42)
		"desert": # A moving crest sweeps across the far side.
			_line(-3.6,d+2.47,1.8,0,5,1.06,.093,.27)
		"ice": # The center fractures a second time after an early roll.
			_disc(0,d,2.27,.57)
		"marsh": # Three delayed pools leave lanes at the diagonals.
			_arc(d,3.47,0,TAU,3,1.56,.12)
		"lava": # A trail erupts back toward the source.
			_line(0,d+1.87,0,-1.48,5,1.06,.122,.18)
		"ruins": # Inward collapse from outside the main glyph.
			_arc(d,4.66,PI*.25,TAU,4,1.49,.029)
			_disc(0,d,1.31,.69)
		"rocky": # Break retreat with an asymmetric fork.
			_line(-1.27,d+1.84,-1.1,1.04,3,1.16,.09,.22)
			_disc(2.57,d-1.44,1.82,.47)
	# Empty water and unavailable ground cannot carry these attacks.
	for disc in discs:
		var point: Vector3 = disc.node.global_position
		var y: float = world.height_at(point)
		disc.node.visible = not is_nan(y) and world.habitat_at(point)==actor.habitat
		if disc.node.visible:
			disc.node.global_position.y = y+0.14
	return length


func tick(delta: float, actor: CharacterBody3D, world: Node3D) -> void:
	elapsed += delta
	for disc in discs:
		var ring: MeshInstance3D = disc.node
		if not ring.visible:
			continue
		var age: float = elapsed-disc.delay
		if age < 0:
			ring.scale.y = 0.48 + 0.9*smoothstep(-0.24,0.0,age)
			continue
		if not disc.fired:
			disc.fired = true
			fired += 1
			ring.material_override = flash
			# Keep the warning outline but raise a visible impact at its center.
			var spike := MeshInstance3D.new()
			var tip := PrismMesh.new()
			tip.size = Vector3(0.38,0.32,0.38)
			spike.mesh = tip
			spike.material_override = flash
			spike.position.y = 0.1
			ring.add_child(spike)
			var offset: Vector3 = world.player.global_position-ring.global_position
			offset.y = 0
			if offset.length() <= disc.radius and world.clear_path(actor.global_position,world.player.global_position):
				var push: Vector3 = world.player.global_position-actor.global_position
				push.y = 0
				actor.signature_hit(world.player,push.normalized() if push else forward)
				if world.respawn:
					return
		ring.scale.y = 1.0+sin(minf(1,age/.18)*PI)*5.0
		if age >= .18:
			ring.hide()
