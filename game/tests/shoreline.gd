extends SceneTree
## Render a flat UV projection to compare the actual shader with gameplay
## coordinates. Cover the village pond, the repeating pool and a river crossing.
const Chunk := preload("res://scripts/world_chunk.gd")
const Chart := preload("res://scripts/cartography.gd")
const SIZE := 96
const SCALE := 8
const CENTER := Vector2(20,19)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var port := SubViewport.new()
	port.own_world_3d = true
	port.size = Vector2i.ONE*SIZE*SCALE
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = SIZE
	port.add_child(camera)
	camera.look_at_from_position(Vector3.UP*70,Vector3.ZERO,Vector3.FORWARD)
	var plane := MeshInstance3D.new()
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	for corner in [Vector2(-1,1),Vector2(1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var point: Vector2 = corner*SIZE*.5
		vertices.append(Vector3(point.x,0,-point.y))
		colors.append(Color(.24,.68,.30,0))
		uv.append(point+CENTER)
	plane.mesh = Chunk.Terrain.build_mesh(vertices,colors,PackedInt32Array([0,1,2,0,2,3]),uv)
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://assets/ground.gdshader")
	plane.material_override = ink
	port.add_child(plane)
	var chunk := Chunk.new()
	port.add_child(chunk)
	chunk.paint = ShaderMaterial.new()
	chunk.paint.shader = preload("res://assets/paint.gdshader")
	for winding in [false,true]:
		chunk.passes = Chunk.Passes.new("water",Vector2.ZERO,winding)
		ink.set_shader_parameter("winding",winding)
		if winding:
			ink.set_shader_parameter("curves",chunk.passes.curves)
		else:
			ink.set_shader_parameter("detours",chunk.passes.shifts)
		chunk.base = Vector2(0,-16)
		chunk.position = Vector3(chunk.base.x-CENTER.x,0,CENTER.y-chunk.base.y)
		chunk.earth = ink
		for built in [false,true]:
			chunk.changes = {"bridge/0/397":true} if built else {}
			chunk.refresh_bridges()
			for i in 3:
				await RenderingServer.frame_post_draw
			if built==chunk.decks.is_empty() or not compare(port.get_texture().get_image(),chunk):
				quit(1)
				return
	quit(0 if chart_colors() else 1)


# Check a partially explored tile west of the origin. Glints must stay
# inside known water cells and be identical when the player reopens the map.
func chart_colors() -> bool:
	# The HUD uses autoloads that are ready only after SceneTree startup.
	var map = load("res://scripts/world_map.gd").new()
	var chart := Chart.new()
	var key := Vector2i(-1,0)
	var cells := PackedByteArray()
	cells.resize(Chart.SIDE*Chart.SIDE)
	for i in cells.size():
		if i%Chart.SIDE<Chart.SIDE/2:
			cells[i] = Chart.WATER
	chart.tiles[key] = cells
	map.journal = chart
	var frame: Image = map._tile(key).get_image()
	map.textures.clear()
	var repeat: Image = map._tile(key).get_image()
	map.textures.clear()
	var owner := Chart.Discovery.region(Vector3.ZERO,key*Chart.SIZE+Vector2i.ONE)
	chart.hues[owner] = 30
	var tinted: Image = map._tile(key).get_image()
	map.free()
	var pixel_pos := Vector2i(0,frame.get_height()-1)
	var reference := Chunk.Terrain.Regions.shifted(frame.get_pixelv(pixel_pos),30)
	var actual := tinted.get_pixelv(pixel_pos)
	if maxf(absf(actual.r-reference.r),maxf(absf(actual.g-reference.g),absf(actual.b-reference.b)))>1.1/255.:
		print(owner," original ",frame.get_pixelv(pixel_pos)," expected ",reference," actual ",actual)
		push_error("Map water did not follow sector hue")
		return false
	if frame.get_data()!=repeat.get_data():
		return false
	var colors := {}
	for y in frame.get_height():
		for x in frame.get_width():
			var pixel := frame.get_pixel(x,y)
			if x>=frame.get_width()/2:
				if pixel.a!=0.: return false
			else:
				if pixel.a!=1. or pixel.b<=pixel.g: return false
				colors[pixel] = true
	print("Explored water palette ",colors.size()," colors, stable redraw, unknown cells clear")
	return colors.size()>=4


func compare(frame: Image, chunk: Chunk) -> bool:
	var wet := [0,0,0]
	var boards := 0
	var dry := 0
	var errors := 0
	# Skip the thin, deliberately irregular margin of foam and stone.
	for y in range(0,frame.get_height(),3):
		for x in range(0,frame.get_width(),3):
			var p := CENTER+Vector2(x+.5-frame.get_width()*.5,frame.get_height()*.5-y-.5)/SCALE
			var deep := Chunk._wet(p,1.95,.90)
			if not deep and Chunk._wet(p,3.55,1.25):
				continue
			var water := chunk.water(p)
			var color := frame.get_pixel(x,y)
			var blue := color.b>color.g and color.b>color.r+.21 and color.b>.43
			if water:
				wet[0 if p.x<0 else (1 if p.x<35 else 2)] += 1
				if not chunk.passes.obstructed(p) and Chart._sample(chunk,p-chunk.base)!=Chart.WATER:
					errors += 1
			elif deep:
				boards += 1
				# The mahogany joints are the darkest part of a plank.
				if color.r<.10 or color.r<color.g:
					errors += 1
			else:
				dry += 1
			if blue!=water:
				if errors<3: print("Mismatch ",p," wet ",water," pixel ",color)
				errors += 1
	print("Water samples (pond, river, pool) ",wet,", planks ",boards,", dry ",dry,", errors ",errors)
	return wet.min()>100 and (boards==0 if chunk.decks.is_empty() else boards>12) and dry>30000 and errors==0
