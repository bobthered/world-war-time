extends Node
## The web shell owns pointers outside the native viewport. The game owns all actions.
signal display_changed(full: bool)
const KEYS := {
	"skills": KEY_P, "recipes": KEY_R, "berry": KEY_V, "bag": KEY_I, "map": KEY_M, "journal": KEY_L, "swap": KEY_Q, "heal": KEY_H,
	"back": KEY_ESCAPE, "confirm": KEY_ENTER, "drop": KEY_DELETE, "tab": KEY_TAB,
	"title": KEY_T, "craft": KEY_C, "style": KEY_B, "retry": KEY_R,
	"one": KEY_1, "two": KEY_2, "three": KEY_3, "four": KEY_4,
	"sell": KEY_5, "repair": KEY_6,
	"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN,
	"plus": KEY_EQUAL, "minus": KEY_MINUS, "center": KEY_SPACE
}
const HELD := ["attack", "guard", "roll"]
const WALK := ["move_left", "move_right", "move_up", "move_down", "stick_sprint"]
const Inventory := preload("res://scripts/inventory.gd")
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
	elif scene.has_method("enter_arena"):
		if primary != scene.primary_label:
			primary = scene.primary_label
			bridge.setPrimary(primary)
		if scene.respawn:
			next = "fallen"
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
	elif action == "stick" and mode in ["play","offline"]:
		var v := Vector2(float(args[1]),float(args[2])).limit_length()
		var strengths := [maxf(-v.x,0),maxf(v.x,0),maxf(-v.y,0),maxf(v.y,0),1.0 if v.length() > 0.93 else 0.0]
		for i in WALK.size():
			if strengths[i] > 0:
				Input.action_press(WALK[i],strengths[i])
			else:
				Input.action_release(WALK[i])
	elif action in HELD:
		if args[1] and mode in ["play","offline"]:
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
		scene.tap(point)
		return
	if not scene.has_method("enter_arena") or scene.respawn:
		return
	if scene.prologue:
		scene.prologue.tap(point)
		return
	if scene.book.visible:
		scene.book.tap(point)
		return
	var hud = scene.hud
	if not (hud.menu or hud.shop):
		return
	if Rect2(450,35,140,56 if hud.shop else 33).has_point(point):
		_press(KEY_ESCAPE)
		return
	if hud.page:
		hud.page_tap(point)
		return
	if hud.service:
		if Rect2(60,113,200,200).has_point(point):
			hud.cell = floori((point.y-113)/25) * Inventory.PACK_COLS + floori((point.x-60)/25)
			hud.info = ""
			hud.confirm_sale = false
		return
	if not hud.menu:
		if Rect2(74,182,492,42).has_point(point):
			_press(KEY_1)
		elif Rect2(74,232,492,96).has_point(point):
			_press(KEY_2 + floori((point.y - 232) / 32))
		elif Rect2(74,334,492,37).has_point(point):
			_press(KEY_5 if point.x < 324 else KEY_6)
		return
	if not hud.banking and Rect2(60,386,518,29).has_point(point):
		_press(KEY_P if point.x < 330 else KEY_R)
		return
	if not hud.banking and Rect2(273,231,305,69).has_point(point):
		_press(KEY_1 + floori((point.y - 231) / 23))
		return
	var left := 282 if hud.banking and point.x >= 282 else 60
	var columns := Inventory.VAULT_COLS if left == 282 else Inventory.PACK_COLS
	if Rect2(left,113,columns * 25,Inventory.ROWS * 25).has_point(point):
		hud.withdraw = left == 282
		hud.cell = floori((point.y-113)/25) * columns + floori((point.x-left)/25)
		hud.discard_pending = false
		hud.info = ""
