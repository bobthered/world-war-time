extends RefCounted
## Plan discovery in API metres. Godot's -Z points north and +X points east.
const METRES := 800
const LIMIT := 1000000


static func coordinate(position: Vector3, origin: Vector2i) -> Vector2i:
	return Vector2i(
		floori((origin.x + position.x) / METRES),
		floori((origin.y - position.z) / METRES)
	)


static func missing(center: Vector2i, acquired: Dictionary) -> Array[Vector2i]:
	var points: Array[Vector2i] = []
	for y in range(center.y - 1, center.y + 2):
		for x in range(center.x - 1, center.x + 2):
			var point := Vector2i(x, y)
			if absi(x) <= LIMIT and absi(y) <= LIMIT and not acquired.has(point):
				points.append(point)
	return points
