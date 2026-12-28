extends RefCounted
## Stable place names for the shared world. Never reorder the words or use a
## random roll here. Clues can name a sector long before we have its recipe.
const STORY := {
	Vector2i(0, 0): "Bellmarch",
	Vector2i(1, 0): "Orchard End",
	Vector2i(2, 0): "Mercy Ford",
	Vector2i(3, 0): "Cinderwake",
	Vector2i(3, 1): "Shifters' Rest",
	Vector2i(3, 2): "Ironrail",
	Vector2i(3, 3): "Winch Hollow",
	Vector2i(3, 4): "Morrowdeep",
	Vector2i(8, 4): "Stillnoon"
}
const ROOTS := [
	"Alder", "Amber", "Anvil", "Arrow", "Ash", "Aspen", "Autumn", "Birch",
	"Black", "Blue", "Brass", "Briar", "Bronze", "Candle", "Cinder", "Cloud",
	"Copper", "Crow", "Dawn", "Deer", "Dusk", "Wren", "Elder", "Elm",
	"Ember", "Falcon", "Flint", "Fox", "Frost", "Glass", "Gold", "Grey",
	"Storm", "High", "Winter", "Wild", "Iron", "Ivory", "Pearl", "King",
	"Lark", "Last", "Long", "Lost", "Low", "Mist", "Moon", "Moss",
	"Night", "Thorn", "Oak", "Old", "Pale", "Pine", "Rain", "Rook",
	"Red", "Reed", "Rose", "Salt", "Silver", "Hawk", "Star", "Stone"
]
const LANDS := [
	"Bank", "Barrow", "Basin", "Bend", "Bluffs", "Border", "Bowl", "Brae",
	"Brook", "Cairn", "Chase", "Cliffs", "Coast", "Cradle", "Crest", "Cross",
	"Dale", "Deep", "Dell", "Den", "Downs", "Drift", "Edge", "End",
	"Falls", "Fen", "Field", "Flats", "Fold", "Ford", "Glen", "Gorge",
	"Grove", "Hall", "Heath", "Heights", "Hill", "Hollow", "Hope", "Horn",
	"Keep", "Landing", "Lea", "March", "Mere", "Mill", "Moor", "Pass",
	"Path", "Peak", "Plain", "Point", "Reach", "Rest", "Ridge", "Rise",
	"Run", "Shelf", "Shore", "Spire", "Steps", "Vale", "Watch", "Wood"
]
const ONSETS := "bcdfghjklmnprstvwxyz"
const VOWELS := "aeiou"
const ENDINGS := "lnrmsktd"


static func _signed_index(value: int) -> int:
	return 2 * value if value >= 0 else -2 * value - 1


static func at(point: Vector2i) -> String:
	if STORY.has(point):
		return STORY[point]
	# Number successive square shells without gaps. Use 64-bit ints throughout
	# so even the outermost positive and negative addresses remain distinct.
	var x := _signed_index(point.x)
	var y := _signed_index(point.y)
	var rank := x * x + x + y if x >= y else y * y + x
	if rank < 4096:
		# Two reversible offsets mix the 64 x 64 pairs around the starting town.
		var root := (rank / 64 + 13 * rank) % 64
		var suffix := (rank + 18 * root) % 64
		return ROOTS[root] + " " + LANDS[suffix]
	# Farther afield use a pronounceable stem and a landform. Each pair of
	# letters encodes one base-100 digit, shifted by the word ending and land.
	# No local root has this consonant-vowel pattern with a final consonant.
	var number := rank - 4096
	var land := (number % 64 + number / 64) % 64
	var ending := number / 64 % 8
	var digits := number / 512
	var stem := ""
	while digits > 0 or stem.length() < 4:
		var digit := (digits + 37 * land + 13 * ending + 19 * stem.length()) % 100
		stem += ONSETS[digit / 5] + VOWELS[digit % 5]
		digits /= 100
	return stem.capitalize() + ENDINGS[ending] + " " + LANDS[land]


static func from_site(site: Dictionary) -> String:
	return at(Vector2i(site.x, site.y))
