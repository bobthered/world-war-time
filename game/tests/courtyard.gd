## Run with --fixed-fps 60 or --fixed-fps 30 after importing the project.
extends SceneTree

const Knight := preload("res://scripts/knight.gd")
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
	var pixels: SubViewport = current_scene.pixels
	var camera := pixels.get_camera_3d()
	var image: TextureRect = current_scene.get_node("WorldImage")
	check(pixels.find_world_3d() == player.get_world_3d() and not root.get_camera_3d(),
		"Only the pixel viewport should render the player's world")
	check(pixels.size == Vector2i(640,480) and image.texture == pixels.get_texture() and
		image.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and
		image.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Pixel world must sit below clickable UI")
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
	check(is_equal_approx(pixels_per_metre, 21.0), "Unexpected orthographic zoom")
	var head := player.get_node("Traveler/Head") as MeshInstance3D
	# The head leans towards the camera. Measure actual geometry instead of
	# the empty front corner of the rotated bounding box.
	var height := 0.0
	for vertex in head.mesh.get_faces():
		height = maxf(height,(head.transform*vertex).y)
	check(height > 2.0 and height < 2.55 and head.get_aabb().size.x>0.94 and head.get_aabb().size.x<1.10, "Compact hero lost its silhouette")
	var tree := current_scene.find_child("Maple", true, false) as MeshInstance3D
	check(tree != null and tree.get_aabb().size.y > 2.3 * height and tree.get_aabb().size.y < 3.0 * height,
			"Maple size should frame the road without covering the village")
	check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		and root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND,
		"Window must fill the display without stretching proportions")
	check(pixels.msaa_3d == Viewport.MSAA_DISABLED and not pixels.use_taa
		and pixels.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED, "Antialiasing enabled")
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
		check((point-last).length() < 5.0,"Unexpected camera jump")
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
	# Stop before the wall at z = -9. A longer 30 FPS run now slides along it.
	for frame in 58:
		await process_frame
		var point := camera.unproject_position(marker)
		var step := point-last
		check(step.distance_to(step.round()) < 0.001 and step.length() < 6.0, "Horizontal camera jumped")
		var motion := camera.unproject_position(player.position) - camera.unproject_position(Vector3.ZERO)
		check(absf(motion.y) < 0.001, "Right input drifted vertically")
		last = point
		lead = maxf(lead, absf(camera.unproject_position(player.position).x - 320.0))
	Input.action_release("move_right")
	check(player.position.length() > 4.5, "Walk speed did not increase")
	check(last.x < start.x - 3.0 * pixels_per_metre, "Right input did not travel three metres")
	check(lead < 24, "Player drifted too far from the camera")
	var follow := preload("res://scripts/pixel_camera.gd")
	for extent in [480,640,854,1040]:
		for sign_axis in [-1,1]:
			var previous := 0
			for gap in [1,3,16,48,96,270,800]:
				var step := follow._advance(sign_axis*gap,extent,0.13)
				check(signi(step)==sign_axis and absi(step)<=gap and absi(step)>=previous,"Invalid camera acceleration")
				check(gap-absi(step)<=extent*0.12,"Camera lost the traveler")
				previous = absi(step)
			check(follow._advance(sign_axis*3,extent,0.13)==sign_axis and previous>1,"Missing pixel catch-up")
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
	# Simulate a long rendering stall on clear ground. The old screen-space
	# movement cutoff stopped both sprint and roll at this distance.
	player.position = Vector3.ZERO
	var data := preload("res://scripts/journey.gd").new()
	player.equip(data)
	check_equipment(player.model,data)
	player.stop_action()
	camera.set_process(false)
	camera.snap_to_target()
	camera._pixel.x += 230
	camera._place_camera()
	Input.action_press("sprint")
	Input.action_press("move_left")
	for frame in 8:
		await physics_frame
	Input.action_release("sprint")
	check(player.velocity.length()>8 and player.position.length()>0.7,"Camera lag stopped sprint")
	Input.action_press("roll")
	for frame in 4:
		await physics_frame
	Input.action_release("roll")
	Input.action_release("move_left")
	check(player.velocity.length()>18 and player.position.length()>1.6,"Camera lag stopped roll")
	camera.set_process(true)
	for frame in 3:
		await process_frame
	check(absf(camera.unproject_position(player.position).x-320)<79,"Camera did not recover after a stall")
	quit(1 if failed else 0)


func check_equipment(rig: Knight, data) -> void:
	check(not rig.sword.visible and not rig.axe.visible and not rig.get_node("Shield").visible,
			"Unexpected starter equipment")
	check(data.weapon == -1 and data.inventory.pack.count(null)==64 and data.defense()==0,"Starter gear leaked")
	for slot in rig.clothes:
		for mesh in slot:
			check(mesh.visible, "Plain clothing missing")
	for foot in rig.feet:
		check(absf(foot.global_position.y-Knight.ANKLE)<.005,"Standing foot is off the floor")
	rig.pose(.8,0,true,true,0,1,false)
	check(rig.axe.visible and not rig.sword.visible, "Axe switch")
	rig.pose(0,0,false,false,1,-1,true)
	check(not rig.axe.visible and not rig.sword.visible and rig.get_node("Shield").visible,
			"Unarmed guard")
	for worn in data.ARMOR.size():
		data.armored = worn == 1
		data.changes["armor/"+data.ARMOR[worn][0]] = true
		rig.armor(data)
		rig.pose(.6,0,true,false,0,-1,false)
		for i in rig.gear.size():
			for mesh in rig.gear[i]:
				check(mesh.visible == (i==worn), "Unrelated gear changed")
			for mesh in rig.clothes[i]:
				check(mesh.visible == (i!=worn), "Unrelated clothing changed")
		check(rig.sword_arm.upper.visible and rig.sword_arm.lower.visible and
				rig.legs[0].lower.visible and rig.feet[0].visible, "Animating hidden clothing")
		data.changes.clear()
	for slot in data.ARMOR:
		data.changes["armor/"+slot[0]] = true
	data.armored = true
	rig.armor(data)
	for slot in rig.gear:
		for mesh in slot:
			check(mesh.visible, "Missing fitted armor")
	for slot in rig.clothes:
		for mesh in slot:
			check(not mesh.visible, "Duplicate body under armor")
	rig.pose(0,0,false,false,0,0,true)
	check(rig.sword.visible, "Missing sword")
	for step in [1,2,3]:
		for frame in 21:
			var t := frame/20.0
			rig.pose(0,0,false,false,0,0,true)
			rig.attack(step,t,preload("res://scripts/player.gd").blade_angle(step,t),false,false)
			var hand: Vector3 = rig.sword_arm.lower.transform * (Vector3.DOWN*Knight.FOREARM)
			check(hand.distance_to(rig.grip.position)<.001,"Grip detached during combo")
			if step==2 and frame==10:
				check(rig.grip.basis.y.dot(Vector3.BACK)>.99,"Thrust pointed away from target")
	for slide in [true,false]:
		for frame in 31:
			rig.rotation = Vector3(0,PI*.7,0)
			rig.pose(0,0,false,false,0,0,true)
			rig.evade(frame/30.0,slide)
			var head: Vector3 = rig.transform*(rig.get_node("Head").transform*Knight.FACE)
			check(rig.grip.visible and rig.get_node("Shield").visible,"Lost equipment during dodge")
			check(head.y>.55,"Helmet clipped through the ground")
			if frame==15:
				if slide:
					check(rig.base.origin.y<.23 and rig.feet[1].position.z>.48,"Missing feet-first slide")
				else:
					check(rig.basis.y.y<-.99,"Roll never turned over")
	rig.rotation = Vector3.ZERO
	rig.pose(0,0,false,false,0,0,true)
	rig.collapse(1.0)
	check(rig.get_node("Head").basis.y.y<.1 and rig.grip.position.y<.32,"Fall never settled")
	rig.pose(0,0,false,false,0,-1,false)
	data.changes.clear()
	data.armored = false
	rig.armor(data)
	for slot in rig.gear:
		for mesh in slot:
			check(not mesh.visible, "Armor remained after reset")
