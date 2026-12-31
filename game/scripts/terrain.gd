extends RefCounted
## Sample the server's compact-kernel-v1 field in double precision. Only small
## chunk-local offsets and the final sample are converted to rendering floats.
const SIZE := 32
const STEP := 4
const ROW := 1 + SIZE / STEP

const Regions := preload("res://scripts/regions.gd")
var regions: Regions
var samples := PackedVector4Array()
var original := PackedVector4Array()
var start: Vector2i


static func sample_field(terrain: Dictionary, east: float, north: float) -> Vector4:
	var meadow := 0.0
	var forest := 0.0
	var heath := 0.0
	var fen := 0.0
	var elevation := 0.0
	var radius_sq: float = terrain.radius * terrain.radius
	for site in terrain.sites:
		var dx: float = east - site.x
		var dy: float = north - site.y
		var t := 1.0 - (dx * dx + dy * dy) / radius_sq
		if t <= 0.0:
			continue
		var weight := t * t * t * t
		elevation += site.elevation * weight
		match site.biome:
			"meadow": meadow += weight
			"forest": forest += weight
			"heath": heath += weight
			"fen": fen += weight
	var total := meadow + forest + heath + fen
	var result := Vector4(meadow / total, forest / total, heath / total, elevation / total)
	if terrain.has("mix"):
		var u := fposmod(east, 800.0) / 800.0
		var v := fposmod(north, 800.0) / 800.0
		var taper := 16.0 * u * (1.0 - u) * v * (1.0 - v)
		var mix: Dictionary = terrain.mix
		result = result.lerp(Vector4(mix.meadow, mix.forest, mix.heath, result.w), taper * taper)
	return result


static func fen_weight(s: Vector4) -> float:
	# Four normalized weights sum to one. Keep elevation in the fourth component.
	return clampf(1.0 - s.x - s.y - s.z, 0, 1)


# Keep the historical vegetation weights for v4 prop placement and old saves.
const PATCHES := [Vector3(1,0,0),Vector3(0,1,0),Vector3(0,0,1),Vector3.ZERO]


static func local_cover(s: Vector4, x: int, y: int) -> Vector4:
	var u := (x - 320.0 + 32*sin(y/53.0) + 14*sin((x+y)/29.0)) / 156.0
	var v := (y - 320.0 + 31*cos(x/64.0) - 12*sin((x-y)/36.0)) / 161.0
	var col := floori(u)
	var row := floori(v)
	var horizontal := smoothstep(0.34,0.66,u-col)
	var vertical := smoothstep(0.34,0.66,v-row)
	var a := posmod(col + row*3 + row/3,4)
	var b := posmod(col + (row+1)*3 + (row+1)/3,4)
	var lower: Vector3 = PATCHES[a].lerp(PATCHES[(a+1)%4],horizontal)
	var upper: Vector3 = PATCHES[b].lerp(PATCHES[(b+1)%4],horizontal)
	var patch := lower.lerp(upper,vertical)
	var strength := 0.74
	# The starter clearing keeps the tutorial resources close to Mira.
	if absi(x-400) < 100 and absi(y-400) < 100:
		patch = Vector3.RIGHT.lerp(patch,smoothstep(40,85,Vector2(x-400,y-400).length()))
	var cover := Vector3(s.x,s.y,s.z).lerp(patch,strength)
	return Vector4(cover.x,cover.y,cover.z,s.w)


func _init(key: Vector2i, recipe: Dictionary, catalog := Regions.STARTER, nearby := {}) -> void:
	regions = Regions.new(catalog)
	start = key * SIZE
	regions.prepare(start,recipe,nearby)
	for j in ROW:
		for i in ROW:
			var x := start.x + i * STEP
			var y := start.y + j * STEP
			var raw := sample_field(recipe.terrain,x,y)
			regions.append(x,y)
			original.append(raw)
			samples.append(raw if recipe.terrain.has("biome") else local_cover(raw,x,y))


# One fine height grid drives drawing, placement and every moving actor.
# The original four-metre grid still owns habitat, ice and heat interpolation.
const SPACING := 1.0
const SIDE := 1 + int(SIZE/SPACING)
const CUT := 0.16
var heights := PackedFloat32Array()


func at(x: float, y: float, legacy := false) -> Vector4:
	var sample := _raw(x,y,legacy)
	if not heights.is_empty():
		var i := clampi(floori(x/SPACING),0,SIDE-2)
		var j := clampi(floori(y/SPACING),0,SIDE-2)
		var a := i+j*SIDE
		var u := x/SPACING-i
		var v := y/SPACING-j
		if u+v <= 1:
			sample.w = heights[a]*(1-u-v) + heights[a+1]*u + heights[a+SIDE]*v
		else:
			sample.w = heights[a+SIDE+1]*(u+v-1) + heights[a+1]*(1-v) + heights[a+SIDE]*(1-u)
	return sample


func _raw(x: float, y: float, legacy := false) -> Vector4:
	# Interpolate on the same triangles used by the visible surface.
	var i := clampi(floori(x / STEP), 0, ROW - 2)
	var j := clampi(floori(y / STEP), 0, ROW - 2)
	var h := i + j * ROW
	var u := x / STEP - i
	var v := y / STEP - j
	var values := original if legacy else samples
	var b := values[h + 1]
	var c := values[h + ROW]
	if u + v <= 1:
		return values[h] * (1 - u - v) + b * u + c * v
	return values[h + ROW + 1] * (u + v - 1) + b * (1 - v) + c * (1 - u)


# Sample the same triangles as the GPU for grass, ice and lava.
func _triangle(p: Vector2) -> Vector3i:
	var col := clampi(floori(p.x/STEP),0,ROW-2)
	var row := clampi(floori(p.y/STEP),0,ROW-2)
	var a := col+row*ROW
	if (p.x+p.y)/STEP-col-row <= 1.0:
		return Vector3i(a,a+1,a+ROW)
	return Vector3i(a+ROW+1,a+ROW,a+1)


func surface(p: Vector2) -> Color:
	var tri := _triangle(p)
	var f := (p/STEP-Vector2(tri.x%ROW,tri.x/ROW)).abs()
	var colors := regions.tones
	return colors[tri.x]*(1-f.x-f.y)+colors[tri.y]*f.x+colors[tri.z]*f.y


func footing(p: Vector2) -> Vector2:
	var tri := _triangle(p)
	var f := (p/STEP-Vector2(tri.x%ROW,tri.x/ROW)).abs()
	var effects := regions.effects
	var ice := effects[tri.x].x*(1-f.x-f.y)+effects[tri.y].x*f.x+effects[tri.z].x*f.y
	var tone := regions.tones
	var lava := tone[tri.x].a*(1-f.x-f.y)+tone[tri.y].a*f.x+tone[tri.z].a*f.y
	return Vector2(ice,lava)


# Reuse topology. The diagonals coincide exactly with the coarse triangles.
static var triangles := PackedInt32Array()
static var sources := PackedVector3Array()
static var weights := PackedVector3Array()


# Market street, northbound garden lane and the back court. Keep this
# distance field identical to the lanes in ground.gdshader.
static func lane_edge(p: Vector2, lots: int) -> float:
	var lane := maxf(absf(p.y-6.4)-1.15,absf(p.x+14.)-18.)
	if lots>=3:
		lane = minf(lane,maxf(absf(p.x+7.)-1.,absf(p.y-14.7)-8.7))
		lane = minf(lane,maxf(absf(p.x+23.)-1.1,absf(p.y-13.)-7.))
		lane = minf(lane,maxf(absf(p.x+15.3)-8.7,absf(p.y-18.4)-1.))
	return lane


static func relief(p: Vector2, distance: float, lots: int, hub := Vector2.ZERO) -> float:
	# Periodic swells meet on opposite sector edges. Ease off close to doors.
	var r := p.distance_to(hub)
	var hill := 0.24*sin((p.x+p.y)*TAU/32.0) + 0.17*sin((p.y-2*p.x)*TAU/50.0)
	hill += 0.075*cos(p.y*TAU/16.0)*sin(p.x*TAU/16.0)
	var edge := minf(distance-1.85,r-5.2)
	if lots and r<37:
		edge = minf(edge,lane_edge(p-hub,lots)-.12)
	return hill*smoothstep(15,42,r) - CUT*(1.0-smoothstep(-0.49,0.49,edge))


func mesh(road: Callable, passes, lots: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var effects := PackedVector2Array()
	var climate := PackedFloat32Array()
	var base := Vector2(posmod(start.x,800),posmod(start.y,800)) - Vector2(400,400)
	var east := PackedVector2Array()
	var north := PackedVector2Array()
	for n in SIDE:
		var y := base.y+n*SPACING
		var x := base.x+n*SPACING
		# A slope sample half a metre inside belongs to the local seed. The
		# common landing itself must also fit neighbors from older generators.
		east.append(Vector2(road.call(x,false),1.0 if absf(x)==400 else passes.scale_at(x,false)))
		north.append(Vector2(road.call(y,true),1.0 if absf(y)==400 else passes.scale_at(y,true)))
	if triangles.is_empty():
		for j in SIDE-1:
			for i in SIDE-1:
				var a := i+j*SIDE
				triangles.append_array([a,a+SIDE,a+1,a+SIDE,a+SIDE+1,a+1])
		# Map the shared topology to the original four-metre samples only once.
		for j in SIDE:
			for i in SIDE:
				var q := Vector2(i,j)*SPACING
				var tri := _triangle(q)
				var f := (q/STEP-Vector2(tri.x%ROW,tri.x/ROW)).abs()
				sources.append(Vector3(tri))
				weights.append(Vector3(1-f.x-f.y,f.x,f.y))
	var tones := regions.tones
	var flags := regions.effects
	var styles := regions.climate
	heights.clear()
	for j in SIDE:
		for i in SIDE:
			var q := Vector2(i,j)*SPACING
			var p := base+q
			var dist := minf(absf(p.x-north[j].x)/north[j].y,absf(p.y-east[i].x)/east[i].y)
			var tri := Vector3i(sources[i+j*SIDE])
			var w := weights[i+j*SIDE]
			var raw := samples[tri.x].w*w.x+samples[tri.y].w*w.y+samples[tri.z].w*w.z
			var h := raw+relief(p,dist,lots,passes.hub)
			heights.append(h)
			vertices.append(Vector3(q.x,h,-q.y))
			uv.append(p)
			colors.append(tones[tri.x]*w.x+tones[tri.y]*w.y+tones[tri.z]*w.z)
			effects.append(flags[tri.x]*w.x+flags[tri.y]*w.y+flags[tri.z]*w.z)
			for k in 4:
				climate.append(styles[tri.x*4+k]*w.x+styles[tri.y*4+k]*w.y+styles[tri.z*4+k]*w.z)
	return build_mesh(vertices, colors, triangles, uv, effects, climate)


static func build_mesh(vertices: PackedVector3Array, colors: PackedColorArray,
		indices := PackedInt32Array(), uv := PackedVector2Array(), effects := PackedVector2Array(),
		climate := PackedFloat32Array()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	if not indices.is_empty():
		arrays[Mesh.ARRAY_INDEX] = indices
	if not uv.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uv
	if not effects.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = effects
	var flags := 0
	if not climate.is_empty():
		arrays[Mesh.ARRAY_CUSTOM0] = climate
		flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return result
