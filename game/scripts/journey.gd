extends RefCounted
## A local playthrough owns its rewards and world changes. Two alternating
## snapshots allow recovery if a write is interrupted, including on Windows.
const Requests := preload("res://scripts/requests.gd")
const SLOTS := 3
const STARTING_LEVEL := 1
const Waypoints := preload("res://scripts/waypoints.gd")
const Cartography := preload("res://scripts/cartography.gd")
const VERSION := 12
const Echoes := preload("res://scripts/echoes.gd")
var echoes := Echoes.new()
const Patterns := preload("res://scripts/patterns.gd")
var book := Patterns.new()
const Progression := preload("res://scripts/progression.gd")
const MAX_LEVEL := Progression.MAX_LEVEL
var old_chart := false
var replacing := false
const Training := preload("res://scripts/training.gd")
var training := Training.new()
# Keep this for the whole test, even when a death replaces the training tree.
var cheats := preload("res://scripts/cheats.gd").new()
const Inventory := preload("res://scripts/inventory.gd")
const Story := preload("res://scripts/story.gd")
const RANKS := ["Common", "Tempered", "Sunforged"]
const STYLES := ["Traveler", "Duelist", "Warden", "Scout"]
const BONUSES := ["Balanced", "+20% attack", "+8 defense", "+40 stamina"]

var slot := 1
var revision := 0
var folder := ""
var fault := ""
var level := STARTING_LEVEL
var xp := 0
var health := 100
var stamina := 100.0
var inventory := Inventory.new()
var story := Story.new()
var weapon: int:
	get: return Inventory.WEAPONS.find(inventory.held().kind)
var bag: Dictionary:
	get: return inventory.totals()
var armored := false
var reinforced := false
var style := 0
var changes := {}
var chart := Cartography.new()
var hour := 9.0
var anchor := Vector2i.ZERO
var offset := Vector2.ZERO
var yaw := PI / 4


func buy_echo(i: int) -> bool:
	if i<0 or i>=echoes.ranks.size() or echoes.balance<=echoes.ranks[i]:
		return false
	var hp := max_health()
	var energy := max_stamina()
	echoes.ranks[i] += 1
	echoes.balance -= echoes.ranks[i]
	health += max_health()-hp
	stamina += max_stamina()-energy
	return true


func second_wind(roll: float) -> bool:
	if health>0 or echoes.rescued or roll>=echoes.rescue_chance():
		return false
	echoes.rescued = true
	health = ceili(max_health()*.25)
	return true


func max_health() -> int:
	return roundi((100 + training.bonus(2) + book.totals[2])*(1.+echoes.boost(Echoes.HP)))


func max_stamina() -> int:
	return roundi((100 + training.bonus(3) + book.totals[3] + (40 if style == 3 else 0))*(1.+echoes.boost(Echoes.ENERGY)))


func power() -> int:
	var item := inventory.held()
	var base := Inventory.Crystals.attack(training.bonus(0) + book.totals[0] + item.damage + [0, 7, 18][item.rank],item)
	var adjusted := roundi(base*1.2) if style==1 else base
	return (adjusted*(100+5*int(echoes.ranks[Echoes.ATTACK]))+99)/100


# The shell vest predates the other slots. Preserve its save flags and shop upgrade.
const ARMOR := [
	["Head","Hunter's hat",{"Wolf pelt":1,"Flax":2},3],
	["Chest","Shell vest",{"Wood":3,"Shells":2},5],
	["Hands","Claw gloves",{"Mantis blade":2,"Flax":2},2],
	["Legs","Horn leggings",{"Beetle horn":2,"Resin":1},4],
	["Feet","Trail shoes",{"Wolf pelt":1,"Iron":1},2]
]


func wearing(slot_index: int) -> bool:
	return armored if slot_index==1 else changes.has("armor/"+ARMOR[slot_index][0])


func discover(id: int, announce := true) -> void:
	if not Patterns.valid_id(id) or book.learned.has(id):
		return
	book.learned[id] = true
	if not announce:
		return
	if id>=Patterns.FIRST:
		book.notices.append("Armor pattern    "+Patterns.title(id))
	elif id>=Patterns.CRYSTAL:
		book.notices.append("Enhance    "+Inventory.Crystals.item(id-Patterns.CRYSTAL))
	elif id in Patterns.BASIC:
		book.notices.append("Armor pattern    "+ARMOR[Patterns.slot_of(id)][1])
	else:
		book.notices.append("Recipe    "+RECIPES[id][0])


static func plan_name(id: int) -> String:
	if id>=Patterns.FIRST:
		return Patterns.title(id)
	if id>=Patterns.CRYSTAL:
		return Inventory.Crystals.item(id-Patterns.CRYSTAL)
	if id in Patterns.BASIC:
		return ARMOR[Patterns.slot_of(id)][1]
	return RECIPES[id][0]


static func plan_price(id: int) -> int:
	if not Patterns.valid_id(id):
		return 0
	# The same rarity bands that govern materials and armor govern tuition.
	if id>=7 and id<RECIPES.size():
		return Inventory.Market.value(Inventory.FORAGE.size(),id+1,2)
	if id>=Patterns.FIRST:
		return Inventory.Market.value(8,id%8,4)
	for grade in Patterns.WORKSHOP.size():
		if id in Patterns.WORKSHOP[grade]:
			return Inventory.Market.value(8,grade,3)
	return 0


func buy_plan(id: int) -> String:
	var coins := plan_price(id)
	if coins<=0:
		return "Choose a recipe."
	if book.learned.has(id):
		return "Already learned."
	if not pay({"Coins":coins}):
		return "You need %d coins." % coins
	discover(id,false)
	return "Learned "+plan_name(id)+"."


func equipped_name(index: int) -> String:
	if book.fitted.has(str(index)):
		return Patterns.title(book.fitted[str(index)][0])
	if index==1 and reinforced:
		return "Reinforced vest"
	return ARMOR[index][1] if wearing(index) else "Empty"


func equipped_stats(index: int) -> Array:
	if book.fitted.has(str(index)):
		var roll: Array = book.fitted[str(index)]
		return Patterns.stats(roll[0],roll[1])
	return [0,ARMOR[index][3]+(9 if index==1 and reinforced else 0) if wearing(index) else 0,0,0,0]


# A worn piece is represented once by the existing fit records. Materialize
# the same pattern, quality and reinforcement when it goes into a grid.
func equipment(slot: int) -> Dictionary:
	if slot==0:
		return inventory.weapon
	if slot==1:
		return inventory.shield
	var index := slot-2
	if not wearing(index):
		return {}
	var roll: Array = book.fitted.get(str(index),[Patterns.BASIC[index],0])
	return {"kind":ARMOR[index][0],"pattern":roll[0],"quality":roll[1],"reinforced":index==1 and reinforced}


static func item_name(item: Dictionary) -> String:
	if not item.has("pattern"):
		return item.kind
	return "Reinforced vest" if item.get("reinforced") else plan_name(item.pattern)


static func item_stats(item: Dictionary) -> Array:
	if item.pattern>=Patterns.FIRST:
		return Patterns.stats(item.pattern,item.quality)
	return [0,ARMOR[Patterns.slot_of(item.pattern)][3]+(9 if item.get("reinforced") else 0),0,0,0]


func _fit(index: int, piece: Dictionary) -> void:
	var hp := max_health()
	var energy := max_stamina()
	if index==1:
		armored = not piece.is_empty()
		reinforced = piece.get("reinforced",false)
	else:
		var key: String = "armor/"+ARMOR[index][0]
		if piece:
			changes[key] = true
		else:
			changes.erase(key)
	if piece and piece.pattern>=Patterns.FIRST:
		book.fitted[str(index)] = [piece.pattern,piece.quality]
	else:
		book.fitted.erase(str(index))
	book.recount()
	# Keep the current fraction, without letting a swap refill spent points.
	health = maxi(1,floori(float(health)*max_health()/hp))
	stamina = clampf(stamina*max_stamina()/energy,0,max_stamina())


func equip_cell(index: int) -> String:
	index = Inventory.anchor(inventory.pack,index)
	var item: Variant = inventory.pack[index]
	if not item or item.kind not in Inventory.SHAPES:
		return "Choose equipment."
	var slot := Inventory.ARMOR_SLOTS.find(item.kind)
	if slot<0:
		if not inventory.equip_hand(index):
			return "Make room in the bag for your current gear."
	else:
		if not inventory.swap_from_pack(index,equipment(slot+2)):
			return "Make room in the bag for your current armor."
		_fit(slot,item)
	return item_name(item)+" equipped."


func take_off(slot: int, bank := false) -> String:
	var item := equipment(slot)
	if not item:
		return "Slot empty."
	var placed := false
	if slot<2:
		placed = inventory.stow_hand(slot,bank)
	else:
		placed = Inventory._place(inventory.vault if bank else inventory.pack,-1,item)
		if placed:
			_fit(slot-2,{})
	if not placed:
		return ("Vault" if bank else "Bag")+" full. Need adjacent cells."
	return ("Stored " if bank else "Packed ")+item_name(item)+"."


func tailor(slot_index: int, id := -1, replace := false) -> String:
	if slot_index < 0 or slot_index >= ARMOR.size():
		return "Choose an armor slot."
	if id == -1:
		id = Patterns.BASIC[slot_index]
	if not book.learned.has(id) or Patterns.slot_of(id)!=slot_index:
		return "Buy a pattern at the shop."
	if wearing(slot_index) and not replace:
		return "Already equipped."
	var cost: Dictionary = Patterns.cost(id) if id>=Patterns.FIRST else ARMOR[slot_index][2]
	# Commit ingredient payment and storage of the previous piece atomically.
	var old := equipment(slot_index+2)
	if not inventory.exchange(cost,{},old):
		if old and cost.keys().all(func(kind): return bag.get(kind,0)>=cost[kind]):
			return "Free space for your current armor first."
		return "Gather the missing materials first."
	var quality := Inventory.Market.draw(8,RandomNumberGenerator.new()) if id>=Patterns.FIRST else 0
	_fit(slot_index,{"pattern":id,"quality":quality})
	Requests.record(self,["armor"])
	return equipped_name(slot_index)+" equipped."


func armor_defense() -> int:
	var total: int = book.totals[1]+(9 if reinforced else 0)
	for i in ARMOR.size():
		if wearing(i) and not book.fitted.has(str(i)):
			total += ARMOR[i][3]
	return total


func pace() -> float:
	return 1.0+book.totals[4]/100.0


func defense() -> int:
	return training.bonus(1) + armor_defense() + (8 if style == 2 else 0) + inventory.shield_defense()


func learn(row: int, col: int, amount := 1) -> String:
	var old_hp := max_health()
	var old_energy := max_stamina()
	var message := training.spend(level,row,col,amount)
	health += max_health()-old_hp
	stamina += max_stamina()-old_energy
	return message


func restore_stamina(amount: float) -> void:
	stamina = minf(max_stamina(),stamina+amount)


func heal(points: int) -> void:
	if health*10 < max_health()*3:
		points += roundi(points*training.effect(Training.TRIAGE)/100.0)
	health = mini(max_health(),health+points)


func berry_energy() -> int:
	return training.effect(Training.FRUIT,55) + roundi(max_stamina()*training.effect(Training.REFRESH)/100.0)


func consume(kind: String) -> String:
	var weapon_item := inventory.held()
	if bag.get(kind,0) < 1:
		return "No " + kind.to_lower() + " in bag."
	if kind in Inventory.Goods.SALVAGE:
		var part: String = Inventory.Goods.SALVAGE[kind]
		if not inventory.exchange({kind:1},{part:1}):
			return "Free a bag slot to salvage this trophy."
		Requests.record(self,["salvage"])
		return "Salvaged 1 fang." if part=="Fangs" else "Salvaged 1 shell."
	var fish := Inventory.Goods.FISH.find(kind)
	if fish >= 0:
		if health >= max_health() and stamina >= max_stamina():
			return "Full health and stamina."
		var food := Inventory.Goods.meal(fish)
		heal(food.x)
		restore_stamina(food.y)
		pay({kind:1})
		return "Ate " + kind.to_lower() + "."
	match kind:
		"Berries","Tonic":
			if stamina >= max_stamina():
				return "Full stamina."
			restore_stamina(berry_energy() if kind == "Berries" else max_stamina())
			if kind == "Tonic":
				heal(roundi(max_health()*training.effect(Training.BREW)/100.0))
		"Herbs","Bandage":
			if health >= max_health():
				return "Full health."
			if kind == "Bandage":
				heal(training.effect(Training.DRESSING,80)+roundi(max_health()*training.effect(Training.MEDIC)/100.0))
			else:
				heal(training.effect(Training.AID,35)+roundi(max_health()*training.effect(Training.HERBALIST)/100.0))
				restore_stamina(training.effect(Training.REMEDY))
		"Repair kit":
			if weapon < 0 or weapon_item.durability >= Inventory.DURABILITY[weapon_item.kind]:
				return "Equip a worn weapon first."
			weapon_item.durability = mini(Inventory.DURABILITY[weapon_item.kind],weapon_item.durability+40)
		_:
			if not Inventory.products.has(kind):
				return Inventory.use_text(kind)
			var i: int = Inventory.products[kind]
			var amount := Inventory.Catalog.potency(i)
			match Inventory.Catalog.LIST[i][Inventory.Catalog.USE]:
				"heal":
					if health>=max_health(): return "Full health."
					heal(amount)
				"energy":
					if stamina>=max_stamina(): return "Full stamina."
					restore_stamina(amount)
				"fix":
					if weapon<0 or weapon_item.durability>=Inventory.DURABILITY[weapon_item.kind]:
						return "Equip a worn weapon first."
					weapon_item.durability = mini(Inventory.DURABILITY[weapon_item.kind],weapon_item.durability+amount)
				_: return "Deliver this order or sell it at a shop."
	pay({kind:1})
	if kind in ["Herbs","Bandage","Repair kit"]:
		Requests.record(self,["repair" if kind=="Repair kit" else "heal"])
	return "Used " + kind.to_lower() + "."


static var RECIPES := [
	["Shell vest", ARMOR[1][2], "Equip armor for +5 defense."],
	["Bandage", {"Herbs":1,"Flax":1}, "Use from your bag to heal 80 HP."],
	["Tonic", {"Berries":2,"Salt":1}, "Use from your bag to refill stamina."],
	["Repair kit", {"Iron":1,"Flax":1,"Resin":1}, "Restore 40 durability on the equipped weapon."],
	["Hone edge", {"Iron":2,"Quartz":1}, "Add 6 damage to this weapon once."],
	["Awaken", {"Moonstone":1,"Quartz":1}, "Give a plain weapon an elemental effect."],
	["Lamp wick", {"Flax":2,"Resin":1}, "Deliver to the lamplighter in town."]
] + Inventory.Catalog.recipes()


func order(index: int) -> String:
	if index<0 or index>=Inventory.FORAGE.size():
		return "Choose a material."
	var name: String = Inventory.FORAGE[index]
	if not inventory.exchange({"Coins":price(index)},{name:1}):
		return "Check your coins and bag space."
	return "Bought " + name + "."


static func price(index: int) -> int:
	return Inventory.Market.material_price(index)


# Trade directly for finished goods. Cheap substitutes cannot be resold
# as full-value raw materials. The normal recipe still uses found resources.
func barter(index: int) -> String:
	if index<8 or index>=Inventory.FORAGE.size():
		return "Choose a commission material."
	var goods := Inventory.Catalog.product(index-8)
	if not inventory.exchange(Inventory.Catalog.barter(index-8),{goods:1}):
		return "Check trade supplies and bag space."
	return "Traded for " + goods + "."


func craft(index: int) -> String:
	if index < 0 or index >= RECIPES.size():
		return "Choose a recipe."
	if not book.learned.has(index):
		return "Buy the recipe at the shop."
	if index == 0 and book.fitted.has("1"):
		return "Open Armor to replace your current coat."
	if index == 0 and armored:
		return "Vest equipped. Reinforce it at a shop."
	if index in [4,5]:
		if weapon < 0:
			return "Equip a weapon first."
		if index == 4 and inventory.held().get("honed",false):
			return "This weapon is already honed."
		if index == 5 and inventory.held().get("element",""):
			return "This weapon already has an element."
	var name: String = RECIPES[index][0]
	var output := {name:1} if index>=7 or index in [1,2,3,6] else {}
	if name == "Bandage":
		output[name] = training.effect(Training.STITCH,1)
	if not inventory.exchange(RECIPES[index][1],output):
		return "Check the ingredients and free bag space."
	match index:
		0:
			armored = true
			Requests.record(self,["armor"])
		1: Requests.record(self,["craft"])
		4:
			inventory.held().damage += 6
			inventory.held().honed = true
		5:
			inventory.held().element = Inventory.ELEMENTS[1+posmod(inventory.held().ms,3)]
			return "Awakened " + inventory.held().element + "."
	return name + " complete."


func change_style() -> String:
	if level < 2:
		return "Fighting styles unlock at level 2."
	style = style % 3 + 1
	stamina = minf(stamina, max_stamina())
	return STYLES[style] + "   " + BONUSES[style]


func gear() -> String:
	var item := inventory.held()
	if weapon < 0:
		return "Fists"
	return (RANKS[item.rank] if item.rank else Inventory.rarity(item)) + " " + item.kind


func has_pole() -> bool:
	return story.tier >= 2 and changes.has("fishing/pole")


func pay(cost: Dictionary) -> bool:
	return inventory.exchange(cost)


func bounty(site: String) -> int:
	if changes.has(site + "/paid"):
		return 3
	if changes.has(site + "/fang"):
		return 2
	return 1 if changes.has(site + "/hunt") else 0


func barters(site: String) -> bool:
	return not site.ends_with(":0,0") and (not changes.has(site+"/hunt") or bounty(site)==3)


func bounty_xp(site: String, danger := 1) -> int:
	return Progression.quest(int(changes.get(site + "/hunt_danger",danger)))


func wolf_bounty(site: String, danger: int) -> String:
	if barters(site):
		return ""
	match bounty(site):
		0:
			changes[site + "/hunt"] = true
			changes[site + "/hunt_danger"] = danger
			return "Follow the west road into the woods."
		1: return "Hunt the wolf in the woods 132 m west of the shrine."
		2:
			var result := reward(site + "/paid", {"Coins": 20, "Sunstones": 1}, bounty_xp(site,danger))
			if bounty(site) == 3 and story.tier == 1 and site.ends_with(":0,0"):
				return "Key recovered. Enter the cave northeast of the shrine. " + result
			return result
		3: return "This bounty has been paid."
	return ""


func trade(site: String, choice: int) -> String:
	match choice:
		1:
			if not barters(site):
				return ""
			if inventory.exchange({"Fangs":2,"Shells":1},{"Sunstones":1}):
				return "Traded for a sunstone."
			return "Bring two fangs and one shell. Leave room in your bag."
		2:
			if bag.Coins < price(0):
				return "You need 6 coins."
			if not inventory.exchange({"Coins":price(0)}, {"Herbs":1}):
				return "Bag full. Store something at the bank."
			return "Bought one herb."
		3:
			if weapon < 0:
				return "Equip a weapon first."
			if inventory.held().rank == 2:
				return "This weapon is already sunforged."
			var cost := {"Coins": 10, "Wood": 3, "Fangs": 1} if inventory.held().rank == 0 else {"Coins": 25, "Sunstones": 1}
			if not pay(cost):
				return "Bring the listed materials to the forge."
			inventory.held().rank += 1
			return gear() + " equipped."
		4:
			if book.fitted.has("1"):
				return "Only a shell vest can be reinforced."
			if reinforced or not armored:
				return "Already reinforced." if reinforced else "Craft a shell vest first."
			if not pay({"Coins": 20, "Fangs": 2}):
				return "Bring 20 coins and 2 fangs."
			reinforced = true
			return "Vest reinforced. Defense increased by 9."
		9:
			var shield := {"kind":"Shield","defense":4+2*maxi(1,story.tier-1)}
			if not inventory.shield and pay({"Warden seal":1}):
				inventory.shield = shield
				return "Shield equipped."
			if inventory.exchange({"Warden seal":1},{},shield):
				return "Shield received."
			return "Bring a Warden seal and free a 2x2 space."
	return ""


func restart_life() -> void:
	echoes.earned_xp = 0
	echoes.remainder = 0
	echoes.rescued = false
	var bank := inventory.vault
	inventory = Inventory.new(false)
	inventory.vault = bank
	story = Story.new()
	training = Training.new()
	level = STARTING_LEVEL
	xp = 0
	style = 0
	armored = false
	reinforced = false
	book.fitted.clear()
	book.notices.clear()
	book.recount()
	health = max_health()
	stamina = max_stamina()
	hour = 9.0
	yaw = PI / 4
	changes = {}
	chart = Cartography.new()


func target_xp() -> int:
	return Progression.cost(level)


# Pickups and deferred loot can never grant XP.
func collect(id: String, items: Dictionary, drop := {}) -> String:
	return reward(id,items,0,drop)


func reward(id: String, items: Dictionary, amount: int, drop := {}) -> String:
	if changes.has(id):
		return ""
	if not inventory.exchange({}, items, drop):
		return "Bag full. Store items at a bank."
	changes[id] = true
	return experience(items, amount, drop)


func experience(items: Dictionary, amount: int, drop := {}) -> String:
	var parts := PackedStringArray()
	for item in items:
		parts.append("+%d %s" % [items[item], item])
	if not drop.is_empty():
		parts.append("+" + Inventory.rarity(drop) + " " + drop.kind)
	if amount <= 0:
		return "   ".join(parts)
	amount = echoes.experience(amount)
	xp += amount
	parts.append("+%d XP" % amount)
	# Binary search keeps large rewards bounded and the calculation exact.
	if xp >= target_xp():
		var low := 0
		var high := MAX_LEVEL-level
		while low < high:
			var n := (low+high+1)/2
			if Progression.cost(level,n) <= xp:
				low = n
			else:
				high = n-1
		xp -= Progression.cost(level,low)
		level += low
		if level == MAX_LEVEL:
			xp = mini(xp,target_xp()-1)
		if low:
			parts.append("Lv %d • +%d stat, +%d skill" % [level,low,low])
	return "   ".join(parts)


func _path(number: int, index: int) -> String:
	return folder.path_join("slot-%d-%d.json" % [number, index])


func _read(number: int) -> Dictionary:
	var latest := {}
	for i in 2:
		var file := _path(number, i)
		if not FileAccess.file_exists(file):
			continue
		var text := FileAccess.get_file_as_string(file)
		var payload := text.substr(65)
		if text.length() < 66 or payload.sha256_text() != text.left(64):
			continue
		var data: Variant = JSON.parse_string(payload)
		if not data is Dictionary or data.get("slot") != number or not Inventory._integer(data.get("version"), 1, VERSION):
			continue
		if not data.has_all(["revision", "anchor", "offset", "yaw", "hour", "changes",
				"armored", "level", "xp", "health", "stamina"]):
			continue
		if not Inventory._integer(data.revision,1,9007199254740991):
			continue
		if not data.changes is Dictionary or not data.armored is bool or not data.get("reinforced", false) is bool:
			continue
		if data.changes.keys().any(func(key: String): return key.get_file().begins_with("request-") and not Requests.valid(data.changes[key])):
			continue
		if not Waypoints.valid(data.changes.get(Waypoints.KEY,{})):
			continue
		if not Inventory._integer(data.get("style", 0), 0, 3) or not Inventory._integer(data.level, 0, MAX_LEVEL) \
				or not Inventory._integer(data.health, 1, Echoes.LIMIT) or not Inventory._integer(data.xp,0,9007199254740991):
			continue
		var ledger := Echoes.new()
		if data.version>=11 and not ledger.restore(data.get("echoes")):
			continue
		data.ledger = ledger
		var storage := Inventory.new()
		if not storage.restore(data):
			continue
		# Earlier death saves used level 0. Preserve any HP and stamina deficits.
		if data.level == 0:
			data.level = STARTING_LEVEL
			if data.version < 7:
				data.health += 10
				data.stamina += 5
		var patterns := Patterns.new()
		if data.version >= 9:
			if not patterns.restore(data.get("patterns")):
				continue
			var valid: bool = data.armored or not data.get("reinforced",false)
			for item in storage.pack+storage.vault:
				if item is Dictionary and item.kind in Inventory.ARMOR_SLOTS:
					var id: int = item.pattern
					if Patterns.slot_of(id)!=Inventory.ARMOR_SLOTS.find(item.kind) or (id<Patterns.FIRST and item.quality!=0) or (id!=0 and item.get("reinforced",false)) or not patterns.learned.has(id):
						valid = false
						break
			for key in patterns.fitted:
				if key=="1":
					valid = valid and data.armored and not data.get("reinforced",false)
				else:
					valid = valid and data.changes.has("armor/"+ARMOR[int(key)][0])
			if not valid:
				continue
		data.patterns = patterns
		var progress := Training.new()
		if data.version >= 5 and not progress.restore(data.get("training"),int(data.level),data.version < 7):
			continue
		data.training = progress
		data.storage = storage
		var history := Story.new()
		if not history.restore(data.get("story", {})):
			continue
		data.history = history
		if not Cartography.valid(data.get("map", {})):
			continue
		if data.revision > latest.get("revision", 0):
			latest = data
	return latest


# Delete the older copy first. A failed removal must never silently roll a
# readable slot back to an earlier state.
func delete_slot(number: int) -> bool:
	if folder.is_empty() or number < 1 or number > SLOTS:
		return false
	var active := folder.path_join("active")
	if FileAccess.file_exists(active) and FileAccess.get_file_as_string(active).to_int() == number:
		if DirAccess.remove_absolute(active) != OK:
			return false
	var newest := int(_read(number).get("revision",0)) % 2
	for index in [1-newest,newest]:
		var path := _path(number,index)
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			return false
	return true


func summary(number: int) -> String:
	var data := _read(number)
	if not data.is_empty():
		var carried: Dictionary = data.storage.totals()
		return "Lv %d    •    %d wood    •    %d coins" % [data.level, carried.Wood, carried.Coins]
	if FileAccess.file_exists(_path(number, 0)) or FileAccess.file_exists(_path(number, 1)):
		return "Unreadable save"
	return "New adventure"


func open(directory: String, number: int, overwrite := false) -> bool:
	folder = directory
	slot = number
	if slot < 1 or slot > SLOTS:
		fault = "Invalid save slot."
		return false
	if overwrite:
		# Start at the usual spawn. Leave the old save intact until the new
		# game has loaded enough terrain to save a valid starting position.
		replacing = true
		return true
	if folder.is_empty():
		return true
	var data := _read(slot)
	if data.is_empty():
		if FileAccess.file_exists(_path(slot, 0)) or FileAccess.file_exists(_path(slot, 1)):
			fault = "Save unavailable. Choose another slot."
			return false
		return true
	revision = int(data.revision)
	anchor = Vector2i(int(data.anchor[0]), int(data.anchor[1]))
	offset = Vector2(data.offset[0], data.offset[1])
	yaw = data.yaw
	hour = data.hour
	echoes = data.ledger
	if data.version==11:
		echoes.credit_legacy_rewards()
	inventory = data.storage
	training = data.training
	story = data.history
	reinforced = data.get("reinforced", false)
	style = int(data.get("style", 0))
	changes = data.changes
	book = data.patterns
	if data.version < 9:
		# Honor patterns already fitted or promised by an accepted commission.
		armored = data.armored
		for i in ARMOR.size():
			if wearing(i):
				discover(Patterns.BASIC[i],false)
		for key: String in changes:
			if key.ends_with("/errand-2") and not changes.has(key+"/index"):
				discover(6,false)
			if key.ends_with("/index") and changes.has(key.trim_suffix("/index")) and Inventory._integer(changes[key],0,Inventory.Catalog.LIST.size()-1):
				discover(7+int(changes[key]),false)
	old_chart = data.version < 8
	chart.restore(data.get("map", {}))
	level = int(data.level)
	xp = int(data.xp)
	health = clampi(int(data.health), 1, max_health())
	stamina = clampf(data.stamina, 0, max_stamina())
	armored = data.armored
	return true


func save() -> bool:
	# Death and fast travel also save directly. Keep their changes in memory.
	if cheats.active() or folder.is_empty():
		return true
	if replacing:
		# Keep the last good copy until we verify a newer one, then retire it
		# too so a recovery cannot resurrect the previous adventure.
		revision = int(_read(slot).get("revision",0))
		if not _write_snapshot():
			return false
		replacing = false
	return _write_snapshot()


func _write_snapshot() -> bool:
	var data := {
		"version": VERSION, "slot": slot, "revision": revision + 1,
		"patterns": {"known":book.learned.keys(),"gear":book.fitted},
		"story": story.snapshot(), "echoes": echoes.snapshot(),
		"training": training.snapshot(),
		"anchor": [anchor.x, anchor.y], "offset": [offset.x, offset.y],
		"yaw": yaw, "hour": hour, "changes": changes,
		"equipped": -1, "weapon":inventory.weapon, "shield":inventory.shield,
		"pack": Inventory.snapshot(inventory.pack),
		"vault": Inventory.snapshot(inventory.vault),
		"armored": armored, "level": level, "xp": xp,
		"reinforced": reinforced, "style": style,
		"health": health, "stamina": stamina, "map": chart.snapshot()
	}
	var payload := JSON.stringify(data, "", true, true)
	var text := payload.sha256_text() + "\n" + payload
	var path := _path(slot, (revision + 1) % 2)
	fault = "Save failed. Check local storage."
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	if FileAccess.get_file_as_string(path) != text:
		return false
	revision += 1
	fault = ""
	return true
