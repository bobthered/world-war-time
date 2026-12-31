extends RefCounted
## Placement keys survive old saves. A key describes a job in a settlement, not a traveling clone.
const WorldLabel := preload("res://scripts/world_label.gd")
const ROLES := ["mira","Nell","Orrin","Vale","runner","medic","miner","scout"]
const Scenery := preload("res://scripts/scenery.gd")
const MODELS := preload("res://assets/villagers.glb")
static var meshes := {}
const FOUNDERS := ["Mira","Nell","Orrin","Vale","Jory","Sada","Flint","Wren"]
const ROOTS := ["Ari","Bel","Cor","Dar","El","Fen","Gar","Hel","Iri","Jos","Kel","Lor","Mar","Nor","Or","Per","Quin","Ros","Sil","Tor","Ul","Val","Wen","Ys"]
const ENDINGS := ["an","ia","is","et","en","a","on","il","in","es","yn","ra","as","iel","or","os","enni","rik","wen","eth","ann","ian","isle","ett"]
const TOWNS := ["Ashford","Redbank","Alder's End","Hillwatch","Harrow","Elmwick","Dunbar","Starling"]
const POSTS := [Vector2(-5,0),Vector2(-3,7),Vector2(9,1),Vector2(-10,1),
	Vector2(100,0),Vector2(0,100),Vector2(-100,0),Vector2(0,-100)]
const INDOORS := ROLES
const LAIR := Vector2(-200,0)


# A town has two to four cottages. Keep the shop at the first door
# and distribute the other jobs without changing anyone's save key.
static func tenants(index: int, count: int) -> Array[String]:
	var result: Array[String] = []
	for i in INDOORS.size():
		if i%count == index:
			result.append(INDOORS[i])
	return result


static func part(piece: String, material: Material) -> MeshInstance3D:
	if meshes.is_empty():
		var scene := MODELS.instantiate()
		for node in scene.find_children("*","MeshInstance3D",true,false):
			meshes[str(node.name)] = node.mesh
		scene.free()
	var model := MeshInstance3D.new()
	model.name = piece
	model.mesh = meshes[piece]
	model.material_override = material
	return model


static func character(index: int) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://assets/knight.gdshader")
	paint.set_shader_parameter("gloss",.085)
	var eyes := Vector3(.18,1.49,.486)
	eyes = Vector3.UP*1.65 + Basis(Vector3.RIGHT,-.285)*(eyes-Vector3.UP*1.677)
	paint.set_shader_parameter("eye_anchor",eyes)
	var model := part("Face%02d"%index,paint)
	model.set_meta("resident",true)
	return model


static func resident(site: String, role: String, paint: ShaderMaterial) -> Node3D:
	var person := profile(site,role)
	var npc := Node3D.new()
	npc.rotation.y = PI/4
	npc.add_child(character(person.face))
	if role == "mira":
		var desk := paint.duplicate()
		desk.set_shader_parameter("is_player",true)
		desk.set_shader_parameter("pigment",true)
		var table := MeshInstance3D.new()
		table.name = "Counter"
		table.mesh = Scenery.prop("counter")
		table.material_override = desk
		npc.add_child(table)
	npc.set_meta("action","Speak to "+person.name)
	npc.set_meta("id",site+"/"+role)
	npc.add_to_group("interactions")
	var tag := WorldLabel.new(person.first+" / Smith" if role=="home1" else person.first,3.0,Color("ffe49d"),0.56 if role.begins_with("home") else 0.67)
	if role=="home0" and site.ends_with(":0,0"):
		npc.set_meta("angler",true)
	elif role in ["Nell","Orrin","Vale"]:
		npc.set_meta("job",["Nell","Orrin","Vale"].find(role))
	npc.set_meta("nameplate",tag)
	npc.set_meta("first",tag.text)
	npc.add_child(tag)
	return npc


static func area(site: String) -> Vector2i:
	var coords := site.get_slice(":",1).split(",")
	return Vector2i(int(coords[0]),int(coords[1]))


static func town(point: Vector2i) -> String:
	return "Lantern Vale" if point == Vector2i.ZERO else TOWNS[posmod(point.x + 3*point.y,8)]


static func _family(n: int) -> String:
	# Bijective base 26, with different initial letters for each signed axis.
	var value := absi(n)
	var text := ""
	while value:
		value -= 1
		text = String.chr(97 + value % 26) + text
		value /= 26
	return ("Vor" if n < 0 else "El") + text


static func profile(site: String, role: String) -> Dictionary:
	var p := area(site)
	var index := ROLES.find(role)
	if role.begins_with("wild"):
		var number := role.substr(4).to_int()
		var keeper := posmod(p.x*3+p.y*5+7,8)+8*posmod(p.x+2*p.y,3)
		var given: String = ROOTS[posmod(p.x*7+p.y*13+number,24)]+ENDINGS[posmod(number*7+p.y,24)]
		return {"first":given,"name":given+" "+_family(p.x)+"-"+_family(p.y)+" Reed",
			"face":8+posmod(keeper+number+1,24),"tint":Color.WHITE}
	if role.begins_with("home"):
		var house := role.trim_prefix("home").to_int()
		var portrait := 8 + 8*posmod(p.x+2*p.y+1,3) + posmod(3*p.x+5*p.y+house,8)
		var given: String = ["Robin","Kit","Morgan","Reed"][house%4]
		if house==1 and p!=Vector2i.ZERO:
			given = ["Bryn","Ivo","Ren","Edda","Gus","Tess","Ash","Finn"][portrait%8]
		var surname := "" if p==Vector2i.ZERO else " "+_family(p.x)+"-"+_family(p.y)
		return {"name":given+surname,"first":given,"face":portrait,"tint":Color.WHITE}
	var face := index
	var title: String = FOUNDERS[index]
	var tint := Color.WHITE
	if p != Vector2i.ZERO:
		# Each town uses a permutation of eight faces. Full names are injective
		# over (x,y,role), including negative sectors and the coordinate limits.
		var slot := posmod(index + 3*p.x + 5*p.y,8)
		face = 8 + slot + 8 * posmod(p.x + 2*p.y,3)
		var root := posmod(index*5 + 13*p.x + 7*p.y,ROOTS.size())
		var ending := posmod(index*7 + 6*p.x - 5*p.y,ENDINGS.size())
		title = ROOTS[root] + ENDINGS[ending] + " " + _family(p.x) + "-" + _family(p.y)
		tint = Color.from_hsv(posmod(31*p.x+17*p.y+index*13,97)/97.0,0.13,1.0)
	return {"name":title, "first":title.get_slice(" ",0), "face":face, "tint":tint}


static func post(site: String, role: String) -> Vector2:
	var point: Vector2 = POSTS[ROLES.find(role)]
	if point.length() == 100:
		var p := area(site)
		if role != "miner":
			var index := ROLES.find(role)
			point *= 1 + posmod((17+index)*p.x + (12+index)*p.y,3)
	return point


static func introduction(data, site: String, role: String) -> String:
	if role.begins_with("home"):
		return [
			"With a pole, cast from the bank and reel when the float dips. Robin in Lantern Vale can teach you once the Bell Hound falls.",
			"I stitched my first hat out of wolf pelt and flax. Look under Armor in your bag. The new lining might save your life.",
			"A mantis blade cuts through most gloves. Sew two into the backs of your own with flax and you'll turn the next one aside.",
			"I found a hawk feather on the road. The outfitter pays good coin for hunting trophies. Put the ones you want to keep in the vault."
		][role.trim_prefix("home").to_int()%4]
	var stage: int = data.bounty(site)
	var runner: String = profile(site,"runner").first
	var miner: String = profile(site,"miner").first
	match role:
		"mira":
			var plea := "The Bell Hound silenced the third bell. They're still shelling the hospital. A wolf took our messenger on the west road. His key opens the Hound's cave."
			if data.story.tier > 1:
				plea = "I can still hear the bell you brought back. We need the west road clear for the wounded. Will you hunt the wolf?"
			if area(site) != Vector2i.ZERO:
				if not data.changes.has(site+"/hunt"):
					return "We bring in supplies from beyond %s. Show me a commission and I'll find the material. I also take two fangs and a shell for a sunstone." % town(area(site))
				plea = "Our supply wagons are stranded outside %s. Can you clear the road?" % town(area(site))
			elif data.story.tier == 1:
				return [plea,
					"The broken bell left Time Veils on the borders. My bounty will get you to level 2. Look for a gold collar in the pines west of town.",
					"You found the key! Claim the bounty at my counter and I'll show you the cave.",
					"Take the key northeast of the shrine. The Bell Hound guards the belfry under the rocks. Kill it before we lose the hospital."][stage]
			return [plea,
				"The wolf is still out there. Wait for its second rush or parry the first. Bring me word when the road is clear.",
				"You cleared the west road! Come to the counter. I've set aside your pay and a sunstone.",
				"The couriers are getting through again. Thank you. I can temper your weapon if you've brought the materials."][stage]
		"Nell":
			if area(site) != Vector2i.ZERO:
				return "Fever's spreading in %s. Our runner %s missed the handoff at the ford. Will you take two herbs out east?" % [town(area(site)),runner]
			return "The Bell Hound took our last hour of daylight. My ward filled up before I could light the lamps. %s never came back with the medicine. Will you ask around town?" % runner if data.story.tier == 1 else "The runners still haven't reached my ward. Will you look for %s in town?" % runner
		"Orrin":
			if area(site) != Vector2i.ZERO:
				return "The relief column never reached %s. The last witness was a miner named %s. Can you find out what happened?" % [town(area(site)),miner]
			return "We sent a patrol for the Bell Hound. They never made it to the cave. %s saw what dragged the last man off his horse." % miner if data.story.tier == 1 else "We lost a patrol on the west road. %s saw what dragged the last man off his horse." % miner
		"Vale":
			if area(site) == Vector2i.ZERO and data.story.tier == 1:
				return "The Bell Hound used to sleep at my feet. When the clock struck twice, it dragged the bell rope into the cave northeast of the shrine."
			return "I tend the lamps outside %s. The wounded follow them home when the clocks fail." % town(area(site))
		"runner": return "My satchel tore at the crossing. I lost the medicine in the water. Could you spare two herbs for the hospital?"
		"medic": return "This used to be a toll station. Now it's the last dressing station before the front."
		"miner": return "I was hauling ore when the horses bolted. I followed the tracks to a nest on the west road."
		"scout": return "See those gold hourglasses? Each road leads to a different hour of the war. Match the level on your map to cross its Time Veil."
	return ""


static func account(data, role: String) -> String:
	var chapter: int = data.story.tier
	match chapter:
		1:
			match role:
				"Nell","medic": return "Yesterday I buried a boy with a red scarf. At dawn he was on my table again, begging me to stop the guns. Free the third bell from the Bell Hound."
				"Orrin","miner": return "I gave the order myself. Three strokes at noon meant cease fire. The Bell Hound swallowed the third. Now my men die on the same hill every morning."
				"Vale","scout": return "Three bells meant peace. The keeper sent the Bell Hound to fetch the missing hour. It came back with two shadows. Watch for two charges."
				_: return "At dawn the dead wake up and march back to the guns. Only the third bell can stop them. You must reach the Bell Hound below Lantern Vale."
	var witness := role.trim_prefix("home").to_int()%4 if role.begins_with("home") else posmod(ROLES.find(role),4)
	match (chapter-1) % 4:
		1:
			return ["We heard the third bell. The guns fell silent for a heartbeat. Then the wind brought ash from the orchard, and the shooting started again.",
				"I heard it. Every man in the ward woke at once with burns on his hands. They all remember the same orchard fire.",
				"Three clear notes. I lowered my sword. Then a wall of flame rose between the armies. Nobody could see the white flags.",
				"The bell knocked ash off my lanterns. Even the green trees are burning. Something is keeping that last second of fire alive."][witness]
		2:
			return ["We dug a dispatch case out of the ashes. The soldiers went to a lift. Every name in the ledger is crossed out twice.",
				"A man walked out of the smoke wearing my father's uniform. He was younger than I am. He said the lift took years off him.",
				"The fire exposed a rail line. We followed it to a lift. Someone down there is sending our veterans back as recruits.",
				"We found a lift ticket dated thirty years ago. The ink was still wet. The man who dropped it swore he'd only been gone an hour."][witness]
		3:
			return ["The soldiers followed an old watercourse from the lift to a well. They say the sun casts no shadow there.",
				"The men you freed remember drinking from a well. They all lost the same hour. That's where I'd look for noon.",
				"They marched to a dry well. One of them saw a sundial at the bottom. The mark for noon had been chipped away.",
				"They're home. Their lamps all went out by the old well, even in full daylight. Something down there is swallowing noon."][witness]
		_:
			return "You brought back noon on this front. But dispatch %d arrived dated yesterday. Another army missed the truce. Their bell is silent too." % (chapter/4+1)
