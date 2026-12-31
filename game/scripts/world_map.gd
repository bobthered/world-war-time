extends Control
## North is up. The only source of terrain here is the active slot's journal.
const Chart := preload("res://scripts/cartography.gd")
const Journey := preload("res://scripts/journey.gd")
const HUD := preload("res://scripts/hud.gd")
const ROUTES := Rect2(293,410,161,32)
var camps := PackedVector2Array()
var linked := {}
var passes := ""
const BACK := Rect2(533,8,98,34)
const CENTER := Vector2(320, 227)
const SCALES := [0.125, 0.25, 0.5, 1.0, 2.0, 4.0, 6.0, 8.0, 12.0]
const COLORS := [
	Color.TRANSPARENT, Color("81ac68"), Color("397660"), Color("986083"),
	Color("1055ab"), Color("df928d"), Color("d52c62"), Color("f9d375"), Color("b3a9a2"), Color("589f96")
]
const FOG := Color("171d32")
const AXES := Vector2(1, -1)
const RES := 4
var regions := Chart.Chunk.Terrain.Regions.new()
var journal: Chart
var sector: Vector2i
var slot: int
var anchor: Vector2i
var traveler: Vector2
var goal := {}
var active_gate := {}
var facing: Vector2
var focus: Vector2
var bounds: Rect2
var zoom: int
var textures := {}
var symbols := {}


func open(data: Journey, current: Vector2i, origin: Vector2i, pos: Vector3, direction: Vector3,
		objective := {}, entrance := {}) -> void:
	journal = data.chart
	linked = data.changes.get(Journey.Waypoints.KEY,{})
	active_gate = entrance
	goal = objective if objective.has("metres") and (objective.has("search_radius") or journal.revealed(objective.metres)) else {}
	slot = data.slot
	sector = current
	anchor = origin / Chart.SIZE
	traveler = Vector2(pos.x, pos.z)
	facing = Vector2(direction.x, direction.z).normalized()
	focus = traveler
	bounds = Rect2(traveler, Vector2.ZERO)
	for key: Vector2i in journal.tiles:
		var corner := Vector2((key - anchor) * Chart.SIZE) * AXES
		bounds = bounds.expand(corner).expand(corner + Vector2(Chart.SIZE, -Chart.SIZE))
	zoom = 6
	for camp in camps:
		bounds = bounds.expand(camp)
		while zoom>0 and (camp-traveler).length()*_scale()>150:
			zoom -= 1
	if goal.has("search_radius") and goal.local:
		var marker := Vector2(goal.target.x,goal.target.z)
		bounds = bounds.expand(marker)
		while zoom>0 and (marker-traveler).length()*_scale()>150:
			zoom -= 1
	show()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		journal = null
		textures.clear()
		symbols.clear()


func _scale() -> float:
	return SCALES[zoom]


func _pan(pixels: Vector2) -> void:
	focus = (focus + pixels / _scale()).clamp(bounds.position, bounds.end)
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if move != Vector2.ZERO:
			_pan(move * 260.0 * delta)


func handle_key(code: Key) -> void:
	match code:
		KEY_SPACE, KEY_HOME:
			focus = traveler
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			zoom = mini(zoom + 1, SCALES.size() - 1)
		KEY_MINUS, KEY_KP_SUBTRACT:
			zoom = maxi(zoom - 1, 0)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_pan(-event.relative)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			handle_key(KEY_PLUS)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			handle_key(KEY_MINUS)
	accept_event()


func _tile(key: Vector2i) -> Texture2D:
	if textures.has(key):
		return textures[key]
	var pixels := Chart.SIDE * RES
	var image := Image.create(pixels, pixels, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var cells: PackedByteArray = journal.tiles[key]
	var owner := Chart.Discovery.region(Vector3.ZERO,key*Chart.SIZE)
	var single := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE].all(func(d):return Chart.Discovery.region(Vector3.ZERO,(key+d)*Chart.SIZE)==owner)
	var icons := []
	for i in cells.size():
		var kind := cells[i]
		if kind == Chart.UNKNOWN:
			continue
		if kind == Chart.ARCH:
			var area := Chart.Discovery.coordinate(Vector3.ZERO,key*Chart.SIZE)
			if not active_gate or area != Vector2i(active_gate.x,active_gate.y):
				kind = Chart.TRAIL
		var x := i % Chart.SIDE
		var y := i / Chart.SIDE
		var px := x * RES
		var py := (Chart.SIDE - 1 - y) * RES
		var seed_value := absi(hash(Vector2i(x, y) + key * Chart.SIDE))
		var tone: Color = Color("373348") if kind==Chart.RIDGE else (regions.colors[kind-Chart.LAND] if kind >= Chart.LAND else COLORS[kind])
		if not single:
			owner = Chart.Discovery.region(Vector3.ZERO,key*Chart.SIZE+Vector2i(x,y)*Chart.STEP+Vector2i.ONE)
		var hue: int = journal.hues.get(owner,0)
		if kind>=Chart.LAND and journal.layouts.has(owner):
			var cell: Dictionary = journal.layouts[owner]
			var local := Vector2(key*Chart.SIZE+Vector2i(x,y)*Chart.STEP+Vector2i.ONE-owner*800)
			var first := Chart.Chunk.Terrain.Regions.shifted(regions.colors[cell.low],hue)
			var second := Chart.Chunk.Terrain.Regions.shifted(regions.colors[cell.high],hue)
			tone = first.lerp(second,Chart.Chunk.Terrain.Regions.blend(cell,local))
		elif kind>=Chart.LAND or kind==Chart.TRAIL:
			tone = Chart.Chunk.Terrain.Regions.shifted(tone,hue)
		image.fill_rect(Rect2i(px, py, RES, RES), tone)
		if kind == Chart.SHRINE or kind == Chart.ARCH:
			var spot := Vector2(x * Chart.STEP, -y * Chart.STEP)
			if kind == Chart.ARCH:
				spot += Vector2(1, -1)
			var area := Chart.Discovery.coordinate(Vector3.ZERO,key*Chart.SIZE)
			icons.append([spot, kind, linked.has(Journey.Waypoints.key(area))])
		elif kind == Chart.HOUSE:
			var north := y < Chart.SIDE - 1 and cells[i + Chart.SIDE] == Chart.HOUSE
			var south := y > 0 and cells[i - Chart.SIDE] == Chart.HOUSE
			if not north:
				image.fill_rect(Rect2i(px, py, 4, 1), Color("ffb263"))
			if not south:
				image.fill_rect(Rect2i(px, py + 1, 4, 3), Color("673c42"))
				image.fill_rect(Rect2i(px + 1, py + 2, 2, 1), Color("ffd485"))
		elif kind == Chart.RIDGE:
			image.fill_rect(Rect2i(px,py,3,1),Chart.Chunk.Terrain.Regions.shifted(Color("a3a1ab"),hue))
		elif kind == Chart.WATER:
			# Keep the saved cell boundary. Group the ink and vary glint length
			# in absolute map coordinates so a chunk seam cannot restart a wave.
			var cluster := (Vector2i(x,y)+key*Chart.SIDE)
			var wash := posmod(hash((Vector2(cluster)*.5).floor()),4)
			var water: Color = [Color("114394"),Color("145ab7"),tone,tone][wash]
			image.fill_rect(Rect2i(px,py,RES,RES),Chart.Chunk.Terrain.Regions.shifted(water,hue))
			if seed_value%5<3:
				image.fill_rect(Rect2i(px,py+seed_value%4,2+seed_value%3,1),Chart.Chunk.Terrain.Regions.shifted(Color("42d6e5"),hue))
		elif kind == Chart.TRAIL:
			image.fill_rect(Rect2i(px, py + 3, 3, 1), tone.darkened(0.13))
	textures[key] = ImageTexture.create_from_image(image)
	symbols[key] = icons
	return textures[key]


func _text(x: int, y: int, label: String, color: Color, size := 13) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _box(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2i(x, y, w, h), color)


func _diamond(p: Vector2, r: int, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP * r, p + Vector2.RIGHT * r,
		p + Vector2.DOWN * r, p + Vector2.LEFT * r]), color)


func _pointer(p: Vector2, axis: Vector2, size: float, color: Color) -> void:
	var side := axis.orthogonal() * size * 0.58
	var back := p - axis * size * 0.65
	draw_colored_polygon(PackedVector2Array([p + axis * size, back + side,
		p - axis * size * 0.33, back - side]), color)


func _arch(p: Vector2) -> void:
	_box(p.x - 6, p.y - 5, 13, 11, HUD.INK)
	_box(p.x - 4, p.y - 3, 9, 9, HUD.PAPER)
	_box(p.x - 2, p.y, 5, 6, HUD.INK)


func _region_label(point: Vector2i, center: Vector2) -> void:
	# Center each name below its lantern to leave space for quest flags.
	# The lanterns are evenly spaced even where Voronoi sites cluster.
	var caption := Chart.Discovery.Names.at(point)
	var font := ThemeDB.fallback_font
	var size := 11 if _scale() < 0.25 else 13
	var lines := PackedStringArray([caption])
	if font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > Chart.Discovery.METRES * _scale() - 10:
		lines = caption.split(" ")
	var y := int(center.y) + 22
	for line in lines:
		var width := ceili(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
		var x := int(center.x) - width / 2
		_box(x - 3, y - size, width + 6, size + 4, HUD.INK)
		_text(x, y, line, HUD.MINT if point == sector else HUD.PAPER, size)
		y += size + 3


func _draw() -> void:
	if journal == null:
		return
	draw_rect(Rect2(-get_parent().offset,get_viewport_rect().size),FOG)
	draw_rect(Rect2(0,0,640,480),HUD.LINE,false,2)
	var center := CENTER - (focus * _scale()).round()
	var size := int(_scale() * Chart.SIZE)
	var icons := []
	for key: Vector2i in journal.tiles:
		var corner := center + Vector2(key - anchor) * AXES * size
		var rect := Rect2(corner - Vector2(0, size), Vector2.ONE * size)
		if not rect.intersects(Rect2(0, 50, 640, 355)):
			continue
		draw_texture_rect(_tile(key), rect, false)
		for icon in symbols[key]:
			icons.append([corner + icon[0] * _scale(), icon[1], icon[2]])
	# At regional scales label only sectors actually entered by this traveler.
	if _scale() <= 0.5:
		for point: Vector2i in journal.sectors:
			var relative := point * Chart.Discovery.METRES - anchor * Chart.SIZE
			var bottom := center + Vector2(relative) * AXES * _scale()
			var span := Chart.Discovery.METRES * _scale()
			var rect := Rect2(bottom - Vector2(span, 2*span), Vector2.ONE * span * 3)
			if not rect.intersects(Rect2(0, 50, 640, 355)):
				continue
			var border := Chart.Discovery.polygon(point)
			for i in border.size():
				border[i] = (bottom + border[i] * AXES * _scale()).round()
			border.append(border[0])
			draw_polyline(border,Color("697594"),1)
			_region_label(point, bottom + Vector2(span, -span) * 0.5)
	for icon in icons:
		var p: Vector2 = icon[0]
		if icon[1] == Chart.SHRINE:
			var radius := 10 if _scale() >= 1.0 else 5
			_diamond(p, radius, HUD.INK)
			_diamond(p, radius - 2, HUD.MINT if icon[2] else HUD.GOLD)
			if radius >= 10:
				_diamond(p, 4, HUD.INK)
		elif _scale() >= 1.0:
			_arch(p)
	for camp in camps:
		var pos := center+(camp*_scale()).round()
		if Rect2(10,54,620,338).has_point(pos):
			_diamond(pos,10,HUD.INK)
			_text(int(pos.x)-2,int(pos.y)+5,"!",HUD.GOLD,14)
	if goal:
		var marker := center + (Vector2(goal.target.x, goal.target.z) * _scale()).round()
		if goal.has("search_radius"):
			var radius := maxf(4.0,goal.search_radius*_scale())
			draw_circle(marker,radius,Color(HUD.GOLD,0.12))
			draw_arc(marker,radius,0,TAU,48,HUD.GOLD,1.5)
		# A flag stays distinct from the shrine's gold diamond.
		_box(marker.x-2,marker.y-15,4,18,HUD.INK)
		_box(marker.x,marker.y-15,13,10,HUD.INK)
		_box(marker.x,marker.y-14,11,8,HUD.GOLD)
		_box(marker.x,marker.y-14,1,15,HUD.PAPER)
		var width := ceili(ThemeDB.fallback_font.get_string_size(goal.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
		_box(int(marker.x)-width/2-5,int(marker.y)-36,width+10,19,HUD.INK)
		_text(int(marker.x)-width/2,int(marker.y)-22,goal.label,HUD.GOLD,12)
	var player := center + (traveler * _scale()).round()
	var factor := 1.0 if _scale() >= 1.0 else 0.62
	_pointer(player, facing, 17 * factor, HUD.INK)
	_pointer(player, facing, 12 * factor, HUD.PAPER)
	_pointer(player, facing, 7 * factor, Color("168384"))
	_frame()


func _frame() -> void:
	_box(0, 0, 640, 50, HUD.INK)
	_box(0, 49, 640, 1, HUD.LINE)
	_diamond(Vector2(25, 25), 10, HUD.GOLD)
	_diamond(Vector2(25, 25), 6, HUD.INK)
	_text(44, 33, "World map", HUD.PAPER, 22)
	var place := Chart.Discovery.Names.at(sector)
	_text(188, 21 if passes else 30, place, HUD.MINT, HUD.fitted_size(place, 176, 14))
	if passes:
		var route := "Pass Lv   "+passes
		_text(188,39,route,HUD.GOLD,HUD.fitted_size(route,179,12))
	var count := journal.sectors.size()
	_text(374, 30, "%d sector%s explored" % [count, "" if count == 1 else "s"], HUD.SOFT)
	draw_rect(BACK,HUD.PANEL)
	_text(549,30,"‹   Back",HUD.MINT,15)
	_box(584, 63, 39, 60, HUD.INK)
	_text(598, 80, "N", HUD.PAPER, 12)
	_pointer(Vector2(603, 101), Vector2.UP, 15, HUD.GOLD)
	var meters := 10
	while meters * _scale() < 50:
		meters *= 2
	var width := int(meters * _scale())
	_box(14, 369, width + 66, 24, HUD.INK)
	_box(23, 382, width, 2, HUD.PAPER)
	for i in [0, width / 2, width - 2]:
		_box(23 + i, 378, 2, 6, HUD.PAPER)
	_text(31 + width, 385, "%d m" % meters, HUD.PAPER, 12)
	_box(0, 405, 640, 75, HUD.INK)
	_box(0, 405, 640, 1, HUD.LINE)
	_pointer(Vector2(24, 426), Vector2.UP, 8, HUD.PAPER)
	_text(37, 431, "You", HUD.PAPER)
	_diamond(Vector2(91, 426), 7, HUD.GOLD)
	_diamond(Vector2(91, 426), 3, HUD.INK)
	_text(105, 431, "Shrine", HUD.PAPER)
	_arch(Vector2(171, 426))
	_text(183,431,"Gate",HUD.PAPER)
	draw_rect(ROUTES,HUD.PANEL)
	_diamond(Vector2(313,426),7,HUD.MINT)
	_diamond(Vector2(313,426),3,HUD.INK)
	_text(330,431,"Waypoints  •  %d" % linked.size(),HUD.MINT,14)
	for i in 8:
		var x := 18+i*78
		for palette in 8:
			_box(x+3*(palette%4),451+5*(palette/4),3,5,regions.colors[i*8+palette])
		_text(x+14,461,regions.TYPES[i].capitalize(),HUD.PAPER,12)
	_text(560,431,"Slot %d" % slot,HUD.GOLD,13)
