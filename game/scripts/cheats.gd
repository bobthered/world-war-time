extends RefCounted
## Per-journey test controls. The first edit checkpoints the real slot.
## This object is intentionally absent from every snapshot and server request.

const SPEEDS := [0.5,1.0,1.5,2.0,3.0,5.0]
const AMOUNTS := [1,10,100,1000,10000,100000]
const LABELS := ["+1","+10","+100","+1k","+10k","+100k"]
const ROWS := [2,6,6,6,6,3,2,1]
const ZOOM := Rect2(352,27,108,39)
const ZOOM_STEPS := [-25,-5,0,5,25]
var zoom_open := false
var zoom_focus := 2
const BACK := Rect2(471,27,107,39)
var original_level := 0
var no_damage := false
var free_stamina := false
var speed := 1.0
var row := 0
var col := 0
var confirm_end := false
var message := ""


func active() -> bool:
	return original_level > 0


func discovery_level(current: int) -> int:
	return original_level if active() else current


func _begin(world) -> bool:
	if active():
		return true
	if world.journey.folder.is_empty() or not world._save():
		message = "Couldn’t save a checkpoint. Try again after saving."
		return false
	original_level = world.journey.level
	return true


func _master(data) -> void:
	var tree = data.training
	# Breadth-first order meets each prerequisite. Cover only the missing
	# ranks so any points that were already available stay available.
	for branch in tree.STATS.size():
		for node in range(1,tree.NODES+1):
			var id: int = branch*tree.NODES+node
			for rank_now in range(tree.ranks[id],tree.MULTIPLIER.size()):
				tree.extra_skills += tree.price(node,rank_now)
				data.learn(branch,node)
	message = "All 60 skills are at rank 3."


func _end(world) -> void:
	if not active():
		return
	if world.busy:
		message = "Finish loading nearby sectors first."
		return
	if not confirm_end:
		confirm_end = true
		message = "Discard test progress and reload your checkpoint?"
		return
	var data = world.journey
	var original = data.get_script().new()
	if not original.open(data.folder,data.slot) or original.revision != data.revision:
		message = "Checkpoint unavailable. Your test is still running."
		return
	world._enter(original)


func apply(hud) -> void:
	var world = hud.world
	var data = world.journey
	if row == 7:
		message = ""
		confirm_end = false
		zoom_open = true
		zoom_focus = 2
		return
	if row == 6:
		if col == 0:
			_end(world)
		else:
			hud.pause_page = ""
		return
	message = ""
	confirm_end = false
	if row == 1 and speed == SPEEDS[col]:
		return
	if not _begin(world):
		return
	match row:
		0:
			if col == 0:
				no_damage = not no_damage
				if no_damage:
					world.player.scorched = 0
					world.player.burning = false
					world.player.heat_time = 0
			else:
				free_stamina = not free_stamina
				if free_stamina:
					data.stamina = data.max_stamina()
					world.player.exhausted = false
					world.player.recovery = 0
		1:
			speed = SPEEDS[col]
		2:
			data.level = mini(data.MAX_LEVEL,data.level+AMOUNTS[col])
			if data.level == data.MAX_LEVEL:
				message = "Maximum level reached."
		3,4:
			var tree = data.training
			var points: int = mini(data.MAX_LEVEL,AMOUNTS[col]+(tree.extra_stats if row==3 else tree.extra_skills))
			if row == 3:
				tree.extra_stats = points
			else:
				# Mastery already supplied its own costs. Never remove points.
				tree.extra_skills = maxi(tree.extra_skills,points)
			if points == data.MAX_LEVEL:
				message = "Bonus point limit reached."
		5:
			if col == 2:
				_master(data)
			else:
				hud.pause_page = ""
				world._status()
				world._command(KEY_I)
				world._command(KEY_U if col == 0 else KEY_P)
				hud.return_to_cheats = true


func reset_focus() -> void:
	zoom_open = false
	row = 0
	col = 0
	confirm_end = false
	message = ""


func handle(hud, key: Key) -> void:
	if zoom_open:
		match key:
			KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D:
				zoom_focus = posmod(zoom_focus+(1 if key in [KEY_RIGHT,KEY_D] else -1),6)
			KEY_ENTER,KEY_KP_ENTER,KEY_E:
				_zoom_action(hud,zoom_focus)
			KEY_MINUS,KEY_KP_SUBTRACT: hud.world.adjust_camera(-5)
			KEY_PLUS,KEY_EQUAL,KEY_KP_ADD: hud.world.adjust_camera(5)
			KEY_0: hud.world.adjust_camera(0)
		return
	if key == KEY_Z:
		row = 7
		col = 0
		apply(hud)
		return
	match key:
		KEY_ENTER,KEY_KP_ENTER,KEY_E:
			apply(hud)
			return
		KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D:
			col = posmod(col+(1 if key in [KEY_RIGHT,KEY_D] else -1),ROWS[row])
		KEY_UP,KEY_W,KEY_DOWN,KEY_S:
			row = posmod(row+(1 if key in [KEY_DOWN,KEY_S] else -1),ROWS.size())
			col = mini(col,ROWS[row]-1)
		_:
			return
	confirm_end = false
	message = ""


static func rect(r: int, c: int) -> Rect2:
	match r:
		0: return Rect2(58+c*264,101,256,44)
		5: return Rect2(58+c*176,349,168,43)
		6: return Rect2(58+c*264,407,256,44)
		7: return ZOOM
	return Rect2(228+c*59,153+(r-1)*49,55,42)


# Only the strip is opaque so the framing can be judged without resuming.
static func zoom_rect(index: int) -> Rect2:
	return Rect2(177+index*68,408,63 if index<5 else 94,46)


func _zoom_action(hud, index: int) -> void:
	if index == 5:
		zoom_open = false
		hud.pause_page = ""
		hud.world._status()
	else:
		hud.world.adjust_camera(ZOOM_STEPS[index])


func tap(hud, point: Vector2) -> void:
	if zoom_open:
		for i in 6:
			if zoom_rect(i).has_point(point):
				zoom_focus = i
				_zoom_action(hud,i)
				return
		return
	if BACK.has_point(point):
		hud.menu_key(KEY_BACKSPACE)
		return
	for r in ROWS.size():
		for c in ROWS[r]:
			if rect(r,c).has_point(point):
				row = r
				col = c
				apply(hud)
				hud.world._status()
				return


func draw(hud) -> void:
	if zoom_open:
		var camera = hud.world.get_node("Camera")
		hud._box(20,398,600,66,hud.INK)
		hud._text(34,425,"Zoom  %d%%" % camera.zoom_percent,hud.PAPER,17)
		hud._text(34,446,"%.1f px/m" % camera.pixels_per_metre,hud.MINT,14)
		for i in 6:
			hud._button(zoom_rect(i),["-25","-5","Reset","+5","+25","Resume"][i],zoom_focus==i)
		return
	var data = hud.world.journey
	hud._box(37,15,566,450,hud.INK)
	hud._box(37,15,566,3,hud.GOLD)
	hud._text(58,54,"Cheats",hud.PAPER,24)
	hud._text(165,52,"SAVES PAUSED" if active() else "PLAYTEST",hud.GOLD,13)
	hud._button(BACK,"‹   Back")
	var hint := "End test to restore slot %d at level %d." % [data.slot,original_level] if active() else "Zoom keeps saves on. Other changes start a temporary test."
	hud._text(58,86,message if message else hint,hud.GOLD if message else hud.SOFT,14)
	var titles := ["Move speed","Level","Stat points","Skill points"]
	var values := ["%s×" % str(speed),str(data.level),str(data.training.available(data.level,false)),str(data.training.available(data.level,true))]
	for i in titles.size():
		var y := 179+i*49
		hud._text(59,y,titles[i],hud.PAPER,15)
		hud._text(186,y,values[i],hud.MINT,13,true)
	for r in ROWS.size():
		for c in ROWS[r]:
			var box := rect(r,c)
			var focus: bool = r == row and c == col
			var label := ""
			var enabled := false
			match r:
				0:
					enabled = no_damage if c == 0 else free_stamina
					label = ("No damage" if c==0 else "Infinite stamina") + ("    ON" if enabled else "    OFF")
				1:
					enabled = speed == SPEEDS[c]
					label = str(SPEEDS[c])+"×"
				7: label = "Zoom" if hud.world.get_node("/root/PlaytestControls").touch else "Zoom   Z"
				5: label = ["Spend stats","Spend skills","Max all skills"][c]
				6: label = ("Confirm restore" if confirm_end else "End test") if c==0 else "Resume"
				_: label = LABELS[c]
			var tint: Color = hud.MINT if enabled or (r==6 and c==1) else hud.PAPER
			if r==6 and c==0:
				tint = hud.RED if active() else hud.LINE
			hud.draw_rect(box,Color("1b3a42") if enabled else hud.PANEL)
			hud.draw_rect(box,hud.GOLD if focus else (hud.MINT if enabled else hud.LINE),false,2 if focus else 1)
			hud._text(int(box.get_center().x),int(box.get_center().y)+5,label,tint,14 if r in [2,3,4] else 15,true)
