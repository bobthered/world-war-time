extends Control
## All coordinates here are native 640×480 pixels.
const INK := Color("141529")
const PANEL := Color("20223b")
const LINE := Color("49496a")
const PAPER := Color("fff1ce")
const GOLD := Color("ffc462")
const MINT := Color("74e5ca")
const SOFT := Color("bbc3d9")
const RED := Color("f05c60")

var menu := false
var shop := ""
var message := ""
var remaining := 0.0
var prompt := ""
var biome := ""
var saves := []
var info := ""
var active := false

@onready var world := get_parent().get_parent()
@onready var daylight: ShaderMaterial = $"../Daylight".material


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
	var lights := PackedVector2Array()
	var camera := get_viewport().get_camera_3d()
	for source in get_tree().get_nodes_in_group("lights"):
		var p := camera.unproject_position(source.global_position)
		if Rect2(-74, -74, 788, 628).has_point(p) and lights.size() < 8:
			lights.append(p)
	daylight.set_shader_parameter("count", lights.size())
	if not lights.is_empty():
		daylight.set_shader_parameter("lights", lights)
	daylight.set_shader_parameter("hour", world.journey.hour)
	daylight.set_shader_parameter("hurt", clampf((world.player.invulnerable - 0.5) * 2.3, 0, 1))


func _process(delta: float) -> void:
	active = world.started
	if active:
		if not menu:
			remaining = maxf(0, remaining - delta)
		update_light()
	queue_redraw()


func _box(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2i(x,y,w,h), color)


func _text(x: int, y: int, text: String, color := PAPER, size := 13, centered := false) -> void:
	var font := ThemeDB.fallback_font
	if centered:
		x -= roundi(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2)
	draw_string(font, Vector2(x,y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _bar(x: int, y: int, w: int, value: float, total: float, color: Color) -> void:
	var pixels := roundi(w * clampf(value / total, 0, 1))
	_box(x,y,w,7,LINE)
	_box(x,y,pixels,7,color.darkened(0.22))
	_box(x,y,pixels,4,color)


func _tag(y: int, text: String, color: Color) -> void:
	var width := ceili(ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) + 24
	_box(320-width/2,y-16,width,23,INK)
	_box(320-width/2,y-16,3,23,color)
	_text(320,y,text,color,13,true)


func _draw() -> void:
	if not active and not menu:
		return
	var data = world.journey
	if not shop.is_empty():
		_merchant(data)
		return
	var minutes := int(data.hour * 60.0)
	_box(9,9,179,42,INK)
	_box(12,12,34,36,PANEL)
	_text(29,25,"LV",GOLD,10,true)
	_text(29,42,str(data.level),PAPER,15,true)
	_bar(51,15,98,data.health,data.max_health(),RED)
	_bar(51,28,98,data.stamina,data.max_stamina(),MINT)
	_box(51,41,98,3,LINE)
	_box(51,41,roundi(98.0*data.xp/data.target_xp()),3,GOLD)
	_text(154,23,str(data.health),PAPER,11)
	_text(154,36,str(int(data.stamina)),MINT,11)
	_box(466,9,165,60,INK)
	_text(476,26,biome,PAPER,13)
	_text(599,26,"%02d:%02d" % [minutes/60,minutes%60],GOLD,12,true)
	_text(476,43,"Sector %d, %d" % [world.sector.x, world.sector.y],SOFT,11)
	_text(599,43,"Slot %d" % data.slot,SOFT,11,true)
	if world.cache.recipes.has(world.sector):
		var recipe: Dictionary = world.cache.recipes[world.sector]
		var level := int(recipe.difficulty.level)
		_text(476,60,"Danger   Lv %d" % level,RED if level > data.level else GOLD,12)
		var stage: int = data.bounty(recipe.id)
		if stage == 1 or stage == 2:
			_box(9,58,179,24,INK)
			_text(17,75,"Hunt the wolf west of town" if stage == 1 else "Return to Mira",MINT,12)
	if world.player.guarding:
		_tag(394,"PARRY" if world.player.parry_time > 0 else "GUARD",MINT)
	elif world.player.chain_time > 0 and world.player.combo > 0:
		_tag(394,"Strike   %d / 3" % world.player.combo,GOLD)
	if remaining > 0:
		_tag(103,message,GOLD)
	if not prompt.is_empty():
		_tag(420,"E    " + prompt,MINT)
	if not data.fault.is_empty():
		_tag(130,data.fault,RED)
	_box(0,451,640,29,INK)
	_text(13,470,"Shift  Run    Space  Roll    J  " + data.WEAPONS[data.weapon] + "    K  Guard    E  Use    Q  Switch    H  Heal    I  Inventory    M  Map",PAPER,12)
	if menu:
		_inventory(data)


func _inventory(data) -> void:
	_box(0,0,640,480,Color(0.03,0.025,0.10,0.76))
	_box(65,40,510,400,INK)
	_box(65,40,510,3,GOLD)
	_text(86,76,"Traveler  /  Slot %d" % data.slot,PAPER,22)
	_text(405,74,"I  or  Esc    Return",SOFT,14)
	_text(86,101,"Level %d     •     %d / %d XP" % [data.level,data.xp,data.target_xp()],GOLD)
	_text(310,101,"Attack %d     Defense %d     HP %d" % [data.power(),data.defense(),data.max_health()])
	_box(86,114,468,1,LINE)
	_text(86,139,"PACK",MINT,12)
	_text(281,139,"EQUIPMENT",MINT,12)
	var items: Array = data.ITEMS + data.MATERIALS
	for i in items.size():
		var item: String = items[i]
		_text(86,156+16*i,item,PAPER,12)
		_text(210,156+16*i,str(data.bag[item]),GOLD,12)
	var tier: int = data.ranks[data.weapon]
	var rarity: String = ["Common", "Rare", "Epic"][tier]
	var tone: Color = [PAPER, MINT, GOLD][tier]
	_text(281,162,"Q     " + data.gear() + ("   •   " + rarity if tier else ""),tone)
	_text(281,184,"H     Use an herb  (+35 HP)")
	_text(281,206,"Shell vest equipped" if data.armored else "C     Craft shell vest   (+5 defense)")
	_text(281,228,("Reinforced  +14" if data.reinforced else "Armor fitted  +5") if data.armored else "Needs  3 wood  +  2 shells",SOFT,12)
	_box(86,244,468,1,LINE)
	_text(86,267,"PLAYTHROUGHS",MINT,12)
	_text(301,267,"1 / 2 / 3    Save and switch",SOFT,12)
	for i in 3:
		var selected: bool = data.slot == i+1
		_box(86,279+i*34,468,31,PANEL if selected else Color("191b32"))
		_text(98,299+i*34,"Slot %d" % (i+1),GOLD if selected else PAPER)
		_text(189,299+i*34,saves[i],SOFT)
		if selected:
			_text(489,299+i*34,"Active",MINT,12)
	_text(86,397,"B    " + data.STYLES[data.style] + "    •    " +
		("Styles unlock at level 2" if data.level < 2 else data.BONUSES[data.style] + "    •    Switch style"),MINT,13)
	_text(86,422,info if not info.is_empty() else "F5   Save now        F2   Diagnostics from the world",GOLD,13)


func _merchant(data) -> void:
	_box(0,0,640,480,Color(0.03,0.025,0.10,0.68))
	_box(52,46,536,388,INK)
	_box(52,46,536,3,GOLD)
	_text(74,83,"Mira   /   Outfitter",GOLD,22)
	_text(458,80,"E or Esc   Leave",SOFT)
	_text(74,112,"%d coins     %d wood     %d fangs     %d sunstones" % [
		data.bag.Coins,data.bag.Wood,data.bag.Fangs,data.bag.Sunstones],MINT,14)
	_box(74,128,492,96,PANEL)
	var stage: int = data.bounty(shop)
	_text(88,151,"THE WESTERN HUNT",GOLD)
	_text(88,176,["A wolf stalks the road west of the shrine. Will you hunt it?",
		"Go west past the pond. Watch for its charge and parry late.",
		"The road is safe again. You earned this sunstone.",
		"Thanks to you, the western road is open."][stage],PAPER)
	_text(88,207,["1    Accept bounty     •     20 coins, 1 sunstone and 30 XP",
		"Bounty active     •     Defeat the wolf and return to Mira",
		"1    Claim bounty     •     20 coins, 1 sunstone and 30 XP",
		"Bounty complete"][stage],MINT)
	_text(74,253,"2    Buy a healing herb",PAPER,14)
	_text(324,253,"6 coins",GOLD)
	_text(74,285,"3    Improve " + data.gear(),PAPER,14)
	_text(324,285,["10 coins, 3 wood, 1 fang", "25 coins, 1 sunstone", "Fully upgraded"][data.ranks[data.weapon]],GOLD)
	_text(74,317,"4    Reinforce shell vest",PAPER,14)
	_text(324,317,"Reinforced" if data.reinforced else "20 coins, 2 fangs",GOLD)
	_box(74,340,492,1,LINE)
	_text(74,369,info if info else "I work on the weapon you carry. Switch with Q before trading.",MINT)
	_text(74,407,"Tempered  +7 attack     Sunforged  +18 attack     Reinforce  +9 defense",SOFT,12)
