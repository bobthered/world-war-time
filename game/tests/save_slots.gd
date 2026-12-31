extends SceneTree
## Desktop inputs and snapshot recovery, confined to a fresh test directory.
const Journey := preload("res://scripts/journey.gd")
const Cache := preload("res://scripts/world_cache.gd")
var failed := false
var title
var cache: Cache
var folder: String


class Local extends Node:
	var server := ""
	var changes := 0
	var count := 12

	func preview_reset() -> Dictionary:
		if server.is_empty():
			return {"ok":false}
		return {"ok":true,"data":{"schemaVersion":1,"worldId":server,"recipes":count}}

	func reset_world(expected: String) -> Dictionary:
		if expected != server:
			return {"ok":false,"status":409}
		server = "ad48c290-fe98-4bce-ac8b-41dad633a42e"
		changes += 1
		count = 0
		return get_world()

	func get_world() -> Dictionary:
		if server.is_empty():
			return {"ok":false}
		return {"ok":true,"data":{"schemaVersion":1,"boundaryVersion":"discovery-sites-v1","worldId":server}}

	func get_base_url() -> String:
		return "test://slots"


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failed = true


func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless" or "--capture" not in OS.get_cmdline_user_args():
		return
	await create_timer(0.52).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/"+name+".png")


func run() -> void:
	var legacy := Journey.Inventory.new()
	check(legacy.restore({"version":1,"weapon":1,"ranks":[1,2],
			"bag":{"Wood":1,"Herbs":0,"Shells":0,"Coins":0}}) and
			legacy.held().kind=="Axe" and legacy.held().rank==2 and legacy.pack[0].kind=="Sword",
			"Pre-grid save lost its original weapons")
	var local := Local.new()
	root.add_child(local)
	cache = Cache.new(local,"user://tests/slots-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	cache.world_id = "c5c7aea2-10fc-44fb-a127-15226c0bb14f"
	folder = cache.root.path_join(cache.world_id).path_join("journeys")
	var active := folder.path_join("active")
	var recipe := cache.recipe_path(Vector2i.ZERO)
	var asset := cache.asset_path("bank")
	for name in [recipe,asset]:
		check(cache._write(name,"fixture".to_utf8_buffer()),"Cache fixture")
	var old := Journey.new()
	check(old.open(folder,1),"Open empty slot")
	old.inventory.exchange({},{"Wood":2})
	old.inventory.transfer(0,false)
	old.changes["oak"] = true
	old.story.tier = 3
	old.anchor = Vector2i(64,32)
	check(old.save() and old.save() and old.save(),"Create both backups")
	var other := Journey.new()
	check(other.open(folder,2) and other.save() and other.save(),"Second save")
	var safe := FileAccess.get_file_as_bytes(other._path(2,1))
	for i in 2:
		check(cache._write(old._path(3,i),"broken".to_utf8_buffer()),"Damaged save fixture")
	check(cache._write(active,"1".to_utf8_buffer()),"Write active marker")
	check(not old.delete_slot(0) and not old.delete_slot(4) and not Journey.new().delete_slot(1),"Invalid deletion")
	title = load("res://scenes/title.tscn").instantiate()
	title.cache = cache
	title.settings_file = folder.path_join("display.cfg")
	root.add_child(title)
	current_scene = title
	press(KEY_F11)
	await process_frame
	var stored := ConfigFile.new()
	check(title.screen == "splash" and stored.load(title.settings_file) == OK and stored.get_value("display","fullscreen",false),
		"F11 must toggle and save fullscreen without dismissing the splash")
	var shortcut := InputEventKey.new()
	shortcut.keycode = KEY_ENTER
	shortcut.alt_pressed = true
	shortcut.pressed = true
	root.push_input(shortcut)
	shortcut.pressed = false
	root.push_input(shortcut)
	await process_frame
	check(title.screen == "splash" and not title.config.get_value("display","fullscreen",true),
		"Alt+Enter must return to the window without selecting a menu item")
	press(KEY_SPACE)
	await capture("title-full")
	check(title.last_slot == 1 and title.slots[2] == "Unreadable save","Slot list")
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_ENTER)
	check(title.screen == "guide","Open guide")
	press(KEY_ENTER)
	for i in 4:
		check(title.prologue and title.prologue.card == i,"Replay card %d" % i)
		await capture("story%d" % i)
		press(KEY_ENTER)
	check(not title.prologue and title.screen == "guide","Preview should return to guide")
	press(KEY_ESCAPE)
	title.tap(Vector2(132,380))
	title.tap(Vector2(230,174))
	check(title.screen == "erase" and title.cursor == 0,"Delete should default to cancel")
	await capture("delete-slot")
	press(KEY_ENTER)
	check(title.screen == "delete" and old._read(1).history.tier == 3,"Cancel lost progress")
	title.tap(Vector2(202,272))
	press(KEY_DOWN)
	press(KEY_ENTER)
	check(title.slots[2] == "New adventure" and title.last_slot == 1,"Delete unreadable slot")
	check(FileAccess.get_file_as_string(active) == "1","Inactive deletion changed active marker")
	for i in 2:
		check(not FileAccess.file_exists(old._path(3,i)),"Deleted snapshot still present")
	press(KEY_ESCAPE)
	title.tap(Vector2(122,223))
	await capture("choose-slot")
	title.tap(Vector2(212,174))
	check(title.screen == "overwrite" and title.cursor == 0,"Overwrite should default to cancel")
	await capture("overwrite-slot")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	var reset := Journey.new()
	check(reset.open(folder,1,true) and reset.revision == 0,"Prepare overwrite")
	check(old._read(1).history.tier == 3,"Replaced before first save")
	reset.anchor = Vector2i(384,384)
	reset.offset = Vector2(16,-10)
	check(reset.save() and reset.revision == 5,"Replace both copies")
	# Lose the newest copy. Recovery must still be a fresh adventure.
	check(cache._write(reset._path(1,1),"broken".to_utf8_buffer()),"Damage newest snapshot")
	var recovered := Journey.new()
	check(recovered.open(folder,1) and recovered.revision == 4,"Fallback revision")
	check(recovered.changes.is_empty() and recovered.story.tier == 1 and recovered.level == 1 and recovered.inventory.vault.count(null) == 96 and recovered.anchor == reset.anchor,"Recovered old contents")
	title.tap(Vector2(132,380))
	title.tap(Vector2(240,174))
	title.tap(Vector2(240,350))
	check(title.last_slot == 2 and title.slots[0] == "New adventure" and not FileAccess.file_exists(active),"Deleted active slot")
	check(FileAccess.get_file_as_bytes(other._path(2,1)) == safe and other._read(2).revision == 2,"Modified second timeline")
	press(KEY_ESCAPE)
	press(KEY_ENTER)
	check(title.cursor == 1 and title.screen == "load","Continue did not select remaining slot")
	press(KEY_ESCAPE)
	title.tap(Vector2(132,380))
	title.tap(Vector2(204,221))
	title.tap(Vector2(240,350))
	check(title.last_slot == 0 and title.slots.count("New adventure") == 3,"Delete last save")
	for name in [recipe,asset]:
		check(FileAccess.get_file_as_string(name) == "fixture","Shared file changed")
	# Rotate only the server world. The same numbered slots in the two worlds
	# must remain independent, even after a restart and a menu cancellation.
	press(KEY_ESCAPE)
	var previous := cache.world_id
	check(old.save() and cache._write(cache.root+"/identity",previous.to_utf8_buffer()),"Archived save fixture")
	cache.recipes[Vector2i.ZERO] = {"worldId":previous}
	cache.bosses[1] = {"worldId":previous}
	local.server = "invalid"
	title.tap(Vector2(120,220))
	check(title.screen=="title" and cache.world_id==previous and cache.recipes.size()==1,"Accepted invalid world")
	local.server = "1c12eac5-fc14-4fca-96dc-f9a487848880"
	title.tap(Vector2(120,220))
	check(title.screen=="new" and title.slots.count("New adventure")==3 and cache.world_id==local.server,"New game ignored reset")
	check(cache.recipes.is_empty() and cache.bosses.is_empty() and Cache.new(local,cache.root.get_base_dir()).world_id==local.server,"Stale cache after reset")
	check(title.folder!=folder and old._read(1).history.tier==3 and FileAccess.get_file_as_string(recipe)=="fixture","Reset touched old data")
	press(KEY_ESCAPE)
	title.tap(Vector2(120,260))
	check(title.screen=="load" and title.world_index==1 and title.folder==folder and title.last_slot==1,"Continue lost archived world")
	press(KEY_ESCAPE)
	var current := Journey.new()
	check(current.open(title.folder,1) and current.save(),"Same slot in new world")
	title._find_worlds()
	title.tap(Vector2(120,260))
	check(title.world_index==0 and title.last_slot==1,"Current save not visible")
	title.tap(Vector2(210,322))
	check(title.world_index==1 and title.folder==folder,"Previous world unavailable")
	title.tap(Vector2(210,322))
	check(title.world_index==0 and current._read(1).history.tier==1,"Current world changed")
	press(KEY_ESCAPE)
	var second := cache.world_id
	local.server = ""
	title.tap(Vector2(135,422))
	check(title.screen=="development","Missing development menu")
	press(KEY_ENTER)
	check(title.screen=="development" and title.message and cache.world_id==second,"Offline reset")
	local.server = second
	press(KEY_ENTER)
	check(title.screen=="reset" and title.cursor==0 and title.reviewed_count==12,"Reset preview")
	await capture("reset-review")
	press(KEY_ENTER)
	check(title.screen=="development" and local.changes==0,"Enter must cancel by default")
	title.tap(Vector2(135,264))
	local.server = previous
	title.tap(Vector2(135,327))
	check(title.screen=="development" and local.changes==0 and cache.world_id==second,"Stale confirmation")
	local.server = second
	title.tap(Vector2(135,264))
	press(KEY_DOWN)
	press(KEY_ENTER)
	check(title.screen=="title" and local.changes==1 and cache.world_id==local.server,"Reset action")
	check(title.saved_worlds.size()==3 and title.last_slot==0 and Cache.new(local,cache.root.get_base_dir()).world_id==local.server,"New world identity")
	check(old._read(1).history.tier==3 and current._read(1).history.tier==1,"Reset damaged saved journeys")
	title.tap(Vector2(135,422))
	press(KEY_ENTER)
	check(title.screen=="development" and title.message and local.changes==1,"Empty server reset")
	press(KEY_ESCAPE)
	title.development = false
	check(not title._rows().has("Development") and title._rows().back()=="Quit","Release menu")
	if not failed:
		print("PASS: development preview, cancel, connection loss, stale confirmation, reset and older saves")
		print("PASS: world rotation, new and archived saves and invalid identity protection")
		print("PASS: intro replay, slot isolation, damaged saves, cancel, dual-copy replacement, recovery, active fallback and last deletion")
	title.queue_free()
	for voice in root.get_node("GameSound").music:
		voice.stop()
	await process_frame
	quit(1 if failed else 0)
