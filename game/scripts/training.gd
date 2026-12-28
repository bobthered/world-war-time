extends RefCounted
## Four rows of independent stat investments and three linked talents.
## Free points derive from the character's level, including migrated saves.
const STATS := ["Attack","Defense","Health","Stamina"]
const GAINS := [4,3,18,15]
const SKILLS := [
	["Quick edge","Cleaving arc","Execution"],
	["Brace","Perfect guard","Riposte"],
	["First aid","Second wind","Siphon"],
	["Footwork","Breath","Momentum"]
]
const DETAILS := [
	["Swing 12% faster.","Swing through a wider arc.","Finish a combo for 225% damage."],
	["Blocks cost 14 stamina instead of 22.","Extend the parry window by 0.07 s.","Deal 60% more on the next strike after a parry."],
	["Healing herbs restore 55 HP.","Recover 8 HP on a successful parry.","Recover 6 HP after defeating an enemy."],
	["Roll for 17 stamina instead of 23.","Restore 12 extra stamina per second.","Regain 12 stamina on a connected finisher."]
]
enum { QUICK, CLEAVE, FINISH, BRACE, PARRY, RIPOSTE, AID, WIND, SIPHON, ROLL, BREATH, MOMENTUM }
var stats := [0,0,0,0]
var paths := [0,0,0,0]


func available(level: int, skill: bool) -> int:
	var points := level-1
	for used in (paths if skill else stats):
		points -= used
	return points


func learned(id: int) -> bool:
	return paths[id/3] > id%3


func spend(level: int, row: int, col: int) -> String:
	if row < 0 or row >= 4 or col < 0 or col > 3:
		return "Invalid selection."
	if col and col <= paths[row]:
		return "Already learned."
	if col > paths[row]+1:
		return "Learn " + SKILLS[row][col-2] + " first."
	if available(level,col>0) <= 0:
		return "Gain a level to earn another point."
	if col:
		paths[row] += 1
		return "Learned " + SKILLS[row][col-1] + "."
	stats[row] += 1
	return STATS[row] + " +%d" % GAINS[row]


func bonus(row: int) -> int:
	return stats[row]*GAINS[row]


func restore(data: Variant, level: int) -> bool:
	if not data is Dictionary:
		return false
	for skill in [false,true]:
		var values: Variant = data.get("paths" if skill else "stats")
		if not values is Array or values.size() != 4:
			return false
		for i in 4:
			var n: Variant = values[i]
			if not (n is float or n is int) or n < 0 or n > (3 if skill else level-1) or int(n) != n:
				return false
			if skill:
				paths[i] = int(n)
			else:
				stats[i] = int(n)
		if available(level,skill) < 0:
			return false
	return true
