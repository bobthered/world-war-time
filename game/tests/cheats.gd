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
	var camera = game.get_node("Camera")
	game._command(KEY_F3)
	tap(7,0)
	assert(test.zoom_open and game.paused)
	game.tap_game(test.zoom_rect(4).get_center())
	game._command(KEY_EQUAL)
	assert(camera.zoom_percent==130 and is_equal_approx(camera.size,480.0/15.6))
	game.tap_game(test.zoom_rect(5).get_center())
	assert(not test.active() and data.revision==rev and not game.paused)
	game._command(KEY_MINUS)
	assert(camera.zoom_percent==125)
	game._command(KEY_M)
	game._command(KEY_MINUS)
	assert(camera.zoom_percent==125)
	game._command(KEY_M)
	game.adjust_camera(-500)
	assert(camera.zoom_percent==65 and game.render_radius>=3)
	camera.set_indoor(true)
	assert(is_equal_approx(camera.pixels_per_metre,16.9))
	camera.set_indoor(false)
	game.adjust_camera(500)
	assert(camera.zoom_percent==400 and game.render_radius==2)
	game._command(KEY_0)
	assert(camera.zoom_percent==100 and is_equal_approx(camera.size,40))
	assert(not test.active() and data.revision==rev and data.weapon==-1)
	print("PASS camera zoom, reset, viewport coverage, map isolation, saves and indoor scale")
	data.inventory = World.Journey.Inventory.new(true)
	data.experience({},30)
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
	assert(is_equal_approx(p.velocity.length(),2*p.SPEED))
	p.auto_run = true
	for i in 3:
		await physics_frame
	assert(is_equal_approx(p.velocity.length(),2*p.SPRINT_SPEED) and data.stamina==100)
	Input.action_press("roll")
	await physics_frame
	await physics_frame
	Input.action_release("roll")
	Input.action_release("move_right")
	assert(is_equal_approx(p.velocity.length(),p.ROLL_SPEED) and data.stamina==100)
	p.stop_action()
	print("PASS independently spendable stats and skills, direct hits, guard, burns, heat, siphon, walk, sprint and roll")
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
	assert(game.cache.recipes[Vector2i(2,0)].difficulty.level==2)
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
