extends "res://scripts/title_art.gd"

const Prologue := preload("res://scripts/prologue.gd")
const Cache := preload("res://scripts/world_cache.gd")
const Journey := preload("res://scripts/journey.gd")
const MINT := Color("86e4cc")
const MUTED := Color("acb2ce")
const OPTIONS := ["New game","Continue","Settings","How to play","Delete save","Vesper Hollow","Quit"]
const DANGER := Color("ff937e")
const SLOT_MENUS := ["new","load","delete"]
const CONFIRM := ["overwrite","erase"]
var prologue: Prologue
var selected_slot := 0
var screen := "splash"
var cursor := 0
var cache: Cache
var slots := []
var last_slot := 0
var folder := ""
var message := ""
var config := ConfigFile.new()
var settings_file := "user://display.cfg"
var motion := true
@onready var audio := get_node("/root/GameSound")


func _layout() -> void:
	position = ((get_viewport_rect().size-size)*0.5).floor()
	queue_redraw()
	if prologue:
		prologue.queue_redraw()


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()
	if not OS.has_feature("web"):
		get_window().min_size = Vector2i(640,480)
	PlaytestControls.display_changed.connect(_display_changed)
	PlaytestControls.display_file = settings_file
	config.load(settings_file)
	audio.set_enabled(config.get_value("audio","enabled",true))
	audio.score("vale")
	motion = config.get_value("display","motion",true)
	if config.has_section_key("display","fullscreen"):
		_display(config.get_value("display","fullscreen",false))
	if cache == null:
		var api := get_node("/root/WorldApi")
		api.campaign = config.get_value("world","hours",false)
		cache = Cache.new(api)
	_scan_slots()
	cursor = 1 if last_slot else 0


const WORLD := Rect2(332,357,264,66)


func _switch_world() -> void:
	cache.api.campaign = not cache.campaign
	config.set_value("world","hours",cache.api.campaign)
	config.save(settings_file)
	cache = Cache.new(cache.api)
	_scan_slots()
	cursor = 1 if last_slot else 0
	message = ""
	queue_redraw()


func _scan_slots() -> void:
	folder = ""
	slots.clear()
	last_slot = 0
	var reader := Journey.new()
	if Cache._valid_id(cache.world_id):
		folder = cache.root.path_join(cache.world_id).path_join("journeys")
		reader.folder = folder
	var active := 1
	if folder and FileAccess.file_exists(folder + "/active"):
		active = FileAccess.get_file_as_string(folder + "/active").to_int()
	for slot in range(1,Journey.SLOTS+1):
		var description := reader.summary(slot) if folder else "New adventure"
		slots.append(description)
		if description.begins_with("Lv ") and (last_slot == 0 or slot == active):
			last_slot = slot


func _display_changed(full: bool) -> void:
	config.set_value("display","fullscreen",full)
	queue_redraw()


func _display(full: bool) -> void:
	if DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		get_window().mode = Window.MODE_FULLSCREEN if full else Window.MODE_WINDOWED


func _process(delta: float) -> void:
	elapsed += delta
	if screen == "splash" and elapsed > 2.1:
		_back()
	if not prologue and (motion or screen == "splash"):
		queue_redraw()


func _rows() -> Array:
	match screen:
		"new","load","delete":
			var rows := []
			for i in slots.size():
				var detail: String = slots[i]
				if screen == "new" and detail != "New adventure":
					detail = "Overwrite     •     " + detail.get_slice("    •",0)
				rows.append("Slot %d     %s" % [i+1,detail])
			return rows + ["Back"]
		"overwrite","erase":
			return ["Cancel",("Overwrite" if screen == "overwrite" else "Delete") + " slot %d" % selected_slot]
		"settings":
			var sound := "Music and effects     " + ("On" if audio.enabled else "Off")
			if OS.has_feature("web"):
				return ["Menu motion     " + ("On" if motion else "Off"), sound, "Back"]
			return ["Display     " + ("Fullscreen" if config.get_value("display","fullscreen",false) else "Windowed"),
				"Menu motion     " + ("On" if motion else "Off"), sound, "Back"]
		"guide": return ["Watch intro","Back"]
	return OPTIONS.slice(0,6) if OS.has_feature("web") else OPTIONS


func _rect(i: int) -> Rect2:
	if screen == "title":
		if i==5:
			return Rect2(332,295,264,49)
		if i==6:
			i = 5
		return Rect2(47,207+i*40,226,34)
	if screen in CONFIRM:
		return Rect2(88,274+i*54,464,44)
	return Rect2(88,331+i*42 if screen == "guide" else 158+i*49,464,39)


func _back() -> void:
	if screen in CONFIRM:
		screen = "new" if screen == "overwrite" else "delete"
		cursor = selected_slot-1
		message = ""
		queue_redraw()
		return
	screen = "title"
	cursor = 1 if last_slot else 0
	message = ""
	queue_redraw()


func tap(point: Vector2) -> void:
	if screen == "title" and WORLD.has_point(point):
		_switch_world()
		return
	if prologue:
		prologue.tap(point)
		return
	if screen == "starting":
		return
	if screen == "splash":
		_back()
		return
	for i in _rows().size():
		if _rect(i).has_point(point):
			cursor = i
			_choose()
			queue_redraw()
			break


func _input(event: InputEvent) -> void:
	if PlaytestControls.display_shortcut(event):
		return
	if prologue or screen == "starting" or (PlaytestControls.touch and event is InputEventMouse):
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	var press: bool = event is InputEventKey and event.pressed and not event.echo
	if screen == "splash":
		if click or press:
			_back()
		return
	if screen == "title" and ((click and WORLD.has_point(event.position-position)) or (press and event.keycode == KEY_TAB)):
		_switch_world()
		return
	if event is InputEventMouseMotion or click:
		for i in _rows().size():
			if _rect(i).has_point(event.position-position):
				cursor = i
				if click:
					_choose()
				queue_redraw()
				return
	if not press:
		return
	match event.keycode:
		KEY_ESCAPE, KEY_BACKSPACE: _back()
		KEY_UP, KEY_W: cursor = posmod(cursor-1,_rows().size())
		KEY_DOWN, KEY_S: cursor = (cursor+1)%_rows().size()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _choose()
	queue_redraw()


func _choose() -> void:
	message = ""
	if screen == "title":
		match cursor:
			0: screen = "new"
			1:
				if not last_slot:
					message = "No saved adventures yet."
					return
				screen = "load"
			2: screen = "settings"
			3: screen = "guide"
			4: screen = "delete"
			5:
				screen = "starting"
				get_tree().change_scene_to_file("res://scenes/vesper.tscn")
				return
			6:
				get_tree().quit()
				return
		cursor = last_slot - 1 if screen == "load" else 0
		if screen == "new":
			cursor = maxi(0,slots.find("New adventure"))
	elif screen in CONFIRM:
		if cursor == 0:
			_back()
		elif screen == "overwrite":
			_launch(selected_slot,true)
		else:
			var storage := Journey.new()
			storage.folder = folder
			var deleted := storage.delete_slot(selected_slot)
			# Removing snapshots via DirAccess doesn't close a FileAccess writer.
			if OS.has_feature("web"):
				JavaScriptBridge.force_fs_sync()
			_scan_slots()
			_back()
			message = ("Slot %d deleted." if deleted else "Could not delete slot %d. Check local storage.") % selected_slot
	elif cursor == _rows().size()-1:
		_back()
	elif screen == "guide":
		prologue = Prologue.new()
		prologue.replay = true
		prologue.campaign = cache.campaign
		prologue.motion = motion
		add_child(prologue)
		await prologue.finished
		prologue.queue_free()
		prologue = null
		queue_redraw()
	elif screen == "settings":
		if cursor == _rows().size()-2:
			audio.set_enabled(not audio.enabled)
			config.set_value("audio","enabled",audio.enabled)
		elif cursor == 0 and not OS.has_feature("web"):
			var full: bool = not config.get_value("display","fullscreen",false)
			config.set_value("display","fullscreen",full)
			_display(full)
		else:
			motion = not motion
			config.set_value("display","motion",motion)
		if config.save(settings_file) != OK:
			message = "Could not save settings."
	else:
		var occupied: bool = slots[cursor] != "New adventure"
		if screen == "delete" and not occupied:
			message = "This slot is already empty."
			return
		if screen == "delete" or (screen == "new" and occupied):
			selected_slot = cursor+1
			screen = "erase" if screen == "delete" else "overwrite"
			cursor = 0
			return
		if screen == "load" and not slots[cursor].begins_with("Lv "):
			message = "Choose a readable save."
			return
		_launch(cursor+1)


func _launch(number: int, overwrite := false) -> void:
	var world = load("res://scenes/world.tscn").instantiate()
	world.requested_slot = number
	world.overwrite_slot = overwrite
	world.cache = cache
	world.menu_motion = motion
	screen = "starting"
	get_tree().change_scene_to_node(world)


func _draw() -> void:
	draw_rect(Rect2(-position,get_viewport_rect().size),NIGHT)
	if screen == "splash":
		hourglass(320,211,4)
		label(320,306,"W O R L D    W A R    T I M E",IVORY,16,true)
		rect(242,332,156,2,Color("383558"))
		rect(242,332,minf(156,elapsed*76),2,GOLD)
		return
	if screen == "starting":
		return
	landscape()
	if screen == "title":
		draw_rect(WORLD,Color("10132bef"))
		draw_rect(WORLD,GOLD,false,1)
		label(464,385,"‹   Broken Hours   ›" if cache.campaign else "‹   Classic   ›",GOLD,20,true)
		label(464,408,("Tap" if PlaytestControls.touch else "Tab")+" to switch   •   Separate saves",IVORY,13,true)
		lettering(48,64,"WORLD",6)
		lettering(48,119,"WAR TIME",5)
		rect(49,177,209,1,Color("ad6a4d"))
		rect(262,175,5,5,GOLD)
		if message:
			label(49,452,message,MUTED,13)
	else:
		rect(58,58,524,364,Color("11152bf9"))
		rect(58,58,524,3,GOLD)
		if screen in CONFIRM:
			var verb := "Overwrite" if screen == "overwrite" else "Delete"
			label(88,109,"%s slot %d?" % [verb,selected_slot],IVORY,25)
			label(88,153,slots[selected_slot-1],GOLD,16)
			label(88,192,"All progress, gear and banked items in this slot",IVORY,16)
			label(88,215,"will be lost permanently. Other slots are safe.",IVORY,16)
			if screen == "overwrite":
				label(88,248,"You’ll start a new adventure at level 1.",MINT,15)
		else:
			label(88,109,{"settings":"Settings","new":"New game","load":"Continue","delete":"Delete save","guide":"How to play"}[screen],IVORY,25)
		if screen in SLOT_MENUS:
			var info := {"new":"Choose a slot to begin or replace an adventure.",
				"load":"Choose an adventure to resume.","delete":"Choose a slot to review before deleting it."}
			label(88,136,info[screen],MUTED,14)
		if message:
			label(88,385,message,GOLD,13)
		if screen == "guide":
			var lines := ["WASD    Move    Shift    Toggle run    Space    Roll    F11    Fullscreen",
				"J / click    Attack or interact    K / right click    Guard",
				"Q    Switch    H    Heal    V    Berry    I    Bag    M    Map    L    Journal",
				"Bag    U Stats    P Skills    G Armor    R Recipes    X Enhance    O Sort",
				"Hit, then tap on each NOW for thrust and spin.",
				"Death resets you to level 1. Only banked items survive.",
				"F   Travel at shrines. Shop   5 Sell   6 Repair. T in Bag saves."]
			if PlaytestControls.touch:
				lines = ["Drag the stick to walk. Push to the rim to sprint.",
					"Strike, then tap on each NOW for thrust and spin.",
					"Use Travel at shrines. Cast and reel by water.",
					"Bag → Stats, Skills, Armor or Enhance.",
					"Guard bites. Roll clear of red circles. Strike on mint.",
					"Death resets you to level 1. Banked items survive.",
					"Sell or repair at a shop. Bag → Title saves before exit."]
			for i in lines.size():
				label(88,143+27*i,lines[i],MINT if i in [2,5] else IVORY,14)
	var rows := _rows()
	for i in rows.size():
		var box := _rect(i)
		var selected := cursor == i
		if screen=="title" and i==5:
			draw_rect(box,Color("224648") if selected else Color("10132bf4"))
			draw_rect(box,GOLD if selected else MINT,false,2 if selected else 1)
			label(464,316,"Vesper Hollow",GOLD,17,true)
			for cx in [369,559]:
				rect(cx-5,309,11,1,GOLD)
				rect(cx,304,1,11,GOLD)
			label(464,335,"Forest combat trial",MINT,12,true)
			continue
		var enabled := not (screen == "title" and i == 1 and last_slot == 0)
		if screen in ["delete","load"] and i < slots.size():
			enabled = slots[i] != "New adventure" if screen == "delete" else slots[i].begins_with("Lv ")
		var danger := (screen in CONFIRM and i == 1) or (screen == "title" and i == 4)
		if screen in CONFIRM:
			draw_rect(box,Color("362032") if danger else Color("1b283c"))
		if selected:
			draw_rect(box,Color("38304a"))
			draw_rect(Rect2(box.position,Vector2(3,box.size.y)),GOLD)
			var mark := box.position+Vector2(17,17)
			draw_colored_polygon(PackedVector2Array([mark+Vector2.UP*5,mark+Vector2.RIGHT*4,
				mark+Vector2.DOWN*5,mark+Vector2.LEFT*4]),GOLD)
		label(int(box.position.x)+35,int(box.position.y)+23,rows[i],
			(DANGER if danger else (GOLD if selected else IVORY)) if enabled else Color("81819a"),16 if screen == "title" else 15)
