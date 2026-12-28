extends RefCounted
## One scalar per Voronoi sector. Global integer metres avoid drift at distant seams.
const TYPES := ["meadow","forest","desert","ice","marsh","lava","ruins","rocky"]
# Bundled regions/1 for already acquired recipes with no new dependencies.
const STARTER := {
	"names": ["Dawn", "Dusk", "Pale", "Rose", "Jade", "Rust", "Iris", "Ash"],
	"colors": {
		"meadow": ["79a457", "baa448", "8ebe82", "b97478", "54b19c", "ba8152", "8c80b9", "5b9659"],
		"forest": ["206349", "435b88", "617937", "72394d", "22767c", "884d2e", "594382", "366353"],
		"desert": ["dda455", "bc6850", "dfbd85", "d69884", "a48356", "d68037", "b688af", "ada588"],
		"ice": ["92dafa", "9eaaff", "cbf0eb", "e3bbde", "63bfc8", "c8d8ef", "b6a4e4", "8bb6ce"],
		"marsh": ["418e85", "708553", "749e79", "915169", "4392a1", "92684b", "655887", "32535f"],
		"lava": ["572941", "7c351e", "632432", "843d51", "28424c", "743c32", "492258", "3f3445"],
		"ruins": ["938369", "626b88", "889380", "a77169", "4f817a", "986545", "846481", "545d72"],
		"rocky": ["636683", "826652", "76878a", "97636f", "446473", "ab6a49", "76528b", "44485a"]
	},
	"spawns": {
		"meadow": ["ember", "jack"],
		"forest": ["fang", "hart"],
		"desert": ["jack", "kite"],
		"ice": ["rime", "fang"],
		"marsh": ["toad"],
		"lava": ["ember", "kite"],
		"ruins": ["kite", "hart"],
		"rocky": ["hart", "fang"]
	}
}

var catalog: Dictionary
var tones := PackedColorArray()
var codes := PackedByteArray()
var interior := false
var cell_owner := Vector2i.ZERO
var effects := PackedVector2Array()
var colors := PackedColorArray()


func _init(definitions := STARTER) -> void:
	catalog = definitions
	for key in TYPES:
		for rgb in catalog.colors[key]:
			colors.append(Color(rgb))


const Discovery := preload("res://scripts/quadrant_discovery.gd")
const LEGACY := ["meadow","forest","heath","fen"]
var start: Vector2i
var layouts := {}
var source: Dictionary
var neighbors: Dictionary
var missing := {}


# Stable projection of old immutable records, shared with sectorValue on the server.
static func value(recipe: Dictionary) -> float:
	var terrain: Dictionary = recipe.terrain
	if terrain.has("biome"):
		return terrain.biome
	if recipe.coordinate.x == 0 and recipe.coordinate.y == 0:
		return 0
	var weights: Dictionary = terrain.get("regions",terrain.get("mix",{}))
	var keys := TYPES if terrain.has("regions") else LEGACY
	if weights.is_empty():
		weights = {"meadow":0,"forest":0,"heath":0,"fen":0}
		for site in terrain.sites:
			weights[site.biome] += 1
	var best := 0
	for i in range(1,keys.size()):
		if weights[keys[i]] > weights[keys[best]]:
			best = i
	return best if terrain.has("regions") else [0,1,7,4][best]


static func families(number: float) -> Array:
	return TYPES.slice(floori(number),ceili(number)+1)


# Intersect the convex cell with one half-plane. An area quantile gives a
# single connected patch on each side, even for a very skewed cell.
static func _area(polygon: PackedVector2Array, normal: Vector2, cut: float) -> float:
	var prev := polygon[-1]
	var last := Vector2.ZERO
	var first := Vector2.ZERO
	var area := 0.0
	var begun := false
	for curr in polygon:
		var a := prev.dot(normal)-cut
		var b := curr.dot(normal)-cut
		if (a > 0) != (b > 0):
			var hit := prev.lerp(curr,a/(a-b))
			if not begun:
				first = hit
				begun = true
			area += last.cross(hit)
			last = hit
		if b <= 0:
			if not begun:
				first = curr
				begun = true
			area += last.cross(curr)
			last = curr
		prev = curr
	return absf(area+last.cross(first))*0.5


static func layout(owner: Vector2i, number: float) -> Dictionary:
	var palette := 0 if owner == Vector2i.ZERO else posmod(hash(owner),8)
	var low := floori(number)*8+palette
	var high := ceili(number)*8+palette
	if low == high:
		return {"low":low,"high":high}
	var normal := Vector2.from_angle(posmod(hash(owner+Vector2i(37,91)),360)*PI/180)
	var shape := Discovery.polygon(owner)
	var target := _area(shape,normal,3000)*(1.0-fposmod(number,1.0))
	var a := -3000.0
	var b := 3000.0
	for iteration in 19:
		var mid := (a+b)*0.5
		if _area(shape,normal,mid) < target:
			a = mid
		else:
			b = mid
	return {"low":low,"high":high,"normal":normal,"cut":(a+b)*0.5}


func prepare(anchor: Vector2i, recipe: Dictionary, nearby: Dictionary) -> void:
	start = anchor
	# Every owner encountered by this 32 m chunk lies in the supplied window.
	# Prepare lazily so a little chunk never clips the entire neighborhood.
	layouts.clear()
	missing.clear()
	source = recipe
	neighbors = nearby
	cell_owner = Discovery.region(Vector3.ZERO,start)
	interior = [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE].all(func(dir):return Discovery.region(Vector3.ZERO,start+dir*32)==cell_owner)


func _at(owner: Vector2i) -> Dictionary:
	if not layouts.has(owner):
		if neighbors.has(owner):
			layouts[owner] = layout(owner,value(neighbors[owner]))
		elif source.coordinate.x == owner.x and source.coordinate.y == owner.y:
			layouts[owner] = layout(owner,value(source))
		else:
			# Unavailable land at the outer rim may appear in the mist. Never
			# borrow different habitats from the two adjoining storage tiles.
			missing[owner] = true
			layouts[owner] = layout(owner,0.0)
	return layouts[owner]


func append(x: int, y: int) -> void:
	var point := Vector2i(x,y)
	var owner := Discovery.region(Vector3.ZERO,point)
	var cell := _at(owner)
	var code := classify(cell,Vector2(point-owner*800))
	var tone := colors[code]
	var material := _materials(code/8)
	tone.a = material.z
	tones.append(tone)
	effects.append(Vector2(material.x,material.y))
	codes.append(code)


func _entry(code: int) -> Vector4:
	var rgb := colors[code]
	return Vector4(rgb.r,rgb.g,rgb.b,code/8)


# Mesh vertices are four metres apart. Interpolating their RGB values
# invents extra colors along a boundary. Supply the same nearest sites
# and dividing line used by code_at() to only the chunks that need them.
func bind_boundaries(ground: ShaderMaterial) -> void:
	var center := _at(cell_owner)
	if interior and (center.low==center.high or codes.count(codes[0])==codes.size()):
		return
	var sites := PackedVector2Array()
	var cuts := PackedVector4Array()
	var low := PackedVector4Array()
	var high := PackedVector4Array()
	var block := Discovery.coordinate(Vector3.ZERO,start)
	var nearest := Vector2(Discovery.site(cell_owner)-(start-cell_owner*800))
	var neighbors_radius := 0 if interior else 1
	for y in range(-neighbors_radius,neighbors_radius+1):
		for x in range(-neighbors_radius,neighbors_radius+1):
			var owner := cell_owner if interior else block+Vector2i(x,y)
			if absi(owner.x)>Discovery.LIMIT or absi(owner.y)>Discovery.LIMIT:
				continue
			var offset := Vector2(start-owner*800)
			var site := Vector2(Discovery.site(owner))-offset
			# Sites farther than this can never beat the closest site on this tile.
			if site.length()>nearest.length()+92.0:
				continue
			var cell := _at(owner)
			var axis: Vector2 = cell.get("normal",Vector2.ZERO)
			sites.append(site)
			cuts.append(Vector4(axis.x,axis.y,float(cell.get("cut",0.0))-offset.dot(axis),0))
			low.append(_entry(cell.low))
			high.append(_entry(cell.high))
	ground.set_shader_parameter("site_count",sites.size())
	sites.resize(9)
	cuts.resize(9)
	low.resize(9)
	high.resize(9)
	ground.set_shader_parameter("sites",sites)
	ground.set_shader_parameter("cuts",cuts)
	ground.set_shader_parameter("lower",low)
	ground.set_shader_parameter("upper",high)


static func _materials(family: int) -> Vector3:
	return Vector3(1 if family==3 else 0,1 if family==6 else 0,1 if family==5 else 0)


func code_at(p: Vector2) -> int:
	var owner := cell_owner if interior and p.x>=0 and p.y>=0 and p.x<=32 and p.y<=32 else Discovery.region(Vector3(p.x,0,-p.y),start)
	return classify(_at(owner),Vector2(start-owner*800)+p)


static func classify(cell: Dictionary, local: Vector2) -> int:
	if cell.high == cell.low:
		return cell.low
	return cell.high if local.dot(cell.normal) > cell.cut else cell.low


func habitat(p: Vector2) -> String:
	return TYPES[code_at(p)/8]


func title(p: Vector2) -> String:
	var id := code_at(p)
	return catalog.names[id%8] + " " + TYPES[id/8].capitalize()
