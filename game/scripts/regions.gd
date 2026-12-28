extends RefCounted
## Coordinates are global integer metres. Keep the same palette on either side
## of a storage boundary, including neighbors that predate landscape recipes.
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
var effects := PackedVector2Array()
var colors := PackedColorArray()


func _init(definitions := STARTER) -> void:
	catalog = definitions
	for key in TYPES:
		for rgb in catalog.colors[key]:
			colors.append(Color(rgb))


static func variant(col: int, row: int) -> int:
	# Permute one band of eight habitat sites before starting the next band.
	var band := floori(col / 8.0)
	var h := hash(Vector2i(band,row)) & 0x7fffffff
	var order := posmod(col * (1 + 2*(h%4)) + (h >> 4), 8)
	var palette := posmod(hash(Vector2i(col,row)),8)
	return order * 8 + palette


func append(x: int, y: int, base: Vector4, shares: Dictionary) -> void:
	var u := (x - 400.0 + 33*sin(y/53.0) + 13*sin((x+y)/29.0)) / 151.0
	var v := (y - 400.0 + 31*cos(x/64.0) - 12*sin((x-y)/36.0)) / 162.0
	var col := floori(u)
	var row := floori(v)
	var a := smoothstep(0.26,0.74,u-col)
	var b := smoothstep(0.26,0.74,v-row)
	var influence := [(1-a)*(1-b),a*(1-b),(1-a)*b,a*b]
	var wx := fposmod(x,800.0)/800
	var wy := fposmod(y,800.0)/800
	var taper := 16*wx*(1-wx)*wy*(1-wy)
	# Fall back to the shared support field at seams. The normalized local
	# shares bias the width of each patch without creating square edges.
	var climate := [base.x,base.y,base.x,1-base.x-base.y-base.z,1-base.x-base.y-base.z,base.z,base.y,base.z]
	var total := 0.0
	var tone := Color(0,0,0,0)
	var effect := Vector2.ZERO
	var largest := -1.0
	var code := 0
	for i in 4:
		if influence[i] == 0:
			continue
		var id := variant(col+i%2,row+i/2)
		var family := id/8
		var bias: float = climate[family]*0.5
		if shares:
			bias = lerpf(bias,shares[TYPES[family]],taper)
		var weight: float = influence[i] * (0.11 + bias)
		var color := colors[id]
		color.a = 1 if family == 5 else 0
		tone += color * weight
		if family == 3:
			effect.x += weight
		if family == 6:
			effect.y += weight
		total += weight
		if weight > largest:
			largest = weight
			code = id
	tone /= total
	effect /= total
	if absi(x-400) < 102 and absi(y-400) < 102:
		var t := smoothstep(43,91,Vector2(x-400,y-400).length())
		tone = Color(colors[0],0).lerp(tone,t)
		effect *= t
		if t < 0.5:
			code = 0
	tones.append(tone)
	effects.append(effect)
	codes.append(code)


func code_at(p: Vector2) -> int:
	return codes[clampi(roundi(p.x/4),0,8)+9*clampi(roundi(p.y/4),0,8)]


func habitat(p: Vector2) -> String:
	return TYPES[code_at(p)/8]


func title(p: Vector2) -> String:
	var id := code_at(p)
	return catalog.names[id%8] + " " + TYPES[id/8].capitalize()
