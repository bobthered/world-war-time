extends Node3D
## Stable local prop identities are independent of load order and save slot.
const Wildlife := preload("res://scripts/wildlife.gd")
const TOWN_RADIUS := 34.0
const DOOR := Vector2(0,-2.9)
const DEN := Vector2(-132,0)
const People := preload("res://scripts/people.gd")
const Terrain := preload("res://scripts/terrain.gd")
const Scenery := preload("res://scripts/scenery.gd")
const FEATURES := {"desert":"cactus","ice":"glacier","lava":"chimney","ruins":"stele","rocky":"crag"}
const MAPLE := "oak"
const FIR := "cedar"
const CYPRESS := "willow"
const TREES := [MAPLE,FIR,CYPRESS]
# Leave the original interaction ids and partial tree cuts intact on older saves.
const HARVEST := {
	"oak":{"action":"Chop tree","strength":18,"yield_items":{"Wood":3}},
	"cedar":{"action":"Chop cedar","strength":18,"yield_items":{"Wood":3,"Resin":1}},
	"willow":{"action":"Cut willow","strength":15,"yield_items":{"Wood":2,"Flax":2}},
	"cactus":{"action":"Slice cactus","strength":9,"yield_items":{"Berries":2,"Flax":1}},
	"glacier":{"action":"Chip ice","strength":15,"yield_items":{"Salt":2}},
	"chimney":{"action":"Break vent","strength":21,"yield_items":{"Quartz":1}},
	"stele":{"action":"Break pillar","strength":18,"yield_items":{"Iron":1,"Quartz":1}},
	"crag":{"action":"Mine crag","strength":18,"yield_items":{"Iron":2}}
}
const CRYSTAL := "spire"
const RELIC := "relic"
const ROCK := "rock"
const LANTERN := "beacon"
const STUMP := "stump"
const CHEST := "chest"
const BERRIES := "berries"
const HERB := "herb"
const Inventory := preload("res://scripts/inventory.gd")
const Beetle := preload("res://scripts/beetle.gd")
# Keep house IDs, door orientation and the first shop on the original square.
const LOTS := {"house-0":Vector2(-15,10),"house-1":Vector2(-7,26),
	"house-2":Vector2(-23,22),"house-3":Vector2(-30,10),"house-4":Vector2(-23,23)}
const HOUSES := [LOTS["house-0"],LOTS["house-1"],LOTS["house-2"]]
const RUIN := Vector2(11, 9)
const Landscape := preload("res://scripts/landscape.gd")
var earth: ShaderMaterial
var shadows := {}
signal casts_changed

const Passes := preload("res://scripts/passes.gd")
var passes: Passes
var field: Terrain
var rng := RandomNumberGenerator.new()
var paint: ShaderMaterial
var palettes := {}
var hub := Vector2.ZERO
var base: Vector2
var changes: Dictionary
var prefix: String
var houses := HOUSES.duplicate()
var ruin := RUIN
var bend := 0.0
var danger := 1
var nearby: Dictionary
var frontier := false
var settlement: String
var area: Vector2i
var sector_seed: String
var fauna: Dictionary
var wolf := Vector2(-22, 2)
var old_den: Vector2
var has_relic := false
var bank_mesh: Mesh
var counter := Vector2(6, -3)
var biomes := {}
var roster := {}
var town := true
# Transient map samples belong to this loaded terrain, never to the save.
var map_samples := PackedByteArray()
var map_owners := {}
var gate: Node3D
var trial: Node3D
var fallback_ruin := RUIN
var current_gate := ""
var modern := false
var regional := false
var dais: Mesh


func build(key: Vector2i, recipe: Dictionary, material: ShaderMaterial,
		ground: ShaderMaterial, grass: ShaderMaterial, content: Dictionary,
		history: Dictionary, neighborhood := {}, materials := {}) -> void:
	prepare(key,recipe,material,ground,content,history,neighborhood,materials)
	sculpt()
	understory(grass)
	populate(recipe)


func prepare(key: Vector2i, recipe: Dictionary, material: ShaderMaterial,
		ground: ShaderMaterial, content: Dictionary, history: Dictionary,
		neighborhood: Dictionary, materials: Dictionary) -> void:
	fauna = content
	palettes = materials
	nearby = neighborhood
	changes = history
	prefix = "%d,%d/" % [key.x, key.y]
	regional = recipe.contentVersion in ["frontier-v5","frontier-v6"]
	field = Terrain.new(key, recipe, content.regions if regional else Terrain.Regions.STARTER, nearby)
	paint = material
	var local := Vector2i(posmod(field.start.x, 800), posmod(field.start.y, 800))
	base = Vector2(local) - Vector2(400, 400)
	danger = int(recipe.difficulty.level)
	settlement = recipe.id
	area = Vector2i(recipe.coordinate.x,recipe.coordinate.y)
	sector_seed = recipe.seed
	frontier = recipe.contentVersion != "prototype-v1"
	modern = recipe.contentVersion in ["frontier-v4","frontier-v5","frontier-v6"]
	town = not modern or recipe.npcs.has("mira")
	ground = ground.duplicate()
	earth = ground
	hub = Passes.Discovery.hub(recipe)
	ground.set_shader_parameter("hub",hub)
	var routed: bool = recipe.get("traversal",{}).get("policy")=="mountain-passes-v3"
	ground.set_shader_parameter("routed",routed)
	passes = Passes.new(sector_seed,base,Passes.modern(recipe),area,routed,hub)
	if passes.curves.is_empty():
		ground.set_shader_parameter("detours",passes.shifts)
	else:
		ground.set_shader_parameter("winding",true)
		ground.set_shader_parameter("curves",passes.curves)
	# A border can lie in a third storage tile, including an older one.
	passes.borders(base,area,field.regions,nearby)
	if frontier:
		houses.clear()
		for item in recipe.features:
			var p := Vector2(item.x, item.y) - Vector2(400, 400)
			match item.kind:
				"cottage": houses.append(LOTS[item.key]+hub)
				"arch": ruin = p
				"bank": counter = p
				"wolf": wolf = p
				"relic": has_relic = true
		bend = float(posmod(recipe.seed.hash(), 17) - 8)
		ground.set_shader_parameter("bend", bend)
		ground.set_shader_parameter("lots", houses.size())
		if recipe.contentVersion in ["frontier-v3","frontier-v4","frontier-v5","frontier-v6"]:
			roster = content.enemies
		if recipe.contentVersion in ["frontier-v2","frontier-v3","frontier-v4","frontier-v5","frontier-v6"]:
			if town:
				bank_mesh = content.bank
			if has_relic:
				dais = content["sun-dais"]
			biomes = content.biomes
	old_den = wolf
	if area == Vector2i.ZERO:
		wolf = DEN
	elif town and wolf.distance_to(hub)<TOWN_RADIUS:
		wolf = Vector2(hub.x-44,road(hub.x-44,false))
	fallback_ruin = ruin
	rng.seed = ("%s/%d/%d" % [recipe.seed, key.x, key.y]).hash()


func sculpt() -> void:
	_mesh(field.mesh(road,passes,houses.size()),earth)
	refresh_bridges()
	_outcrops()
	_scatter_props()


func populate(recipe: Dictionary) -> void:
	_village()
	_wildlife()
	var local := base+Vector2(400,400)
	for item in recipe.placements:
		var place := Vector2(item.x - local.x, item.y - local.y)
		if Rect2(0, 0, Terrain.SIZE, Terrain.SIZE).has_point(place):
			_landmark(place, item.id, fauna["prototype-landmark"])


func _mesh(data: ArrayMesh, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = data
	mesh.material_override = material
	add_child(mesh)


# The landscape palette stores display-ready inks instead of glTF linear colors.
func _ink(moving := false, cliff := false, hue := 0) -> ShaderMaterial:
	var style := "cliff" if cliff else ("breeze" if moving else "stone")
	style += str(hue)
	if not palettes.has(style):
		var pigment := paint.duplicate()
		pigment.set_shader_parameter("pigment",true)
		pigment.set_shader_parameter("foliage",moving)
		pigment.set_shader_parameter("cliff",cliff)
		pigment.set_shader_parameter("hue_degrees",float(hue))
		palettes[style] = pigment
	return palettes[style]


func _prop(kind: String, p: Vector2, size: float, variant := -1) -> Node3D:
	if variant<0:
		variant = posmod(hash(field.start*100+Vector2i(p*100)),3)
	var model := Node3D.new()
	model.name = kind.capitalize()
	var part := MeshInstance3D.new()
	part.mesh = Scenery.prop(kind,variant)
	var natural := HARVEST.has(kind) or kind in [CRYSTAL,ROCK,STUMP,HERB,"flax",BERRIES]
	part.material_override = _ink(kind in TREES,false,field.regions.hue_at(p) if natural else 0)
	model.add_child(part)
	model.position = Vector3(p.x,field.at(p.x,p.y).w,-p.y)
	model.rotation.y = 0. if kind in ["home","shop","door"] else PI/4
	model.scale *= size
	add_child(model)
	if kind in TREES:
		# Keep harvested stumps, trunks and walking routes in their original places.
		var grown := 1.04 + (size-0.7)*0.45
		part.scale = Vector3.ONE * grown/size
		_cast(model,p,2.58*grown,1.66*grown)
	elif kind==CRYSTAL:
		_cast(model,p,.88*size,.52*size)
		_glow(model,Vector3.UP*1.13,true)
	elif kind in ["shop","home"]:
		_cast(model,p,3.87,1.35)
	elif kind in [CHEST,"supply","loot",HERB,"flax",BERRIES,RELIC]:
		_cast(model,p,(.92 if kind in [CHEST,"supply","loot"] else .47)*size,.28*size)
	elif kind in ["cave","arch","lift","grove","hole","well"]:
		_cast(model,p,2.62,.84)
	elif kind not in ["door","bank"]:
		_cast(model,p,(.63 if kind==STUMP else 1.08)*size,(1.13 if kind==LANTERN or kind in FEATURES.values() else .29)*size)
	return model


func _landmark(p: Vector2, id: String, texture: Texture2D) -> void:
	var shrine := _prop(LANTERN, p, 0.82)
	shrine.set_meta("placement_id", id)
	_interactive(shrine, "Rest", id)
	_glow(shrine, Vector3(0, 4.4, 0))
	var symbol := People.WorldLabel.new("",5.45,Color.WHITE)
	symbol.icon = texture
	shrine.add_child(symbol)
	for side in [-1, 1]:
		var lamp := _prop(LANTERN, p + Vector2(side * 4.9, 3.5), 0.56)
		_solid(lamp, Vector2(0.85, 0.85))
		_glow(lamp, Vector3(0, 4.4, 0))


func _solid(model: Node3D, footprint: Vector2, offset := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	body.position = model.position + offset
	var shape := CollisionShape3D.new()
	if footprint.y == 0:
		var cylinder := CylinderShape3D.new()
		cylinder.radius = footprint.x
		cylinder.height = 2.5 if footprint.x<=Passes.STONE else maxf(2.5,footprint.x*1.6)
		shape.shape = cylinder
	else:
		var box := BoxShape3D.new()
		box.size = Vector3(footprint.x, 2.5, footprint.y)
		shape.shape = box
	shape.position.y = 1
	body.add_child(shape)
	add_child(body)
	model.set_meta("obstacle", body)


func _interactive(model: Node3D, action: String, id: String) -> void:
	model.set_meta("action", action)
	model.set_meta("id", id)
	model.add_to_group("interactions")


func _gatherable(scene: String, p: Vector2, size: float, key: String) -> void:
	var id := prefix + key
	if changes.has(id):
		if scene in TREES:
			_prop(STUMP, p, size)
		return
	var model := _prop(scene, p, size)
	if HARVEST.has(scene):
		_solid(model, Vector2(0.62 * size if scene in TREES else 0.64, 0))
		model.set_meta("harvest",scene)
		_interactive(model, HARVEST[scene].action, id)
	elif scene == CHEST:
		_solid(model, Vector2(1.6, 1.1))
		_interactive(model, "Open chest", id)
	elif scene == RELIC:
		_interactive(model, "Take sunstone", id)
		_glow(model, Vector3.UP * 2.4)
	else:
		_interactive(model, "Gather herb", id)


func _cast(node: Node3D,p: Vector2,radius: float,length: float) -> void:
	shadows[node.get_instance_id()] = Vector4(p.x,p.y,radius,length)


func shade(neighbors: Dictionary,key: Vector2i) -> void:
	# Include silhouettes cast across a tile seam, even at a sector boundary.
	var marks := PackedVector4Array()
	for y in range(-1,2):
		for x in range(-1,2):
			var offset := Vector2i(x,y)
			var tile = neighbors.get(key+offset)
			if not tile: continue
			for mark: Vector4 in tile.shadows.values():
				var p := Vector2(mark.x,mark.y)+Vector2(offset)*Terrain.SIZE
				var reach := mark.z*1.2+mark.w+.3
				if p.distance_squared_to(p.clamp(Vector2.ZERO,Vector2.ONE*Terrain.SIZE))>reach*reach:
					continue
				marks.append(Vector4(p.x+base.x,p.y+base.y,mark.z,mark.w))
	# Prefer the largest casts in exceptionally dense groves.
	if marks.size()>32:
		var by_size := Array(marks)
		by_size.sort_custom(func(a,b):return a.z>b.z)
		marks = PackedVector4Array(by_size.slice(0,32))
	earth.set_shader_parameter("cast_count",marks.size())
	if marks.size():
		marks.resize(32)
		earth.set_shader_parameter("casts",marks)


func collect(model: Node3D) -> void:
	var refresh := shadows.erase(model.get_instance_id())
	model.remove_from_group("interactions")
	if model.has_meta("obstacle"):
		model.get_meta("obstacle").queue_free()
	if model.get_meta("harvest","") in TREES:
		_prop(STUMP, Vector2(model.position.x, -model.position.z), model.scale.x)
		var tween := model.create_tween()
		tween.set_parallel()
		tween.tween_property(model, "rotation:z", 1.45, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(model, "scale", Vector3.ZERO, 0.29).set_delay(0.32)
		tween.chain().tween_callback(model.queue_free)
	elif model.has_meta("harvest"):
		var collapse := model.create_tween()
		collapse.tween_property(model,"scale",model.scale*Vector3(1.16,.05,1.16),.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		collapse.tween_callback(model.queue_free)
	else:
		model.queue_free()
	if refresh:
		casts_changed.emit()


func _owns(p: Vector2) -> bool:
	return Rect2(base, Vector2.ONE * Terrain.SIZE).has_point(p)


# Dress the original verified GLBs without writing over their cached content.
func _landmark_base(model: Node3D, mesh: Mesh) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint
	model.add_child(part)


# Only the current server-designated entrance exists in the overworld.
func reveal_gate(boss: Dictionary) -> void:
	if current_gate!=boss.get("id",""):
		map_samples.clear()
		if is_instance_valid(gate):
			shadows.erase(gate.get_instance_id())
			casts_changed.emit()
			gate.remove_from_group("interactions")
			gate.queue_free()
			gate = null
		current_gate = boss.get("id","")
		ruin = fallback_ruin
	if gate or boss.is_empty() or area != Vector2i(boss.entrance.x,boss.entrance.y):
		return
	if boss.entrance.has("east"):
		ruin = Vector2(boss.entrance.east,boss.entrance.north)
	if not _owns(ruin):
		return
	var p := ruin - base
	map_samples.clear()
	gate = _prop(boss.gate,p,1.)
	_interactive(gate,"Enter " + boss.gate,settlement+"/gate")
	light_gate(gate,boss)
	for side in [-1,1]:
		match boss.gate:
			"cave","grove":
				for i in 3:
					var tree: bool = boss.gate == "grove"
					var stone := MeshInstance3D.new()
					stone.mesh = Landscape.shape("cedar" if tree else "rock",i)
					stone.material_override = _ink(tree)
					stone.position = Vector3(side*(2.68+i*0.45),0,-i*1.35-0.22)
					stone.scale *= Vector3.ONE*(0.62+i*0.12) if tree else Vector3(1.48,2.62+i*0.7,1.6)
					gate.add_child(stone)
	if boss.gate == "cave":
		var cap := MeshInstance3D.new()
		cap.mesh = Landscape.shape("rock",1)
		cap.material_override = _ink()
		cap.position = Vector3(0,3.05,-0.75)
		cap.scale *= Vector3(2.9,1.45,2.1)
		gate.add_child(cap)
	casts_changed.emit()


static func trial_point(stop: Dictionary, in_town: bool) -> Vector2:
	var at := Vector2(stop.east,stop.north)
	return Vector2(0,60) if stop.kind=="hunt" and in_town and at.length()<TOWN_RADIUS else at


func reveal_trial(stop: Dictionary) -> void:
	if is_instance_valid(trial) or not stop or area!=Vector2i(stop.x,stop.y):
		return
	var at := trial_point(stop,town)
	if not _owns(at):
		return
	var p := at-base
	if stop.kind=="hunt":
		var guard := Beetle.new()
		var shell := paint.duplicate()
		shell.set_shader_parameter("is_player",true)
		var heavy: bool = stop.guard in ["cave","lift","arch"]
		var profile := {"model":"hart","hp":84,"attack":46} if heavy else {"model":"toad"}
		guard.setup(stop.id,Vector3(p.x,field.at(p.x,p.y).w,-p.y),shell,danger,heavy,profile)
		guard.elite(stop.guard,false)
		guard.species = stop.label + " guard"
		guard.set_meta("trial",true)
		trial = guard
		add_child(guard)
		return
	trial = _prop("supply" if stop.kind=="supply" else (RELIC if stop.kind=="search" else LANTERN),p,1.3)
	_interactive(trial,"Inspect " + stop.label,stop.id)
	_glow(trial,Vector3.UP*2.0)
	trial.add_child(People.WorldLabel.new(stop.label,3.9,Color("ffcf71"),0.94))
	casts_changed.emit()


static func light_gate(arch: Node3D, boss: Dictionary) -> void:
	var tint := Color(boss.color)
	var rim := tint.lightened(0.55)
	var shadow := tint.darkened(0.75)
	var well: bool = boss.gate in ["well","hole"]
	var center := Vector3(0,0.16,0) if well else Vector3(0,1.8,0)
	var size := Vector3(2.9,0.16,2.9) if well else Vector3(3,3.7,0.2)
	for i in 3:
		var mesh: PrimitiveMesh
		if boss.gate == "lift":
			mesh = BoxMesh.new()
			mesh.size = Vector3.ONE
		else:
			mesh = CylinderMesh.new()
			mesh.height = 1
			mesh.radial_segments = 10
		var layer := _gate_piece(arch,mesh,center,[rim,tint,shadow][i])
		if well:
			layer.scale = Vector3(size.x-i*0.33,size.y+i*0.025,size.z-i*0.33)
		else:
			if boss.gate != "lift":
				layer.rotation.x = PI / 2
			var dimensions := Vector3(size.x-i*0.3,size.y-i*0.35,size.z+i*0.03)
			layer.scale = dimensions if boss.gate == "lift" else Vector3(dimensions.x,dimensions.z,dimensions.y)
	for i in 5:
		var detail := BoxMesh.new()
		var point := Vector3((i-2)*0.5,1.8,0.17)
		match boss.gate:
			"lift": detail.size = Vector3(0.09,3.3,0.09)
			"well","hole":
				detail.size = Vector3(0.15,0.15,0.15)
				point.y = 0.5 + (i%3)*0.3
			"grove":
				detail.size = Vector3(0.17,0.6+(i%3)*0.45,0.15)
				point.y = 3.8-detail.size.y*0.5
			_:
				detail.size = Vector3(0.3,0.4+(i%2)*0.3,0.25)
				point.y = 3.2-absf(point.x)*0.45
		_gate_piece(arch,detail,point,rim)


static func _gate_piece(arch: Node3D, mesh: PrimitiveMesh, center: Vector3, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	part.mesh = mesh
	part.material_override = mat
	part.position = center
	arch.add_child(part)
	return part


func _village() -> void:
	var relic := hub+Vector2(11,25)
	if has_relic and _owns(relic):
		if dais:
			_landmark_base(_prop("dais",relic-base,1.),dais)
		_gatherable(RELIC, relic - base, 1, "sunstone")
	if not town:
		var keeper := hub+Vector2(-3,-2)
		if _owns(keeper):
			_resident("scout",keeper)
		var points := camps(settlement,area,hub,sector_seed,not passes.curves.is_empty(),passes.routed)
		for i in points.size():
			if _owns(points[i]):
				_resident("wild"+str(i),_clearing(points[i]))
		return
	if _owns(counter):
		var bank := _prop("bank",counter-base,1.,int(bank_mesh!=null))
		_glow(bank,Vector3.UP*3.73,true)
		if bank_mesh:
			_landmark_base(bank,bank_mesh)
		_cast(bank,counter-base,1.67,.79)
		_interactive(bank, "Open vault", settlement + "/bank")
		bank.add_child(People.WorldLabel.new("Bank",5.14,Color("74e5ca")))
	# Pair lamps with the cross streets. All points lie off the through roads.
	var lamps := [Vector2(-19.5,4.),Vector2(-28,4.)]
	if houses.size()>=3:
		lamps.append_array([Vector2(-9.5,15.8),Vector2(-20.6,16.),Vector2(-4.65,22.)])
	for at: Vector2 in lamps:
		at += hub
		if _owns(at):
			var lamp := _prop(LANTERN,at-base,.5)
			_solid(lamp,Vector2(.74,.74))
			_glow(lamp,Vector3.UP*4.4)
	for i in houses.size():
		var point: Vector2 = houses[i]
		if _owns(point):
			var variant := (i+posmod(area.x-area.y,3))%3
			var house := _prop("shop" if i==0 else "home",point-base,1.,variant)
			_solid(house, Vector2(6.1, 5.1))
			_glow(house, Vector3(1.5, 2, 3))
			var door := _prop("door",point-base,1.)
			door.position = house.position + Vector3(DOOR.x,0,-DOOR.y)
			_interactive(door,"Enter house",settlement+"/home%d"%i)
			var names := PackedStringArray()
			for role in People.tenants(i,houses.size()):
				names.append("Shop" if role=="mira" else People.profile(settlement,role).first)
			if i==1:
				names.insert(0,"Blacksmith")
			var sign := " / ".join(names)
			door.set_meta("sign",sign)
			door.add_child(People.WorldLabel.new(sign,3.48,Color("ffe49d"),0.6))
	# On the open western road, well clear of water and the village.
	var nest := settlement + "/errand-1/nest"
	if _owns(People.LAIR) and not changes.has(nest):
		var p := People.LAIR - base
		var beast := Beetle.new()
		var shell := paint.duplicate()
		shell.set_shader_parameter("is_player",true)
		beast.setup(nest,Vector3(p.x,field.at(p.x,p.y).w,-p.y),shell,danger,false,{"model":"kite"})
		beast.elite("ashwing")
		add_child(beast)
	if _owns(wolf) and (area==Vector2i.ZERO or changes.has(settlement+"/hunt") or changes.has(settlement+"/fang/unclaimed")):
		# Old outlying towns can still settle an accepted bounty with a local predator.
		_enemy(wolf - base, settlement + "/fang", 1)
	for entry in [[MAPLE, Vector2(-6, -5), "grove"], [CHEST, Vector2(7, 4), "cache"],
			[HERB, Vector2(3, -6), "healing"], [HERB, Vector2(-9, 5), "garden"]]:
		if _owns(hub+entry[1]):
			_gatherable(entry[0], hub+entry[1] - base, 0.88, entry[2])


# Reserve distinct chunks inside this Voronoi cell. A separate random stream
# keeps old scenery, enemy identities and resource rolls unchanged.
static var camp_cache := {}


static func camps(site: String, region: Vector2i, anchor: Vector2, seed_text := "", winding := false, routed := false) -> Array[Vector2]:
	var cache_key := site+"/"+seed_text+str(anchor)+str(winding)+str(routed)
	if camp_cache.has(cache_key):
		return camp_cache[cache_key]
	var dice := RandomNumberGenerator.new()
	dice.seed = (site+"/camps").hash()
	var count := dice.randi_range(3,10)
	var points: Array[Vector2] = []
	var start := region*800+Vector2i(400,400)
	for attempt in 512:
		var point := Vector2(dice.randi_range(-10,10),dice.randi_range(-10,10))*32
		if point.distance_to(anchor)<90 or points.any(func(other): return point.distance_to(other)<75):
			continue
		if _wet(point,12,2.5,anchor):
			continue
		var inside := true
		for corner in [Vector2i(24,24),Vector2i(-24,24),Vector2i(24,-24),Vector2i(-24,-24)]:
			if Passes.Discovery.region(Vector3.ZERO,start+Vector2i(point)+corner)!=region:
				inside = false
				break
		if inside:
			var terrain := Passes.new(seed_text,point-Vector2.ONE*16,winding,region,routed,anchor)
			if terrain.obstructed(point,5):
				continue
			points.append(point)
			if points.size()==count:
				break
	if camp_cache.size()>=64:
		camp_cache.clear()
	camp_cache[cache_key] = points
	return points


func _clearing(point: Vector2) -> Vector2:
	for ring in 7:
		for i in 16:
			var p := point+Vector2.from_angle(i*TAU/16)*ring*2
			if _wet(p,4,1.4,hub) or passes.obstructed(p,2):
				continue
			var clear := true
			for body in get_children():
				if body is StaticBody3D and (base+Vector2(body.position.x,-body.position.z)).distance_to(p)<2.5:
					clear = false
					break
			if clear:
				return p
	return point


func _resident(role: String, point: Vector2) -> void:
	var p := point-base
	var npc := People.resident(settlement,role,paint)
	npc.position = Vector3(p.x,field.at(p.x,p.y).w,-p.y)
	npc.set_meta("post",point)
	_cast(npc,p,.72,.37)
	add_child(npc)


func _glow(node: Node3D, offset: Vector3, crystal := false) -> void:
	var light := Node3D.new()
	light.position = offset
	if crystal:
		light.set_meta("crystal",true)
	light.add_to_group("lights")
	node.add_child(light)


func _forage(p: Vector2, key: String) -> void:
	var id := prefix + key
	var kind := Inventory.forage(sector_seed + id)
	if town and (inside_house(base+p) or lane(base+p)):
		return
	if not Rect2(Vector2.ZERO,Vector2.ONE*32).has_point(p) or kind.is_empty() or changes.has(id) or _wet(base+p) or passes.obstructed(base+p,1.2):
		return
	for child in get_children():
		if child is StaticBody3D and Vector2(child.position.x,-child.position.z).distance_to(p) < 1.45:
			return
	var rarity := Inventory.FORAGE.find(kind)
	var rank := rarity if rarity<8 else 2+(rarity%6)
	var models := [HERB,BERRIES,"flax",ROCK,RELIC,CRYSTAL,CRYSTAL,RELIC]
	var model := _prop(models[rank],p,[1.0,1.2,1.3,0.8,0.6,0.35,0.4,0.72][rank])
	if rank >= 2:
		var dye := _ink().duplicate()
		dye.set_shader_parameter("resource_tint",(Color(Inventory.COLORS[rank]) if rarity<8 else Color.from_hsv(fposmod(rarity*0.618,1.0),0.65,1)).srgb_to_linear())
		dye.set_shader_parameter("is_player",true)
		for part in model.find_children("*","MeshInstance3D",true,false):
			part.material_override = dye
	_interactive(model,"Gather " + kind.to_lower(),id)
	model.set_meta("resource",kind)


func _wildlife() -> void:
	# Keep the two starter save keys, including any pending overflow.
	# The nests now sit on clear road verges outside the sanctuary.
	if area==Vector2i.ZERO:
		var east := Vector2(42,road(42,false))
		var south := Vector2(road(-42,true),-42)
		if _owns(east):
			_enemy(east-base,"12,12/ember",0,true)
			return
		if _owns(south):
			_enemy(south-base,"12,11/ember",0,true)
			return
		if prefix in ["12,12/","12,11/"]:
			return
	var pond := hub+Vector2(-12, -17)
	var p := (pond if _owns(pond) else hub+Vector2(10, -10)) - base
	var in_village := base.distance_to(hub) < 45
	if not in_village and not _owns(pond):
		var local_rng := RandomNumberGenerator.new()
		local_rng.seed = ("%s/wild" % prefix).hash()
		var herb := Vector2(local_rng.randf_range(2, 30), local_rng.randf_range(2, 30))
		_forage(herb,"herb")
		_forage(Vector2(fposmod(herb.x+11,26)+3,fposmod(herb.y+9,26)+3),"gather")
		# A third chance along roads makes provisions accessible on long trips.
		var center := base+Vector2(16,16)
		var on_road := Vector2(3.7+road(center.y,true),center.y) if absf(center.y)>absf(center.x) else Vector2(center.x,3.7+road(center.x,false))
		if _owns(on_road):
			_forage(on_road-base,"road")
		p = Vector2(16, 16)
		var chance := local_rng.randf()
		if _original_path(base+p) < 3.0:
			# A staggered line of nests beside the travel lanes.
			var east := absf(base.y+p.y) < 15
			var axis := int(base.x+p.x if east else base.y+p.y)
			if absi(axis) < 60 or posmod(axis / 32,2) == 1:
				return
			# The middle of each trail chunk is protected from solid props.
			var nest := p + (Vector2.UP if east else Vector2.RIGHT) * (7 if axis > 0 else -7)
			for child in get_children():
				if child is StaticBody3D and child.position.distance_to(Vector3(nest.x,child.position.y,-nest.y)) < 2.0:
					return
			p = nest
		elif chance > 0.48:
			return
	if not Rect2(Vector2.ZERO, Vector2.ONE * Terrain.SIZE).has_point(p):
		return
	# Choose the original species before moving a flooded nest so its save ID stays stable.
	var predator := frontier and not in_village and not _owns(pond) \
		and posmod(prefix.hash(), 5) == 0 and _original_path(base + p) > 9 and (base + p).length() > 35
	if water(base + p) or passes.obstructed(base+p,1.5):
		for radius in range(1, 24):
			for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				var candidate: Vector2 = p + direction * radius
				if _owns(base + candidate) and not _wet(base + candidate) and not passes.obstructed(base+candidate,1.5):
					p = candidate
					break
			if not water(base + p) and not passes.obstructed(base+p,1.5):
				break
	var ranged := not roster.is_empty() and not in_village and not _owns(pond) and posmod((prefix + sector_seed).hash(), 3) == 0
	var kind := "fang" if predator else ("rime" if ranged else "ember")
	var id: String = prefix + ("wolf" if predator else kind)
	if water(base+p) or passes.obstructed(base+p,1.5):
		return
	# A slain nest or an overflow chest keeps its original key regardless of the roll.
	var tutorial := area==Vector2i.ZERO and (in_village or _owns(pond))
	if area==Vector2i.ZERO and (base+p).distance_to(DEN)<22 and not changes.has(id+"/unclaimed"):
		return
	_enemy(p,id,0 if tutorial else Wildlife.rank_for(sector_seed,id),tutorial)


func _enemy(p: Vector2, id: String, rank: int, tutorial := false) -> void:
	if changes.has(id + "/unclaimed"):
		loot_chest(p,id)
	elif not changes.has(id) and not (town and (base+p).distance_to(hub)<TOWN_RADIUS):
		# The scenery cutaway would hide an attacker in front of the player.
		var shell := paint.duplicate()
		shell.set_shader_parameter("is_player", true)
		var point := Vector3(p.x, field.at(p.x, p.y).w, -p.y)
		var owner := preload("res://scripts/quadrant_discovery.gd").region(point,field.start)
		if not nearby.is_empty() and not nearby.has(owner):
			return
		var family := field.regions.habitat(p)
		if family!="forest" and not fauna.has_all(["bestiary","fauna-"+family]):
			field.regions.missing[owner] = true
			return
		var profile := Wildlife.pick(fauna,family,rank)
		if tutorial and family=="meadow":
			# A short readable two-beat lesson before the wild four-move chains.
			profile = {"appearance":profile.mesh,"name":profile.name,"behavior":"bite","fanged":false}
		var foe := Beetle.new()
		var level := int(nearby[owner].difficulty.level) if nearby.has(owner) else danger
		foe.setup(id, point, shell, level, profile.fanged, profile)
		if id.ends_with("/fang") and area==Vector2i.ZERO:
			foe.species = "Road wolf"
			var collar := TorusMesh.new()
			collar.inner_radius = 0.58
			collar.outer_radius = 0.73
			_gate_piece(foe.body,collar,Vector3(0,1.16,0.71),Color("ffcf4a")).rotation.x = 1.13
		foe.habitat = family
		add_child(foe)


func loot_chest(p: Vector2, id: String) -> void:
	var model := _prop("loot", p, 0.65)
	_interactive(model, "Collect loot", id + "/loot")
	casts_changed.emit()


# This periodic mask matches ground.gdshader. The hot side of the
# glowing rim starts at zero. All roads, landmarks and towns are cool.
static func heat(p: Vector2, lava: float, path: float, hub := Vector2.ZERO) -> float:
	var waves := sin((p.x+p.y)*TAU/25)+cos((p.x-2*p.y)*TAU/40)
	waves += 0.54*sin((2*p.x+p.y)*TAU/16)+0.32*cos((p.x-3*p.y)*TAU/10)
	return minf(waves-0.67,minf((lava-0.62)*3,minf(path-3.5,p.distance_to(hub)-36)))


func footing(local: Vector2) -> Vector2:
	var blend := field.footing(local)
	var p := base+local
	var hot := blend.y>0.61 and heat(p,blend.y,_path(p),hub)>=0 and not _wet(p,3.1,1.15,hub)
	return Vector2(blend.x,1.0 if hot else 0.0)


# Rectangles use sector-relative east/north metres. River rows retain their
# original global keys, so both sides of a storage seam see the same span.
const BRIDGE_WOOD := 3
const HALF_DECK := 1.55
var decks: Array[Rect2] = []
var timber: MeshInstance3D


static func river_x(north: float) -> float:
	return 19 + 4 * sin(north * TAU / 100) + 1.8 * sin(north * TAU / 40)


func bridge_key(row: int) -> String:
	return "bridge/%d/%d" % [area.x,area.y*800+400+row]


static func span(center: Vector2, half_length: float, vertical := false) -> Rect2:
	var extent := Vector2(HALF_DECK,half_length) if vertical else Vector2(half_length,HALF_DECK)
	return Rect2(center-extent,extent*2)


static func river_span(row: int) -> Rect2:
	return span(Vector2(river_x(row),row),4.0)


func pool_key(center: Vector2) -> String:
	return "pool-bridges/%d,%d/%d,%d"%[area.x,area.y,center.x,center.y]


static func pool_span(center: Vector2, lane: String) -> Rect2:
	var radius := Vector2(6.6,4.8) if center==Vector2(-15,-10) else Vector2(8,6)
	var vertical := lane.begins_with("N")
	var offset := lane.substr(1).to_int()
	var across := maxf(0,absi(offset)-HALF_DECK)
	var fraction := across/(radius.x if vertical else radius.y)
	var length := (radius.y if vertical else radius.x)*sqrt(maxf(0,1-fraction*fraction))
	return span(center+(Vector2.RIGHT if vertical else Vector2.DOWN)*offset,length+.85,vertical)


func _pool_decks(center: Vector2) -> void:
	var lanes: Dictionary = changes.get(pool_key(center),{})
	for lane: String in lanes:
		var deck := pool_span(center,lane)
		if deck.intersects(Rect2(base,Vector2.ONE*32)):
			decks.append(deck)


func refresh_bridges() -> void:
	map_samples.clear()
	decks.clear()
	if base.x<=30 and base.x+32>=8:
		for row in range(int(base.y)-2,int(base.y)+35):
			if changes.has(bridge_key(row)):
				decks.append(river_span(row))
	if base.distance_to(Vector2(-15,-10))<60:
		_pool_decks(Vector2(-15,-10))
	var center := ((base+Vector2.ONE*16-Vector2(55,56))/100).round()*100+Vector2(55,56)
	_pool_decks(center)
	if timber:
		timber.free()
		timber = null
	if decks.is_empty():
		return
	var art := Scenery.new()
	for deck in decks:
		_draw_span(art,deck)
	if not art.vertices.is_empty():
		timber = MeshInstance3D.new()
		timber.mesh = art.finish()
		timber.material_override = _ink()
		add_child(timber)


func on_bridge(p: Vector2) -> bool:
	for deck in decks:
		if deck.has_point(p):
			return true
	return false


static func rise(deck: Rect2, p: Vector2) -> float:
	var vertical := deck.size.y>deck.size.x
	var t := (p.y-deck.position.y)/deck.size.y if vertical else (p.x-deck.position.x)/deck.size.x
	return .035+minf(1.12,deck.size.length()*.095)*4*t*(1-t)


func floor_height(local: Vector2) -> float:
	var h := field.at(local.x,local.y).w
	for deck in decks:
		if deck.has_point(base+local):
			return h+rise(deck,base+local)
	return h


func _deck_vertex(deck: Rect2, p: Vector2) -> Vector3:
	var q := p-base
	var h := field.at(q.x,q.y).w if field else 0.0
	return Vector3(q.x,h+rise(deck,p),-q.y)


# Clip the boards to the terrain tile, keeping plank spacing and arch phase
# relative to the entire crossing even if the neighbouring tile streams out.
func _draw_span(art: Scenery, deck: Rect2) -> void:
	var rect := deck.intersection(Rect2(base,Vector2.ONE*32))
	if not rect.has_area():
		return
	var horizontal := deck.size.x>deck.size.y
	# Short capped pilings just outside the walking strip frame both ramps.
	for side in [-1,1]:
		for end_sign in [-1,1]:
			var peg := deck.get_center()
			peg.x += end_sign*(deck.size.x*.5-.64) if horizontal else side*(HALF_DECK+.07)
			peg.y += side*(HALF_DECK+.07) if horizontal else end_sign*(deck.size.y*.5-.64)
			if _owns(peg):
				var foot := _deck_vertex(deck,peg)
				art.block(foot-Vector3.UP*.55,.31,1.0,.31,Scenery.WOOD,1)
				art.block(foot+Vector3.UP*.30,.35,.09,.35,Scenery.BRASS,2)
				art.block(foot+Vector3.UP*.45,.36,.11,.36,Scenery.WOOD,3)
	var along := Vector2.AXIS_X if horizontal else Vector2.AXIS_Y
	var across := 1-along
	var count := roundi(deck.size[along]/.65)
	var step := deck.size[along]/count
	const CUTS := [0.0,.12,.84,1.0]
	for strip in count*3:
		var index := strip/3
		var start := deck.position[along]+index*step
		var u := maxf(rect.position[along],start+CUTS[strip%3]*step)
		var end := minf(rect.end[along],start+CUTS[strip%3+1]*step)
		if end<=u:
			continue
		var v := rect.position[across]
		while v<rect.end[across]-.0001:
			var far := minf(rect.end[across],floorf(v+.0001)+1)
			var a := deck.position[across]
			for mark in [a+.18,deck.end[across]-.18]:
				if mark>v+.0001:
					far = minf(far,mark)
			var low := Vector2(u,v) if along==0 else Vector2(v,u)
			var high := Vector2(end,far) if along==0 else Vector2(far,end)
			var p := _deck_vertex(deck,low)
			var q := _deck_vertex(deck,Vector2(high.x,low.y))
			var r := _deck_vertex(deck,high)
			var s := _deck_vertex(deck,Vector2(low.x,high.y))
			var edge := v<a+.1799 or far>deck.end[across]-.1799
			var tone := 1 if strip%3==0 else (5 if strip%3==2 else (3 if index%3==1 else 4))
			art.quad(p,q,r,s,Color(Scenery.WOOD[maxi(1,tone-int(edge)*2)]))
			if is_equal_approx(v,a) or is_equal_approx(far,deck.end[across]):
				var left := p if along==0 else s
				var right := q if along==0 else p
				if not is_equal_approx(v,a):
					left = s if along==0 else r
					right = r if along==0 else q
				var down := Vector3.DOWN*.24
				art.quad(left,right,right+down,left+down,Color(Scenery.WOOD[1]))
			v = far


func water(p: Vector2) -> bool:
	return _wet(p,2.4,1.0,hub) and not on_bridge(p)


static func _wet(p: Vector2, half_width := 3.2, radius := 1.12, hub := Vector2.ZERO) -> bool:
	if hub!=Vector2.ZERO and p.distance_to(hub)<40:
		return false
	var brook := river_x(p.y)
	var pool := (p + Vector2(15, 10)) / Vector2(6.6, 4.8)
	var pools := (p.posmod(100) - Vector2(55, 56)) / Vector2(8, 6)
	return absf(p.x - brook) < half_width or pool.length() < radius or pools.length() < radius


func _outcrops() -> void:
	for i in passes.ridges.size():
		var center := passes.ridges[i]
		var radius := passes.radii[i]
		if not _owns(center):
			continue
		var p := center-base
		var family := field.regions.habitat(p)
		var variation := posmod(hash(Vector2i(center*100)),100)*0.01
		if radius>=5.0:
			var summit := MeshInstance3D.new()
			summit.mesh = Landscape.shape(family,int(variation*4))
			_cast(summit,p,radius*1.06,radius*.48)
			summit.material_override = _ink(false,true,field.regions.hue_at(p))
			summit.position = Vector3(p.x,field.at(p.x,p.y).w,-p.y)
			summit.scale = Vector3.ONE*radius
			summit.rotation.y = PI/4
			add_child(summit)
			_solid(summit,Vector2(radius,0))
			continue
		var rock := _prop(ROCK,p,radius)
		rock.scale.y *= 0.75+variation*0.8
		_solid(rock,Vector2(radius,0))
		if variation<0.55 and radius<3:
			var crest: String = FEATURES.get(family,CYPRESS if family=="marsh" else (FIR if family=="forest" else CRYSTAL))
			_prop(crest,p,0.6+variation).position.y += 1.4


func road(axis: float, vertical: bool) -> float:
	var original := _turn(axis)+(4.0 if vertical else -3.0)*sin(axis*TAU/100)
	return passes.turn(axis,vertical,original) if passes else original


func _path(p: Vector2) -> float:
	if not passes:
		return _original_path(p)
	return minf(absf(p.x-road(p.y,true))/passes.scale_at(p.y,true),absf(p.y-road(p.x,false))/passes.scale_at(p.x,false))


func _original_path(p: Vector2) -> float:
	var dx := _turn(p.y)
	var dy := _turn(p.x)
	return minf(absf(p.x - 4 * sin(p.y * TAU / 100) - dx), absf(p.y + 3 * sin(p.x * TAU / 100) - dy))


func _turn(axis: float) -> float:
	# Return to the original road well before a seam, including old neighbors.
	var edge := 1.0 - smoothstep(310, 370, absf(axis))
	return bend * sin(axis * TAU / 200) * smoothstep(40, 120, absf(axis)) * edge


func inside_house(p: Vector2) -> bool:
	return town and houses.any(func(h): return absf(p.x-h.x)<3.5 and absf(p.y-h.y)<2.95)


func lane(p: Vector2) -> bool:
	return town and Terrain.lane_edge(p-hub,houses.size())<.45


func _scatter_props() -> void:
	for i in 4:
		for j in 4:
			var p := Vector2(i * 8 + rng.randf_range(1, 7), j * 8 + rng.randf_range(1, 7))
			var offset := base + p
			if (passes.curves.is_empty() and _original_path(offset) < 3.4) or offset.distance_to(hub) < 8:
				continue
			var biome := field.at(p.x, p.y, not modern)
			var habitat: String = Terrain.Regions.TYPES[field.regions.growth(p)]
			var roll := rng.randf()
			var west_woods := habitat=="forest" and field.regions.starter_woods(p)
			var chance := 0.12 + 0.66 * biome.y - 0.07 * biome.z
			if regional:
				chance = 0.17 if west_woods else {"forest":0.78,"meadow":0.17,"marsh":0.53}.get(habitat,0.22)
			elif not biomes.is_empty():
				chance = biome.x * biomes.meadow.trees + biome.y * biomes.forest.trees \
					+ biome.z * biomes.heath.trees + Terrain.fen_weight(biome) * biomes.fen.trees
			elif frontier:
				chance += 0.5 * Terrain.fen_weight(biome)
			# Preserve the initial view down to the landmark from the southeast.
			var in_front := offset.y < 0 and absf(offset.x + offset.y) < 11 and offset.length() < 25
			var reserved := _path(offset)<4.6 or passes.obstructed(offset,1.5) or _wet(offset) or Rect2(-20, 5, 19, 19).has_point(offset) \
				or Rect2(4, 2, 11, 11).has_point(offset) or offset.distance_to(Vector2(-6, -5)) < 3 \
				or offset.distance_to(Vector2(10, -10)) < 3 or offset.distance_to(Vector2(-12, -17)) < 3 \
				or p.distance_to(Vector2(16, 16)) < 2
			if hub!=Vector2.ZERO and has_relic:
				reserved = reserved or offset.distance_to(hub+Vector2(11,25))<4
			if town:
				reserved = reserved or Rect2(-35,3,34,28).has_point(offset-hub) or (hub!=Vector2.ZERO and offset.distance_to(hub)<36)
			if area==Vector2i.ZERO:
				reserved = reserved or offset.distance_to(DEN)<7
			if frontier:
				reserved = reserved or Rect2(-29, 4, 28, 21).has_point(offset) \
					or Rect2(5, 3, 11, 26).has_point(offset) or offset.distance_to(old_den) < 4
			var key := "tree%d" % (i*4+j)
			var partial := changes.has(prefix + key + "/cuts")
			if FEATURES.has(habitat) and not partial and not reserved and not in_front and roll < (0.36 if regional else minf(chance+0.14,0.36)):
				# Keep the legacy RNG stream and the identity of a harvested site.
				if roll < chance + 0.14:
					rng.randf()
					rng.randf()
				_gatherable(FEATURES[habitat],p,0.67+roll*1.7,key)
			elif roll < chance and not in_front:
				var size := rng.randf_range(0.7, 1.16)
				rng.randf() # Preserve the original placement stream (formerly yaw).
				if not reserved and (not FEATURES.has(habitat) or partial):
					var tree := CYPRESS if habitat == "marsh" else (FIR if habitat != "meadow" else MAPLE)
					_gatherable(tree,p,size,key)
			elif roll < chance + 0.14:
				var size := rng.randf_range(0.55, 1.3)
				rng.randf() # Preserve the original placement stream (formerly yaw).
				if not reserved:
					var style := posmod(hash(field.start+Vector2i(p*100)),9)
					var stone := CRYSTAL if habitat in ["ruins","rocky"] or style==0 else ROCK
					var rock := _prop(stone, p, size)
					_solid(rock, Vector2(size, 0))
			elif west_woods and not reserved and roll<0.92:
				# Fill previously empty points without advancing the saved prop RNG stream.
				_gatherable(FIR,p,0.75+roll*0.4,key)


func understory(material: ShaderMaterial) -> void:
	# Its own stream keeps all interactive and saved placements unchanged.
	var painter := Landscape.new()
	var dice := painter.rng
	dice.seed = (prefix+sector_seed+"/understory").hash()
	for i in 126:
		var p := Vector2(dice.randf(),dice.randf())*Terrain.SIZE
		var q := base+p
		if town and (q.distance_squared_to(counter)<4.84 or inside_house(q)):
			continue
		if lane(q) or _path(q)<2.23 or q.distance_to(hub)<5.7 or _wet(q,2.82,1.09):
			continue
		var family := field.regions.growth(p)
		var fertile := family in [0,1,4]
		if not fertile and i%4: continue
		var foot := Vector3(p.x,field.at(p.x,p.y).w-.024,-p.y)
		var tone := field.surface(p)
		tone.a = 1.
		var accent := dice.randf()
		if fertile and accent<(.54 if family==4 else .32):
			painter.blooms(foot,accent<(.45 if family==4 else .104),field.regions.hue_at(p))
		else:
			painter.sprig(foot,tone.lightened(.19) if i%3 else tone.darkened(.22))
	if not painter.vertices.is_empty():
		_mesh(painter.finish(),material)
