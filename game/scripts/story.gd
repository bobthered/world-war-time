extends RefCounted
## All encounter history belongs to one life. Definitions belong to the shared cache.
var heard := {}
var count := 0
var tier := 1
var clues := []
var prize := 0


# The number of factors of two in n gives the zero-based tier.
static func clue_tier(n: int) -> int:
	assert(n > 0)
	var rank := 1
	while (n & 1) == 0:
		n >>= 1
		rank += 1
	return rank


func speak(id: String, roll: float) -> int:
	if not heard.has(id):
		var rank := 0
		if roll < 0.10:
			count += 1
			rank = clue_tier(count)
			clues.append(rank)
		heard[id] = rank
	return int(heard[id])


func snapshot() -> Dictionary:
	return {"heard": heard, "count": count, "tier": tier, "prize": prize}


func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	if not data.get("heard") is Dictionary or not data.get("count") is float \
			or not data.get("tier") is float or not data.get("prize") is float:
		return false
	if data.count < 0 or data.count != int(data.count) or data.count > data.heard.size() \
			or data.tier < 1 or data.tier != int(data.tier) or data.prize != int(data.prize) \
			or (data.prize != 0 and data.prize != data.tier - 1):
		return false
	var hits := 0
	for value in data.heard.values():
		if not value is float or value != int(value) or value < 0 or value > 63:
			return false
		if value > 0:
			hits += 1
	if hits != data.count:
		return false
	clues.clear()
	heard = data.heard
	count = hits
	tier = int(data.tier)
	prize = int(data.prize)
	for n in count:
		clues.append(clue_tier(n + 1))
	return true


static func blocked(boss: Dictionary, journey, settlement: String) -> bool:
	match boss.requirement:
		"hunt": return journey.bounty(settlement) != 3 if boss.tier == 1 else journey.bag.Fangs < 2
		"fangs": return journey.bag.Fangs < 2
		"sunstone": return journey.bag.Sunstones < 1
		"shells": return journey.bag.Shells < 2
		"riddle": return false
	return true


static func valid(b: Variant, world_id: String, rank: int) -> bool:
	if not b is Dictionary or (b.get("version") != 1 and b.get("version") != 2) or b.get("tier") != rank \
			or b.get("worldId") != world_id or b.get("id") != "%s:warden-v%d:%d" % [world_id,b.version,rank] \
			or not b.get("level") is float or b.level < 1 or b.level != int(b.level) or not b.get("hazardSeconds") is float \
			or b.hazardSeconds < 1 or not b.get("entrance") is Dictionary or b.entrance.get("feature") != "gate":
		return false
	for axis in ["x", "y"]:
		var v: Variant = b.entrance.get(axis)
		if not v is float or absf(v) > 1000000 or v != int(v):
			return false
	for key in ["name", "arena", "lore", "warning", "hint", "color"]:
		if not b.get(key) is String or b[key].length() > 240:
			return false
	if b.color.length() != 6 or not b.color.is_valid_hex_number(false) \
			or b.get("gate") not in ["cave","grove","well","lift","arch","hole"] or b.get("beast") not in ["wolf","beetle"]:
		return false
	if b.get("requirement") == "riddle":
		return b.get("question") is String and b.get("choices") is Array and b.choices.size() == 3 \
			and b.choices.all(func(c): return c is String) and b.get("answer") is float \
			and b.answer == int(b.answer) and b.answer >= 0 and b.answer < 3
	return b.get("requirement") in ["hunt","sunstone","shells","fangs"]
