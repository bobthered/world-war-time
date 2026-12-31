extends Control
## The curtain sits above all menus. It never consumes a button press.
var animation: Tween
var fallen := false
var shade := 0.0
var words := 0.0
var blackout := 0.0


func _ready() -> void:
	size = Vector2(640,480)
	mouse_filter = MOUSE_FILTER_IGNORE


func _begin() -> void:
	if animation:
		animation.kill()
	animation = create_tween()


func _process(_delta: float) -> void:
	if animation:
		queue_redraw()
		if not animation.is_running():
			animation = null


func menu(opening: bool) -> void:
	if fallen:
		return
	_begin()
	blackout = 0.0
	shade = 0.62 if opening else 0.36
	animation.tween_property(self,"shade",0.0,0.19).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


var farewell := ""


func death(earned := 0, balance := 0) -> void:
	var reward := "+1 Echo" if earned==1 else "+%d Echoes"%earned
	farewell = "%s   •   %d banked   •   Menu → Echoes"%[reward,balance]
	_begin()
	fallen = true
	shade = 0.0
	words = 0.0
	blackout = 0.0
	animation.tween_property(self,"shade",0.9,0.45)
	animation.parallel().tween_property(self,"words",1.0,0.4).set_delay(0.25)
	animation.tween_interval(1.85)
	animation.tween_property(self,"blackout",1.0,0.5)


func arrive() -> void:
	_begin()
	fallen = false
	words = 0.0
	shade = 0.0
	blackout = 1.0
	animation.tween_property(self,"blackout",0.0,0.55)


func _draw() -> void:
	var bounds := Rect2(-get_parent().offset,get_viewport_rect().size)
	if shade > 0:
		draw_rect(bounds,Color(0.055,0.03,0.1,shade))
	if fallen and words > 0:
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(175,174,290,2),Color(0.83,0.4,0.28,words))
		draw_string(font,Vector2(0,222),"YOU DIED",HORIZONTAL_ALIGNMENT_CENTER,640,36,Color(1,0.42,0.34,words))
		draw_string(font,Vector2(0,258),"Carried gear lost   •   Bank vault safe",HORIZONTAL_ALIGNMENT_CENTER,640,16,Color(1,0.91,0.77,words))
		draw_string(font,Vector2(0,291),"Returning to Lantern Vale at level 1",HORIZONTAL_ALIGNMENT_CENTER,640,14,Color(0.93,0.72,0.42,words))
		draw_string(font,Vector2(0,324),farewell,HORIZONTAL_ALIGNMENT_CENTER,640,16,Color(.68,.84,1.,words))
		draw_rect(Rect2(175,343,290,2),Color(0.83,0.4,0.28,words))
	if blackout > 0:
		draw_rect(bounds,Color(0.025,0.02,0.06,blackout))
