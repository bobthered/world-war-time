extends RefCounted
## Slots are stable indices. Empty cells are null. Each weapon occupies one cell.
const PACK_SIZE := 16
const VAULT_SIZE := 24
const LIMIT := {"Wood": 20, "Herbs": 10, "Shells": 20, "Coins": 99, "Fangs": 10, "Sunstones": 5}
const WEAPONS := ["Sword", "Axe"]
const FISTS := {"kind": "Fists", "damage": 8, "cost": 6, "ms": 300, "rank": 0}
var pack := []
var vault := []
var equipped := -1


func _init(starter := true) -> void:
	pack.resize(PACK_SIZE)
	vault.resize(VAULT_SIZE)
	if starter:
		pack[0] = {"kind": "Sword", "damage": 16, "cost": 9, "ms": 360, "rank": 0}
		pack[1] = {"kind": "Axe", "damage": 25, "cost": 14, "ms": 520, "rank": 0}
		equipped = 0


static func roll(source: String, danger: int, guaranteed := false) -> Dictionary:
	# A full bag or a reload must never let the same drop reroll.
	var rng := RandomNumberGenerator.new()
	rng.seed = source.hash()
	if not guaranteed and rng.randf() >= 0.25:
		return {}
	var axe := rng.randi_range(0, 1)
	var quality := rng.randf()
	return {"kind": WEAPONS[axe], "rank": 2 if quality < 0.02 else (1 if quality < 0.15 else 0),
		"damage": rng.randi_range(14, 22) + 9 * axe + maxi(0, danger - 1) * 2,
		"cost": rng.randi_range(7, 12) + 5 * axe, "ms": rng.randi_range(31, 43) * 10 + 160 * axe}


func held() -> Dictionary:
	return pack[equipped] if equipped >= 0 else FISTS


func cycle() -> void:
	for i in PACK_SIZE:
		var index := (equipped + 1 + i) % PACK_SIZE
		if pack[index] and pack[index].kind in WEAPONS:
			equipped = index
			return


func totals() -> Dictionary:
	var result := {}
	for kind in LIMIT:
		result[kind] = 0
	for item in pack:
		if item and item.kind in LIMIT:
			result[item.kind] += item.count
	return result


static func _put(slots: Array, kind: String, amount: int) -> bool:
	for item in slots:
		if item and item.kind == kind:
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
			if next[i] and next[i].kind == kind:
				var paid := mini(next[i].count, due)
				next[i].count -= paid
				due -= paid
				if next[i].count == 0:
					next[i] = null
		if due:
			return false
	for kind in items:
		if not _put(next, kind, items[kind]):
			return false
	if not weapon.is_empty():
		var index := next.find(null)
		if index < 0:
			return false
		next[index] = weapon.duplicate()
	pack = next
	return true


func transfer(index: int, withdraw: bool) -> String:
	var source := vault if withdraw else pack
	var target := pack if withdraw else vault
	if index < 0 or index >= source.size() or not source[index]:
		return "Choose an occupied cell."
	var item: Dictionary = source[index]
	var next := target.duplicate(true)
	var full := "Bag full." if withdraw else "Vault full."
	var remainder := 0
	if item.kind in WEAPONS:
		var free := next.find(null)
		if free < 0:
			return full
		next[free] = item
	else:
		var amount := mini(item.count, LIMIT[item.kind])
		if not _put(next, item.kind, amount):
			return full
		remainder = item.count - amount
	if remainder:
		item.count = remainder
	else:
		source[index] = null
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
	if not data.get("pack") is Array or data.pack.size() != PACK_SIZE \
			or not data.get("vault") is Array or data.vault.size() != VAULT_SIZE \
			or not _integer(data.get("equipped"), -1, PACK_SIZE - 1):
		return false
	for slots in [data.pack, data.vault]:
		for item in slots:
			if item == null:
				continue
			if not item is Dictionary or not item.get("kind") is String:
				return false
			if item.kind in LIMIT:
				var cap: int = LIMIT[item.kind] if is_same(slots, data.pack) else 2147483647
				if not _integer(item.get("count"), 1, cap):
					return false
				item.count = int(item.count)
			elif item.kind in WEAPONS:
				for key in ["rank", "damage", "cost", "ms"]:
					if not _integer(item.get(key), 0 if key == "rank" else 1, 2 if key == "rank" else 1000):
						return false
					item[key] = int(item[key])
			else:
				return false
	pack = data.pack
	vault = data.vault
	equipped = int(data.equipped)
	return equipped == -1 or (pack[equipped] != null and pack[equipped].kind in WEAPONS)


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
