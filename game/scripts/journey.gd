extends RefCounted
## A local playthrough owns its rewards and world changes. Two alternating
## snapshots allow recovery if a write is interrupted, including on Windows.
const SLOTS := 3
const Cartography := preload("res://scripts/cartography.gd")
const VERSION := 1
const WEAPONS := ["Sword", "Axe"]
const ITEMS := ["Wood", "Herbs", "Shells", "Coins"]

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
var bag := {"Wood": 0, "Herbs": 0, "Shells": 0, "Coins": 0}
var changes := {}
var chart := Cartography.new()
var hour := 9.0
var anchor := Vector2i.ZERO
var offset := Vector2.ZERO
var yaw := PI / 4


func max_health() -> int:
	return 90 + level * 10


func max_stamina() -> int:
	return 95 + level * 5


func power() -> int:
	return (16 if weapon == 0 else 25) + (level - 1) * 3


func defense() -> int:
	return level - 1 + (5 if armored else 0)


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
	for item in ITEMS:
		bag[item] = int(data.bag[item])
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
