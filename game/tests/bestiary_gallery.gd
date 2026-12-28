extends SceneTree
## Render the actual decoded GLB meshes at the game's orthographic angle.
const Content := preload("res://scripts/content.gd")
const WIDTH := 1280
const HEIGHT := 800


func _initialize() -> void:
	render.call_deferred()


func load_asset(id: String) -> Variant:
	return Content.decode(id,FileAccess.get_file_as_bytes("res://../backend/content/"+id+"-1"+Content.INDEX[id][2]))


func render() -> void:
	var book: Variant = load_asset("bestiary")
	if not book:
		push_error("Invalid catalog")
		quit(1)
		return
	var port := SubViewport.new()
	port.size = Vector2i(WIDTH,HEIGHT)
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("111326")
	port.add_child(env)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = HEIGHT/30.0
	port.add_child(camera)
	camera.look_at_from_position(Vector3.ONE*36,Vector3.ZERO)
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/paint.gdshader")
	material.set_shader_parameter("is_player",true)
	for family: String in Content.Regions.TYPES:
		var pack: Variant = load_asset("fauna-"+family)
		if not pack:
			push_error("Cannot decode fauna-"+family)
			quit(1)
			return
		var sheet := Node3D.new()
		port.add_child(sheet)
		var rows: Array = book[family]
		var color := Color(rows.front().color)
		_label(sheet,"WORLD WAR TIME     /     FIELD GUIDE",26,15,15,color)
		_label(sheet,family.capitalize(),24,35,32,Color("fff1d6"))
		_label(sheet,"32 species     /     %02d   of   08" % (Content.Regions.TYPES.find(family)+1),1030,33,16,color)
		for i in 32:
			var x := (i%8)*160 + 80
			var y := (i/8)*179 + 199
			var mesh := MeshInstance3D.new()
			mesh.mesh = pack[rows[i].model]
			mesh.material_override = material
			sheet.add_child(mesh)
			mesh.rotation.y = 0.29
			var bounds := mesh.transform*mesh.get_aabb()
			var box := Transform3D(camera.basis.inverse(),Vector3.ZERO)*bounds
			mesh.scale *= minf(1.1, 4.48/maxf(box.size.x,box.size.y))
			mesh.position = camera.basis * Vector3((x-WIDTH/2)/30.0,(HEIGHT/2-y+41)/30.0,0)-bounds.get_center()*mesh.scale
			_label(sheet,rows[i].name,x-80,y+18,14,Color("faf0dd"),160)
			_label(sheet,rows[i].sequence[1].capitalize(),x-80,y+38,12,color,160)
		for i in 3:
			await RenderingServer.frame_post_draw
		var file := "res://docs/fauna-"+family+".png"
		if port.get_texture().get_image().save_png(file) != OK:
			quit(1)
			return
		print("Rendered ",file)
		sheet.queue_free()
		await process_frame
	quit()


func _label(layer: Node3D, line: String, x: int, y: int, size: int, color: Color, width := 0) -> void:
	var label := Label.new()
	label.text = line
	label.add_theme_color_override("font_color",color)
	label.add_theme_font_size_override("font_size",size)
	label.position = Vector2(x,y)
	if width:
		label.size.x = width
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(label)
