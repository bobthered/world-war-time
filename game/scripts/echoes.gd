extends RefCounted
## One ledger per slot. Only unfinished duels survive in fallen.
const Inventory := preload("res://scripts/inventory.gd")
const Training := preload("res://scripts/training.gd")
const Patterns := preload("res://scripts/patterns.gd")
const LIMIT := 9007199254740991 # Exact integer range of JSON numbers.
enum { ATTACK, DEFENSE, HP, ENERGY, XP, LUCK, WIND }
const NAMES := ["Attack","Defense","Hit points","Stamina","XP","Luck","Second Wind"]
const HINTS := ["Weapon and fist damage","Effective damage resistance","Maximum health","Maximum stamina",
	"Combat and quest XP","Extra enemy trophies","Survive death at 25% HP"]
var ranks := [0,0,0,0,0,0,0]
var balance := 0
var earned_xp := 0
var remainder := 0
var rescued := false
var deaths := 0
var fallen := {}


func boost(i: int) -> float:
	return ranks[i]*.05


func rescue_chance() -> float:
	# Each rank removes 5% of the remaining chance of death.
	return 1.0-pow(.95,ranks[WIND])


func payout(tier: int) -> int:
	return 1+earned_xp/250+2*maxi(0,tier-1)


func credit_legacy_rewards() -> void:
	# Version 11 recorded total deaths and outstanding duels, but no per-life XP history.
	var received := balance
	for rank in ranks:
		received += int(rank)*(int(rank)+1)/2
	var missing_deaths := maxi(0,deaths-received)
	var defeated := maxi(0,deaths-fallen.size())
	balance += missing_deaths+defeated


func experience(amount: int) -> int:
	earned_xp += amount
	var hundredths: int = amount*5*ranks[XP]+remainder
	remainder = hundredths%100
	return amount+hundredths/100


func trophies(roll: float) -> int:
	var extra := boost(LUCK)
	return 1+floori(extra)+int(roll<extra-floorf(extra))


func snapshot() -> Dictionary:
	return {"balance":balance,"ranks":ranks,"earned":earned_xp,"remainder":remainder,
		"rescued":rescued,"deaths":deaths,"fallen":fallen}


func record(data, key: Vector2i, local: Vector3, arena_id: String) -> int:
	var award := payout(data.story.tier)
	balance += award
	deaths += 1
	var gear := []
	for i in 7:
		gear.append(data.equipment(i).duplicate(true))
	fallen["fallen/%d"%deaths] = {"chunk":[key.x,key.y],"point":[local.x,local.z],"arena":arena_id,
		"level":data.level,"gear":gear,"training":data.training.snapshot().duplicate(true),
		"style":data.style,"ranks":ranks.duplicate()}
	return award


static func _ranks(value: Variant) -> bool:
	if not value is Array or value.size()!=7:
		return false
	for i in 7:
		if not Inventory._integer(value[i],0,LIMIT):
			return false
		value[i] = int(value[i])
	return true


static func _pair(value: Variant, bound: float) -> bool:
	if not value is Array or value.size()!=2:
		return false
	for n in value:
		if not (n is float or n is int) or not is_finite(n) or absf(n)>bound:
			return false
	return true


static func _valid(entry: Variant) -> bool:
	if not entry is Dictionary or not _pair(entry.get("chunk"),25000025) or not _pair(entry.get("point"),33):
		return false
	if not entry.get("arena") is String or not Inventory._integer(entry.get("level"),1,1000000) or not Inventory._integer(entry.get("style"),0,3):
		return false
	if not _ranks(entry.get("ranks")) or not Training.new().restore(entry.get("training"),int(entry.level)):
		return false
	if not entry.get("gear") is Array or entry.gear.size()!=7:
		return false
	for i in 7:
		var item: Variant = entry.gear[i]
		if not item is Dictionary:
			return false
		if item.is_empty():
			continue
		if not Inventory._validate(item,10,true):
			return false
		if i==0 and item.kind not in Inventory.WEAPONS or i>0 and item.kind!=Inventory.SLOTS[i]:
			return false
		if i>=2 and Patterns.slot_of(item.pattern)!=i-2:
			return false
	return true


func restore(data: Variant) -> bool:
	if not data is Dictionary or not _ranks(data.get("ranks")) or not data.get("rescued") is bool:
		return false
	for field in ["balance","earned","deaths","remainder"]:
		if not Inventory._integer(data.get(field),0,99 if field=="remainder" else LIMIT):
			return false
	if not data.get("fallen") is Dictionary:
		return false
	for key in data.fallen:
		if not key.begins_with("fallen/") or not _valid(data.fallen[key]):
			return false
	ranks = data.ranks
	balance = int(data.balance)
	earned_xp = int(data.earned)
	remainder = int(data.remainder)
	rescued = data.rescued
	deaths = int(data.deaths)
	fallen = data.fallen
	return true
