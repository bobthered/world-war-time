extends "res://scripts/title_art.gd"

const Cache := preload("res://scripts/world_cache.gd")
const Journey := preload("res://scripts/journey.gd")
const MINT := Color("86e4cc")
const MUTED := Color("acb2ce")
const OPTIONS := ["New game","Continue","Settings","How to play","Quit"]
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


func _ready() -> void:
	if not OS.has_feature("web"):
		get_window().min_size = Vector2i(640,480)
	config.load(settings_file)
	audio.set_enabled(config.get_value("audio","enabled",true))
	audio.score("vale")
	motion = config.get_value("display","motion",true)
	if config.has_section_key("display","fullscreen"):
		_display(config.get_value("display","fullscreen",false))
	if cache == null:
		cache = Cache.new(get_node("/root/WorldApi"))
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
	cursor = 1 if last_slot else 0


func _display(full: bool) -> void:
	if DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		get_window().mode = Window.MODE_FULLSCREEN if full else Window.MODE_WINDOWED


func _process(delta: float) -> void:
	elapsed += delta
	if screen == "splash" and elapsed > 2.1:
		_back()
	if motion or screen == "splash":
		queue_redraw()


func _rows() -> Array:
	match screen:
		"new","load":
			var rows := []
			for i in slots.size():
				rows.append("Slot %d     %s" % [i+1,slots[i]])
			return rows + ["Back"]
		"settings":
			var sound := "Music and effects     " + ("On" if audio.enabled else "Off")
			if OS.has_feature("web"):
				return ["Menu motion     " + ("On" if motion else "Off"), sound, "Back"]
			return ["Display     " + ("Fullscreen" if config.get_value("display","fullscreen",false) else "Windowed"),
				"Menu motion     " + ("On" if motion else "Off"), sound, "Back"]
		"guide": return ["Back"]
	return OPTIONS.slice(0,4) if OS.has_feature("web") else OPTIONS


func _rect(i: int) -> Rect2:
	if screen == "title":
		return Rect2(47,207+i*40,226,34)
	return Rect2(88,356 if screen == "guide" else 158+i*49,464,39)


func _back() -> void:
	screen = "title"
	cursor = 1 if last_slot else 0
	message = ""
	queue_redraw()


func tap(point: Vector2) -> void:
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
	if screen == "starting" or (PlaytestControls.touch and event is InputEventMouse):
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	var press: bool = event is InputEventKey and event.pressed and not event.echo
	if screen == "splash":
		if click or press:
			_back()
		return
	if event is InputEventMouseMotion or click:
		for i in _rows().size():
			if _rect(i).has_point(event.position):
				cursor = i
				if click:
					_choose()
				queue_redraw()
				return
	if not press:
		return
	match event.keycode:
		KEY_ESCAPE: _back()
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
			4:
				get_tree().quit()
				return
		cursor = last_slot - 1 if screen == "load" else 0
		if screen == "new":
			cursor = maxi(0,slots.find("New adventure"))
	elif cursor == _rows().size()-1:
		_back()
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
		if screen == "new" and slots[cursor] != "New adventure":
			message = "Choose an empty slot. Existing saves are protected."
			return
		if screen == "load" and not slots[cursor].begins_with("Lv "):
			message = "Choose a readable save."
			return
		var world = load("res://scenes/world.tscn").instantiate()
		world.requested_slot = cursor+1
		world.cache = cache
		screen = "starting"
		get_tree().change_scene_to_node(world)


func _draw() -> void:
	rect(0,0,640,480,NIGHT)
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
		lettering(48,64,"WORLD",6)
		lettering(48,119,"WAR TIME",5)
		rect(49,177,209,1,Color("ad6a4d"))
		rect(262,175,5,5,GOLD)
		var prompt := "Tap an option to begin" if PlaytestControls.touch else "↑ ↓   Choose      Enter   Select"
		label(49,437,message if message else prompt,MUTED,13)
	else:
		rect(58,58,524,364,Color("11152bf9"))
		rect(58,58,524,3,GOLD)
		label(88,109,{"settings":"Settings","new":"New game","load":"Continue","guide":"How to play"}[screen],IVORY,25)
		label(88,385 if screen != "guide" else 343,message,GOLD,13)
		if screen == "guide":
			var lines := ["WASD / arrows    Walk      Shift    Sprint      Space    Dodge",
				"J or click    Attack, gather, chop or talk     K    Guard",
				"Q    Switch    H    Heal    I    Bag    M    Map    L    Journal",
				"In Bag, C makes a vest from 3 wood and 2 shells.",
				"Roll away from red rings. Strike when OPEN appears.",
				"Death resets you to level 1. Only banked items survive.",
				"Visit an outfitter to sell (5) or repair (6). T in Bag saves."]
			if PlaytestControls.touch:
				lines = ["Drag the stick to walk. Push to the rim to sprint.",
					"Face a foe and tap Strike. Hold Guard or tap Roll.",
					"Strike changes to Talk, Gather, Chop or Open nearby.",
					"Bag → Craft makes a vest from 3 wood and 2 shells.",
					"Track quests in Journal. Strike when OPEN appears.",
					"Death resets you to level 1. Banked items survive.",
					"Sell or repair at a shop. Bag → Title saves before exit."]
			for i in lines.size():
				label(88,149+27*i,lines[i],MINT if i in [2,5] else IVORY,14)
	var rows := _rows()
	for i in rows.size():
		var box := _rect(i)
		var selected := cursor == i
		var enabled := not (screen == "title" and i == 1 and last_slot == 0)
		if screen in ["new","load"] and i < slots.size():
			enabled = slots[i] == "New adventure" if screen == "new" else slots[i].begins_with("Lv ")
		if selected:
			draw_rect(box,Color("38304a"))
			draw_rect(Rect2(box.position,Vector2(3,box.size.y)),GOLD)
			label(int(box.position.x)+13,int(box.position.y)+22,"◆",GOLD,11)
		label(int(box.position.x)+35,int(box.position.y)+23,rows[i],
			(GOLD if selected else IVORY) if enabled else Color("81819a"),16 if screen == "title" else 15)
