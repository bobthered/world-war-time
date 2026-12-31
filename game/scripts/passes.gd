extends RefCounted
## Sector-relative metres. Keep the gate and trial approaches open.
## The ground shader receives the same bend offsets as collision and cartography.
const Discovery := preload("res://scripts/quadrant_discovery.gd")
const SIDES := ["north","east","south","west"]
var routed := false
var hub := Vector2.ZERO
var curves := PackedVector2Array()
var radii := PackedFloat32Array()
const CENTERS := [72,177,276,350]
const HALF_WIDTH := 21.0
const STONE := 2.35
var shifts := PackedVector2Array()
var ridges := PackedVector2Array()


func _init(seed_text: String, base: Vector2, winding := false, area := Vector2i.ZERO, new_routes := false, anchor := Vector2.ZERO) -> void:
	routed = new_routes
	hub = anchor
	if winding:
		_landscape(seed_text,base,area)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = (seed_text+"/passes-v1").hash()
	for side in [-1,1]:
		for axis in CENTERS:
			var at: int = axis*side
			# Stay west of the brook on the north-south trail.
			var shift := Vector2(-rng.randi_range(21,28),rng.randi_range(21,29)*(-1 if rng.randi()%2 else 1))
			shifts.append(shift)
			for vertical in [false,true]:
				var length := rng.randi_range(3,4)
				var phase := rng.randf()*TAU
				if absf((base.y if vertical else base.x)+16-at)>25 or absf((base.x if vertical else base.y)+16)>40:
					continue
				for j in range(-length,length+1):
					var p := Vector2(at+2*sin(j*0.8+phase),j*3.05)
					p = Vector2(p.y,p.x) if vertical else p
					if distance(p,base)<6:
						ridges.append(p)
	# Broken chains of outcrops in the hinterland. Leave open meadows between them.
	var tile := Vector2i(((base+Vector2.ONE*16)/80.0).round())
	for y in range(tile.y-1,tile.y+2):
		for x in range(tile.x-1,tile.x+2):
			if x==0 or y==0 or absi(x)>4 or absi(y)>4:
				continue
			rng.seed = ("%s/strata/%d/%d" % [seed_text,x,y]).hash()
			if rng.randf()<0.32:
				continue
			var center := Vector2(x,y)*80+Vector2(rng.randf_range(-9,9),rng.randf_range(-9,9))
			if distance(center,base)>39:
				continue
			var tangent := Vector2.from_angle(rng.randf()*TAU)
			var radius := rng.randi_range(4,9)
			var arc := rng.randf_range(-0.16,0.16)
			for j in range(-radius,radius+1):
				var p := center+tangent*(j*3.1)+tangent.orthogonal()*(arc*j*j)
				if distance(p,base)<6:
					ridges.append(p)
	radii.resize(ridges.size())
	radii.fill(STONE)


# New routes arc between the fixed quest posts. Longer sweeps at the outer
# ends flatten at the storage seam. The shader uses the same interpolation.
func _landscape(seed_text: String, base: Vector2, area: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = (seed_text+"/trails").hash()
	for i in 16:
		var shift := Vector2.ZERO
		for dim in 2:
			var amplitude := rng.randf_range(9,32) if i%8 else 0.0
			if i%8 == 7:
				amplitude = rng.randf_range(6,14)
			shift[dim] = amplitude * (1 if rng.randf()<0.5 else -1)
		curves.append(shift)
	# Keep the original den and first east crossing clear.
	if area == Vector2i.ZERO:
		curves[2].y = 0
	if area == Vector2i.RIGHT:
		curves[6].y = 0
	var density := rng.randf_range(0.3,0.9)
	if routed:
		_crossings(seed_text,base)
	for i in range(0 if routed else 16):
		for vertical in [false,true]:
			var shift := curves[i].x if vertical else curves[i].y
			if absf(shift)<12 or rng.randf()>density:
				continue
			var a := (50*(i%8)+rng.randf_range(18,32))*(-1 if i<8 else 1)
			var p := Vector2(a,rng.randf_range(-4,4))
			var radius := rng.randf_range(2,12)
			_place(Vector2(p.y,p.x) if vertical else p,radius,base,area)
	# Independent patches range from open grass to mountain groups.
	var tile := Vector2i(((base+Vector2.ONE*16)/80.0).round())
	for y in range(tile.y-1,tile.y+2):
		for x in range(tile.x-1,tile.x+2):
			if absi(x)>5 or absi(y)>5:
				continue
			rng.seed = ("%s/highlands/%d/%d" % [seed_text,x,y]).hash()
			if rng.randf()>density:
				continue
			var center := Vector2(x,y)*80+Vector2(rng.randf_range(-29,29),rng.randf_range(-29,29))
			var bearing := Vector2.from_angle(rng.randf()*TAU)
			var peak := rng.randf_range(15,29) if rng.randf()<0.26 else rng.randf_range(2,10)
			for j in rng.randi_range(1,10):
				var p := center if not j else center + bearing*rng.randf_range(-32,32)+bearing.orthogonal()*rng.randf_range(-12,12)
				_place(p,peak if not j else rng.randf_range(1.2,peak),base,area)


# Make a transverse rock wall with a walkable notch at the bend. Seed each
# crossing independently so neighboring chunks reconstruct identical disks.
func _crossings(seed_text: String, base: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	for i in 16:
		var leg := i%8
		if leg==7 or leg<(1 if hub==Vector2.ZERO else 3):
			continue
		var span := 100 if leg==6 else 50
		var shift := curves[i]
		var skew := 0.9*(fposmod(absf(shift.x+shift.y),1.0)-0.5)
		var axis := (leg*50+span*(.5-.23*skew))*(-1 if i<8 else 1)
		for dim in 2:
			var vertical := dim==0
			if shift[dim]==0 or absf(base[1-dim]+16-axis)>32:
				continue
			rng.seed = ("%s/notch/%d/%d"%[seed_text,i,dim]).hash()
			if leg in [2,4,5] and rng.randf()<.55:
				continue
			var gap := turn(axis,vertical,0)
			var limit := minf(absf(axis)-24,rng.randf_range(70,124))
			for side in [-1,1]:
				var edge := 3.2
				while true:
					var radius := 3.0 if edge<4 else rng.randf_range(3.5,9)
					var across: float = gap+side*(edge+radius)
					if absf(across)+radius>limit:
						break
					var p := Vector2(axis+rng.randf_range(-.65,.65),across)
					if vertical:
						p = Vector2(p.y,p.x)
					if distance(p,base)<=radius+6:
						ridges.append(p)
						radii.append(radius)
					edge += 2*radius-1.4


static func inner(axis: float,vertical: bool,anchor: Vector2) -> float:
	var along := anchor.y if vertical else anchor.x
	var side := anchor.x if vertical else anchor.y
	var delta := axis-along
	return side*(1.0-smoothstep(36.,150.-signf(delta)*along,absf(delta)))


static func post(point: Vector2,anchor: Vector2) -> Vector2:
	if anchor==Vector2.ZERO or point.length()!=100:
		return point
	var vertical := point.y!=0
	var axis := lerpf(anchor.y if vertical else anchor.x,(point.y if vertical else point.x)*1.5,.8)
	var side := inner(axis,vertical,anchor)
	return Vector2(side,axis) if vertical else Vector2(axis,side)


func _place(p: Vector2, radius: float, base: Vector2, area: Vector2i) -> void:
	if distance(p,base)>radius+6 or maxf(absf(p.x),absf(p.y))+radius>394 or p.length()<radius+42:
		return
	if routed and hub!=Vector2.ZERO and maxf(absf(p.x),absf(p.y))<156+radius:
		return
	if area == Vector2i.ZERO and p.distance_to(Vector2(-132,0))<radius+10:
		return
	if area == Vector2i.RIGHT and p.distance_to(Vector2(-314,0))<radius+14:
		return
	# Test a strip around the entire disk, including the approach to posts.
	var reach := ceili(radius)+5
	for vertical in [false,true]:
		if absf(p.x if vertical else p.y)>=reach+36:
			continue
		var axis := p.y if vertical else p.x
		for d in range(-reach,reach+1,2):
			var a := axis+d
			var side := turn(a,vertical,0)
			if p.distance_to(Vector2(side,a) if vertical else Vector2(a,side))<reach:
				return
	ridges.append(p)
	radii.append(radius)


static func modern(recipe: Dictionary) -> bool:
	return recipe.get("traversal",{}).get("policy") in ["mountain-passes-v1","mountain-passes-v2","mountain-passes-v3"]


static func exits(area: Vector2i, nearby: Dictionary) -> String:
	var recipe: Dictionary = nearby.get(area,{})
	if not modern(recipe):
		return ""
	var names := PackedStringArray()
	for i in 4:
		var other: Vector2i = area+[Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT][i]
		if not sealed(area,other,nearby) and (nearby.has(other) or SIDES[i] not in recipe.traversal.obstacles):
			var label: String = SIDES[i].left(1).to_upper()
			if nearby.has(other):
				label += str(Discovery.required_level(nearby[other]))
			names.append(label)
	return "  ".join(names)


static func sealed(a: Vector2i, b: Vector2i, nearby: Dictionary) -> bool:
	if a == b or not modern(nearby.get(a,{})) or not modern(nearby.get(b,{})):
		return false
	var delta := b-a
	if delta.length_squared()!=1:
		return true
	var side := [Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT].find(delta)
	# A mixed-generation edge keeps any existing path and any new bypass.
	var first: bool = SIDES[side] in nearby[a].traversal.obstacles
	var second: bool = SIDES[(side+2)%4] in nearby[b].traversal.obstacles
	return first and second if nearby[a].traversal.policy != nearby[b].traversal.policy else first or second


# Stamp overlapping rocks along the visible Voronoi border. The same
# canonical pair and distances are used on either side of a chunk seam.
func borders(base: Vector2, area: Vector2i, regions, nearby: Dictionary) -> void:
	var start := area*800+Vector2i(400,400)
	for a: Vector2i in regions.sites:
		if not nearby.has(a):
			regions.missing[a] = true
			continue
		for b: Vector2i in regions.sites:
			if b<=a or not sealed(a,b,nearby):
				continue
			var u := Vector2(Discovery.site(a)+a*800-start)
			var v := Vector2(Discovery.site(b)+b*800-start)
			var mid := (u+v)*0.5
			var normal := (v-u).normalized()
			var along := normal.orthogonal()
			var middle := roundi((base+Vector2.ONE*16-mid).dot(along)/4)
			for j in range(middle-9,middle+10):
				var p := mid+along*(j*4)
				if distance(p,base)>10:
					continue
				var pos := Vector3(p.x,0,-p.y)
				var test := Vector3(normal.x,0,-normal.y)*0.15
				if Discovery.region(pos-test,start)!=a or Discovery.region(pos+test,start)!=b:
					continue
				ridges.append(p)
				radii.append(3.6+posmod(hash(Vector3i(a.x,a.y,j)),400)*0.01)


func scale_at(axis: float, vertical: bool) -> float:
	if curves.is_empty():
		return width(axis)
	var slope := (turn(axis+0.5,vertical,0)-turn(axis-0.5,vertical,0))
	return sqrt(1+slope*slope)


static func distance(p: Vector2, base: Vector2) -> float:
	return p.distance_to(p.clamp(base,base+Vector2.ONE*32))


func turn(axis: float, vertical: bool, original: float) -> float:
	var a := absf(axis)
	if not curves.is_empty():
		var i := mini(7,floori(a/50))
		var t := clampf(a/50-i,0,1)
		if routed:
			if a<150 and hub!=Vector2.ZERO:
				return inner(axis,vertical,hub)
			if a>=300:
				i = 6
				t = clampf((a-300)/100,0,1)
		var shift := curves[i+(8 if axis>0 else 0)]
		# Move the apex up to six metres either way without shifting landings.
		var skew := 0.9*(fposmod(absf(shift.x+shift.y),1.0)-0.5)
		var wave := sin(PI*(t+skew*t*(1.0-t)))
		var bend := (shift.x if vertical else shift.y)*(smoothstep(.02,.82,wave) if routed else wave*wave)
		# Match old paving near the village and seams.
		var old := (4.0 if vertical else -3.0)*sin(axis*TAU/100)
		return bend+old*(1.0-smoothstep(32,50,a)+smoothstep(365,400,a))
	var i := 0 if a<125 else (1 if a<225 else (2 if a<313 else 3))
	var d := absf(a-CENTERS[i])
	if d>=HALF_WIDTH:
		return original*smoothstep(2,6,minf(absf(a-150),absf(a-250)))
	var shift := shifts[i+(4 if axis>0 else 0)]
	return lerpf(shift.x if vertical else shift.y,original,smoothstep(4,HALF_WIDTH,d))


# Correct for the slope of the fast turns so the paving has usable width.
static func width(axis: float) -> float:
	var a := absf(axis)
	var i := 0 if a<125 else (1 if a<225 else (2 if a<313 else 3))
	var d := absf(a-CENTERS[i])
	return 1.0+1.9*smoothstep(4,11,d)*(1.0-smoothstep(14,22,d))


func obstructed(p: Vector2, margin := 0.0) -> bool:
	for i in ridges.size():
		var reach := radii[i]+margin
		if p.distance_squared_to(ridges[i])<reach*reach:
			return true
	return false
