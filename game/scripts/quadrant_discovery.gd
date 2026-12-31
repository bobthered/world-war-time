extends RefCounted
## Plan discovery in API metres. Godot's -Z points north and +X points east.
const Names := preload("res://scripts/sector_names.gd")
const METRES := 800
const LIMIT := 1000000
const MAX_LEVEL := 1_000_000
const MAX_DANGER := 1_500_000


static func hub(recipe: Dictionary) -> Vector2:
	if recipe.get("traversal",{}).get("policy") != "mountain-passes-v3":
		return Vector2.ZERO
	var item: Dictionary = recipe.placements[0]
	return Vector2(item.x-400,item.y-400)


static func coordinate(position: Vector3, origin: Vector2i) -> Vector2i:
	return Vector2i(
		floori((origin.x + position.x) / METRES),
		floori((origin.y - position.z) / METRES)
	)


# The immutable 800 m address grid owns storage. Each address also has a
# jittered Voronoi site. Local differences retain metre precision at the limit.
static func site(point: Vector2i) -> Vector2i:
	var n := posmod(point.x * 73856093 + point.y * 19349663 + 137, 2147483647)
	n = (n ^ (n >> 13)) * 48271 % 2147483647
	return Vector2i(264 + n % 273, 264 + (n / 273) % 273)


static func region(position: Vector3, origin: Vector2i) -> Vector2i:
	var block := coordinate(position, origin)
	var p := Vector2(origin - block * METRES) + Vector2(position.x, -position.z)
	var closest := block
	var best := INF
	# Even at a corner our own seed is at most 758 m away. Sites beyond
	# these nine addresses are at least 1064 m away.
	for y in range(-1,2):
		for x in range(-1,2):
			var offset := Vector2i(x,y)
			var other := block + offset
			if absi(other.x) > LIMIT or absi(other.y) > LIMIT:
				continue
			var d := p.distance_squared_to(Vector2(site(other) + offset * METRES))
			if d < best:
				best = d
				closest = other
	return closest


static func polygon(point: Vector2i) -> PackedVector2Array:
	# Clip by the same perpendicular bisectors as region(). Include the
	# second ring since a cell may reach past the edge of its storage tile.
	var shape := PackedVector2Array([Vector2(-800,-800),Vector2(1600,-800),Vector2(1600,1600),Vector2(-800,1600)])
	var center := Vector2(site(point))
	for y in range(-2,3):
		for x in range(-2,3):
			var offset := Vector2i(x,y)
			var other := point + offset
			if other == point or absi(other.x) > LIMIT or absi(other.y) > LIMIT:
				continue
			var normal := Vector2(site(other)+offset*METRES) - center
			var mid := center + normal * 0.5
			var clipped := PackedVector2Array()
			var prev := shape[-1]
			for curr in shape:
				var a := (prev-mid).dot(normal)
				var b := (curr-mid).dot(normal)
				if (a > 0) != (b > 0):
					clipped.append(prev.lerp(curr,a/(a-b)))
				if b <= 0:
					clipped.append(curr)
				prev = curr
			shape = clipped
	return shape


# Time Veils check the fixed danger of the territory being entered. Above
# the level cap, combat still scales but a capped traveler can cross.
static func required_level(recipe: Dictionary) -> int:
	return clampi(int(recipe.get("difficulty",{}).get("level",1)),1,MAX_LEVEL)


static func missing(center: Vector2i, acquired: Dictionary) -> Array[Vector2i]:
	var points: Array[Vector2i] = []
	for y in range(center.y - 1, center.y + 2):
		for x in range(center.x - 1, center.x + 2):
			var point := Vector2i(x, y)
			if absi(x) <= LIMIT and absi(y) <= LIMIT and not acquired.has(point):
				points.append(point)
	return points
