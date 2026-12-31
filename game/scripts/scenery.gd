extends "res://scripts/landscape.gd"
## Shared, flat ink surfaces. The cottage and door follow the collision axes.
## Smaller landmarks face the camera like the shrine and the stele.
const SLATE := ["211939","33214e","51406e","736191","a591be","dec9db"]
const WOOD := ["291932","422043","77304a","a44b52","da7762","ffb678"]
const BRASS := ["542149","8a394b","d66845","ffac45","ffdc79","fff4be"]
const JADE := ["152149","163968","105779","0d868d","23bfab","80f9cc"]
const COPPER := ["1c1640","173564","0e576d","14777b","16b8a1","50dec2"]
const ROOFS := [
	["391745","72184d","b22259","df2a64","ff4673","ff826d"],
	["231949","243065","22488a","136ba2","1398ad","48d4c1"],
	["271a4d","422168","663397","8644b3","b05dd4","e681d5"]]
const PLASTER := ["3d2750","69406a","ab6a7f","db9290","ffd1a0","fff1bb"]
const NIGHT := Color("231a42")
const LIGHT := Color("fff2af")
const ROSE := Color("ff346c")
static var models := {}


static func prop(kind: String, variant := 0) -> ArrayMesh:
	var key := kind+str(variant)
	if models.has(key):
		return models[key]
	# Share static meshes between placements even when the local variant differs.
	if kind in ["door","dais","chest","loot","supply","herb","berries","flax","relic",
			"arch","well","hole","lift","grove","cave","counter","wall"] and variant!=0:
		models[key] = prop(kind)
		return models[key]
	var part := new()
	part.rng.seed = key.hash()
	match kind:
		"home","shop": part.cottage(variant,kind=="shop")
		"door": part.door()
		"bank": part.vault(variant==1)
		"dais": part.sun_dais()
		"chest","loot","supply": part.cache_box(kind)
		"herb","berries","flax": part.plant(kind)
		"relic": part.relic()
		"cactus","glacier","chimney","crag": part.wild(kind,variant)
		"arch","well","hole","lift","grove","cave": part.portal(kind)
		"counter": part.counter()
		"room": part.furnish(variant)
		"wall": part.wall()
		_:
			models[key] = shape(kind,variant)
			return models[key]
	models[key] = part.finish()
	return models[key]


# Place a block by the middle of its bottom face. Deep, cool sides and
# a warm cap keep the silhouette readable at gameplay scale.
func block(p: Vector3,w: float,h: float,d: float,ink: Array,i := 2) -> void:
	var a := p+Vector3(-w*.5,0,d*.5)
	var b := a+RIGHT*w
	var c := b-FRONT*d
	var e := c-RIGHT*w
	var rise := UP*h
	quad(a,b,b+rise,a+rise,Color(ink[i]))
	quad(b,c,c+rise,b+rise,Color(ink[i+1]))
	quad(c,e,e+rise,c+rise,Color(ink[i-1]))
	quad(e,a,a+rise,e+rise,Color(ink[i-1]))
	quad(a+rise,b+rise,c+rise,e+rise,Color(ink[i+2]))


func diamond(p: Vector3,w: float,h: float,ink: Color) -> void:
	quad(p+UP*h,p+RIGHT*w,p-UP*h,p-RIGHT*w,ink)


func pennant(p: Vector3,w: float,h: float) -> void:
	panel(p-UP*h,w,h,Color("d52264"))
	panel(p-RIGHT*w*.35-UP*h+FRONT*.01,w*.22,h,ROSE)
	for sign_x in [-1,1]:
		var a: Vector3 = p+RIGHT*sign_x*w*.5-UP*h
		tri(a,a-UP*w*.42,p-UP*h,Color("c12268"))
	var center := p-UP*h*.55+FRONT*.026
	diamond(center,w*.33,w*.4,LIGHT)
	diamond(center+FRONT*.014,w*.16,w*.225,ROSE)
	panel(center-UP*h*.37,w*.085,h*.74,LIGHT)


func window(p: Vector3,side: bool) -> void:
	var x := -FRONT if side else RIGHT
	var z := RIGHT if side else FRONT
	for row in [[1.19,1.37,0.,NIGHT],[.91,1.06,.03,Color("ff9758")],
			[.76,.91,.06,LIGHT],[.12,1.02,.08,Color("79365a")],[1.,.105,.1,Color("ac4c4a")]]:
		var a: Vector3 = p+z*row[2]-x*row[0]*.5-UP*row[1]*.5
		var b: Vector3 = a+x*row[0]
		quad(a,b,b+UP*row[1],a+UP*row[1],row[3])
	block(p-UP*.84+z*.05,.39 if side else 1.42,.22,1.42 if side else .39,WOOD)
	for j in 4:
		var tip := p-UP*.68+x*(j-1.5)*.29+z*.23
		block(tip,.26,.21,.24,JADE,3)
		if j!=1:
			block(tip+UP*(.15 if j!=2 else .23),.19,.19,.17,BRASS if j==2 else ROOFS[0],3)


func cottage(v: int,shop: bool) -> void:
	var roof: Array = ROOFS[v]
	# Plinth extends under the slope. Steps meet the original +Z threshold.
	block(-UP*.56,6.14,1.11,5.14,SLATE)
	block(UP*.46,6.27,.19,5.25,SLATE,3)
	block(UP*.65,5.97,2.42,4.91,PLASTER,3)
	for i in 3:
		block(Vector3(0,-.19,3.14-.26*i),2.23-i*.17,.34+.185*i,.6,SLATE,3)
	for s in [-1,1]:
		block(Vector3(2.87*s,.47,0),.30,2.62,5.12,WOOD,1)
		block(Vector3(2.97*s,.56,0),.19,2.52,4.64,PLASTER)
		for z in [-2.38,0.,2.38]:
			block(Vector3(2.95*s,.41,z),.28,2.71,.29,WOOD,1)
		block(Vector3(s*.87,.48,2.52),.22,2.36,.24,WOOD,1)
		window(Vector3(s*1.88,1.73,2.57),false)
		window(Vector3(3.12,1.73,s*1.18),true)
	# Recessed door has its own interactive mesh.
	block(Vector3(0,.51,2.49),1.73,2.24,.21,WOOD,1)
	block(UP*2.8,6.42,.31,5.49,WOOD,1)
	block(UP*3.05,6.83,.29,5.81,roof,1)
	# A stepped, bell-shaped tiled roof. Broken courses and ridge caps use
	# large blocks of color instead of thin lines along every shingle.
	for j in 7:
		var depth := [3.16,2.58,2.13,1.73,1.34,.94,.54][j] as float
		var w := 7.02-j*.167
		var base := 3.27+j*.323
		var level := 2 if j<2 else 3
		block(UP*base,w,.36,depth*2.,roof,level)
		for k in 10:
			var x := (k-4.5)*w*.10
			var drop := rng.randf_range(.0,.08)
			var extra := rng.randf_range(.03,.19)
			var shade := level-int(rng.randf()<.22)
			block(Vector3(x,base-drop,depth-.21),w*.10,.407+drop,.52+extra,roof,shade)
		for s in [-1,1]:
			block(Vector3(s*(w*.5-.135),base-.04,0),.32,.49,depth*2.+.32,roof,level-1)
		if j<2:
			block(UP*(base-.023),w+.04,.095,depth*2.+.07,WOOD,1)
	block(UP*5.52,6.25,.37,.55,roof,3)
	for s in [-1,1]:
		block(Vector3(s*3.,5.57,0),.32,.51,.68,BRASS,2)
	var flue := Vector3(-2.08 if v!=1 else 1.94,4.6,-.96)
	block(flue,.89,1.46,.91,SLATE)
	block(flue+UP*1.34,1.09,.26,1.1,SLATE,3)
	block(flue+UP*1.60,.71,.035,.73,SLATE,1)
	# Gable inset above the entrance. Tall shutters distinguish the homes.
	for i in 4:
		block(Vector3(0,3.18+i*.31,2.62-i*.18),2.14-.47*i,.34,1.03,roof,1)
	diamond(Vector3(0,3.72,3.2),.56,.61,Color(BRASS[4]))
	diamond(Vector3(0,3.72,3.22),.35,.39,NIGHT)
	diamond(Vector3(0,3.72,3.24),.18,.21,LIGHT)
	if shop:
		for i in 7:
			var x := (i-3)*.42
			var ink := BRASS if i%2 else JADE
			block(Vector3(x,2.60,2.94),.423,.24,.86,ink,3)
			block(Vector3(x,2.31+.08*(i%2),3.37),.423,.34,.17,ink,3)
	else:
		for s in [-1,1]:
			pennant(Vector3(s*2.9,2.92,2.78),.49,1.24)


func door() -> void:
	block(Vector3(0,.50,-.27),1.42,2.01,.15,WOOD)
	panel(Vector3(0,.52,-.18),.102,1.93,NIGHT)
	for y in [.78,2.16]:
		panel(Vector3(0,y,-.164),1.42,.13,Color(WOOD[1]))
	diamond(Vector3(0,1.69,-.149),.26,.34,Color(BRASS[4]))
	diamond(Vector3(0,1.69,-.134),.113,.16,Color(BRASS[1]))


# The verified bank mesh forms the body. This fitted stone surround and
# tiered copper roof also give legacy worlds without a bank model a vault.
func vault(downloaded: bool) -> void:
	block(-UP*.16,3.33,.39,2.13,SLATE)
	block(UP*.23,3.04,.18,1.91,SLATE,3)
	if not downloaded:
		block(UP*.38,2.51,1.61,1.41,SLATE,1)
	for s in [-1,1]:
		var p: Vector3 = RIGHT*s*1.21+FRONT*.74
		block(p+UP*.31,.4,1.81,.45,SLATE,3)
		for y in [.29,1.76]:
			block(p+UP*y,.54,.26,.59,BRASS)
		block(p+UP*.67+FRONT*.24,.125,.79,.075,JADE,3)
	block(UP*2.,3.39,.23,2.16,BRASS)
	for i in 4:
		var p := UP*(2.21+i*.26)
		var w := 3.69-i*.61
		block(p,w,.27,2.55-i*.4,COPPER,2+int(i==3))
		for s in [-1,1]:
			block(p+RIGHT*s*(w*.5-.11),.28,.38,2.68-i*.4,COPPER,2+int(i==3))
	column(UP*3.22,Vector2(.29,.24),UP*3.59,.76,BRASS,4)
	diamond(Vector3(0,3.75,.24),.36,.51,Color(BRASS[3]))
	diamond(Vector3(0,3.75,.26),.19,.28,LIGHT)
	var c := Vector3(0,1.19,1.01)
	for layer in [[.89,NIGHT],[.764,Color("ffae43")],[.559,Color("683054")],[.448,Color("2c1c45")]]:
		for j in 8:
			var u := RIGHT.rotated(FRONT,(j+.5)*TAU/8)
			var v := RIGHT.rotated(FRONT,(j+1.5)*TAU/8)
			tri(c,c+u*layer[0],c+v*layer[0],layer[1])
		c += FRONT*.025
	diamond(c+UP*.11,.242,.242,LIGHT)
	panel(c-UP*.28+FRONT*.015,.157,.31,LIGHT)


func cache_box(kind: String) -> void:
	if kind=="supply":
		# A square shipping case with crossed boards, distinct from a lockbox.
		block(Vector3.ZERO,1.61,1.32,1.38,WOOD,1)
		for i in 4:
			block(Vector3((i-1.5)*.36,.13,0),.32,1.264,1.43,WOOD,2+i%2)
		for y in [.0,1.24]:
			for z in [-.71,.71]:
				block(Vector3(0,y,z),1.78,.2,.16,WOOD,3)
		for s in [-1,1]:
			block(RIGHT*s*.75,.19,1.51,1.63,BRASS,2)
			var p := Vector3(0,.63,.78)
			var a: Vector3 = RIGHT*.68+UP*s*.48
			quad(p-a,p-a+UP*.186,p+a+UP*.186,p+a,Color(WOOD[5]))
		return
	var paint := JADE if kind=="loot" else ROOFS[0]
	block(-UP*.07,1.66,.88,1.14,WOOD,1)
	block(UP*.09,1.72,.56,1.19,WOOD)
	block(UP*.71,1.79,.13,1.3,BRASS,3)
	block(UP*.84,1.73,.29,1.24,paint,2)
	block(UP*1.13,1.58,.19,.96,paint,3)
	for s in [-1,1]:
		block(RIGHT*s*.63,.15,1.34,1.32,BRASS)
		block(Vector3(s*.61,1.31,0),.18,.09,1.04,BRASS,3)
	block(Vector3(0,.45,.66),.46,.52,.09,BRASS,3)
	diamond(Vector3(0,.71,.729),.139,.17,NIGHT)


func sun_dais() -> void:
	column(-UP*.12,Vector2(1.71,1.58),UP*.14,.96,SLATE,3)
	for i in 8:
		var p := RIGHT.rotated(UP,i*PI*.25)*1.39
		column(p,Vector2(.19,.19),p+UP*.53,.91,JADE)


func relic() -> void:
	column(-UP*.12,Vector2(.55,.48),UP*.61,.8,SLATE,3)
	column(UP*.56,Vector2(.54,.48),UP*.83,1.,BRASS,4)
	diamond(UP*1.69,.58,.796,Color("ff6335"))
	diamond(UP*1.76+FRONT*.05,.449,.594,Color("ffac35"))
	diamond(UP*1.83+FRONT*.09,.261,.34,LIGHT)
	for i in 4:
		var v := RIGHT.rotated(FRONT,PI*.25+i*PI*.5)
		diamond(UP*1.69+v*.86,.069,.16,Color(BRASS[4]))


func plant(kind: String) -> void:
	if kind=="flax":
		for i in 3:
			var tip := Vector3((i-1)*.37,1.02+.31*(i%2),0)
			column(tip*.10,Vector2(.064,.048),tip,1.,JADE)
			for j in 3:
				var seed := tip-UP*.19*j+RIGHT*(.076 if j==1 else -.076)
				diamond(seed,.148,.205,Color(BRASS[5-j]))
		return
	for i in 6:
		var p := RIGHT.rotated(UP,i*TAU/6.)
		var tip := p*.62+UP*(.29 if i%2 else .56)
		var w := p.cross(UP)*.19
		var mid := tip*.61+UP*.12
		tri(Vector3.ZERO,tip,mid-w,Color(JADE[4 if i%2 else 3]))
		tri(Vector3.ZERO,mid+w,tip,Color("86e999"))
	if kind=="herb":
		for i in 5:
			var p := UP*.69+UP.rotated(FRONT,i*TAU/5.)*.225
			diamond(p,.199,.223,ROSE if i%2 else Color(ROOFS[0][3]))
		diamond(UP*.69+FRONT*.078,.18,.171,LIGHT)
		return
	for i in 3:
		var p := Vector3(.397*(i-1),.64 if i!=1 else .96,0)
		column(p-UP*.18,Vector2.ONE*.201,p+UP*.141,.98,ROOFS[2],4)
		column(p+UP*.14,Vector2.ONE*.192,p+UP*.227,.52,ROOFS[2],5)
		panel(p+FRONT*.22,.115,.113,LIGHT)


func wild(kind: String,v: int) -> void:
	if kind=="cactus":
		var green := ["19234b","184364","126f78","16957e","3cc795","9df0ac"]
		for i in 3:
			var s := i-1
			var h := 3.65+.29*v if not s else 2.11+(.57 if s==1 else 0.)
			var p: Vector3 = RIGHT*s*.86
			var size := Vector2.ONE*(.56 if not s else .38)
			if s:
				column(UP*(h-1.49),size,p+UP*(h-.83),1.,green)
			column(p+UP*(h-1.04 if s else -.15),size,p+UP*h,1.,green)
			column(p+UP*h,size,p+UP*(h+.32),.48,green,5)
			panel(p+UP*(h-.77)+FRONT*size.y,.109,.68,Color(green[4]))
			if i!=v:
				column(p+UP*(h+.31),Vector2.ONE*.25,p+UP*(h+.69),.72,ROOFS[0],5)
		return
	if kind=="crag":
		for i in 3:
			var p := Vector3(i-1,0,.48 if i==0 else 0.)
			var top := p+Vector3(.51,4.08+.37*v if i==1 else 1.79+.33*i,0)
			var width := Vector2(.82,.67) if i==1 else Vector2(.61,.53)
			column(p-UP*.16,width,top,.76,SLATE,4)
			column(top,width*.77,top+UP*.23,.84,SLATE,5)
			var lode := p.lerp(top,.51)+FRONT*width.y
			for j in 3:
				diamond(lode+(UP+RIGHT)*.227*j,.128,.225,Color(BRASS[4-j]))
		return
	var ice := kind=="glacier"
	var fire := kind=="chimney"
	var tones := ["31337a","2d60b3","249ad1","3bd3db","97ffff","efffff"] if ice else SLATE
	var cut := ["361632","6e1e4e","d03846","ff6025","ffb531","ffef83"] if fire else BRASS
	for i in 5:
		var foot := Vector3((i-2)*.53,0,.34 if i%2 else -.034)
		var h := 4.21+.39*v if i==2 else rng.randf_range(.93,3.14)
		var w := Vector2(.54,.52) if i==2 else Vector2(.38,.39)
		var shoulder := foot*1.19+UP*h*.61
		var end := foot*1.35+UP*h
		column(foot-UP*.21,w,shoulder,.94,tones)
		column(shoulder,w*.94,shoulder+UP*.17,.95,tones if ice else cut,4)
		column(shoulder+UP*.17,w*.892,end,.08 if ice else .78,tones,4)
		if fire:
			column(end,w*.58,end+UP*.09,.97,cut,5)
			panel(end+FRONT*.18-UP*.31,.112,.36,Color(cut[4]))
		if ice:
			panel(shoulder+FRONT*w.y-UP*.65,.108,.76,LIGHT)


func portal(kind: String) -> void:
	if kind in ["well","hole"]:
		for i in 12:
			var p := FRONT.rotated(UP,i*TAU/12.)*1.64
			var h := .84 if kind=="well" else .24+.08*(i%3)
			column(p-UP*.18,Vector2(.49,.41),p+UP*h,.98,SLATE,3+i%2)
			if i%3==0:
				column(p+UP*h,Vector2(.34,.28),p+UP*(h+.13),.87,BRASS)
		return
	for s in [-1,1]:
		if kind in ["grove","cave"]:
			var start := Vector3(s*1.54,0,.72)
			column(start-UP*.09,Vector2(.34,.39),start+UP*1.58,.84,SLATE)
			column(start+UP*1.58,Vector2(.37,.38),start+UP*1.82,.86,BRASS)
			diamond(start+UP*2.13,.192,.33,LIGHT)
			continue
		var p: Vector3 = RIGHT*s*2.05
		var lift := kind=="lift"
		block(p-UP*.1,1.22,.72,1.41,SLATE)
		block(p+UP*.62,.94,3.41,1.16,WOOD if lift else SLATE)
		for y in [.55,3.56,3.97]:
			block(p+UP*y,1.17,.24,1.41,BRASS if lift else SLATE,3)
		pennant(p+Vector3(0,3.43,.62),.64,1.75)
		if not lift:
			block(p*.81+UP*4.19,1.72,.57,1.31,SLATE,3)
			block(p*.51+UP*4.74,1.44,.45,1.18,SLATE,3)
			for i in 4:
				block(p*.84+Vector3((i-2)*.32,4.65,.43),.39,.27+(i%2)*.28,.59,JADE)
	if kind in ["arch","lift"]:
		block(UP*3.83,3.15,.46,1.08,SLATE)
		if kind=="lift":
			block(UP*4.22,5.48,.25,1.57,WOOD,3)
		block(UP*4.04,.98,1.28,1.43,BRASS,2)
		diamond(Vector3(0,4.68,.752),.34,.45,NIGHT)
		diamond(Vector3(0,4.68,.78),.18,.28,Color(JADE[5]))


func counter() -> void:
	var p := FRONT*.85
	block(p,2.13,.87,.71,WOOD)
	block(p+UP*.84,2.27,.17,.89,WOOD,3)
	block(p+UP*.75,2.18,.094,.76,BRASS)
	for s in [-1,1]:
		block(p+RIGHT*s*.94,.19,.88,.81,WOOD,1)
		column(p+RIGHT*s*.64+UP*1.02,Vector2(.18,.19),p+RIGHT*s*.64+UP*1.29,.56,JADE if s==1 else ROOFS[0])
	pennant(p+UP*.81+FRONT*.43,.54,.5)


func wall() -> void:
	block(-UP*.15,2.,1.84,1.,SLATE)
	block(UP*1.69,1.99,.27,1.18,SLATE,3)
	block(UP*1.96,.84,.43,1.04,SLATE,3)
	pennant(Vector3(0,1.82,.61),.53,1.03)


func furnish(v: int, half_width := 7., back := -6., bed := Vector3(4.8,0,-3.1),
		hearth := Vector3(-4.46,0,-5.2), stores := Vector3(-3.56,0,4.35)) -> void:
	# Wood inlays, woven border, foot of the bed, hearth, supply crates.
	var cloth: Array = [JADE,ROOFS[0],ROOFS[1],ROOFS[2]][v]
	# Stagger the ends of floorboards and chip the lit faces. The rug
	# covers the middle. Keep a whole plank clear at the exit.
	for j in roundi((6.-back)/.6):
		var z := back+j*.6+.3
		var boards := ceili(half_width*.5)
		var width := half_width*2/boards
		for k in boards:
			var x := -half_width+k*width+rng.randf_range(.15,width-.24)
			block(Vector3(x,.001,z),.082,.003,.59,WOOD,1)
			block(Vector3(x+.19,.002,z-.15),.074,.003,.072,WOOD,2)
			if k<boards-1:
				block(Vector3(x+.76,.001,z+.17),rng.randf_range(.23,1.1),.003,.105,WOOD,2)
	# The two window boxes face into the room.
	for i in 2:
		var anchor := Vector3(.68-half_width,1.25,(back+6.)*.5) if i else Vector3(0,1.25,back+.68)
		var axis := FRONT if i else RIGHT
		for j in 3:
			var pot := anchor+axis*(.71*j-.71)
			column(pot,Vector2(.17,.17),pot+UP*.27,1.27,WOOD)
			column(pot+UP*.27,Vector2(.23,.23),pot+UP*.52,.58,JADE,5)
			if j!=1:
				column(pot+UP*.52,Vector2(.123,.123),pot+UP*.73,.7,ROOFS[0],5)
	for s in [-1,1]:
		for i in 8:
			var p := Vector3(s*2.75,.058,(i-3.5)*.51)
			block(p,.15,.018,.16,BRASS,2)
		for x in [-1.04,1.07]:
			block(bed+Vector3(x,0,s*1.85),.27,1.24,.28,WOOD)
			block(bed+Vector3(x,1.24,s*1.85),.28,.18,.30,BRASS)
		block(bed+Vector3(0,1.195,.64+s*.88),2.49,.025,.21,BRASS,3)
		for j in 3:
			block(hearth+Vector3(s*1.35,j*.75,.71),.35,.73,.29,SLATE,2+j%2)
	block(bed+Vector3(0,1.19,.64),.72,.043,.72,cloth,3)
	for i in 3:
		var p := stores+Vector3(-.6+(i%2)*1.2,.02+(i/2)*1.035,0)
		block(p,1.13,.92,1.07,WOOD)
		for y in [0.,.82]:
			block(p+UP*y,1.19,.164,1.15,WOOD,3)
		for s in [-1,1]:
			var c := p+FRONT*.57+UP*.4
			var a := Vector3(.53,.36*s,0)
			quad(c-a,c-a+UP*.16,c+a+UP*.16,c+a,Color(WOOD[4]))
			block(p+RIGHT*s*.38,.16,1.03,1.13,BRASS,2)
	for i in 12:
		block(Vector3(-5.7+i*.48,.013,5.51),.39,.012,.084,WOOD)
