extends SceneTree
## Offline checks across the complete commission book, forage table and trail passes.
const Journey := preload("res://scripts/journey.gd")
const Inventory := Journey.Inventory
const Errands := preload("res://scripts/errands.gd")
const Book := Errands.Contracts
const Catalog := Book.Catalog
const Chunk := preload("res://scripts/world_chunk.gd")
var failed := false


func check(ok: bool, cause: String) -> void:
	if not ok and not failed:
		push_error(cause)
		failed = true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_rolls()
	_return_visit()
	_contracts()
	_paths()
	if not failed:
		print("PASS: 256 global odds, 248 distinct commissions and recipes, shop, vault, journal, vigil, nest, payout, 64 route seeds")
	quit(int(failed))


func _rolls() -> void:
	var inv := Inventory.new()
	check(inv.FORAGE.size()==256 and inv.materials.size()==248 and inv.products.size()==248,"Duplicate items")
	var bits := PackedByteArray()
	bits.resize(31)
	check(inv.rare_forage(bits)=="","A miss must stay empty")
	for i in 248:
		bits[i/8] = 1<<(i%8)
		var kind: String = inv.rare_forage(bits)
		check(kind==inv.FORAGE[i+8] and kind==Catalog.LIST[i][0],"Wrong probability at rank %d" % (i+9))
		bits[i/8] = 0
	var old := Journey.new()
	old.changes["old:2,3/errand-0"] = 1
	check(Book.assign(old,"old:2,3",0)==-1 and Errands.task(old,"old:2,3",0).role=="runner","Changed accepted legacy job")
	old.trade("old:2,3",1)
	check(not old.changes.has("old:2,3/hunt") and old.bag.Sunstones==0,"Paid without goods")
	old.inventory.exchange({},{"Fangs":2,"Shells":1})
	old.trade("old:2,3",1)
	check(old.bag.Sunstones==1 and old.bag.Fangs==0 and old.bag.Shells==0,"Trade failed")
	old.changes["old:2,3/hunt"]=true
	check(not old.barters("old:2,3"),"Removed an accepted bounty")


func _return_visit() -> void:
	var data := Journey.new()
	var site := "test:-3,4"
	data.open("user://test-expeditions/return-visit",1,true)
	Errands.advance(data,site,"Nell",3)
	var order := Errands.tracked(data)
	check(not order.is_empty() and order.has("index"),"Missing order")
	data.changes[Errands.key(site,0)+"/stage"]=1
	var step := Errands.tracked(data)
	var resume := Journey.new()
	check(data.save() and resume.open(data.folder,1),"Unable to restore commission save")
	var restored := Errands.tracked(resume)
	check(restored.title==order.title and restored.step==step.step and restored.role==step.role,"Lost order progress")
	check(Book.assign(resume,site,0)==order.index and Book.assign(resume,"test:7,2",1)!=order.index,"Lost reservations")


func _contracts() -> void:
	var sample := Journey.new()
	var seen := {}
	var texts := {}
	var routes := {}
	for i in 248:
		var site := "test:%d,2" % (i/3+1)
		var job := i%3
		var id := Errands.key(site,job)
		var n := Book.assign(sample,site,job)
		check(n>=0 and not seen.has(n) and Book.assign(sample,site,job)==n,"Repeated job at "+site)
		var row: Array = Catalog.LIST[n]
		check(not texts.has(row[2]) and not texts.has(row[4]),"Duplicate story "+str(n))
		check(not routes.has(row[3]),"Duplicate field sequence")
		routes[row[3]]=true
		texts[row[2]]=true
		texts[row[4]]=true
		seen[n]=true
		var data := Journey.new()
		data.changes[id+"/index"] = n
		var role: String = Book.CLIENTS[job]
		check(Errands.option(data,site,role,2).label.contains(row[1]),"Missing offer")
		Errands.advance(data,site,role,2)
		check(Errands.active(data).size()==1,"Active job missing")
		for turn in 10:
			var objective := Errands.tracked(data)
			if not objective:
				break
			var person: String = objective.role
			if person=="field":
				check(not Book.record(data,Errands.TRACK,["wrong"]),"Accepted wrong field action")
				check(Book.record(data,Errands.TRACK,[objective.code]),"Ignored field action")
			elif person=="nest":
				data.changes[site+"/errand-1/nest"]=true
			elif person in ["night","day"]:
				data.hour = 20 if person=="night" else 8
				check(not Book.vigil(data,site).is_empty(),"Missed signal")
			else:
				if objective.delivery:
					Errands.advance(data,site,person,2)
					check(Errands.tracked(data).step==objective.step,"Skipped delivery")
					data.inventory.exchange({},{"Coins":Catalog.cost(n)})
					data.order(n+8)
					check(data.bag.Coins==0 and data.bag.get(row[0])==1,"Purchase failed "+str(n))
					var other: Dictionary = Catalog.payment(n)
					other.erase(row[0])
					check(data.inventory.exchange({},other),"Component failed")
					data.craft(n+7)
					check(data.bag.get(row[1])==1 and not data.bag.has(row[0]),"Recipe failed "+str(n))
					var slot := data.inventory.pack.find({"kind":row[1],"count":1})
					check(slot>=0 and data.inventory.quote(slot,false)>0,"Sale price missing")
					data.inventory.transfer(slot,false)
					var archive := {"version":7,"pack":Inventory.snapshot(data.inventory.pack),"vault":Inventory.snapshot(data.inventory.vault),"equipped":0}
					check(data.inventory.restore(archive),"Cannot reload goods")
					data.inventory.transfer(0,true)
				Errands.advance(data,site,person,2)
		var payment := Book.reward(n,2)
		check(data.changes.has(id+"/paid") and data.bag.Coins==payment.Coins and not data.bag.has(row[1]),"Payment failed "+str(n))
		Errands.advance(data,site,role,2)
		check(data.bag.Coins==payment.Coins and Errands.active(data).is_empty(),"Double payment")
	check(Book.assign(sample,"test:100,-2",1)==-2,"Recycled the deck")


func _paths() -> void:
	var chunk := Chunk.new()
	for i in 64:
		chunk.bend = i%17-8
		var seed_text := "route%d" % i
		for vertical in [false,true]:
			var tiles := {}
			var previous := 0.0
			for t in range(-800,801):
				var axis := t*0.5
				if not chunk.passes:
					chunk.passes = Chunk.Passes.new(seed_text,Vector2.ZERO)
				var d := chunk.road(axis,vertical)
				var point := Vector2(d,axis) if vertical else Vector2(axis,d)
				var base := ((point+Vector2.ONE*400)/32).floor()*32-Vector2.ONE*400
				if not tiles.has(base):
					tiles[base]=Chunk.Passes.new(seed_text,base)
				chunk.passes=tiles[base]
				check(not chunk.passes.obstructed(point,0.8) and not chunk.water(point),"Closed road "+str(point))
				check(absf(previous-d)<2.6,"Discontinuous pass "+str(point))
				if absi(t) in [200,300,400,500,600,800]:
					check(absf(d)<0.001,"Blocked post "+str(point))
				previous=d
			for anchor in Chunk.Passes.CENTERS:
				var center := Vector2(0,anchor) if vertical else Vector2(anchor,0)
				var pass_data := Chunk.Passes.new(seed_text,center-Vector2.ONE*16)
				check(pass_data.obstructed(center),"Straight shortcut through outcrop")
			chunk.passes = null
	chunk.free()
