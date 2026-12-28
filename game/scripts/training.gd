extends RefCounted
## Four binary trees. Each branch has 15 nodes in breadth-first order.
## Node 0 is the repeatable stat. Nodes 1, 2 and 4 carry the old path.
const STATS := ["Attack","Defense","Health","Stamina"]
const GAINS := [4,3,18,15]
const NODES := 15
const COST := [1,4,64,3000]
const MULTIPLIER := [1,3,6]
const LEGACY := [1,2,4]
enum {
	QUICK = 1, CLEAVE, TIMING, FINISH, THRUST, OPENING, GRIP,
	SPIN, REAPER, LUNGE, DUEL, SWORD, AXE, BRAWL, HUNT,
	BRACE, PARRY, ANCHOR, RIPOSTE, FOCUS, PLATE, WARD,
	REVERSAL, COUNTER, GUARD_STEP, RESET, WALL, BREAKER, GRIT, SHELTER,
	AID, WIND, DRESSING, SIPHON, MEND, HERBALIST, MEDIC,
	HARVEST, VIGOR, REBOUND, PURIFY, REMEDY, BREW, STITCH, TRIAGE,
	ROLL, BREATH, PACE, MOMENTUM, RECOVER, STRIDE, FRUIT,
	DRIVE, RHYTHM, RESERVE, STEADY, DASH, ESCAPE, REFRESH, FLOW
}
# Descriptions show the total effect at the selected rank. Index zero is unused.
const SKILLS := [
	[],
	["Quick edge","Swing %d%% faster.",[12,15,18]],
	["Cleave","Widen slash and thrust arcs by %d° or more.",[28,40,54]],
	["Timing","Extend the combo window by %d ms.",[20,35,50]],
	["Execution","Spin deals %d%% power.",[225,240,255]],
	["Thrust","Second strike deals %d%% power.",[140,155,170]],
	["Opening","Deal +%d%% to enemies in recovery.",[10,15,20]],
	["Grip","Attacks and chops cost %d less stamina.",[1,2,3]],
	["Whirl","Spin reaches %d cm farther.",[20,35,50]],
	["Reaper","Deal +%d%% to targets below 25%% health.",[10,20,30]],
	["Lunge","Thrust reaches %d cm farther.",[20,35,50]],
	["Duel","Deal +%d%% when hitting just one target.",[6,10,14]],
	["Swordcraft","Sword strikes deal +%d%% damage.",[8,12,16]],
	["Axecraft","Axe strikes deal +%d%% damage.",[8,12,16]],
	["Pugilist","Unarmed strikes deal +%d%% damage.",[35,65,100]],
	["Hunter","Deal +%d%% against unalerted enemies.",[20,35,50]],

	["Brace","Blocking a hit costs %d stamina.",[14,12,10]],
	["Parry","Parry window lasts %d ms.",[240,255,270]],
	["Anchor","Reduce knockback on block by %d%%.",[30,50,70]],
	["Riposte","Strike after a parry for +%d%% damage.",[60,75,90]],
	["Focus","Parry restores %d extra stamina.",[4,8,12]],
	["Plate","An equipped vest reduces damage by %d%%.",[4,7,10]],
	["Ward","Take %d%% less damage from ground attacks.",[8,13,18]],
	["Reversal","Keep a riposte ready for %d extra ms.",[250,500,750]],
	["Counter","Parry grants %d extra ms of immunity.",[40,80,120]],
	["Guard step","Move %d%% faster while guarding.",[20,40,60]],
	["Reset","Shorten the parry cooldown by %d ms.",[40,80,120]],
	["Wall","Carrying a shield reduces damage by %d%%.",[4,7,10]],
	["Breaker","Recover from guard breaks %d%% faster.",[15,30,45]],
	["Grit","Reduce knockback from hits by %d%%.",[15,30,45]],
	["Shelter","Below 30%% HP, take %d%% less damage.",[8,14,20]],

	["First aid","Herbs restore %d HP.",[55,70,85]],
	["Second wind","Parry restores %d HP.",[8,12,16]],
	["Dressing","Bandages restore %d HP.",[105,135,165]],
	["Siphon","Recover %d HP per enemy defeated.",[6,9,12]],
	["Mend","Parry restores another %d%% of max HP.",[1,2,3]],
	["Herbalist","Herbs also restore %d%% of max HP.",[5,10,15]],
	["Medic","Bandages also restore %d%% of max HP.",[8,15,22]],
	["Harvest","Kills restore another %d%% of max HP.",[1,2,3]],
	["Vigor","Kills restore %d stamina.",[5,8,12]],
	["Rebound","Gain %d extra ms of immunity after damage.",[50,100,150]],
	["Purify","Shorten burn duration by %d%%.",[20,40,60]],
	["Remedy","Herbs also restore %d stamina.",[10,20,30]],
	["Brew","Tonics restore %d%% of max HP.",[5,10,15]],
	["Stitch","Craft %d bandages per batch.",[2,3,4]],
	["Triage","Healing below 30%% HP is %d%% stronger.",[20,35,50]],

	["Footwork","Roll costs %d stamina.",[17,15,13]],
	["Breath","Recover %d stamina per second.",[44,50,56]],
	["Pace","Sprint costs %d stamina per second.",[8,7,6]],
	["Momentum","A connected spin restores %d stamina.",[12,15,18]],
	["Recover","Start regenerating %d ms sooner.",[60,100,140]],
	["Stride","Sprint %d%% faster.",[5,10,15]],
	["Fruit","Berries restore %d stamina.",[70,85,100]],
	["Drive","Roll %d%% farther.",[8,14,20]],
	["Rhythm","A connected thrust restores %d stamina.",[3,5,7]],
	["Reserve","Recover %d%% of max stamina per second.",[1,2,3]],
	["Steady","Guard drains %d less stamina per second.",[1,2,3]],
	["Dash","Walk %d%% faster.",[6,10,14]],
	["Escape","Shorten snares by %d%%.",[15,30,45]],
	["Refresh","Berries add %d%% of max stamina.",[8,15,22]],
	["Flow","Shorten chills by %d%%.",[15,30,45]]
]
var stats := [0,0,0,0]
var ranks := PackedByteArray()
var legacy := [0,0,0,0]
var spent := 0
# Extra points only exist in a temporary test. Save validation uses earned points.
var extra_stats := 0
var extra_skills := 0


func _init() -> void:
	ranks.resize(SKILLS.size())


static func depth(node: int) -> int:
	return 0 if node == 1 else (1 if node < 4 else (2 if node < 8 else 3))


static func price(node: int, rank_now: int) -> int:
	return COST[depth(node)] * MULTIPLIER[rank_now] if rank_now < MULTIPLIER.size() else 0


func available(level: int, skill: bool) -> int:
	var earned := maxi(0,level-1)
	if skill:
		return earned + extra_skills - spent
	return earned + extra_stats - stats[0] - stats[1] - stats[2] - stats[3]


func learned(id: int) -> bool:
	return ranks[id] > 0


func effect(id: int, fallback := 0) -> int:
	return SKILLS[id][2][ranks[id]-1] if learned(id) else fallback


func bonus(row: int) -> int:
	return stats[row]*GAINS[row]


func requirement(row: int, node: int) -> String:
	var parent := row*NODES+node/2
	var need := depth(node)
	if node > 1 and ranks[parent] < need:
		return "Requires %s rank %d" % [SKILLS[parent][0],need]
	return ""


func spend(level: int, row: int, node: int, amount := 1) -> String:
	if row < 0 or row >= 4 or node < 0 or node > NODES or amount < 1:
		return "Invalid selection."
	if node == 0:
		if amount > available(level,false):
			return "Not enough stat points."
		stats[row] += amount
		return STATS[row] + " +%d" % (GAINS[row]*amount)
	var id := row*NODES+node
	var cost := price(node,ranks[id])
	if not cost:
		return "Fully trained."
	var locked := requirement(row,node)
	if locked:
		return locked
	if cost > available(level,true):
		return "Need %d more skill points." % (cost-available(level,true))
	spent += cost
	ranks[id] += 1
	return "%s  •  Rank %d" % [SKILLS[id][0],ranks[id]]


func snapshot() -> Dictionary:
	return {"stats":stats,"legacy":legacy,"ranks":Array(ranks).slice(1)}


func restore(data: Variant, level: int, old := false) -> bool:
	if not data is Dictionary:
		return false
	var paths: Variant = data.get("paths" if old else "legacy")
	var values: Variant = data.get("stats")
	if not paths is Array or paths.size()!=4 or not values is Array or values.size()!=4:
		return false
	var saved: Variant = data.get("ranks")
	if not old and (not saved is Array or saved.size()!=NODES*4):
		return false
	extra_stats = 0
	extra_skills = 0
	spent = 0
	for row in 4:
		if not _valid(values[row],maxi(0,level-1)) or not _valid(paths[row],3):
			return false
		stats[row] = int(values[row])
		legacy[row] = int(paths[row])
		for node in range(1,NODES+1):
			var id := row*NODES+node
			# Grandfather only the initial rank of an actual old path at its
			# original one-point cost. Further ranks use today's requirements.
			var inherited: bool = node in LEGACY and LEGACY.find(node)<legacy[row]
			var n: Variant = (1 if inherited else 0) if old else saved[id-1]
			if not _valid(n,3) or (inherited and n==0):
				return false
			ranks[id] = int(n)
			if n > int(inherited) and requirement(row,node):
				return false
			for rank_now in ranks[id]:
				spent += 1 if inherited and rank_now == 0 else price(node,rank_now)
	return available(level,true)>=0 and available(level,false)>=0


static func _valid(n: Variant, limit: int) -> bool:
	return (n is int or n is float) and n>=0 and n<=limit and int(n)==n
