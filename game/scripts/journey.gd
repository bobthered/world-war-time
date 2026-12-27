extends RefCounted
## A local playthrough owns its rewards and world changes. Two alternating
## snapshots allow recovery if a write is interrupted, including on Windows.
const SLOTS := 3
const Cartography := preload("res://scripts/cartography.gd")
const VERSION := 1
const WEAPONS := ["Sword", "Axe"]
const ITEMS := ["Wood", "Herbs", "Shells", "Coins"]
const RANKS := ["Common", "Tempered", "Sunforged"]
const MATERIALS := ["Fangs", "Sunstones"]
const STYLES := ["Traveler", "Duelist", "Warden", "Scout"]
const BONUSES := ["Balanced", "+20% attack", "+8 defense", "+40 stamina"]

var slot := 1
var revision := 0
var folder := ""
var fault := ""
var level := 1
var xp := 0
var health := 100
var stamina := 100.0
var weapon := 0
var armored := false
var reinforced := false
var style := 0
var ranks := [0, 0]
var bag := {"Wood": 0, "Herbs": 0, "Shells": 0, "Coins": 0, "Fangs": 0, "Sunstones": 0}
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
	var base: int = (16 if weapon == 0 else 25) + (level - 1) * 3 + [0, 7, 18][ranks[weapon]]
	return roundi(base * 1.2) if style == 1 else base


func defense() -> int:
	return level - 1 + (5 if armored else 0) + (9 if reinforced else 0) + (8 if style == 2 else 0)


func change_style() -> String:
	if level < 2:
		return "Fighting styles unlock at level 2."
	style = style % 3 + 1
	stamina = minf(stamina, max_stamina())
	return STYLES[style] + "   " + BONUSES[style]


func gear() -> String:
	return RANKS[ranks[weapon]] + " " + WEAPONS[weapon]


func pay(cost: Dictionary) -> bool:
	for item in cost:
		if bag[item] < cost[item]:
			return false
	for item in cost:
		bag[item] -= cost[item]
	return true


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
				2: return reward(site + "/paid", {"Coins": 20, "Sunstones": 1}, 30)
				3: return "This bounty has been paid."
		2:
			if not pay({"Coins": 6}):
				return "You need 6 coins."
			bag.Herbs += 1
			return "Bought one herb."
		3:
			if ranks[weapon] == 2:
				return "This weapon is already sunforged."
			var cost := {"Coins": 10, "Wood": 3, "Fangs": 1} if ranks[weapon] == 0 else {"Coins": 25, "Sunstones": 1}
			if not pay(cost):
				return "Bring the listed materials to the forge."
			ranks[weapon] += 1
			return gear() + " equipped."
		4:
			if reinforced or not armored:
				return "Already reinforced." if reinforced else "Craft a shell vest first."
			if not pay({"Coins": 20, "Fangs": 2}):
				return "Bring 20 coins and 2 fangs."
			reinforced = true
			return "Vest reinforced. Defense increased by 9."
	return ""


func death_cost() -> String:
	var lost := ceili(bag.Coins * 0.25)
	var lost_xp := ceili(xp * 0.25)
	bag.Coins -= lost
	xp -= lost_xp
	return "Fallen    −%d coins    −%d XP" % [lost, lost_xp]


func target_xp() -> int:
	return 30 + (level - 1) * 20


func reward(id: String, items: Dictionary, amount: int) -> String:
	if changes.has(id):
		return ""
	changes[id] = true
	var parts := PackedStringArray()
	for item in items:
		bag[item] += items[item]
		parts.append("+%d %s" % [items[item], item])
	xp += amount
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
		if not data is Dictionary or data.get("slot") != number or data.get("version") != VERSION:
			continue
		if not data.has_all(["revision", "anchor", "offset", "yaw", "hour", "bag", "changes",
				"weapon", "armored", "level", "xp", "health", "stamina"]):
			continue
		if not data.bag is Dictionary or not data.bag.has_all(ITEMS) or not data.changes is Dictionary:
			continue
		var tiers: Variant = data.get("ranks", [0, 0])
		if not tiers is Array or tiers.size() != 2 or not data.get("reinforced", false) is bool:
			continue
		var choice: Variant = data.get("style", 0.0)
		if not choice is float or choice < 0 or choice > 3 or choice != floorf(choice):
			continue
		var sane := true
		for tier in tiers:
			if tier != 0 and tier != 1 and tier != 2:
				sane = false
		for item in ITEMS + MATERIALS:
			var count: Variant = data.bag.get(item, 0.0)
			if not count is float or count < 0 or count != floorf(count):
				sane = false
		if not sane:
			continue
		if (data.weapon != 0 and data.weapon != 1) or data.health < 1 or data.level < 1:
			continue
		if not Cartography.valid(data.get("map", {})):
			continue
		if data.revision > latest.get("revision", 0):
			latest = data
	return latest


func summary(number: int) -> String:
	var data := _read(number)
	if not data.is_empty():
		return "Level %d    •    %d wood    •    %d coins" % [data.level, data.bag.Wood, data.bag.Coins]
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
	for item in ITEMS + MATERIALS:
		bag[item] = int(data.bag.get(item, 0))
	if data.has("ranks"):
		ranks = [int(data.ranks[0]), int(data.ranks[1])]
	reinforced = data.get("reinforced", false)
	style = int(data.get("style", 0))
	changes = data.changes
	chart.restore(data.get("map", {}))
	level = int(data.level)
	xp = int(data.xp)
	health = clampi(int(data.health), 1, max_health())
	stamina = clampf(data.stamina, 0, max_stamina())
	weapon = int(data.weapon)
	armored = data.armored
	return true


func save() -> bool:
	if folder.is_empty():
		return true
	var data := {
		"version": VERSION, "slot": slot, "revision": revision + 1,
		"anchor": [anchor.x, anchor.y], "offset": [offset.x, offset.y],
		"yaw": yaw, "hour": hour, "bag": bag, "changes": changes,
		"weapon": weapon, "armored": armored, "level": level, "xp": xp,
		"ranks": ranks, "reinforced": reinforced, "style": style,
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
