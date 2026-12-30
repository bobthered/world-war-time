extends RefCounted
## Pixel-scale relief meshes. X is screen right, Z toward the camera, Y up.
## Batch each silhouette into one surface and share it between placements.
const Terrain := preload("res://scripts/terrain.gd")
const RIGHT := Vector3.RIGHT
const UP := Vector3.UP
const FRONT := Vector3.BACK
const STONE := ["27214e","453169","65508b","8074aa","aea5ca","d5cade"]
const FOLIAGE := [
	["311640","641954","a31c60","d1256c","f63279","ff5982"],
	["271542","5c1c5e","931c64","bc2169","e72970","ff4676"],
	["39193e","751a4a","af1e51","df265c","fb4567","ff7275"]
]
const NEEDLES := ["102043","113354","095356","087661","12aa76","63db86"]
const WILLOW := ["20304b","306351","628741","9cae39","d5cb47","ffe980"]
const BARK := ["171535","23173c","36204b","4e2951","663852","ab5466"]
static var library := {}
var vertices := PackedVector3Array()
var colors := PackedColorArray()
var rng := RandomNumberGenerator.new()


static func shape(kind: String, variant: int) -> ArrayMesh:
	var key := kind+str(variant)
	if library.has(key):
		return library[key]
	var part := new()
	part.rng.seed = key.hash()
	match kind:
		"oak","cedar","willow","stump": part.tree(kind,variant)
		"spire": part.crystals(variant)
		"stele","beacon": part.pillar(kind=="beacon",variant)
		"rock": part.boulders(variant)
		_: part.mesa(kind,variant)
	library[key] = part.finish()
	return library[key]


func finish() -> ArrayMesh:
	return Terrain.build_mesh(vertices,colors)


func tri(a: Vector3,b: Vector3,c: Vector3,col: Color) -> void:
	vertices.append_array([a,b,c])
	colors.append_array([col,col,col])


func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color) -> void:
	tri(a,b,c,col)
	tri(a,c,d,col)


func panel(p: Vector3,w: float,h: float,col: Color) -> void:
	var a := p-RIGHT*w*.5
	quad(a,a+RIGHT*w,a+RIGHT*w+UP*h,a+UP*h,col)


# Cut corners give pillars and boulders a common family of lit facets.
func column(p: Vector3, radius: Vector2, top: Vector3, taper: float, tones: Array, cap := 4) -> void:
	var axes := [Vector2(-.66,1),Vector2(.57,1),Vector2(1,.53),Vector2(1,-.7),
		Vector2(.68,-1),Vector2(-.56,-1),Vector2(-1,-.57),Vector2(-1,.65)]
	var shades := [2,3,3,2,1,0,1,1]
	for i in 8:
		var u: Vector2 = axes[i]*radius
		var v: Vector2 = axes[(i+1)%8]*radius
		var a := Vector3(u.x,0,u.y)
		var b := Vector3(v.x,0,v.y)
		quad(p+a,p+b,top+b*taper,top+a*taper,Color(tones[shades[i]]))
		tri(top+a*taper,top+b*taper,top,Color(tones[cap]))


func tree(kind: String, variant: int) -> void:
	var lean := (variant-1)*.22
	var trunk := Vector3(lean,2.45,0)
	for i in 6:
		var root := RIGHT.rotated(UP,i*TAU/6.)*rng.randf_range(.55,.88)
		column(root-UP*.105,Vector2(.18,.18),UP*.61,1.25,BARK)
	if kind=="stump":
		column(-UP*.12,Vector2(.48,.43),UP*.62,.86,BARK,5)
		return
	column(-UP*.14,Vector2(.45,.39),trunk,.56,BARK)
	column(trunk,Vector2(.27,.25),trunk+UP*1.91,.49,BARK)
	if kind=="cedar":
		# Three ragged skirts taper to a single sunlit tip.
		for layer in 3:
			var foot := trunk + UP*(layer*1.55-.22)
			var spread := 2.67-layer*.58+variant*.07
			var tip := foot+UP*(2.63+variant*.18)
			var lit := NEEDLES.slice(1)
			for tier in 5:
				var radius := spread*(1.-tier*.172)
				var bottom := foot.lerp(tip,tier*.20)
				var top := foot.lerp(tip,tier*.20+.20)
				column(bottom,Vector2.ONE*radius,top,.91,lit if tier>=3 else NEEDLES,4)
				for i in 9-tier:
					var ray := RIGHT.rotated(UP,(i+layer*.36+tier*.61)*TAU/(9.-tier))
					var edge := bottom+ray*radius*.99
					var bough := radius*rng.randf_range(.15,.32)
					var tint := lit if ray.x-ray.z>.04 else NEEDLES
					column(edge-UP*rng.randf_range(.04,.48),Vector2.ONE*bough,top+ray*radius*.79,.79,tint)
		return
	for i in 5:
		var branch := RIGHT.rotated(UP,i*TAU/5.)*rng.randf_range(1.11,1.63)
		var fork := trunk+branch+UP*rng.randf_range(.32,.86)
		column(trunk-UP*.55,Vector2(.226,.214),fork,.67,BARK)
		column(fork,Vector2(.161,.153),fork+branch*.23+UP*1.15,.46,BARK)
	var shade: Array = WILLOW if kind=="willow" else FOLIAGE[variant]
	var step := .425
	var levels := {}
	# A sculpted main crown flanked by smaller, lower boughs.
	for x in range(-8,9):
		for z in range(-7,8):
			var q := Vector2(x,z)
			var fall := minf((q-Vector2(lean*9,-1.2)).length()/5.85,
				minf((q-Vector2(-4.6,1)).length()/4.42+.19,(q-Vector2(4.7,1)).length()/4.41+.14))
			fall += rng.randf_range(-.09,.09)
			if fall>1.04: continue
			var rise := clampf(1.3-fall*fall*1.35,0.,1.)
			var h := 3.79+(.23*variant)+rise*(1.29 if kind=="willow" else 1.94)
			var roof := snappedf(h,.31)
			var skirt := 3.10+snappedf(rng.randf_range(-.4,.41),.21)
			levels[Vector2i(x,z)] = Vector2(roof,skirt)
	for cell: Vector2i in levels:
		var position := Vector3(cell.x*step,0,cell.y*step)+RIGHT*lean
		var tier: Vector2 = levels[cell]
		var rim := position+UP*tier.x
		var dx := RIGHT*step*.5
		var dz := FRONT*step*.5
		var lit := cell.x-cell.y
		var index := 4 if lit > -7 else 3
		if lit>4 and rng.randf()<.24: index = 5
		quad(rim-dx-dz,rim+dx-dz,rim+dx+dz,rim-dx+dz,Color(shade[index]))
		for direction: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var edge := dx*direction.x+dz*direction.y
			var side := dx*direction.y-dz*direction.x
			var a := position+edge-side
			var b := position+edge+side
			if levels.has(cell+direction):
				var peer: Vector2 = levels[cell+direction]
				if peer.x<tier.x:
					quad(a+UP*peer.x,b+UP*peer.x,b+UP*tier.x,a+UP*tier.x,Color(shade[index if direction.x>=0 and lit>-4 else index-1]))
				continue
			var mid := minf(tier.x,3.62+rng.randi_range(-1,1)*.23)
			var dark := 1 if lit>-4 else 0
			quad(a+UP*tier.y,b+UP*tier.y,b+UP*mid,a+UP*mid,Color(shade[dark]))
			if tier.x>mid:
				quad(a+UP*mid,b+UP*mid,b+UP*tier.x,a+UP*tier.x,Color(shade[dark+1+int(direction.x>0 or lit>1)]))
			if rng.randf()<(.72 if kind=="willow" else .33):
				var drop := rng.randf_range(.38,2.62 if kind=="willow" else .99)
				panel(position+edge+UP*(tier.y-drop),.24 if kind=="willow" else .13,drop+.12,Color(shade[dark+2 if kind=="willow" else dark]))
		quad(position-dx-dz+UP*tier.y,position+dx-dz+UP*tier.y,
			position+dx+dz+UP*tier.y,position-dx+dz+UP*tier.y,Color(shade[0]))


func boulders(variant: int) -> void:
	column(-UP*.15,Vector2(.76,.69),Vector3(-.1,1.04+variant*.14,-.08),.78,STONE)
	column(Vector3(.52,-.12,.18),Vector2(.49,.52),Vector3(.54,.71,.17),.84,STONE,3)
	column(Vector3(-.46,-.11,.51),Vector2(.36,.32),Vector3(-.49,.46,.52),.74,STONE,3)
	column(Vector3(.15,-.08,.78),Vector2(.21,.19),Vector3(.13,.18,.79),.76,STONE,4)


func crystals(variant: int) -> void:
	var ice := ["293977","35659b","16acc8","54efd9","a4ffec","e0ffef"]
	column(-UP*.11,Vector2(.94,.75),UP*.32,.78,STONE,2)
	for i in 5:
		var a := [Vector3(-.49,0,.08),Vector3(.42,0,.03),Vector3.ZERO,Vector3(-.19,0,.39),Vector3(.29,0,.46)][i] as Vector3
		var h := 2.02+variant*.21 if i==2 else rng.randf_range(.58,1.55)
		var b := a*1.48+UP*h
		column(a,Vector2(.26,.21),b,.87,ice)
		column(b,Vector2(.227,.183),b+UP*.49+a*.21,0.,["3298ca","54efd9","bafffa","eefff3","ffffff"])
		panel(b+FRONT*.24-UP*.46,.118,.42,Color("e0fff8"))


func pillar(beacon: bool,variant: int) -> void:
	var h := 4.18 if beacon else 2.86+variant*.42
	column(-UP*.15,Vector2(.96,.67),UP*.34,.94,STONE,3)
	column(UP*.34,Vector2(.76,.53),UP*h,1.,STONE)
	column(UP*(h-.29),Vector2(.84,.62),UP*h,1.,STONE,5)
	for i in 3:
		var p := Vector3(-.81+i*.72,0,0)
		column(p-UP*.17,Vector2(.26,.34),p+UP*rng.randf_range(.64,1.47),.96,STONE)
	var origin := Vector3(0,h-.49,.675)
	panel(origin,.89,.099,Color("edceb6"))
	var flag := Color("e12770" if beacon else "b32a64")
	panel(origin-UP*1.81,.741,1.81,flag)
	for side in [-1,1]:
		var point: Vector3 = origin+RIGHT*side*.37-UP*1.81
		tri(point,point-UP*.38,origin-UP*1.81,flag)
	var center := origin+FRONT*.01-UP*.89
	var sun := Color("ffdc9a")
	for i in 4:
		var a := RIGHT.rotated(FRONT,i*PI*.5)
		var b := RIGHT.rotated(FRONT,(i+1)*PI*.5)
		quad(center+a*.32,center+b*.32,center+b*.14,center+a*.14,sun)
	panel(center+UP*.23,.122,.37,sun)
	panel(center-UP*.65,.122,.42,sun)
	for i in 4:
		panel(Vector3(-.42,.83+i*.27,.536),.075,.16,Color(STONE[1]))
	if beacon:
		var lamp := Vector3(0,h,0)
		column(lamp,Vector2(.25,.25),lamp+UP*.42,1.,["73395d","ffaf63","ffe58c","fff8c8","ffefb2"])
		column(lamp+UP*.42,Vector2(.25,.25),lamp+UP*.78,0.,["f58455","ffb371","fff8c8","fff8df","ffefb2"])


func mesa(family: String,variant: int) -> void:
	var turf: String = {"ice":"c2f9ff","desert":"f3b276","lava":"943c61","ruins":"8d84aa",
		"rocky":"8176a0","forest":"20a190","marsh":"519e93"}.get(family,"25bc9f")
	var cliff := ["201b48","302259","492d70","664284","896297",turf]
	var lip := ["222151","195270","197f7f","24a19a",turf,turf]
	if family in ["ice","desert","lava","ruins","rocky"]:
		lip = cliff
	for i in 14:
		var dir := RIGHT.rotated(UP,TAU*i/13.)
		var foot := dir*.68 if i!=13 else Vector3.ZERO
		var width := rng.randf_range(.333,.412) if i!=13 else .635
		var high := (1.26+.13*variant) if i==13 else .53+snappedf(rng.randf_range(-.21,.22)+dir.x*.21,.16)
		var top := foot+UP*high
		# Break up long faces with narrow, uneven basalt columns.
		for j in 3:
			var reach := width*(.77 if j!=1 else .91)
			var base := foot+Vector3((j-1)*width*.53,0,reach)
			var ledge := base+UP*(high*rng.randf_range(.22,.98))
			var ribs := Vector2(width*.17,width*.2)
			column(base-UP*.18,ribs,ledge,.92,cliff,3)
			if j==1 and i%3==1:
				column(ledge,ribs*.93,ledge+UP*.031,1.,lip,5)
		column(foot-UP*.21,Vector2.ONE*width,top,.94,cliff)
		column(top,Vector2.ONE*width*.96,top+UP*.053,1.,lip,5)
		if i==13 or dir.z<.0: continue
		if i%4==0 and high>.36:
			# A hanging standard, scaled with the cliff.
			var pole := top+FRONT*width*1.14
			var fabric := Color("da216c")
			panel(pole-UP*.266,.116,.312,fabric)
			for side in [-1,1]:
				var edge: Vector3 = pole-UP*.266+RIGHT*.058*side
				tri(edge,edge-UP*.052,pole-UP*.266,fabric)
			var crest := pole-UP*.102+FRONT*.003
			for k in 4:
				var a := RIGHT.rotated(FRONT,k*PI*.5)
				var b := RIGHT.rotated(FRONT,(k+1)*PI*.5)
				quad(crest+a*.037,crest+b*.037,crest+b*.028,crest+a*.028,Color("ffcc8e"))
			panel(crest-UP*.093,.006,.059,Color("ffcc8e"))
			panel(crest+UP*.034,.006,.085,Color("ffcc8e"))
		for j in 3:
			var a := top+RIGHT*(j-1)*.117+FRONT*width*.965
			var size := rng.randf_range(.033,.157)
			panel(a-UP*size,.036,size+.052,Color(lip[2]))


const ACROSS := Vector3(.707,0,-.707)
const NEAR := Vector3(.707,0,.707)


func sprig(p: Vector3,tint: Color) -> void:
	for i in 4:
		var w := ACROSS*rng.randf_range(.055,.12)
		var a := p+ACROSS*(i-2)*.16+NEAR*rng.randf_range(-.15,.15)
		var tip := a+w*.64+UP*rng.randf_range(.11,.36)
		quad(a,a+w,tip+w,tip,tint)


func blooms(p: Vector3,reeds: bool,hue := 0) -> void:
	var stalk := Terrain.Regions.shifted(Color("be3265" if reeds else "40c79c"),hue)
	var plume := Terrain.Regions.shifted(Color("ff497a"),hue)
	for i in rng.randi_range(3,6):
		var a := p+ACROSS*rng.randf_range(-.62,.62)+NEAR*rng.randf_range(-.47,.47)
		var w := ACROSS*(.142 if reeds else .067)
		var height := rng.randf_range(.72,1.43) if reeds else rng.randf_range(.18,.36)
		var tip := a+UP*height+ACROSS*rng.randf_range(-.2,.17)
		quad(a,a+w,tip+w,tip,stalk)
		if reeds:
			var mid := tip.lerp(a,.43)
			quad(mid,mid+w,tip+w,tip,plume)
		else:
			tip += NEAR*.034
			var petal := Color("fff5cb")
			quad(tip-w,tip+w*2,tip+w*2+UP*.098,tip-w+UP*.098,petal)
			quad(tip-UP*.051,tip+w-UP*.051,tip+w+UP*.148,tip+UP*.148,petal)
