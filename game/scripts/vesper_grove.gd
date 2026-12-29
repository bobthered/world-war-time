extends RefCounted
## Project the painted observatory onto the same X/Z plane as the combatants.
const CENTRE := Vector2(768,500)
const DENSITY := Vector2(30.,17.32051)
# Walkable contour in pixels of the source painting. The steps, roots, and
# pond are outside the contour. Every side faces the centre of the arena.
const RIM := [Vector2(237,354),Vector2(383,237),Vector2(573,210),Vector2(842,211),
	Vector2(1043,230),Vector2(1121,264),Vector2(1238,244),Vector2(1270,320),
	Vector2(1231,386),Vector2(1331,433),Vector2(1334,550),Vector2(1230,621),
	Vector2(1113,690),Vector2(985,731),Vector2(894,793),Vector2(710,812),
	Vector2(430,776),Vector2(338,753),Vector2(306,675),Vector2(225,613),
	Vector2(155,555),Vector2(169,456),Vector2(281,395)]
var land := ShaderMaterial.new()
var shade := ShaderMaterial.new()
var stamp := PlaneMesh.new()
var lights := []
var rim := PackedVector2Array()


static func local(px: Vector2) -> Vector2:
	return (px-CENTRE)/DENSITY


func shadow(parent, size: Vector2) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = stamp
	obj.material_override = shade
	obj.position.y = .033
	obj.scale = Vector3(size.x,1.,size.y)
	parent.add_child(obj)
	return obj


func build(w) -> void:
	for p in RIM:
		rim.append(local(p))
	stamp.size = Vector2.ONE
	shade.shader = preload("res://assets/vesper_shadow.gdshader")
	land.shader = preload("res://assets/vesper_land.gdshader")
	land.set_shader_parameter("painting",preload("res://assets/vesper_observatory.png"))
	land.set_shader_parameter("density",DENSITY)
	land.set_shader_parameter("centre",CENTRE)
	var earth := MeshInstance3D.new()
	earth.mesh = PlaneMesh.new()
	earth.mesh.size = Vector2(200,200)
	earth.material_override = land
	w.stage.add_child(earth)
	for p in [Vector2(501,158),Vector2(868,70),Vector2(964,133)]:
		lights.append([local(p),0.,Color("ff8532"),51.])
	lights.append([local(Vector2(1290,823)),0.,Color("21f9bd"),43.])


func constrain(pos: Vector2, margin: float) -> Vector2:
	if pos.length_squared()<144.:
		return pos
	var near := Vector2.ZERO
	var best := INF
	for i in rim.size():
		var q := Geometry2D.get_closest_point_to_segment(pos,rim[i-1],rim[i])
		var d := q.distance_squared_to(pos)
		if d<best:
			best = d
			near = q
	var inside := Geometry2D.is_point_in_polygon(pos,rim)
	if inside and best>=margin*margin:
		return pos
	var normal := (pos-near).normalized() if inside else (near-pos).normalized()
	var result := near+normal*margin
	if normal.is_zero_approx() or not Geometry2D.is_point_in_polygon(result,rim):
		return near.move_toward(Vector2.ZERO,margin)
	return result


func update(w) -> void:
	land.set_shader_parameter("sun",w.sun)
	land.set_shader_parameter("flare",w.light)
	land.set_shader_parameter("fire_color",Vector3(w.color.r,w.color.g,w.color.b))
