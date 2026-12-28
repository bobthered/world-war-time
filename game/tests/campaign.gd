extends SceneTree
const Cache := preload("res://scripts/world_cache.gd")
const DEMO := "http://127.0.0.1:43128"

func _initialize() -> void:
	run.call_deferred()
	watchdog.call_deferred()


func watchdog() -> void:
	await create_timer(90).timeout
	push_error("Campaign test timed out")
	quit(1)


func arrive(game, area: Vector2i) -> void:
	var at: Vector2i = area*800+Vector2i(400,400)
	game.journey.anchor = game._key(Vector3.ZERO,at)*game.SIZE
	game.journey.offset = Vector2(16,-16)
	game._enter(game.journey)
	for frame in 1000:
		await process_frame
		if game.started and not game.busy and not game.pending:
			break
	assert(game.started and game.sector==area and not game.problem)


func run() -> void:
	var api := root.get_node("WorldApi")
	if api.get_base_url()!=DEMO:
		quit(2)
		return
	var directory := "user://tests/hours-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var classic := Cache.new(api,directory)
	api.campaign = true
	var cache := Cache.new(api,directory)
	assert(cache.root!=classic.root)
	var failure := await cache.acquire(Vector2i.ZERO)
	if failure:
		push_error(failure)
		quit(1)
		return
	print("Hours loaded ",cache.content.keys())
	var game = load("res://scenes/world.tscn").instantiate()
	game.saves_enabled = true
	game.cache = cache
	root.add_child(game)
	for i in 900:
		await process_frame
		if game.started and not game.busy and not game.pending and cache.bosses.has(1):
			break
	assert(game.started and cache.bosses.has(1))
	assert(game.hours.visible and game.paused and game.main_goal().label=="Save Tess")
	game.hours.tap(Vector2(110,397))
	assert(not game.paused)
	var state: Dictionary = game.journey.changes
	var rescue
	for node in get_nodes_in_group("interactions"):
		if node.get_meta("id")=="hours/rescue":
			rescue = node
	assert(rescue!=null)
	game.hours.use(rescue,"hours/rescue")
	assert(not state.has("hours/rescue"))
	for enemy in get_nodes_in_group("enemies"):
		if enemy.id=="hours/rescue/guard":
			enemy.health = 0
			game._defeat(enemy)
	game.hours.use(rescue,"hours/rescue")
	assert(state.has("hours/rescue") and game.hours.visible)
	game.hours.choose(0)
	assert(game.main_goal().label.contains("Mira"))
	var clock = game.hours.clock
	for i in 8:
		clock.tick(game,.1)
	game.journey.health = 4
	clock.cast(game,0)
	assert(clock.charge(game)==55 and game.journey.health>4)
	game._command(KEY_Z)
	assert(game.paused and game.hours.options.size()==2)
	game._command(KEY_BACKSPACE)
	for rank in range(1,7):
		await cache.fetch_boss(rank)
		var boss: Dictionary = cache.boss(rank)
		assert(boss)
		if rank==2 or rank==3:
			await arrive(game,Vector2i(1,0) if rank==2 else Vector2i(3,0))
			var action := "convoy" if rank==2 else "sabotage"
			var stop
			for obj in get_nodes_in_group("interactions"):
				if obj.get_meta("hours","")==action:
					stop = obj
			assert(stop and game.hours.goal())
			for foe in get_nodes_in_group("enemies"):
				if foe.id.begins_with("hours/escort"):
					foe.health = 0
					game._defeat(foe)
			game.interaction = stop
			game.primary_label = "Use"
			game._use_target()
			assert(game.hours.visible and not game.hours.goal())
			game.hours.choose(0)
			print("PASS ",action)
		if rank==1:
			assert(game._save())
		game.enter_arena(boss)
		var d = game.arena.dungeon
		assert(d.kind==rank-1)
		d.tick(.1,game.player)
		assert(d.stage==0)
		if rank==1:
			d.use(1,d.labels[1].get_parent())
			assert(d.code=="")
		for i in [[0,2,1],[0,1,2],[0,1,2],[0,1],[0,0,1,2,2,2],[0,1,2]][rank-1]:
			d.use(i,d.labels[i].get_parent())
		assert(d.stage==1 and d.guard.health>0 and not d.gate.visible)
		d.guard.health = 0
		game._defeat(d.guard)
		assert(d.stage==2 and game.journey.story.tier==rank)
		game.enter_arena(boss)
		d = game.arena.dungeon
		assert(d.stage==2 and d.gate.visible)
		for obj in game.arena.get_children():
			if obj.get_meta("device",-1)==5:
				d.use(5,obj)
		assert(state.has(d.key+"/secret"))
		d.use(3,null)
		assert(not game.arena.dungeon and game.arena.guardian)
		game.arena.guardian.health = 0
		game._defeat(game.arena.guardian)
		assert(game.journey.story.tier==rank+1 and game.hours.visible)
		game.hours.choose(0)
		if rank==4:
			assert(state["hours/ending"]=="restore")
			game.hours.choose(0)
		await process_frame
		for i in 500:
			if not cache.fetching.has(rank+1):
				break
			await process_frame
		print("PASS descent ",rank)
	assert(state["hours/ash"]=="shelter" and game.hours.goal().is_empty())
	await arrive(game,Vector2i.ZERO)
	var actors := []
	for obj in get_nodes_in_group("interactions"):
		actors.append(obj.get_meta("hours",""))
	assert(actors.has("veteran") and actors.has("refugee") and actors.has("forge") and not actors.has("tess"))
	var late = game.hours.clock
	var local_chunk = game.chunks[game._key(game.player.position,game.origin)]
	var saved_layout: Dictionary = local_chunk.field.regions.layouts.duplicate(true)
	for biome in 8:
		local_chunk.field.regions.layouts[Vector2i.ZERO] = {"low":biome*8,"high":biome*8}
		var weather = game.hours.weather
		weather.elapsed = 38.0
		weather.next = 0
		weather.tick(game,local_chunk,Vector2(58,55),.1)
		if biome in [3,5,6,7]:
			assert(weather.warning)
		if biome in [2,3,4]:
			assert(weather.mist.a>0)
		weather.clear()
	local_chunk.field.regions.layouts = saved_layout
	print("PASS hazards and weather")
	var guild
	for node in get_nodes_in_group("interactions"):
		if node.get_meta("hours","")=="farm":
			guild = node
	assert(guild)
	game.hours.use(guild,guild.get_meta("id"))
	game.hours.use(guild,guild.get_meta("id"))
	assert(game.hours.action=="trade")
	game.hours.choose(1)
	assert(game.hours.price(game.hours.Districts.SERVICES.farm)>0)
	late.record(game,30,game.player.position+Vector3.LEFT)
	for ability in range(1,7):
		late.add(game,100)
		late.cast(game,ability)
		assert(late.charge(game)==100-late.COST[ability])
	late.tick(game,.2)
	assert(late.stop>0 and late.haste>0 and late.phase>0 and not late.pending)
	assert(game._save())
	var restored = game.Journey.new()
	assert(restored.open(game.journey.folder,1))
	assert(restored.story.tier==7 and restored.changes["hours/ending"]=="restore")
	game.hours.after(4)
	game.hours.choose(1)
	assert(state["hours/ending"]=="friends")
	game.hours.choose(0)
	var offline = Cache.new(api,directory)
	offline.load_local(Vector2i.ZERO)
	assert(offline.ready_at(Vector2i.ZERO) and offline.boss(4).name=="The Architect")
	api.campaign = false
	var old: String = await classic.acquire(Vector2i.ZERO)
	assert(not old and classic.world_id!=cache.world_id)
	assert(classic.recipes[Vector2i.ZERO].contentVersion=="frontier-v6")
	assert(not classic._valid(cache.recipes[Vector2i.ZERO],Vector2i.ZERO))
	print("PASS campaign intro, rescue, rewind, checkpoint, secrets, finale, offline and Classic isolation.")
	game.queue_free()
	await process_frame
	quit()
