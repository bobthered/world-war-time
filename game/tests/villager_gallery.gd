extends SceneTree
## Compare actual dialogue crops with each imported character from party height.
const People := preload("res://scripts/people.gd")
const Portrait := preload("res://scripts/portrait.gd")


func _initialize() -> void:
	render.call_deferred()


func render() -> void:
	var port := SubViewport.new()
	port.size = Vector2i(1360,1040)
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("111928")
	port.add_child(env)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 13.0
	port.add_child(camera)
	camera.look_at_from_position(Vector3(-10,15,50),Vector3.ZERO)
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/paint.gdshader")
	material.set_shader_parameter("is_player",true)
	for i in 32:
		var x := (i%8)*170
		var y := (i/8)*260
		var actor := People.part("Face%02d"%i,material)
		port.add_child(actor)
		actor.position = camera.basis*Vector3((x+109-680)/80.0,(520-y-224)/80.0,0)
		var picture := TextureRect.new()
		var atlas := AtlasTexture.new()
		atlas.atlas = Portrait.ATLASES[i/16]
		var cell := atlas.atlas.get_size()/4
		atlas.region = Rect2(Vector2(i%4,(i%16)/4)*cell,cell)
		picture.texture = atlas
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.position = Vector2(x+4,y+23)
		picture.size = Vector2(62,62)
		port.add_child(picture)
		var label := Label.new()
		label.text = People.FOUNDERS[i] if i<8 else str(i+1)
		label.position = Vector2(x+8,y+88)
		label.add_theme_color_override("font_color",Color("ffcb72"))
		label.add_theme_font_size_override("font_size",14)
		port.add_child(label)
	for i in 4:
		await RenderingServer.frame_post_draw
	quit(port.get_texture().get_image().save_png("res://docs/villagers.png"))
