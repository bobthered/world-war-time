extends SceneTree
## Render fixed-time motion samples from the real player and equipment rig.
const Journey := preload("res://scripts/journey.gd")
const CELL := Vector2i(308,242)
const LABELS := ["Walk","Sprint","Slide","Slash","Thrust","Spin","Guard","Roll","Fall"]
const FRAMES := 90
const FPS := 30.0
var actors := []
var port := SubViewport.new()


func _initialize() -> void:
	render.call_deferred()


func render() -> void:
	port.size = CELL*Vector2i(3,3)
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("18343f")
	port.add_child(env)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var ppm := 68.0
	camera.size = port.size.y/ppm
	port.add_child(camera)
	camera.look_at_from_position(Vector3.ONE*20,Vector3.ZERO)
	var stage = load("res://scenes/stage.tscn").instantiate()
	for i in LABELS.size():
		var actor = stage.get_node("Player").duplicate()
		actor.process_mode = Node.PROCESS_MODE_DISABLED
		port.add_child(actor)
		actors.append(actor)
		var data := Journey.new()
		data.yaw = PI*[.69,.69,.69,.37,.69,.61,.27,.69,.44][i]
		if i>0:
			data.inventory = Journey.Inventory.new(true)
			data.inventory.exchange({}, {}, {"kind":"Shield","defense":4})
			data.inventory.equip_hand(data.inventory.pack.find_custom(func(item): return item is Dictionary and item.kind=="Shield"))
			data.armored = true
			for slot in data.ARMOR:
				data.changes["armor/"+slot[0]] = true
		actor.equip(data)
		# The battle effect spans the full hit radius, outside the pose cell.
		actor.trail.visible = false
		var corner := Vector2i(i%3,i/3)*CELL
		var center := Vector2(corner)+Vector2(154,105)
		actor.position = camera.basis*Vector3((center.x-port.size.x*.5)/ppm,
			(port.size.y*.5-center.y)/ppm,0)-Vector3.UP*1.015
		actor.model.add_ground_shadow(actor.position.y)
		var label := Label.new()
		label.text = LABELS[i]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color",Color("cce7e7"))
		label.position = Vector2(corner)+Vector2(0,205)
		label.size.x = CELL.x
		port.add_child(label)
	stage.free()
	for frame in FRAMES:
		for i in actors.size():
			sample(actors[i],i,frame/FPS)
		await RenderingServer.frame_post_draw
		var result := port.get_texture().get_image().save_png("res://.godot/action-%03d.png"%frame)
		if result != OK:
			quit(1)
			return
	port.queue_free()
	await process_frame
	quit()


func sample(actor, index: int, time: float) -> void:
	var t := fposmod(time,1.0)
	actor.sprinting = index==1
	actor.stride = actor.advance_stride(0,time,actor.sprinting)
	actor.idle = time
	actor.move_blend = smoothstep(0,.1,time)*(1-smoothstep(2.89,3.0,time)) if index<2 else 0
	if index in [2,7]:
		actor.sliding = index==2
		actor.roll_time = maxf(0.0,actor.ROLL_DURATION-t)
	if index in [3,4,5]:
		actor.combo = index-2
		actor.swing_weapon = 0
		actor.swing_length = actor.swing_duration(actor.journey.inventory.held())*[1.0,.9,1.55][index-3]
		actor.swing_time = maxf(0,actor.swing_length-t)
		if index!=5:
			actor.follow_time = clampf(actor.swing_length+actor.FOLLOW_THROUGH-t,0,actor.FOLLOW_THROUGH)
		actor.attack_reach = actor.reach_for(actor.combo)
	if index==6:
		actor.guard_blend = clampf(minf(t-.14,.79-t)*11,0,1)
	actor._pose(0,index<2)
	if index==8 and t>.15:
		actor.model.collapse(minf(1,(t-.15)/.53))
