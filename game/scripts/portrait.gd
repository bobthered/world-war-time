extends RefCounted
## Only the portrait textures get a filtered downsample during import.
const ATLASES := [preload("res://assets/portraits.png"), preload("res://assets/portraits-road.png")]


static func draw(canvas: Control, face: int, tint: Color) -> void:
	var atlas: Texture2D = ATLASES[face / 16]
	var cell := atlas.get_size() / 4.0
	var at := Vector2(face % 4, (face % 16) / 4) * cell
	canvas.draw_texture_rect_region(atlas,Rect2(64,101,116,122),Rect2(at + Vector2.ONE,cell - Vector2.ONE * 2.0),tint)
