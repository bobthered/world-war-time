extends SceneTree
## Same river bend and light for every habitat. Use the real chunk, shaders and brush.
const Chunk := preload("res://scripts/world_chunk.gd")
const Regions := Chunk.Terrain.Regions
const KINDS := ["oak","cedar","cactus","glacier","willow","chimney","stele","crag"]
const SIZE := Vector2i(492,240)
const KEY := Vector2i(38,14)


func _initialize() -> void:
	render.call_deferred()


func display(index: int) -> SubViewport:
	var family := index if index<8 else 0
	var degrees: int = [-27,27][index-8] if index>=8 else 0
	var kind: String = KINDS[family]
	var port := SubViewport.new()
	port.size = SIZE
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var recipe := {"coordinate":{"x":1,"y":0},"terrain":{"biome":float(family),"hueShift":degrees,"radius":1000,
		"sites":[{"x":1200,"y":400,"elevation":2.0,"biome":"meadow"}]}}
	if degrees==0:
		recipe.terrain.erase("hueShift")
	var tiles := {}
	for offset in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.DOWN,Vector2i(-1,1)]:
		var chunk := landscape(KEY+offset,recipe)
		tiles[KEY+offset] = chunk
		port.add_child(chunk)
	var tile: Chunk = tiles[KEY]
	tile._gatherable(kind,Vector2(7,13),1.04,"first")
	tile._gatherable(kind,Vector2(13,18),.88,"second")
	tile._prop("rock",Vector2(12,12),.83)
	tile._prop("rock",Vector2(9,21),.62)
	tile._prop("rock",Vector2(7,10),.45)
	for key in tiles:
		tiles[key].shade(tiles,key)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 12.2
	port.add_child(camera)
	var point := Vector3(9,6.0,-15)
	camera.look_at_from_position(point+Vector3.ONE*35,point)
	assert(tile.field.regions.hue_at(Vector2(7,13))==degrees)
	return port


func landscape(key: Vector2i, recipe: Dictionary) -> Chunk:
	var tile := Chunk.new()
	tile.field = Chunk.Terrain.new(key,recipe)
	tile.area = Vector2i.RIGHT
	tile.base = Vector2(16,48)+Vector2(key-KEY)*32
	tile.prefix = str(key)
	tile.position = Vector3(key.x-KEY.x,0,KEY.y-key.y)*32
	tile.town = false
	tile.passes = Chunk.Passes.new("gallery",tile.base,true,tile.area)
	tile.paint = ShaderMaterial.new()
	tile.paint.shader = preload("res://assets/paint.gdshader")
	tile.paint.set_shader_parameter("traveler",Vector3(500,0,0))
	tile.earth = ShaderMaterial.new()
	tile.earth.shader = preload("res://assets/ground.gdshader")
	tile.earth.set_shader_parameter("curves",tile.passes.curves)
	tile.earth.set_shader_parameter("winding",true)
	tile.earth.set_shader_parameter("lots",0)
	tile._mesh(tile.field.mesh(tile.road,tile.passes,0),tile.earth)
	var grass := ShaderMaterial.new()
	grass.shader = preload("res://assets/understory.gdshader")
	tile.understory(grass)
	return tile


func render() -> void:
	var sheet := SubViewport.new()
	sheet.size = (SIZE+Vector2i(8,40))*Vector2i(2,5)+Vector2i(8,8)
	sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sheet)
	var background := ColorRect.new()
	background.size = sheet.size
	background.color = Color("10172b")
	sheet.add_child(background)
	for i in 10:
		var panel := TextureRect.new()
		panel.texture = display(i).get_texture()
		panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		panel.position = Vector2(8,8)+Vector2(i%2,i/2)*Vector2(SIZE+Vector2i(8,40))
		sheet.add_child(panel)
		var label := Label.new()
		label.text = Regions.TYPES[i].capitalize()+"   /   "+Chunk.HARVEST[KINDS[i]].action if i<8 else "Meadow   /   %s°" % ["−27","+27"][i-8]
		label.position = panel.position+Vector2(10,SIZE.y+6)
		label.add_theme_color_override("font_color",Color("bdeae4"))
		label.add_theme_font_size_override("font_size",16)
		sheet.add_child(label)
	for frame in 5:
		await RenderingServer.frame_post_draw
	quit(sheet.get_texture().get_image().save_png("res://docs/biomes.png"))
