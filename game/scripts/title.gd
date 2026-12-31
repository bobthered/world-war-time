extends "res://scripts/title_art.gd"

const Prologue := preload("res://scripts/prologue.gd")
const Cache := preload("res://scripts/world_cache.gd")
const Journey := preload("res://scripts/journey.gd")
const MINT := Color("86e4cc")
const MUTED := Color("acb2ce")
const OPTIONS := ["New game","Continue","Settings","How to play","Delete save"]
const DANGER := Color("ff937e")
const SLOT_MENUS := ["new","load","delete"]
const CONFIRM := ["overwrite","erase"]
var prologue: Prologue
var selected_slot := 0
var screen := "splash"
var cursor := 0
var cache: Cache
var saved_worlds: Array[String] = []
var world_index := 0
var checking_world := false
var development := false
var reviewed_world := ""
var reviewed_count := 0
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
	development = OS.is_debug_build()
	if OS.has_feature("web"):
		# The owner-only bridge keeps the LAN key server-side.
		var browser := JavaScriptBridge.get_interface("window")
		var key := str(browser.location.pathname).get_slice("/",1)
		var private_link := key.length() == 36 and key.replace("-","").is_valid_hex_number(false)
		development = private_link or browser.wwtDevelopment == true
	if cache == null:
		cache = Cache.new(get_node("/root/WorldApi"))
	_find_worlds()
	cursor = 1 if last_slot else 0


func _find_worlds() -> void:
	saved_worlds.assign([cache.world_id])
	if DirAccess.dir_exists_absolute(cache.root):
		for id in DirAccess.get_directories_at(cache.root):
			if id == cache.world_id or not Cache._valid_id(id):
				continue
			var reader := Journey.new()
			reader.folder = cache.root.path_join(id).path_join("journeys")
			for slot in range(1,Journey.SLOTS+1):
				if reader.summary(slot) != "New adventure":
					saved_worlds.append(id)
					break
	world_index = 0
	_scan_slots()


func _scan_slots() -> void:
	slots.clear()
	last_slot = 0
	var reader := Journey.new()
	folder = ""
	if Cache._valid_id(saved_worlds[world_index]):
		folder = cache.root.path_join(saved_worlds[world_index]).path_join("journeys")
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
			if screen != "new" and saved_worlds.size() > 1:
				var target := (world_index + 1) % saved_worlds.size()
				rows.append("Current world" if target == 0 else "Previous world   %s   (cached)" % saved_worlds[target].left(8))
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
		"development": return ["Reset server sectors","Back"]
		"reset": return ["Cancel","Reset all server sectors"]
	var main := OPTIONS.duplicate()
	if development:
		main.append("Development")
	if not OS.has_feature("web"):
		main.append("Quit")
	return main


func _rect(i: int) -> Rect2:
	if screen == "title":
		if development and not OS.has_feature("web"):
			return Rect2(47,207+i*37,226,34)
		return Rect2(47,207+i*40,226,34)
	if screen in ["development","reset"]:
		return Rect2(88,249+i*58,464,44)
	if screen in CONFIRM:
		return Rect2(88,274+i*54,464,44)
	return Rect2(88,331+i*42 if screen == "guide" else 158+i*49,464,39)


func _back() -> void:
	if screen == "reset":
		screen = "development"
		cursor = 0
		reviewed_world = ""
		message = ""
		queue_redraw()
		return
	if screen in CONFIRM:
		screen = "new" if screen == "overwrite" else "delete"
		cursor = selected_slot-1
		message = ""
		queue_redraw()
		return
	if world_index != 0:
		_find_worlds()
	screen = "title"
	cursor = 1 if last_slot else 0
	message = ""
	queue_redraw()


func tap(point: Vector2) -> void:
	if prologue:
		prologue.tap(point)
		return
	if checking_world or screen == "starting":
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
	if checking_world or prologue or screen == "starting" or (PlaytestControls.touch and event is InputEventMouse):
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	var press: bool = event is InputEventKey and event.pressed and not event.echo
	if screen == "splash":
		if click or press:
			_back()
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
	if checking_world:
		return
	message = ""
	if screen == "title":
		match cursor:
			0:
				checking_world = true
				message = "Checking the server world..."
				queue_redraw()
				var selected := await cache.select_server_world()
				checking_world = false
				if not is_inside_tree():
					return
				queue_redraw()
				if not selected:
					message = "Cannot open the server world. Check your connection and storage."
					return
				_find_worlds()
				message = ""
				screen = "new"
			1:
				if not last_slot and saved_worlds.size() > 1:
					world_index = 1
					_scan_slots()
				if not last_slot and saved_worlds.size() == 1:
					message = "No saved adventures yet."
					return
				screen = "load"
			2: screen = "settings"
			3: screen = "guide"
			4: screen = "delete"
			5,6:
				if _rows()[cursor] == "Quit":
					get_tree().quit()
					return
				screen = "development"
		cursor = maxi(0,last_slot - 1) if screen == "load" else 0
		if screen == "new":
			cursor = maxi(0,slots.find("New adventure"))
	elif screen == "development":
		if cursor == 0:
			await _server_reset(false)
		else:
			_back()
	elif screen == "reset":
		if cursor == 0:
			_back()
		else:
			await _server_reset(true)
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
	elif screen in ["load","delete"] and cursor == Journey.SLOTS:
		world_index = (world_index+1) % saved_worlds.size()
		_scan_slots()
		cursor = maxi(0,last_slot-1)
	elif screen == "guide":
		prologue = Prologue.new()
		prologue.replay = true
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


func _server_reset(confirm: bool) -> void:
	if not development or checking_world or (confirm and not Cache._valid_id(reviewed_world)):
		return
	checking_world = true
	message = "Resetting sectors..." if confirm else "Checking the active world..."
	queue_redraw()
	var result: Dictionary
	if confirm:
		result = await cache.api.reset_world(reviewed_world)
	else:
		result = await cache.api.preview_reset()
	checking_world = false
	if not is_inside_tree():
		return
	queue_redraw()
	cursor = 0
	screen = "development"
	var expected := reviewed_world
	reviewed_world = ""
	if not result.ok:
		message = "Cannot reach the development server. Check the connection."
		if result.get("status") == 409:
			message = "The server world changed. Review it again before resetting."
		elif result.get("status") == 403:
			message = "Reset blocked (403). The server world has not changed."
		elif confirm:
			message = "Reset unconfirmed. Check the active world before retrying."
		return
	var data: Dictionary = result.data
	if confirm:
		if data.get("worldId") == expected or not cache.adopt_world(data):
			message = "Cannot select the new world. Reconnect before New game."
			return
		if OS.has_feature("web"):
			JavaScriptBridge.force_fs_sync()
		_find_worlds()
		_back()
		message = "World %s ready. Choose New game." % cache.world_id.left(8)
		return
	if data.get("recipes") == 0:
		message = "No server sectors to reset. Choose New game to generate them."
		return
	if data.get("schemaVersion") != 1 or not data.get("worldId") is String \
			or not Cache._valid_id(data.worldId) or int(data.get("recipes",-1)) < 1:
		message = "Cannot verify the active world."
		return
	reviewed_world = data.worldId
	reviewed_count = int(data.recipes)
	screen = "reset"
	message = ""


func _launch(number: int, overwrite := false) -> void:
	var world = load("res://scenes/world.tscn").instantiate()
	world.requested_slot = number
	world.overwrite_slot = overwrite
	world.cache = cache
	if world_index != 0:
		world.cache = Cache.new(cache.api,cache.root.get_base_dir())
		world.cache.world_id = saved_worlds[world_index]
		world.cache.error = ""
		world.cache.archived = true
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
		lettering(48,64,"WORLD",6)
		lettering(48,119,"WAR TIME",5)
		rect(49,177,209,1,Color("ad6a4d"))
		rect(262,175,5,5,GOLD)
		if message:
			label(49,475 if development and not OS.has_feature("web") else 459,message,MUTED,13)
	else:
		rect(58,58,524,364,Color("11152bf9"))
		rect(58,58,524,3,GOLD)
		if screen in ["development","reset"]:
			var confirm := screen == "reset"
			label(88,109,"Reset server sectors?" if confirm else "Development",IVORY,25)
			if confirm:
				var unit := "sector" if reviewed_count == 1 else "sectors"
				label(88,149,"World %s   •   %d %s" % [reviewed_world.left(8),reviewed_count,unit],GOLD,17)
				label(88,182,"This clears the active map for everyone.",IVORY,16)
				label(88,207,"Old saves can only explore their cached sectors.",IVORY,16)
			else:
				label(88,149,"Start a fresh world for testing.",GOLD,17)
				label(88,182,"Review the active server map before clearing it.",IVORY,16)
				label(88,207,"Saves, vaults and downloaded areas stay on this device.",MUTED,15)
		elif screen in CONFIRM:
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
			if world_index != 0:
				info[screen] = "Previous world %s. Only cached sectors are available." % saved_worlds[world_index].left(8)
			label(88,136,info[screen],MUTED,14)
		if message:
			label(88,413 if _rows().size() > 4 else 385,message,GOLD,13)
		if screen == "guide":
			var lines := ["WASD    Move    Shift    Toggle run    Space    Roll    F11    Fullscreen",
				"J / click    Attack or interact    K / right click    Guard",
				"Q    Switch    H    Heal    V    Berry    I    Bag    M    Map    L    Journal",
				"Bag    U Stats    P Skills    G Armor    R Recipes    X Enhance    O Sort",
				"Hit, then tap on each NOW for thrust and spin.",
				"Death resets you to level 1. Only banked items survive.",
				"F   Travel at shrines. Shop 5 Sell. Smith 4 Repair. T in Bag saves."]
			if PlaytestControls.touch:
				lines = ["Drag the stick to walk. Push to the rim to sprint.",
					"Strike, then tap on each NOW for thrust and spin.",
					"Travel at shrines. Earn a pole from Robin.",
					"Bag → Stats, Skills, Armor or Enhance.",
					"Guard bites. Roll clear of red circles. Strike on mint.",
					"Death resets you to level 1. Banked items survive.",
					"Sell at shops. Repair at a smithy. Bag → Title saves before exit."]
			lines.append("Time Veils open at the next sector’s level. Earn XP from quests and kills.")
			for i in lines.size():
				label(88,143+27*i,lines[i],MINT if i in [2,5] else IVORY,14)
	var rows := _rows()
	for i in rows.size():
		var box := _rect(i)
		var selected := cursor == i
		var enabled := not (screen == "title" and i == 1 and last_slot == 0 and saved_worlds.size() == 1)
		if screen in ["delete","load"] and i < slots.size():
			enabled = slots[i] != "New adventure" if screen == "delete" else slots[i].begins_with("Lv ")
		var danger := ((screen in CONFIRM or screen == "reset") and i == 1) or (screen == "title" and i == 4)
		if screen in CONFIRM or screen in ["development","reset"]:
			draw_rect(box,Color("362032") if danger else Color("1b283c"))
		if selected:
			draw_rect(box,Color("38304a"))
			draw_rect(Rect2(box.position,Vector2(3,box.size.y)),GOLD)
			var marker := box.position + Vector2(17,box.size.y*.5)
			draw_colored_polygon(PackedVector2Array([marker+Vector2.UP*4,marker+Vector2.RIGHT*4,
				marker+Vector2.DOWN*4,marker+Vector2.LEFT*4]),GOLD)
		label(int(box.position.x)+35,int(box.position.y)+23,rows[i],
			(DANGER if danger else (GOLD if selected else IVORY)) if enabled else Color("81819a"),16 if screen == "title" else 15)
