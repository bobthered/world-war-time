extends RefCounted
## A local playthrough owns its rewards and world changes. Two alternating
## snapshots allow recovery if a write is interrupted, including on Windows.
const SLOTS := 3
const STARTING_LEVEL := 1
const Cartography := preload("res://scripts/cartography.gd")
const VERSION := 4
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


func max_health() -> int:
	return 90 + level * 10


func max_stamina() -> int:
	return 95 + level * 5 + (40 if style == 3 else 0)


func power() -> int:
	var item := inventory.held()
	var base: int = item.damage + maxi(0, level - 1) * 3 + [0, 7, 18][item.rank]
	return roundi(base * 1.2) if style == 1 else base


func defense() -> int:
	return maxi(0, level - 1) + (5 if armored else 0) + (9 if reinforced else 0) + (8 if style == 2 else 0) + inventory.shield_defense()


func change_style() -> String:
	if level < 2:
		return "Fighting styles unlock at level 2."
	style = style % 3 + 1
	stamina = minf(stamina, max_stamina())
	return STYLES[style] + "   " + BONUSES[style]


func gear() -> String:
	var item := inventory.held()
	return RANKS[item.rank] + " " + item.kind if weapon >= 0 else "Fists"


func pay(cost: Dictionary) -> bool:
	return inventory.exchange(cost)


func bounty(site: String) -> int:
	if changes.has(site + "/paid"):
		return 3
	if changes.has(site + "/fang"):
		return 2
	return 1 if changes.has(site + "/hunt") else 0


func trade(site: String, choice: int) -> String:
	match choice:
		1:
			match bounty(site):
				0:
					changes[site + "/hunt"] = true
					return "Follow the western road. Look near the pond."
				1: return "Hunt the wolf west of this shrine."
				2:
					var result := reward(site + "/paid", {"Coins": 20, "Sunstones": 1}, 30)
					if bounty(site) == 3 and story.tier == 1 and site.ends_with(":0,0"):
						return "Key recovered. Enter the cave northeast of the shrine."
					return result
				3: return "This bounty has been paid."
		2:
			if bag.Coins < 6:
				return "You need 6 coins."
			if not inventory.exchange({"Coins": 6}, {"Herbs": 1}):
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
			if reinforced or not armored:
				return "Already reinforced." if reinforced else "Craft a shell vest first."
			if not pay({"Coins": 20, "Fangs": 2}):
				return "Bring 20 coins and 2 fangs."
			reinforced = true
			return "Vest reinforced. Defense increased by 9."
	return ""


func restart_life() -> void:
	var bank := inventory.vault
	inventory = Inventory.new(false)
	inventory.vault = bank
	story = Story.new()
	level = STARTING_LEVEL
	xp = 0
	style = 0
	armored = false
	reinforced = false
	health = max_health()
	stamina = max_stamina()
	hour = 9.0
	yaw = PI / 4
	changes = {}
	chart = Cartography.new()


func target_xp() -> int:
	return 30 + (level - 1) * 20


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
		parts.append("+" + RANKS[drop.rank] + " " + drop.kind)
	xp += amount
	if amount > 0:
		parts.append("+%d XP" % amount)
	while xp >= target_xp():
		xp -= target_xp()
		level += 1
		health = max_health()
		stamina = max_stamina()
		parts.append("Level %d!" % level)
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
		if not data.changes is Dictionary or not data.get("reinforced", false) is bool:
			continue
		if not Inventory._integer(data.get("style", 0), 0, 3) or not Inventory._integer(data.level, 0, 1000000) \
				or not Inventory._integer(data.health, 1, 10000000):
			continue
		var storage := Inventory.new()
		if not storage.restore(data):
			continue
		# Earlier death saves used level 0. Preserve any HP and stamina deficits.
		if data.level == 0:
			data.level = STARTING_LEVEL
			data.health += 10
			data.stamina += 5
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


func summary(number: int) -> String:
	var data := _read(number)
	if not data.is_empty():
		var carried: Dictionary = data.storage.totals()
		return "Lv %d    •    %d wood    •    %d coins" % [data.level, carried.Wood, carried.Coins]
	if FileAccess.file_exists(_path(number, 0)) or FileAccess.file_exists(_path(number, 1)):
		return "Unreadable save"
	return "New adventure"


func open(directory: String, number: int) -> bool:
	folder = directory
	slot = number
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
	inventory = data.storage
	story = data.history
	reinforced = data.get("reinforced", false)
	style = int(data.get("style", 0))
	changes = data.changes
	chart.restore(data.get("map", {}))
	level = int(data.level)
	xp = int(data.xp)
	health = clampi(int(data.health), 1, max_health())
	stamina = clampf(data.stamina, 0, max_stamina())
	armored = data.armored
	return true


func save() -> bool:
	if folder.is_empty():
		return true
	var data := {
		"version": VERSION, "slot": slot, "revision": revision + 1,
		"story": story.snapshot(),
		"anchor": [anchor.x, anchor.y], "offset": [offset.x, offset.y],
		"yaw": yaw, "hour": hour, "changes": changes,
		"equipped": inventory.equipped, "pack": Inventory.snapshot(inventory.pack),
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
