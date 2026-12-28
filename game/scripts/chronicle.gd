extends Control
## Journal, villager conversations and entry checks share a paused presentation.
const INK := Color("15172e")
const GOLD := Color("ffbf56")
const PAPER := Color("fff1ce")
const MINT := Color("74e5ca")
const SOFT := Color("bbc3d9")
const TALES := {
	"Nell": [
		"My brother marched out at dawn. His letter came back yesterday, signed forty years from now.",
		"The bell rang once and a second letter fell through the door. This time it was in my handwriting.",
		"I remember writing it now. I was a nurse at the front. We used the orchard as a field hospital.",
		"He came home today. He’s still seventeen. I’m old enough to be his grandmother."
	],
	"Orrin": [
		"The soldiers stopped fighting when they saw their own graves. By nightfall the graves had gone.",
		"I found the muster roll. Both armies carried a copy. The names are the same.",
		"Look at the dates on their buttons. We’ve been fighting our children all this time.",
		"We sent a drummer across the lines with a white flag. From the hill I could see him growing old."
	],
	"Vale": [
		"We light the shrines in pairs. When one flame goes blue, someone has stolen another hour.",
		"Two flames burned gold this morning. For one breath every clock in the valley agreed.",
		"We put the old clocks in the river. Tonight the water ran back up the hill.",
		"I saw the first dawn twice. One sun rose over a battlefield. The other rose over a school."
	],
	"Mira": [
		"There was a road here before the war. One day the road came back and the town was on its other side.",
		"A coin I sold yesterday turned up in a soldier’s boot. He said it was his great-grandfather’s.",
		"Nell brought in her old nurse’s coat. There’s a picture of us sewn inside. I’ve never seen us so happy.",
		"We’ve started trading letters across the lines. The soldiers ask for the names of the people they’ll become."
	]
}
var mode := ""
var speaker := ""
var tier := 0
var page := 0
var site := ""
var note := ""
var selected := 0
var reply := ""
var elapsed := 0.0
@onready var world := get_parent().get_parent()


func open(view: String, who := "", rank := 0, settlement := "") -> void:
	mode = view
	speaker = who
	tier = rank
	site = settlement
	note = ""
	selected = 0
	reply = ""
	elapsed = 0
	if view == "journal":
		page = world.journey.story.clues.size() - 1
		_page()
	elif tier > 0:
		world.cache.fetch_boss(tier)
	show()
	world._status()


func _page() -> void:
	var clues: Array = world.journey.story.clues
	tier = int(clues[page]) if page >= 0 else 0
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
	if mode == "journal" and page >= 0 and key in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
		page = posmod(page + (1 if key in [KEY_RIGHT,KEY_D] else -1), story.clues.size())
		_page()
		return
	if tier <= 0:
		return
	var boss: Dictionary = world.cache.boss(tier)
	if boss.is_empty():
		if key == KEY_R:
			world.cache.fetch_boss(tier)
		return
	if mode != "gate" or not _here(boss) or story.blocked(boss, world.journey, site):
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
		note = "Free four adjacent bag cells and collect your shield first."
		return
	if world._save():
		close()
		world.enter_arena(boss)
	else:
		note = world.journey.fault


func _here(boss: Dictionary) -> bool:
	return site == "%s:%d,%d" % [boss.worldId,boss.entrance.x,boss.entrance.y]


func _process(delta: float) -> void:
	if visible:
		elapsed += delta
		queue_redraw()


func _choices() -> Array:
	if reply:
		return ["I have another question.", "Farewell."]
	var result := []
	if speaker == "Mira":
		result.append("Show me your wares and bounties.")
	result.append("What do you remember about the war?")
	if tier:
		result.append("What have you heard about the warden?")
	result.append("Farewell.")
	return result


func _answer(index: int) -> void:
	selected = 0
	if index == _choices().size()-1:
		close()
	elif reply:
		reply = ""
	elif speaker == "Mira" and index == 0:
		world.hud.shop = site
		world.hud.info = ""
		close()
	elif index == (1 if speaker == "Mira" else 0):
		reply = "tale"
	else:
		reply = "clue"


func tap(point: Vector2) -> void:
	if mode != "talk" or not visible:
		return
	for i in _choices().size():
		if Rect2(62,252+i*46,516,41).has_point(point):
			_answer(i)
			return


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap(event.position)


func _conversation() -> void:
	var words: String = {
		"Mira":"Need supplies? I pay well for wolf fangs. Ask me about the western road.",
		"Nell":"A letter came for me this morning. The date on it can’t be right.",
		"Orrin":"Keep your voice down. Sound travels a long way on this road.",
		"Vale":"I’ve been watching the lamps. They burn a different color each dawn."
	}[speaker]
	if tier:
		words += " I have news of a warden."
	if reply == "tale":
		var chapters: Array = TALES[speaker]
		words = chapters[mini(world.journey.story.tier-1, chapters.size()-1)]
	elif reply == "clue":
		var boss: Dictionary = world.cache.boss(tier)
		words = "This memory is fading. Try the journal when you reconnect."
		if boss:
			words = "%s waits in sector (%d, %d). %s %s" % [boss.name,boss.entrance.x,boss.entrance.y,boss.lore,boss.hint]
	draw_rect(Rect2(0,0,640,480),Color("070921ae"))
	draw_rect(Rect2(54,63,532,169),INK)
	draw_rect(Rect2(54,63,532,3),GOLD)
	draw_rect(Rect2(63,101,118,124),Color("333253"))
	draw_string(ThemeDB.fallback_font,Vector2(67,91),speaker,HORIZONTAL_ALIGNMENT_LEFT,-1,19,GOLD)
	preload("res://scripts/portrait.gd").draw(self,speaker,fmod(elapsed,3.8)>3.65)
	draw_rect(Rect2(205,79,368,138),PAPER)
	draw_colored_polygon(PackedVector2Array([Vector2(185,166),Vector2(206,144),Vector2(206,166)]),PAPER)
	draw_multiline_string(ThemeDB.fallback_font,Vector2(220,104),words,HORIZONTAL_ALIGNMENT_LEFT,
		337,14 if reply == "clue" else 16,-1,INK,TextServer.AUTOWRAP_WORD_SMART)
	var choices := _choices()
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
	draw_rect(Rect2(0,0,640,480),Color("090b1bc9"))
	draw_rect(Rect2(58,50,524,376),INK)
	draw_rect(Rect2(58,50,524,3),GOLD)
	var heading := speaker
	if mode == "gate":
		heading = "The hour gate"
	elif mode == "journal":
		heading = "Field journal     /     %d whispers" % story.count
	_line(94,heading,GOLD,22)
	_line(120,"THE STOLEN HOURS    •    %d wardens slain" % (story.tier-1),MINT,12)
	var boss: Dictionary = world.cache.boss(tier) if tier > 0 else {}
	if tier == 0:
		if TALES.has(speaker):
			var chapters: Array = TALES[speaker]
			_line(173,chapters[mini(story.tier - 1, chapters.size() - 1)],PAPER,17)
		else:
			_line(173,"The war has broken the clock. Ask travelers in each settlement what they remember.",PAPER,17)
			_line(298,"When you hear a lead, it will appear here.",SOFT)
	elif boss.is_empty():
		_line(175,"Tier %d    •    " % tier + ("Listening…" if world.cache.fetching.has(tier) else "Reconnect and press R to recover this account."),PAPER)
	elif mode == "gate" and not _here(boss):
		_line(178,"The stone is cold. No path opens here.")
		var previous: Dictionary = world.cache.boss(tier - 1) if tier > 1 else {}
		if not previous.is_empty() and _here(previous):
			var dx: int = int(boss.entrance.x - previous.entrance.x)
			var dy: int = int(boss.entrance.y - previous.entrance.y)
			var road := "east" if dx > 0 else "west"
			if dy:
				road = "north" if dy > 0 else "south"
			_line(230,"Fresh tracks lead %s toward the next settlement." % road,MINT)
		else:
			_line(230,"Ask the villagers for news of the missing hours.",SOFT)
	else:
		_line(156,"Tier %d    /    %s" % [tier,boss.name],PAPER,19)
		if mode == "gate":
			_line(188,"%s    •    %s    •    Lv %d" % [boss.gate.capitalize(),boss.arena,boss.level],MINT)
			_line(223,boss.hint)
			if boss.requirement == "riddle":
				_line(257,boss.question,SOFT,14)
				_line(306,"1   %s      2   %s      3   %s" % boss.choices,GOLD)
			elif not story.blocked(boss,world.journey,site):
				_line(289,"Enter    Cross the threshold",GOLD,18)
			else:
				_line(289,"Sealed",GOLD,18)
			_line(351,note,SOFT,13)
		else:
			_line(185,boss.lore)
			_line(258,"Sector (%d, %d)    •    %s beyond the ruined arch" % [boss.entrance.x,boss.entrance.y,boss.gate],MINT,14)
			_line(284,boss.hint)
			_line(321,boss.warning,SOFT,14)
			if mode == "journal":
				_line(365,"Whisper %d of %d    •    Left / Right    Turn page" % [page+1,story.count],GOLD,13)
	_line(405,"Back    Return" if PlaytestControls.touch else "Esc    Return",SOFT,13)
