extends Control
## Layout uses a centered 640×480 design area. Godot rasterizes it at display resolution.
const INK := Color("141529")
const PANEL := Color("20223b")
const LINE := Color("49496a")
const PAPER := Color("fff1ce")
const GOLD := Color("ffc462")
const MINT := Color("74e5ca")
const SOFT := Color("bbc3d9")
const RED := Color("f05c60")
const WorldLabel := preload("res://scripts/world_label.gd")
const Market := preload("res://scripts/market.gd")
const Inventory := preload("res://scripts/inventory.gd")

const Crystals := Inventory.Crystals
const Names := preload("res://scripts/sector_names.gd")
const Waypoints := preload("res://scripts/waypoints.gd")
const BUILD_BUTTON := Rect2(476,205,155,38)
const PICKUP_BUTTON := Rect2(476,250,155,38)
const FIELD_BUTTON := Rect2(476,162,155,38)
const TRAVEL := Rect2(476,119,155,38)
const ENHANCE := Rect2(407,94,171,45)
const ROUTE_ROWS := 5
var routes := []
const SORT := Rect2(316,32,142,34)
var display := preload("res://scripts/field_hud.gd").new()
# The mobile shell owns the side gutters. Desktop HUD follows the screen edges.
var margin: int:
	get: return 0 if PlaytestControls.touch else int(get_parent().offset.x)
var left: int:
	get: return 10-margin
var right: int:
	get: return 630+margin
var MENU_BUTTON: Rect2:
	get: return Rect2(right-68,76,70,30)
var stat_button: Rect2:
	get: return Rect2(left+194,55,62,30)
var skill_button: Rect2:
	get: return Rect2(left+256,55,62,30)
const MENU_ITEMS := ["Resume","Controls","Bag","World map","Journal","Cheats","Development","Echoes"]
var echo_row := 0
var echo_note := ""
var return_to_cheats := false
const HELP_BACK := Rect2(449,56,116,36)
const KEYS := [
	["WASD / Arrows","Move"],["Shift","Toggle sprint"],["Space","Roll"],
	["J / Left click","Attack, interact or fish"],["K / Right click","Guard or parry"],
	["Q   /   H   /   V","Swap weapon, heal, eat berry"],["I   /   M   /   L","Bag, map, journal"],
	["F   /   X in bag","Fast travel, enhance weapon"],
	["F1   /   Backspace","Menu, go back"],["F11 / Alt+Enter","Toggle fullscreen"]
]
const TOUCH := [
	["Stick","Move. Push to the rim to sprint."],["Roll","Dodge in the direction of travel"],
	["Punch / Strike","Attack, talk, gather, chop or fish"],["Guard","Hold to block. Tap late to parry."],
	["Switch","Cycle weapons"],["Heal   /   Berry","Restore health or stamina"],
	["Bag","Stats, skills, armor and crafting"],["Map   /   Journal","Explore and track quests"],
	["Travel   /   Enhance","Use a shrine, fit bag crystals"],
	["Back","Return to the previous screen"]
]
var development := preload("res://scripts/development.gd").new()
var pause_page := "":
	set(value):
		if pause_page == value:
			return
		if pause_page == "development":
			development.close()
		pause_page = value
		if value == "development":
			development.open(self)
var menu_row := 0
var menu := false
var page := ""
var row := 0
var col := 0
var banking := false
var withdraw := false
var cell := 0
var worn_slot := -1
const REPAIR_HAND := Rect2(292,235,265,29)
var discard_pending := false
var shop := ""
var smithing := false
var service := ""
var confirm_sale := false
var sale_digits := ""
const SALE_KEYS := [KEY_1,KEY_2,KEY_3,KEY_DELETE,KEY_4,KEY_5,KEY_6,KEY_END,KEY_7,KEY_8,KEY_9,KEY_0]
const SALE_LABELS := ["1","2","3","Erase","4","5","6","Sell all","7","8","9","0"]
const SALE_REVIEW := Rect2(278,384,298,48)
var message := ""
var remaining := 0.0
var discovery := ""
var discovery_time := 0.0
var prompt := ""
var biome := ""
var saves := []
var info := ""
var active := false

@onready var world := get_parent().get_parent()
@onready var daylight: ShaderMaterial = $"../../Pixels/Daylight".material


func notify(text: String) -> void:
	message = text
	remaining = 2.4
	queue_redraw()


func show_slots() -> void:
	saves.clear()
	for i in range(1, 4):
		saves.append(world.journey.summary(i))
	menu = true
	queue_redraw()


func update_light() -> void:
	var lights := PackedVector3Array()
	var size_px := Vector2(world.pixels.size)
	var outdoors: bool = not world.room and not world.arena
	daylight.set_shader_parameter("outdoors",outdoors)
	var camera: Camera3D = world.camera
	for source in get_tree().get_nodes_in_group("lights"):
		var p := camera.unproject_position(source.global_position)
		if Rect2(Vector2.ZERO,size_px).grow(90).has_point(p) and lights.size() < 8 and source.is_visible_in_tree():
			lights.append(Vector3(p.x,p.y,1.0 if source.has_meta("crystal") else 0.0))
	daylight.set_shader_parameter("count", lights.size())
	if not lights.is_empty():
		lights.resize(8)
		daylight.set_shader_parameter("lights", lights)
	daylight.set_shader_parameter("hero_anchor",camera.unproject_position(world.player.global_position))
	var anchor := camera.unproject_position(Vector3.ZERO)
	var axes := camera.global_basis.inverse()
	var stride: float = world.camera.pixels_per_metre
	# Project the integer origin in doubles, wrap before passing it to the GPU.
	var u: float = (axes.x.x*world.origin.x - axes.z.x*world.origin.y)*stride
	var v: float = (axes.x.y*world.origin.x - axes.z.y*world.origin.y)*stride
	daylight.set_shader_parameter("pan",Vector2(fposmod(u-anchor.x,2048.),fposmod(-v-anchor.y,2048.)))
	daylight.set_shader_parameter("hour", world.journey.hour)
	daylight.set_shader_parameter("hurt", clampf((world.player.invulnerable - 0.5) * 2.3, 0, 1))


func _process(delta: float) -> void:
	if pause_page == "development":
		development.update(self,delta)
	active = world.started
	_position_barrier()
	if active:
		if not world.paused:
			remaining = maxf(0, remaining - delta)
			discovery_time = maxf(0,discovery_time-delta)
			if discovery_time<=0 and world.journey.book.notices:
				discovery = world.journey.book.notices.pop_front()
				discovery_time = 2.4
		update_light()
	queue_redraw()


func _box(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2i(x,y,w,h), color)


func _text(x: int, y: int, text: String, color := PAPER, size := 13, centered := false) -> void:
	var font := ThemeDB.fallback_font
	if centered:
		x -= roundi(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2)
	draw_string(font, Vector2(x,y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func fitted_size(label: String, width: int, size: int) -> int:
	var font := ThemeDB.fallback_font
	while size > 10 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	return size


func _bar(x: int, y: int, w: int, value: float, total: float, color: Color) -> void:
	var pixels := roundi(w * clampf(value / total, 0, 1))
	_box(x,y,w,7,LINE)
	_box(x,y,pixels,7,color.darkened(0.22))
	_box(x,y,pixels,4,color)


func _tag_rect(y: int, text: String) -> Rect2:
	var width := ceili(ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) + 24
	return Rect2(320-width/2,y-16,width,23)


func _tag(y: int, text: String, color: Color) -> void:
	var box := _tag_rect(y,text)
	draw_rect(box,INK)
	draw_rect(Rect2(box.position,Vector2(3,23)),color)
	_text(320,y,text,color,13,true)


func _combo_meter() -> void:
	var actor = world.player
	var ready: bool = actor.link_ready()
	var ink := MINT if ready else GOLD
	var label := "Thrust" if actor.combo == 1 else "Spin"
	var cursor := roundi(156*(1.0-actor.chain_time/actor.chain_length))
	var zone := roundi(156*actor.link_window()/actor.chain_length)
	_box(232,375,176,34,INK)
	_text(320,390,"%s   %d / 3   %s" % [label,actor.combo+1,"NOW" if ready else "Wait"],ink,13,true)
	_box(242,397,156,5,LINE)
	_box(398-zone,397,zone,5,MINT)
	_box(241+cursor,394,3,11,PAPER)


func _shade(color: Color) -> void:
	draw_rect(Rect2(-get_parent().offset,get_viewport_rect().size),color)


func _button(box: Rect2, text: String, highlight := false) -> void:
	draw_rect(box,Color("373047") if highlight else PANEL)
	draw_rect(box,GOLD if highlight else LINE,false,1)
	_text(int(box.get_center().x),int(box.get_center().y)+5,text,GOLD if highlight else MINT,15,true)


func _back_rect() -> Rect2:
	return Rect2(466,58,100,34) if shop and not service else Rect2(474,32,105,34)


func _menu_rect(i: int) -> Rect2:
	return Rect2(187,145+i*40,266,36)


func open_menu() -> void:
	menu_row = 0
	pause_page = "pause"
	world._status()


func menu_key(key: Key) -> void:
	if pause_page == "development" and development.zoom_open and key in [KEY_BACKSPACE,KEY_ESCAPE]:
		development.handle(self,key)
	elif key in [KEY_BACKSPACE,KEY_ESCAPE,KEY_F1]:
		pause_page = "pause" if pause_page in ["controls","cheats","development","echoes"] and key != KEY_F1 else ""
	elif pause_page == "echoes":
		if key in [KEY_DOWN,KEY_S,KEY_UP,KEY_W]:
			echo_row = posmod(echo_row+(1 if key in [KEY_DOWN,KEY_S] else -1),7)
			echo_note = ""
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			var data = world.journey
			if not data.buy_echo(echo_row):
				echo_note = "Earn more Echoes to unlock this rank."
			else:
				echo_note = "Upgraded "+data.echoes.NAMES[echo_row]
				if not world._save():
					echo_note = "Save failed. Retry before leaving."
				elif data.cheats.active():
					echo_note = "Test upgrade only. Saves paused."
	elif pause_page == "development":
		if key == KEY_F4:
			pause_page = ""
		else:
			development.handle(self,key)
	elif pause_page == "cheats":
		if key == KEY_F3:
			pause_page = ""
		else:
			world.journey.cheats.handle(self,key)
	elif pause_page == "controls":
		if key in [KEY_ENTER,KEY_KP_ENTER]:
			pause_page = "pause"
	elif key in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
		menu_row = posmod(menu_row + (1 if key in [KEY_DOWN,KEY_S] else -1),MENU_ITEMS.size())
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_I,KEY_M,KEY_L,KEY_F3,KEY_F4]:
		if key in [KEY_ENTER,KEY_KP_ENTER]:
			if MENU_ITEMS[menu_row]=="Echoes":
				pause_page = "echoes"
				echo_note = ""
				world._status()
				return
			key = [KEY_NONE,KEY_F1,KEY_I,KEY_M,KEY_L,KEY_F3,KEY_F4][menu_row]
		pause_page = "controls" if key == KEY_F1 else ""
		if key == KEY_F4:
			pause_page = "development"
		elif key == KEY_F3:
			world.journey.cheats.reset_focus()
			pause_page = "cheats"
		if key in [KEY_I,KEY_M,KEY_L]:
			world._status()
			world._command(key)
	world._status()


func tap_menu(point: Vector2) -> void:
	if pause_page=="echoes":
		if HELP_BACK.has_point(point):
			menu_key(KEY_BACKSPACE)
		for i in 7:
			if _echo_button(i).has_point(point):
				echo_row = i
				menu_key(KEY_ENTER)
		return
	if pause_page == "development":
		development.tap(self,point)
		return
	if pause_page == "cheats":
		world.journey.cheats.tap(self,point)
		return
	if pause_page == "controls":
		if HELP_BACK.has_point(point):
			menu_key(KEY_BACKSPACE)
		return
	for i in MENU_ITEMS.size():
		if _menu_rect(i).has_point(point):
			menu_row = i
			menu_key(KEY_ENTER)
			return


func _echo_button(i: int) -> Rect2:
	return Rect2(436,110+i*42,139,37)


func _echoes() -> void:
	var data = world.journey
	var ledger = data.echoes
	_box(39,30,562,422,INK)
	_box(39,30,562,3,GOLD)
	_text(60,77,"Echoes",PAPER,24)
	_text(178,76,"%d available   •   +%d on death"%[ledger.balance,ledger.payout(data.story.tier)],GOLD,15)
	_button(HELP_BACK,"‹   Back")
	for i in 7:
		var y := 110+i*42
		var rank: int = ledger.ranks[i]
		if i==echo_row:
			_box(54,y,375,37,PANEL)
		_text(63,y+16,ledger.NAMES[i],PAPER,15)
		_text(63,y+32,ledger.HINTS[i],SOFT,12)
		_text(253,y+23,"Rank %d"%rank,SOFT,13)
		var bonus := "+%d%%"%(rank*5)
		if i==6:
			bonus = "Used" if ledger.rescued else "%.2f%%"%(ledger.rescue_chance()*100)
		_text(380,y+23,bonus,MINT,14,true)
		_button(_echo_button(i),"Buy   ·   %d"%(rank+1),echo_row==i)
	var hint := "Ranks add 5%. Second Wind reduces remaining death risk by 5% per rank."
	_text(63,431,echo_note if echo_note else hint,GOLD,13)


func _pause_menu() -> void:
	if pause_page != "development" or not development.zoom_open:
		_shade(Color("08081baf"))
	if pause_page=="echoes":
		_echoes()
		return
	if pause_page == "development":
		development.draw(self)
		return
	if pause_page == "cheats":
		world.journey.cheats.draw(self)
		return
	if pause_page == "pause":
		_box(164,36,312,432,INK)
		_box(164,36,312,3,GOLD)
		_text(320,83,"Paused",PAPER,22,true)
		_text(320,117,"%d Echoes   •   %d Fallen"%[world.journey.echoes.balance,world.journey.echoes.fallen.size()],MINT,15,true)
		for i in MENU_ITEMS.size():
			var label: String = MENU_ITEMS[i]
			if label=="Echoes":
				label = "Echoes    •    Upgrades"
			if label == "Cheats" and not PlaytestControls.touch:
				label += "     F3"
			if label == "Development" and not PlaytestControls.touch:
				label += "     F4"
			_button(_menu_rect(i),label,i == menu_row)
		return
	_box(51,39,538,402,INK)
	_box(51,39,538,3,GOLD)
	_text(77,82,"Controls",PAPER,24)
	_button(HELP_BACK,"‹   Back")
	var rows := TOUCH if PlaytestControls.touch else KEYS
	for i in rows.size():
		var y := 124+i*27
		if i%2 == 0:
			_box(73,y-19,494,26,PANEL)
		_text(85,y,rows[i][0],GOLD,14)
		_text(272,y,rows[i][1],PAPER,14)
	_box(73,383,494,1,LINE)
	_text(320,413,"Combo    •    Land a hit, then tap on each NOW for thrust and spin.",MINT,14,true)


func tap_panel(point: Vector2) -> void:
	if _back_rect().has_point(point):
		world._command(KEY_ESCAPE if service=="sell" else KEY_BACKSPACE)
		return
	if page:
		page_tap(point)
		return
	if service in ["materials","plans"]:
		_catalog_tap(point,true)
		return
	if service:
		var inv: Inventory = world.journey.inventory
		var item: Variant = inv.pack[Inventory.anchor(inv.pack,cell)]
		if service=="sell" and item and item.has("count") and inv.quote(cell,false):
			if SALE_REVIEW.has_point(point):
				world._command(KEY_ENTER)
				return
			for i in SALE_KEYS.size():
				if sale_rect(i).has_point(point):
					world._command(SALE_KEYS[i])
					return
		if service=="repair" and REPAIR_HAND.has_point(point) and world.journey.inventory.weapon:
			worn_slot = 0
			info = ""
		elif Rect2(60,113,200,200).has_point(point):
			worn_slot = -1
			cell = floori((point.y-113)/25) * Inventory.PACK_COLS + floori((point.x-60)/25)
			info = ""
			reset_sale()
		return
	if not menu:
		if smithing:
			for i in 4:
				if _smith_rect(i).has_point(point):
					world._command(KEY_1+i)
			return
		if PLANS.has_point(point):
			world._command(KEY_8)
		elif SEAL.has_point(point):
			world._command(KEY_9)
		elif MATERIALS.has_point(point):
			world._command(KEY_7)
		elif Rect2(74,182,492,42).has_point(point):
			world._command(KEY_1)
		elif Rect2(74,232,492,96).has_point(point):
			world._command(KEY_2 + floori((point.y - 232) / 32))
		elif Rect2(74,334,492,37).has_point(point):
			world._command(KEY_5 if point.x < 324 else KEY_6)
		return
	for i in Inventory.SLOTS.size():
		if _slot_rect(i).has_point(point):
			worn_slot = i
			discard_pending = false
			info = ""
			return
	if not banking and ENHANCE.has_point(point):
		world._command(KEY_X)
		return
	if SORT.has_point(point):
		world._command(KEY_O)
		return
	if not banking and Rect2(60,386,518,29).has_point(point):
		world._command([KEY_U,KEY_P,KEY_G,KEY_R][floori((point.x-60)/130)])
		return
	if not banking and Rect2(273,231,305,69).has_point(point):
		world._command(KEY_1 + floori((point.y - 231) / 23))
		return
	var left := 282 if banking and point.x >= 282 else 60
	var columns := Inventory.VAULT_COLS if left == 282 else Inventory.PACK_COLS
	if Rect2(left,113,columns * 25,Inventory.ROWS * 25).has_point(point):
		worn_slot = -1
		withdraw = left == 282
		cell = floori((point.y-113)/25) * columns + floori((point.x-left)/25)
		discard_pending = false
		info = ""


# Keep the barrier's draw commands while the orthographic camera translates.
# The two text labels stay fixed in the HUD.
var barrier := Node2D.new()
var drawn_gate := {}
var drawn_scale := 0.


func _ready() -> void:
	barrier.show_behind_parent = true
	barrier.hide()
	barrier.draw.connect(_draw_barrier)
	add_child(barrier)


func _position_barrier() -> void:
	var gate: Dictionary = world.veil
	barrier.visible = active and not world.paused and not world.room and not world.arena and not gate.is_empty() and world.journey.level<gate.level
	if not barrier.visible:
		return
	var camera: Camera3D = world.camera
	var scale_px: float = camera.pixels_per_metre
	barrier.position = (camera.unproject_position(Vector3.ZERO)-get_parent().offset).round()
	if not is_same(gate,drawn_gate) or drawn_scale!=scale_px:
		drawn_gate = gate
		drawn_scale = scale_px
		barrier.queue_redraw()


func _draw_barrier() -> void:
	if not drawn_gate:
		return
	var camera: Camera3D = world.camera
	var anchor := camera.unproject_position(Vector3.ZERO)
	var lift := camera.unproject_position(Vector3.UP*1.6)-anchor
	var last := Vector2.ZERO
	for i in drawn_gate.points.size():
		var foot := (camera.unproject_position(drawn_gate.points[i])-anchor).round()
		if i:
			barrier.draw_colored_polygon(PackedVector2Array([last,foot,foot+lift,last+lift]),Color("ffaa422f"))
			barrier.draw_line(last,foot,GOLD,2)
		if (i+drawn_gate.parity)%2==0:
			var c := (foot+lift*.5).round()
			barrier.draw_colored_polygon(PackedVector2Array([c+Vector2(0,-10),c+Vector2(8,0),c+Vector2(0,10),c+Vector2(-8,0)]),INK)
			for s in [-1,1]:
				barrier.draw_polyline(PackedVector2Array([c,c+Vector2(-3,5*s),c+Vector2(3,5*s),c]),GOLD,1.5)
		last = foot


func _world_markers() -> void:
	var camera: Camera3D = world.camera
	var offset: Vector2 = get_parent().offset
	if barrier.visible and drawn_gate and is_same(drawn_gate,world.veil):
		_tag(309,"Time Veil   •   %s   •   Requires Lv %d   /   You Lv %d"%[drawn_gate.place,drawn_gate.level,world.journey.level],GOLD)
		_tag(333,"Quests and victories bring you in sync with this era.",PAPER)
	var panels: Array[Rect2] = [Rect2(left,9,348,48),Rect2(left,56,318,42),Rect2(right-198,12,198,62),MENU_BUTTON]
	if remaining > 0:
		panels.append(_tag_rect(205 if world.arena else 123,message))
	if discovery_time>0:
		panels.append(_tag_rect(178 if world.arena else 151,discovery))
	if prompt and not world.fishing.hooked():
		panels.append(_tag_rect(420,prompt))
	if Waypoints.nearby(world):
		panels.append(TRAVEL)
		if world.survey_stage()>=0:
			panels.append(FIELD_BUTTON)
	for label: WorldLabel in get_tree().get_nodes_in_group("world_labels"):
		if label.is_visible_in_tree() and world.is_ancestor_of(label):
			label.draw(self,camera,offset,panels)
	# A health change only adjusts the fill width. No texture regeneration.
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy.alerted or not enemy.is_visible_in_tree() or not world.is_ancestor_of(enemy):
			continue
		var height: float = enemy.bar_height + maxf(0,enemy.body.position.y)
		var center := camera.unproject_position(enemy.to_global(Vector3.UP * height))
		var corner := (center - offset - Vector2(14,2)).round()
		draw_rect(Rect2(corner,Vector2(28,4)),Color("241a36"))
		draw_rect(Rect2(corner + Vector2.ONE,Vector2(26.0 * enemy.health / enemy.max_hp,2)),Color("ff5d56"))


func _draw() -> void:
	if world.respawn or (not active and not menu):
		return
	if pause_page:
		_pause_menu()
		return
	var data = world.journey
	if not shop.is_empty():
		if service in ["materials","plans"]:
			_catalog(data,true)
		elif service:
			_counter(data)
		elif smithing:
			_smith(data)
		else:
			_merchant(data)
		return
	if not world.paused:
		_world_markers()
	display.draw(self)
	if world.arena:
		var arena = world.arena
		_box(193,89,265,42,INK)
		if is_instance_valid(arena.guardian) and arena.guardian.health > 0:
			_text(325,107,arena.definition.name,GOLD,14,true)
			_bar(205,115,240,arena.guardian.health,arena.guardian.max_hp,RED)
		else:
			_text(325,114,"Victory    •    Leave through the arch",GOLD,13,true)
			var next: Dictionary = world.cache.bosses.get(data.story.tier,{})
			if next.get("trials",[]):
				_tag(152,"%s    •    First lead    /    %s" % [next.name,next.trials[0].label],MINT)
			elif next:
				_tag(152,"Next   •   %s   /   %s in %s" % [next.name,next.gate,Names.from_site(next.entrance)],MINT)
			var ending: String = [
				"The third bell rings. The guns stop. Then the orchard catches fire.",
				"The fire dies. A child's hand grips a veteran's medal by the lift.",
				"The watchmen come home. Each draws the same well in the dust.",
				"Noon returns. A courier brings yesterday's plea from another front."
			][(data.story.tier-2)%4]
			_tag(364,ending,PAPER)
	elif world.opponent and remaining<=0:
		_tag(120,world.opponent,PAPER)
	var actor = world.player
	if actor.heat_time>0 or actor.burning:
		_box(left,104,148,29,INK)
		_text(left+8,118,"Burning!  Move off" if actor.burning else "Hot ground",RED if actor.burning else GOLD,12)
		_bar(left+8,122,132,actor.heat_time,actor.HEAT_PERIOD if actor.burning else actor.HEAT_GRACE,RED if actor.burning else GOLD)
	elif actor.traction_loss>0.5:
		_box(left,104,98,20,INK)
		_text(left+8,118,"Slippery ice",MINT,12)
	if world.player.scorched > 0:
		_tag(372,"Burning   •   Roll to extinguish",GOLD)
	elif world.player.snared > 0:
		_tag(372,"Entangled   •   Roll to escape",PAPER)
	elif world.player.frost > 0:
		_tag(372,"Chilled   •   Stamina recovery paused",MINT)
	elif world.player.guard_delay > 0.8:
		_tag(372,"Fractured   •   Parry unavailable",GOLD)
	if world.player.guarding:
		_tag(394,"PARRY" if world.player.parry_time > 0 else "GUARD",MINT)
	elif world.player.chain_time > 0:
		_combo_meter()
	elif world.player.combo == 3 and world.player.swing_time > 0:
		_tag(394,"Spin   3 / 3",GOLD)
	if world.fishing.active():
		world.fishing.draw(self)
	if remaining > 0 and not world.arena:
		_tag(123,message,GOLD)
	elif remaining > 0:
		_tag(205,message,GOLD)
	if not prompt.is_empty() and not world.fishing.hooked():
		_tag(420,prompt,MINT)
	if discovery_time>0 and not data.fault:
		_tag(178 if world.arena else 151,discovery,MINT)
	if not data.fault.is_empty():
		_tag(130,data.fault,RED)
	if not menu:
		if is_instance_valid(world.pickup) and not world.paused and world.primary_label in ["Strike","Punch"]:
			_button(PICKUP_BUTTON,"Pick up" if PlaytestControls.touch else "Z   Pick up",true)
		if world.bridge_offer and not world.paused:
			_button(BUILD_BUTTON,("" if PlaytestControls.touch else "B   ")+"Build · %d Wood"%world.Chunk.BRIDGE_WOOD,true)
		if Waypoints.nearby(world) and not world.paused:
			_button(TRAVEL,"Travel" if PlaytestControls.touch else "F   Fast travel",true)
			var stage: int = world.survey_stage()
			if stage>=0:
				var label := "Field pay" if stage==3 else "Track quest"
				_button(FIELD_BUTTON,("" if PlaytestControls.touch else "Y   ")+label,true)
		if data.cheats.active():
			_box(420,448,139,23,INK)
			_text(489,464,"TEST   •   NO SAVES",GOLD,12,true)
	if menu:
		if page:
			_training_page(data)
		else:
			_inventory(data)


func navigate(key: Key) -> bool:
	if key==KEY_TAB and (service=="repair" or (not banking and not service)):
		if service=="repair" and not world.journey.inventory.weapon:
			return true
		worn_slot = 0 if worn_slot<0 else -1
		info = ""
		return true
	if banking and key==KEY_G:
		worn_slot = 0 if worn_slot<0 else -1
		info = ""
		return true
	if worn_slot>=0:
		if key in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D,KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
			var step := 1 if key in [KEY_RIGHT,KEY_D,KEY_DOWN,KEY_S] else -1
			worn_slot = -1 if service else posmod(worn_slot+step,Inventory.SLOTS.size())
			info = ""
			return true
		if key==KEY_TAB:
			worn_slot = -1
			return true
		return false
	var columns := Inventory.VAULT_COLS if withdraw else Inventory.PACK_COLS
	var count := columns * Inventory.ROWS
	match key:
		KEY_TAB:
			if not banking:
				return false
			withdraw = not withdraw
			cell = 0
		KEY_UP, KEY_W: cell = posmod(cell - columns, count)
		KEY_DOWN, KEY_S: cell = (cell + columns) % count
		KEY_LEFT, KEY_A: cell = posmod(cell - 1, count)
		KEY_RIGHT, KEY_D: cell = (cell + 1) % count
		_: return false
	info = ""
	return true


# Hand-drawn silhouettes on a three-pixel grid.
const ICONS := {
	"Head":["   ggg","  ggggg","  wcccw"," wccwwccw"," cccccccc"," gggggggg"," cc    cc"," cc    cc"],
	"Chest":[" ww   ww","wwgcccgww","cccgggccc","c cgggc c","  ccccc","  wcgcw","  ggggg","  cc cc"],
	"Hands":[" wcc  ccw"," wcc  ccw"," cccwwccc"," cccwwccc","  cc  cc","  gg  gg","  cc  cc"],
	"Legs":[" ggggggg"," ccccccc"," wccwccw"," wcc ccw"," ccc ccc"," ccc ccc"," ggg ggg"," cc   cc"],
	"Feet":[" cc   cc"," gg   gg"," wc   cw"," cc   cc","wcc   ccw","ccc   ccc","bbb   bbb"],
	"Berries":["      mm","  m  mm","   mm"," gg  gg","gwgggwgg"," ggg gg","   gg","  gwgg","   gg"],
	"Flax":["   g g","g  g g  g"," g g g g","  ggggg","   ggg","  mmmmm","   ggg","  g g g"," g  g  g"],
	"Iron":["    ww","  wwggg"," ggggggg","wgggccggg","wggccgggg"," ggccggg","  ccccc"],
	"Resin":["   g","   gg","  ggg","  gwgg"," gwgggg"," ggggggg","  ggggg","   ggg"],
	"Salt":["    g","   gwg"," ggwwg"," gwwgggg","gggggcggg","ccgggccgg"," ccccccc"],
	"Quartz":["    g","   gwg","  ggwgg","  ggwgg","  gcwgg","  gcggg","  gcggg","   ggg","    g"],
	"Moonstone":["   ggg","  gwg"," ggg"," gwg"," ggg   w"," ggg","  ggg  g","   gggg"],
	"Tonic":["   bbb","   cwc","   c c","  c   c"," cmmmmmw"," cmmwmmc"," cmmmmmw","  ccccc"],
	"Bandage":[" wwccwww","wwccwwwcc","wwcrwwccw","ccrrrccww","ccwrccwww","wwccwwwcc"," wwccwww"],
	"Repair kit":["    c c","w   ccc"," w  cc","  wcc","   cw","  c  b"," c    b","c      b"],
	"Lamp wick":["   g","  grg","  gyg","   g","   w","   c","   w","    w","     w"],
	"Shield": ["    g","  ggwwg","ggmmmwwgg","gmmgmwmmg","gmmgggmmg"," gmgmmmg"," gmmmmmg","  gmmmg","    g"],
	"Sword": ["       cc","      cwc","     cwc","    cwc"," g cwc","  gwc","   g","  b g"," g"],
	"Axe": ["    g","   cgbb","  cccgbb","  ccccgbb","   cbccw","   b  w","  b"," b","g"],
	"Coins": ["  gggg"," gwyyyg","gwyygyyg","gyyggyyg","gyyygyyg","gyygggyg"," gyyyyg","  gggg"],
	"Herbs": ["   rr","  rwrr","   rr  m","m  b  mm","mm b mm"," mmbmm","   m","  m"," m"],
	"Wood": ["     bbb","    bbyyb","   bbyyyb","  bbyybb"," bbyybb","bgggbb","gybyb","gyyyg"," bgg"],
	"Shells": ["   ccc","  cwwwc"," cwcmcwc","cwccmccwc","cmccmccmc"," cmcmcmc","  cmcmc","   ccc"],
	"Fangs": ["   bbbb","  byyyb","  cwwc","  cwwc","  cwwc","  cwc"," cwc"," cc","c"],
	"Sunstones": ["    g","   gwg","  gwyyg"," gwyyybg","gwyryybbg"," gyyyrbg","  gybbg","   gbg","    g"]
}
const PAINT := {"c": SOFT, "w": PAPER, "b": Color("b76c50"), "g": GOLD, "y": Color("ed942b"), "m": MINT, "r": RED}


func _slot_rect(i: int) -> Rect2:
	return Rect2(60+74*i,385,71,40) if banking else Rect2(274+44*i,143,41,52)


func _equipment(data) -> void:
	for i in Inventory.SLOTS.size():
		var rect := _slot_rect(i)
		var item: Dictionary = data.equipment(i)
		var hot := worn_slot==i
		draw_rect(rect,Color("514054") if hot else PANEL)
		draw_rect(rect,GOLD if hot else (MINT if item else LINE),false,1)
		var center := rect.get_center()
		var icon: Array = ICONS[item.kind if item else ("Sword" if not i else Inventory.SLOTS[i])]
		var scale := 2 if banking else 3
		for j in icon.size():
			for k in icon[j].length():
				var pixel: String = icon[j][k]
				if pixel!=" ":
					_box(roundi(center.x)+(k-4)*scale-1,rect.position.y+4+j*scale,scale,scale,PAINT[pixel] if item else Color("47465d"))
		_text(center.x,rect.end.y-6,Inventory.SLOTS[i],GOLD if hot else (PAPER if item else SOFT),10,true)


func _grid(items: Array, left: int, columns: int, focused: bool) -> void:
	var selected := Inventory.anchor(items, cell) if focused else -1
	for i in items.size():
		var item: Variant = items[i]
		if item is int:
			continue
		var x := left + i % columns * 25
		var y := 113 + i / columns * 25
		var footprint := Inventory.shape(item) if item else Vector2i.ONE
		var w := footprint.x * 25 - 2
		var h := footprint.y * 25 - 2
		var hot := selected == i
		_box(x,y,w,h,GOLD if hot else LINE)
		_box(x+1,y+1,w-2,h-2,Color("514054") if hot else PANEL)
		if item:
			var resource := Inventory.FORAGE.find(item.kind)
			var icon: Array = ICONS.get(item.kind,ICONS[Inventory.FORAGE[2+resource%6]] if resource>7 else ICONS["Tonic"])
			if item.kind in Inventory.crystals:
				icon = ["    g","   gwg","  gwwgg"," ggwwggg","  ggggg","   ggg","    g"]
			if item.kind in Inventory.Goods.prices:
				resource = 8 + posmod(item.kind.hash(),24)
				if item.kind in Inventory.Goods.FISH:
					icon = ["","    gg","g  gwwgg","gggwwwbcg","gggwwggg","g  gg","    g"]
				else:
					icon = ["b       b","bg     gb"," gg   gg","  ggggg","  bgwgb","   bgb","    b"]
			var accent := Color(Inventory.COLORS[resource]) if resource >= 0 and resource<8 else Color.from_hsv(fposmod(resource*0.618,1.0),0.65,1)
			if item.kind in Inventory.crystals:
				resource = 1
				accent = Color(Crystals.COLORS[Inventory.crystals[item.kind]])
			var scale_px := 4 if footprint==Vector2i(2,2) else 2
			for row in icon.size():
				for col in icon[row].length():
					var pixel: String = icon[row][col]
					if pixel != " ":
						_box(x+w/2+(col-4)*scale_px-1,y+h/2+(row-4)*scale_px-1,scale_px,scale_px,accent if pixel == "g" and resource > 0 else PAINT[pixel])
			if item.has("count"):
				_box(x,y+12,23,11,INK)
				_text(x+11,y+21,short_count(item.count),PAPER,10,true)
			else:
				for star in int(item.get("rank", 0)):
					_box(x+5+star*7,y+h-6,5,4,GOLD)
			if item.get("grade",1) > 1:
				_box(x+2,y+2,w-4,2,Color(Inventory.COLORS[mini(item.grade-1,7)]))
			for j in Crystals.capacity(item):
				var fitted: Array = item.get("sockets",[])
				var shade := Color(Crystals.COLORS[Crystals.TYPES.find(fitted[j])]) if j<fitted.size() else SOFT
				_box(x+3+j*4,y+h-4,3,3,shade)
	if focused:
		_box(left + cell % columns * 25 + 17,113 + cell / columns * 25 + 2,4,4,GOLD)


func _inventory(data) -> void:
	var inv = data.inventory
	_shade(Color(0.03,0.025,0.10,0.80))
	_box(38,22,564,436,INK)
	_box(38,22,564,3,GOLD)
	_text(60,58,"Lantern Bank" if banking else "Traveler   /   Slot %d" % data.slot,PAPER,22)
	_button(_back_rect(),"‹   Back")
	_button(SORT,("" if PlaytestControls.touch else "O   ")+("Sort vault" if withdraw else "Sort bag"))
	var progress := "Lv %d   •   %d / %d XP" % [data.level,data.xp,data.target_xp()]
	_text(60,81,progress,GOLD,fitted_size(progress,236,12))
	_text(302,81,"ATK %d   DEF %d   HP %d" % [data.power(),data.defense(),data.max_health()],PAPER,12)
	_text(60,106,"BAG     %d / %d" % [inv.pack.size()-inv.pack.count(null),inv.pack.size()],GOLD if not withdraw else SOFT,12)
	_grid(inv.pack,60,Inventory.PACK_COLS,not withdraw and worn_slot<0)
	_equipment(data)
	if banking:
		_text(282,106,"VAULT     %d / %d" % [inv.vault.size()-inv.vault.count(null),inv.vault.size()],GOLD if withdraw else SOFT,12)
		_grid(inv.vault,282,Inventory.VAULT_COLS,withdraw and worn_slot<0)
		var transfer := "Move    " if PlaytestControls.touch else "Tab    Switch grids      •      Enter    "
		var action := "Store equipped" if worn_slot>=0 else ("Withdraw" if withdraw else "Deposit")
		_text(60,373,transfer + action + ("" if PlaytestControls.touch else "       G    Gear"),MINT,14)
	else:
		_text(273,106,"EQUIPPED",MINT,12)
		_text(273,129,data.gear(),PAPER,12)
		var weapon: Dictionary = inv.held()
		var key_hint := "" if PlaytestControls.touch else "X   "
		_button(ENHANCE,key_hint+"Enhance  %d/%d" % [weapon.get("sockets",[]).size(),Crystals.capacity(weapon)],Crystals.capacity(weapon)>0)
		var style := "B   %s    %s" % [data.STYLES[data.style],"Unlocks at Lv 2" if data.level<2 else data.BONUSES[data.style]]
		_text(274,209,style,SOFT,11)
		_text(273,223,"1 / 2 / 3    EXIT TEST AND SWITCH" if data.cheats.active() else "1 / 2 / 3    SAVE AND SWITCH",MINT,12)
		for i in 3:
			var active_slot: bool = data.slot == i+1
			_box(273,231+i*23,305,21,PANEL if active_slot else Color("191b32"))
			_text(281,246+i*23,str(i+1),GOLD if active_slot else SOFT,12)
			_text(306,246+i*23,saves[i],PAPER if active_slot else SOFT,12)
		var options := "Select gear, then Equip / use to put it in the bag." if PlaytestControls.touch else "Tab   Bag / gear     Enter   Equip or remove     Del   Discard from bag"
		_text(60,373,options,MINT,13)
		var labels := ["Stats  %d" % data.training.available(data.level,false),"Skills  %d" % data.training.available(data.level,true),"Armor","Recipes"]
		for i in 4:
			_box(60+130*i,386,126,29,PANEL)
			var key: String = "" if PlaytestControls.touch else ["U   ","P   ","G   ","R   "][i]
			_text(123+130*i,406,key+labels[i],GOLD if i<2 else MINT,fitted_size(key+labels[i],121,13),true)
	_box(60,315,518,1,LINE)
	var slots: Array = inv.vault if withdraw else inv.pack
	var item: Variant = data.equipment(worn_slot) if worn_slot>=0 else slots[Inventory.anchor(slots, cell)]
	var detail: String = Inventory.SLOTS[worn_slot]+" slot empty" if worn_slot>=0 else "Empty cell"
	if item and item.has("count"):
		detail = "%s   × %d     •     %s" % [item.kind,item.count,Inventory.use_text(item.kind,data.book.learned)]
	elif item and item.kind == "Shield":
		detail = "Shield    •    +%d defense when equipped" % item.defense
	elif item and item.kind in Inventory.ARMOR_SLOTS:
		_text(60,333,data.item_name(item),GOLD,13)
		detail = data.Patterns.describe(data.item_stats(item))
	elif item:
		var special: String = item.get("element","")
		var gems: Array = item.get("sockets",[])
		_text(60,333,"%s %s  ·  %s  %s   •   %d/%d  %s" % [Inventory.rarity(item),item.kind,["Plain","Tempered","Sunforged"][item.rank],special,gems.size(),Crystals.capacity(item)," / ".join(gems)],GOLD,12)
		detail = "%d dmg    %d SP    %.2f s    %.2f m    Wear %d/%d" % [
			Crystals.attack(item.damage+[0,7,18][item.rank],item),maxi(1,item.cost-data.training.effect(Training.GRIP)),world.player.swing_duration(item),Inventory.reach(item),
			item.durability,Inventory.DURABILITY[item.kind]]
	if item and item.kind in Inventory.SHAPES:
		var footprint := Inventory.shape(item)
		detail += "   •   %d×%d" % [footprint.x,footprint.y]
	_text(60,352,detail,PAPER,fitted_size(detail,518,13))
	if discard_pending:
		var warning := "Tap Drop again to discard. Select another cell to cancel." if PlaytestControls.touch else "Press Del again to destroy this stack. Any other key cancels."
		_text(60,436,warning,RED,13)
	else:
		var hint := "Arrows / WASD    Select cell" + ("" if banking else "        T    Save and return to title")
		if PlaytestControls.touch:
			hint = "Tap a cell or equipped item, then Move." if banking else "Select a bag item to inspect it. Tap Drop twice to discard."
		if data.cheats.active():
			hint = "Temporary test   •   Returning to title or switching slots discards changes."
		_text(60,446 if banking else 436,info if info else hint,GOLD,13)


static func short_count(count: int) -> String:
	if count<1000:
		return str(count)
	var unit := 0
	while count>=1000:
		count /= 1000
		unit += 1
	return str(count)+["","k","M","B","T","Q"][unit]


func reset_sale() -> void:
	sale_digits = ""
	confirm_sale = false


func sale_count() -> int:
	return 1 if sale_digits.is_empty() else sale_digits.to_int()


func sale_rect(i: int) -> Rect2:
	return Rect2(278+(i%4)*75,233+(i/4)*48,72,44)


func sale_key(key: Key) -> bool:
	if key==KEY_BACKSPACE and (PlaytestControls.touch or sale_digits.is_empty()):
		return false
	var inv: Inventory = world.journey.inventory
	var item: Variant = inv.pack[Inventory.anchor(inv.pack,cell)]
	if not item or not item.has("count") or not inv.quote(cell,false):
		return false
	var digit := -1
	if key>=KEY_0 and key<=KEY_9:
		digit = key-KEY_0
	elif key>=KEY_KP_0 and key<=KEY_KP_9:
		digit = key-KEY_KP_0
	if key==KEY_END:
		sale_digits = str(item.count)
	elif key in [KEY_DELETE,KEY_BACKSPACE]:
		sale_digits = sale_digits.left(-1) if sale_digits else ""
	elif digit>=0:
		if sale_digits.length()<16:
			sale_digits = ("" if sale_digits=="0" else sale_digits)+str(digit)
	else:
		return false
	info = ""
	confirm_sale = false
	return true


func _sale_panel(inv: Inventory, item: Dictionary, price: int) -> void:
	var total := inv.sale_total(cell,sale_count())
	var title := "%s    × %d"%[item.kind,item.count]
	_text(278,119,title,PAPER,fitted_size(title,295,17))
	_text(278,144,"%d coins each"%price,SOFT,14)
	_box(278,155,297,36,PANEL)
	_text(288,179,"Quantity",SOFT,14)
	_text(370,179,str(sale_count()),GOLD,16)
	var offer := "+%d coins"%total if total else "Check quantity or sale total"
	_text(278,217,offer,MINT if total else RED,16)
	for i in SALE_KEYS.size():
		_button(sale_rect(i),SALE_LABELS[i],SALE_KEYS[i]==KEY_END)
	var action := "Confirm sale" if confirm_sale else "Review sale"
	_button(SALE_REVIEW,action,confirm_sale)
	_text(60,344,"Coins    %d"%inv.totals().Coins,GOLD,13)
	_text(60,370,"Enter quantity or tap Sell all." if PlaytestControls.touch else "Type quantity or End for all.",SOFT,13)
	_text(60,392,"Check your total, then confirm." if PlaytestControls.touch else "Enter to review, then confirm.",SOFT,13)
	_text(60,425,info,GOLD,fitted_size(info,210,13))


func _counter(data) -> void:
	var inv: Inventory = data.inventory
	var repair := service == "repair"
	var in_hand := repair and worn_slot==0
	var item: Variant = inv.weapon if in_hand else inv.pack[Inventory.anchor(inv.pack,cell)]
	var amount := inv.quote(Inventory.IN_HAND if in_hand else cell,repair)
	_shade(Color("08081bc7"))
	_box(38,22,564,436,INK)
	_box(38,22,564,3,GOLD)
	_text(60,58,"Weapon repair" if repair else "Sell from bag",GOLD,22)
	_button(_back_rect(),"‹   Back")
	_text(60,92,"PICK AN ITEM",MINT,13)
	_grid(inv.pack,60,Inventory.PACK_COLS,not in_hand)
	if not repair and amount and item.has("count"):
		_sale_panel(inv,item,amount)
		return
	_box(278,113,298,198,PANEL)
	_text(294,139,"%d coins available" % data.bag.Coins,GOLD,14)
	var name: String = ("Equipped   •   " if in_hand else "") + (data.item_name(item) if item else "Empty cell")
	_text(294,174,name,PAPER,fitted_size(name,277,17))
	if repair and inv.weapon:
		_button(REPAIR_HAND,("Tab   " if not PlaytestControls.touch else "")+"Equipped "+inv.weapon.kind,in_hand)
	if item and item.kind in Inventory.WEAPONS:
		_text(294,203,"%s   •   %d damage" % [Inventory.rarity(item),Crystals.attack(item.damage+[0,7,18][item.rank],item)],SOFT)
		_text(294,229,"Durability    %d / %d" % [item.durability,Inventory.DURABILITY[item.kind]],SOFT)
	elif item and item.kind == "Shield":
		_text(294,203,"Defense   +%d" % item.defense,SOFT)
	elif item and item.kind in Inventory.ARMOR_SLOTS:
		var effect: String = data.Patterns.describe(data.item_stats(item))
		_text(294,203,effect,SOFT,fitted_size(effect,270,13))
	elif item:
		_text(294,203,"Quantity    %d" % item.count,SOFT)
	if amount:
		_text(294,279,("Restore fully   •   −%d coins" if repair else "Sell one   •   +%d coins") % amount,MINT,16)
	else:
		_text(294,279,"Select a damaged weapon" if repair else "Select goods to sell",SOFT,14)
	if item and item.get("relief",false) and not repair:
		_text(294,301,"Free tools have no resale value.",GOLD,13)
	var hint := "A broken weapon is lost. Repair it before zero." if repair else "Select a resource to sell by quantity. Gear sales are permanent."
	_text(60,351,hint,SOFT,14)
	_text(60,385,"Confirm again to sell this item." if confirm_sale else info,GOLD,14)
	_text(60,428,"Tap a cell, then Confirm." if PlaytestControls.touch else "Arrow keys    Select      Enter    Confirm",MINT,14)


func _smith_rect(i: int) -> Rect2:
	return Rect2(74,129+i*62,492,56)


func _smith(data) -> void:
	_shade(Color("08081bc7"))
	_box(52,46,536,388,INK)
	_box(52,46,536,3,GOLD)
	_text(74,83,world.People.profile(shop,"home1").first+"   /   Blacksmith",GOLD,22)
	_button(_back_rect(),"‹   Back")
	_text(74,112,"%d coins    •    %s in hand"%[data.bag.Coins,data.inventory.held().kind],MINT,14)
	for i in 4:
		var y := int(_smith_rect(i).position.y)
		_box(74,y,492,56,PANEL)
		_box(74,y,4,56,GOLD if i<2 else MINT)
		var title := "Worn axe"
		var cost := "Free"
		var detail := "12 durability   •   Only if unarmed with no spare weapon"
		if i<2:
			var item := Inventory.forge(shop,i)
			title = "Buy "+item.kind
			cost = "%d coins"%Inventory.SMITH_PRICES[i]
			detail = "%d damage    •    %d stamina    •    %d ms    •    %d durability"%[item.damage,item.cost,item.ms,item.durability]
		elif i==3:
			title = "Repair a weapon"
			cost = "Select"
			detail = "Restore a damaged weapon before it breaks."
		_text(92,y+23,"%d     %s"%[i+1,title],PAPER,16)
		_text(92,y+44,detail,SOFT,13)
		_text(508,y+24,cost,MINT,15,true)
	var hint := "New weapons equip automatically if your hands are empty."
	_text(74,408,info if info else hint,GOLD,14)


func _merchant(data) -> void:
	_shade(Color(0.03,0.025,0.10,0.68))
	_box(52,46,536,388,INK)
	_box(52,46,536,3,GOLD)
	var outfitter: String = world.People.profile(shop,"mira").first
	_text(74,83,outfitter+"   /   Outfitter",GOLD,22)
	_button(_back_rect(),"‹   Back")
	_text(74,112,"%d coins     %d wood     %d fangs     %d sunstones" % [
		data.bag.Coins,data.bag.Wood,data.bag.Fangs,data.bag.Sunstones],MINT,14)
	_box(74,128,492,96,PANEL)
	if data.barters(shop):
		_text(88,151,"HUNTER'S EXCHANGE",GOLD)
		_text(88,176,"Trade two fangs and one shell for a sunstone.",PAPER)
		_text(88,207,"1    Trade    •    %d fangs    /    %d shells" % [data.bag.Fangs,data.bag.Shells],MINT)
	else:
		_bounty(data,outfitter)
	_services(data)


func _bounty(data, outfitter: String) -> void:
	var stage: int = data.bounty(shop)
	var opening: bool = data.story.tier == 1 and world.People.area(shop) == Vector2i.ZERO
	_text(88,151,"THE BELL HOUND    /    Retrieve the keeper's key" if opening else "THE WESTERN HUNT",GOLD)
	var bounty: Array = ["A wolf stalks the road west of the shrine. Will you hunt it?",
		"Follow the west road to the marked beast.",
		"The road is safe again. You earned this sunstone.",
		"Thanks to you, the western road is open."]
	if opening:
		bounty = ["The west road wolf took the key. Bring it back to open the cave.",
			"Find the gold collar in the pines 132 m west of the shrine.",
			"That's the keeper's key. Claim it with your pay.",
			"Enter the cave northeast of the shrine. Bring back the third bell."]
	_text(88,176,bounty[stage],PAPER)
	var xp: int = data.bounty_xp(shop,world.shop_danger(shop))
	_text(88,207,["1    Accept bounty     •     20 coins, 1 sunstone and %d XP" % xp,
		"Bounty active     •     Defeat the beast and return to "+outfitter,
		"1    Claim bounty     •     20 coins, 1 sunstone and %d XP" % xp,
		"Bounty complete"][stage],MINT)


func _services(data) -> void:
	_text(74,253,"2    Buy a healing herb",PAPER,14)
	_text(324,253,"6 coins",GOLD)
	_text(74,285,"3    Improve " + data.gear() if data.weapon >= 0 else "3    Equip a weapon first",PAPER,14)
	_text(324,285,["10 coins, 3 wood, 1 fang", "25 coins, 1 sunstone", "Fully upgraded"][data.inventory.held().rank] if data.weapon >= 0 else "—",GOLD)
	_text(74,317,"4    Reinforce shell vest",PAPER,14)
	_text(324,317,"Reinforced" if data.reinforced else "20 coins, 2 fangs",GOLD)
	for i in 2:
		_box(74+i*250,334,242,37,PANEL)
		_text(88+i*250,358,["5    Sell items","6    Repair weapons"][i],MINT,15)
	_button(MATERIALS,"7    Materials")
	_button(PLANS,"8    Recipes")
	_button(SEAL,"9    Seal for shield")
	if info:
		_box(73,120,495,59,PANEL)
		draw_multiline_string(ThemeDB.fallback_font,Vector2(88,145),info,HORIZONTAL_ALIGNMENT_LEFT,463,14,2,GOLD,TextServer.AUTOWRAP_WORD_SMART)


const Training := preload("res://scripts/training.gd")
const BATCHES := [1,10,100,1000,10000]
const BUY := Rect2(448,372,144,40)
var batch := 0


func _stat_rect(i: int) -> Rect2:
	return Rect2(44+i*139,78,135,41)


# Binary-tree numbering keeps keyboard navigation, prerequisites and the
# visible links in agreement. Each parent sits halfway between its children.
func _node_rect(node: int) -> Rect2:
	var tier := Training.depth(node)
	var width := 8 >> tier
	var first := (node-(1 << tier))*width
	return Rect2(46+139*tier,128+29*first+floori(14.5*(width-1)),126,26)


func _batch_rect(i: int) -> Rect2:
	return Rect2(47+i*77,418,72,32)


func page_key(key: Key) -> void:
	info = ""
	replace_id = -1
	if page=="armor" and key in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
		plan_offsets[row] += 1 if key in [KEY_RIGHT,KEY_D] else -1
		return
	if page=="travel":
		if routes.is_empty():
			return
		match key:
			KEY_UP,KEY_W: row = posmod(row-1,routes.size())
			KEY_DOWN,KEY_S: row = (row+1)%routes.size()
			KEY_LEFT,KEY_A: row = maxi(0,row-ROUTE_ROWS)
			KEY_RIGHT,KEY_D: row = mini(routes.size()-1,row+ROUTE_ROWS)
		return
	if page == "recipes":
		catalog_key(key,false)
		return
	var count := 5 if page in ["armor","enhance"] else 4
	match key:
		KEY_TAB:
			row = (row+1)%count
			col = 1 if page=="skills" else 0
		KEY_UP, KEY_W, KEY_DOWN, KEY_S:
			var step := 1 if key in [KEY_DOWN,KEY_S] else -1
			if col <= 1:
				row = posmod(row+step,count)
			else:
				var first := 1 << Training.depth(col)
				col = first+posmod(col-first+step,first)
		KEY_LEFT, KEY_A:
			if page=="skills": col = maxi(1,col/2)
		KEY_RIGHT, KEY_D:
			if page=="skills" and col < 8: col *= 2
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			if page=="stats": batch = key-KEY_1


func _choice(i: int) -> Rect2:
	var spacing := 54 if page in ["armor","enhance"] else 66
	return Rect2(48,86+i*spacing,544,spacing-5)


func page_tap(point: Vector2) -> void:
	info = ""
	if page=="armor" and not BUY.has_point(point):
		replace_id = -1
		if PLAN_LEFT.has_point(point) or PLAN_RIGHT.has_point(point):
			page_key(KEY_LEFT if PLAN_LEFT.has_point(point) else KEY_RIGHT)
			return
	if page == "recipes":
		_catalog_tap(point,false)
		return
	if page=="travel":
		if BUY.has_point(point):
			world._command(KEY_ENTER)
		elif PREV.has_point(point):
			page_key(KEY_LEFT)
		elif NEXT.has_point(point):
			page_key(KEY_RIGHT)
		else:
			for i in ROUTE_ROWS:
				var index := row/ROUTE_ROWS*ROUTE_ROWS+i
				if index<routes.size() and _route_rect(i).has_point(point):
					row = index
		return
	if BUY.has_point(point):
		world._command(KEY_ENTER)
		return
	if page=="skills":
		for i in 4:
			if _stat_rect(i).has_point(point):
				row = i
				col = 1
				return
		for node in range(1,Training.NODES+1):
			if _node_rect(node).has_point(point):
				col = node
				return
	else:
		for i in (5 if page in ["armor","enhance"] else 4):
			if _choice(i).has_point(point):
				row = i
				return
		if page=="stats":
			for i in BATCHES.size():
				if _batch_rect(i).has_point(point):
					batch = i


func _choice_back(i: int) -> int:
	var rect := _choice(i)
	draw_rect(rect,Color("403144") if row==i else PANEL)
	draw_rect(rect,GOLD if row==i else LINE,false,2 if row==i else 1)
	return int(rect.get_center().y)


const PLAN_LEFT := Rect2(48,366,56,38)
const PLAN_RIGHT := Rect2(184,366,56,38)
var plan_offsets := [0,0,0,0,0]
var replace_id := -1


func armor_plan(data, slot: int) -> int:
	var ids: Array = data.book.choices(slot)
	return -1 if ids.is_empty() else ids[posmod(plan_offsets[slot],ids.size())]


func make_armor(data) -> String:
	var id := armor_plan(data,row)
	if id<0:
		return "Buy a pattern at the outfitter."
	if data.wearing(row) and id!=replace_id:
		replace_id = id
		return "Confirm to put your "+data.equipped_name(row)+" in the bag."
	replace_id = -1
	return data.tailor(row,id,true)


func _armor(data) -> void:
	_text(48,54,"Armor",PAPER,22)
	_text(151,52,"+%d defense from gear" % data.armor_defense(),MINT,15)
	_text(48,73,"Select a slot, then browse its patterns. Shown bonuses are minimums.",SOFT,13)
	var bag: Dictionary = data.bag
	var ready := false
	for i in data.ARMOR.size():
		var y := _choice_back(i)
		_text(61,y+5,data.ARMOR[i][0],GOLD,14)
		var id := armor_plan(data,i)
		var label: String = "No pattern learned"
		var benefit := ""
		if id>=0:
			var basic: bool = id<data.Patterns.FIRST
			label = data.ARMOR[i][1] if basic else data.Patterns.title(id)
			benefit = "+%d DEF" % data.ARMOR[i][3] if basic else data.Patterns.describe(data.Patterns.stats(id,0))
			if not basic:
				label = Inventory.QUALITY[id%8]+" "+label
		_text(123,y-4,label,PAPER if id>=0 else SOFT,fitted_size(label,218,15))
		_text(349,y-4,benefit,MINT,fitted_size(benefit,235,13))
		var equipped := "Nothing equipped"
		if data.wearing(i):
			equipped = "Wearing   "+data.equipped_name(i)+"     "+data.Patterns.describe(data.equipped_stats(i))
		_text(123,y+15,equipped,SOFT,fitted_size(equipped,458,13))
	var count: int = data.book.choices(row).size()
	var plan := armor_plan(data,row)
	if count:
		_button(PLAN_LEFT,"<",count>1)
		_button(PLAN_RIGHT,">",count>1)
		_text(144,390,"%d / %d" % [posmod(plan_offsets[row],count)+1,count],PAPER,14,true)
		var cost: Dictionary = data.ARMOR[row][2] if plan<data.Patterns.FIRST else data.Patterns.cost(plan)
		ready = true
		var needs := PackedStringArray()
		for item in cost:
			var have := int(bag.get(item,0))
			needs.append("%s  %d/%d" % [item,have,cost[item]])
			ready = ready and have>=int(cost[item])
		var line := "     ".join(needs)
		_text(49,423,line,MINT if ready else PAPER,fitted_size(line,387,14))
		_text(259,390,"Materials ready" if ready else "Missing materials",MINT if ready else SOFT,14)
	else:
		_text(49,389,"Visit the shop and choose Recipes to buy patterns.",PAPER,14)
	var action := "Craft & equip"
	if data.wearing(row):
		action = "Confirm" if replace_id==plan and plan>=0 else "Craft & swap"
	if count:
		_button(BUY,action,ready)
	var note := info if info else "Banked gear and learned patterns survive death."
	_text(49,446,note,GOLD if info else SOFT,fitted_size(note,536,13))


func _enhance(data) -> void:
	var blade: Dictionary = data.inventory.held()
	var gems: Array = blade.get("sockets",[])
	var limit := Crystals.capacity(blade)
	var bag: Dictionary = data.bag
	var label: String = Inventory.rarity(blade)+" "+blade.kind if data.weapon>=0 else "Fists"
	_text(48,51,"Enhance",PAPER,21)
	_text(169,50,label,GOLD,15)
	_text(48,73,"%d / %d sockets    •    %d coins" % [gems.size(),limit,bag.Coins],SOFT,13)
	if blade.get("element",""):
		_text(305,73,"Element    "+blade.element,MINT,13)
	for i in Crystals.TYPES.size():
		var y := _choice_back(i)
		var color := Color(Crystals.COLORS[i])
		var kind: String = Crystals.TYPES[i]
		draw_colored_polygon(PackedVector2Array([Vector2(63,y),Vector2(72,y-12),Vector2(81,y),Vector2(72,y+12)]),color)
		_text(90,y-3,kind,color,16)
		_text(90,y+15,Crystals.EFFECT[i],PAPER,13)
		var parts := PackedStringArray()
		for material in Crystals.COST[i]:
			parts.append("%s  %d/%d" % [material,bag.get(material,0),Crystals.COST[i][material]])
		var owned: int = bag.get(Crystals.item(i),0)
		var detail := "%d in bag" % owned if owned else "    ".join(parts)
		if not owned and not data.book.learned.has(data.Patterns.CRYSTAL+i):
			detail = "Recipe undiscovered"
		_text(175,y-3,"Fitted" if kind in gems else detail,MINT if kind in gems else SOFT,13)
		if kind in gems:
			_text(522,y+5,"◆",MINT,16,true)
	var action := Crystals.action(blade,bag,row)
	if action=="Craft & fit" and not data.book.learned.has(data.Patterns.CRYSTAL+row):
		action = "Locked"
	var hint := "One of each type per weapon."
	if not limit:
		hint = "Equip a Fine or rarer weapon."
	elif action=="Locked":
		hint = "Buy crystal recipes at the outfitter."
	elif action=="Remove":
		hint = "Return to bag for %d coins." % Crystals.REMOVE
	elif limit==gems.size():
		hint = "Full. Select a fitted crystal to remove it."
	_text(49,384,hint,PAPER,14)
	_text(49,405,"Crystals are lost if the weapon breaks.",SOFT,13)
	_button(BUY,action,action!="Locked" and limit>0 and (action=="Remove" or gems.size()<limit))
	_text(49,440,info if info else "Sockets by rarity    0 Common    1 Fine    2 Rare    3 Epic+    4 Mythic+    5 Eternal",GOLD if info else SOFT,12)


func open_routes() -> void:
	routes = Waypoints.destinations(world.journey,world.sector)
	menu = true
	page = "travel"
	info = ""
	row = 0
	discard_pending = false


func _route_rect(i: int) -> Rect2:
	return Rect2(51,121+i*48,538,43)


func _waypoints(data) -> void:
	var reason := Waypoints.blocked(world)
	_text(49,54,"Fast travel",PAPER,23)
	_text(212,52,Names.at(world.sector),MINT,15)
	_text(455,94,"%d coins" % data.bag.Coins,GOLD,16)
	if routes.is_empty():
		_text(320,211,"No other shrines linked",GOLD,19,true)
		_text(320,244,"Walk up to a lantern shrine to link it for this life.",PAPER,14,true)
		_text(320,268,"Gold diamonds mark shrines. Linked ones turn mint.",SOFT,14,true)
	else:
		var current := row/ROUTE_ROWS
		_button(PREV,"‹")
		_button(NEXT,"›")
		_text(160,93,"%d / %d"%[current+1,ceili(float(routes.size())/ROUTE_ROWS)],MINT,14,true)
		for i in ROUTE_ROWS:
			var index := current*ROUTE_ROWS+i
			if index>=routes.size(): break
			var entry: Dictionary = routes[index]
			var rect := _route_rect(i)
			draw_rect(rect,Color("403144") if index==row else PANEL)
			draw_rect(rect,GOLD if index==row else LINE,false,2 if index==row else 1)
			var y := int(rect.get_center().y)+5
			_text(65,y,entry.label,PAPER,fitted_size(entry.label,165,15))
			_text(240,y,entry.shrine,MINT,14)
			var needed := mini(entry.danger,Waypoints.Discovery.MAX_LEVEL)
			_text(359,y,"Lv %d"%needed,RED if needed>data.level else SOFT,14)
			_text(518,y,"%d coins"%entry.fare,GOLD if data.bag.Coins>=entry.fare else RED,14,true)
		if data.level<mini(routes[row].danger,Waypoints.Discovery.MAX_LEVEL):
			reason = "Time Veil  •  Reach the destination level before traveling."
		_button(BUY,"Travel",data.bag.Coins>=routes[row].fare and reason.is_empty())
	var rumor := Waypoints.town_hint(world)
	_text(51,382,rumor,MINT,fitted_size(rumor,385,14))
	_text(51,405,info if info else reason,GOLD,12)
	_text(51,436,"Depart at a shrine   •   3 coins + 2 per 800 m, rounded up",SOFT,13)


func _stats(data) -> void:
	var training: Training = data.training
	var stat_points := training.available(data.level,false)
	var amount: int = BATCHES[batch]
	var values := [data.power(),data.defense(),data.max_health(),data.max_stamina()]
	_text(48,54,"Stats",PAPER,22)
	_text(155,53,"%d stat points available" % stat_points,GOLD,15)
	for i in 4:
		var y := _choice_back(i)
		_text(64,y+5,Training.STATS[i],GOLD if i==row else PAPER,17)
		_text(214,y+5,str(values[i]),MINT,16)
		_text(336,y+5,"%d point%s invested" % [training.stats[i],"" if training.stats[i]==1 else "s"],SOFT,14)
	_text(47,382,"%s    +%d base    •    %d point%s" % [Training.STATS[row],Training.GAINS[row]*amount,amount,"" if amount==1 else "s"],PAPER,15)
	_text(47,406,info if info else ("Choose amount" if PlaytestControls.touch else "1–5   Amount      •      Enter   Spend"),GOLD if info else SOFT,13)
	for i in BATCHES.size():
		_button(_batch_rect(i),"×%d" % BATCHES[i],i==batch)
	_button(BUY,"Spend %d" % amount,stat_points>=amount)


func _skill_tree(data) -> void:
	var training: Training = data.training
	var available := training.available(data.level,true)
	_text(48,54,"Skills",PAPER,22)
	_text(155,53,"%d skill points available" % available,MINT,15)
	var values := [data.power(),data.defense(),data.max_health(),data.max_stamina()]
	for i in 4:
		var tab := _stat_rect(i)
		draw_rect(tab,Color("403144") if row==i else PANEL)
		draw_rect(tab,GOLD if row==i else LINE,false,2 if row==i else 1)
		_text(int(tab.get_center().x),95,Training.STATS[i],GOLD if row==i else SOFT,14,true)
		_text(int(tab.get_center().x),111,str(values[i]),PAPER,14,true)
	for node in range(2,Training.NODES+1):
		var a := _node_rect(node/2).get_center()
		var b := _node_rect(node).get_center()
		var x := floorf((a.x+b.x)*0.5)
		var ink := LINE if training.requirement(row,node) else MINT
		draw_polyline(PackedVector2Array([a,Vector2(x,a.y),Vector2(x,b.y),b]),ink,2)
	for node in range(1,Training.NODES+1):
		var rect := _node_rect(node)
		var id := row*Training.NODES+node
		var rank_now := training.ranks[id]
		var locked := not training.requirement(row,node).is_empty()
		var ready := not locked and rank_now<3 and available>=Training.price(node,rank_now)
		var edge := GOLD if col==node else (MINT if rank_now or ready else LINE)
		draw_rect(rect,Color("49364a") if col==node else (Color("1b3a42") if rank_now else PANEL))
		draw_rect(rect,edge,false,2 if col==node else 1)
		_text(int(rect.get_center().x),int(rect.position.y)+16,Training.SKILLS[id][0],SOFT if locked and not rank_now else PAPER,13,true)
		for n in 3:
			_box(int(rect.position.x)+34+n*20,int(rect.position.y)+20,17,3,MINT if rank_now>n else LINE)
	_box(44,364,548,1,LINE)
	if col:
		var id := row*Training.NODES+col
		var skill: Array = Training.SKILLS[id]
		var rank_now := training.ranks[id]
		var cost := Training.price(col,rank_now)
		var required := training.requirement(row,col)
		_text(47,386,"%s    •    Rank %d / 3" % [skill[0],rank_now],GOLD,16)
		var prefix := "Next    " if rank_now<3 else ""
		_text(47,408,prefix + skill[1] % skill[2][mini(2,rank_now)],PAPER,14)
		_button(BUY,"Spend %d" % cost if cost else "Mastered",cost>0 and not required and available>=cost)
		var hint := "Mastered" if not cost else "Cost    %d skill point%s" % [cost,"" if cost==1 else "s"]
		if required:
			hint += "    •    " + required
		if cost and not required and cost > available:
			hint += "    •    Need %d more" % (cost-available)
		_text(47,440,info if info else hint,MINT if info or not required else SOFT,14)


func _training_page(data) -> void:
	_shade(Color("0b0c21cb"))
	_box(36,20,568,440,INK)
	_box(36,20,568,3,GOLD)
	_button(_back_rect(),"‹   Back")
	match page:
		"stats": _stats(data)
		"skills": _skill_tree(data)
		"armor": _armor(data)
		"enhance": _enhance(data)
		"travel": _waypoints(data)
		_: _catalog(data,false)


const MATERIALS := Rect2(74,381,146,38)
const PLANS := Rect2(228,381,146,38)
const SEAL := Rect2(382,381,184,38)
const PLAN_TABS := ["Basics","Orders","Head","Chest","Hands","Legs","Feet"]
const Patterns := preload("res://scripts/patterns.gd")
var plan_tab := 0
const PREV := Rect2(57,71,66,34)
const NEXT := Rect2(183,71,66,34)
const TRACKED := Rect2(260,71,181,34)
const MAKE := Rect2(448,71,134,34)
const TRADE := Rect2(444,348,138,34)
const ROWS := 7


func _plan_tab_rect(i: int) -> Rect2:
	return Rect2(58+75*i,351,72,34)


func _catalog_count(stock: bool) -> int:
	if service!="plans":
		return Inventory.FORAGE.size() if stock else world.journey.book.fields().size()
	match plan_tab:
		0: return 7+Patterns.BASIC.size()-1+Crystals.TYPES.size()
		1: return Inventory.Catalog.LIST.size()
		_: return Patterns.PER_SLOT


func plan_id(index := -1) -> int:
	if index<0:
		index = row
	match plan_tab:
		0:
			if index<7:
				return index
			if index<11:
				return [300,302,303,304][index-7]
			return Patterns.CRYSTAL+index-11
		1: return index+7
		_: return Patterns.FIRST+(plan_tab-2)*Patterns.PER_SLOT+index


func first_entry(stock: bool) -> int:
	var job: Dictionary = world.Errands.tracked(world.journey)
	if service=="plans":
		if job.has("index") and plan_tab==1:
			return job.index
		return 0
	if not job.has("index"):
		return 0
	return int(job.index)+8 if stock else maxi(0,world.journey.book.fields().find(int(job.index)+7))


func catalog_key(key: Key, stock: bool) -> void:
	if service=="plans":
		if key>=KEY_1 and key<=KEY_7:
			plan_tab = key-KEY_1
			row = first_entry(true)
			info = ""
			return
		if key==KEY_TAB:
			plan_tab = 1 if world.Errands.tracked(world.journey).has("index") else 0
	var count := _catalog_count(stock)
	if not count:
		return
	var pages := ceili(float(count)/ROWS)
	match key:
		KEY_UP,KEY_W: row = posmod(row-1,count)
		KEY_DOWN,KEY_S: row = (row+1)%count
		KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D:
			var step := 1 if key in [KEY_RIGHT,KEY_D] else -1
			row = mini(count-1,posmod(row/ROWS+step,pages)*ROWS+row%ROWS)
		KEY_TAB: row = first_entry(stock)
		KEY_HOME: row = 0
	info = ""


func _catalog_tap(point: Vector2, stock: bool) -> void:
	info = ""
	if PREV.has_point(point):
		catalog_key(KEY_LEFT,stock)
	elif NEXT.has_point(point):
		catalog_key(KEY_RIGHT,stock)
	elif TRACKED.has_point(point):
		catalog_key(KEY_TAB,stock)
	elif service=="plans" and point.y>=351:
		for i in PLAN_TABS.size():
			if _plan_tab_rect(i).has_point(point):
				catalog_key(KEY_1+i,true)
	elif stock and row>=8 and TRADE.has_point(point):
		world._command(KEY_T)
	elif MAKE.has_point(point):
		world._command(KEY_ENTER)
	elif Rect2(58,112,524,231).has_point(point):
		var count := _catalog_count(stock)
		var choice := row/ROWS*ROWS+floori((point.y-112)/33)
		if choice<count:
			row = choice


func _catalog(data, stock: bool) -> void:
	if stock:
		_shade(Color("0b0c21cb"))
		_box(36,20,568,440,INK)
		_box(36,20,568,3,GOLD)
		_button(_back_rect(),"‹   Back")
	var bag: Dictionary = data.bag
	var plans: Array = [] if stock else data.book.fields()
	var count := _catalog_count(stock)
	var start := row/ROWS*ROWS
	var buying := service=="plans"
	_text(58,56,("Outfitter    /    Recipes" if buying else "Outfitter    /    Materials") if stock else "Field recipes",PAPER,21)
	if count==0:
		_text(320,200,"No recipes discovered",GOLD,21,true)
		_text(320,234,"Buy recipes at the town shop.",PAPER,15,true)
		_text(320,267,"Armor and crystal plans appear under Armor and Enhance.",SOFT,14,true)
		return
	_button(PREV,"‹")
	_text(153,94,"%d/%d" % [1+row/ROWS,ceili(float(count)/ROWS)],PAPER,13,true)
	_button(NEXT,"›")
	var order: bool = world.Errands.tracked(data).has("index") if buying else first_entry(stock)>0
	_button(TRACKED,"Tracked order" if order else "First page")
	_button(MAKE,("Learned" if data.book.learned.has(plan_id()) else "Buy recipe") if buying else ("Buy one" if stock else "Make"),true)
	for i in range(start,mini(start+ROWS,count)):
		var y := 112+(i-start)*33
		_box(58,y,524,30,Color("453446") if row==i else PANEL)
		if row==i:
			_box(58,y,3,30,GOLD)
		if buying:
			var id := plan_id(i)
			var price: int = data.plan_price(id)
			var known: bool = data.book.learned.has(id)
			var section := "Armor" if Patterns.slot_of(id)>=0 else ("Enhance" if id>=Patterns.CRYSTAL else "Recipes")
			_text(70,y+21,data.plan_name(id),GOLD if row==i else PAPER,14)
			_text(326,y+21,section,SOFT,13)
			_text(453,y+21,"Learned" if known else "%d coins" % price,MINT if known or bag.Coins>=price else SOFT,14)
		elif stock:
			var name: String = Inventory.FORAGE[i]
			_text(70,y+21,name,GOLD if row==i else PAPER,14)
			_text(242,y+21,Market.odds(count,i),SOFT,13)
			_text(352,y+21,"%d held" % bag.get(name,0),SOFT,13)
			_text(463,y+21,"%d coins" % data.price(i),MINT if bag.Coins>=data.price(i) else SOFT,14)
		else:
			var recipe: Array = data.RECIPES[plans[i]]
			_text(70,y+21,recipe[0],GOLD if row==i else PAPER,14)
			var x := 205
			for kind in recipe[1]:
				var cost: int = recipe[1][kind]
				var have := int(bag.get(kind,0))
				_text(x,y+21,"%d/%d %s" % [have,cost,kind],MINT if have>=cost else SOFT,13)
				x += 178 if recipe[1].size()<3 else 122
	if buying:
		for i in PLAN_TABS.size():
			_button(_plan_tab_rect(i),PLAN_TABS[i],i==plan_tab)
		_text(58,410,info if info else "Learn once. Craft from your bag, even after death.",GOLD,14)
		_text(58,438,"%d coins    " % bag.Coins+("Tap a category, then a recipe." if PlaytestControls.touch else "1-7  Category     Tab  Tracked     Enter  Buy"),MINT,13)
		return
	var use := ""
	if stock:
		use = "Sell for %s coins" % Market.material_price(row,true)
		if row>=8:
			var supplies := Inventory.Catalog.barter(row-8)
			var kind: String = Inventory.Catalog.LIST[row-8][Inventory.Catalog.SUPPLY]
			use = "%s   •   %d coins + %d %s" % [Inventory.Catalog.product(row-8),supplies.Coins,supplies[kind],kind]
			_button(TRADE,"T   Trade")
			if not info:
				_text(58,407,"Raw material sells for %s coins" % Market.material_price(row,true),SOFT,14)
	else:
		use = str(data.RECIPES[plans[row]][2])
	_text(58,371,use,PAPER,14)
	_text(58,407,info,GOLD,14)
	_text(58,437,("%d coins    •    " % bag.Coins if stock else "")+("Tap an item to preview" if PlaytestControls.touch else "← / →  Page    •    Tab  Tracked    •    Enter  Confirm"),MINT,13)
