extends RefCounted
## Optional contracts use existing per-life change flags. No task mutates the shared recipe.
const Progression := preload("res://scripts/progression.gd")
const Contracts := preload("res://scripts/contracts.gd")
const People := preload("res://scripts/people.gd")
const Discovery := preload("res://scripts/quadrant_discovery.gd")
const SURVEY := 4
const SEARCH_RADIUS := 45
const REPORTS := [
	["Yesterday's convoy","Trace wagon tracks","Read the manifest","Signal the survivors","The wagons are due tomorrow. How did you find their wreckage?"],
	["The silent battery","Find shell craters","Trace the firing line","Cut the fuse","The guns fell silent. The eastern road is safe again."],
	["The second sun","Find scorched earth","Measure the fallout","Seal the fracture","Only one sun rose this morning. You did it."],
	["Lost transmission","Locate the signal","Tune the relay","Decode the message","It was our own distress call, thirty years too early."],
	["The empty ward","Search the camp","Recover the medicine","Resupply the medics","The fever has broken. Every bed is empty."],
	["A stolen minute","Trace the echo","Find the lost watch","Reset the clock","The sentries remember the missing minute now."]
]
const ANGLING := 3
const TITLES := ["The torn satchel", "The missing patrol", "Keep the lamps lit", "A line for tomorrow","Field quest"]
const STARTERS := ["Nell","Orrin","Vale"]
const ROUTES := [["runner","medic","Nell"],["miner","nest","scout","Orrin"],["Vale"],["runner","home0"],["trace","search","resolve","return"]]
const TRACK := "errands/tracked"


static func key(site: String, job: int) -> String:
	return site + "/errand-" + str(job)


static func step(data, site: String, job: int) -> int:
	var id := key(site,job)
	if data.changes.has(id + "/paid"):
		return -2
	if not data.changes.has(id):
		return -1
	if Contracts.index_of(data,id)>=0:
		return int(data.changes.get(id+"/stage",0))
	var stage := 0
	for task in ROUTES[job]:
		if not data.changes.has(id + "/" + task):
			break
		stage += 1
	return stage


static func reward(job: int, danger: int) -> Dictionary:
	if job == ANGLING:
		return {"Coins":0,"XP":Progression.quest(danger,2)}
	if job == SURVEY:
		return {"Coins":30+8*clampi(danger,1,100),"XP":Progression.quest(danger,4)}
	var scale := clampi(danger,1,100)
	# Satchel has three stops, patrol adds a miniboss, wick is one craft and delivery.
	var coins := [15+5*scale,45+10*scale,25+6*scale]
	var difficulty: int = ROUTES[job].size() + (3 if job == 1 else 0)
	return {"Coins":coins[job],"XP":Progression.quest(danger,difficulty)}


static func task(data, site: String, job: int) -> Dictionary:
	var stage := step(data,site,job)
	var id := key(site,job)
	var index := Contracts.index_of(data,id)
	if stage>=0 and index>=0:
		return Contracts.next(data,site,id,job,index)
	if stage < 0 or stage >= ROUTES[job].size():
		return {}
	if job == SURVEY:
		var report: Array = REPORTS[site.hash()%REPORTS.size()]
		var coords: Array = data.changes[id+"/route"][stage]
		var label: String = report[stage+1] if stage<3 else "Return to shrine"
		var detail := "Use Field pay at the lantern shrine." if stage==3 else label+" within 45 m of the marker. Use Search when safe."
		return {"title":report[0],"label":label,"point":Vector2(coords[0],coords[1]),"detail":detail,
			"role":"survey","site":site,"step":stage+1,"job":job}
	var role: String = ROUTES[job][stage]
	if job == ANGLING:
		var runner := role == "runner"
		return {"label":"Find Jory" if runner else "Return to Robin","role":role,"site":site,"step":stage+1,"job":job,
			"point":People.post(site,"runner" if runner else "mira"),
			"detail":"Ask Jory on the east road for Robin's hook." if runner else "Take the hook, 2 wood and 2 flax to Robin inside Mira's shop in Lantern Vale."}
	var name := "the Ashwing" if role == "nest" else str(People.profile(site,role).first)
	var point := People.LAIR if role == "nest" else People.post(site,role)
	var target := "Find " + name
	var detail := ""
	match role:
		"runner": detail = "Find %s on the east road. Bring two herbs for the torn satchel." % name
		"medic": detail = "Deliver the sealed satchel to %s at the north aid station." % name
		"Vale": detail = "Buy the lamp wick recipe at the shop. Craft with 2 flax and 1 resin for %s." % name
		"Nell": detail = "Return to %s in town with the medic's receipt." % name
		"miner": detail = "Find %s on the west road. Ask about the missing patrol." % name
		"nest":
			target = "Hunt Ashwing"
			detail = "Kill the Ashwing on the west road. Roll out of its dives."
		"scout": detail = "Tell %s on the south road that the nest is clear." % name
		"Orrin": detail = "Take the scout's report back to %s in town." % name
	return {"label":target,"point":point,"detail":detail,"role":role,"site":site,"job":job,"step":stage+1}


# Store metre offsets so reopening a save never rerolls a partially explored route.
static func survey_route(data, site: String, hub: Vector2) -> Array:
	var area := People.area(site)
	var rng := RandomNumberGenerator.new()
	rng.seed = site.hash()
	var corners := [Vector2i(-1,-1),Vector2i(1,-1),Vector2i(1,1),Vector2i(-1,1)]
	var route := []
	for i in 3:
		var direction: Vector2i = corners.pop_at(rng.randi_range(0,corners.size()-1))
		var best := -INF
		# At 194 m per axis the centre is always closer to our own site
		# (at most 467 m) than to the closest neighbour (at least 470 m).
		var chosen := direction*194
		for attempt in 48:
			var offset := direction*Vector2i(rng.randi_range(115,295),rng.randi_range(115,295))
			var local := Vector2i(400,400)+offset
			var metres := area*800+local
			if Discovery.region(Vector3.ZERO,metres)!=area:
				continue
			var score := minf(Vector2(offset).distance_to(hub),280.0)-0.6*local.distance_to(Discovery.site(area))
			if not data.chart.revealed(metres):
				score += 100
			if offset.distance_to(Vector2i(hub))>=155 and score>best:
				best = score
				chosen = offset
		route.append([chosen.x,chosen.y])
	route.append([int(hub.x),int(hub.y)])
	return route


static func bulletin(data, recipe: Dictionary) -> String:
	var site: String = recipe.id
	var id := key(site,SURVEY)
	var stage := step(data,site,SURVEY)
	if stage==-2:
		return "Field report filed."
	if stage==3:
		var pay := reward(SURVEY,int(data.changes[id]))
		var result: String = data.reward(id+"/paid",{"Coins":pay.Coins},pay.XP)
		if not data.changes.has(id+"/paid"):
			return result
		if data.changes.get(TRACK)==id:
			data.changes.erase(TRACK)
		return REPORTS[site.hash()%REPORTS.size()][4]+" "+result
	if stage==-1:
		data.changes[id] = int(recipe.difficulty.level)
		data.changes[id+"/route"] = survey_route(data,site,Discovery.hub(recipe))
	data.changes[TRACK] = id
	var current := task(data,site,SURVEY)
	return current.title+"   /   "+current.label+"   /   Search within 45 m"


static func active(data) -> Array:
	var jobs := []
	for change: String in data.changes:
		if change.ends_with("/errand-0") or change.ends_with("/errand-1") or change.ends_with("/errand-2") or change.ends_with("/errand-3") or change.ends_with("/errand-4"):
			var current := task(data,change.get_base_dir(),int(change.right(1)))
			if current:
				jobs.append(current)
	return jobs


static func tracked(data) -> Dictionary:
	var id: String = data.changes.get(TRACK,"")
	if id.is_empty():
		return {}
	return task(data,id.get_base_dir(),int(id.right(1)))


static func _priority(data, site: String) -> Array:
	var order := [0,1,2]
	var selected: String = data.changes.get(TRACK,"")
	if selected.get_base_dir()==site:
		var job := selected.right(1).to_int()
		if job in order:
			order.erase(job)
			order.push_front(job)
	return order


static func _angling(data, site: String, role: String) -> Dictionary:
	if not site.ends_with(":0,0") or data.story.tier < 2 or data.has_pole():
		return {}
	var stage := step(data,site,ANGLING)
	if role=="home0":
		if stage == -1:
			return {"job":ANGLING,"label":"Accept A line for tomorrow   •   Fishing pole"}
		if stage == 1:
			return {"job":ANGLING,"label":"Give Robin the hook, 2 wood and 2 flax."}
	if role=="runner" and stage == 0:
		# Let the player choose which delivery to do first through the journal.
		if step(data,site,0)!=0 or data.changes.get(TRACK)==key(site,ANGLING):
			return {"job":ANGLING,"label":"Robin sent me for a fishing hook."}
	return {}


static func option(data, site: String, role: String, danger: int) -> Dictionary:
	var fishing := _angling(data,site,role)
	if fishing:
		return fishing
	for job: int in _priority(data,site):
		var current := task(data,site,job)
		if current and current.role == role:
			if current.has("index"):
				return {"label":current.action,"job":job}
			var label: String = {"Vale":"Hand over the lamp wick.", "runner":"Give two herbs to fill the satchel.", "medic":"Deliver the sealed satchel.",
				"Nell":"Hand over the medic's receipt.", "miner":"What happened to the patrol?",
				"scout":"The Ashwing is dead. Send the carts.", "Orrin":"Deliver the scout's report."}[role]
			return {"label":label,"job":job}
		if role == STARTERS[job] and step(data,site,job) == -1:
			var index := Contracts.assign(data,site,job)
			if index==-2:
				return {}
			if index>=0:
				var terms := Contracts.reward(index,danger)
				return {"label":"Accept %s  •  %d coins, %d XP" % [Contracts.Catalog.product(index),terms.Coins,terms.XP],"job":job}
			var pay := reward(job,danger)
			return {"label":"Accept %s  •  %d coins, %d XP" % [TITLES[job],pay.Coins,pay.XP],"job":job}
	return {}


static func advance(data, site: String, role: String, danger: int) -> String:
	var choice := option(data,site,role,danger)
	if not choice:
		return ""
	var job: int = choice.job
	var id := key(site,job)
	var stage := step(data,site,job)
	var index := Contracts.index_of(data,id)
	if index>=0:
		return Contracts.advance(data,site,id,job,index,danger,TRACK)
	if job == ANGLING:
		if stage == 1:
			if not data.pay({"Wood":2,"Flax":2}):
				return "Keep the hook safe. I need 2 wood for the pole and 2 flax for the line. Mira sells flax."
			data.changes[id+"/paid"] = true
			data.changes["fishing/pole"] = true
			if data.changes.get(TRACK) == id:
				data.changes.erase(TRACK)
			return "Here's your fishing pole. Cast from the bank and reel when the float dips. " + data.experience({},reward(job,int(data.changes[id])).XP)
		if stage == -1:
			data.changes[id] = danger
		else:
			data.changes[id+"/runner"] = true
		data.changes[TRACK] = id
		return ("He borrowed my last hook. " if stage == -1 else "Caught a boot with it. Here, take it back. ") + task(data,site,job).detail
	if stage == ROUTES[job].size()-1:
		var pay := reward(job,int(data.changes[id]))
		var items := {"Coins":pay.Coins}
		if job == 1:
			items.Sunstones = 1
		var result: String
		if job == 2:
			if not data.inventory.exchange({"Lamp wick":1},items):
				return "Buy the lamp wick recipe at the shop. Use 2 flax and 1 resin. Leave room for coins."
			data.changes[id+"/paid"] = true
			result = data.experience(items,pay.XP)
		else:
			result = data.reward(id+"/paid",items,pay.XP)
		if not data.changes.has(id+"/paid"):
			return result + " Come back for your pay."
		if data.changes.get(TRACK) == id:
			data.changes.erase(TRACK)
		if job == 2:
			return "The wounded can see the way home again. " + result
		return ("The patients will make it through the night. " if job == 0 else "The first cart just arrived. You saved the convoy. ") + result
	if stage < 0:
		# Keep the promised reward visible beyond the cached 3×3 neighborhood.
		data.changes[id] = danger
	else:
		if role == "runner" and not data.pay({"Herbs":2}):
			return "I need two herbs. Gather them along the road or buy them at the village shop."
		data.changes[id+"/"+role] = true
	data.changes[TRACK] = id
	var next := task(data,site,job)
	var line: String = {"runner":"I'll seal these up. ", "medic":"Just in time. Here's my receipt. ",
		"miner":"The Ashwing took them. " if next.role == "nest" else "You killed it already? Good. ",
		"scout":"The carts are moving. Here's my report. "}.get(role,"")
	return line + next.detail


static func greeting(data, site: String, role: String) -> String:
	if site.ends_with(":0,0") and role=="home0":
		if data.story.tier < 2:
			return "The Bell Hound has scared the fish into the reeds. When you've slain it, come back. I'll make you a pole."
		if data.has_pole():
			return "Any luck with that pole? Cast from the bank, wait for the float to dip, then reel. A perch will put you back on your feet."
		else:
			var current := task(data,site,ANGLING)
			return current.detail if current else "Hear them jumping? The Hound's gone quiet and the fish are back. Want a pole of your own?"
	if role=="runner" and _angling(data,site,role):
		return "If it's my boots you're after, the river has one and I have the other."
	for job: int in _priority(data,site):
		var stage := step(data,site,job)
		var index := Contracts.index_of(data,key(site,job))
		if role==STARTERS[job]:
			index = Contracts.assign(data,site,job)
			if index==-2:
				return "All the orders are filled. Even the night shift came home."
			if index>=0:
				var row: Array = Contracts.Catalog.LIST[index]
				if stage==-2:
					return row[Contracts.Catalog.OUTCOME]
				if stage==-1:
					return row[Contracts.Catalog.PROBLEM]+" Can you fill an order for "+str(row[Contracts.Catalog.PRODUCT]).to_lower()+"?"
				return row[Contracts.Catalog.PROBLEM]+" "+task(data,site,job).detail
		if index>=0 and stage>=0:
			var lead := task(data,site,job)
			if lead.role==role:
				return Contracts.Catalog.LIST[index][Contracts.Catalog.PROBLEM]+" "+lead.detail
		if role == STARTERS[job]:
			if job == 2:
				if stage == -2:
					return "The lamps stayed lit all night. We brought six more soldiers home."
				if stage == -1:
					return People.introduction(data,site,role) + " My last wick is burning out."
				return "Did you make a lamp wick? You'll need two flax and one resin."
			if stage == -1:
				return People.introduction(data,site,role)
			if stage == -2:
				return "Our patients are recovering thanks to your delivery." if job == 0 else "The west road is safe again. Thank you for bringing the patrol's story home."
			if stage >= 0:
				var current := task(data,site,job)
				if current.role == role:
					return "You made it back. Do you have the receipt?" if job == 0 else "Did the scout send a report?"
				return "We're counting on you. " + current.detail
		if People.area(site)!=Vector2i.ZERO and (index>=0 or stage<0):
			continue
		if role in ROUTES[job] and data.changes.has(key(site,job)+"/"+role):
			return {"runner":"I stitched the satchel shut twice this time. Thank you for carrying it.",
				"medic":"The fever broke. Those herbs came just in time.",
				"miner":"I told the wagoners what you did. You have our thanks." if stage == -2 else "I'll stay here to warn travelers until the scout signals.",
				"scout":"The carts are on their way. No more waiting."}[role]
		if stage == -1 and role in ROUTES[job]:
			var contact: String = People.profile(site,STARTERS[job]).first
			return {"runner":"I lost a shipment at the ford. Ask %s at the village hospital about the missing herbs.",
				"medic":"Our bandages are clean, but the fever is spreading. Ask %s about the missing herbs.",
				"miner":"I saw a patrol disappear on the west road. Speak to %s in town if you want to help.",
				"scout":"I can't move these carts without an escort. Ask %s about the lost patrol."}[role] % contact
		if role == "medic" and stage == 1:
			return "Is that the satchel? I've got two fever cases who need those herbs tonight."
		if role == "scout" and stage == 2:
			return "The sky's gone quiet. Is it safe to send the carts?"
	if People.area(site)!=Vector2i.ZERO and role in ["runner","medic","miner","scout"]:
		return {"runner":"Every sealed order comes through me. Ask around town for work.",
			"medic":"We take the wounded from both armies here. Bring supplies if the town asks.",
			"miner":"If the road runs into a ridge, check your map for open passes.",
			"scout":"The lamps still mark the road home. Rest there to wait for a signal."}[role]
	return People.introduction(data,site,role)
