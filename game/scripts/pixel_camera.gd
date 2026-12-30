extends Camera3D
## Fixed orthographic view. Track the target on a grid in the image plane.
@export var target: Node3D
const PIXELS_PER_METRE := 21.0

# Session-only framing control. Preserve both the HUD scale and indoor ratio.
const MIN_ZOOM := 65
const MAX_ZOOM := 400
var zoom_percent := 100
var outdoor_density: float:
	get: return PIXELS_PER_METRE * zoom_percent / 100.0
var indoor := false
var pixels_per_metre: float:
	get: return 30.0 * zoom_percent / 100.0 if indoor else outdoor_density

var _pixel := Vector2i.ZERO
var _phase := Vector2.ZERO


func _ready() -> void:
	snap_to_target()


func set_indoor(enabled: bool) -> void:
	if indoor != enabled:
		indoor = enabled
		_reframe()


func set_zoom_percent(value: int) -> void:
	var next := clampi(value,MIN_ZOOM,MAX_ZOOM)
	if next != zoom_percent:
		zoom_percent = next
		_reframe()


func _reframe() -> void:
	_phase = Vector2.ZERO
	size = get_viewport().get_visible_rect().size.y / pixels_per_metre
	snap_to_target()


func snap_to_target() -> void:
	_pixel = _target_pixel()
	_place_camera()


func shift_origin(delta: Vector3) -> void:
	# Move the pixel grid with the scenery, including its fractional phase.
	var view := global_basis.inverse() * delta
	_phase += Vector2(view.x, view.y) * pixels_per_metre
	var whole := _phase.round()
	_pixel += Vector2i(whole)
	_phase -= whole
	_place_camera()


func _process(delta: float) -> void:
	# Ease toward the traveler faster as the gap grows. A dropped frame must
	# never hide the traveler or feed back into collision / movement.
	var gap := _target_pixel() - _pixel
	var screen := get_viewport().get_visible_rect().size
	var fraction := 1.0-exp(-10.0*delta)
	var step := Vector2i(_advance(gap.x,screen.x,fraction),_advance(gap.y,screen.y,fraction))
	if step != Vector2i.ZERO:
		_pixel += step
		_place_camera()


static func _advance(gap: int, extent: float, fraction: float) -> int:
	var distance := absi(gap)
	var follow := maxi(1,roundi(distance*fraction))
	var catch_up := distance-floori(extent*0.095)
	return signi(gap)*mini(distance,maxi(follow,catch_up))


func _target_pixel() -> Vector2i:
	var focus := target.global_position + Vector3.UP * 1.03
	var view := global_basis.inverse() * focus
	return Vector2i((Vector2(view.x, view.y) * pixels_per_metre - _phase).round())


func _place_camera() -> void:
	var offset := (Vector2(_pixel) + _phase) / pixels_per_metre
	# Keep the near plane in front of even the closest treetops at the perimeter.
	global_position = global_basis * Vector3(offset.x, offset.y, 100.0)
