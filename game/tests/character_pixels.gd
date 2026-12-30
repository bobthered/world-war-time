extends SceneTree
## Run with a graphical driver. Measure both bars after the actual world pass.
const Journey := preload("res://scripts/journey.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var stage = load("res://scenes/stage.tscn").instantiate()
	var actor = stage.get_node("Player").duplicate()
	stage.free()
	var port := SubViewport.new()
	port.size = Vector2i(640,480)
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	port.add_child(camera)
	camera.look_at_from_position(Vector3.ONE*15,Vector3.ZERO)
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	port.add_child(actor)
	var light := ShaderMaterial.new()
	light.shader = preload("res://assets/daylight.gdshader")
	light.set_shader_parameter("hour",12.)
	var filter := ColorRect.new()
	filter.size = port.size
	filter.material = light
	port.add_child(filter)
	var mask := preload("res://scripts/outlines.gd").new()
	port.add_child(mask)
	mask.initialize(light)
	mask.refresh({actor.model:false},actor.model)
	var data := Journey.new()
	var errors := 0
	var samples := 0
	var hud := load("res://scripts/field_hud.gd")
	var north: Vector2 = hud.screen_heading(camera.basis.inverse(),Vector3.FORWARD)
	for ppm in [21.,30.,42.]:
		camera.size = port.size.y / ppm
		var width := 2*maxi(1,roundi(.055*ppm))
		for hat in [false,true]:
			data.changes.clear()
			if hat:
				data.changes["armor/Head"] = true
			actor.equip(data)
			for i in 32:
				var phase := TAU*i/8.
				actor.model.pose(phase,0,true,i>=16,0,-1,false)
				actor.position = camera.basis*Vector3(.091*i,.057*i,0)
				camera.position += camera.basis.x/ppm
				assert(hud.screen_heading(camera.basis.inverse(),Vector3.FORWARD)==north)
				light.set_shader_parameter("hero_anchor",camera.unproject_position(actor.position))
				await process_frame
				await RenderingServer.frame_post_draw
				var view := port.get_texture().get_image()
				var mid := camera.unproject_position(actor.model.get_node("Head").to_global(Vector3(0,1.49,.486)))
				var widths := []
				var run_size := 0
				for x in range(int(mid.x-.285*ppm),int(mid.x+.285*ppm)+1):
					var col := view.get_pixel(x,int(mid.y))
					if col.r<.24 and col.g<.21 and col.b<.33:
						run_size += 1
					elif run_size:
						widths.append(run_size)
						run_size = 0
				if run_size:
					widths.append(run_size)
				if widths!=[width,width]:
					if errors<5:
						print("Eye widths ",widths," expected ",width," ppm ",ppm," hat ",hat," frame ",i)
						view.save_png("res://.godot/eye-error-%d.png"%errors)
					errors += 1
				samples += 1
	print("Checked ",samples," front walk and sprint frames with and without headgear. Eye width failures: ",errors)
	port.queue_free()
	await process_frame
	quit(int(errors>0))
