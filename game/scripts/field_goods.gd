extends RefCounted
## Species order inside a habitat matches the encounter rarity table.
const Market := preload("res://scripts/market.gd")
const FISH := ["River perch","Silver carp","Reed trout","Pike","Glass eel","Sun salmon","Blue sturgeon","Crown koi"]
const TROPHIES := {
	"Ember beetle":"Beetle horn", "Wolf":"Wolf pelt",
	"Fox":"Fox brush", "Deer":"Deer antler",
	"Hawk":"Hawk feather", "Bobcat":"Bobcat claw",
	"Bear":"Bear hide", "Wolverine":"Wolverine fang",
	"Straw mantis":"Mantis blade", "Pasture ram":"Ram fleece",
	"Skylark":"Skylark plume", "Burdock mole":"Mole paw",
	"Barley bison":"Bison horn", "Buttercup":"Buttercup heart",
	"Clover knight":"Clover crest", "Poppy moth":"Poppy dust",
	"Dune driller":"Driller tooth", "Fennec":"Fennec ear",
	"Sidewinder":"Sidewinder scale", "Dune scorpion":"Scorpion barb",
	"Dust vulture":"Vulture quill", "Aloe maw":"Aloe gel",
	"Sickle priest":"Priest sickle", "Glass kiln":"Kiln shard",
	"Rime tick":"Rime carapace", "Glacier ibex":"Ibex horn",
	"Snow petrel":"Petrel down", "Woolly yak":"Yak wool",
	"Ice narwhal":"Narwhal tusk", "Crown penguin":"Penguin crest",
	"Drift giant":"Giant knuckle", "North wind":"Wind crystal",
	"Pond skater":"Skater leg", "Cane toad":"Toad gland",
	"Raft spider":"Raft silk", "Marsh cobra":"Cobra hood",
	"Spore bell":"Spore sac", "Fiddler":"Fiddler claw",
	"Mire ray":"Ray fin", "Bog witch":"Witch reed",
	"Basalt shell":"Basalt plate", "Soot cougar":"Cougar whisker",
	"Firebird":"Firebird quill", "Fire sprite":"Sprite spark",
	"Boiler ox":"Ox hide", "Mortar":"Mortar tube",
	"Iron smith":"Smith hammer", "Cinder devil":"Devil spur",
	"Gear walker":"Walker spring", "Courtyard dog":"Hound collar",
	"Gargoyle":"Gargoyle wing", "Cogwheel":"Brass cog",
	"War engine":"Engine piston", "Warden pawn":"Pawn helm",
	"Astrolabe":"Star dial", "Time keeper":"Keeper hand",
	"Flint drill":"Flint auger", "Crag goat":"Goat horn",
	"Gravel snake":"Gravel scale", "Quartz spider":"Quartz fang",
	"Crystal bat":"Bat wing", "Rock troll":"Troll tooth",
	"Pick bearer":"Pick head", "Quarry gun":"Gun barrel",
}
const SPECIAL := {"Ashwing":"Ashwing crest","Guard":"Guard insignia","Warden":"Warden seal"}
# Salvage one identified part in the bag, or leave the trophy intact to
# sell, trade, socket or tailor it. The kill itself never grants a stack.
const SALVAGE := {
	"Wolf pelt":"Fangs","Fox brush":"Fangs","Bear hide":"Fangs","Bobcat claw":"Fangs",
	"Wolverine fang":"Fangs","Sidewinder scale":"Fangs","Cobra hood":"Fangs",
	"Cougar whisker":"Fangs","Hound collar":"Fangs","Gravel scale":"Fangs",
	"Beetle horn":"Shells","Mantis blade":"Shells","Rime carapace":"Shells",
	"Scorpion barb":"Shells","Fiddler claw":"Shells","Basalt plate":"Shells"
}
static var prices := {}


static func _static_init() -> void:
	var i := 0
	for trophy in TROPHIES.values():
		prices[trophy] = Market.value(8,i%8,3)
		i += 1
	for trophy in SPECIAL.values():
		prices[trophy] = 45
	for rank in FISH.size():
		prices[FISH[rank]] = Market.value(8,rank,2)


static func trophy(species: String) -> String:
	if species == "Rime beetle":
		return TROPHIES["Rime tick"]
	if species == "Road wolf":
		return TROPHIES.Wolf
	return TROPHIES.get(species,SPECIAL.get(species,""))


static func meal(rank: int) -> Vector2i:
	return Vector2i(18+rank*8,25+rank*10)


static func hint(kind: String) -> String:
	var rank := FISH.find(kind)
	if rank >= 0:
		var food := meal(rank)
		return "Eat • +%d HP  +%d stamina" % [food.x,food.y]
	if kind in SALVAGE:
		return "Use for 1 %s or sell for %d coins" % ["fang" if SALVAGE[kind]=="Fangs" else "shell",prices[kind]]
	if kind=="Warden seal":
		return "Exchange for a shield at the outfitter"
	return "Hunting trophy • Sell for %d coins" % prices[kind]
