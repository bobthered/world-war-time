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
const BORDER := 16.0
const WOODS_EDGE := 310.0
var sites: Array[Vector2i] = []
var effects := PackedVector2Array()
var climate := PackedFloat32Array()
var colors := PackedColorArray()


# Art direction for the original eight palettes. Leave custom catalog colors
# intact. The map and terrain both read this projection, never edit a recipe.
const GLADE := {
	"meadow": ["1ca798","258898","54be9e","3aaf89","22b6aa","4baa79","609bb0","258d7b"],
	"forest": ["135655","214563","315a41","293e58","0c535e","1d5d41","374463","183e43"],
	"desert": ["f5b45c","df7447","fcd589","ed9967","dfb469","ed8738","ea996f","e4ab77"],
	"ice": ["94dcfb","86b9ff","b3eeff","c1c9ff","6ed8ed","acd9ff","a5b2f3","99d7e6"],
	"marsh": ["709150","828b38","889944","5b804b","45905e","959747","567440","49683c"],
	"lava": ["632643","782448","721f3b","882b40","592348","822333","592055","502037"],
	"ruins": ["9986bb","796bb2","a290c7","a47199","767dbf","9469a1","936bb7","755685"],
	"rocky": ["52637d","565476","647585","715877","426279","836064","66577f","423f63"]
}


func _init(definitions := STARTER) -> void:
	catalog = definitions
	for key in TYPES:
		var palette: Array = catalog.colors[key]
		if GLADE.has(key) and palette == STARTER.colors[key]:
			palette = GLADE[key]
		for rgb in palette:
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


# A faint shift on an already saved meadow should still read at game scale.
# Keep the original unshifted starter and pre-hue terrain neutral.
static func display_hue(recipe: Dictionary) -> int:
	var terrain: Dictionary = recipe.get("terrain",{})
	if not terrain.has("hueShift"):
		return 0
	var degrees := int(terrain.hueShift)
	if absi(degrees)>=16 or (recipe.coordinate.x==0 and recipe.coordinate.y==0):
		return degrees
	# Spread old, nearly invisible shifts across the same range as new
	# recipes, preserving their direction and relative order.
	return (-1 if degrees<0 else 1)*(16+absi(degrees))


static func layout(owner: Vector2i, number: float) -> Dictionary:
	# Preserve the starter's west road and den.
	if owner == Vector2i.ZERO and number == 0.0:
		return {"low":0,"high":8,"den":true}
	var palette := 0 if owner == Vector2i.ZERO else posmod(hash(owner),8)
	var low := floori(number)*8+palette
	var high := ceili(number)*8+palette
	if low == high:
		return {"low":low,"high":high}
	# Each plane projects to 1 on its Voronoi edge, 0 at the site.
	# The maximum is radial distance normalized to the actual boundary,
	# including clipped corners. Compute once, never per terrain sample.
	var center := Vector2(Discovery.site(owner))
	var polygon := Discovery.polygon(owner)
	var planes := PackedVector2Array()
	var prev := polygon[-1]
	for vertex in polygon:
		var normal := (vertex-prev).orthogonal()
		var reach := normal.dot(vertex-center)
		if not is_zero_approx(reach):
			planes.append(normal/reach)
		prev = vertex
	var fraction := number-floorf(number)
	return {"low":low,"high":high,"center":center,"planes":planes,
		"depth":minf(fraction,1.-fraction),"upper":fraction>=0.5}


# Return the weight of the higher-numbered family. A 0.75 woodland
# finishes fading from meadow a quarter of the way in from every side.
static func blend(cell: Dictionary, local: Vector2) -> float:
	if cell.low==cell.high:
		return 0.
	if cell.has("den"):
		return 1.-smoothstep(WOODS_EDGE-BORDER,WOODS_EDGE+BORDER,local.x)
	var offset: Vector2 = local-cell.center
	var distance := 0.
	for plane: Vector2 in cell.planes:
		distance = maxf(distance,offset.dot(plane))
	var core := smoothstep(0.,cell.depth,1.-distance)
	return core if cell.upper else 1.-core


func prepare(anchor: Vector2i, recipe: Dictionary, nearby: Dictionary) -> void:
	start = anchor
	# Every owner encountered by this 32 m chunk lies in the supplied window.
	# Prepare lazily so a little chunk never clips the entire neighborhood.
	layouts.clear()
	missing.clear()
	source = recipe
	neighbors = nearby
	cell_owner = Discovery.region(Vector3.ZERO,start)
	# Candidate distances can change by at most the tile diagonal relative
	# to the closest site at its center. Keep the entire fade on both sides.
	sites = _nearby_sites(start+Vector2i(16,16),46.0)
	interior = [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE].all(func(dir):return Discovery.region(Vector3.ZERO,start+dir*32)==cell_owner)


static func _nearby_sites(middle: Vector2i, margin: float) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var block := Discovery.coordinate(Vector3.ZERO,middle)
	var closest := Discovery.region(Vector3.ZERO,middle)
	var limit := Vector2(Discovery.site(closest)+(closest*800-middle)).length()+margin+2*BORDER
	for y in range(-1,2):
		for x in range(-1,2):
			var owner := block+Vector2i(x,y)
			if absi(owner.x)<=Discovery.LIMIT and absi(owner.y)<=Discovery.LIMIT and Vector2(Discovery.site(owner)+(owner*800-middle)).length()<=limit:
				found.append(owner)
	return found


static func shifted(tone: Color, degrees: float) -> Color:
	if degrees==0: return tone
	return Color.from_hsv(fposmod(tone.h+degrees/360.,1.),tone.s,tone.v,tone.a)


func owner_at(p: Vector2) -> Vector2i:
	if interior and p.x>=0 and p.y>=0 and p.x<=32 and p.y<=32:
		return cell_owner
	return Discovery.region(Vector3(p.x,0,-p.y),start)


func hue_at(p: Vector2) -> int:
	return _at(owner_at(p)).hue


func _at(owner: Vector2i) -> Dictionary:
	if not layouts.has(owner):
		var recipe: Dictionary = neighbors.get(owner,{})
		if source.coordinate.x == owner.x and source.coordinate.y == owner.y:
			recipe = source
		if recipe:
			layouts[owner] = layout(owner,value(recipe))
		else:
			# Unavailable land at the outer rim may appear in the mist. Never
			# borrow different habitats from the two adjoining storage tiles.
			missing[owner] = true
			layouts[owner] = layout(owner,0.0)
		var cell: Dictionary = layouts[owner]
		cell.hue = display_hue(recipe)
		cell.first = shifted(colors[cell.low],cell.hue)
		cell.second = shifted(colors[cell.high],cell.hue)
	return layouts[owner]


# Smooth hue and unrelated families across the seam without changing ownership.
func append(x: int, y: int) -> void:
	var point := Vector2i(x,y)
	var owner := Discovery.region(Vector3.ZERO,point)
	var cell := _at(owner)
	var code := classify(cell,Vector2(point-owner*800))
	codes.append(code)
	var nearest := Vector2(Discovery.site(owner)-(point-owner*800)).length()
	var tint := Color(0,0,0,0)
	var total := 0.0
	var flags := Vector3.ZERO
	var style := Vector4.ZERO
	var local := point-start
	var candidates := sites if local.x>=0 and local.y>=0 and local.x<=32 and local.y<=32 else _nearby_sites(point,0)
	for site in candidates:
		var offset := point-site*800
		var distance := Vector2(Discovery.site(site)-offset).length()
		var weight := 1.0-smoothstep(0.0,2*BORDER,distance-nearest)
		if weight<=0.0:
			continue
		var patch := _at(site)
		var mix := blend(patch,Vector2(offset))
		var first: Color = patch.first
		tint += first.lerp(patch.second,mix)*weight
		style += _style(patch.low/8,patch.hue).lerp(_style(patch.high/8,patch.hue),mix)*weight
		flags += _materials(patch.low/8).lerp(_materials(patch.high/8),mix)*weight
		total += weight
	tint /= total
	flags /= total
	style /= total
	climate.append_array([style.x,style.y,style.z,style.w])
	tint.a = flags.z
	tones.append(tint)
	effects.append(Vector2(flags.x,flags.y))


static func _style(family: int,hue: int) -> Vector4:
	return Vector4(hue,float(family==2),float(family==4),float(family==7))


static func _materials(family: int) -> Vector3:
	return Vector3(1 if family==3 else 0,1 if family==6 else 0,1 if family==5 else 0)


# Anchor the crowns on either side of the habitat hue. Reverse the value
# contrast for darker terrain so even a dark forest has a readable canopy.
static func canopy(ground: Color, variant: int) -> Color:
	var hue := fposmod(ground.h + [-0.076,0.049,0.089][variant],1.0)
	var bright := ground.get_luminance()<0.45
	var value: float = ([0.92,0.83,0.99] if bright else [0.73,0.54,0.62])[variant]
	return Color.from_hsv(hue,clampf(ground.s+0.15,0.42,0.74),value)


func code_at(p: Vector2) -> int:
	var owner := owner_at(p)
	return classify(_at(owner),Vector2(start-owner*800)+p)


func starter_woods(p: Vector2) -> bool:
	if start.x+p.x>WOODS_EDGE:
		return false
	return (cell_owner if interior else Discovery.region(Vector3(p.x,0,-p.y),start))==Vector2i.ZERO


static func classify(cell: Dictionary, local: Vector2) -> int:
	return cell.high if blend(cell,local)>0.5 else cell.low


# Dither whole specimens through the gradient. A position hash keeps the
# placement stream, IDs and harvest state independent of the blend.
func growth(p: Vector2) -> int:
	var owner := owner_at(p)
	var cell := _at(owner)
	var local := Vector2(start-owner*800)+p
	var sample := posmod(hash(Vector2i((local*100).round())),65536)/65536.
	return (cell.high if sample<blend(cell,local) else cell.low)/8


func habitat(p: Vector2) -> String:
	return TYPES[code_at(p)/8]


func title(p: Vector2) -> String:
	var id := code_at(p)
	return catalog.names[id%8] + " " + TYPES[id/8].capitalize()
