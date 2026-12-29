extends CharacterBody3D
## One skeleton per species, independent telegraphs and movement signatures.
const NAMES := ["Glasswing","Cinder tusk","Veil reaper","The Gilded Hart"]
const TINT := ["ff528b","ff7d36","c281ff","ff335d"]
const SCALE := [1.16,1.32,1.45,1.81]
var index := 0
var hp := 0
var maximum := 0
var radius := 0.0
var mode := "idle"
var at := Vector2.ZERO
var origin := Vector2.ZERO
var aim := Vector2.ZERO
var time := 0.0
var step := 0.
var phase := 0.
var hit := 0.
var fire := 0.
var ember := 0.
var frost := 0.
var body := Node3D.new()
var mat := ShaderMaterial.new()
var limbs := []
var legs := []
var shadow
var tint: Color


func setup(w, kind: int, start: Vector2) -> void:
	index = kind
	at = start
	position = Vector3(at.x,0,at.y)
	body.rotation.y = atan2(-at.x,6.-at.y)
	tint = Color(TINT[index])
	maximum = [54,92,112,310][kind]
	hp = maximum
	radius = [.54,.98,.74,1.24][kind]
	mat.shader = preload("res://assets/vesper_ink.gdshader")
	mat.set_shader_parameter("actor",true)
	mat.set_shader_parameter("enemy",true)
	shadow = w.terrain.shadow(self,Vector2(3.4,2.7)*radius)
	add_child(body)
	body.scale = Vector3.ONE*SCALE[kind]
	w.part(body,"Spirit%d"%kind,mat)
	for s in [-1,1]:
		if kind!=1:
			var wing = w.part(body,"Wing" if kind==0 else "Arm%d"%kind,mat,Vector3(s*.44,1.22,0))
			wing.scale.x = s
			limbs.append(wing)
		if kind in [1,3]:
			for a in [-1,1]:
				var leg = w.part(body,"Leg%d"%kind,mat,Vector3(s*(.53 if kind==1 else .33),.82,a*.49-.35 if kind==1 else 0.))
				legs.append(leg)
				if kind==3:
					break
	time = .24+kind*.8


func wound(power: int) -> void:
	hp = maxi(0,hp-power)
	hit = .13
	if hp==0:
		mode = "fall"
		time = .62


func parried() -> void:
	mode = "recover"
	time = 1.55


func windup(dest: Vector2) -> void:
	origin = at
	aim = dest
	mode = "wind"
	time = [.74,.71,.48,1.03][index]


func animate(w, delta: float) -> void:
	if not visible:
		return
	if fire>0 and hp>0:
		fire -= delta
		ember -= delta
		if ember<=0:
			ember = .39
			wound(3)
			w.burst(at,Color("ff6619"),.46)
	if frost>0 and hp>0:
		frost -= delta
		delta *= .65
	phase += delta
	hit = maxf(0,hit-delta)
	mat.set_shader_parameter("sun",w.sun)
	mat.set_shader_parameter("flash",hit*7.)
	mat.set_shader_parameter("frost",frost>0)
	mat.set_shader_parameter("traveler",w.hero.position+Vector3.UP)
	if mode=="fall":
		time -= delta
		body.rotation.x += 2.2*delta
		body.position.y -= delta
		mat.set_shader_parameter("dissolve",1.-time/.62)
		if time<=0:
			mode = "dead"
			hide()
		return
	var start := at
	var to: Vector2 = w.here()-at
	var dir := to.normalized()
	var dist := to.length()
	if w.started:
		time -= delta
		match mode:
			"idle":
				if time<=0:
					mode = "stalk"
					time = .22
			"stalk":
				var stride := delta
				match index:
					0:
						at += (dir*clampf(dist-6.,-1.,1.)+dir.orthogonal()*.76)*stride*8.1
						if time<=0:
							windup(w.here())
					1:
						if dist>10.: at += dir*stride*7.
						elif time<=0: windup(at+dir*minf(dist+2.,11.))
					2:
						at += (dir*.61+dir.orthogonal()*sin(phase*3.9))*stride*7.6
						if dist<5.6 and time<=0:
							windup(w.here())
					3:
						at += dir*stride*4.6
						if dist<6.6 and time<=0:
							windup(at+dir*minf(dist,4.8))
			"wind":
				aim = w.constrain(aim,radius*.62) if index!=0 else aim
				if time<=0:
					if index==0:
						for a in [-.25,0.,.25]:
							w.bolts.append([at,(aim-at).normalized().rotated(a)*13.4,2.26])
						mode = "recover"
						time = 1.22
					else:
						mode = "rush"
						time = [0.,.37,.26,.64][index]
			"rush":
				var t := clampf(1.-time/[1.,.37,.26,.64][index],0.,1.)
				at = origin.lerp(aim,t)
				if index==1 and dist<1.45:
					w.hero.hit(27,w.point(dir),self)
				if time<=0 and mode=="rush":
					mode = "recover"
					time = [0.,1.26,.87,1.71][index]
					var reach: float = [0.,1.45,1.95,3.42][index]
					at = w.constrain(at,radius*.62)
					w.burst(at,tint,1.4 if index==3 else .75)
					if index!=1 and w.here().distance_to(at)<reach:
						w.hero.hit(38 if index==3 else 21,w.point(dir),self,index==3)
					if index==3:
						mode = "wave"
						time = .74
			"wave":
				if time<=0:
					mode = "recover"
					time = 1.52
					w.burst(at,Color("ffbd51"),1.14)
					if absf(dist-4.6)<.75:
						w.hero.hit(32,w.point(dir),self,true)
			"recover":
				if time<=0:
					mode = "stalk"
					time = .68
		if mode not in ["rush","wind","wave"]:
			for foe in w.foes:
				if foe==self or foe.hp<=0: continue
				var gap: Vector2 = at-foe.at
				at += gap.normalized()*clampf(radius+foe.radius-gap.length(),0.,delta*4.)
			if dist<radius+.42: at -= dir*minf(.13,radius+.42-dist)
		at = w.constrain(at,radius*.62)
	position = Vector3(at.x,0,at.y)
	if mode in ["idle","stalk"] and w.started:
		body.rotation.y = lerp_angle(body.rotation.y,atan2(dir.x,dir.y),minf(1.,delta*7.))
	var pace := start.distance_to(at)
	step += pace*3.9
	var breath := sin(phase*3.+index)
	var lift := 0.54+breath*.17 if index in [0,2] else .022*breath+absf(sin(step))*.07
	if mode=="rush" and index==3: lift += 2.5*sin(time*PI/.64)
	body.position.y = lift+hit*.9
	body.rotation.x = -.18*hit/.13+(.14 if mode=="wind" else (.26 if mode=="recover" else .024*breath))
	body.scale.y = SCALE[index]*(.82 if mode=="wind" else (1.+.025*breath))
	for i in legs.size():
		legs[i].rotation.x = sin(step)*(1. if i in [0,3] else -1.)*.62
	for i in limbs.size():
		var arm = limbs[i]
		if index==0:
			arm.rotation.y = sin(phase*(21. if mode=="wind" else 13.))*.37*(-1. if i==0 else 1.)
			arm.rotation.x = -.22+.4*cos(phase*13.)
		else:
			var angle := .08*breath+.23*sin(step+i*PI)
			if mode=="wind": angle = -1.51
			if mode=="rush": angle = -.5+1.4*(1.-time)
			arm.rotation.x = lerp_angle(arm.rotation.x,angle,minf(1.,delta*11.))
			arm.rotation.z = (.42 if mode=="stalk" else .18)*(-1 if i==0 else 1)
