extends RefCounted
## Lists are ordered by decreasing probability. The old bestiary indices and
## nest IDs are permanent. Reordering one table must never reroll another.
const Market := preload("res://scripts/market.gd")
const FOREST := ["beetle","wolf","fox","deer","hawk","bobcat","bear","wolverine"]
const PICKS := {
	"meadow":[5,1,3,4,9,16,25,31],
	"desert":[4,7,11,23,3,16,21,27],
	"ice":[0,1,3,9,15,22,13,30],
	"marsh":[5,20,6,11,8,23,15,30],
	"lava":[10,7,3,12,9,27,21,29],
	"ruins":[6,2,3,19,9,25,26,30],
	"rocky":[4,1,11,6,18,13,21,27]
}
const PROFILES := {
	"fox":{"hp":58,"attack":35,"speed":4.9,"notice":12,"recovery":0.85,"fanged":true},
	"deer":{"hp":93,"attack":46,"speed":4.4,"notice":13,"recovery":1.1,"fanged":false},
	"bear":{"hp":186,"attack":70,"speed":2.65,"notice":11,"recovery":1.4,"fanged":true},
	"hawk":{"hp":66,"attack":44,"speed":5.2,"notice":14,"recovery":1.03,"fanged":false},
	"bobcat":{"hp":99,"attack":49,"speed":4.6,"notice":12,"recovery":0.94,"fanged":true},
	"wolverine":{"hp":145,"attack":54,"speed":4.1,"notice":12,"recovery":0.82,"fanged":true}
}


static func rank_for(seed_text: String, nest: String) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = (seed_text+nest+"/wildlife").hash()
	return Market.draw(8,rng)


static func woodland(model: String, roster: Dictionary) -> Dictionary:
	var basic := model in ["wolf","beetle"]
	var row: Dictionary = roster.get("fang" if model=="wolf" else "ember",{}) if basic else PROFILES[model]
	var profile := row.duplicate()
	profile.model = model
	profile.habitat = "forest"
	profile.fanged = profile.get("fanged",model=="wolf")
	if not basic:
		profile.name = model.capitalize()
		profile.behavior = model
	return profile


static func pick(content: Dictionary, family: String, rank: int) -> Dictionary:
	if family == "forest":
		return woodland(FOREST[rank],content.get("enemies",{}))
	var row: Dictionary = content.bestiary[family][PICKS[family][rank]].duplicate()
	row.mesh = content["fauna-"+family][row.model]
	row.habitat = family
	return row
