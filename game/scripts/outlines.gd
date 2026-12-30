extends SubViewport
## Draw a small, unlit silhouette pass. Screen-space dilation keeps the
## stroke width constant across every mesh, including multi-part characters.
var camera := Camera3D.new()
var traveler := StandardMaterial3D.new()
var resident := StandardMaterial3D.new()
var speaking := StandardMaterial3D.new()
var normal := StandardMaterial3D.new()
var close := StandardMaterial3D.new()
var copies := {}
var scenery := ShaderMaterial.new()
var canopy := ShaderMaterial.new()
var figure: Node3D


func initialize(daylight: ShaderMaterial) -> void:
	own_world_3d = true
	size = get_parent().size
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(camera)
	for material in [normal, close, traveler, resident, speaking]:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Share the cutaway with scenery so the hidden parts of an arch or
	# tree cannot leave a white line across the traveler.
	for ink in [scenery,canopy]:
		ink.shader = preload("res://assets/paint.gdshader")
		ink.set_shader_parameter("silhouette",true)
		ink.set_shader_parameter("foliage",ink==canopy)
	traveler.albedo_color = Color.BLUE
	# R/G select the outline. Blue marks both kinds of pixel-art figure.
	resident.albedo_color = Color.CYAN
	speaking.albedo_color = Color.MAGENTA
	normal.albedo_color = Color.GREEN
	close.albedo_color = Color.RED
	daylight.set_shader_parameter("silhouettes", get_texture())
	process_priority = 10


func refresh(targets: Dictionary, hero: Node3D = null) -> void:
	figure = hero
	for target in copies.keys():
		if not is_instance_valid(target) or not targets.has(target):
			for copy in copies[target].values():
				copy.queue_free()
			copies.erase(target)
	for target in targets:
		if not copies.has(target):
			var parts := target.find_children("*","MeshInstance3D",true,false) as Array
			if target is MeshInstance3D:
				parts.append(target)
			copies[target] = {}
			for part in parts:
				if not part.mesh or part.mesh is ImmediateMesh or part.name=="GroundShadow":
					continue
				var copy := MeshInstance3D.new()
				copy.mesh = part.mesh
				copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(copy)
				copies[target][part] = copy
		for part in copies[target]:
			var copy: MeshInstance3D = copies[target][part]
			if target==hero:
				copy.material_override = traveler
			elif part.has_meta("resident"):
				copy.material_override = speaking if targets[target] else resident
			elif targets[target] and target.has_meta("action") \
					and part.material_override is ShaderMaterial and part.material_override.shader==scenery.shader \
					and not part.material_override.get_shader_parameter("is_player"):
				copy.material_override = canopy if part.material_override.get_shader_parameter("foliage") else scenery
			else:
				copy.material_override = close if targets[target] else normal


func _process(_delta: float) -> void:
	var source: Camera3D = get_parent().get_camera_3d()
	if is_instance_valid(figure):
		var center := figure.get_parent_node_3d().global_position + Vector3.UP*.93
		scenery.set_shader_parameter("traveler",center)
		canopy.set_shader_parameter("traveler",center)
	camera.size = source.size
	camera.global_transform = source.global_transform
	for pieces: Dictionary in copies.values():
		for part in pieces:
			var copy: MeshInstance3D = pieces[part]
			copy.visible = is_instance_valid(part) and part.is_visible_in_tree()
			if copy.visible:
				copy.global_transform = part.global_transform
