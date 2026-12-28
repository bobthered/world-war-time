extends RefCounted
## Local weather and visible, dodgeable ground hazards. Keep roads safe.
var elapsed := 0.0
var timer := 0.0
var warning: MeshInstance3D
var message := ""
var mist := Color.TRANSPARENT
var sinking := 0.0
var terrain := ""
var next := 0.0
const RISKS := {"lava":"Eruption","ice":"Cracking ice","ruins":"Pressure plate","rocky":"Rockslide"}


func clear() -> void:
	if is_instance_valid(warning):
		warning.queue_free()
	warning = null
	timer = 0
	message = ""
	mist = Color.TRANSPARENT
	sinking = 0


func tick(w, c, local: Vector2, dt: float) -> void:
	elapsed += dt
	var p = w.player
	p.concealed = false
	var family: String = c.field.regions.habitat(local)
	var v: Vector2 = c.base+local
	var road: bool = c._path(v)<2.6 or v.length()<33 or (family=="marsh" and absf(v.x-8)<1.9 and v.y>=32 and v.y<=65)
	if family!=terrain or w.hours.clock.phase>0:
		clear()
		terrain = family
		if w.hours.clock.phase>0:
			return
	var storm := fposmod(elapsed,46.0)>33.0
	mist = Color.TRANSPARENT
	message = ""
	match family:
		"desert","ice":
			if storm:
				mist = Color("f9d28850") if family=="desert" else Color("ccedff60")
				message = "Sandstorm   •   Follow the road" if family=="desert" else "Blizzard   •   Seek the road"
				if not road:
					p.time_speed *= .67
		"marsh":
			mist = Color("819c9e36")
			if road or p.roll_time>0:
				sinking = 0
			else:
				sinking = minf(2.0,sinking+dt)
				p.time_speed *= 1.0-.28*sinking
				message = "Sinking   •   Roll or find a causeway"
		"meadow":
			if not road and sin(v.x*.18)+cos(v.y*.17)>.75:
				p.concealed = true
				p.time_speed *= .84
				message = "Tall grass   •   Hidden from distant foes"
		"forest":
			if not road:
				for foe in w.get_tree().get_nodes_in_group("enemies"):
					if foe.habitat=="forest" and not foe.alerted and foe.global_position.distance_to(p.position)<9:
						foe.alerted = true
						foe.cooldown = .1
						w.hud.notify("Ambush in the trees")
	if not RISKS.has(family):
		return
	if warning:
		timer -= dt
		message = RISKS[family]+"   •   Move!"
		warning.material_override.albedo_color = Color("ffbc44") if int(timer*10)%2 else Color("fc5143")
		if timer<=0:
			if p.position.distance_to(warning.position)<2.9 and not road:
				var vulnerable: bool = p.invulnerable<=0
				p.hit(16+3*c.danger,Vector3.ZERO,null,true)
				if vulnerable and family=="ice":
					p.frost = 3.0
				elif vulnerable and family=="lava":
					p.scorched = 3.0
			clear()
			next = elapsed+4.2
	elif not road and elapsed>=next:
		timer = 1.2 if family!="ruins" else .8
		warning = MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 2.9
		disc.bottom_radius = 2.9
		disc.height = .16
		warning.mesh = disc
		warning.position = p.position
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		warning.material_override = mat
		w.add_child(warning)
		if family=="rocky":
			var boulder: Node3D = c.ROCK.instantiate()
			for part in boulder.find_children("*","MeshInstance3D",true,false):
				part.material_override = c.paint
			warning.add_child(boulder)
			boulder.position.y = 14
			boulder.create_tween().tween_property(boulder,"position:y",0.0,timer).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func draw(hud) -> void:
	if mist.a>0:
		hud.draw_rect(Rect2(-hud.get_parent().offset,hud.get_viewport_rect().size),mist)
		var tint := Color(mist.r,mist.g,mist.b,.52)
		for i in 70:
			var width: float = hud.get_viewport_rect().size.x+45
			var pos: Vector2 = Vector2(fposmod(73*i-elapsed*105,width)-20-hud.get_parent().offset.x,fposmod(41*i+elapsed*26,480))
			hud.draw_line(pos,pos+Vector2(-9,2),tint)
	if message:
		hud._text(320,385,message,Color("ffe5a1"),13,true)
