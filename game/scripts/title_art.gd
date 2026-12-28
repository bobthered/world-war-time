extends Control
## Pixel scenery for the title and the hourglass splash.
const NIGHT := Color("101328")
const GOLD := Color("ffc868")
const IVORY := Color("fff0bd")
const LETTERS := {
	"W":["1000001","1000001","1001001","1011101","1010101","1110111","0100010"],
	"O":["01110","11011","11011","11011","11011","11011","01110"],
	"R":["11110","11011","11011","11110","11100","11011","11011"],
	"L":["11000","11000","11000","11000","11000","11001","11111"],
	"D":["11110","11011","11011","11011","11011","11011","11110"],
	"A":["01110","11011","11011","11111","11011","11011","11011"],
	"T":["111111","101101","001100","001100","001100","001100","001100"],
	"I":["1111","0110","0110","0110","0110","0110","1111"],
	"M":["1100011","1110111","1111111","1101011","1100011","1100011","1100011"],
	"E":["11111","11001","11000","11110","11000","11001","11111"]
}
var elapsed := 0.0
var rng := RandomNumberGenerator.new()


func rect(x: float,y: float,w: float,h: float,color: Color) -> void:
	draw_rect(Rect2i(roundi(x),roundi(y),roundi(w),roundi(h)),color)


func label(x: int,y: int,s: String,tint := IVORY,size := 15,center := false) -> void:
	var font := ThemeDB.fallback_font
	if center:
		x -= roundi(font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x/2)
	draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tint)


func lettering(x: int, y: int, text: String, step: int) -> void:
	for c in text:
		if c == " ":
			x += 3 * step
			continue
		var glyph: Array = LETTERS[c]
		for row in 7:
			for col in glyph[row].length():
				if glyph[row][col] == "1":
					var px: int = x+col*step
					var py := y+row*step
					rect(px,py+4,step,step,Color("803f48"))
					rect(px,py,step,step,IVORY.lerp(GOLD,row/6.0))
		x += (glyph[0].length()+1)*step


func hourglass(x: int, y: int, scale_px: int) -> void:
	for i in 12:
		var a := i*TAU/12
		rect(x+cos(a)*14*scale_px-1,y+sin(a)*14*scale_px-1,3,3,GOLD)
	for sign in [-1,1]:
		rect(x-9*scale_px,y+sign*10*scale_px,19*scale_px,scale_px,GOLD)
		for j in 9:
			var width := int(j*0.85)
			rect(x-width*scale_px,y+sign*j*scale_px,scale_px,scale_px,IVORY)
			rect(x+width*scale_px,y+sign*j*scale_px,scale_px,scale_px,IVORY)
			if (sign == -1 and j < 6) or (sign == 1 and j > 5):
				rect(x-(width-1)*scale_px,y+sign*j*scale_px,(2*width-1)*scale_px,scale_px,GOLD)
	rect(x,y+fmod(elapsed*13.0,6.0)*scale_px,scale_px,scale_px,GOLD)


func pine(x: int, y: int, h: int, tint: Color) -> void:
	rect(x-1,y-h,3,h,tint)
	for i in 7:
		var w := h*(0.025+0.027*i)
		for j in 6:
			var half := roundi(w*(j+1)/6)
			rect(x-half,y-h+i*h*0.108+j*h*0.04,half*2+1,ceilf(h*0.04),tint)


func tower(x: int, y: int, width: int, h: int, tint: Color) -> void:
	rect(x-width/2,y-h,width,h,tint)
	rect(x-width/2-3,y-h, width+6,6,tint)
	for j in 14:
		rect(x-j*(width+10)/28,y-h-42+j*3,1+j*(width+10)/14,3,tint)
	rect(x-1,y-h-59,2,24,tint)
	rect(x,y-h-58,18,5,Color("db594d"))
	rect(x+14,y-h-55,13,4,Color("db594d"))
	for j in range(13,h-6,21):
		for side in [-1,1]:
			if rng.randf() < 0.8:
				rect(x+side*width/5-1,y-h+j,3,7,GOLD)


func landscape() -> void:
	# Continue the same skyline on wide displays, keeping the title and tower centered.
	var extent := get_viewport_rect().size
	var left := -ceili(position.x)
	var right := ceili(extent.x-position.x)
	var bottom := ceili(extent.y-position.y)
	rng.seed = 891
	var sky := [Color("192142"),Color("52416a"),Color("eb766c"),Color("ffc277")]
	for i in 60:
		var k := mini(i/20,2)
		rect(left,i*5,right-left,5,sky[k].lerp(sky[k+1],(i%20)/20.0))
	for i in 70:
		rect(rng.randi_range(left,right),rng.randi_range(0,99),2,1,Color("ffe3b4"))
	var sun := Vector2(469,154)
	for radius in [95,83,71]:
		draw_circle(sun,radius,Color("ffae6450") if radius>71 else IVORY)
	for i in 60:
		var a := i*TAU/60
		var ray := Vector2(sin(a),cos(a))
		draw_line(sun+ray*82,sun+ray*(91 if i%5==0 else 85),IVORY,2 if i%5==0 else 1)
	for i in 28:
		var x := rng.randi_range(265,650)
		var y := rng.randi_range(80,205)
		rect(x,y,rng.randi_range(25,115),2,Color("ffd49e98"))
		rect(x+14,y-3,rng.randi_range(8,55),3,Color("ffd49e70"))
	for i in 3:
		var tint: Color = [Color("a45567"),Color("684665"),Color("383555")][i]
		for x in range(left,right+1,3):
			var y := 200 + 34*i + sin(x*0.038 + i)*16 + sin(x*0.015 - i)*35 + rng.randf_range(-4,4)
			rect(x,y,3,bottom+20-y,tint)
	var stone := Color("343052")
	rect(408,247,123,65,stone)
	for i in 8:
		rect(411+i*16,239,9,10,stone)
	tower(466,293,39,119,stone)
	tower(431,291,22,72,stone)
	tower(505,292,25,87,stone)
	tower(538,300,17,49,stone)
	draw_circle(Vector2(466,198),14,GOLD)
	draw_circle(Vector2(466,198),12,Color("763955"))
	draw_line(Vector2(466,199),Vector2(466,188),IVORY,2)
	draw_line(Vector2(466,199),Vector2(473,204),IVORY,2)
	for i in 9:
		var x := 336+i*9
		var y := 125+roundi(sin(i*1.7)*8)-i*3
		rect(x,y,3,1,NIGHT)
		rect(x+3,y+1,2,1,NIGHT)
		rect(x+5,y-1,3,1,NIGHT)
	rect(left,304,right-left,bottom-304,Color("42446a"))
	for y in range(306,465,3):
		var dx := rng.randi_range(-40,40)
		rect(453+dx+sin(elapsed*1.4+y)*4,y,rng.randi_range(10,58),2,Color("e8856899"))
		rect(rng.randi_range(250,620),y,rng.randi_range(10,56),1,Color("ac759578"))
	for i in 2:
		for x in range(left,right+1,4):
			var y := 310+53*i + sin(x*0.023+i)*12 + 24*cos(x*0.013)
			if x > 389-i*18 and x < 555+i*12:
				continue
			var c := Color("202944") if i == 0 else NIGHT
			rect(x,y,4,bottom+20-y,c)
			if rng.randf() < 0.28:
				pine(x,y+9,rng.randi_range(20,84),c)
	for x in range(left,right+1,4):
		var top := 366+0.22*(x-275)+9*sin(x*0.036)
		rect(x,top,4,maxf(1,bottom+70-top),NIGHT)
		rect(x,top-4,4,5,Color("302b49"))
	pine(630,471,200,NIGHT)
	pine(602,464,104,NIGHT)
	pine(318,370,89,NIGHT)
	# Traveler at the edge of the lake.
	rect(390,358,5,40,NIGHT)
	rect(404,361,5,40,NIGHT)
	rect(389,329,21,23,NIGHT)
	rect(391,324,16,8,NIGHT)
	rect(395,341,16,6,Color("e99258"))
	rect(403,341,4,3,IVORY)
	rect(384,349,27,32,NIGHT)
	for i in 15:
		rect(387-i*2,348+i*2,19+i*2,3,Color("ad354b"))
		rect(387-i*2,348+i*2,5,2,Color("ff8051"))
	rect(384,348,29,6,Color("f05b45"))
	rect(416,334,3,71,NIGHT)
	rect(414,340,17,3,NIGHT)
	rect(424,341,2,12,NIGHT)
	draw_circle(Vector2(425,357),21,Color("f9b65339"))
	rect(418,350,14,16,NIGHT)
	rect(421,352,8,11,GOLD)
	rect(423,354,4,7,IVORY)
	for i in 40:
		var t := fmod(elapsed*7+rng.randf_range(0,120),120.0)
		rect(rng.randi_range(296,640)+sin(t*0.13)*3,455-t,2,2,Color("ffc25c"))
	for x in range(left,369,2):
		var fade := 1.0-smoothstep(132,370,x)
		rect(x,0,2,bottom,Color(0.055,0.063,0.15,fade*0.98))
