extends Camera3D
## Fixed orthographic view. Track the target on a grid in the image plane.
@export var target: Node3D

var _pixel := Vector2i.ZERO
var _phase := Vector2.ZERO


func _ready() -> void:
	snap_to_target()


func snap_to_target() -> void:
	_pixel = _target_pixel()
	_place_camera()


func shift_origin(delta: Vector3) -> void:
	# Move the pixel grid with the scenery, including its fractional phase.
	var view := global_basis.inverse() * delta
	_phase += Vector2(view.x, view.y) / _pixel_size()
	var whole := _phase.round()
	_pixel += Vector2i(whole)
	_phase -= whole
	_place_camera()


func _process(_delta: float) -> void:
	# One native pixel per axis per rendered frame, even after a skipped frame.
	var step := (_target_pixel() - _pixel).sign()
	if step != Vector2i.ZERO:
		_pixel += step
		_place_camera()


func _target_pixel() -> Vector2i:
	var focus := target.global_position + Vector3.UP * 0.85
	var view := global_basis.inverse() * focus
	return Vector2i((Vector2(view.x, view.y) / _pixel_size() - _phase).round())


func _place_camera() -> void:
	var offset := (Vector2(_pixel) + _phase) * _pixel_size()
	# Keep the near plane in front of even the closest treetops at the perimeter.
	global_position = global_basis * Vector3(offset.x, offset.y, 100.0)


func _pixel_size() -> float:
	# Camera3D.size spans the viewport height with KEEP_HEIGHT.
	return size / get_viewport().get_visible_rect().size.y
