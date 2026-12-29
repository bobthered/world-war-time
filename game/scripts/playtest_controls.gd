extends Node
## The web shell owns the touch overlay. The game owns all actions.
signal display_changed(full: bool)
const KEYS := {
	"enhance": KEY_X, "travel": KEY_F, "stats": KEY_U, "armor": KEY_G, "sort": KEY_O,
	"skills": KEY_P, "recipes": KEY_R, "berry": KEY_V, "bag": KEY_I, "map": KEY_M, "journal": KEY_L, "swap": KEY_Q, "heal": KEY_H,
	"back": KEY_BACKSPACE, "menu": KEY_F1, "confirm": KEY_ENTER, "drop": KEY_DELETE, "tab": KEY_TAB,
	"title": KEY_T, "craft": KEY_C, "style": KEY_B, "retry": KEY_R,
	"one": KEY_1, "two": KEY_2, "three": KEY_3, "four": KEY_4,
	"sell": KEY_5, "repair": KEY_6,
	"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN,
	"plus": KEY_EQUAL, "minus": KEY_MINUS, "center": KEY_SPACE
}
const HELD := ["attack", "guard", "roll"]
const WALK := ["move_left", "move_right", "move_up", "move_down", "stick_sprint"]
var touch := false
var mode := ""
var title_screen := ""
var display_file := "user://display.cfg"
var primary := ""
var bridge: JavaScriptObject
var callback: JavaScriptObject


func _ready() -> void:
	set_process(false)
	if not OS.has_feature("web"):
		return
	bridge = JavaScriptBridge.get_interface("playtest")
	if bridge == null:
		return
	# The shell sets a native-pixel backing canvas with room for the thumb
	# controls. A second stretch would change the coordinates of touch targets.
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	touch = bridge.touch
	if touch:
		Input.emulate_mouse_from_touch = false
		callback = JavaScriptBridge.create_callback(_command)
		bridge.connectGame(callback)
		set_process(true)


func _process(_delta: float) -> void:
	var scene = get_tree().current_scene
	if not scene or not scene.is_node_ready():
		return
	var next := "title"
	if scene.get("prologue"):
		next = "prologue"
	elif scene.has_method("hollow_controls"):
		next = scene.hollow_controls()
		if primary != "Strike":
			primary = "Strike"
			bridge.setPrimary(primary)
	elif scene.has_method("enter_arena"):
		if primary != scene.primary_label:
			primary = scene.primary_label
			bridge.setPrimary(primary)
		if scene.respawn:
			next = "fallen"
		elif scene.hours.visible:
			next = "talk"
		elif scene.hud.pause_page:
			next = scene.hud.pause_page
		elif scene.book.visible:
			next = scene.book.mode
		elif scene.atlas.visible:
			next = "map"
		elif scene.hud.menu:
			next = scene.hud.page if scene.hud.page else ("bank" if scene.hud.banking else "bag")
		elif scene.hud.shop:
			next = "counter" if scene.hud.service else "shop"
		elif not scene.started:
			next = "loading"
		elif scene.blocked or not scene.problem.is_empty():
			next = "offline"
		else:
			next = "play"
	if mode != next:
		_release()
		mode = next
		bridge.showControls(mode)
	var screen := str(scene.screen) if mode == "title" else ""
	if title_screen != screen:
		title_screen = screen
		bridge.setScreen(screen)


func _release() -> void:
	for action in HELD + WALK:
		if Input.is_action_pressed(action):
			Input.action_release(action)


func _command(args: Array) -> void:
	var action := str(args[0])
	if action == "cancel":
		_release()
	elif action == "tap":
		_tap(Vector2(float(args[1]),float(args[2])))
	elif action == "stick" and mode in ["play","offline","hollow"]:
		var v := Vector2(float(args[1]),float(args[2])).limit_length()
		var strengths := [maxf(-v.x,0),maxf(v.x,0),maxf(-v.y,0),maxf(v.y,0),1.0 if v.length() > 0.93 else 0.0]
		for i in WALK.size():
			if strengths[i] > 0:
				Input.action_press(WALK[i],strengths[i])
			else:
				Input.action_release(WALK[i])
	elif action in HELD:
		if args[1] and mode in ["play","offline","hollow"]:
			if mode=="hollow":
				var scene = get_tree().current_scene
				if scene and scene.has_method("hollow_controls"):
					scene.touch_press(action)
			Input.action_press(action)
		else:
			Input.action_release(action)
	elif KEYS.has(action):
		_press(KEYS[action])


func _press(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	get_tree().root.push_input(key)
	key.pressed = false
	get_tree().root.push_input(key)


func display_shortcut(event: InputEvent) -> bool:
	return event is InputEventKey and (event.keycode == KEY_F11 or
		(event.alt_pressed and event.keycode in [KEY_ENTER,KEY_KP_ENTER]))


func _input(event: InputEvent) -> void:
	if display_shortcut(event):
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo() and not OS.has_feature("web"):
			var window := get_window()
			var config := ConfigFile.new()
			config.load(display_file)
			var full := window.mode not in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]
			if DisplayServer.get_name() == "headless":
				full = not config.get_value("display","fullscreen",false)
			else:
				window.mode = Window.MODE_FULLSCREEN if full else Window.MODE_WINDOWED
			config.set_value("display","fullscreen",full)
			if config.save(display_file) != OK:
				push_warning("Unable to save the display mode.")
			display_changed.emit(full)
		return
	if not touch:
		return
	var scene = get_tree().current_scene
	if not scene or not scene.is_node_ready() or not scene.has_method("enter_arena"):
		return
	if event is InputEventScreenDrag and scene.atlas.visible:
		scene.atlas._pan(-event.relative)


func _tap(point: Vector2) -> void:
	var scene = get_tree().current_scene
	if not scene or not scene.is_node_ready():
		return
	if scene.has_method("tap"):
		scene.tap(point-scene.position)
	elif scene.has_method("tap_game") and not scene.get("respawn"):
		scene.tap_game(point-scene.get_node("Interface").offset)
