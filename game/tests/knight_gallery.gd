extends SceneTree
## Render the live player at the stage's isometric angle, at inspection scale.
const Journey := preload("res://scripts/journey.gd")
const CELL := Vector2i(464,480)
const HEADINGS := ["Front","Front left","Left","Back left","Back","Back right","Right","Front right"]


func _initialize() -> void:
	render.call_deferred()


func render() -> void:
	var armored := "--armored" in OS.get_cmdline_user_args()
	var name := "knight" if armored else "traveler"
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
	var ppm := 160.0
	camera.size = port.size.y/ppm
	port.add_child(camera)
	camera.look_at_from_position(Vector3.ONE*20,Vector3.ZERO)
	var ink := ShaderMaterial.new()
	ink.shader = Shader.new()
	ink.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
uniform float ground;
void vertex(){
	float h = VERTEX.y-ground;
	VERTEX.xz+=vec2(-0.16,-0.31)*h;
	VERTEX.y=ground-0.003;
}
void fragment(){ ALBEDO = vec3(0.035,0.083,0.117); }
"""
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
			data.armored = true
			for slot in data.ARMOR:
				data.changes["armor/"+slot[0]] = true
		actor.equip(data)
		var corner := Vector2i(i%4,i/4)*CELL
		var center := Vector2(corner)+Vector2(232,198)
		if armored:
			center.x += [0,54,40,0,0,-54,-40,0][i]
		actor.position = camera.basis*Vector3((center.x-port.size.x*.5)/ppm,
			(port.size.y*.5-center.y)/ppm,0)-Vector3.UP*.9
		# Project the actual equipped silhouette on the presentation floor.
		var shadow := ink.duplicate()
		shadow.set_shader_parameter("ground",actor.position.y)
		for part in actor.model.find_children("*","MeshInstance3D",true,false):
			if part.is_visible_in_tree():
				var copy := MeshInstance3D.new()
				copy.mesh = part.mesh
				copy.material_override = shadow
				port.add_child(copy)
				copy.global_transform = part.global_transform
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
