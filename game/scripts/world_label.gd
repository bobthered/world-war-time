extends Node3D
## A world-space anchor. The HUD draws its text after the world has been scaled.
var text: String
var color: Color
var height: float
var icon: Texture2D


func _init(title: String, y: float, ink: Color, metres := 0.67) -> void:
	text = title
	position.y = y
	color = ink
	height = metres
	add_to_group("world_labels")


func draw(hud: Control, camera: Camera3D, offset: Vector2, panels: Array[Rect2]) -> void:
	var point := camera.unproject_position(global_position)
	var view := camera.get_viewport().get_visible_rect()
	if not view.grow_individual(160,20,160,20).has_point(point):
		return
	var center := point - offset
	if icon:
		var extent := icon.get_size() * (0.032 * global_basis.x.length() * view.size.y / camera.size)
		hud.draw_texture_rect(icon,Rect2(center - extent * 0.5,extent),false)
		return
	var font := ThemeDB.fallback_font
	var size := clampi(roundi(height * view.size.y / camera.size),12,19)
	var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var bounds := Rect2(center - Vector2(width,size) * 0.5,Vector2(width,size)).grow(2)
	for panel in panels:
		if panel.intersects(bounds):
			return
	var baseline := (font.get_ascent(size) - font.get_descent(size)) * 0.5
	var start := (center + Vector2(-width * 0.5, baseline)).round()
	hud.draw_string_outline(font,start,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,4,Color("15152b"))
	hud.draw_string(font,start,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
