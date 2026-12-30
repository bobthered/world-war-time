extends RefCounted
## A rolled element and a socket are independent. Grades above Eternal
## in old saves have the same ceiling as newly rolled Eternal weapons.
const LIMITS := [0,1,2,3,3,4,4,5]
const TYPES := ["Force","Blaze","Rime","Venom","Arc"]
const COLORS := ["ffc856","ff633d","7be4ff","8fec63","ca92ff"]
const COST := [
	{"Iron":1,"Mantis blade":1},
	{"Resin":1,"Sunstones":1},
	{"Salt":1,"Quartz":1},
	{"Herbs":2,"Fangs":1},
	{"Moonstone":1,"Iron":1}
]
const EFFECT := [
	"+20% attack before combo and style bonuses.",
	"Fire adds 25% of the strike's damage on impact.",
	"Slows for 2 s. A spin stuns ordinary foes for 0.6 s.",
	"Poisons for 10% of strike damage each second for 3 s.",
	"Lightning jumps up to twice for 50% then 25% damage."
]
const REMOVE := 3


static func item(index: int) -> String:
	return TYPES[index]+" crystal"


static func capacity(weapon: Dictionary) -> int:
	if weapon.kind not in ["Sword","Axe"]:
		return 0
	return LIMITS[clampi(int(weapon.get("grade",1))-1,0,LIMITS.size()-1)]


static func valid(weapon: Dictionary) -> bool:
	var slots: Variant = weapon.get("sockets",[])
	if not slots is Array or slots.size()>capacity(weapon):
		return false
	for entry in slots:
		if not entry is String or entry not in TYPES or slots.count(entry)!=1:
			return false
	return true


static func attack(base: int, weapon: Dictionary) -> int:
	return roundi(base*1.2) if "Force" in weapon.get("sockets",[]) else base


static func action(weapon: Dictionary, bag: Dictionary, index: int) -> String:
	if TYPES[index] in weapon.get("sockets",[]):
		return "Remove"
	return "Fit" if bag.get(item(index),0)>0 else "Craft & fit"


static func change(inventory, index: int, learned := false) -> String:
	if index<0 or index>=TYPES.size():
		return "Choose a crystal."
	var weapon: Dictionary = inventory.held()
	if not capacity(weapon):
		return "Equip a Fine or rarer weapon to use crystals."
	var slots: Array = weapon.get("sockets",[]).duplicate()
	var crystal := item(index)
	var kind: String = TYPES[index]
	if kind in slots:
		if not inventory.exchange({"Coins":REMOVE},{crystal:1}):
			return "Removal needs %d coins and room for the crystal." % REMOVE
		slots.erase(kind)
		inventory.held().sockets = slots
		return crystal+" returned to the bag."
	if slots.size()>=capacity(weapon):
		return "All sockets filled. Remove a crystal first."
	if not learned and inventory.totals().get(crystal,0)==0:
		return "Buy the crystal recipe at the shop."
	var cost: Dictionary = {crystal:1} if inventory.totals().get(crystal,0)>0 else COST[index]
	if not inventory.exchange(cost):
		return "Gather the missing materials first."
	# exchange() committed a copy of the whole pack, including the equipped weapon.
	slots.append(kind)
	inventory.held().sockets = slots
	return crystal+" fitted."
