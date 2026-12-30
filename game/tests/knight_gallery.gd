extends SceneTree
## Render the live player at the stage's isometric angle, at inspection scale.
const Journey := preload("res://scripts/journey.gd")
const CELL := Vector2i(464,480)
const HEADINGS := ["Front","Front left","Left","Back left","Back","Back right","Right","Front right"]


func _initialize() -> void:
	render.call_deferred()


func render() -> void:
	var patterns := "--patterns" in OS.get_cmdline_user_args()
	var armored := patterns or "--armored" in OS.get_cmdline_user_args()
	var name := "armor-patterns" if patterns else ("knight" if armored else "traveler")
	var port := SubViewport.new()
	port.size = CELL*Vector2i(4,2)
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("16313c")
	port.add_child(env)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var ppm := 140.0
	camera.size = port.size.y/ppm
	port.add_child(camera)
	camera.look_at_from_position(Vector3.ONE*20,Vector3.ZERO)
	var stage = load("res://scenes/stage.tscn").instantiate()
	for i in 8:
		var actor = stage.get_node("Player").duplicate()
		actor.process_mode = Node.PROCESS_MODE_DISABLED
		port.add_child(actor)
		var data := Journey.new()
		data.yaw = PI/4 - i*PI/4
		if armored:
			data.inventory = Journey.Inventory.new(true)
			data.inventory.exchange({}, {}, {"kind":"Shield","defense":4})
			data.inventory.equip_hand(data.inventory.pack.find_custom(func(item): return item is Dictionary and item.kind=="Shield"))
			data.armored = true
			for slot in data.ARMOR:
				data.changes["armor/"+slot[0]] = true
		if patterns:
			for slot in 5:
				var id := Journey.Patterns.FIRST+slot*64+i*8+i
				data.discover(id,false)
				data.inventory.exchange({},Journey.Patterns.cost(id))
				data.tailor(slot,id,true)
		actor.equip(data)
		var corner := Vector2i(i%4,i/4)*CELL
		var center := Vector2(corner)+Vector2(232,198)
		if armored:
			center.x += [0,54,40,0,0,-54,-40,0][i]
		actor.position = camera.basis*Vector3((center.x-port.size.x*.5)/ppm,
			(port.size.y*.5-center.y)/ppm,0)-Vector3.UP*1.015
		actor.model.add_ground_shadow(actor.position.y)
		var label := Label.new()
		label.text = HEADINGS[i]
		label.add_theme_color_override("font_color",Color("e4ece6"))
		label.add_theme_font_size_override("font_size",21)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(corner)+Vector2(0,426)
		label.size.x = CELL.x
		port.add_child(label)
	stage.free()
	for j in 4:
		await RenderingServer.frame_post_draw
	var sheet := port.get_texture().get_image()
	var result := sheet.save_png("res://docs/%s.png"%name)
	for i in 8:
		var frame := sheet.get_region(Rect2i(Vector2i(i%4,i/4)*CELL,CELL))
		frame.save_png("res://.godot/%s-%d.png"%[name,i])
	port.queue_free()
	await process_frame
	quit(result)
