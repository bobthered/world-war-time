extends RefCounted
## A covered cell refers to the top-left cell. Only anchors are serialized.
const PACK_COLS := 8
const VAULT_COLS := 12
const ROWS := 8
const PACK_SIZE := PACK_COLS * ROWS
const VAULT_SIZE := VAULT_COLS * ROWS
const SHAPES := {"Sword": Vector2i(1, 2), "Axe": Vector2i(2, 2), "Shield": Vector2i(2, 2)}
const LIMIT := {"Wood": 20, "Herbs": 10, "Shells": 20, "Coins": 99, "Fangs": 10, "Sunstones": 5}
const WEAPONS := ["Sword", "Axe"]
const DURABILITY := {"Sword": 80, "Axe": 100}
const FISTS := {"kind": "Fists", "damage": 8, "cost": 6, "ms": 300, "rank": 0}
var pack := []
var vault := []
var equipped := -1


func _init(starter := true) -> void:
	pack.resize(PACK_SIZE)
	vault.resize(VAULT_SIZE)
	if starter:
		_place(pack, 0, {"kind": "Sword", "damage": 16, "cost": 9, "ms": 360, "rank": 0, "durability": DURABILITY.Sword})
		_place(pack, 1, {"kind": "Axe", "damage": 25, "cost": 14, "ms": 520, "rank": 0, "durability": DURABILITY.Axe})
		equipped = 0


static func anchor(slots: Array, index: int) -> int:
	return slots[index] if slots[index] is int else index


static func shape(item: Dictionary) -> Vector2i:
	return SHAPES.get(item.kind, Vector2i.ONE)


static func _cells(size: int, index: int, footprint: Vector2i) -> Array:
	var columns := PACK_COLS if size == PACK_SIZE else VAULT_COLS
	if index % columns + footprint.x > columns or index / columns + footprint.y > ROWS:
		return []
	var result := []
	for row in footprint.y:
		for col in footprint.x:
			result.append(index + row * columns + col)
	return result


static func _place(slots: Array, index: int, item: Dictionary) -> bool:
	var footprint := shape(item)
	for i in (range(slots.size()) if index < 0 else [index]):
		if slots[i] != null:
			continue
		var cells := _cells(slots.size(), i, footprint)
		if cells.is_empty() or cells.any(func(pos): return slots[pos] != null):
			continue
		for pos in cells:
			slots[pos] = i
		slots[i] = item
		return true
	return false


static func _clear(slots: Array, index: int) -> void:
	for pos in _cells(slots.size(), index, shape(slots[index])):
		slots[pos] = null


func discard(index: int) -> void:
	index = anchor(pack, index)
	_clear(pack, index)
	if equipped == index:
		equipped = -1


func shield_defense() -> int:
	var best := 0
	for item in pack:
		if item is Dictionary and item.kind == "Shield":
			best = maxi(best, item.defense)
	return best


static func snapshot(slots: Array) -> Array:
	return slots.map(func(item): return item if item is Dictionary else null)


static func roll(source: String, danger: int, guaranteed := false) -> Dictionary:
	# A full bag or a reload must never let the same drop reroll.
	var rng := RandomNumberGenerator.new()
	rng.seed = source.hash()
	if not guaranteed and rng.randf() >= 0.25:
		return {}
	var axe := rng.randi_range(0, 1)
	var quality := rng.randf()
	return {"kind": WEAPONS[axe], "rank": 2 if quality < 0.02 else (1 if quality < 0.15 else 0),
		"durability": DURABILITY[WEAPONS[axe]],
		"damage": rng.randi_range(14, 22) + 9 * axe + maxi(0, danger - 1) * 2,
		"cost": rng.randi_range(7, 12) + 5 * axe, "ms": rng.randi_range(31, 43) * 10 + 160 * axe}


func held() -> Dictionary:
	return pack[equipped] if equipped >= 0 else FISTS


func wear(amount: int) -> String:
	if equipped < 0:
		return ""
	var item := held()
	item.durability -= amount
	if item.durability > 0:
		return ""
	discard(equipped)
	cycle()
	return "%s broke · %s ready" % [item.kind, held().kind]


func cycle() -> void:
	for i in PACK_SIZE:
		var index := (equipped + 1 + i) % PACK_SIZE
		if pack[index] is Dictionary and pack[index].kind in WEAPONS:
			equipped = index
			return


const VALUES := {"Wood":1,"Herbs":2,"Shells":3,"Fangs":6,"Sunstones":15}


func quote(index: int, repair: bool) -> int:
	var item: Variant = pack[anchor(pack,index)]
	if not item or item.kind == "Coins":
		return 0
	if item.kind in WEAPONS:
		var max_wear: int = DURABILITY[item.kind]
		if repair:
			return ceili((max_wear-item.durability) / 5.0)
		return maxi(1,floori((item.damage*0.5 + item.rank*5)*item.durability/max_wear))
	if repair:
		return 0
	return 3 + item.defense if item.kind == "Shield" else VALUES[item.kind]


func service(index: int, repair: bool) -> String:
	index = anchor(pack,index)
	var amount := quote(index,repair)
	var item: Variant = pack[index]
	if not amount:
		return "Choose a worn weapon." if repair else "Choose something to sell."
	if repair:
		if not exchange({"Coins":amount}):
			return "Not enough coins."
		pack[index].durability = DURABILITY[item.kind]
		return "%s restored for %d coins." % [item.kind,amount]
	# Remove from the selected stack only. A failed payout consumes nothing.
	var next := pack.duplicate(true)
	if item.get("count",1) > 1:
		next[index].count -= 1
	else:
		_clear(next,index)
	if not _put(next,"Coins",amount):
		return "Make space for the coins first."
	pack = next
	if equipped == index:
		equipped = -1
		cycle()
	return "Sold one unit of %s for %d coins." % [item.kind,amount]


func totals() -> Dictionary:
	var result := {}
	for kind in LIMIT:
		result[kind] = 0
	for item in pack:
		if item is Dictionary and item.kind in LIMIT:
			result[item.kind] += item.count
	return result


static func _put(slots: Array, kind: String, amount: int) -> bool:
	for item in slots:
		if item is Dictionary and item.kind == kind:
			var moved := mini(amount, maxi(0, LIMIT[kind] - item.count))
			item.count += moved
			amount -= moved
	while amount > 0:
		var index := slots.find(null)
		if index < 0:
			return false
		var moved := mini(amount, LIMIT[kind])
		slots[index] = {"kind": kind, "count": moved}
		amount -= moved
	return true


# Costs and rewards commit together, even when payment frees the last cell.
func exchange(cost: Dictionary, items := {}, weapon := {}) -> bool:
	var next := pack.duplicate(true)
	for kind in cost:
		var due: int = cost[kind]
		for i in next.size():
			if next[i] is Dictionary and next[i].kind == kind:
				var paid := mini(next[i].count, due)
				next[i].count -= paid
				due -= paid
				if next[i].count == 0:
					next[i] = null
		if due:
			return false
	# Reserve contiguous space before single-cell rewards can fragment it.
	if not weapon.is_empty() and not _place(next, -1, weapon.duplicate()):
		return false
	for kind in items:
		if not _put(next, kind, items[kind]):
			return false
	pack = next
	return true


func transfer(index: int, withdraw: bool) -> String:
	var source := vault if withdraw else pack
	var target := pack if withdraw else vault
	if index < 0 or index >= source.size() or source[index] == null:
		return "Choose an occupied cell."
	index = anchor(source, index)
	var item: Dictionary = source[index]
	var next := target.duplicate(true)
	var full := "Bag full." if withdraw else "Vault full."
	var remainder := 0
	if item.kind in SHAPES:
		if not _place(next, -1, item):
			return full + " Need adjacent cells."
	else:
		var amount := mini(item.count, LIMIT[item.kind])
		if not _put(next, item.kind, amount):
			return full
		remainder = item.count - amount
	if remainder:
		item.count = remainder
	else:
		_clear(source, index)
	if withdraw:
		pack = next
	else:
		vault = next
		if equipped == index:
			equipped = -1
	return ("Withdrew " if withdraw else "Stored ") + item.kind


static func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is float or value is int) and value >= low and value <= high and value == int(value)


func restore(data: Dictionary) -> bool:
	if data.version == 1:
		return _legacy(data)
	var old: bool = data.version == 2
	var capacity := 16 if old else PACK_SIZE
	if not data.get("pack") is Array or data.pack.size() != capacity \
			or not data.get("vault") is Array or data.vault.size() != (24 if old else VAULT_SIZE) \
			or not _integer(data.get("equipped"), -1, capacity - 1):
		return false
	equipped = -1
	for slots in [data.pack, data.vault]:
		var carried := is_same(slots, data.pack)
		var target := pack if carried else vault
		target.fill(null)
		for i in slots.size():
			var item: Variant = slots[i]
			if item == null:
				continue
			if not item is Dictionary or not item.get("kind") is String:
				return false
			if item.kind in LIMIT:
				var cap: int = LIMIT[item.kind] if carried else 2147483647
				if not _integer(item.get("count"), 1, cap):
					return false
				item.count = int(item.count)
			elif item.kind == "Shield":
				if not _integer(item.get("defense"), 1, 9007199254740991):
					return false
				item.defense = int(item.defense)
			elif item.kind in WEAPONS:
				if data.version < 4 and not item.has("durability"):
					item.durability = DURABILITY[item.kind]
				if not _integer(item.get("durability"), 1, DURABILITY[item.kind]):
					return false
				item.durability = int(item.durability)
				for key in ["rank", "damage", "cost", "ms"]:
					if not _integer(item.get(key), 0 if key == "rank" else 1, 2 if key == "rank" else 1000):
						return false
					item[key] = int(item[key])
			else:
				return false
			# Reserve a 2x2 region per old slot, even for a completely full save.
			var columns := 4 if carried else 6
			var index: int = (i / columns * columns * 4 + i % columns * 2) if old else i
			if not _place(target, index, item):
				return false
			if carried and data.equipped == i and item.kind in WEAPONS:
				equipped = index
	return data.equipped == -1 or equipped >= 0


func _legacy(data: Dictionary) -> bool:
	if not data.get("bag") is Dictionary or not data.bag.has_all(["Wood", "Herbs", "Shells", "Coins"]) \
			or not _integer(data.get("weapon"), 0, 1):
		return false
	var ranks: Variant = data.get("ranks", [0, 0])
	if not ranks is Array or ranks.size() != 2:
		return false
	for i in 2:
		if not _integer(ranks[i], 0, 2):
			return false
		pack[i].rank = int(ranks[i])
	equipped = int(data.weapon)
	for kind in LIMIT:
		var count: Variant = data.bag.get(kind, 0)
		if not _integer(count, 0, 2147483647):
			return false
		var carried := mini(int(count), pack.count(null) * LIMIT[kind])
		_put(pack, kind, carried)
		if count > carried:
			# Pre-grid saves may have huge totals. Withdraw one capped stack per action.
			vault[vault.find(null)] = {"kind": kind, "count": int(count) - carried}
	return true
