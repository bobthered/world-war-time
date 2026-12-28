extends RefCounted
## Metres from the shrine. Gaps at every 50 m keep field posts and gates reachable.
## The ground shader receives the same bend offsets as collision and cartography.
const CENTERS := [72,177,276,350]
const HALF_WIDTH := 21.0
const STONE := 2.35
var shifts := PackedVector2Array()
var ridges := PackedVector2Array()


func _init(seed_text: String, base: Vector2) -> void:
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


static func distance(p: Vector2, base: Vector2) -> float:
	return p.distance_to(p.clamp(base,base+Vector2.ONE*32))


func turn(axis: float, vertical: bool, original: float) -> float:
	var a := absf(axis)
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
	for rock in ridges:
		if p.distance_squared_to(rock)<(STONE+margin)*(STONE+margin):
			return true
	return false
