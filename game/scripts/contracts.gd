extends RefCounted
## Each commission is reserved once per life, on meeting the client. Save the
## chosen record, so returning to town never rerolls the job or its progress.
const Requests := preload("res://scripts/requests.gd")
const Progression := preload("res://scripts/progression.gd")
const Catalog := preload("res://scripts/commissions.gd")
const People := preload("res://scripts/people.gd")
const POSTS := {"R":"runner","S":"scout","W":"miner","M":"medic","K":"nest","D":"day","N":"night"}
# Field actions can be performed anywhere while tracking a commission.
const ACTIONS := {
	"B":["Hunt beetle","Kill a forest beetle to secure the work site."],
	"F":["Hunt wolf","Hunt a forest wolf before the next shipment leaves."],
	"G":["Gather supplies","Gather a wild resource to sample the local soil."],
	"T":["Cut timber","Fell a tree to provide a fresh length of timber."],
	"H":["Gather herbs","Pick wild herbs for the field team."],
	"P":["Parry a hit","Demonstrate a timed parry against an enemy attack."],
	"A":["Axe strike","Land a damaging axe blow against a foe."],
	"C":["Land finisher","Damage a foe with the third strike of a timed combo."],
	"U":["Unarmed hit","Land a bare-handed blow. Store your weapons at the bank first."],
	"L":["Land thrust","Hit with the second strike of a timed combo."]
}
const CLIENTS := ["Nell","Orrin","Vale"]
const USED := "commissions/taken"


static func assign(data, site: String, job: int) -> int:
	var id := site+"/errand-"+str(job)
	var field := id+"/index"
	if data.changes.has(field):
		return int(data.changes[field])
	# Old accepted and completed errands keep their original sequence.
	if People.area(site)==Vector2i.ZERO or data.changes.has(id) or data.changes.has(id+"/paid"):
		return -1
	var used: Dictionary = data.changes.get(USED,{})
	var start := posmod(id.hash(),Catalog.LIST.size())
	for skip in Catalog.LIST.size():
		var index := (start+skip*73)%Catalog.LIST.size()
		if not used.has(str(index)):
			used[str(index)] = true
			data.changes[USED] = used
			data.changes[field] = index
			return index
	return -2


static func index_of(data, id: String) -> int:
	var index := int(data.changes.get(id+"/index",-1))
	return index if index>=0 and index<Catalog.LIST.size() else -1


static func reward(index: int, danger: int) -> Dictionary:
	var route: String = Catalog.LIST[index][Catalog.ROUTE]
	var difficulty := route.length()+int("K" in route)*3+int("N" in route or "D" in route)
	return {"Coins":Catalog.cost(index)+18+6*difficulty+clampi(danger,1,100)*4,
		"XP":Progression.quest(danger,difficulty)}


static func next(data, site: String, id: String, job: int, index: int) -> Dictionary:
	var row: Array = Catalog.LIST[index]
	var route: String = row[Catalog.ROUTE]
	var stage := int(data.changes.get(id+"/stage",0))
	if stage<0 or stage>route.length():
		return {}
	# A nest cleared before the request counts for all local witnesses.
	if stage<route.length() and route[stage]=="K" and data.changes.has(site+"/errand-1/nest"):
		stage+=1
	var done := stage==route.length()
	var code := "" if done else route[stage]
	var role: String = CLIENTS[job] if done else POSTS.get(code,"field")
	var point := Vector2.ZERO
	var title: String = row[Catalog.PRODUCT]
	var detail := ""
	var action := ""
	var label := ""
	if role=="field":
		label = ACTIONS[code][0]
		detail = ACTIONS[code][1]+" Track this order. Any sector counts."
	elif role=="nest":
		point = People.LAIR
		label = "Hunt Ashwing"
		detail = "Kill the diving Ashwing at the nest west of the lantern to clear the road for " + title.to_lower() + "."
	elif role in ["night","day"]:
		label = "Dusk vigil" if role=="night" else "Dawn watch"
		detail = "Rest at the lantern in this sector until %s. Watch for the signal for %s." % ["dusk" if role=="night" else "dawn",title.to_lower()]
	else:
		point = People.post(site,role)
		var name: String = People.profile(site,role).first
		label = "Find "+name
		if done:
			detail = "Return to %s in town and report what happened." % name
			action = "Give the final report."
		elif stage==route.length()-1:
			var held: bool = data.bag.get(title,0)>0
			detail = "Take %s to %s." % [title,name]
			if not held:
				detail += " At Materials select %s and trade for the finished item, or buy its recipe at the shop." % row[Catalog.MATERIAL]
			action = "Deliver " + title + "."
		else:
			var job_text: String = {"runner":"trace the shipment","scout":"check the road","miner":"inspect the damage","medic":"identify the casualties"}[role]
			detail = "Ask %s to %s for %s." % [name,job_text,title.to_lower()]
			action = "Can you %s?" % job_text
	return {"site":site,"job":job,"role":role,"point":point,"label":label,"detail":detail,
		"code":code,"index":index,"title":title,"step":stage+1,"action":action,"done":done,"delivery":stage==route.length()-1}


static func record(data, tracked: String, events: Array) -> bool:
	if Requests.record(data,events):
		return true
	var id: String = data.changes.get(tracked,"")
	if id.is_empty() or not data.changes.has(id) or data.changes.has(id+"/paid"):
		return false
	var index := index_of(data,id)
	if index<0:
		return false
	var task := next(data,id.get_base_dir(),id,id.right(1).to_int(),index)
	if task.get("role")!="field" or task.code not in events:
		return false
	data.changes[id+"/stage"] = task.step
	return true


static func vigil(data, site: String) -> String:
	var role := "day" if data.hour>=6 and data.hour<18 else "night"
	var reports := PackedStringArray()
	for job in 3:
		var id := site+"/errand-"+str(job)
		var index := index_of(data,id)
		if index<0 or not data.changes.has(id) or data.changes.has(id+"/paid"):
			continue
		var task := next(data,site,id,job,index)
		if task.get("role")==role:
			data.changes[id+"/stage"] = task.step
			reports.append(task.title)
	return "" if reports.is_empty() else "Signal seen    •    "+", ".join(reports)


static func advance(data, site: String, id: String, job: int, index: int, danger: int, tracked: String) -> String:
	if data.changes.has(id+"/paid"):
		return ""
	if not data.changes.has(id):
		data.changes[id] = danger
	else:
		var task := next(data,site,id,job,index)
		if task.is_empty():
			return ""
		if task.done:
			var pay := reward(index,int(data.changes[id]))
			var items := {"Coins":pay.Coins}
			if "K" in Catalog.LIST[index][Catalog.ROUTE]:
				items.Sunstones = 1
			var result: String = data.reward(id+"/paid",items,pay.XP)
			if not data.changes.has(id+"/paid"):
				return result
			if data.changes.get(tracked)==id:
				data.changes.erase(tracked)
			return Catalog.LIST[index][Catalog.OUTCOME]+" "+result
		if task.delivery and not data.pay({task.title:1}):
			return task.detail
		data.changes[id+"/stage"] = task.step
	data.changes[tracked] = id
	return next(data,site,id,job,index).detail
