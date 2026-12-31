extends SceneTree
## Capture each cutaway at the same scale, with real residents and collision.
const Interior := preload("res://scripts/interior.gd")
const SIZE := Vector2i(552,360)


func _initialize() -> void:
	render.call_deferred()


func display(index: int) -> SubViewport:
	var port := SubViewport.new()
	port.size = SIZE
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://assets/paint.gdshader")
	var room := Interior.new()
	port.add_child(room)
	room.build("lantern:0,0","home%d"%index,paint,4)
	assert(room.half_width>=9.+index and room.back< -10)
	assert(room.confine(Interior.START)==Interior.START)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 24.
	port.add_child(camera)
	var point := Vector3(0,1.1,(room.back+6.)*.5)
	camera.look_at_from_position(point+Vector3.ONE*35,point)
	return port


func render() -> void:
	# Check all three server lot plans against real door and lane clearances.
	const Chunk := preload("res://scripts/world_chunk.gd")
	for plan in [[0,3],[0,1,2],[0,1,3,4]]:
		var chunk := Chunk.new()
		chunk.houses = []
		for lot in plan:
			chunk.houses.append(Chunk.LOTS["house-%d"%lot])
		for i in plan.size():
			var door: Vector2 = chunk.houses[i]+Chunk.DOOR
			var approach := door+Vector2.UP
			assert(chunk.lane(approach) and not chunk.inside_house(approach))
			assert(not Chunk._wet(approach) and approach.length()<Chunk.TOWN_RADIUS)
			assert(Chunk.People.tenants(i,plan.size()).size() in [2,3,4])
		chunk.free()
	var sheet := SubViewport.new()
	sheet.size = (SIZE+Vector2i(8,40))*Vector2i(2,2)+Vector2i(8,8)
	sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sheet)
	var background := ColorRect.new()
	background.size = sheet.size
	background.color = Color("10172b")
	sheet.add_child(background)
	for i in 4:
		var panel := TextureRect.new()
		panel.texture = display(i).get_texture()
		panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		panel.position = Vector2(8,8)+Vector2(i%2,i/2)*Vector2(SIZE+Vector2i(8,40))
		sheet.add_child(panel)
		var label := Label.new()
		label.text = ["Outfitter","Blacksmith","Map room","Lamp workshop"][i]
		label.position = panel.position+Vector2(10,SIZE.y+6)
		label.add_theme_color_override("font_color",Color("bdeae4"))
		label.add_theme_font_size_override("font_size",16)
		sheet.add_child(label)
	for frame in 5:
		await RenderingServer.frame_post_draw
	quit(sheet.get_texture().get_image().save_png("res://docs/interiors.png"))
