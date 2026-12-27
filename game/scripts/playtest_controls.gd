extends Node
## The web shell owns pointers outside the native viewport. The game owns all actions.
const KEYS := {
	"bag": KEY_I, "map": KEY_M, "journal": KEY_L, "swap": KEY_Q, "heal": KEY_H,
	"back": KEY_ESCAPE, "confirm": KEY_ENTER, "drop": KEY_DELETE, "tab": KEY_TAB,
	"title": KEY_T, "craft": KEY_C, "style": KEY_B, "retry": KEY_R,
	"one": KEY_1, "two": KEY_2, "three": KEY_3, "four": KEY_4,
	"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN,
	"plus": KEY_EQUAL, "minus": KEY_MINUS, "center": KEY_SPACE
}
const HELD := ["attack", "guard", "interact", "roll"]
const WALK := ["move_left", "move_right", "move_up", "move_down", "sprint"]
const Inventory := preload("res://scripts/inventory.gd")
var touch := false
var mode := ""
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
	if scene.has_method("enter_arena"):
		if scene.book.visible:
			next = scene.book.mode
		elif scene.atlas.visible:
			next = "map"
		elif scene.hud.menu:
			next = "bank" if scene.hud.banking else "bag"
		elif scene.hud.shop:
			next = "shop"
		elif not scene.started:
			next = "loading"
		elif scene.respawn:
			next = "fallen"
		elif scene.blocked or not scene.problem.is_empty():
			next = "offline"
		else:
			next = "play"
	if mode != next:
		_release()
		mode = next
		bridge.showControls(mode)


func _release() -> void:
	for action in HELD + WALK:
		if Input.is_action_pressed(action):
			Input.action_release(action)


func _command(args: Array) -> void:
	var action := str(args[0])
	if action == "cancel":
		_release()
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
		var key := InputEventKey.new()
		key.keycode = KEYS[action]
		key.pressed = true
		get_tree().root.push_input(key)
		key.pressed = false
		get_tree().root.push_input(key)


func _input(event: InputEvent) -> void:
	if not touch:
		return
	var scene = get_tree().current_scene
	if not scene or not scene.is_node_ready() or not scene.has_method("enter_arena"):
		return
	if event is InputEventScreenDrag and scene.atlas.visible:
		scene.atlas._pan(-event.relative)
	if not event is InputEventScreenTouch or not event.pressed or not scene.hud.menu:
		return
	var point: Vector2 = event.position
	var hud = scene.hud
	var left := 282 if hud.banking and point.x >= 282 else 60
	var columns := Inventory.VAULT_COLS if left == 282 else Inventory.PACK_COLS
	if Rect2(left,113,columns * 25,Inventory.ROWS * 25).has_point(point):
		hud.withdraw = left == 282
		hud.cell = floori((point.y-113)/25) * columns + floori((point.x-left)/25)
		hud.discard_pending = false
		hud.info = ""
