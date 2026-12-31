extends "res://scripts/stage.gd"

const Waypoints := preload("res://scripts/waypoints.gd")
const People := preload("res://scripts/people.gd")
const Errands := preload("res://scripts/errands.gd")
const Cache := preload("res://scripts/world_cache.gd")
const Discovery := preload("res://scripts/quadrant_discovery.gd")
const Chunk := preload("res://scripts/world_chunk.gd")
const Journey := preload("res://scripts/journey.gd")
const Fallen := preload("res://scripts/fallen.gd")
const Beetle := preload("res://scripts/beetle.gd")
const Arena := preload("res://scripts/boss_arena.gd")
const SIZE := Chunk.Terrain.SIZE
const MIN_RADIUS := 2
const INTERACTION_RANGE := 4.2
const ACTIONS := {"Chop tree":"Chop", "Gather herb":"Gather", "Rest":"Rest", "Open vault":"Bank",
	"Open chest":"Open", "Collect loot":"Loot", "Take sunstone":"Take", "Leave arena":"Leave", "Leave house":"Leave"}
var bridge_offer := false
var pickup: Node3D
var primary_label := "Strike"
var battle_hold := 0.0
var opponent := ""
var curtain := preload("res://scripts/transition.gd").new()
var menu_state := ""
var outlines: SubViewport

# Spawn south of the landmark. Positions are metres east and north.
var spawn := Vector2i(400, 394)
var cache: Cache
var origin: Vector2i
var sector: Vector2i
var veil := {}
var terrain_revision := 0
var chunks := {}
var render_radius := MIN_RADIUS
# One shared scenery material per palette keeps the cutaway in sync on WebGL.
var palettes := {}
var pending: Array[Vector2i] = []
var staging: Chunk
var stream_step := 0
var ground := ShaderMaterial.new()
var grass := ShaderMaterial.new()
var busy := false
var problem := ""
var blocked := false
var started := false
var journey := Journey.new()
var saves_enabled := true
var save_timer := 0.0
var respawn := false
var interaction: Node3D
var chop_target: Node3D
var save_blocked := false
var remember_slot := false
var paused := false
var prompt_interval := 0.0
const Interior := preload("res://scripts/interior.gd")
var fishing := preload("res://scripts/fishing.gd").new()
var room: Interior
var arena: Arena
var requested_slot := 0
var overwrite_slot := false
var menu_motion := true
const Prologue := preload("res://scripts/prologue.gd")
var prologue: Prologue

@onready var player: CharacterBody3D = $Player
@onready var hud := $Interface/Hud
@onready var atlas := $Interface/Map
@onready var book := $Interface/Chronicle
@onready var sound := get_node("/root/GameSound")


func _layout() -> void:
	super()
	var extent := get_viewport().get_visible_rect().size
	$Pixels/Daylight.size = pixels.size
	if outlines:
		outlines.size = pixels.size
	for control in [hud,atlas,book,curtain]:
		control.queue_redraw()
	if prologue:
		prologue.queue_redraw()
	# A 45-degree yaw and isometric tilt project each corner along both
	# ground axes. Keep a little room for following a roll at chunk edges.
	var reach: float = (extent.x + sqrt(3.0)*extent.y) / (2.0*sqrt(2.0)*camera.outdoor_density) + 3.0
	var radius := clampi(ceili(reach/SIZE),MIN_RADIUS,4)
	if radius != render_radius:
		render_radius = radius
		if started and not arena and not prologue:
			_plan()


func _ready() -> void:
	super()
	$Interface.add_child(curtain)
	visible = false
	$Mist.visible = false
	ground.shader = preload("res://assets/ground.gdshader")
	grass.shader = preload("res://assets/understory.gdshader")
	if cache == null:
		cache = Cache.new(get_node("/root/WorldApi"))
	player.moved.connect(_moved)
	player.strike.connect(_strike)
	player.primary.connect(_primary)
	player.interact.connect(_interact)
	player.fallen.connect(_fallen)
	player.defense_feedback.connect(hud.notify)
	player.revived.connect(_save)
	player.parry_landed.connect(_parried)
	if DisplayServer.get_name() != "headless":
		outlines = preload("res://scripts/outlines.gd").new()
		pixels.add_child(outlines)
		outlines.initialize($Pixels/Daylight.material)
	var slot := 1
	if saves_enabled and Cache._valid_id(cache.world_id) and FileAccess.file_exists(_folder() + "/active"):
		slot = clampi(FileAccess.get_file_as_string(_folder() + "/active").to_int(), 1, Journey.SLOTS)
	_start(requested_slot if requested_slot > 0 else slot,requested_slot > 0,overwrite_slot)


func _folder() -> String:
	if not saves_enabled or not Cache._valid_id(cache.world_id):
		return ""
	return cache.root.path_join(cache.world_id).path_join("journeys")


func _start(slot: int, introduce := false, overwrite := false) -> void:
	var next := Journey.new()
	if not next.open(_folder(), slot, overwrite):
		hud.info = next.fault
		if not started:
			journey = next
			save_blocked = true
			player.controls_enabled = false
			$Interface/Status.text = next.fault + "    I   Slots"
		return
	if introduce and next.revision == 0:
		# No discovery, simulation or autosave while the player reads.
		started = false
		paused = true
		player.controls_enabled = false
		player.clear_buffer()
		hud.menu = false
		_cancel_stream()
		prologue = Prologue.new()
		prologue.motion = menu_motion
		$Interface.add_child(prologue)
		await prologue.finished
		prologue.queue_free()
		prologue = null
	_enter(next)


func _enter(next: Journey) -> void:
	veil = {}
	fishing.cancel()
	if room:
		room.queue_free()
		room = null
		camera.set_indoor(false)
	if arena:
		arena.queue_free()
		arena = null
	book.hide()
	journey = next
	if journey.old_chart:
		journey.chart.recolor(cache)
		journey.old_chart = false
	save_blocked = false
	hud.pause_page = ""
	hud.return_to_cheats = false
	remember_slot = not journey.cheats.active()
	started = false
	interaction = null
	chop_target = null
	battle_hold = 0.0
	opponent = ""
	prompt_interval = 0
	if outlines:
		outlines.refresh({})
	blocked = false
	hud.menu = false
	hud.page = ""
	hud.banking = false
	hud.worn_slot = -1
	hud.withdraw = false
	hud.cell = 0
	hud.discard_pending = false
	hud.shop = ""
	hud.smithing = false
	hud.service = ""
	hud.reset_sale()
	atlas.hide()
	hud.remaining = 0
	hud.discovery_time = 0
	hud.prompt = ""
	for chunk in chunks.values():
		chunk.queue_free()
	chunks.clear()
	_cancel_stream()
	player.visible = false
	player.controls_enabled = false
	player.equip(journey)
	player.collision_mask = 3
	if journey.revision > 0 or journey.anchor != Vector2i.ZERO:
		origin = journey.anchor
		player.position = Vector3(journey.offset.x, 0, journey.offset.y)
	else:
		origin = _key(Vector3.ZERO, spawn) * SIZE
		player.position = _local(spawn)
	sector = Discovery.region(player.position, origin)
	_refresh()


static func _key(pos: Vector3, anchor: Vector2i) -> Vector2i:
	return Vector2i(floori((anchor.x + pos.x) / SIZE), floori((anchor.y - pos.z) / SIZE))


func _local(metres: Vector2i) -> Vector3:
	var offset := metres - origin
	return Vector3(offset.x, 0, -offset.y)


func _refresh() -> void:
	if busy:
		return
	busy = true
	problem = ""
	var requested := sector
	cache.load_local(requested)
	_plan()
	_status()
	# A temporary test build must never set permanent sector difficulty.
	var failure := await cache.acquire(requested, journey.cheats.discovery_level(journey.level))
	if not is_inside_tree():
		return
	busy = false
	if sector != requested:
		_refresh()
		return
	problem = failure
	_plan()
	_status()


func _plan() -> void:
	if room or arena:
		return
	var center := _key(player.position, origin)
	_cancel_stream()
	$Mist.visible = false
	for key in chunks.keys():
		var d: Vector2i = (key - center).abs()
		var existing := chunks[key] as Chunk
		var region_data := existing.field.regions
		var newly_ready := region_data.missing.keys().any(func(p):return cache.ready_at(p))
		if maxi(d.x, d.y) > render_radius or newly_ready:
			chunks[key].queue_free()
			chunks.erase(key)
			terrain_revision += 1
	if not cache.ready_at(sector) or not cache.ready_at(Discovery.coordinate(player.position,origin)):
		$Mist.visible = true
		return
	for y in range(-render_radius, render_radius + 1):
		for x in range(-render_radius, render_radius + 1):
			var key := center + Vector2i(x, y)
			var point := Discovery.coordinate(Vector3.ZERO, key * SIZE)
			if not cache.ready_at(point):
				$Mist.visible = cache.ready_at(sector)
			elif not chunks.has(key):
				pending.append(key)
	pending.sort_custom(func(a, b): return a.distance_squared_to(center) < b.distance_squared_to(center))


# Construct a distant tile off-tree. Only publish it when terrain, bodies,
# foliage, lights and encounters are ready together. Direct entry stays atomic.
func _cancel_stream() -> void:
	pending.clear()
	if staging:
		staging.free()
		staging = null
	stream_step = 0


func _stream() -> void:
	if not started:
		_build(pending.pop_front())
		return
	var key := pending.front() as Vector2i
	var point := Discovery.coordinate(Vector3.ZERO,key*SIZE)
	match stream_step:
		0:
			staging = Chunk.new()
			staging.prepare(key,cache.recipes[point],paint,ground,cache.content,journey.changes,cache.recipes,palettes)
		1:
			staging.sculpt()
		2:
			staging.understory(grass)
		3:
			staging.populate(cache.recipes[point])
			pending.pop_front()
			_attach(key,staging)
			staging = null
	stream_step = (stream_step+1)%4


func _build(key: Vector2i) -> void:
	if chunks.has(key):
		return
	var point := Discovery.coordinate(Vector3.ZERO, key * SIZE)
	var chunk := Chunk.new()
	chunk.build(key, cache.recipes[point], paint, ground, grass, cache.content, journey.changes, cache.recipes, palettes)
	_attach(key,chunk)


func _attach(key: Vector2i,chunk: Chunk) -> void:
	chunk.position = _local(key*SIZE)
	chunk.reveal_gate(cache.bosses.get(journey.story.tier,{}))
	chunks[key] = chunk
	terrain_revision += 1
	add_child(chunk)
	_summon_fallen(chunk,key)
	chunk.casts_changed.connect(_shade_around.bind(key))
	_shade_around(key)


func _summon_fallen(parent: Node3D, key: Vector2i, arena_id := "") -> void:
	for id in journey.echoes.fallen:
		var entry: Dictionary = journey.echoes.fallen[id]
		if entry.arena!=arena_id or Vector2i(entry.chunk[0],entry.chunk[1])!=key:
			continue
		var point := Vector3(entry.point[0],0,entry.point[1])
		if parent is Chunk:
			point.y = parent.field.at(point.x,-point.z).w
		var foe := Fallen.new()
		foe.summon(id,entry,point,paint)
		parent.add_child(foe)


func _shade_around(key: Vector2i) -> void:
	for y in range(-1,2):
		for x in range(-1,2):
			var neighbor := key+Vector2i(x,y)
			if chunks.has(neighbor):
				chunks[neighbor].shade(chunks,neighbor)


func _process(delta: float) -> void:
	if prologue:
		return
	# Stream the fringe over successive frames. Never hold up walking for HTTP.
	if not pending.is_empty():
		_stream()
		if not started and pending.is_empty() and cache.ready_at(sector) and chunks.has(_key(player.position,origin)):
			started = true
			curtain.arrive()
			_restore_dry_ground()
			_follow_ground()
			camera.snap_to_target()
			journey.folder = _folder()
			cache.fetch_boss(journey.story.tier)
			_reveal_gate()
			if journey.story.tier == 1 and not journey.story.heard and sector == Vector2i.ZERO:
				hud.notify("The Bell Hound silenced the truce bell. Find Mira inside the shop.")
				hud.remaining = 6.0
			journey.chart.explore(origin, player.position, sector, chunks)
			if not journey.folder.is_empty():
				_save()
			_status()
	super(delta)
	for material: ShaderMaterial in palettes.values():
		material.set_shader_parameter("traveler",player.global_position + Vector3.UP*0.93)
	if not started or paused:
		return
	journey.hour = fposmod(journey.hour + delta / 20.0, 24.0)
	save_timer += delta
	if save_timer >= 10:
		_save()
	prompt_interval -= delta
	battle_hold = maxf(0.0, battle_hold - delta)
	if prompt_interval <= 0:
		prompt_interval = 0.08
		if not arena and not room:
			_region()
			_link_lantern()
		_nearest()
		if arena and is_instance_valid(arena.guardian) and arena.guardian.health > 0:
			sound.score("boss", int(arena.definition.tier))
		elif battle_hold > 0 and not arena:
			sound.score("battle")
		else:
			sound.score("vale" if room or hud.biome == People.town(sector) else "field")


func _link_lantern() -> void:
	if Waypoints.discover(self):
		Errands.Requests.link(journey,Waypoints.key(sector))
		var update := _lantern_notice()
		_feedback(update if update else "Waypoint linked   •   " + Discovery.Names.at(sector))


func _lantern_notice() -> String:
	if not Waypoints.nearby(self) or not Waypoints.known(journey,sector):
		return ""
	return Errands.Requests.lantern_notice(journey,Waypoints.key(sector))


func _follow_ground() -> void:
	var key := _key(player.position, origin)
	if not chunks.has(key):
		if staging and pending.front()==key:
			staging.free()
			staging = null
			stream_step = 0
		pending.erase(key)
		_build(key)
	var chunk: Chunk = chunks[key]
	var offset := player.position - chunk.position
	player.position.y = chunk.floor_height(Vector2(offset.x,-offset.z))


func _water(pos: Vector3, include_rocks := false) -> bool:
	var chunk: Chunk = chunks.get(_key(pos, origin))
	if not chunk:
		return false
	var offset := pos - chunk.position
	var p := chunk.base + Vector2(offset.x,-offset.z)
	return chunk.water(p) or (include_rocks and chunk.passes.obstructed(p))


func _restore_dry_ground() -> void:
	# Older saves could stop midstream. Search locally before the first save.
	var chunk: Chunk = chunks.get(_key(player.position,origin))
	var relative := player.position-chunk.position
	var at := chunk.base+Vector2(relative.x,-relative.z)
	if not _water(player.position) and not chunk.inside_house(at) and not chunk.passes.obstructed(at,0.55):
		return
	for step in range(1, 49):
		for i in 16:
			var point := player.position + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 16) * step * 0.5
			if Discovery.region(point, origin) != sector:
				continue
			var near: Chunk = chunks.get(_key(point,origin))
			if not near:
				continue
			var offset := point-near.position
			var local := near.base+Vector2(offset.x,-offset.z)
			if near.inside_house(local) or near.passes.obstructed(local,.55):
				continue
			var height := height_at(point)
			if is_nan(height):
				continue
			point.y = height
			if not player.test_move(Transform3D(player.basis, point), Vector3.ZERO, null, 0.01, true):
				player.position = point
				return


func _moved(previous: Vector3) -> void:
	if room:
		player.position = room.confine(player.position)
		return
	if arena:
		player.position = player.position.limit_length(Arena.RADIUS)
		player.position.y = 0
		return
	var next := Discovery.region(player.position, origin)
	if not cache.ready_at(next) or not cache.ready_at(Discovery.coordinate(player.position,origin)):
		player.position = previous
		player.glide = Vector3.ZERO
		if not blocked:
			blocked = true
			_status()
		return
	if blocked:
		blocked = false
		_status()
	# Check the actual physics displacement, including rolls and knockback.
	var steps := maxi(1, ceili(previous.distance_to(player.position) / 0.25))
	var from_area := Discovery.region(previous,origin)
	for step in range(1, steps + 1):
		var sample := previous.lerp(player.position, float(step) / steps)
		var area := Discovery.region(sample,origin)
		if area!=from_area and (not cache.ready_at(area) or journey.level < Discovery.required_level(cache.recipes[area])):
			player.position = previous
			player.glide = Vector3.ZERO
			_find_veil()
			return
		if _water(sample,true) or Chunk.Passes.sealed(from_area,area,cache.recipes):
			player.position = previous
			player.glide = Vector3.ZERO
			return
		from_area = area
	var anchor := _key(player.position, origin) * SIZE
	if anchor != origin:
		# Recenter every chunk. Global metre and sector indices stay integers.
		var delta := -_local(anchor)
		origin = anchor
		player.position += delta
		veil = {}
		for chunk in chunks.values():
			chunk.position += delta
		# Flying shards are independent of the shooter's motion.
		for enemy: Beetle in get_tree().get_nodes_in_group("enemies"):
			if is_ancestor_of(enemy):
				for shard in enemy.shards:
					shard.global_position += delta
		camera.shift_origin(delta)
		_plan()
	if next != sector:
		Errands.Requests.record(journey,["border"])
		sector = next
		veil = {}
		_refresh()
		_status()
	_follow_ground()
	if journey.chart.explore(origin, player.position, sector, chunks):
		_save()


func _contact(area: Vector2i,role: String, fallback := Vector2.ZERO) -> Vector2:
	if role.begins_with("home"):
		role = People.INDOORS[role.substr(4).to_int()]
	if role not in People.INDOORS:
		var anchor := Discovery.hub(cache.recipes.get(area,{}))
		return anchor if role in ["night","day"] else Chunk.Passes.post(fallback,anchor)
	var recipe: Dictionary = cache.recipes.get(area,{})
	var houses := Chunk.HOUSES
	if recipe.get("features"):
		houses = []
		for item in recipe.features:
			if item.kind=="cottage":
				houses.append(Chunk.LOTS[item.key]+Discovery.hub(recipe))
	if houses.is_empty():
		return fallback
	return houses[People.INDOORS.find(role)%houses.size()]+Chunk.DOOR


func main_goal() -> Dictionary:
	var chunk: Chunk = chunks.get(_key(player.position, origin))
	if not chunk or arena:
		return {}
	var rank := journey.story.tier
	var boss: Dictionary = cache.bosses.get(rank,{})
	if journey.story.prize:
		return _goal("Claim shield",sector,Discovery.hub(cache.recipes.get(sector,{})),"Free a 2×2 space and collect your shield at the lantern shrine.")
	if boss.is_empty() and cache.fetching.has(rank):
		return {"label":"Finding gate…","detail":"Locating the next entrance."}
	if boss.is_empty() and rank > 1:
		return {"label":"Reconnect", "detail":"Reconnect and retry in the journal to locate the next gate."}
	var area := Vector2i(boss.entrance.x,boss.entrance.y) if boss else Vector2i.ZERO
	var stop := Journey.Story.objective(boss,journey)
	if stop:
		var detail := "%d/%d   %s" % [stop.step,stop.total,stop.detail]
		var location := Vector2i(stop.x,stop.y)
		var town_here: bool = "mira" in cache.recipes.get(location,{}).get("npcs",[])
		return _goal(stop.label,location,Chunk.trial_point(stop,town_here),detail)
	var hunt := rank == 1
	var needs_stone: bool = boss and boss.requirement == "sunstone" and journey.bag.Sunstones == 0
	if needs_stone:
		var town := chunk.area if chunk.town else Vector2i.ZERO
		if journey.inventory.vault.any(func(item): return item is Dictionary and item.get("kind") == "Sunstones"):
			return _goal("Open vault",town,chunk.counter,"Retrieve a banked sunstone for the grove in %s." % Discovery.Names.at(area))
		var contact := "%s:%d,%d" % [cache.world_id,town.x,town.y]
		if journey.barters(contact):
			return _goal("Trade for stone",town,_contact(town,"mira"),"Trade two fangs and a shell at the outfitter for a sunstone.")
		if journey.bounty(contact) == 3:
			var patrol := Errands.step(journey,contact,1)
			if patrol == -1:
				return _goal("Ask about patrol",town,_contact(town,"Orrin"),"The veteran pays a sunstone for investigating the lost patrol.")
			if patrol >= 0:
				var task := Errands.task(journey,contact,1)
				return _goal(task.label,town,_contact(town,task.role,task.point),task.detail)
			return _goal("Find sunstone",area,Discovery.hub(cache.recipes.get(area,{})),"Look for a glowing relic, hunt fanged beasts or trade at another town.")
		area = town
	var site := "%s:%d,%d" % [cache.world_id,area.x,area.y]
	var stage := journey.bounty(site)
	var trader: String = People.profile(site,"mira").first
	if (hunt or needs_stone) and stage < 3:
		var position_on_road: Vector2 = chunk.wolf if stage == 1 else _contact(area,"mira")
		if chunk.area != area and stage==1:
			position_on_road = Discovery.hub(cache.recipes.get(area,{}))
		if area == Vector2i.ZERO and stage == 1:
			position_on_road = Chunk.DEN
		var label: String = ["Talk to "+trader,"Wolf den","Return to "+trader][stage]
		var detail: String = ["Speak to %s inside the shop northwest of the shrine. Take the wolf bounty to recover the bell keeper's key." % trader,
			"Follow the west road. Find the gold-collared wolf 132 m west of the shrine.",
			"Report to %s at the shop. She can open the way to the Sunken Belfry." % trader][stage]
		if needs_stone:
			detail = ["Take %s's bounty to earn a sunstone." % trader,"Defeat the marked beast west of the shrine.","Claim the sunstone from %s." % trader][stage]
			if area != Vector2i.ZERO:
				label = "Road hunt" if stage==1 else label
		return _goal(label,area,position_on_road,detail)
	if boss.is_empty():
		return {"label":"Reconnect","detail":"Retry in the journal to locate the gate."}
	var label := "Tier %d %s" % [rank,boss.gate]
	var detail := "%s awaits at the %s in %s. " % [boss.name,boss.gate,Discovery.Names.at(area)]
	if boss.requirement in ["fangs","hunt"] and not hunt and journey.bag.Fangs < 2:
		label = "Gather fangs"
		detail += "Use wolf pelts in the bag to salvage two fangs."
	elif boss.requirement == "shells" and journey.bag.Shells < 2:
		detail += "Use beetle horns or mantis blades in the bag for two shells."
		label = "Gather shells"
	else:
		if hunt:
			detail += "Enter the cave northeast of the shrine. Ring the third bell."
		else:
			detail += str(boss.hint) if boss.requirement == "riddle" else "The way is open."
	var offset := chunk.ruin if chunk.area==area else Vector2.ZERO
	if boss.entrance.has("east"):
		offset = Vector2(boss.entrance.east,boss.entrance.north)
	return _goal(label,area,offset,detail)


func _goal(label: String, area: Vector2i, point: Vector2, detail: String) -> Dictionary:
	var metres := area * Discovery.METRES + Vector2i(400,400) + Vector2i(point)
	return {"label":label,"target":_local(metres),"metres":metres,"local":area == sector,
		"area":area,"detail":detail}


func _parried() -> void:
	if not arena and Errands.Contracts.record(journey,Errands.TRACK,["P"]):
		_feedback("Parry witnessed    •    Journal updated")


func objective() -> Dictionary:
	if arena or room:
		return {}
	var job := Errands.tracked(journey)
	if job and not journey.story.prize:
		if job.role=="camp":
			return _goal(job.label,People.area(job.site),job.point,job.detail)
		if job.role=="survey":
			var target := _goal(job.label,People.area(job.site),job.point,job.detail)
			if job.step<=3:
				target.search_radius = Errands.SEARCH_RADIUS
			return target
		if job.role=="field":
			if job.get("code")=="link" and cache.ready_at(sector):
				if not Waypoints.known(journey,sector):
					return _goal("Link lantern",sector,Discovery.hub(cache.recipes[sector]),job.detail)
				return {"label":"Find a new lantern","detail":job.detail}
			return {"label":job.label,"detail":job.detail}
		return _goal(job.label,People.area(job.site),_contact(People.area(job.site),job.role,job.point),job.detail)
	return main_goal()


func _status() -> void:
	visible = started
	player.visible = started
	if curtain.fallen and not respawn and not busy and not started and not problem.is_empty():
		# Show the retry controls if the starting sector is unavailable.
		curtain.arrive()
	var view: String = book.mode if book.visible else ("map" if atlas.visible else ("bag" if hud.menu else hud.shop))
	if hud.pause_page:
		view = hud.pause_page
	if view != menu_state:
		menu_state = view
		if started:
			curtain.menu(not view.is_empty())
	paused = $Interface/Backdrop.visible or not hud.pause_page.is_empty() or hud.menu or not hud.shop.is_empty() or atlas.visible or book.visible or respawn
	player.controls_enabled = started and not paused
	if paused:
		player.chain_time = 0
		player.clear_buffer()
	var label := ""
	if save_blocked:
		label = journey.fault + "    I   Slots"
	elif busy:
		label = "Fetching nearby sectors…"
	elif not problem.is_empty():
		label = ("R   Retry     " if started else "R   Retry     T   Title     ") + problem
	elif not started:
		label = "Preparing terrain…"
	if blocked and not busy:
		label = "Unexplored ground     •     R   Retry"
	$Interface/Status.text = label
	$Interface/Status.visible = not paused


func _toggle_diagnostics() -> void:
	if hud.pause_page or hud.menu or atlas.visible or book.visible or not hud.shop.is_empty():
		return
	super()
	hud.visible = not $Interface/Backdrop.visible
	_status()


func _input(event: InputEvent) -> void:
	if prologue or respawn or $Interface/Backdrop.visible:
		return
	if event is InputEventMouseMotion and hud.pause_page == "pause":
		for i in hud.MENU_ITEMS.size():
			if hud._menu_rect(i).has_point(event.position-$Interface.offset):
				hud.menu_row = i
				break
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not get_node("/root/PlaytestControls").touch and tap_game(event.position-$Interface.offset):
			get_viewport().set_input_as_handled()


func tap_game(point: Vector2) -> bool:
	if prologue:
		prologue.tap(point)
	elif book.visible:
		book.tap(point)
	elif atlas.visible:
		if atlas.ROUTES.has_point(point):
			_command(KEY_F)
			return true
		if not atlas.BACK.has_point(point):
			return false
		_command(KEY_BACKSPACE)
	elif hud.menu or hud.shop:
		hud.tap_panel(point)
	elif hud.pause_page:
		hud.tap_menu(point)
	elif is_instance_valid(pickup) and primary_label in ["Strike","Punch"] and hud.PICKUP_BUTTON.has_point(point):
		_command(KEY_Z)
	elif bridge_offer and hud.BUILD_BUTTON.has_point(point):
		_command(KEY_B)
	elif Waypoints.nearby(self) and hud.FIELD_BUTTON.has_point(point) and survey_stage()>=0:
		_command(KEY_Y)
	elif Waypoints.nearby(self) and hud.TRAVEL.has_point(point):
		_command(KEY_F)
	elif started and not paused and (hud.stat_button.has_point(point) or hud.skill_button.has_point(point)):
		_command(KEY_I)
		_command(KEY_U if hud.stat_button.has_point(point) else KEY_P)
	elif started and hud.MENU_BUTTON.has_point(point):
		_command(KEY_F1)
	else:
		return false
	# A short click can end between physics ticks. Block its queued strike too.
	player.wait_for_release = Input.is_action_pressed("attack") or Input.is_action_just_pressed("attack")
	player.clear_buffer()
	return true


func _unhandled_key_input(event: InputEvent) -> void:
	if prologue:
		return
	if not event.is_pressed() or event.is_echo() or respawn:
		return
	if event.keycode == KEY_BACKSPACE and $Interface/Backdrop.visible:
		_toggle_diagnostics()
		return
	super(event)
	if not $Interface/Backdrop.visible:
		_command(event.keycode)


func adjust_camera(step: int) -> void:
	camera.set_zoom_percent(100 if step == 0 else camera.zoom_percent + step)
	_layout()
	if not paused:
		hud.notify("Camera zoom  %d%%" % camera.zoom_percent)


func _command(key: Key) -> void:
	if started and not paused and key in [KEY_EQUAL,KEY_PLUS,KEY_KP_ADD,KEY_MINUS,KEY_KP_SUBTRACT,KEY_0]:
		adjust_camera(0 if key==KEY_0 else (-5 if key in [KEY_MINUS,KEY_KP_SUBTRACT] else 5))
		return
	if hud.pause_page:
		hud.menu_key(key)
		return
	if key in [KEY_F1,KEY_F3,KEY_F4] and started and not paused:
		hud.open_menu()
		if key != KEY_F1:
			hud.menu_key(key)
		return
	if hud.shop and hud.service=="sell" and hud.sale_key(key):
		return
	if key == KEY_BACKSPACE:
		if not paused:
			return
		key = KEY_ESCAPE
	if book.visible:
		book.handle(key)
		return
	if key == KEY_L and started and not paused:
		book.open("journal")
		return
	if key==KEY_Z and started and not paused:
		_nearest()
		if pickup:
			interaction = pickup
			primary_label = ACTIONS.get(pickup.get_meta("action"),"Gather")
			_use_target()
			_nearest()
		return
	if key==KEY_B and started and not paused:
		_nearest()
		if bridge_offer:
			_build_bridge()
		return
	if key==KEY_Y and not paused and Waypoints.nearby(self) and survey_stage()>=0:
		_feedback(Errands.bulletin(journey,cache.recipes[sector]))
		return
	if key==KEY_F and started and not hud.menu and not hud.shop and not arena and not room:
		atlas.hide()
		_link_lantern()
		hud.open_routes()
		hud.info = _lantern_notice()
		_status()
		return
	if hud.menu and hud.page:
		if key in [KEY_ESCAPE,KEY_I,KEY_P,KEY_R,KEY_U,KEY_G,KEY_X,KEY_F]:
			if hud.return_to_cheats:
				hud.return_to_cheats = false
				hud.menu = false
				hud.pause_page = "cheats"
				_status()
			elif hud.page=="travel":
				hud.menu = false
				hud.routes.clear()
				_status()
			hud.page = ""
			hud.info = ""
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_E]:
			if hud.page == "travel":
				if not hud.routes.is_empty():
					hud.info = Waypoints.travel(self,hud.routes[hud.row].area)
			elif hud.page == "enhance":
				if player.swing_time>0:
					hud.info = "Wait for your swing to finish."
				else:
					_feedback(Journey.Inventory.Crystals.change(journey.inventory,hud.row,journey.book.learned.has(Journey.Patterns.CRYSTAL+hud.row)))
			elif hud.page == "stats":
				_feedback(journey.learn(hud.row,0,hud.BATCHES[hud.batch]))
			elif hud.page == "skills":
				_feedback(journey.learn(hud.row,hud.col))
			elif hud.page == "armor":
				_feedback(hud.make_armor(journey))
				player.refresh_armor()
			else:
				var plans := journey.book.fields()
				if plans.is_empty():
					return
				_feedback(journey.craft(plans[hud.row]))
				player.refresh_armor()
		else:
			hud.page_key(key)
		return
	if key == KEY_T and ((hud.menu and not hud.banking) or not started):
		if not busy and (not started or _save()):
			get_tree().change_scene_to_file("res://scenes/title.tscn")
		return
	if key != KEY_DELETE:
		hud.discard_pending = false
	if not hud.shop.is_empty():
		if hud.smithing and not hud.service:
			if key in [KEY_1,KEY_2,KEY_3]:
				hud.info = journey.inventory.smith(hud.shop,key-KEY_1)
				player.chain_time = 0
				if not _save():
					hud.info = journey.fault
				return
			if key==KEY_4:
				key = KEY_6
			elif key not in [KEY_6,KEY_E,KEY_ESCAPE]:
				return
		if key in [KEY_7,KEY_8] and not hud.service:
			hud.service = "materials" if key==KEY_7 else "plans"
			hud.plan_tab = 0
			hud.info = ""
			hud.row = hud.first_entry(true)
			return
		if hud.service:
			if key in [KEY_ESCAPE,KEY_E]:
				hud.service = ""
				hud.reset_sale()
				hud.info = ""
			elif hud.service=="plans":
				if key in [KEY_ENTER,KEY_KP_ENTER]:
					hud.info = journey.buy_plan(hud.plan_id())
					if not _save():
						hud.info = journey.fault
				else:
					hud.catalog_key(key,true)
			elif hud.service=="materials":
				if key in [KEY_ENTER,KEY_KP_ENTER,KEY_T]:
					hud.info = journey.barter(hud.row) if key==KEY_T else journey.order(hud.row)
					if not _save():
						hud.info = journey.fault
				else:
					hud.catalog_key(key,true)
			elif hud.navigate(key):
				hud.reset_sale()
			elif key in [KEY_ENTER,KEY_KP_ENTER]:
				var repair: bool = hud.service == "repair"
				var quantity: int = 1 if repair else hud.sale_count()
				if not repair and journey.inventory.quote(hud.cell,false):
					if not journey.inventory.sale_total(hud.cell,quantity):
						hud.info = "Check quantity or sale total."
						return
					if not hud.confirm_sale:
						hud.confirm_sale = true
						return
				hud.reset_sale()
				var coins: int = journey.bag.Coins
				hud.info = journey.inventory.service(Journey.Inventory.IN_HAND if repair and hud.worn_slot==0 else hud.cell,repair,quantity)
				if journey.bag.Coins!=coins:
					Errands.Requests.record(journey,["repair" if repair else "trade"])
				player.chain_time = 0
				if not _save():
					hud.info = journey.fault
			return
		if key in [KEY_5,KEY_6]:
			hud.reset_sale()
			hud.service = "sell" if key == KEY_5 else "repair"
			hud.withdraw = false
			hud.cell = 0
			hud.worn_slot = 0 if key==KEY_6 and journey.inventory.weapon else -1
			hud.info = ""
			return
		if key == KEY_L:
			var rank := int(journey.story.heard.get(hud.shop + "/mira", 0))
			var site: String = hud.shop
			hud.shop = ""
			book.open("talk", "mira", rank, site)
			return
		if key in [KEY_ESCAPE, KEY_E]:
			hud.shop = ""
			hud.smithing = false
			player.wait_for_release = key == KEY_E
			_status()
		elif key in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_9]:
			hud.info = journey.trade(hud.shop, key - KEY_1 + 1, shop_danger(hud.shop))
			if not _save():
				hud.info = journey.fault
		return
	if atlas.visible:
		if key in [KEY_M, KEY_ESCAPE]:
			atlas.hide()
			_status()
		else:
			atlas.handle_key(key)
		return
	if key == KEY_M and started and not hud.menu:
		if arena or room:
			hud.notify("Step outside to open the map." if room else "The arena lies outside the world map.")
			return
		journey.chart.load_hues(cache)
		atlas.passes = Chunk.Passes.exits(sector,cache.recipes)
		atlas.camps.clear()
		var recipe: Dictionary = cache.recipes[sector]
		if journey.changes.has(recipe.id+"/camp-map"):
			var points := Chunk.camps(recipe.id,sector,Discovery.hub(recipe),recipe.seed,Chunk.Passes.modern(recipe),
				recipe.get("traversal",{}).get("policy")=="mountain-passes-v3")
			for i in points.size():
				var id := Errands.Requests.id(recipe.id,"wild"+str(i))
				if not journey.changes.has(id+"/paid"):
					var point := _local(sector*800+Waypoints.CENTER+Vector2i(points[i]))
					atlas.camps.append(Vector2(point.x,point.z))
		atlas.open(journey,sector,origin,player.position,player.direction,objective(),
			cache.bosses.get(journey.story.tier,{}).get("entrance",{}))
		_status()
		return
	if key == KEY_R and not busy and not hud.menu and not save_blocked and not arena and not room:
		blocked = false
		_refresh()
	if not started and (not save_blocked and (busy or _folder().is_empty())):
		return
	if key == KEY_I or key == KEY_ESCAPE:
		hud.info = ""
		if hud.menu:
			hud.menu = false
			hud.banking = false
			hud.withdraw = false
		else:
			_save()
			hud.cell = 0
			hud.worn_slot = -1
			hud.show_slots()
		_status()
		return
	if started and hud.menu:
		if key == KEY_O:
			hud.cell = 0
			_feedback(journey.inventory.organize(hud.withdraw))
			hud.worn_slot = -1
			return
		if key in [KEY_U,KEY_P,KEY_G,KEY_R,KEY_X] and not hud.banking:
			hud.page = {KEY_U:"stats",KEY_P:"skills",KEY_G:"armor",KEY_R:"recipes",KEY_X:"enhance"}[key]
			hud.row = hud.first_entry(false) if key==KEY_R else 0
			hud.replace_id = -1
			hud.plan_offsets.fill(0)
			hud.col = 1 if key==KEY_P else 0
			hud.batch = 0
			hud.info = ""
			return
		if key == KEY_DELETE and not hud.banking:
			var storage := journey.inventory
			if hud.worn_slot>=0 or player.swing_time > 0 or storage.pack[hud.cell] == null:
				return
			if hud.discard_pending:
				storage.discard(hud.cell)
				player.chain_time = 0
				hud.discard_pending = false
				_feedback("Discarded.")
			else:
				hud.discard_pending = true
			return
		if hud.navigate(key):
			return
		if key in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
			player.wait_for_release = key == KEY_E
			_use_cell()
			return
		if hud.banking:
			return
	if hud.menu and key in [KEY_1, KEY_2, KEY_3]:
		var number: int = key - KEY_1 + 1
		if busy:
			hud.info = "Finish discovery before switching."
		elif cache.archived and journey.summary(number) == "New adventure":
			hud.info = "Choose New game at the title to start in the current world."
		elif not started or _save():
			_start(number,true)
		return
	if not started:
		return
	match key:
		KEY_B:
			if hud.menu:
				_feedback(journey.change_style())
		KEY_Q:
			if player.swing_time == 0:
				if not journey.inventory.cycle():
					_feedback("No other weapon fits. Check your bag.")
					return
				hud.cell = 0
				player.chain_time = 0
				_feedback(journey.gear() + " equipped")
		KEY_H: _feedback(journey.consume("Herbs"))
		KEY_V: _feedback(journey.consume("Berries"))
		KEY_C:
			if hud.menu:
				_feedback(journey.craft(0))
				player.refresh_armor()
		KEY_F5:
			if journey.cheats.active():
				hud.notify("Test active   •   Saving is paused")
			else:
				_feedback("Saved to slot %d" % journey.slot)


func shop_danger(site: String) -> int:
	var recipe: Dictionary = cache.recipes.get(People.area(site),{})
	return int(recipe.get("difficulty",{}).get("level",1))


func _use_cell() -> void:
	var storage := journey.inventory
	if hud.worn_slot>=0:
		if player.swing_time>0:
			hud.info = "Wait for your swing to finish."
			return
		_feedback(journey.take_off(hud.worn_slot,hud.banking))
		player.refresh_armor()
		player.chain_time = 0
		return
	if hud.banking:
		_feedback(storage.transfer(hud.cell, hud.withdraw))
		player.chain_time = 0
		return
	var index := Journey.Inventory.anchor(storage.pack, hud.cell)
	var item: Variant = storage.pack[index]
	if not item:
		hud.info = "Empty cell."
	elif item.kind in Journey.Inventory.SHAPES:
		if player.swing_time>0:
			hud.info = "Wait for your swing to finish."
			return
		player.chain_time = 0
		_feedback(journey.equip_cell(index))
		player.refresh_armor()
	elif item.has("count"):
		_feedback(journey.consume(item.kind))
	else:
		hud.info = "Visit a bank to store this item."


func _save() -> bool:
	save_timer = 0
	if not started or save_blocked or respawn or journey.health <= 0:
		return false
	if not arena and not room:
		journey.anchor = origin
		journey.offset = Vector2(player.position.x, player.position.z)
		journey.yaw = atan2(player.direction.x, player.direction.z)
	if not journey.save():
		return false
	if remember_slot and not journey.folder.is_empty():
		if not cache._write(journey.folder + "/active", str(journey.slot).to_utf8_buffer()):
			journey.fault = "Saved. Could not remember the active slot."
			return false
		remember_slot = false
	return true


func _exit_tree() -> void:
	_cancel_stream()
	_save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_save()


func _feedback(text: String) -> void:
	if not _save():
		text = journey.fault
	if hud.menu:
		hud.info = text
		hud.show_slots()
	else:
		hud.notify(text)


func _physics_process(delta: float) -> void:
	if not started or paused:
		return
	fishing.tick(self,delta)
	if room:
		return
	if arena:
		arena.tick(delta, player)
	else:
		var chunk: Chunk = chunks.get(_key(player.position,origin))
		if chunk:
			var relative := player.position-chunk.position
			player.terrain_tick(delta,chunk.footing(Vector2(relative.x,-relative.z)))
	if respawn:
		return
	var safe := in_town(player.position)
	for enemy: Beetle in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_queued_for_deletion() or enemy.get_parent().is_queued_for_deletion() or not is_ancestor_of(enemy):
			continue
		if enemy.poison_tick(delta):
			_defeat(enemy)
			continue
		enemy.tick(delta,self,safe)
		if respawn:
			break


func in_town(pos: Vector3) -> bool:
	if room or arena:
		return false
	var chunk: Chunk = chunks.get(_key(pos,origin))
	if not chunk or not chunk.town:
		return false
	var local := pos-chunk.position
	return (chunk.base+Vector2(local.x,-local.z)).distance_to(chunk.hub)<Chunk.TOWN_RADIUS


func habitat_at(pos: Vector3) -> String:
	var chunk: Chunk = chunks.get(_key(pos,origin))
	if not chunk:
		return ""
	var local := pos-chunk.position
	return chunk.field.regions.habitat(Vector2(local.x,-local.z))


func height_at(pos: Vector3) -> float:
	if room:
		return 0.0
	if arena:
		return 0.0 if pos.length() <= Arena.RADIUS else NAN
	var key := _key(pos, origin)
	if not chunks.has(key) or _water(pos,true):
		return NAN
	var chunk: Chunk = chunks[key]
	var local := pos - chunk.position
	return chunk.floor_height(Vector2(local.x,-local.z))


func clear_path(a: Vector3, b: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(a + Vector3.UP, b + Vector3.UP, 1, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# Nearest open edge in local metres. Clip the luminous line at corners so
# another territory's gate never appears to run across an open path.
func _find_veil() -> void:
	var previous := veil
	veil = {}
	var closest := 24.
	var site := Vector2(Discovery.site(sector))
	var p := Vector2(origin-sector*800)+Vector2(player.position.x,-player.position.z)
	for d in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(-1,-1)]:
		var other: Vector2i = sector+d
		if not cache.recipes.has(other) or Chunk.Passes.sealed(sector,other,cache.recipes):
			continue
		var level := Discovery.required_level(cache.recipes[other])
		if journey.level>=level:
			continue
		var delta := Vector2(Discovery.site(other)+d*800)-site
		var normal := delta.normalized()
		var distance := (site+delta*.5-p).dot(normal)
		if distance<0. or distance>=closest:
			continue
		var axis := Vector3(normal.x,0,-normal.y)
		var edge := player.position+axis*distance
		if Discovery.region(edge+axis*.1,origin)!=other:
			continue
		var tangent := Vector3(normal.y,0,normal.x)
		# Anchor to the two sites, not the traveler's moving projection.
		var mid := _local(sector*800+Discovery.site(sector))+axis*delta.length()*.5
		var index := roundi(tangent.dot(edge-mid)/2.)
		closest = distance
		# The sample window only moves every two metres along the boundary.
		if previous.get("other")==other and previous.index==index and previous.revision==terrain_revision and previous.level==level:
			veil = previous
			continue
		var points := PackedVector3Array()
		for i in range(index-18,index+19):
			var spot := mid+tangent*i*2.
			if Discovery.region(spot+axis*.1,origin)!=other or Discovery.region(spot-axis*.1,origin)!=sector:
				continue
			var tile: Chunk = chunks.get(_key(spot,origin))
			if tile:
				var local := spot-tile.position
				spot.y = tile.field.at(local.x,-local.z).w
				points.append(spot)
		veil = {"level":level,"place":Discovery.Names.at(other),"points":points,"parity":index%2,
			"other":other,"index":index,"revision":terrain_revision}


func _region() -> void:
	_find_veil()
	var key := _key(player.position, origin)
	if not chunks.has(key):
		return
	var chunk: Chunk = chunks[key]
	var pos: Vector3 = player.position - chunk.position
	if in_town(player.position):
		hud.biome = People.town(chunk.area)
		return
	hud.biome = chunk.field.regions.title(Vector2(pos.x,-pos.z))


func _can_hit(enemy: Beetle, start := 0.0, finish := 1.0) -> bool:
	if not enemy.reachable() or enemy.is_queued_for_deletion():
		return false
	var diff := enemy.global_position - player.position
	diff.y = 0
	return player.touches(diff,enemy.BODY_RADIUS*enemy.scale.x,start,finish) and clear_path(player.position,enemy.global_position)


func _primary() -> void:
	_nearest()
	if player.link_ready() or primary_label in ["Strike","Punch"]:
		if not player.swing():
			hud.notify("Recover stamina")
	else:
		_use_target()


func _reveal_gate() -> void:
	var boss: Dictionary = cache.bosses.get(journey.story.tier,{})
	if not boss or arena or room:
		return
	var stop := Journey.Story.objective(boss,journey)
	for chunk: Chunk in chunks.values():
		chunk.reveal_gate(boss)
		if stop:
			chunk.reveal_trial(stop)


# A billboard can cross the face even when its owner is several metres away.
# Use the camera plane so the same clearance works indoors and at every zoom.
func _clear_nameplates() -> void:
	var view: Basis = camera.global_basis.inverse()
	var center := player.global_position + Vector3.UP * 1.14
	for label: People.WorldLabel in get_tree().get_nodes_in_group("world_labels"):
		if not is_ancestor_of(label):
			continue
		var gap := view * (label.global_position - center)
		var width := 1.55
		if not label.icon:
			width = 0.85 + label.text.length() * label.height * 0.33
		label.visible = absf(gap.x) > width or absf(gap.y) > 1.55


# Offer a river row or a chord through the nearest pond. Prefer the axis
# facing the opposite bank and try the other axis if a landing is blocked.
func _bridge_site() -> Dictionary:
	var tile: Chunk = chunks.get(_key(player.position,origin))
	if not tile or arena or room:
		return {}
	var local := player.position-tile.position
	var p := tile.base+Vector2(local.x,-local.z)
	if tile.water(p) or tile.on_bridge(p):
		return {}
	var row := roundi(p.y)
	if absf(Chunk.river_x(row)-p.x)<=5.6:
		var deck := Chunk.river_span(row)
		if tile.water(deck.get_center()) and _clear_span(tile,deck):
			return {"key":tile.bridge_key(row)}
		return {}
	var center := Vector2(-15,-10)
	if p.distance_to(center)>11:
		center = ((p-Vector2(55,56))/100).round()*100+Vector2(55,56)
	var delta := p-center
	if delta.length()>11.4:
		return {}
	var north_south := absf(delta.y)>absf(delta.x)*.75
	for vertical in [north_south,not north_south]:
		var lane: String = ("N" if vertical else "E")+str(roundi(delta.x if vertical else delta.y))
		var deck := Chunk.pool_span(center,lane)
		var axis: Vector2 = Vector2.DOWN if vertical else Vector2.RIGHT
		var near := deck.get_center()+axis*delta.dot(axis)
		if not tile.water(deck.get_center()) or not tile.water(near.direction_to(deck.get_center())*3.4+near):
			continue
		if _clear_span(tile,deck):
			return {"key":tile.pool_key(center),"lane":lane}
	return {}


func _clear_span(tile: Chunk, deck: Rect2) -> bool:
	var half := Vector2(deck.size.x*.5,0) if deck.size.x>deck.size.y else Vector2(0,deck.size.y*.5)
	var center := deck.get_center()-tile.base
	var mid := tile.position+Vector3(center.x,0,-center.y)
	var side := Vector3(half.x,0,-half.y)
	var a := mid-side
	var b := mid+side
	a.y = height_at(a)
	b.y = height_at(b)
	if is_nan(a.y) or is_nan(b.y) or not clear_path(a,b):
		return false
	var steps := ceili(half.length()*4)
	for i in steps+1:
		var point := a.lerp(b,float(i)/steps)
		var part: Chunk = chunks.get(_key(point,origin))
		if not part:
			return false
		var offset := point-part.position
		var p := part.base+Vector2(offset.x,-offset.z)
		if part.passes.obstructed(p,.45) or part.inside_house(p):
			return false
		for other in part.decks:
			var shift := Vector2((tile.area-part.area)*800)
			if other.intersects(Rect2(deck.position+shift,deck.size)):
				return false
	return true


func _build_bridge() -> void:
	var site := _bridge_site()
	if site.is_empty():
		return
	if not journey.pay({"Wood":Chunk.BRIDGE_WOOD}):
		hud.notify("Chop trees for %d Wood to build a bridge." % Chunk.BRIDGE_WOOD)
		return
	if site.has("lane"):
		if not journey.changes.has(site.key):
			journey.changes[site.key] = {}
		journey.changes[site.key][site.lane] = true
	else:
		journey.changes[site.key] = true
	for tile: Chunk in chunks.values():
		tile.refresh_bridges()
	if staging and staging.earth and not staging.field.heights.is_empty():
		staging.refresh_bridges()
	_follow_ground()
	journey.chart.has_position = false
	journey.chart.explore(origin,player.position,sector,chunks)
	sound.effect("chop")
	Errands.Requests.record(journey,["bridge"])
	_nearest()
	_feedback("Bridge built")


func survey_stage() -> int:
	return Errands.step(journey,cache.recipes[sector].id,Errands.SURVEY)


func _search_zone() -> Dictionary:
	if arena or room or journey.story.prize or not str(journey.changes.get(Errands.TRACK,"")).ends_with("/errand-4"):
		return {}
	var job := Errands.tracked(journey)
	if not job or job.step>3 or People.area(job.site)!=sector:
		return {}
	var delta := player.position-_local(sector*800+Waypoints.CENTER+Vector2i(job.point))
	return job if Vector2(delta.x,delta.z).length()<=Errands.SEARCH_RADIUS else {}


func _nearest() -> void:
	pickup = null
	var reach := INTERACTION_RANGE
	bridge_offer = false
	_clear_nameplates()
	interaction = null
	var closest := INF
	opponent = ""
	var best := INTERACTION_RANGE
	var targets := {player.model: false}
	var attack := false
	for enemy: Beetle in get_tree().get_nodes_in_group("enemies"):
		if room or not is_ancestor_of(enemy) or enemy.is_queued_for_deletion() or enemy.get_parent().is_queued_for_deletion():
			continue
		if enemy.alerted:
			battle_hold = 2.8
			var range_sq := player.position.distance_squared_to(enemy.global_position)
			if range_sq < closest:
				closest = range_sq
				opponent = enemy.species
		if player.position.distance_squared_to(enemy.global_position) < 2500:
			var close := _can_hit(enemy)
			targets[enemy.body] = close
			attack = attack or close
	_reveal_gate()
	for obj: Node3D in get_tree().get_nodes_in_group("interactions"):
		if not is_ancestor_of(obj) or obj.get_parent().is_queued_for_deletion() or (room and not room.is_ancestor_of(obj)):
			continue
		var distance := obj.global_position.distance_to(player.position)
		var action: String = obj.get_meta("action")
		if distance<reach and (action.begins_with("Gather ") or action in ["Open chest","Collect loot","Take sunstone"]):
			pickup = obj
			reach = distance
		var npc := action.begins_with("Speak to ")
		if npc and distance<50 and obj.has_meta("nameplate"):
			var tag: People.WorldLabel = obj.get_meta("nameplate")
			var full_id: String = obj.get_meta("id")
			var request := Errands.Requests.id(full_id.get_base_dir(),full_id.get_file())
			var available := not journey.changes.has(request+"/paid")
			if obj.has_meta("job"):
				available = available or not journey.changes.has(Errands.key(full_id.get_base_dir(),obj.get_meta("job"))+"/paid")
			if obj.has_meta("angler"):
				available = available or (journey.story.tier>=2 and not journey.has_pole())
			tag.text = obj.get_meta("first") + ("  !" if available else "")
		if distance < INTERACTION_RANGE or (npc and distance < 50):
			targets[obj] = distance < INTERACTION_RANGE
		if distance < best:
			best = distance
			interaction = obj
	if outlines:
		outlines.refresh(targets,player.model)
	primary_label = "Punch" if journey.weapon < 0 else "Strike"
	hud.prompt = interaction.get_meta("action") if interaction and not attack and not player.link_ready() else ""
	# Combat always takes priority over a cast, including a bite in progress.
	if attack or opponent or player.link_ready():
		fishing.cancel()
		if pickup and not attack and not player.link_ready():
			interaction = pickup
			hud.prompt = pickup.get_meta("action")
			primary_label = ACTIONS.get(hud.prompt,"Gather")
		else:
			hud.prompt = ""
		return
	elif fishing.active():
		interaction = null
		primary_label = "Reel" if fishing.hooked() else "Wait"
		hud.prompt = "" if fishing.hooked() else "Watch the float   •   Move to cancel"
		return
	else:
		bridge_offer = not _bridge_site().is_empty()
	if not interaction and _search_zone():
		primary_label = "Search"
		hud.prompt = "Search   /   "+Errands.tracked(journey).label
		return
	elif bridge_offer and not interaction and not journey.has_pole():
		primary_label = "Build"
		hud.prompt = "Build bridge   ·   %d/%d Wood" % [journey.bag.Wood,Chunk.BRIDGE_WOOD]
		return
	elif not interaction and not arena and not room and fishing.find_water(self):
		if not journey.has_pole():
			hud.prompt = "Fishing pole · Defeat the Bell Hound" if journey.story.tier==1 else "Fishing pole · Ask Robin in Lantern Vale's shop"
			return
		primary_label = "Cast"
		hud.prompt = "Cast a line   •   Reel at the bite"
		return
	if hud.prompt:
		primary_label = ACTIONS.get(hud.prompt,"Talk")
	if hud.prompt.begins_with("Gather "):
		primary_label = "Gather"
	if hud.prompt.begins_with("Inspect "):
		primary_label = "Inspect"
	if hud.prompt=="Enter house":
		hud.prompt = "Enter "+interaction.get_meta("sign","house")
	if hud.prompt.begins_with("Enter "):
		primary_label = "Enter"
	if hud.prompt == "Rest" and journey.changes.has("shrine/loot"):
		hud.prompt = "Collect trophies"
		primary_label = "Claim"
	if hud.prompt == "Rest" and journey.story.prize:
		hud.prompt = "Collect shield"
		primary_label = "Claim"
	if hud.prompt and interaction.has_meta("harvest"):
		var kind: String = interaction.get_meta("harvest")
		var info: Dictionary = Chunk.HARVEST[kind]
		var cuts := int(journey.changes.get(interaction.get_meta("id") + _progress_key(kind), 0))
		primary_label = hud.prompt.get_slice(" ",0)
		hud.prompt += " · Free axe at the blacksmith" if journey.weapon < 0 else " · %d/%d" % [cuts, info.strength]
		if journey.weapon < 0:
			primary_label = "Punch"


func _interact() -> void:
	_nearest()
	_use_target()


func _use_target() -> void:
	if primary_label=="Search":
		var job := _search_zone()
		if job:
			var id := Errands.key(job.site,job.job)
			journey.changes[id+"/"+Errands.ROUTES[job.job][job.step-1]] = true
			_feedback(job.label+"   /   Next: "+Errands.tracked(journey).label)
			_nearest()
		return
	if primary_label=="Build":
		_build_bridge()
		return
	if primary_label in ["Cast","Reel","Wait"]:
		fishing.action(self)
		_nearest()
		return
	if not interaction:
		hud.notify("Move closer to interact")
		return
	var action: String = interaction.get_meta("action")
	var id: String = interaction.get_meta("id")
	var chunk := interaction.get_parent() as Chunk
	if arena:
		if action == "Leave arena" and _save():
			_enter(journey)
		return
	if action == "Enter house":
		if busy:
			hud.notify("Finishing discovery. Try the door again.")
		elif _save():
			_enter_house(chunk.settlement,id.get_file(),chunk.houses.size())
		else:
			hud.notify(journey.fault)
		return
	if action == "Leave house":
		if _save():
			_enter(journey)
		else:
			hud.notify(journey.fault)
		return
	var facing: Vector3 = interaction.global_position - player.position
	facing.y = 0
	if facing.length() > 0.01:
		player.direction = facing.normalized()
	if action == "Open vault":
		hud.banking = true
		hud.worn_slot = -1
		hud.withdraw = false
		hud.cell = 0
		hud.info = ""
		hud.show_slots()
		_status()
		return
	if action.begins_with("Inspect "):
		var stop := Journey.Story.objective(cache.boss(journey.story.tier),journey)
		if stop.get("id")!=id:
			return
		var result := Journey.Story.resolve(stop,journey)
		if journey.changes.has(id):
			chunk.collect(interaction)
			interaction = null
		_feedback(result)
		return
	if action.begins_with("Enter "):
		book.open("gate", "", journey.story.tier, chunk.settlement)
		return
	if action.begins_with("Speak to "):
		var site := room.settlement if room else chunk.settlement
		if not room and id.get_file()=="scout" and not chunk.town:
			journey.changes[site+"/camp-map"] = true
		var client := Errands.STARTERS.find(id.get_file())
		if client>=0:
			Errands.Contracts.assign(journey,site,client)
		var rank := journey.story.speak(id, randf())
		_save()
		book.open("talk",id.get_file(),rank,site)
		return
	if action == "Rest":
		_link_lantern()
		if journey.changes.has("shrine/loot"):
			if journey.inventory.exchange({},journey.changes["shrine/loot"]):
				journey.changes.erase("shrine/loot")
				_feedback("Collected hunting trophies.")
			else:
				hud.notify("Free space in your bag for trophies.")
			return
		if journey.story.prize:
			_feedback(_shield())
			return
		journey.health = journey.max_health()
		journey.stamina = journey.max_stamina()
		journey.hour = 20.0 if journey.hour >= 6 and journey.hour < 18 else 8.0
		var signal_text := Errands.Contracts.vigil(journey,chunk.settlement)
		var notice := _lantern_notice()
		var rest := "Rested until dusk" if journey.hour == 20 else "Rested until morning"
		_feedback(signal_text if signal_text else (notice if notice else rest))
		return
	if journey.changes.has(id):
		return
	var text := ""
	if interaction.has_meta("harvest"):
		action = "Chop tree"
	elif interaction.has_meta("resource"):
		action = "Gather herb"
	match action:
		"Chop tree":
			if journey.weapon < 0:
				hud.notify("No weapon? Ask a blacksmith for a free axe.")
			elif player.swing(true):
				chop_target = interaction
			else:
				hud.notify("Recover stamina to harvest")
			return
		"Gather herb":
			var resource: String = interaction.get_meta("resource","Herbs")
			text = journey.collect(id, {resource:1})
		"Open chest":
			var drop := Journey.Inventory.roll(chunk.sector_seed + id, chunk.danger, true)
			text = journey.collect(id, {"Coins":Journey.Inventory.Market.chest_coins(chunk.sector_seed+id), "Herbs": 2, "Berries":2}, drop)
		"Collect loot":
			var source := id.trim_suffix("/loot")
			text = _claim(source)
		"Take sunstone":
			text = journey.collect(id, {"Sunstones": 1})
		_:
			return
	if not journey.changes.has(id):
		hud.notify(text)
		return
	if action=="Gather herb":
		Errands.Contracts.record(journey,Errands.TRACK,["G","H"] if interaction.get_meta("resource","Herbs")=="Herbs" else ["G"])
	chunk.collect(interaction)
	interaction = null
	hud.prompt = ""
	_feedback(text)


func _claim(id: String, trophy := "") -> String:
	if not trophy:
		trophy = journey.changes.get(id+"/trophy","")
		# Very old overflow records had only a flag for the part owed.
		if not trophy and journey.changes.has(id+"/unclaimed"):
			var fanged: bool = journey.changes.get(id+"/fangs",id.ends_with("/wolf") or id.ends_with("/fang"))
			trophy = "Fangs" if fanged else "Shells"
	var key := id+"/loot"
	var count := int(journey.changes.get(id+"/quantity",1))
	if trophy and not journey.changes.has(id+"/unclaimed") and journey.echoes.ranks[Journey.Echoes.LUCK]:
		count = journey.echoes.trophies(randf())
	var text := journey.collect(key,{trophy:count} if trophy else {})
	if journey.changes.has(key):
		for suffix in ["/unclaimed","/fangs","/level","/trophy","/quantity"]:
			journey.changes.erase(id+suffix)
	else:
		journey.changes[id+"/unclaimed"] = true
		journey.changes[id+"/trophy"] = trophy
		journey.changes[id+"/quantity"] = count
	return text


func _progress_key(kind: String) -> String:
	# Legacy /cuts identifies trees even in a biome reinterpreted as desert.
	return "/cuts" if kind in Chunk.TREES else "/hits"


func _cut(tree: Node3D) -> void:
	if journey.weapon < 0 or not is_instance_valid(tree) or not tree.is_in_group("interactions") \
			or player.position.distance_to(tree.global_position) > INTERACTION_RANGE + 0.3:
		return
	var id: String = tree.get_meta("id")
	var kind: String = tree.get_meta("harvest","oak")
	var info: Dictionary = Chunk.HARVEST[kind]
	var key := id + _progress_key(kind)
	var axe: bool = journey.inventory.held().kind == "Axe"
	var cuts := int(journey.changes.get(key, 0)) + (3 if axe else 1)
	var text := ""
	if cuts >= info.strength:
		text = journey.collect(id, info.yield_items.duplicate())
		if not journey.changes.has(id):
			hud.notify(text)
			return
		journey.changes.erase(key)
		tree.get_parent().collect(tree)
		if kind in Chunk.TREES:
			Errands.Contracts.record(journey,Errands.TRACK,["T"])
	else:
		journey.changes[key] = cuts
	sound.effect("chop", 0.75 if cuts >= info.strength else 1.0)
	var broken := journey.inventory.wear(1 if axe else 3)
	_nearest()
	if not broken.is_empty() or not text.is_empty():
		_feedback(broken if broken else text)
	else:
		_save()


func _strike(start := 0.0, finish := 1.0) -> void:
	if player.chopping:
		_cut(chop_target)
		chop_target = null
		return
	# One swing can touch several targets on different physics frames.
	# A direct strike outside the animation is a complete, separate blow.
	if player.swing_time<=0:
		player.struck.clear()
		player.swing_weapon = journey.weapon
		player.sockets = journey.inventory.held().get("sockets",[]).duplicate()
		player.arced = false
	var contacts: Array[Beetle] = []
	var weapon: int = player.swing_weapon
	var broken := ""
	var possible := 0
	var count_duel: bool = player.struck.is_empty() and journey.training.learned(Journey.Training.DUEL)
	for enemy: Beetle in get_tree().get_nodes_in_group("enemies"):
		if enemy.get_parent().is_queued_for_deletion() or not is_ancestor_of(enemy) or journey.changes.has(enemy.id) or player.struck.has(enemy.id):
			continue
		if count_duel and _can_hit(enemy):
			possible += 1
		if _can_hit(enemy,start,finish):
			contacts.append(enemy)
	for enemy in contacts:
		var diff := enemy.global_position - player.position
		diff.y = 0
		if player.struck.is_empty():
			sound.effect("hit", 0.95 if weapon < 0 else (1.1 if weapon == 0 else 0.8))
			broken = journey.inventory.wear(1)
			if player.combo == 3:
				journey.restore_stamina(journey.training.effect(Journey.Training.MOMENTUM))
			elif player.combo == 2:
				journey.restore_stamina(journey.training.effect(Journey.Training.RHYTHM))
		var before := enemy.health
		var extra := journey.training.effect(Journey.Training.DUEL) if possible==1 and player.struck.is_empty() else 0
		player.struck[enemy.id] = true
		if enemy.opening():
			extra += journey.training.effect(Journey.Training.OPENING)
		if before*4 < enemy.max_hp:
			extra += journey.training.effect(Journey.Training.REAPER)
		if not enemy.alerted:
			extra += journey.training.effect(Journey.Training.HUNT)
		var power := roundi(player.swing_power*(1.0+extra/100.0))
		if "Blaze" in player.sockets:
			power += maxi(1,roundi(power*0.25))
		var killed := enemy.damage(power,diff,player.element)
		enemy.infuse(player.sockets,before-enemy.health,player.combo==3)
		var events := []
		if not arena and before>enemy.health:
			if weapon==1: events.append("A")
			if weapon<0: events.append("U")
			if player.combo==2: events.append("L")
			if player.combo==3: events.append("C")
			if not killed and Errands.Contracts.record(journey,Errands.TRACK,events):
				_feedback("Field task complete    •    Journal updated")
		if before > enemy.health and player.element == "Storm":
			journey.restore_stamina(5)
		if killed:
			_defeat(enemy,events)
		if before>enemy.health and "Arc" in player.sockets and not player.arced:
			player.arced = true
			_chain(enemy,contacts)
	if broken:
		player.chain_time = 0
		_feedback(broken)


func _defeat(enemy: Beetle, events := []) -> void:
	if journey.changes.has(enemy.id):
		return
	if not arena:
		events.append("hunt")
		if journey.hour>=18 or journey.hour<6:
			events.append("night")
	if not arena and enemy.habitat=="forest" and enemy.behavior in ["charge","bite"]:
		events.append("F" if enemy.wolf else "B")
	# A killing blow can satisfy several conditions, but only the current task.
	if events:
		Errands.Contracts.record(journey,Errands.TRACK,events)
	journey.heal(journey.training.effect(Journey.Training.SIPHON) +
		roundi(journey.max_health()*journey.training.effect(Journey.Training.HARVEST)/100.0))
	journey.restore_stamina(journey.training.effect(Journey.Training.VIGOR))
	if enemy is Fallen:
		if journey.echoes.fallen.erase(enemy.id):
			journey.echoes.balance += 1
			var prize := journey.reward(enemy.id,{},Journey.Progression.elite(enemy.level))
			_feedback("Fallen defeated   •   +1 Echo   •   "+prize)
		return
	if arena:
		var rank := journey.story.tier
		journey.story.tier += 1
		journey.changes.erase(Errands.TRACK)
		var trials: Array = arena.definition.get("trials",[])
		var chapter := journey.reward(enemy.id, {}, Journey.Progression.warden(rank,trials.size()))
		_feedback("Warden slain    •    " + chapter + "   " + _trophy("Warden"))
		cache.fetch_boss(journey.story.tier)
		return
	var chunk := enemy.get_parent() as Chunk
	if enemy.has_meta("trial"):
		_feedback("Guard defeated    •    " + _elite_reward(enemy,"Guard"))
		return
	if enemy.pattern == "ashwing":
		var report := _elite_reward(enemy,"Ashwing")
		_feedback("Ashwing defeated    " + report)
		return
	var xp := Journey.Progression.kill(enemy.level,enemy.fanged)
	var earned := journey.reward(enemy.id, {}, xp)
	var loot := _claim(enemy.id,Journey.Inventory.Goods.trophy(enemy.species))
	if journey.changes.has(enemy.id + "/unclaimed"):
		chunk.loot_chest(Vector2(enemy.home.x, -enemy.home.z), enemy.id)
		loot = "Bag full. Loot left at the nest."
	_feedback(loot + "   " + earned)


func _chain(source: Beetle, contacts: Array[Beetle]) -> void:
	var previous := source
	for fraction in [0.5,0.25]:
		var target: Beetle
		var best := 8.0
		for other: Beetle in get_tree().get_nodes_in_group("enemies"):
			if not is_ancestor_of(other) or other in contacts or player.struck.has(other.id) or other.is_queued_for_deletion() or other.get_parent().is_queued_for_deletion():
				continue
			var d := previous.global_position.distance_to(other.global_position)
			if d<best and other.reachable() and clear_path(previous.global_position,other.global_position):
				target = other
				best = d
		if not target:
			break
		player.struck[target.id] = true
		_bolt(previous,target)
		var before := target.health
		if target.damage(maxi(1,roundi(player.swing_power*fraction)),target.global_position-previous.global_position):
			_defeat(target)
		if before==target.health:
			break
		previous = target


func _bolt(source: Beetle, target: Beetle) -> void:
	# Parent the brief flash to the source so world recentering moves it too.
	var beam := MeshInstance3D.new()
	var mesh := ImmediateMesh.new()
	beam.mesh = mesh
	source.add_child(beam)
	var end := beam.to_local(target.global_position+Vector3.UP)
	var start := beam.to_local(source.global_position+Vector3.UP)
	for thickness in [0.17,0.06]:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,Beetle._glow(Color("a05cff") if thickness>0.1 else Color("f7fcff")))
		for i in 9:
			var p := start.lerp(end,i/8.0)
			if i>0 and i<8:
				p.y += 0.23 if i%2 else -0.17
			mesh.surface_add_vertex(p-Vector3.UP*thickness)
			mesh.surface_add_vertex(p+Vector3.UP*thickness)
		mesh.surface_end()
	beam.create_tween().tween_callback(beam.queue_free).set_delay(0.18)


func _elite_reward(enemy: Beetle, kind: String) -> String:
	# Kill credit is independent of bag space. Keep overflow at the shrine.
	var result := journey.reward(enemy.id,{},Journey.Progression.elite(enemy.level))
	return result+"  "+_trophy(kind)


func _trophy(kind: String) -> String:
	var trophy := Journey.Inventory.Goods.trophy(kind)
	var count := journey.echoes.trophies(randf())
	if journey.inventory.exchange({},{trophy:count}):
		return "+%d %s"%[count,trophy]
	var due: Dictionary = journey.changes.get("shrine/loot",{})
	due[trophy] = int(due.get(trophy,0))+count
	journey.changes["shrine/loot"] = due
	return "Collect trophy at shrine."


func _shield() -> String:
	if not journey.inventory.exchange({}, {"Warden seal":1}, {"kind":"Shield", "defense":4 + journey.story.prize * 2}):
		return "Free 2×2 + 1 cell for shield and seal at a shrine."
	journey.story.prize = 0
	return "Shield and Warden seal received"


func _leave_overworld() -> void:
	fishing.cancel()
	# Keep the last saved overworld anchor and offset as the return point.
	battle_hold = 0
	opponent = ""
	chop_target = null
	interaction = null
	if outlines:
		outlines.refresh({})
	for chunk in chunks.values():
		chunk.queue_free()
	chunks.clear()
	_cancel_stream()
	$Mist.hide()


func _enter_house(site: String, role: String, count: int) -> void:
	_leave_overworld()
	room = Interior.new()
	add_child(room)
	room.build(site,role,paint,count)
	curtain.arrive()
	player.stop_action()
	player.position = Interior.START
	player.direction = Vector3.FORWARD
	player.model.rotation.y = PI
	player.wait_for_release = true
	camera.set_indoor(true)
	hud.biome = People.profile(site,"mira").first + "'s shop" if role=="home0" else People.profile(site,role).first + ("'s smithy" if role=="home1" else "'s house")
	hud.remaining = 0.0
	hud.prompt = ""
	prompt_interval = 0
	sound.score("vale")
	_status()


func enter_arena(boss: Dictionary) -> void:
	_leave_overworld()
	arena = Arena.new()
	add_child(arena)
	arena.build(boss,paint)
	_summon_fallen(arena,Vector2i.ZERO,boss.id)
	sound.score("boss", int(boss.tier))
	player.stop_action()
	player.position = Arena.START
	camera.snap_to_target()
	interaction = null
	hud.prompt = ""
	hud.biome = boss.arena
	hud.notify("Evade red rings    •    Strike on mint")
	prompt_interval = 0
	_status()


func _fallen() -> void:
	if respawn:
		return
	fishing.cancel()
	respawn = true
	var key := Vector2i.ZERO if arena else _key(player.position,origin)
	var local := player.position if arena else player.position-_local(key*SIZE)
	var earned := journey.echoes.record(journey,key,local,arena.definition.id if arena else "")
	curtain.death(earned,journey.echoes.balance)
	sound.score("vale")
	player.stop_action()
	player.create_tween().tween_method(player.model.collapse,0.0,1.0,.53)
	chop_target = null
	_status()
	hud.remaining = 0
	hud.discovery_time = 0
	hud.prompt = ""
	journey.restart_life()
	journey.anchor = _key(Vector3.ZERO, spawn) * SIZE
	journey.offset = Vector2(spawn.x - journey.anchor.x, journey.anchor.y - spawn.y)
	# Replace both recovery snapshots before the fade, except in a temporary test.
	if journey.save():
		journey.save()
	await get_tree().create_timer(3.05).timeout
	while busy:
		await get_tree().process_frame
	respawn = false
	_enter(journey)
