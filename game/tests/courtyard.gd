## Run with --fixed-fps 60 or --fixed-fps 30 after importing the project.
extends SceneTree

const Discovery := preload("res://scripts/quadrant_discovery.gd")

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok and not failed:
		push_error(detail)
		failed = true


func _run() -> void:
	check(Discovery.coordinate(Vector3(-0.1, 0, 0.1), Vector2i.ZERO) == Vector2i(-1, -1),
		"Southwest coordinates must round down")
	check(Discovery.coordinate(Vector3(-800, 0, -800), Vector2i.ZERO) == Vector2i(-1, 1),
		"Incorrect quadrant at a signed boundary")
	check(Discovery.missing(Vector2i(1000000, -1000000), {}).size() == 4,
		"Out-of-range neighbors must be excluded")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await scene_changed
	var player := current_scene.get_node("Player") as CharacterBody3D
	var camera := root.get_camera_3d()
	check(camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "Perspective projection")
	var origin := camera.unproject_position(Vector3.ZERO)
	var east := camera.unproject_position(Vector3.RIGHT) - origin
	var south := camera.unproject_position(Vector3.BACK) - origin
	var up := camera.unproject_position(Vector3.UP) - origin
	check(absf(east.length() - up.length()) < 0.001 and
		absf(south.length() - up.length()) < 0.001 and east.y > 0 and south.y > 0,
		"Isometric projection must foreshorten all three axes equally")
	check(root.get_visible_rect().size == Vector2(640, 480), "Wrong viewport size")
	var pixels_per_metre := camera.unproject_position(camera.global_basis.x).distance_to(origin)
	check(is_equal_approx(pixels_per_metre, 12.0), "Unexpected orthographic zoom")
	var traveler := player.get_node("Traveler/TravelerBody") as MeshInstance3D
	var height := traveler.to_global(traveler.get_aabb().end).y - player.global_position.y
	check(height > 1.8 and height < 1.9, "Traveler should be human scale")
	var tree := current_scene.find_child("Maple", true, false) as MeshInstance3D
	check(tree != null and tree.global_basis.y.length() * tree.get_aabb().size.y > 5.0 * height,
			"Maples should tower above the traveler")
	check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT
		and root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER
		and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP,
		"Window must scale the entire viewport by an integer")
	check(root.msaa_3d == Viewport.MSAA_DISABLED and not root.use_taa
		and root.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED, "Antialiasing enabled")
	var marker := Vector3(2.13, 0.57, -3.5)
	var start := camera.unproject_position(marker)
	var last := start
	Input.action_press("move_left")
	Input.action_press("move_up")
	for frame in 65:
		await process_frame
		var point := camera.unproject_position(marker)
		var shift := point - start
		check(shift.distance_to(shift.round()) < 0.001, "Fractional shift: %s" % shift)
		check(absf(point.x - last.x) <= 1.001 and absf(point.y - last.y) <= 1.001,
			"Camera moved over one pixel: %s" % (point - last))
		last = point
	check(last.x > start.x + 10 and last.y > start.y + 10, "Diagonal camera did not track")
	Input.action_release("move_up")
	Input.action_release("move_left")

	var key := InputEventKey.new()
	key.keycode = KEY_F2
	key.pressed = true
	root.push_input(key)
	var stopped := player.position
	Input.action_press("move_right")
	for frame in 4:
		await process_frame
	check(current_scene.get_node("Interface/Backdrop").visible and player.position == stopped,
			"API panel did not suspend movement")
	key.pressed = false
	root.push_input(key)
	key.pressed = true
	root.push_input(key)
	# Reposition for a straight run and let the camera finish catching up.
	Input.action_release("move_right")
	player.position = Vector3.ZERO
	for frame in 90:
		await process_frame
	last = camera.unproject_position(marker)
	Input.action_press("move_right")
	var lead := 0.0
	# End the straight-line check before the faster walk reaches the north wall at 30 FPS.
	for frame in 65:
		await process_frame
		var point := camera.unproject_position(marker)
		check(absf(point.x - last.x) <= 1.001, "Horizontal camera jumped")
		var motion := camera.unproject_position(player.position) - camera.unproject_position(Vector3.ZERO)
		check(absf(motion.y) < 0.001, "Right input drifted vertically")
		last = point
		lead = maxf(lead, absf(camera.unproject_position(player.position).x - 320.0))
	Input.action_release("move_right")
	check(player.position.length() > 4.5, "Walk speed did not increase")
	check(last.x < start.x - 3.0 * pixels_per_metre, "Right input did not travel three metres")
	check(lead < 100, "Player drifted too far from the camera")
	# Screen down-right follows the world's positive X path to the east wall.
	player.position = Vector3.ZERO
	for frame in 100:
		await process_frame
	Input.action_press("move_right")
	Input.action_press("move_down")
	for frame in 820:
		await process_frame
	Input.action_release("move_down")
	Input.action_release("move_right")
	check(absf(player.position.x - 31.08) < 0.05 and absf(player.position.z) < 0.01,
			"Missed perimeter wall or hit an obstacle on the road")
	print("Player at wall: ", player.position, ", maximum horizontal lead in pixels: ", lead)
	quit(1 if failed else 0)
