extends RefCounted
## Only the current life links lanterns. Recipe acquisition never unlocks one.
const Discovery := preload("res://scripts/quadrant_discovery.gd")
const People := preload("res://scripts/people.gd")
const RANGE := 4.2
const CENTER := Vector2i(400,400)
const LANDING := Vector2i(400,398)
const KEY := "waypoints"


static func key(area: Vector2i) -> String:
	return "%d,%d" % [area.x,area.y]


static func location(area: Vector2i, recipe := {}) -> Vector2i:
	return area*Discovery.METRES+CENTER+Vector2i(Discovery.hub(recipe))


static func nearby(world) -> bool:
	if not world.started or world.room or world.arena or world.respawn or not world.cache.ready_at(world.sector):
		return false
	# The address has no elevation. Measure along the ground, including on high hills.
	var delta: Vector3 = world.player.position-world._local(location(world.sector,world.cache.recipes[world.sector]))
	return Vector2(delta.x,delta.z).length()<=RANGE


static func discover(world) -> bool:
	if not nearby(world):
		return false
	var data = world.journey
	var area: Vector2i = world.sector
	var name := key(area)
	if not data.chart.revealed(location(area,world.cache.recipes[area])) or data.changes.get(KEY,{}).has(name):
		return false
	var recipe: Dictionary = world.cache.recipes[area]
	var town: bool = world.chunks[world._key(world.player.position,world.origin)].town
	if not data.changes.has(KEY):
		data.changes[KEY] = {}
	var hub := Discovery.hub(recipe)
	data.changes[KEY][name] = {"town":town,"danger":int(recipe.difficulty.level),"dx":int(hub.x),"dy":int(hub.y)}
	return true


static func known(data, area: Vector2i) -> bool:
	var entry: Dictionary = data.changes.get(KEY,{}).get(key(area),{})
	return not entry.is_empty() and data.chart.revealed(location(area)+Vector2i(entry.get("dx",0),entry.get("dy",0)))


static func valid(links: Variant) -> bool:
	if not links is Dictionary:
		return false
	for name in links:
		if not name is String:
			return false
		var coords := String(name).split(",")
		if coords.size()!=2 or not coords[0].is_valid_int() or not coords[1].is_valid_int():
			return false
		var area := Vector2i(coords[0].to_int(),coords[1].to_int())
		if key(area)!=name or absi(area.x)>Discovery.LIMIT or absi(area.y)>Discovery.LIMIT:
			return false
		var entry: Variant = links[name]
		if not entry is Dictionary or not entry.get("town") is bool:
			return false
		for axis in ["dx","dy"]:
			var d: Variant = entry.get(axis,0)
			if not (d is int or d is float) or absf(d)>96 or d!=int(d) or int(d)%16!=0:
				return false
		var level: Variant = entry.get("danger")
		if not (level is int or level is float) or level<0 or level>Discovery.MAX_DANGER or level!=int(level):
			return false
	return true


static func town_hint(world) -> String:
	var recipes: Dictionary = world.cache.recipes
	for d in [Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT]:
		var area: Vector2i = world.sector+d
		if not recipes.has(area) or not recipes[area].get("npcs",[]).has("mira") or known(world.journey,area):
			continue
		if world.Chunk.Passes.sealed(world.sector,area,recipes):
			continue
		var direction: String = {Vector2i.DOWN:"north",Vector2i.RIGHT:"east",Vector2i.UP:"south",Vector2i.LEFT:"west"}[d]
		return "Town to the %s   /   %s   /   Lv %d" % [direction,People.town(area),Discovery.required_level(recipes[area])]
	return ""


static func destinations(data, origin: Vector2i) -> Array:
	var list := []
	var links: Dictionary = data.changes.get(KEY,{})
	for name: String in links:
		var coords := name.split(",")
		var area := Vector2i(coords[0].to_int(),coords[1].to_int())
		if area==origin or not known(data,area):
			continue
		var shrine := People.town(area) if links[name].town else "Wild shrine"
		list.append({"area":area,"label":Discovery.Names.at(area),"shrine":shrine,"danger":int(links[name].danger),"fare":fare(origin,area)})
	list.sort_custom(func(a,b): return a.fare<b.fare if a.fare!=b.fare else a.area<b.area)
	return list


static func fare(a: Vector2i, b: Vector2i) -> int:
	return 3+2*ceili(Vector2(b-a).length())


static func blocked(world) -> String:
	if not nearby(world):
		return "Stand beside a linked shrine to depart."
	if world.busy or world.save_blocked:
		return "Finish loading or saving before traveling."
	if world.battle_hold>0 or world.player.swing_time>0 or world.player.roll_time>0:
		return "Finish combat before traveling."
	for enemy in world.get_tree().get_nodes_in_group("enemies"):
		if world.is_ancestor_of(enemy) and enemy.alerted and not enemy.is_queued_for_deletion():
			return "Finish combat before traveling."
	return ""


static func travel(world, area: Vector2i) -> String:
	var reason := blocked(world)
	if reason:
		return reason
	var data = world.journey
	var start: Vector2i = world.sector
	if area==start or not known(data,start) or not known(data,area):
		return "Choose another linked shrine."
	var cost := fare(start,area)
	if data.bag.Coins<cost:
		return "Need %d more coins." % (cost-data.bag.Coins)
	# Stage the destination without evicting the current sector on failure.
	var cache = world.cache
	var preview := preload("res://scripts/world_cache.gd").new(cache.api,cache.root.get_base_dir())
	# An archived save may still travel between its own cached shrines.
	preview.world_id = cache.world_id
	preview.content = cache.content.duplicate()
	preview.load_local(area)
	for point in Discovery.missing(area,{}):
		if not preview.ready_at(point):
			return "Missing terrain. Revisit this shrine online first."
	var required := Discovery.required_level(preview.recipes[area])
	if data.level<required:
		return "Time Veil  •  Reach Lv %d to travel here." % required
	# Save the debit and arrival in the same snapshot. No overworld walk
	# occurs along this route, so neither the map nor any trials advance.
	var old_pack: Array = data.inventory.pack
	var anchor: Vector2i = data.anchor
	var offset: Vector2 = data.offset
	if not data.pay({"Coins":cost}):
		return "Not enough coins."
	var arrival := location(area,preview.recipes[area])+LANDING-CENTER
	data.anchor = world._key(Vector3.ZERO,arrival)*world.SIZE
	data.offset = Vector2(arrival.x-data.anchor.x,data.anchor.y-arrival.y)
	if not data.save():
		data.inventory.pack = old_pack
		data.anchor = anchor
		data.offset = offset
		return data.fault
	cache.recipes = preview.recipes
	cache.required = preview.required
	cache.content = preview.content
	world._enter(data)
	return ""
