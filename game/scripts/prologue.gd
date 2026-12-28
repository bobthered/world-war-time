extends "res://scripts/title_art.gd"
## Each card holds for the reader. The world starts only after the final card or Skip.
signal finished

const PLATES := preload("res://assets/prologue.png")
const CARDS := [
	["The truce", "ORRIN   /   LANTERN VALE",
		"“Three strokes at noon. On the third, both armies would\nlay down their weapons. I stood under that bell myself.\nI heard it ring twice.”"],
	["The stolen hour", "VALE   /   LAMP KEEPER",
		"“Noon vanished. The keeper sent his hound to fetch it.\nIt came back with two shadows. The Bell Hound had\nswallowed the third stroke.”"],
	["The same dawn", "NELL   /   FIELD HOSPITAL",
		"“I buried the boy in the red scarf yesterday. At dawn he\nwas back on my table. The dead fight the same battle\nevery day, and they’re still shelling the hospital.”"],
	["The keeper’s key", "MIRA   /   OUTFITTER",
		"“A wolf took our courier on the west road. He had the\nbelfry key. Get it back and ring that bell for us.”"]
]
const SKIP := Rect2(14,421,148,48)
const BACK := Rect2(346,421,116,48)
const NEXT := Rect2(476,421,144,48)
const MIST := Color("b5bbd6")
@onready var touch: bool = get_node("/root/PlaytestControls").touch
var card := 0
var motion := true
var done := false
var campaign := false
var replay := false


func _ready() -> void:
	size = Vector2(640,480)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(motion)
	_show_card(0)


func _show_card(number: int) -> void:
	if done:
		return
	if number >= CARDS.size():
		done = true
		get_node("/root/GameSound").score("vale")
		finished.emit()
		return
	card = maxi(0,number)
	elapsed = 0.0
	get_node("/root/GameSound").score("wardens" if card in [1,2] else "vale")
	queue_redraw()


func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()


func tap(point: Vector2) -> void:
	if SKIP.has_point(point):
		_show_card(CARDS.size())
	elif BACK.has_point(point) and card > 0:
		_show_card(card-1)
	elif NEXT.has_point(point) or point.y < 415:
		_show_card(card+1)


func _input(event: InputEvent) -> void:
	if done or get_node("/root/PlaytestControls").display_shortcut(event):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		match event.keycode:
			KEY_ESCAPE, KEY_END: _show_card(CARDS.size())
			KEY_LEFT, KEY_BACKSPACE: _show_card(card-1)
			KEY_RIGHT, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER: _show_card(card+1)
	elif not touch and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		tap(get_global_transform_with_canvas().affine_inverse()*event.position)


func _draw() -> void:
	draw_rect(Rect2(-get_global_transform_with_canvas().origin,get_viewport_rect().size),NIGHT)
	var half := PLATES.get_size()*0.5
	var cell := Rect2(Vector2(card%2,card/2)*half,half).grow_individual(-4,-14,-4,-14)
	var view := Rect2(0,0,640,300)
	draw_texture_rect_region(PLATES,view,cell)
	if motion:
		# Dust and ash float independently of the still illustrations.
		rng.seed = 481 + card
		for i in 30:
			var x := rng.randf()*640
			var y := fposmod(rng.randf()*300 - elapsed*(7+i%11),300.0)
			var alpha := sin(y*PI/300.0)*0.8
			rect(x+sin(elapsed+x)*6,y,2,2,Color(GOLD,alpha))
		rect(0,0,640,300,Color(NIGHT,1.0-smoothstep(0,0.36,elapsed)))
	for i in 24:
		rect(0,228+3*i,640,3,Color(NIGHT,smoothstep(0,23,i)))
	label(26,295,CARDS[card][0],IVORY,25)
	var speaker: String = CARDS[card][1]
	label(27,321,speaker,GOLD,13)
	for i in CARDS.size():
		var tone := GOLD if i <= card else Color("494561")
		rect(516+26*i,313,18,3,tone)
	var lines: PackedStringArray = CARDS[card][2].split("\n")
	if campaign and card==CARDS.size()-1:
		lines = PackedStringArray(["“A beast ran Tess off the west road. Her wagon is red.",
			"Find her. Then come to my shop for the keeper’s key.”"])
	for i in lines.size():
		label(26,347+25*i,lines[i],Color("f2f0e9"),19)
	if card == CARDS.size()-1:
		label(26,402,"Search the west road for Tess." if campaign else "Find Mira west of the shrine. Take her wolf bounty.",Color("86e4cc"),17)
	rect(24,414,592,1,Color("403b53"))
	label(28,451,"Skip intro",MIST,15)
	if card > 0:
		label(404,451,"‹   Back",IVORY,16,true)
	draw_rect(NEXT.grow(-3),GOLD)
	var action := "Next"
	if card == CARDS.size()-1:
		action = "Done" if replay else "Begin"
	label(548,451,action + "   ›",NIGHT,18,true)
