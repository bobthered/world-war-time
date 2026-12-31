extends SceneTree
## Catalog of live mesh families. Each cell fits its silhouette to the frame.
const Chunk := preload("res://scripts/world_chunk.gd")
const Scenery := preload("res://scripts/scenery.gd")
const Content := preload("res://scripts/content.gd")
const GATES := ["cave","arch","grove","well","hole","lift"]
const RIDGES := ["meadow","ice","lava","ruins","desert"]
const KINDS := [
	"shop","home","bank","beacon","stele","counter",
	"chest","loot","supply","dais","relic","wall",
	"herb","berries","flax","spire","rock","stump",
	"oak","cedar","willow","glacier","chimney","cactus",
	"crag",
] + RIDGES + GATES
const SIZE := Vector2i(1440,1200)
const PPM := 32.
const RECIPE := {"coordinate":{"x":0,"y":0},"terrain":{"biome":0.0,"radius":1600,
	"sites":[{"x":400,"y":400,"elevation":2.0,"biome":"meadow"}]}}
var ink := ShaderMaterial.new()
var field := Chunk.Terrain.new(Vector2i(12,12),RECIPE)


func _initialize() -> void:
	render.call_deferred()


func display(kind: String, index: int) -> Node3D:
	var tile := Chunk.new()
	tile.field = field
	tile.paint = ink
	if kind in GATES:
		tile.reveal_gate({"id":kind,"gate":kind,"entrance":{"x":0,"y":0},"color":"c1316e"})
		return tile
	var p := Vector2.ONE*8
	var model := tile._prop(kind,p,1.,1 if kind=="bank" else index%3)
	if kind in ["home","shop"]:
		tile._prop("door",p,1.).position = model.position+Vector3(Chunk.DOOR.x,0,-Chunk.DOOR.y)
	if kind in ["bank","dais"]:
		var id := "bank" if kind=="bank" else "sun-dais"
		var mesh: Mesh = Content.decode(id,FileAccess.get_file_as_bytes("res://../backend/content/"+id+"-1.glb"))
		assert(mesh!=null)
		tile._landmark_base(model,mesh)
	if kind in RIDGES:
		model.get_child(0).material_override = tile._ink(false,true)
	return tile


func studio(size: Vector2i, ppm: float) -> SubViewport:
	var port := SubViewport.new()
	port.size = size
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("161933")
	port.add_child(env)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = size.y/ppm
	port.add_child(camera)
	camera.look_at_from_position(Vector3.ONE*40,Vector3.ZERO)
	return port


func harvest_sheet() -> SubViewport:
	# Keep feet aligned and scale constant so the meadow tree is a useful yardstick.
	var kinds := Chunk.HARVEST.keys()
	var cell := Vector2i(224,244)
	var port := studio(cell*Vector2i(kinds.size(),3),21.)
	var camera := port.get_camera_3d()
	for column in kinds.size():
		var kind: String = kinds[column]
		for variant in 3:
			var model := display(kind,variant)
			port.add_child(model)
			var corner := Vector2(cell*Vector2i(column,variant))
			var foot := (corner+Vector2(112,202)-Vector2(port.size)*.5)/21.
			model.position = camera.basis*Vector3(foot.x,-foot.y,0)-model.get_child(0).position
			var caption := Label.new()
			caption.text = Chunk.HARVEST[kind].action
			caption.position = corner+Vector2(0,212)
			caption.size = Vector2(224,24)
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caption.add_theme_color_override("font_color",Color("a5e4dc"))
			port.add_child(caption)
	return port


func render() -> void:
	ink.shader = preload("res://assets/paint.gdshader")
	ink.set_shader_parameter("traveler",Vector3(500,0,0))
	var port := studio(SIZE,PPM)
	var camera := port.get_camera_3d()
	var harvest := harvest_sheet()
	for kind in ["door","room","forest","rocky","marsh"]:
		for v in 4:
			assert(Scenery.prop(kind,v).get_aabb().has_volume())
	for i in KINDS.size():
		var kind: String = KINDS[i]
		for v in 3:
			var mesh := Scenery.prop(kind,v)
			assert(mesh==Scenery.prop(kind,v) and mesh.get_surface_count()==1 and mesh.get_aabb().has_volume())
			if Scenery.HarvestArt.ART.has(kind):
				var bounds := mesh.get_aabb().size
				assert(bounds.x>3.2 and bounds.y>3.)
				if kind not in Chunk.TREES:
					assert(bounds.z<.1, "Keep harvest silhouettes flat")
				if v:
					assert(bounds!=Scenery.prop(kind,v-1).get_aabb().size)
		var model := display(kind,i)
		port.add_child(model)
		var rect := Rect2()
		for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			var view := Transform3D(camera.global_basis.inverse(),Vector3.ZERO)*part.global_transform
			for vertex in part.mesh.get_faces():
				var v: Vector3 = view*vertex
				var point := Vector2(v.x,-v.y)
				rect = rect.expand(point) if rect.has_area() else Rect2(point,Vector2.ONE*.001)
		var scale := minf(2.05,minf(209./rect.size.x,145./rect.size.y)/PPM)
		model.scale *= scale
		var cell := Vector2(i%6*240,i/6*200)
		var center := (cell+Vector2(120,85)-Vector2(SIZE)*.5)/PPM-rect.get_center()*scale
		model.position = camera.basis*Vector3(center.x,-center.y,0)
		var label := Label.new()
		label.text = kind.capitalize()+(" ridge" if kind in RIDGES else "")
		label.position = cell+Vector2(0,163)
		label.size = Vector2(240,24)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color",Color("a5e4dc"))
		label.add_theme_font_size_override("font_size",16)
		port.add_child(label)
	for i in 3:
		await RenderingServer.frame_post_draw
	var status := harvest.get_texture().get_image().save_png("res://docs/harvest.png")
	if status != OK:
		quit(status)
		return
	print("Rendered ",KINDS.size()," prop and landmark families and all harvest variants")
	quit(port.get_texture().get_image().save_png("res://docs/scenery.png"))
