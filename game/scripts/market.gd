extends RefCounted
## Shared rarity distribution. In each ordered table the first outcome
## owns 50%, the last owns 0.01%, and all weights sum to exactly 100%.
const TICKETS := 100_000_000
const COMMON := TICKETS/2
const RAREST := TICKETS/10_000
static var tables := {}


static func table(size: int) -> PackedInt32Array:
	if tables.has(size):
		return tables[size]
	assert(size>=4 and size<=256)
	# Solve p(x)=0.5*(1/5000)^(x^shape) for the catalog length.
	var low := 0.0
	var high := 8.0
	var curve := PackedFloat64Array()
	curve.resize(size)
	for iteration in 42:
		var shape := (low+high)*0.5
		var sum := 0.0
		for i in size:
			curve[i] = COMMON*pow(0.0002,pow(float(i)/(size-1),shape))
			sum += curve[i]
		if sum>TICKETS:
			high = shape
		else:
			low = shape
	var ends := PackedInt32Array()
	var total := 0.0
	for weight in curve:
		total += weight
		ends.append(roundi(total))
	tables[size] = ends
	return ends


static func weight(size: int, index: int) -> int:
	var ends := table(size)
	return ends[index]-(ends[index-1] if index else 0)


static func draw(size: int, rng: RandomNumberGenerator) -> int:
	return table(size).bsearch(rng.randi_range(1,TICKETS))


static func odds(size: int, index: int) -> String:
	return String.num(weight(size,index)/1_000_000.0,5)+"%"


static func value(size: int, index: int, base: int) -> int:
	return roundi(float(base)*COMMON/weight(size,index))


static func material_price(index: int, sell := false) -> int:
	return value(256,index,2 if sell else 6)


static func chest_coins(source: String) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("treasure/"+source).hash()
	return [12,18,30,60,120,240,480,960][draw(8,rng)]
