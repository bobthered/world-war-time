extends RefCounted
## Hand-pixelled talking portraits. Each cell is five native pixels.
const FACES := {
	"Mira": ["b44149","f3b777","803f3e","8c342f","ffcf62"],
	"Nell": ["595377","ebbd98","af603a","612d38","89e0ce"],
	"Orrin": ["364961","b77551","d3c8ae","736575","eca750"],
	"Vale": ["296465","95523d","30233d","15152d","85f3d2"]
}
const HEAD := [
	"        HHHHHH       ",
	"      HHHHHHHHHH     ",
	"     HHHHHHHHHHHH    ",
	"    HHHHHHHHHHHHHH   ",
	"   HHHhhhHHHHHHHHHH  ",
	"   HHhhhsssHHHssHHH  ",
	"   HhhssSSSSSSSSShh  ",
	"   HhhssSSSSSSSSSSh  ",
	"   HhhsSShhhSSShhhS  ",
	"   HhhsSSSSSSSSSSSS  ",
	"  HhsssssSwiSSSSwiS  ",
	"  HhsSSssSwiSSSSwiS  ",
	"  HhsssssSSSSSSsSSS  ",
	"  HhhsssssSSSSSssSs  ",
	"  HhhaasssSSSSSSSSs  ",
	"  HhhasssssSSSiiiS   ",
	"   HhhsSssssSSSSSs   ",
	"   HhhsSSsssssssS    ",
	"    hhssssSSsss      ",
	"   ccccsssssSaccc    ",
	"  cCCcccsssaaCCccc   ",
	" cCCCCccaaaCCCccccc  ",
	"cCCCCCCaACCcCCCCCCcc ",
	"CCCCCCcaaCccCCCCCCccc"
]


static func draw(canvas: Control, who: String, blink: bool) -> void:
	var tones: Array = FACES[who]
	var ink := Color("1a172e")
	var palette := {"H":Color(tones[2]),"h":Color(tones[3]),"S":Color(tones[1]),
		"s":Color(tones[1]).darkened(0.26),"w":Color("fff5d7"),"i":ink,
		"C":Color(tones[0]),"c":Color(tones[0]).darkened(0.32),"a":Color(tones[4]),"A":Color.WHITE}
	for y in HEAD.size():
		for x in HEAD[y].length():
			var pixel: String = HEAD[y][x]
			if who == "Mira" and y in [3,4] and x >= 4 and x <= 17:
				pixel = "a" if y == 4 or x == 11 else "C"
			if who == "Orrin" and y in [14,15,16,17,18,19] and x >= 9 and x <= 17 - maxi(0,y-16) and pixel != "i":
				pixel = "H" if x >= 12 else "h"
			if who == "Nell" and y > 4 and y < 22 and x in [2,3,4]:
				pixel = "a" if y == 19 else ("h" if (x+y)%3 else "H")
			if who == "Vale" and y <= 18 and x >= maxi(0,7-y*2) and x < 5+maxi(0,6-y)*3:
				pixel = "C" if x > 2 else "c"
			if blink and y in [10,11] and pixel in ["w","i"]:
				pixel = "i" if y == 11 else "S"
			if palette.has(pixel):
				canvas.draw_rect(Rect2(70+x*5,105+y*5,5,5),palette[pixel])
