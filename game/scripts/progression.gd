extends RefCounted
## All rewards use the encounter's fixed danger, never the player's current level.
const MAX_DANGER := preload("res://scripts/quadrant_discovery.gd").MAX_DANGER
const MAX_LEVEL := preload("res://scripts/quadrant_discovery.gd").MAX_LEVEL
const FIRST_LEVEL_XP := 250
const LEVEL_STEP := 150
const SIMPLE_QUEST_KILLS := 50
const EXTRA_STEP_KILLS := 10


static func cost(level: int, gains := 1) -> int:
	# Sum the increasing costs exactly, even when one reward buys multiple levels.
	return gains * (FIRST_LEVEL_XP + (level - 1) * LEVEL_STEP) + (LEVEL_STEP / 2) * gains * (gains - 1)


static func kill(danger: int, fanged := false) -> int:
	return (8 if fanged else 5) + clampi(danger,1,MAX_DANGER) - 1


static func elite(danger: int) -> int:
	return 15 + 2 * (clampi(danger,1,MAX_DANGER) - 1)


static func quest(danger: int, difficulty := 1) -> int:
	var kills := SIMPLE_QUEST_KILLS + EXTRA_STEP_KILLS * maxi(0,difficulty - 1)
	return kill(danger) * kills


static func warden(tier: int, trials: int) -> int:
	# One combined payout for the chapter finale. Retrieving deferred gear pays nothing.
	return quest(tier,4 + trials)
