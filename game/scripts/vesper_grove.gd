extends RefCounted
## Compose in metres around a navigable, unbroken lane. Batch by species.
var land := ShaderMaterial.new()
var mats := []
var batches := {}
var rocks := []
var rng := RandomNumberGenerator.new()
var shade := ShaderMaterial.new()
var stamp := PlaneMesh.new()
var lights := []


func shadow(parent, size: Vector2) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = stamp
	obj.material_override = shade
	obj.position.y = .033
	obj.scale = Vector3(size.x,1.,size.y)
	parent.add_child(obj)
	return obj


func add(key: String, p: Vector2, s: float, angle := 99., h := .0) -> void:
	if not batches.has(key):
		batches[key] = []
	var rot := angle if angle!=99. else rng.randf_range(-PI,PI)
	batches[key].append(Transform3D(Basis(Vector3.UP,rot).scaled(Vector3.ONE*s),Vector3(p.x,h,p.y)))
	if OS.has_feature("web") and (key.begins_with("Fern") or (p.length_squared()>225. and key.begins_with("Crag"))):
		return
	if key.begins_with("Yew") or key.begins_with("Crag") or key in ["Meridian","Beacon","Caps","Fern0","Fern1","Fern2"]:
		var r := (6.0 if key.begins_with("Yew") else (4.6 if key=="Meridian" else 2.7))*s
		batches.Shadow.append(Transform3D(Basis.IDENTITY.scaled(Vector3(r*1.34,1.,r)),Vector3(p.x+.24*s,.015,p.y)))


func grove(p: Vector2, i: int, s: float) -> void:
	add("Yew%d"%i,p,s)
	rocks.append([p,1.15*s])
	for j in (9 if p.length()<15. else 3):
		var q := p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(1.,2.8)*s
		if q.length()<9.: continue
		add("Crag%d"%(j%3) if j<3 else "Fern%d"%(j%3),q,s*rng.randf_range(.43,1.29))
	if p.length()<15.:
		var q := p-p.normalized()*1.36
		add("Caps",q,1.3)
		lights.append([q,.57,Color("23edcc"),19.])


func build(w) -> void:
	rng.seed = 77003
	stamp.size = Vector2.ONE
	shade.shader = preload("res://assets/vesper_shadow.gdshader")
	land.shader = preload("res://assets/vesper_land.gdshader")
	land.set_shader_parameter("lite",OS.has_feature("web"))
	land.set_shader_parameter("soil",preload("res://assets/vesper_soil.png"))
	land.set_shader_parameter("shore",Vector4(w.WATER.x,w.WATER.y,w.BANK.x,w.BANK.y))
	var earth := MeshInstance3D.new()
	earth.mesh = PlaneMesh.new()
	earth.mesh.size = Vector2(120,120)
	earth.material_override = land
	w.stage.add_child(earth)
	for strength in [0.,.06,.14]:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://assets/vesper_ink.gdshader")
		mat.set_shader_parameter("wind",strength)
		mats.append(mat)
	batches.Shadow = []
	add("Meridian",w.SHRINE,1.,-.13)
	rocks.append([w.SHRINE,1.64])
	lights.append([w.SHRINE,2.86,Color("40f8e2"),49.])
	for p in [Vector2(-7.,-.8),Vector2(7.6,-6.1)]:
		add("Beacon",p,1.,0.)
		lights.append([p+Vector2(.59,0),1.76,Color("ff781d"),43.])
		rocks.append([p,.26])
	for p in [Vector2(-10.6,-4),Vector2(-6.3,-9.6),Vector2(2.5,-12),Vector2(10.4,-7.2),Vector2(-12.5,6.6),Vector2(-14.3,10.1),Vector2(12.4,.3)]:
		grove(p,1,1.)
	for i in 24:
		var p := Vector2.from_angle(i*2.39)*rng.randf_range(15.,24.)
		if p.y<1.0 or absf(p.x)>14.:
			grove(p,i%3,rng.randf_range(.79,1.28))
	for i in 132:
		var p := Vector2.from_angle(rng.randf()*TAU)
		var q := p*rng.randf_range(11.5,18.1)
		if ((q-w.WATER)/w.BANK).length()<1.06: continue
		add("Fern%d"%(i%3),q,rng.randf_range(.62,1.82))
		if i%3==0:
			add("Crag%d"%(i%3),q,rng.randf_range(.5,1.38))
	for i in 85:
		var angle := rng.randf_range(0,TAU)
		var q: Vector2 = w.WATER+Vector2.from_angle(angle)*w.BANK*rng.randf_range(1.02,1.17)
		add("Reed",q,rng.randf_range(.47,1.88))
		if i%4==1:
			add("Crag%d"%(i%3),q,rng.randf_range(.17,.47))
		if i%9==0:
			add("Lily",q.lerp(w.WATER,rng.randf_range(.24,.45)),rng.randf_range(.5,1.3),angle,.02)
	for i in 271:
		var p := Vector2.from_angle(i*2.4)*rng.randf_range(2.5,13.)
		if ((p-w.WATER)/w.BANK).length()<1.01: continue
		if absf(p.x+sin(.33*p.y)*2.6+p.y*.28)<1.3: continue
		add("Scree",p,rng.randf_range(.32,.85))
		if p.length()>6.4:
			add("Reed",p,rng.randf_range(.27,1.14))
			if i%3==0:
				add("Fern%d"%(i/3%3),p,.45)
	for p in [Vector2(-5.4,-5.7),Vector2(-8.1,2.),Vector2(-5.6,8.6),Vector2(7.3,1.4),Vector2(3.7,7.),Vector2(1.5,-7.7)]:
		add("Crag1",p,.81)
		rocks.append([p,.59])
		add("Fern1",p+Vector2(.47,.24),.82)
		add("Caps",p+Vector2(-.5,.27),1.)
		lights.append([p+Vector2(-.5,.27),.51,Color("11ffb8"),21.])
	# Broken procession route. The worn centre stays clear for combat.
	for j in 45:
		var z := -12.+j*.61
		var mid := -sin(.33*z)*2.6-z*.28
		for side in [-1,1]:
			if rng.randf()<.38: continue
			var x: float = mid+side*rng.randf_range(.82,1.73)
			var loc := Vector2(x,z)
			if ((loc-w.WATER)/w.BANK).length()>1.1:
				add("Shard%d"%(j%3),loc,rng.randf_range(.47,1.08))
	for a in [-.89,.18,1.28,2.31,3.49,4.6]:
		add("Hourline",w.SHRINE,1.,a)
	for p in [Vector2(-8.21,-2.45),Vector2(7.72,-5.),Vector2(-6.,8.92)]:
		add("Pennon",p,1.,-.16)
		rocks.append([p,.25])
	for p in [Vector2(-4.3,-4.),Vector2(-6.9,3.3),Vector2(-5.2,8.1),Vector2(7.6,2.24),Vector2(-1.,-3.7),Vector2(-9.2,4.),Vector2(6.,5.),Vector2(2.,7.7)]:
		add("Briar",p,1.04)
		add("Briar",p+Vector2(.32,.56),.67)
	# Frame the southern rim below the sight line into the central clearing.
	for center in [Vector2(-12,13),Vector2(-6.7,15.3),Vector2(1.4,17.5),Vector2(7.,15.4),Vector2(14.,17.)]:
		if center.x < -5. or center.x > 10.:
			add("Yew0",center+Vector2(1.,5.6),rng.randf_range(.67,.95))
		add("Crag1",center,rng.randf_range(1.4,2.1))
		add("Caps",center-Vector2(.55,1.12),1.27)
		for i in 8:
			var p: Vector2 = center+Vector2.from_angle(i*2.4)*rng.randf_range(.9,2.32)
			add("Fern%d"%(i%3),p,rng.randf_range(1.45,2.6))
			if i%3==0:
				add("Crag%d"%(i%2),p,rng.randf_range(.63,1.14))
	for i in 34:
		var p := Vector2(rng.randf_range(-17.,17.),rng.randf_range(17.,22.))
		add("Reed",p,rng.randf_range(1.25,3.46))
		add("Fern2",p,2.42)
	for key in batches:
		# Thin non-interactive understory after generation so the seed, landmarks
		# and collision geometry stay identical across renderers.
		if OS.has_feature("web"):
			var kept := []
			for i in batches[key].size():
				var instance: Transform3D = batches[key][i]
				var r2 := instance.origin.length_squared()
				if key.begins_with("Yew") and r2>17.5*17.5:
					continue
				if key.begins_with("Crag") and r2>16.*16. and i%2==0:
					continue
				if (key.begins_with("Fern") or key in ["Reed","Scree"]) and r2>108. and i%3!=0:
					continue
				if key=="Shadow" and r2>17.5*17.5:
					continue
				kept.append(instance)
			batches[key] = kept
			if kept.is_empty():
				continue
		var obj := MultiMeshInstance3D.new()
		if OS.has_feature("web"):
			obj.lod_bias = .23 if key.begins_with("Yew") or key.begins_with("Fern") else .4
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = stamp if key=="Shadow" else w.kit[key]
		batch.instance_count = batches[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,batches[key][i])
		obj.multimesh = batch
		obj.material_override = shade if key=="Shadow" else mats[0]
		if key.begins_with("Fern") or key in ["Briar","Reed"]:
			obj.material_override = mats[2]
		elif key.begins_with("Yew") or key in ["Lily","Pennon"]:
			obj.material_override = mats[1]
		w.stage.add_child(obj)
	batches.clear()


func update(w) -> void:
	var actors := PackedVector4Array()
	for foe in w.foes:
		var p: Vector3 = foe.global_position+Vector3.UP*foe.radius*1.6
		actors.append(Vector4(p.x,p.y,p.z,foe.radius*2.45 if foe.hp>0 else 0.))
	for mat in mats:
		mat.set_shader_parameter("rivals",actors)
		mat.set_shader_parameter("sun",w.sun)
		mat.set_shader_parameter("traveler",w.hero.position+Vector3.UP)
	land.set_shader_parameter("sun",w.sun)
	land.set_shader_parameter("flare",w.light)
	land.set_shader_parameter("fire_color",Vector3(w.color.r,w.color.g,w.color.b))
