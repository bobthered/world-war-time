extends Camera3D
## Drift near the centre, then follow closely enough to see a dash coming.
@export var target: Node3D
var pixels_per_metre := 17.
var pixel := Vector2.ZERO


func focus() -> Vector2:
	var pos := global_basis.inverse()*(target.global_position+Vector3.UP*.9)
	var location := Vector2(pos.x,pos.y)*pixels_per_metre
	var frame := get_viewport().get_visible_rect().size
	var safe := frame*Vector2(.303,.263)
	return location-location.limit_length(12.*pixels_per_metre).clamp(-safe,safe)*.78


func place() -> void:
	var pos := pixel.round()/pixels_per_metre
	global_position = global_basis*Vector3(pos.x,pos.y,100.)


func snap_to_target() -> void:
	pixel = focus()
	place()


func _process(delta: float) -> void:
	var goal := focus()
	pixel = pixel.lerp(goal,1.-exp(-14.*delta))
	pixel = goal+(pixel-goal).limit_length(46.)
	place()
