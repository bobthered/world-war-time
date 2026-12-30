extends RefCounted
## A covered cell refers to the top-left cell. Only anchors are serialized.
const PACK_COLS := 8
const VAULT_COLS := 12
const ROWS := 8
const PACK_SIZE := PACK_COLS * ROWS
const VAULT_SIZE := VAULT_COLS * ROWS
const SHAPES := {"Sword": Vector2i(1, 2), "Axe": Vector2i(2, 2), "Shield": Vector2i(2, 2)}
const Crystals := preload("res://scripts/weapon_crystals.gd")
static var crystals := {}
const Goods := preload("res://scripts/field_goods.gd")
const Market := preload("res://scripts/market.gd")
const Catalog := preload("res://scripts/commissions.gd")
const LIMIT := {"Wood": 20, "Herbs": 10, "Shells": 20, "Coins": 50000, "Fangs": 10, "Sunstones": 5,
	"Berries": 15, "Flax": 20, "Iron": 12, "Resin": 10, "Salt": 10, "Quartz": 8, "Moonstone": 5,
	"Tonic": 5, "Bandage": 8, "Repair kit": 5, "Lamp wick": 10}
static var FORAGE := ["Herbs","Berries","Flax","Iron","Resin","Salt","Quartz","Moonstone"]
const COLORS := ["ff5960","43e7f6","ffc95e","a9b9d7","ff8c38","fff9cd","ef9eff","8aaaff"]
const QUALITY := ["Common","Fine","Rare","Epic","Legendary","Mythic","Astral","Eternal"]
const ELEMENTS := ["","Ember","Frost","Storm"]
const USES := {
	"Herbs":"Restore HP or make bandages", "Berries":"Restore 55 stamina or brew tonic",
	"Flax":"Bandages, repairs and lamp wicks", "Iron":"Repair kits and blade honing",
	"Resin":"Lamp oil and repair kits", "Salt":"Brew stamina tonic",
	"Quartz":"Hone a weapon", "Moonstone":"Awaken a weapon element",
	"Lamp wick":"Deliver to the village lamplighter", "Tonic":"Restore full stamina", "Bandage":"Restore 80 HP", "Repair kit":"Restore equipped weapon by 40"
}
const WEAPONS := ["Sword", "Axe"]
const DURABILITY := {"Sword": 80, "Axe": 100}
# The largest possible axe roll includes grade bonuses and one honing.
const MAX_DAMAGE := 22 + 9 + 2*(preload("res://scripts/quadrant_discovery.gd").MAX_DANGER-1) + 12*4 + 6
const FISTS := {"kind": "Fists", "damage": 8, "cost": 6, "ms": 300, "rank": 0}
static var materials := {}
static var products := {}


static func _static_init() -> void:
	for i in Crystals.TYPES.size():
		crystals[Crystals.item(i)] = i
	for i in Catalog.LIST.size():
		var name: String = Catalog.LIST[i][Catalog.MATERIAL]
		FORAGE.append(name)
		materials[name] = i
		products[Catalog.product(i)] = i


static func capacity(kind: String) -> int:
	return LIMIT.get(kind, 10 if materials.has(kind) or Goods.prices.has(kind) or crystals.has(kind) else (5 if products.has(kind) else 0))


static func use_text(kind: String, learned := {}) -> String:
	if crystals.has(kind):
		return "Fit to your weapon in Bag / Enhance"
	if Goods.prices.has(kind):
		return Goods.hint(kind)
	if materials.has(kind):
		if not learned.has(7+materials[kind]):
			return "Commission material    "+Market.odds(FORAGE.size(),materials[kind]+8)
		return "Craft " + Catalog.product(materials[kind]) + "  •  " + Market.odds(FORAGE.size(),materials[kind]+8)
	if products.has(kind):
		return Catalog.effect(products[kind])+"  •  Commission"
	return USES.get(kind,"Stack limit %d" % capacity(kind))


var pack := []
var vault := []
var equipped := -1


func _init(legacy_kit := false) -> void:
	pack.resize(PACK_SIZE)
	vault.resize(VAULT_SIZE)
	if legacy_kit:
		_legacy_weapons()


# Only pre-grid saves assumed that these two weapons existed.
func _legacy_weapons() -> void:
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


static func forage(source: String) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = source.hash()
	return FORAGE[Market.draw(FORAGE.size(),rng)]


static func rarity(item: Dictionary) -> String:
	var grade: int = item.get("grade",1)
	return QUALITY[grade-1] if grade <= QUALITY.size() else "Eternal +%d" % (grade-QUALITY.size())


static func reach(item: Dictionary) -> float:
	return 1.9 if item.kind == "Fists" else 3.45 + 0.14*mini(7,item.get("grade",1)-1)


static func roll(source: String, danger: int, guaranteed := false) -> Dictionary:
	# A full bag or a reload must never let the same drop reroll.
	var rng := RandomNumberGenerator.new()
	rng.seed = source.hash()
	if not guaranteed and rng.randf() >= 0.25:
		return {}
	var axe := rng.randi_range(0, 1)
	var grade := Market.draw(QUALITY.size(),rng)+1
	var bonus := mini(grade-1,12)
	var element: String = ELEMENTS[rng.randi_range(1,3)] if grade >= 4 else ""
	return {"kind": WEAPONS[axe], "rank": 0, "grade": grade, "element":element,
		"durability": DURABILITY[WEAPONS[axe]],
		"damage": rng.randi_range(14,22) + 9*axe + maxi(0,danger-1)*2 + bonus*4,
		"cost": maxi(5,rng.randi_range(7,12) + 5*axe - bonus/2),
		"ms": rng.randi_range(31,43)*10 + 160*axe - mini(7,bonus)*16}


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


const VALUES := {"Wood":1,"Shells":3,"Fangs":6,"Sunstones":15,
	"Tonic":11,"Bandage":6,"Repair kit":14,"Lamp wick":11}


func quote(index: int, repair: bool) -> int:
	var item: Variant = pack[anchor(pack,index)]
	if not item or item.kind == "Coins":
		return 0
	if item.kind in WEAPONS:
		var max_wear: int = DURABILITY[item.kind]
		if repair:
			return ceili((max_wear-item.durability) / 5.0)
		var grade := mini(QUALITY.size(),int(item.get("grade",1)))
		var base := maxi(1,floori((item.damage*0.5+item.rank*5)*item.durability/max_wear))
		return base + Market.value(QUALITY.size(),grade-1,2)-2
	if repair:
		return 0
	var rank := FORAGE.find(item.kind)
	if rank>=0:
		return Market.material_price(rank,true)
	if crystals.has(item.kind):
		return 6
	if Goods.prices.has(item.kind):
		return Goods.prices[item.kind]
	if products.has(item.kind):
		return Catalog.cost(products[item.kind])+2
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
		if item is Dictionary and item.has("count"):
			result[item.kind] = result.get(item.kind,0)+item.count
	return result


static func _put(slots: Array, kind: String, amount: int) -> bool:
	if capacity(kind)<=0:
		return false
	for item in slots:
		if item is Dictionary and item.kind == kind:
			var moved := mini(amount, maxi(0, capacity(kind) - item.count))
			item.count += moved
			amount -= moved
	while amount > 0:
		var index := slots.find(null)
		if index < 0:
			return false
		var moved := mini(amount, capacity(kind))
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


# Fill the widest shapes first so no single-cell stack fragments a footprint.
# Keep the actual equipped object, including when two rolls have identical stats.
func organize(bank: bool) -> String:
	var slots := vault if bank else pack
	var next := []
	next.resize(slots.size())
	var gear := []
	var stacks := {}
	var legacy := []
	for item in slots:
		if not item is Dictionary:
			continue
		if item.kind in SHAPES:
			gear.append(item)
		elif bank and item.count > capacity(item.kind):
			# Leave migrated oversized stacks intact without creating new ones.
			legacy.append(item)
		else:
			stacks[item.kind] = stacks.get(item.kind,0)+item.count
	gear.sort_custom(func(a,b):
		if shape(a).x != shape(b).x: return shape(a).x > shape(b).x
		if a.kind != b.kind: return a.kind < b.kind
		return a.get("damage",a.get("defense",0)) > b.get("damage",b.get("defense",0)))
	var selected := -1
	for item in gear:
		if not _place(next,-1,item):
			return "No room to rearrange."
		if not bank and equipped >= 0 and is_same(pack[equipped],item):
			selected = next.find_custom(func(entry): return is_same(entry,item))
	for stack in legacy:
		if not _place(next,-1,stack):
			return "No room to rearrange."
	var kinds := stacks.keys()
	kinds.sort()
	for kind in kinds:
		if not _put(next,kind,stacks[kind]):
			return "No room to rearrange."
	if bank:
		vault = next
	else:
		pack = next
		equipped = selected
	return "Vault sorted." if bank else "Bag sorted."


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
		var amount := mini(item.count, capacity(item.kind))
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
	var pack_size := 16 if old else PACK_SIZE
	if not data.get("pack") is Array or data.pack.size() != pack_size \
			or not data.get("vault") is Array or data.vault.size() != (24 if old else VAULT_SIZE) \
			or not _integer(data.get("equipped"), -1, pack_size - 1):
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
			if item.has("sockets") and (item.kind not in WEAPONS or not _integer(item.get("grade",1),1,2147483647) or not Crystals.valid(item)):
				return false
			if capacity(item.kind)>0:
				var cap: int = capacity(item.kind) if carried else 2147483647
				if not _integer(item.get("count"), 1, cap):
					return false
				item.count = int(item.count)
			elif item.kind == "Shield":
				if not _integer(item.get("defense"), 1, 9007199254740991):
					return false
				item.defense = int(item.defense)
			elif item.kind in WEAPONS:
				if not _integer(item.get("grade",1),1,2147483647) or item.get("element","") not in ELEMENTS \
						or not item.get("honed",false) is bool:
					return false
				if item.has("grade"):
					item.grade = int(item.grade)
				if data.version < 4 and not item.has("durability"):
					item.durability = DURABILITY[item.kind]
				if not _integer(item.get("durability"), 1, DURABILITY[item.kind]):
					return false
				item.durability = int(item.durability)
				for key in ["rank", "damage", "cost", "ms"]:
					if not _integer(item.get(key), 0 if key == "rank" else 1, 2 if key == "rank" else (MAX_DAMAGE if key == "damage" else 1000)):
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
	_legacy_weapons()
	for i in 2:
		if not _integer(ranks[i], 0, 2):
			return false
		pack[i].rank = int(ranks[i])
	equipped = int(data.weapon)
	for kind in LIMIT:
		var count: Variant = data.bag.get(kind, 0)
		if not _integer(count, 0, 2147483647):
			return false
		var carried := mini(int(count), pack.count(null) * (99 if kind=="Coins" else capacity(kind)))
		_put(pack, kind, carried)
		if count > carried:
			# Pre-grid saves may have huge totals. Withdraw one capped stack per action.
			vault[vault.find(null)] = {"kind": kind, "count": int(count) - carried}
	return true
