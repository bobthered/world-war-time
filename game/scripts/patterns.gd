extends RefCounted
## Stable recipe numbers. Field recipes retain their old indices. Only the
## recipe number and rolled quality are saved, never player-supplied stat totals.
const Inventory := preload("res://scripts/inventory.gd")
const BASIC := [300,0,302,303,304]
const CRYSTAL := 310
const FIRST := 400
const PER_SLOT := 64
const END := FIRST+5*PER_SLOT
const SLOT := ["Hood","Coat","Wraps","Leggings","Boots"]
const FABRIC := ["Reed","Fang","Carapace","Raptor","Ram","Prowler","Drake","Glacier"]
const DYES := ["60b677","df694b","598ae2","a774ef","e6b676","c45e91","2ac0a7","87d9eb"]
const CORE := ["Wood","Fangs","Shells","Hawk feather","Ram fleece","Wolf pelt","Beetle horn","Rime carapace"]
const TRIM := ["Woven","Waxed","Studded","Saltbound","Faceted","Sunlit","Moonlit","Starlit"]
const LINING := ["Flax","Resin","Iron","Salt","Quartz","Sunstones","Moonstone","Moonstone"]
const STATS := ["ATK","DEF","HP","SP","Speed"]
const COUNT := [1,1,2,2,3,3,4,5]
const SCALE := [1,2,3,5,7,10,14,20]
const WORKSHOP := [[1,2,0,300,302,303,304],[3,6],[4,310],[5],[313],[311],[312],[314]]
var learned := {}
var fitted := {}
var totals := [0,0,0,0,0]
var notices: Array[String] = []


static func slot_of(id: int) -> int:
	return (id-FIRST)/PER_SLOT if id>=FIRST and id<END else BASIC.find(id)


static func valid_id(id: int) -> bool:
	return (id>=0 and id<7+Inventory.Catalog.LIST.size()) or slot_of(id)>=0 or (id>=CRYSTAL and id<CRYSTAL+5)


static func title(id: int) -> String:
	return "%s %s %s" % [TRIM[id%8],FABRIC[(id-FIRST)/8%8],SLOT[slot_of(id)]]


static func dye(id: int) -> Vector3:
	var rgb := Color(DYES[(id-FIRST)/8%8]).lightened((id%8)*0.029)
	return Vector3(rgb.r,rgb.g,rgb.b)


static func cost(id: int) -> Dictionary:
	var grade := id%8
	var slot := slot_of(id)
	var needs := {CORE[(id-FIRST)/8%8]:1+int(grade>=4), LINING[grade]:slot+1}
	if grade==7:
		needs["Sunstones"] = 2
	return needs


static func stats(id: int, quality: int) -> Array:
	var grade := id%8
	var family := (id-FIRST)/8%8
	var result := [0,0,0,0,0]
	# A pattern controls coverage. The independent workmanship roll scales
	# every covered stat from its guaranteed minimum to twice that value.
	var scale: int = SCALE[grade] + roundi(SCALE[grade]*quality/7.0)
	for i in COUNT[grade]:
		var stat: int = (family+slot_of(id)+i*(1+family/5))%5
		# Higher tiers retain their material specialty even with all five
		# bonuses. A second favored stat distinguishes the last three sets.
		var boost: bool = (i==0 or (i==1 and family>=5)) and grade>=2
		var strength := scale
		if boost:
			strength += roundi(int(SCALE[grade]/3)*(1.0+quality/7.0))
		result[stat] = strength*[1,1,4,3,1][stat]
	return result


static func describe(values: Array) -> String:
	var parts := PackedStringArray()
	for i in values.size():
		if values[i]:
			parts.append("+%d%s %s" % [values[i],"%" if i==4 else "",STATS[i]])
	return "   ".join(parts)


func equip(id: int, rng: RandomNumberGenerator) -> void:
	fitted[str(slot_of(id))] = [id,Inventory.Market.draw(8,rng)]
	recount()


func recount() -> void:
	totals.fill(0)
	for roll: Array in fitted.values():
		var bonuses := stats(roll[0],roll[1])
		for i in totals.size():
			totals[i] += bonuses[i]


func choices(slot: int) -> Array:
	var result := []
	if learned.has(BASIC[slot]):
		result.append(BASIC[slot])
	for i in PER_SLOT:
		var id := FIRST+PER_SLOT*slot+i
		if learned.has(id):
			result.append(id)
	return result


func fields() -> Array:
	var result := []
	for id in learned:
		if id<7+Inventory.Catalog.LIST.size():
			result.append(id)
	result.sort()
	return result


func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.get("known") is Array or not data.get("gear") is Dictionary:
		return false
	for id in data.known:
		if not Inventory._integer(id,0,END-1) or not valid_id(int(id)) or learned.has(int(id)):
			return false
		learned[int(id)] = true
	for key in data.gear:
		var roll: Variant = data.gear[key]
		if not roll is Array or roll.size()!=2 or not Inventory._integer(roll[0],FIRST,END-1) or not Inventory._integer(roll[1],0,7):
			return false
		if not learned.has(int(roll[0])) or key!=str(slot_of(int(roll[0]))):
			return false
		fitted[key] = [int(roll[0]),int(roll[1])]
	recount()
	return true
