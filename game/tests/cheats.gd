extends SceneTree
## Fully isolated session. The only acquisitions go to a disposable demo.
const World := preload("res://scripts/world.gd")
const DEMO := "http://127.0.0.1:43128"
var game: World


func _initialize() -> void:
	run.call_deferred()
	watchdog.call_deferred()


func watchdog() -> void:
	await create_timer(60).timeout
	push_error("Cheat test timed out")
	quit(1)


func loaded() -> void:
	for i in 900:
		await process_frame
		if game.started and not game.busy and not game.pending:
			break
	assert(game.started and not game.busy and not game.problem)


func tap(r: int, c: int) -> void:
	assert(game.paused and game.hud.pause_page=="cheats")
	assert(game.tap_game(game.journey.cheats.rect(r,c).get_center()))


func check_overlay() -> void:
	var original := root.size
	for display in [Vector2i(1280,960),Vector2i(1920,1080)]:
		root.size = display
		await process_frame
		await process_frame
		var extent := Vector2i(640 if display.x == 1280 else 853,480)
		assert(root.size == display and game.pixels.size == extent)
		assert(game.hud.get_viewport() == root and game.camera.get_viewport() == game.pixels)
		assert(game.get_node("Pixels/Daylight").size == Vector2(extent))
		assert(game.get_node("WorldImage").size == Vector2(extent))
		assert(game.get_node("Interface").offset == ((Vector2(extent) - Vector2(640,480))*0.5).floor())
		if game.outlines:
			assert(game.outlines.size == extent)
		# Push a display-space event through the window's real coordinate mapping.
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		var layout: Vector2 = game.get_node("Interface").offset
		assert(absf(game.hud.MENU_BUTTON.end.x+layout.x-extent.x)<12)
		click.position = (game.hud.MENU_BUTTON.get_center()+layout)*(display.y/480.0)
		click.pressed = true
		root.push_input(click)
		assert(game.hud.pause_page == "pause")
		click.pressed = false
		root.push_input(click)
		game._command(KEY_BACKSPACE)
		assert(not game.paused)
		for page in ["stats","skills"]:
			var button: Rect2 = game.hud.stat_button if page=="stats" else game.hud.skill_button
			click.position = (button.get_center()+layout)*(display.y/480.0)
			click.pressed = true
			root.push_input(click)
			assert(game.hud.menu and game.hud.page==page)
			click.pressed = false
			root.push_input(click)
			game._command(KEY_BACKSPACE)
			game._command(KEY_BACKSPACE)
			assert(not game.paused)
	root.size = original
	await process_frame
	print("PASS native HUD, pixel world and menu clicks at 4:3 and 16:9")


func run() -> void:
	var api := root.get_node("WorldApi")
	if api.get_base_url()!=DEMO:
		quit(2)
		return
	game = load("res://scenes/world.tscn").instantiate()
	var directory := "user://tests/cheats-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	game.cache = World.Cache.new(api,directory)
	root.add_child(game)
	await loaded()
	await check_overlay()
	var data := game.journey
	var p = game.player
	var test := data.cheats
	var path := data.folder
	var rev := data.revision
	game._command(KEY_F3)
	assert(game.paused and not p.controls_enabled)
	game._command(KEY_BACKSPACE)
	assert(game.hud.pause_page=="pause")
	game._command(KEY_BACKSPACE)
	assert(not test.active() and data.revision==rev and not game.paused)
	var camera = game.camera
	var dev = game.hud.development
	var where := game.player.position
	# A foreground nameplate must yield to the player, then return.
	var label := World.People.WorldLabel.new("Mira",3.0,Color.WHITE)
	game.add_child(label)
	label.global_position = where + Vector3.UP + camera.global_basis.z * 4
	game._nearest()
	assert(not label.visible)
	label.global_position += camera.global_basis.x * 7
	game._nearest()
	assert(label.visible)
	label.free()
	game.tap_game(game.hud.MENU_BUTTON.get_center())
	game.tap_game(game.hud._menu_rect(game.hud.MENU_ITEMS.find("Development")).get_center())
	assert(game.paused and game.hud.pause_page=="development" and not p.controls_enabled)
	assert(p.walk_cadence==3.6 and p.sprint_cadence==5.6)
	assert(dev.models.size()==2 and dev.models[0]!=p.model and not dev.models[0].sword.visible)
	var leg: Vector3 = dev.models[0].feet[0].position
	dev.update(game.hud,.1)
	assert(dev.models[0].feet[0].position!=leg and is_equal_approx(dev.phases[0],PI*.36))
	assert(is_equal_approx(dev.phases[1],PI*.56))
	game._command(KEY_ENTER)
	assert(p.walk_cadence==3.5 and p.sprint_cadence==5.6)
	game.tap_game(dev.rect(5).get_center())
	assert(p.walk_cadence==3.5 and p.sprint_cadence==5.1)
	for i in 20:
		game.tap_game(dev.rect(0).get_center())
		game.tap_game(dev.rect(9).get_center())
	assert(p.walk_cadence==.5 and p.sprint_cadence==12.0)
	game.tap_game(dev.rect(2).get_center())
	assert(p.walk_cadence==3.6 and p.sprint_cadence==12)
	game.tap_game(dev.rect(7).get_center())
	assert(p.sprint_cadence==5.6)
	game._command(KEY_Z)
	assert(dev.zoom_open and game.paused)
	game.tap_game(dev.BACK.get_center())
	assert(not dev.zoom_open and game.hud.pause_page=="development")
	game._command(KEY_BACKSPACE)
	assert(game.hud.pause_page=="pause" and dev.preview==null)
	game._command(KEY_BACKSPACE)
	assert(not game.paused and p.position==where and not test.active() and data.revision==rev)
	game._command(KEY_F4)
	game.tap_game(dev.rect(10).get_center())
	assert(dev.zoom_open and game.paused)
	game.tap_game(dev.zoom_rect(4).get_center())
	game._command(KEY_EQUAL)
	assert(camera.zoom_percent==130 and is_equal_approx(camera.size,480.0/27.3))
	game.tap_game(dev.zoom_rect(5).get_center())
	assert(not test.active() and data.revision==rev and not game.paused)
	game._command(KEY_MINUS)
	assert(camera.zoom_percent==125)
	game._command(KEY_M)
	game._command(KEY_MINUS)
	assert(camera.zoom_percent==125)
	game._command(KEY_M)
	game.adjust_camera(-500)
	assert(camera.zoom_percent==65 and game.render_radius==2)
	camera.set_indoor(true)
	assert(is_equal_approx(camera.pixels_per_metre,camera.outdoor_density))
	camera.set_indoor(false)
	game.adjust_camera(500)
	assert(camera.zoom_percent==400 and game.render_radius==2)
	game._command(KEY_0)
	assert(camera.zoom_percent==100 and is_equal_approx(camera.size,480.0/21.0))
	assert(not test.active() and data.revision==rev and data.weapon==-1)
	game._command(KEY_F4)
	game.tap_game(dev.rect(0).get_center())
	game.tap_game(dev.rect(8).get_center())
	game.tap_game(dev.rect(11).get_center())
	assert(not game.paused and p.walk_cadence==3.1 and p.sprint_cadence==5.7)
	assert(not test.active() and data.revision==rev)
	print("PASS development menu, live previews, rate limits, reset, camera zoom, map isolation and indoor scale")
	data.inventory = World.Journey.Inventory.new(true)
	data.experience({},data.target_xp())
	assert(data.level==2)
	data.inventory.transfer(1,false)
	data.stamina = 2
	data.health = 89
	game._command(KEY_F3)
	game._command(KEY_RIGHT)
	game._command(KEY_ENTER)
	assert(test.free_stamina and not test.no_damage and test.original_level==2)
	assert(data.stamina==100 and data.revision==rev+1)
	tap(0,0)
	tap(1,3)
	assert(test.no_damage and test.speed==2)
	tap(3,1)
	tap(4,2)
	assert(data.level==2 and data.training.available(2,false)==11 and data.training.available(2,true)==101)
	tap(5,0)
	assert(game.hud.page=="stats" and game.paused)
	game._command(KEY_2)
	game._command(KEY_ENTER)
	assert(data.training.bonus(0)==40)
	game._command(KEY_BACKSPACE)
	tap(5,1)
	assert(game.hud.page=="skills" and game.paused)
	game._command(KEY_ENTER)
	assert(data.training.effect(data.Training.QUICK)==12)
	game._command(KEY_BACKSPACE)
	tap(2,2)
	assert(data.level==102 and data.training.available(102,false)==101 and data.training.available(102,true)==200)
	tap(6,1)
	assert(not game.paused)
	p.hit(9999,Vector3.RIGHT)
	p.hit(9999,Vector3.RIGHT,null,true)
	p.terrain_tick(2.0,Vector2(0,1))
	p.scorched = 1.1
	p._actions(.25,false)
	assert(data.health==89 and not game.respawn and not p.burning)
	p.affliction("siphon",Vector3.ZERO)
	assert(p.swing() and data.stamina==100)
	p.stop_action()
	Input.action_press("guard")
	p._actions(.1,false)
	p.parry_time = 0
	p.hit(55,-p.direction)
	Input.action_release("guard")
	assert(data.stamina==100 and data.health==89)
	p.stop_action()
	Input.action_press("move_right")
	for i in 3:
		await physics_frame
	assert(is_equal_approx(p.velocity.length(),2*p.SPEED) and not p.sprinting)
	var phase: float = p.stride
	await physics_frame
	assert(is_equal_approx(fposmod(p.stride-phase,TAU)*Engine.physics_ticks_per_second/PI,3.1))
	p.auto_run = true
	for i in 3:
		await physics_frame
	assert(is_equal_approx(p.velocity.length(),2*p.SPRINT_SPEED) and p.sprinting and data.stamina==100)
	phase = p.stride
	await physics_frame
	assert(is_equal_approx(fposmod(p.stride-phase,TAU)*Engine.physics_ticks_per_second/PI,5.7))
	Input.action_press("roll")
	await physics_frame
	await physics_frame
	Input.action_release("roll")
	Input.action_release("move_right")
	assert(p.sliding and is_equal_approx(p.velocity.length(),p.ROLL_SPEED) and data.stamina==100)
	p.stop_action()
	await physics_frame
	Input.action_press("roll")
	await physics_frame
	await physics_frame
	Input.action_release("roll")
	assert(not p.sliding and is_equal_approx(p.velocity.length(),p.ROLL_SPEED) and data.stamina==100)
	p.stop_action()
	print("PASS independently spendable stats and skills, direct hits, guard, burns, heat, siphon, walk, sprint and roll")
	game._command(KEY_F4)
	assert(dev.models[0].sword.visible and dev.models[1].sword.visible and test.active())
	game._command(KEY_F4)
	assert(not game.paused and test.active() and dev.preview==null)
	game._command(KEY_F3)
	tap(5,2)
	assert(data.training.available(102,true)==200)
	for i in range(1,61):
		assert(data.training.ranks[i]==3)
	tap(5,2)
	assert(data.training.available(102,true)==200)
	for i in 11:
		tap(2,5)
	assert(data.level==data.MAX_LEVEL)
	tap(0,0)
	tap(0,1)
	tap(6,1)
	assert(not test.free_stamina and not test.no_damage and test.active())
	p.hit(10,Vector3.ZERO)
	assert(data.health<89 and p._spend(10) and data.stamina==90)
	data.inventory.transfer(0,true)
	data.changes["test-only"] = true
	assert(game._save() and data.save() and data.revision==rev+1)
	game._command(KEY_F5)
	assert(data.revision==rev+1)
	# Arrive on uncached terrain with a million-level player.
	var pos := Vector2i(1200,394)
	data.anchor = game._key(Vector3.ZERO,pos)*game.SIZE
	data.offset = Vector2(pos.x-data.anchor.x,data.anchor.y-pos.y)
	game._enter(data)
	await loaded()
	assert(game.cache.recipes[Vector2i(2,0)].difficulty.level==3)
	assert(game.journey.cheats.active() and game.journey.revision==rev+1)
	print("PASS skill mastery, level cap, toggles off, ordinary damage and drain, permanent difficulty uses original level")
	game._fallen()
	assert(game.respawn and data.level==1 and test.active())
	var saved := World.Journey.new()
	assert(saved.open(path,1) and saved.revision==rev+1 and saved.level==2 and saved.health==89)
	assert(saved.inventory.vault[0].kind=="Axe" and not saved.changes.has("test-only"))
	await create_timer(3.2).timeout
	await loaded()
	game._command(KEY_F3)
	tap(6,0)
	assert(game.journey==data and test.confirm_end)
	tap(6,0)
	await loaded()
	assert(game.journey!=data and game.journey.level==2 and not game.journey.cheats.active())
	assert(game.journey.inventory.vault[0].kind=="Axe" and game.journey.training.stats[0]==0)
	assert(not game.journey.training.learned(data.Training.QUICK) and game.journey.cheats.speed==1)
	game._command(KEY_F3)
	tap(2,4)
	tap(6,1)
	game._command(KEY_I)
	game._command(KEY_1)
	await loaded()
	assert(game.journey.level==2 and not game.journey.cheats.active())
	assert(game._save())
	print("PASS temporary death, vault and recovery snapshots, end test, slot reload and normal saving")
	game.queue_free()
	await process_frame
	quit()
