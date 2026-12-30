extends RefCounted
## Crisp native-resolution overlay. World art still passes through the 480p viewport.
const Names := preload("res://scripts/sector_names.gd")
const NAVY := Color("101835e0")
const EDGE := Color("8496bf88")
const PAPER := Color("fff2e0")
const SOFT := Color("cdbce3")
const CYAN := Color("2cf2db")
const PINK := Color("ff2868")
const AMBER := Color("ffc660")
const BLUE := Color("20325c")
const FIST := ["  cc cw"," cwwcwwc"," wcwcwwwc"," cccwccwc","bwbbbbbbc","bwwwwwwbc"," bwwwwbc","  bbbbc","  ccccc"]
const TUNIC := ["  c   c"," ccw wcw","ccccwcccc","ccmmmmmcc","  mmmmm","  mmmmm","  bbgbb","  mmmmm","  ccccc"]
const HELM := ["    r","   rrr","  ccrcc"," cwwcgcc"," cwcgccc","ggggggggg"," c  g  c"," c  g  c"," c     c"]
const HAIR := ["   abbb    ","  abbbbaaa "," babbbbbba "," abbbabbbba"," abaa abbaa"," a       aa"]
const VISOR := ["    rr    ","    rr    ","  wwwccc  "," wccwgccc "," ccccgccc ","gggggggggg"," c      c "," c      c "]
const FACE := ["  ssssss  "," ssssssss "," ssssssss "," ssksskss "," ssksskss ","  ssssss  ","   rrrr   "]

# 5x7 original uppercase bitmap face. Each hex byte is one column, LSB at top.
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/:-+. !?'"
const COLUMNS := [
	"7e0909097e","7f49494936","3e41414122","7f4141221c","7f49494941","7f09090901",
	"3e4149497a","7f0808087f","00417f4100","204040403f","7f08142241","7f40404040",
	"7f020c027f","7f0204087f","3e4141413e","7f09090906","3e4151215e","7f09192946",
	"2649494932","01017f0101","3f4040403f","1f2040201f","7f2018207f","6314081463",
	"0304780403","6151494543","3e4141413e","00427f4000","6251494946","2241494936",
	"1814127f10","2745454539","3e49494932","0161110907","3649494936","264949493e",
	"6010080403","0000360000","0808080808","08083e0808","0000600000","0000000000",
	"00005f0000","0201510906","0000030000"
]
static var alphabet: Texture2D
var icons := {}


# Pack the typeface into one nearest-filtered atlas for canvas batching.
static func atlas() -> Texture2D:
	if not alphabet:
		var bitmap := Image.create(6*LETTERS.length(),7,false,Image.FORMAT_RGBA8)
		for i in LETTERS.length():
			for x in 5:
				var column := String(COLUMNS[i]).substr(x*2,2).hex_to_int()
				for y in 7:
					if column & (1<<y):
						bitmap.set_pixel(i*6+x,y,Color.WHITE)
		alphabet = ImageTexture.create_from_image(bitmap)
	return alphabet


func _fallback(text: String) -> bool:
	for ch in text.to_upper():
		if not ch in LETTERS: return true
	return false


func label(ui,x: float,y: float,text: String,color: Color,limit := 500,size := 1.0) -> void:
	# Extra stroke width keeps the face legible under fractional phone scaling.
	if PlaytestControls.touch:
		size = maxf(size,1.35)
	var scale := minf(size,float(limit)/maxi(1,text.length()*6-1))
	if scale<.925 or _fallback(text):
		var font := ThemeDB.fallback_font
		var clipped := text
		while clipped.length()>1 and font.get_string_size(clipped,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x>limit:
			clipped = clipped.left(-1)
		if clipped.length()<text.length(): clipped = clipped.left(-2)+".."
		ui.draw_string(font,Vector2(x,y+8),clipped,HORIZONTAL_ALIGNMENT_LEFT,limit,10,color)
		return
	for ch in text.to_upper():
		if ch!=" ":
			var index := LETTERS.find(ch)
			if index<0: index = LETTERS.find("?")
			ui.draw_texture_rect_region(atlas(),Rect2(x,y,5*scale,7*scale),Rect2(index*6,0,5,7),color)
		x += 6*scale


func icon(ui,name: String,rows: Array,p: Vector2,scale: int) -> void:
	if not icons.has(name):
		var palette: Dictionary = ui.PAINT.duplicate()
		palette.merge({"s":Color("ffb587"),"a":Color("4d263a"),"k":Color("181535"),
			"r":PINK,"c":Color("8ba8d4"),"b":Color("ad5052")},true)
		var bitmap := Image.create(11,rows.size(),false,Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				var ink: String = rows[y][x]
				if ink!=" ": bitmap.set_pixel(x,y,palette[ink])
		icons[name] = ImageTexture.create_from_image(bitmap)
	ui.draw_texture_rect(icons[name],Rect2(p,Vector2(11,rows.size())*scale),false)


func plate(ui,rect: Rect2,border := EDGE) -> void:
	var p := rect.position
	var w := rect.size.x
	var h := rect.size.y
	var cut := PackedVector2Array([p+Vector2(3,0),p+Vector2(w,0),p+Vector2(w,h-3),
		p+Vector2(w-3,h),p+Vector2(0,h),p+Vector2(0,3),p+Vector2(3,0)])
	ui.draw_colored_polygon(cut,NAVY)
	ui.draw_polyline(cut,border,.65)


func gauge(ui,p: Vector2,value: float,total: float,ink: Color,h: int) -> void:
	var fraction := clampf(value/maxf(1,total),0,1)
	var slant := 4 if h>8 else 2
	for i in 10:
		var a := p+Vector2(i*10+slant,0)
		var b := a+Vector2(-slant,h)
		var cap := 9.0 if h>8 else 9.6
		for part in 2:
			var w := cap if not part else cap*clampf(fraction*10-i,0,1)
			if w<=0: continue
			var width := Vector2(w,0)
			ui.draw_colored_polygon(PackedVector2Array([a,a+width,b+width,b]),ink if part else BLUE)
	var count := "%d/%d"%[int(value),int(total)]
	label(ui,p.x+111,p.y+1,count,PAPER if h>8 else CYAN,58)


func status(ui,x: int) -> void:
	var data = ui.world.journey
	plate(ui,Rect2(x+19,12,250,40))
	var center := Vector2(x+26,32)
	var diamond := PackedVector2Array()
	for a in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		diamond.append(center+a*25)
	ui.draw_colored_polygon(diamond,Color("172344"))
	ui.draw_polyline(diamond,SOFT,1)
	icon(ui,"face",FACE,center+Vector2(-10,-1),2)
	if data.wearing(0):
		icon(ui,"head",VISOR,center+Vector2(-10,-15),2)
	else:
		icon(ui,"hair",HAIR,center+Vector2(-11,-11),2)
	label(ui,x+61,20,"LV",SOFT)
	var level := "%02d"%data.level
	label(ui,x+60,31,level,PAPER,36,1.45)
	gauge(ui,Vector2(x+96,18),data.health,data.max_health(),PINK,10)
	gauge(ui,Vector2(x+96,32),data.stamina,data.max_stamina(),CYAN,8)
	ui._box(x+96,44,101,2,BLUE)
	ui._box(x+96,44,roundi(101.*data.xp/data.target_xp()),2,AMBER)
	var held: Dictionary = data.inventory.held()
	var gear := "Shield" if data.inventory.shield_defense()>0 else ("Helm" if data.wearing(0) else "Tunic")
	for i in 2:
		var name: String = gear if i else held.kind
		var pos := Vector2(x+274+i*39,14)
		plate(ui,Rect2(pos,Vector2(34,36)),EDGE if i else PAPER)
		var rows: Array = ui.ICONS.get(name,{"Helm":HELM,"Tunic":TUNIC}.get(name,FIST))
		icon(ui,name,rows,pos+Vector2(8,8),2)
		if not i and held.has("durability"):
			var ratio: float = float(held.durability)/data.inventory.DURABILITY[held.kind]
			ui._box(pos.x+4,45,26,2,BLUE)
			ui._box(pos.x+4,45,roundi(26*ratio),2,PINK if held.durability<=10 else AMBER)
	if ui.world.player.auto_run:
		plate(ui,Rect2(x+320,55,31,16))
		label(ui,x+324,59,"RUN",CYAN)


func location(ui,right: int) -> void:
	var world = ui.world
	var data = world.journey
	var x := right-198
	plate(ui,Rect2(x,12,198,40))
	var off_map: bool = world.room!=null or world.arena!=null
	label(ui,x+9,19,ui.biome if off_map else Names.at(world.sector),SOFT,118)
	label(ui,x+9,33,"OFF MAP" if off_map else ui.biome,PAPER,118)
	var minutes := int(data.hour*60.)
	label(ui,x+131 if PlaytestControls.touch else x+138,26,"%02d:%02d"%[minutes/60,minutes%60],PAPER)
	ui._box(x+172,19,1,22,EDGE)
	var sun := Vector2(x+185,30)
	if data.hour>=6 and data.hour<18:
		ui.draw_circle(sun,3.5,AMBER)
		for i in 8:
			var spoke := Vector2.RIGHT.rotated(i*PI*.25)
			ui.draw_line(sun+spoke*5,sun+spoke*7,PAPER,1)
	else:
		ui.draw_circle(sun,5,SOFT)
		ui.draw_circle(sun+Vector2(2,-2),4,BLUE)
	var text := "INDOORS"
	var ink := CYAN
	if world.arena:
		text = "T%d LV %d"%[world.arena.definition.tier,world.arena.definition.level]
		ink = AMBER
	elif not world.room and world.cache.recipes.has(world.sector):
		var level := int(world.cache.recipes[world.sector].difficulty.level)
		text = "DANGER %02d"%level
		ink = PINK.lightened(.3) if level>data.level else AMBER
	plate(ui,Rect2(right-92,56,92,18))
	label(ui,right-83,61,text,ink,78)
	if not world.paused:
		plate(ui,Rect2(right-61,452,61,18))
		label(ui,right-56,457,"%d FPS"%Engine.get_frames_per_second(),CYAN,52)


# Orthographic directions depend only on rotation. Projecting two translated
# points put the N/S labels exactly on a half-pixel rounding boundary.
static func screen_heading(view: Basis, direction: Vector3) -> Vector2:
	var v := view*direction
	return Vector2(v.x,-v.y).normalized()


func tracker(ui,x: int,goal: Dictionary) -> void:
	var view: Basis = ui.world.camera.global_basis.inverse()
	var pos: Vector3 = ui.world.player.global_position
	var center := Vector2(x+23,77)
	plate(ui,Rect2(x,56,190,42))
	var axes := [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]
	for i in 4:
		var axis := screen_heading(view,axes[i])
		var letter := center+(axis*19).round()
		label(ui,letter.x-2,letter.y-3,"NESW"[i],CYAN if not i else SOFT)
		draw_tick(ui,center,axis)
	ui.draw_line(Vector2(x+46,63),Vector2(x+46,90),EDGE,1)
	label(ui,x+54,64,goal.get("label",""),PAPER,128)
	if not goal.has("target"): return
	var delta: Vector3 = goal.target-pos
	delta.y = 0
	var bearing := screen_heading(view,delta)
	var side := bearing.orthogonal()
	if delta.length()<1.:
		ui.draw_circle(center,3,AMBER)
	else:
		ui.draw_colored_polygon(PackedVector2Array([center+bearing*13,
			center-bearing*5+side*4,center-bearing*2,center-bearing*5-side*4]),AMBER)
	var destination := "%d M"%roundi(delta.length()) if goal.local else Names.at(goal.area)
	label(ui,x+54,80,destination,AMBER,128)


func draw_tick(ui,center: Vector2,axis: Vector2) -> void:
	ui.draw_line(center+axis*6,center+axis*10,EDGE,1)


func button(ui,rect: Rect2,text: String,earned := false) -> void:
	plate(ui,rect.grow(-2),AMBER if earned else EDGE)
	var p := rect.get_center().round()
	var unit := 4 if PlaytestControls.touch else 3
	label(ui,p.x-text.length()*unit,p.y-unit,text,AMBER if earned else PAPER)


func draw(ui) -> void:
	var world = ui.world
	var data = world.journey
	status(ui,ui.left)
	location(ui,ui.right)
	if not world.arena and not world.room:
		tracker(ui,ui.left,world.objective())
	if not ui.menu and not world.paused:
		button(ui,ui.MENU_BUTTON,"MENU")
		button(ui,ui.stat_button,"STATS",data.training.available(data.level,false)>0)
		button(ui,ui.skill_button,"SKILLS",data.training.available(data.level,true)>0)
