## Live integration test. Only run against the disposable backend demo.
extends SceneTree

const Discovery := preload("res://scripts/quadrant_discovery.gd")
const DEMO := "http://127.0.0.1:43128"
# Keep the normal courtyard and movement scale. Spawn six metres west of the edge.
const ORIGIN := Vector2i(794, 400)
const EAST_STRIP := [Vector2i(2, -1), Vector2i(2, 0), Vector2i(2, 1)]

var api: Node
var player: CharacterBody3D
var recipes := {}
var world_id := ""
var requests := 0


func _initialize() -> void:
	_run.call_deferred()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)


func _coordinate() -> Vector2i:
	return Discovery.coordinate(player.global_position, ORIGIN)


func _discover() -> bool:
	var center := _coordinate()
	var points := Discovery.missing(center, recipes)
	print("Entered ", center, " at east ", ORIGIN.x + player.position.x, " m. Missing ", points)
	if points.is_empty():
		return true
	if (requests == 0 and points.size() != 9) or (requests == 1 and points != EAST_STRIP) or requests > 1:
		push_error("Unexpected acquisition request")
		return false
	requests += 1
	var result: Dictionary = await api.acquire_quadrants(points)
	if not result.ok:
		push_error(str(result.error))
		return false
	var data: Dictionary = result.data
	if data.get("schemaVersion") != 1 or data.get("recipes", []).size() != points.size():
		return false
	if requests == 1:
		world_id = data.worldId
	if world_id.is_empty() or data.worldId != world_id:
		return false
	for i in points.size():
		var recipe: Dictionary = data.recipes[i]
		var point := points[i]
		if recipe.worldId != world_id or recipe.coordinate.x != point.x or recipe.coordinate.y != point.y:
			return false
		if recipe.dimensions.width != Discovery.METRES or recipe.dimensions.height != Discovery.METRES:
			return false
		recipes[point] = recipe
	return true


func _walk(horizontal: String, vertical: String) -> bool:
	var start := _coordinate()
	Input.action_press(horizontal)
	Input.action_press(vertical)
	for frame in 240:
		await physics_frame
		if _coordinate() != start:
			break
	Input.action_release(horizontal)
	Input.action_release(vertical)
	if _coordinate() == start:
		push_error("The player did not cross the sector boundary")
		return false
	return await _discover()


func _run() -> void:
	api = root.get_node("WorldApi")
	if api.get_base_url() != DEMO:
		return _fail("Start the temporary demo and explicitly set WWT_API_BASE_URL to " + DEMO)
	var before: Dictionary = await api.get_world_stats()
	if not before.ok:
		return _fail(str(before.error))
	if before.data.recipes != 0:
		return _fail("This test requires a fresh empty demo. No coordinates requested.")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	player = current_scene.get_node("Player")
	if _coordinate() != Vector2i.ZERO or not await _discover():
		return _fail("Starting acquisition failed")
	var initial: Dictionary = await api.get_world_stats()
	if not initial.ok or initial.data.recipes != 9:
		return _fail("Expected exactly nine starting recipes")
	print("Backend after spawn: ", initial.data.recipes, " recipes")
	if not await _walk("move_right", "move_down") or _coordinate() != Vector2i.RIGHT:
		return _fail("Eastward discovery failed")
	var east: Dictionary = await api.get_world_stats()
	if not east.ok or east.data.recipes != 12 or east.data.areaKm2 != 7.68:
		return _fail("Expected twelve recipes covering 7.68 km²")
	print("Backend after crossing: ", east.data.recipes, " recipes, ", east.data.areaKm2, " km²")
	if not await _walk("move_left", "move_up") or _coordinate() != Vector2i.ZERO:
		return _fail("Return trip failed")
	var after: Dictionary = await api.get_world_stats()
	if requests != 2 or recipes.size() != 12 or not after.ok or after.data != east.data:
		return _fail("Backtracking should reuse the acquired recipes without generating more")
	for point in recipes:
		var stored: Dictionary = await api.get_quadrant(point)
		if not stored.ok or stored.data != recipes[point]:
			return _fail("Stored recipe changed at " + str(point))
	var result: Dictionary = await api.get_world_diagnostics(Vector2i.ZERO, 2)
	if not result.ok:
		return _fail(str(result.error))
	var report: Dictionary = result.data
	if report.worldId != world_id or report.status != "passed" or report.generated != 12 \
			or report.edges != 17 or report.corners != 12 or report.samples != 301:
		return _fail("Unexpected seam report: " + str(report))
	print("PASS: two POSTs, twelve unchanged recipes, ", report.samples, " seam samples")
	quit(0)
