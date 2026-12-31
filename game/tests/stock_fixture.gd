extends RefCounted
## Fill real single-cell resources with distinct kinds so tests exercise grid pressure.
const Inventory := preload("res://scripts/inventory.gd")


static func fill(slots: Array) -> void:
	for kind in Inventory.materials:
		if not slots.has(null):
			return
		Inventory._put(slots,kind,1)
	assert(not slots.has(null))
