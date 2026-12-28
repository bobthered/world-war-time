extends SceneTree
## Render the imported actors with the in-game orthographic projection.
const Wildlife := preload("res://scripts/wildlife.gd")
const Enemy := preload("res://scripts/beetle.gd")
const INK := Color("111928")
const MINT := Color("91e8c2")
const PAPER := Color("fff3d8")
const CAPTIONS := ["Bite and leap","Flank and rush","Feint and nip","Charge and kick",
	"Bank and dive","Vault and slash","Swipe and slam","Roll and spin"]


func _initialize() -> void:
	render.call_deferred()


func caption(layer: Node, text: String, x: int, y: int, size: int, tint: Color, width := 0) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color",tint)
	label.add_theme_font_size_override("font_size",size)
	label.position = Vector2(x,y)
	if width:
		label.size.x = width
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(label)


func render() -> void:
	var port := SubViewport.new()
	port.size = Vector2i(1200,760)
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = INK
	port.add_child(env)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 760.0/48
	port.add_child(camera)
	camera.look_at_from_position(Vector3.ONE*36,Vector3.ZERO)
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/paint.gdshader")
	material.set_shader_parameter("is_player",true)
	caption(port,"WORLD WAR TIME     /     FIELD GUIDE",30,19,15,MINT)
	caption(port,"The West Woods",28,39,34,PAPER)
	caption(port,"Chance per roaming nest",931,55,18,MINT)
	for i in 8:
		var x := (i%4)*294+12
		var y := (i/4)*322+100
		var row := Wildlife.pick({},"forest",i)
		var actor := Enemy.new()
		actor.setup("sheet",Vector3.ZERO,material,1,row.fanged,row)
		port.add_child(actor)
		actor.body.rotation.y = -0.17
		var bounds := AABB()
		for part in actor.body.get_children():
			var box: AABB = part.transform*part.get_aabb()
			bounds = bounds.merge(box)
		actor.position = camera.basis*Vector3((x+147-600)/48.0,(380-y-100)/48.0,0)-actor.body.basis*bounds.get_center()
		caption(port,actor.species,x,y+198,23,PAPER,294)
		caption(port,CAPTIONS[i],x,y+234,17,Color("b8c5d8"),294)
		caption(port,Wildlife.Market.odds(8,i),x,y+265,18,MINT,294)
	for i in 4:
		await RenderingServer.frame_post_draw
	var result := port.get_texture().get_image().save_png("res://docs/woods.png")
	quit(result)
