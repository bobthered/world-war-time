## Run with --fixed-fps 60 or --fixed-fps 30 after importing the project.
extends SceneTree

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok and not failed:
		push_error(detail)
		failed = true


func _run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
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
	for frame in 55:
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
	for frame in 78:
		await process_frame
		var point := camera.unproject_position(marker)
		check(absf(point.x - last.x) <= 1.001, "Horizontal camera jumped")
		var motion := camera.unproject_position(player.position) - camera.unproject_position(Vector3.ZERO)
		check(absf(motion.y) < 0.001, "Right input drifted vertically")
		last = point
		lead = maxf(lead, absf(camera.unproject_position(player.position).x - 320.0))
	Input.action_release("move_right")
	check(last.x < start.x - 50, "Right input did not move right on screen")
	check(lead < 100, "Player drifted too far from the camera")
	# Screen down-right follows the world's positive X path to the east wall.
	player.position = Vector3.ZERO
	for frame in 100:
		await process_frame
	Input.action_press("move_right")
	Input.action_press("move_down")
	for frame in 410:
		await process_frame
	Input.action_release("move_down")
	Input.action_release("move_right")
	check(player.position.x > 14.8 and player.position.x < 15.1, "Missed perimeter wall")
	print("Player at wall: ", player.position, ", maximum horizontal lead in pixels: ", lead)
	quit(1 if failed else 0)
