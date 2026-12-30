extends RefCounted
## Session-only animation and camera controls. Keep previews off the playfield.
const Knight := preload("res://scripts/knight.gd")
const BODY := preload("res://assets/traveler.glb")
const BACK := Rect2(469,28,119,39)
const VIEW := Rect2(48,107,544,143)
const STEPS := [-5,-1,0,1,5]
const LABELS := ["-0.5","-0.1","Reset","+0.1","+0.5"]
const ZOOM_LABELS := ["-25","-5","Reset","+5","+25","Resume"]
var preview: SubViewport
var models: Array[Knight] = []
var phases := [0.0,0.0]
var zoom_open := false
var focus := 0


func open(hud) -> void:
	focus = 1
	zoom_open = false
	preview = SubViewport.new()
	preview.size = Vector2i(VIEW.size)
	preview.own_world_3d = true
	preview.transparent_bg = true
	preview.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	hud.add_child(preview)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.35
	preview.add_child(camera)
	camera.look_at_from_position(Vector3.ONE*8,Vector3.ZERO)
	var data = hud.world.journey
	for i in 2:
		var anchor := Node3D.new()
		preview.add_child(anchor)
		anchor.position = camera.basis.x * (i-.5) * VIEW.size.x * .5 * camera.size / VIEW.size.y - Vector3.UP*.87
		anchor.rotation.y = PI*.5
		var body := BODY.instantiate()
		body.set_script(Knight)
		anchor.add_child(body)
		body.armor(data)
		models.append(body)
		phases[i] = 0.0
	update(hud,0.0)


func close() -> void:
	preview.queue_free()
	preview = null
	models.clear()
	zoom_open = false


func update(hud, delta: float) -> void:
	if zoom_open:
		return
	var data = hud.world.journey
	for i in 2:
		phases[i] = hud.world.player.advance_stride(phases[i],delta,i==1)
		models[i].pose(phases[i],0,true,i==1,false,false,data.weapon,data.inventory.shield_defense()>0)


# The focus order follows the screen, with one five-button group per gait.
static func rect(index: int) -> Rect2:
	if index == 10:
		return Rect2(50,322,540,48)
	if index == 11:
		return Rect2(366,398,224,45)
	return Rect2(50 + (index/5)*276 + (index%5)*53,253,51,44)


static func zoom_rect(index: int) -> Rect2:
	return Rect2(177+index*68,408,63 if index<5 else 94,46)


func _apply(hud) -> void:
	var player = hud.world.player
	if focus == (5 if zoom_open else 11):
		hud.pause_page = ""
	elif zoom_open:
		hud.world.adjust_camera(STEPS[focus]*5)
	elif focus == 10:
		zoom_open = true
		focus = 2
	else:
		var step: int = STEPS[focus%5]
		if focus < 5:
			player.walk_cadence = _rate(player.walk_cadence,step,player.WALK_CADENCE)
		else:
			player.sprint_cadence = _rate(player.sprint_cadence,step,player.SPRINT_CADENCE)


static func _rate(value: float, step: int, normal: float) -> float:
	return normal if step == 0 else clampi(roundi(value*10)+step,5,120)/10.0


func handle(hud, key: Key) -> void:
	if zoom_open:
		match key:
			KEY_BACKSPACE,KEY_ESCAPE,KEY_Z:
				zoom_open = false
				focus = 10
			KEY_MINUS,KEY_KP_SUBTRACT: hud.world.adjust_camera(-5)
			KEY_PLUS,KEY_EQUAL,KEY_KP_ADD: hud.world.adjust_camera(5)
			KEY_0: hud.world.adjust_camera(0)
			KEY_ENTER,KEY_KP_ENTER,KEY_E: _apply(hud)
			KEY_LEFT,KEY_A,KEY_UP,KEY_W: focus = posmod(focus-1,6)
			KEY_RIGHT,KEY_D,KEY_DOWN,KEY_S: focus = posmod(focus+1,6)
		return
	match key:
		KEY_LEFT,KEY_A: focus = posmod(focus-1,12)
		KEY_RIGHT,KEY_D: focus = posmod(focus+1,12)
		KEY_UP,KEY_W: focus = 11 if focus < 10 else (4 if focus == 10 else 10)
		KEY_DOWN,KEY_S: focus = 10 if focus < 10 else (11 if focus == 10 else 1)
		KEY_ENTER,KEY_KP_ENTER,KEY_E: _apply(hud)
		KEY_Z:
			focus = 10
			_apply(hud)


func tap(hud, point: Vector2) -> void:
	if BACK.has_point(point):
		hud.menu_key(KEY_BACKSPACE)
		return
	for i in (6 if zoom_open else 12):
		var button := zoom_rect(i) if zoom_open else rect(i)
		if button.has_point(point):
			focus = i
			_apply(hud)
			hud.world._status()
			return


func draw(hud) -> void:
	var camera = hud.world.get_node("Camera")
	if zoom_open:
		hud._button(BACK,"‹   Back")
		hud._box(20,398,600,66,hud.INK)
		hud._text(34,425,"Zoom  %d%%" % camera.zoom_percent,hud.PAPER,17)
		hud._text(34,446,"%.1f px/m" % camera.pixels_per_metre,hud.MINT,14)
		for i in 6:
			hud._button(zoom_rect(i),ZOOM_LABELS[i],focus==i)
		return
	var player = hud.world.player
	hud._box(30,15,580,450,hud.INK)
	hud._box(30,15,580,3,hud.GOLD)
	hud._text(50,57,"Development",hud.PAPER,24)
	hud._button(BACK,"‹   Back")
	for i in 2:
		var x := 50+i*276
		hud._box(x,81,264,166,hud.PANEL)
		hud._text(x+14,107,"Walk" if i==0 else "Sprint",hud.PAPER,18)
		var rate: float = player.walk_cadence if i==0 else player.sprint_cadence
		hud._text(x+187,107,"%.1f steps/s" % rate,hud.MINT,16,true)
		hud.draw_set_transform(Vector2(x+132,220),0,Vector2(1,.24))
		hud.draw_circle(Vector2.ZERO,43,Color("101126"))
		hud.draw_set_transform(Vector2.ZERO)
		for c in 5:
			var index := i*5+c
			hud._button(rect(index),LABELS[c],focus==index)
	hud.draw_texture(preview.get_texture(),VIEW.position)
	var zoom := "Camera zoom     %d%%" % camera.zoom_percent
	hud._button(rect(10),zoom if hud.get_node("/root/PlaytestControls").touch else zoom+"     [Z]",focus==10)
	hud._text(50,413,"Cadence only affects animation.",hud.SOFT,14)
	hud._text(50,436,"Changes last for this session.",hud.SOFT,14)
	hud._button(rect(11),"Resume",focus==11)
