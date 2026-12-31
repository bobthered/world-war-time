extends RefCounted
## Personal requests use stable role keys, independently of the older commissions.
const People := preload("res://scripts/people.gd")
const Progression := preload("res://scripts/progression.gd")
const TRACK := "errands/tracked"
const TYPES := {
	"hunt":["Thin the pack","Predators are following the refugee column. Defeat three enemies.",3],
	"night":["Night patrol","The watch keeps losing sentries after dark. Defeat an enemy between 18:00 and 06:00.",1],
	"P":["Turn the blow","Our recruits keep flinching. Demonstrate two timed parries.",2],
	"C":["Break the line","Teach the guard to break a siege. Land the third strike of a combo.",1],
	"U":["Bare hands","The prisoners have no blades. Unequip your weapon and land a punch.",1],
	"A":["Axe drill","The foresters have only their tools. Hit an enemy with an axe.",1],
	"G":["Wild medicine","The infirmary needs fresh samples. Gather three wild plants.",3],
	"T":["Winter timber","The barracks roof collapsed again. Fell a tree for the builders.",1],
	"bridge":["Open the ford","The ford washed out. Build a bridge with 3 Wood at a clear bank.",1],
	"fish":["Feed the camp","The grain carts never arrived. Land two fish with your pole.",2],
	"craft":["Field dressing","The hospital ran out of clean cloth. Craft a Bandage with Herbs and Flax. Shops sell the recipe.",1],
	"armor":["Outfit the watch","The volunteers lack protection. Craft any armor piece from a shop pattern.",1],
	"repair":["Restore steel","Blades are snapping in the cold. Visit a blacksmith to repair a weapon or use a Repair kit.",1],
	"salvage":["Waste nothing","The tannery needs usable parts. Salvage a trophy from your bag.",1],
	"heal":["Field triage","Test the field treatment while injured. Heal with Herbs or a Bandage.",1],
	"link":["Beacon network","We lost contact with the next valley. Walk up to a gold lantern diamond in any sector. It turns mint when linked.",1],
	"border":["Check the passes","Find a way out for the evacuees. Cross into another sector on foot.",1],
	"trade":["Fund the ward","We need a buyer for surplus goods. Sell an item at a shop.",1],
	"wood":["Shore up the mine","Bring me 3 Wood to brace the tunnel. I will take it when you speak to me.",1],
	"herbs":["Fever outbreak","Bring me 2 Herbs for the fever ward. I will take them when you speak to me.",1]
}
# Each chain belongs to one relief effort, even when its objectives change.
const EFFORTS := [
	["Last train","A hospital train is stranded between two midnights.","The train made it through. Every patient is accounted for."],
	["White flags","The truce delegation needs a safe corridor.","Both armies saw the flags. The guns fell silent for an hour."],
	["The lost company","A company came back from tomorrow without its supplies.","The company reached camp before its own distress call."],
	["Under the flood","Floodwater has cut the low villages off from our depot.","The last family is across. We can close the floodgates."],
	["Winter camp","A whole winter arrived overnight in the refugee camp.","There is a warm bed for every family tonight."],
	["The second dawn","Our night shift has lived the same dawn six times.","The clock passed sunrise. My crew can finally go home."]
]
const COST := {"wood":{"Wood":3},"herbs":{"Herbs":2}}


static func id(site: String, role: String) -> String:
	return site+"/request-"+role


static func plan(site: String, role: String, danger: int, fishing: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = id(site,role).hash()
	var pool := TYPES.keys()
	if not fishing:
		pool.erase("fish")
	var count := rng.randi_range(1,mini(pool.size(),3+maxi(0,danger-1)/2))
	var route := []
	for i in count:
		route.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	return route


static func reward(danger: int, length: int) -> Dictionary:
	return {"Coins":length*(12+clampi(danger,1,100)*4),"XP":Progression.quest(danger,length)}


static func valid(state: Variant) -> bool:
	if not state is Dictionary or not state.has_all(["role","route","danger","stage","count"]):
		return false
	if not state.role is String or not state.route is Array or state.route.is_empty() or state.route.size()>TYPES.size():
		return false
	if not (state.role in People.ROLES or state.role in ["home0","home1","home2","home3"] or (state.role.begins_with("wild") and state.role.length()==5 and state.role.right(1).is_valid_int())):
		return false
	for code in state.route:
		if not TYPES.has(code) or state.route.count(code)!=1:
			return false
	for field in ["stage","danger","count"]:
		if not (state[field] is int or state[field] is float) or state[field]!=int(state[field]) or state[field]<0:
			return false
	if state.stage>state.route.size() or state.danger>Progression.MAX_DANGER:
		return false
	if state.has("post"):
		if not state.post is Array or state.post.size()!=2:
			return false
		for value in state.post:
			if not (value is int or value is float) or absf(value)>400:
				return false
	return true


static func task(data, key: String) -> Dictionary:
	var state: Dictionary = data.changes.get(key,{})
	if not state or data.changes.has(key+"/paid"):
		return {}
	var stage := int(state.stage)
	var size: int = state.route.size()
	var code: String = state.route[stage] if stage<size else ""
	var back := code.is_empty() or COST.has(code)
	var site := key.get_base_dir()
	var name: String = People.profile(site,state.role).first
	var effort: Array = EFFORTS[key.hash()%EFFORTS.size()]
	var label := "Report to "+name
	var detail := "Return to "+name+" for your pay."
	if code:
		var row: Array = TYPES[code]
		label = row[0]
		detail = row[1]
		if row[2]>1:
			label += " %d/%d"%[state.count,row[2]]
		if back:
			detail = name+" needs supplies. "+detail
	if not back and code!="link":
		detail += " Track this request. Any sector counts."
	var role: String = state.role if back else "field"
	if back and state.has("post"):
		role = "camp"
	return {"site":site,"role":role,"point":Vector2(state.post[0],state.post[1]) if state.has("post") else Vector2.ZERO,
		"request":key,"code":code,"title":name+" / "+str(effort[0]),"step":mini(stage+1,size),
		"length":size,"label":label,"detail":detail,"pay":reward(int(state.danger),size)}


# A first visit cannot be repeated, so it counts even with another route pinned.
static func link(data, lantern: String) -> void:
	for key: String in data.changes:
		if not key.get_file().begins_with("request-"):
			continue
		var job := task(data,key)
		if job.get("code")=="link":
			var state: Dictionary = data.changes[key]
			state.lantern = lantern
			_advance(state,"link")


static func lantern_notice(data, lantern: String) -> String:
	var updates := []
	var waiting := false
	for key: String in data.changes:
		if not key.get_file().begins_with("request-"):
			continue
		var job := task(data,key)
		if not job:
			continue
		if job.code=="link":
			waiting = true
		elif data.changes[key].get("lantern")==lantern:
			var line: String = job.label if not job.code else job.title.get_slice(" / ",0)+" - "+job.label
			if data.changes.get(TRACK)==key:
				updates.push_front(line)
			else:
				updates.append(line)
	if waiting:
		return "Already linked. Find a gold lantern diamond."
	if updates:
		return "Linked  •  "+updates[0]+("  (+%d)"%(updates.size()-1) if updates.size()>1 else "")
	return ""


static func record(data, events: Array) -> bool:
	var key: String = data.changes.get(TRACK,"")
	if not key.get_file().begins_with("request-"):
		return false
	var current := task(data,key)
	if not current or current.role!="field" or current.code not in events:
		return false
	_advance(data.changes[key],current.code)
	return true


static func _advance(state: Dictionary, code: String) -> void:
	state.count += 1
	if state.count>=TYPES[code][2]:
		state.stage += 1
		state.count = 0


static func answer(data, site: String, role: String, danger: int, route: Array, post: Vector2) -> String:
	var key := id(site,role)
	var accepting: bool = not data.changes.has(key)
	if data.changes.has(key+"/paid"):
		return "You already helped us."
	if not data.changes.has(key):
		var state := {"role":role,"route":route.duplicate(),"danger":danger,"stage":0,"count":0}
		if post.is_finite():
			state.post = [post.x,post.y]
		data.changes[key] = state
	data.changes[TRACK] = key
	var current := task(data,key)
	if not accepting and COST.has(current.code):
		if not data.pay(COST[current.code]):
			return current.detail
		data.changes[key].stage += 1
		current = task(data,key)
	if current.code:
		var intro: String = EFFORTS[key.hash()%EFFORTS.size()][1]+" " if accepting else ""
		return intro+"Part %d of %d. "%[current.step,current.length]+current.detail
	var result: String = data.reward(key+"/paid",{"Coins":current.pay.Coins},current.pay.XP)
	if data.changes.has(key+"/paid"):
		data.changes.erase(TRACK)
		return EFFORTS[key.hash()%EFFORTS.size()][2]+" "+result
	return result
