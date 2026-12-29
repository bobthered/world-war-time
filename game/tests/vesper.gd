extends SceneTree
## Run windowed with --disable-vsync. Pass -- --capture for PNGs in .godot.
const FRAMES := 900
var failed := false


func _initialize() -> void:
	run.call_deferred()
	watchdog.call_deferred()


func watchdog() -> void:
	await create_timer(120.).timeout
	push_error("Vesper benchmark timed out")
	quit(1)


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func capture(label: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		var file := "res://.godot/vesper-"+label+".png"
		check(root.get_texture().get_image().save_png(file)==OK, file)


func sample(label: String) -> void:
	var times := []
	await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var last := start
	for i in FRAMES:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now-last)*.001)
		last = now
	times.sort()
	print("%s %.1f fps, median %.2f ms, p95 %.2f ms, %d draws" % [
		label, FRAMES*1000000./(last-start),times[FRAMES/2],times[FRAMES*95/100],
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	capture(label)


func run() -> void:
	var game = load("res://scenes/vesper.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await create_timer(2.).timeout
	check(game.foes.size()==4 and not game.started,"Guardians should wait for input")
	var shore: Vector2 = game.constrain(game.WATER,.32)
	check(((shore-game.WATER)/game.BANK).length()>=1.,"Pond exclusion")
	check(game.constrain(game.SHRINE,.32).distance_to(game.SHRINE)>1.6,"Meridian exclusion")
	check(game.constrain(Vector2(28.,0.),.32).length()<12.55,"Outer ward")
	game.toggle()
	var phase: float = game.foes[0].phase
	await create_timer(.15).timeout
	check(not game.hero.controls_enabled and game.foes[0].phase==phase,"Pause")
	for i in [1,2,3]:
		game.choose(i)
	check(game.day and game.bloom==1.5 and not game.shake_enabled,"Display settings")
	game.choose(1)
	game.choose(3)
	game.bloom = 1.
	game.choose(0)
	await sample("idle")
	game.data.cheats.no_damage = true
	Input.action_press("move_left")
	await create_timer(.41).timeout
	Input.action_release("move_left")
	check(game.started and game.here().x < -1.,"Movement should wake the guardians")
	var wing = game.foes[0]
	game.attack()
	await create_timer(.35).timeout
	check(wing.hp<wing.maximum and wing.hp>0,"A real swing should reach the Glasswing")
	await sample("fight")
	for i in 5:
		await create_timer(.18).timeout
		game.attack()
		await create_timer(.13).timeout
		await RenderingServer.frame_post_draw
		capture("battle%d"%i)
	for foe in game.foes:
		if foe.hp>0:
			foe.wound(foe.maximum)
	await create_timer(1.).timeout
	check(game.finished=="The hollow is still" and not game.hero.controls_enabled,"Victory")
	check(game.foes.all(func(foe): return not foe.visible),"Collapse and dissolve")
	game.queue_free()
	await process_frame
	var retry = load("res://scenes/vesper.tscn").instantiate()
	root.add_child(retry)
	current_scene = retry
	await physics_frame
	retry.hero.hit(999,Vector3.RIGHT)
	check(retry.finished=="The hour slips away" and not retry.hero.controls_enabled,"Defeat")
	if not failed:
		print("PASS Vesper Hollow")
	quit(1 if failed else 0)
