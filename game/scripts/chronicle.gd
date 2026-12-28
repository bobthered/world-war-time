extends Control
## Journal, villager conversations and entry checks share a paused presentation.
const INK := Color("15172e")
const GOLD := Color("ffbf56")
const PAPER := Color("fff1ce")
const MINT := Color("74e5ca")
const SOFT := Color("bbc3d9")
const BACK := Rect2(80,382,108,36)
const Names := preload("res://scripts/sector_names.gd")
const People := preload("res://scripts/people.gd")
const Errands := preload("res://scripts/errands.gd")
var role := ""
var person := {}
var danger := 1
var mode := ""
var speaker := ""
var tier := 0
var page := 0
var site := ""
var note := ""
var selected := 0
var reply := ""

@onready var world := get_parent().get_parent()


func open(view: String, who := "", rank := 0, settlement := "") -> void:
	mode = view
	role = who
	if view == "talk":
		person = People.profile(settlement,role)
		speaker = person.name
		danger = int(world.cache.recipes[People.area(settlement)].difficulty.level)
	tier = rank
	site = settlement
	note = ""
	selected = 0
	reply = ""
	if view == "journal":
		page = 0
		world.cache.fetch_boss(world.journey.story.tier)
		_page()
	elif tier > 0:
		world.cache.fetch_boss(tier)
	show()
	world._status()


func _page() -> void:
	tier = _journal_pages()[page].get("tier",0)
	if tier:
		world.cache.fetch_boss(tier)


func close() -> void:
	hide()
	# A click on Farewell must not immediately talk to the same villager again.
	world.player.wait_for_release = Input.is_action_pressed("interact") or Input.is_action_pressed("attack")
	world._status()


func handle(key: Key) -> void:
	var story = world.journey.story
	if key in [KEY_ESCAPE, KEY_L] or (key == KEY_E and mode != "gate"):
		close()
		return
	if mode == "talk":
		var choices := _choices()
		if key in [KEY_UP, KEY_DOWN, KEY_W, KEY_S]:
			selected = posmod(selected + (1 if key in [KEY_DOWN,KEY_S] else -1),choices.size())
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			_answer(selected)
		elif key in [KEY_1,KEY_2,KEY_3,KEY_4] and key-KEY_1 < choices.size():
			_answer(key-KEY_1)
		elif key == KEY_R and tier:
			world.cache.fetch_boss(tier)
		return
	if mode == "journal":
		if key in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
			page = posmod(page + (1 if key in [KEY_RIGHT,KEY_D] else -1), _journal_pages().size())
			_page()
		elif key in [KEY_ENTER,KEY_KP_ENTER]:
			var entry: Dictionary = _journal_pages()[page]
			if entry.is_empty():
				world.journey.changes.erase(Errands.TRACK)
			elif entry.has("role"):
				world.journey.changes[Errands.TRACK] = Errands.key(entry.site,entry.job)
			world._save()
		elif key == KEY_R:
			world.cache.fetch_boss(tier if tier else story.tier)
		return
	if tier <= 0:
		return
	var boss: Dictionary = world.cache.boss(tier)
	if boss.is_empty():
		if key == KEY_R:
			world.cache.fetch_boss(tier)
		return
	if (world.cache.campaign and not world.hours.goal().is_empty()) or mode != "gate" or not _here(boss) or story.blocked(boss, world.journey, site):
		return
	if boss.requirement == "riddle":
		if key not in [KEY_1,KEY_2,KEY_3]:
			return
		if key - KEY_1 != boss.answer:
			note = "The keeper shakes his head."
			return
	elif key not in [KEY_ENTER, KEY_KP_ENTER]:
		return
	if world.busy or not world.pending.is_empty():
		note = "Wait for the roads to settle."
		return
	if story.prize > 0:
		note = "Collect your shield at a lantern shrine first."
		return
	if world._save():
		close()
		world.enter_arena(boss)
	else:
		note = world.journey.fault


func _here(boss: Dictionary) -> bool:
	return site == "%s:%d,%d" % [boss.worldId,boss.entrance.x,boss.entrance.y]


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _choices() -> Dictionary:
	if reply:
		return {"again":"I have another question.", "leave":"Farewell."}
	var options := {}
	if role == "mira":
		options.shop = "Show me supplies and trades." if world.journey.barters(site) else "Show me your wares and bounties."
	var chapter: int = world.journey.story.tier
	options.tale = ["Why must I stop the Bell Hound?", "Did you hear the third bell?",
		"What did you find after the fire?", "Where did the soldiers go?", "Has the fighting stopped?"][0 if chapter == 1 else 1+(chapter-2)%4]
	if world.cache.campaign:
		options.tale = "What have you heard about the war?" if chapter<=4 else "What happened after the last bell?"
	if tier:
		options.clue = "Tell me about the warden." if tier >= world.journey.story.tier else "What do you know of the fallen warden?"
	var offer := Errands.option(world.journey,site,role,danger)
	if offer:
		options.job = offer.label
	options.leave = "Farewell."
	return options


func _answer(index: int) -> void:
	selected = 0
	var action: String = _choices().keys()[index]
	match action:
		"leave": close()
		"again": reply = ""
		"shop":
			world.hud.shop = site
			world.hud.info = ""
			close()
		"job":
			note = Errands.advance(world.journey,site,role,danger)
			if not world._save():
				note = world.journey.fault
			reply = "job"
		_: reply = action


func _journal_pages() -> Array:
	var pages := [{}]
	pages.append_array(Errands.active(world.journey))
	for rank in world.journey.story.clues:
		pages.append({"tier":rank})
	return pages


func _journal() -> void:
	var pages := _journal_pages()
	var entry: Dictionary = pages[page]
	var data = world.journey
	var rank: int = data.story.tier
	var main := entry.is_empty()
	var task := not main and entry.has("role")
	var id := Errands.key(entry.site,entry.job) if task else ""
	var tracked: bool = data.changes.get(Errands.TRACK,"") == id
	_line(94,"Field journal     /     %d of %d" % [page+1,pages.size()],GOLD,21)
	if main or task:
		var goal: Dictionary = world.main_goal() if main else entry
		var title: String = "The stolen hours    •    Tier %d" % rank if main else str(entry.get("title",Errands.TITLES[entry.job])) + "    •    Step %d" % entry.step
		if main and rank == 1:
			title = "The stolen hours    /    The Bell Hound"
		if main and world.cache.campaign:
			title = world.hours.chapter()
		_line(132,title,GOLD,17)
		if goal:
			var sector: Vector2i = goal.get("area",world.sector) if main else People.area(entry.site)
			_line(170,"%s    /    %s" % [goal.label,Names.at(sector)],MINT,16)
			_line(205,goal.detail,PAPER,16)
			if task:
				var danger_level := int(data.changes[id])
				var pay := Errands.Contracts.reward(entry.index,danger_level) if entry.has("index") else Errands.reward(entry.job,danger_level)
				var stone: bool = "K" in Errands.Contracts.Catalog.LIST[entry.index][3] if entry.has("index") else entry.job==1
				_line(280,"Reward    %d coins    •    %d XP" % [pay.Coins,pay.XP] + ("    •    Sunstone" if stone else ""),SOFT)
			else:
				var chapter: String = ["Three bells mean ceasefire. The Hound stole the third. At dawn the dead march back to the guns.",
					"The bell rang. The white flags burned before either army saw them. Follow the ash to the Regent.",
					"The fire is out. The missing veterans rode a lift into the earth and came back as children.",
					"The freed watchmen remember a well where the sun casts no shadow. Recover the lost hour."][(rank-1)%4]
				_line(267,world.hours.thread() if world.cache.campaign else chapter,SOFT,13 if world.cache.campaign else 14)
			_line(329,"Tracking on compass" if tracked else "Select / Enter    Track this route",MINT)
		else:
			_line(196,"Leave through the arena arch to follow the next route.",PAPER)
	else:
		var boss: Dictionary = world.cache.bosses.get(tier,{})
		_line(131,"Whisper    /    Tier %d" % tier + ("    •    Defeated" if tier < rank else ""),MINT,16)
		if boss:
			_line(165,boss.name,GOLD,18)
			_line(198,boss.lore,PAPER,15)
			_line(260,"%s in %s" % [boss.gate.capitalize(),Names.from_site(boss.entrance)],MINT)
			_line(286,requirement(boss),PAPER,14)
			_line(316,boss.warning,SOFT,14)
		else:
			_line(188,"Reconnect and retry to read this account.",SOFT)
	_line(371,"Left / Right    Routes and whispers" if pages.size() > 1 else "Accepted errands and whispers will appear here.",GOLD,14)
	_back_button()


static func requirement(boss: Dictionary) -> String:
	if boss.requirement == "hunt" and boss.tier > 1:
		return "Carry two fangs from forest wolves or meadow rams."
	if boss.requirement == "hunt":
		return "Claim the bell keeper's key with Mira's wolf bounty."
	return boss.hint


func _back_button() -> void:
	draw_rect(BACK,Color("282b47"))
	draw_string(ThemeDB.fallback_font,BACK.position+Vector2(15,24),"‹   Back",HORIZONTAL_ALIGNMENT_LEFT,-1,15,MINT)


func tap(point: Vector2) -> void:
	if not visible:
		return
	if mode != "talk":
		if BACK.has_point(point):
			close()
		return
	for i in _choices().size():
		if Rect2(62,252+i*46,516,41).has_point(point):
			_answer(i)
			return


func _conversation() -> void:
	var words := Errands.greeting(world.journey,site,role)
	if world.cache.campaign and role=="mira" and People.area(site)==Vector2i.ZERO and world.journey.story.tier>1:
		words = "The forge is open south of the lantern. Bring iron to mend your weapon. We’re clearing beds for the families from the orchard."
		if world.journey.changes.get("hours/ash")=="pursue" and world.journey.changes.has("hours/convoy"):
			words = "The officer’s plans spared us a fight at the sluice. No wagons made it back. We still light a lamp for them."
		if world.journey.story.tier>4:
			words = world.hours.thread()
	if reply == "tale":
		words = world.hours.thread() if world.cache.campaign and (role=="mira" or world.journey.story.tier>4) else People.account(world.journey,role)
	elif reply == "job":
		words = note
	elif reply == "clue":
		var boss: Dictionary = world.cache.bosses.get(tier,{})
		words = "Try the journal again once you reconnect."
		if boss:
			if tier < world.journey.story.tier:
				words = "You defeated %s. %s" % [boss.name,boss.lore]
			else:
				words = "%s waits in %s. %s %s" % [boss.name,Names.from_site(boss.entrance),boss.lore,requirement(boss)]
	elif role == "scout" and world.cache.recipes[People.area(site)].get("npcs") == ["scout"]:
		words = "I'm the only one left at this crossing. The road leads back to Lantern Vale in %s. Rest at a lantern if you need to." % Names.at(Vector2i.ZERO)
	draw_rect(Rect2(-get_parent().offset,get_viewport_rect().size),Color("070921ae"))
	draw_rect(Rect2(54,63,532,169),INK)
	draw_rect(Rect2(54,63,532,3),GOLD)
	draw_rect(Rect2(63,101,118,124),Color("333253"))
	draw_string(ThemeDB.fallback_font,Vector2(67,91),person.first,HORIZONTAL_ALIGNMENT_LEFT,117,18,GOLD)
	preload("res://scripts/portrait.gd").draw(self,person.face,person.tint)
	if speaker != person.first:
		draw_string(ThemeDB.fallback_font,Vector2(65,245),speaker,HORIZONTAL_ALIGNMENT_LEFT,300,13,GOLD)
	draw_rect(Rect2(205,79,368,138),PAPER)
	draw_colored_polygon(PackedVector2Array([Vector2(185,166),Vector2(206,144),Vector2(206,166)]),PAPER)
	draw_multiline_string(ThemeDB.fallback_font,Vector2(220,104),words,HORIZONTAL_ALIGNMENT_LEFT,
		337,14 if words.length() > 150 else 16,-1,INK,TextServer.AUTOWRAP_WORD_SMART)
	var choices := _choices().values()
	for i in choices.size():
		var y := 252+i*46
		draw_rect(Rect2(62,y,516,41),Color("443452") if selected == i else INK)
		draw_rect(Rect2(62,y,4,41),GOLD if selected == i else Color("544866"))
		draw_string(ThemeDB.fallback_font,Vector2(78,y+26),"%d    %s" % [i+1,choices[i]],
			HORIZONTAL_ALIGNMENT_LEFT,-1,16,GOLD if selected == i else PAPER)


func _line(y: int, text: String, color := PAPER, size := 15) -> void:
	draw_multiline_string(ThemeDB.fallback_font, Vector2(85,y), text, HORIZONTAL_ALIGNMENT_LEFT,
		472, size, -1, color, TextServer.AUTOWRAP_WORD_SMART)


func _draw() -> void:
	if mode == "talk":
		_conversation()
		return
	var story = world.journey.story
	draw_rect(Rect2(-get_parent().offset,get_viewport_rect().size),Color("090b1bc9"))
	draw_rect(Rect2(58,50,524,376),INK)
	draw_rect(Rect2(58,50,524,3),GOLD)
	if mode == "journal":
		_journal()
		return
	_line(94,"The stolen hours",GOLD,22)
	_line(120,"Wardens slain    %d" % (story.tier-1),MINT,12)
	var boss: Dictionary = world.cache.boss(tier) if tier > 0 else {}
	if boss.is_empty():
		_line(175,"Tier %d    •    " % tier + ("Listening…" if world.cache.fetching.has(tier) else "Reconnect and press R to recover this account."),PAPER)
	elif not _here(boss):
		_line(171,"The trail leads elsewhere.",PAPER,19)
		_line(210,"The next gate is the %s in %s." % [boss.gate,Names.from_site(boss.entrance)],MINT,16)
		_line(260,requirement(boss),PAPER)
		_line(325,"Open the journal and select The stolen hours to track it.",SOFT,14)
	else:
		_line(156,"Tier %d    /    %s" % [tier,boss.name],PAPER,19)
		_line(188,"%s    •    %s    •    Lv %d" % [boss.gate.capitalize(),boss.arena,boss.level],MINT)
		if world.cache.campaign and world.hours.goal():
			_line(223,"Sealed   •   "+world.hours.goal().label,GOLD,16)
			_line(258,world.hours.goal().detail,PAPER,14)
			_back_button()
			return
		var locked: bool = story.blocked(boss,world.journey,site)
		var stop: Dictionary = story.objective(boss,world.journey)
		if stop:
			_line(223,"Sealed    •    %s in %s" % [stop.label,Names.from_site(stop)],GOLD,16)
			_line(258,stop.detail,PAPER,14)
			_back_button()
			return
		_line(223,requirement(boss) if locked or boss.requirement == "riddle" else boss.lore,PAPER,14)
		if boss.requirement == "riddle":
			_line(257,boss.question,SOFT,14)
			_line(306,"1   %s      2   %s      3   %s" % boss.choices,GOLD)
		elif not locked:
			_line(289,"Enter    Cross the threshold",GOLD,18)
		else:
			_line(289,"Sealed",GOLD,18)
		var warning: String = "Dodge the two rushes and the leap. Strike on the mint ring." if tier == 1 else boss.warning
		_line(351,note if note else warning,SOFT,13)
	_back_button()
