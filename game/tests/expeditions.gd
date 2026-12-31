extends SceneTree
## Offline checks across the complete commission book, forage table and trail passes.
const Names := preload("res://scripts/sector_names.gd")
const Stock := preload("res://tests/stock_fixture.gd")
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
	_sector_names()
	_requests()
	_market()
	_bulk_sales()
	_rolls()
	_progression()
	_return_visit()
	_contracts()
	_paths()
	_new_paths()
	_salvage()
	_patterns()
	_equipment()
	_surfaces()
	_relief()
	_bridges()
	if not failed:
		print("PASS: 256 global odds, 248 distinct commissions and recipes, shop, vault, journal, vigil, nest, payout, 64 route seeds")
	quit(int(failed))


func _requests() -> void:
	const R := Errands.Requests
	var data := Journey.new()
	var site := "test:2,-7"
	data.open("user://test-expeditions/requests",1,true)
	check(Errands.bulletin(data,{"id":site})=="" and Errands.active(data).is_empty(),"New shrine search")
	var counts := {}
	for i in range(-40,41):
		var region := Vector2i(i,i-1)
		var address := "test:%d,%d"%[region.x,region.y]
		var points := Chunk.camps(address,region,Vector2.ZERO)
		counts[points.size()] = true
		check(points.size() in range(3,11) and points==Chunk.camps(address,region,Vector2.ZERO),"Camp count or instability")
		for p in points:
			check(not Chunk._wet(p) and Chunk.Passes.Discovery.region(Vector3.ZERO,region*800+Vector2i(400,400)+Vector2i(p))==region,"Camp outside safe sector")
		var route := R.plan(address,"wild0",100,false)
		check("fish" not in route and route==R.plan(address,"wild0",100,false),"Invalid plan")
		for code in route:
			check(route.count(code)==1,"Repeated step")
	check(counts.size()==8 and R.TYPES.size()==20,"Missing counts or objective types")
	var key := R.id(site,"wild0")
	var all := R.TYPES.keys()
	R.answer(data,site,"wild0",5,all,Vector2(-100,234))
	for i in all.size():
		var code: String = all[i]
		check(Errands.tracked(data).code==code and Errands.active(data).size()==1,"Wrong task")
		check(not R.record(data,["invalid"]),"Unrelated event")
		if R.COST.has(code):
			data.inventory.exchange({},R.COST[code])
			R.answer(data,site,"wild0",5,[],Vector2.INF)
		else:
			for n in R.TYPES[code][2]:
				check(R.record(data,[code]),"Event did not advance")
		if i==5:
			var fresh := Journey.new()
			check(data.save() and fresh.open(data.folder,1) and Errands.tracked(fresh)==Errands.tracked(data),"Request progress lost")
			data = fresh
	var pay := R.reward(5,20)
	check(data.bag.Coins==pay.Coins and data.changes.has(key+"/paid") and pay.XP>R.reward(5,19).XP,"Wrong payout")
	R.answer(data,site,"wild0",5,all,Vector2.ZERO)
	check(data.bag.Coins==pay.Coins and Errands.active(data).is_empty(),"Paid twice")
	data.restart_life()
	check(not data.changes.has(key),"Quest survived death")
	print("PASS: all 20 objective types, 3-10 camps, save, payout and death")


func _bulk_sales() -> void:
	var data := Journey.new()
	data.open("user://test-expeditions/bulk",1,true)
	var inv := data.inventory
	var large := 4_000_000_000
	check(inv.exchange({},{"Herbs":10,"Coins":50000}) and inv.exchange({},{"Herbs":large,"Coins":12}),"Large stack")
	check(inv.pack.count(null)==62 and inv.pack[0].count==large+10,"Split resources")
	Stock.fill(inv.pack)
	check(inv.exchange({},{"Herbs":15}) and inv.totals().Herbs==large+25,"Full bag pickup")
	inv.transfer(0,false)
	inv.exchange({},{"Herbs":12})
	inv.transfer(0,false)
	check(inv.vault[0].count==large+37 and inv.vault.count(null)==95,"Vault merge")
	check(data.save(),"Large stack save")
	var loadout := Journey.new()
	check(loadout.open(data.folder,1) and loadout.inventory.vault[0].count==large+37,"Vault precision")
	inv = loadout.inventory
	inv.transfer(0,true)
	for invalid in [-1,0,large+38]:
		inv.service(0,false,invalid)
	check(inv.totals().Herbs==large+37 and inv.totals().Coins==50012,"Invalid sale mutated stock")
	inv.service(0,false,37)
	check(inv.totals().Herbs==large and inv.totals().Coins==50086,"Partial sale")
	inv.service(0,false,large)
	check(inv.pack[0]==null and inv.totals().Coins==50086+2*large,"Sell all")
	var legacy := Inventory.new()
	legacy.pack[3] = {"kind":"Herbs","count":10}
	legacy.pack[4] = {"kind":"Herbs","count":6}
	legacy.vault[0] = {"kind":"Herbs","count":7}
	legacy.vault[2] = {"kind":"Herbs","count":10}
	var old := {"version":12,"pack":Inventory.snapshot(legacy.pack),"vault":Inventory.snapshot(legacy.vault),"weapon":{},"shield":{}}
	check(inv.restore(old) and inv.pack[3].count==16 and inv.pack[4]==null and inv.vault[0].count==17 and inv.vault[2]==null,"Old stacks not merged independently")
	inv.exchange({},{"Coins":Inventory.MAX_COUNT})
	inv.service(3,false,16)
	check(inv.totals().Herbs==16 and inv.totals().Coins==Inventory.MAX_COUNT,"Overflow consumed goods")
	if not failed:
		print("PASS: single stacks, old split stacks, full grids, vault, large sales and overflow")


func _sector_names() -> void:
	var hud := load("res://scripts/hud.gd")
	var wide_name := "Wumuwuwumum Heights"
	for dimensions in [Vector2i(148,13),Vector2i(155,13),Vector2i(176,14),Vector2i(165,15)]:
		var fitted: int = hud.fitted_size(wide_name, dimensions.x, dimensions.y)
		check(ThemeDB.fallback_font.get_string_size(wide_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x <= dimensions.x, "Place name runs past HUD")
	check(Names.at(Vector2i.ZERO) == "Bellmarch", "Changed the home sector")
	check(Names.from_site({"x":3.0, "y":0.0}) == "Cinderwake", "Campaign destination")
	check(Names.at(Vector2i(-1, 0)) == "Flint Edge", "Changed the west road")
	var seen := {}
	# Include the full local vocabulary, the transition to distant names, and
	# opposite corners beyond the range of 32-bit multiplication.
	var points := range(-100, 101)
	points.append_array([-1000000, -999999, 999999, 1000000])
	for y in points:
		for x in points:
			var point := Vector2i(x, y)
			var label := Names.at(point)
			check(label != "" and not label.contains(",") and label == Names.at(point), "Unstable sector name")
			check(not seen.has(label), "Duplicate sector name " + label)
			seen[label] = true
	if not failed:
		print("PASS: %d stable, unique sector names including world limits" % seen.size())


func _market() -> void:
	var market := Inventory.Market
	for size in [8,256]:
		var ends := market.table(size)
		check(ends[0]==50000000 and ends[-1]==100000000 and ends[-1]-ends[-2]==10000,"Rarity endpoints")
		for i in size:
			var w := market.weight(size,i)
			check(w>0 and (i==0 or w<market.weight(size,i-1)),"Rarity order")
			check(ends.bsearch(ends[i])==i and ends.bsearch(ends[i]-w+1)==i,"Ticket boundary")
	var data := Journey.new()
	data.open("user://test-expeditions/market",1,true)
	for i in 256:
		var stock := Journey.new()
		var name: String = Inventory.FORAGE[i]
		if i:
			check(stock.price(i)>stock.price(i-1) and market.material_price(i,true)>market.material_price(i-1,true),"Price inversion")
		check(stock.price(i)==roundi(300000000.0/market.weight(256,i)),"Wrong buy price")
		stock.inventory.exchange({},{"Coins":stock.price(i)})
		stock.order(i)
		check(stock.bag.get(name)==1 and stock.bag.Coins==0,"Bad purchase")
		var cell := stock.inventory.pack.find({"kind":name,"count":1})
		stock.inventory.service(cell,false)
		check(stock.bag.Coins==market.material_price(i,true),"Bad payout "+name)
		stock.order(i)
		check(not stock.bag.get(name) and stock.bag.Coins==market.material_price(i,true),"Short payment")
		if i>=8:
			var shop := Journey.new()
			var terms := Catalog.barter(i-8)
			shop.inventory.exchange({},terms)
			shop.barter(i)
			check(shop.bag.get(Catalog.product(i-8))==1 and not shop.bag.get(name) and shop.bag.Coins==0,"Bad barter")
	data.inventory.exchange({},{"Coins":data.price(255)})
	data.inventory.exchange({"Coins":1})
	var purse := data.inventory.pack.find_custom(func(slot):return slot is Dictionary and slot.kind=="Coins")
	data.inventory.transfer(purse,false)
	var restored := Journey.new()
	check(data.save() and restored.open(data.folder,1),"Coin purse failed reload")
	restored.inventory.transfer(0,true)
	restored.order(255)
	check(not restored.bag.get("Dawn crystal"),"One short accepted")
	restored.inventory.exchange({},{"Coins":1})
	restored.order(255)
	check(restored.bag.get("Dawn crystal")==1 and restored.bag.Coins==0,"Lost a coin on reload")
	print("Checked 256 buy and resale prices, trades and exact vault balances")


func _rolls() -> void:
	var inv := Inventory.new()
	check(inv.FORAGE.size()==256 and inv.materials.size()==248 and inv.products.size()==248,"Duplicate items")
	for i in [0,1,2,3,4,5,6,7,118,255]:
		print(inv.FORAGE[i]," ",inv.Market.odds(256,i)," ",Journey.price(i)," / ",inv.Market.material_price(i,true))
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


func _progression() -> void:
	var xp := Journey.Progression
	var data := Journey.new()
	check(xp.kill(1)==5 and xp.kill(1,true)==8 and xp.elite(1)==15,"Base encounter XP")
	check(xp.kill(0)==5 and xp.kill(10)>xp.kill(1),"Danger scaling")
	for i in 49:
		data.reward("foe"+str(i),{},xp.kill(1))
	check(data.level==1 and data.xp==245 and data.target_xp()==250,"Leveled too early")
	for item in Inventory.FORAGE + ["Sunstones","Wood"]:
		var pickup := Journey.new()
		pickup.xp = 249
		var text := pickup.collect("pickup",{item:1})
		check(pickup.changes.has("pickup") and pickup.level==1 and pickup.xp==249 and not text.contains("XP"),"Resource XP "+item)
	data.reward("last",{},xp.kill(1))
	check(data.level==2 and data.xp==0 and data.target_xp()==400,"50 kills must reach level 2")
	var site := "test:0,0"
	data = Journey.new()
	data.trade(site,1)
	check(data.bounty(site)==0,"Trading accepted a bounty")
	data.wolf_bounty(site,1)
	data.changes[site+"/fang"] = true
	Stock.fill(data.inventory.pack)
	data.wolf_bounty(site,1)
	check(data.xp==0 and data.bounty(site)==2,"Premature bounty XP")
	data.inventory.discard(0)
	data.inventory.discard(1)
	var receipt := data.wolf_bounty(site,1)
	data.wolf_bounty(site,1)
	check(data.level==2 and data.xp==0 and receipt.contains("+250 XP"),"Bounty should pay once")
	data = Journey.new()
	Errands.advance(data,site,"Vale",1)
	Errands.advance(data,site,"Vale",1)
	check(data.xp==0 and Errands.reward(2,1).XP==50*xp.kill(1),"Wick order prepayment or price")
	data.inventory.exchange({},{"Lamp wick":1})
	Errands.advance(data,site,"Vale",9)
	Errands.advance(data,site,"Vale",9)
	check(data.level==2 and data.xp==0,"Wick must pay the original offer once")
	check(Errands.reward(0,1).XP==350 and Errands.reward(1,1).XP==550,"Starter quest complexity")
	check(xp.quest(30)==50*xp.kill(30) and xp.warden(2,4)>xp.warden(2,3),"Quest scaling")
	data.level = data.MAX_LEVEL-1
	var large_reward := xp.quest(data.MAX_LEVEL,15)
	var remaining := large_reward-data.target_xp()
	data.experience({},large_reward)
	check(data.level==data.MAX_LEVEL and data.xp==remaining,"Overflow into last level")
	data.experience({},xp.quest(data.MAX_LEVEL,15))
	check(data.level==data.MAX_LEVEL and data.xp==data.target_xp()-1,"Max level overflow")
	if not failed:
		print("PASS: 50 kills, zero pickup XP, full-bag retry, quest complexity and cap")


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
					data.inventory.exchange({},{"Coins":Journey.price(n+8)})
					data.order(n+8)
					check(data.bag.Coins==0 and data.bag.get(row[0])==1,"Purchase failed "+str(n))
					var other: Dictionary = Catalog.payment(n)
					other.erase(row[0])
					check(data.inventory.exchange({},other),"Component failed")
					check(not data.book.learned.has(n+7),"Commission taught a recipe")
					data.inventory.exchange({},{"Coins":Journey.plan_price(n+7)})
					data.buy_plan(n+7)
					data.craft(n+7)
					check(data.bag.get(row[1])==1 and not data.bag.has(row[0]),"Recipe failed "+str(n))
					var slot := data.inventory.pack.find({"kind":row[1],"count":1})
					check(slot>=0 and data.inventory.quote(slot,false)>0,"Sale price missing")
					data.inventory.transfer(slot,false)
					var archive := {"version":7,"pack":Inventory.snapshot(data.inventory.pack),"vault":Inventory.snapshot(data.inventory.vault),"equipped":-1}
					check(data.inventory.restore(archive),"Cannot reload goods")
					data.inventory.transfer(0,true)
				Errands.advance(data,site,person,2)
		var payment := Book.reward(n,2)
		var points := int(payment.XP)
		var route: String = row[Catalog.ROUTE]
		var complexity := route.length()+3*int("K" in route)+int("N" in route or "D" in route)
		check(points==6*(40+10*complexity),"Wrong XP for "+route)
		check(data.changes.has(id+"/paid") and data.bag.Coins==payment.Coins and not data.bag.has(row[1]),"Payment failed "+str(n))
		Errands.advance(data,site,role,2)
		check(data.bag.Coins==payment.Coins and Errands.active(data).is_empty(),"Double payment")
		check(Journey.Progression.cost(1,data.level-1)+data.xp==points,"Commission XP paid incorrectly")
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
				check(not chunk.passes.obstructed(point,0.8) and chunk.water(point)==Chunk._wet(point,2.4,1.),"Closed road "+str(point))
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


func _new_paths() -> void:
	var chunk := Chunk.new()
	var min_radius := INF
	var max_radius := 0.0
	var total := 0
	for i in 32:
		var seed_text := "road%d" % i
		var area := Vector2i(i-12,0)
		var tiles := {}
		chunk.passes = Chunk.Passes.new(seed_text,Vector2.ZERO,true,area)
		for vertical in [false,true]:
			var previous := 0.0
			for t in range(-800,801):
				var a := t*0.5
				var bend := chunk.road(a,vertical)
				var p := Vector2(bend,a) if vertical else Vector2(a,bend)
				var base := ((p+Vector2.ONE*400)/32).floor()*32-Vector2.ONE*400
				if not tiles.has(base):
					tiles[base] = Chunk.Passes.new(seed_text,base,true,area)
					for r in tiles[base].radii:
						min_radius = minf(r,min_radius)
						max_radius = maxf(r,max_radius)
						total += 1
				chunk.passes = tiles[base]
				check(not chunk.passes.obstructed(p,1.0) and chunk.water(p)==Chunk._wet(p,2.4,1.),"Impassable bend "+str(p))
				check(absf(previous-bend)<1.5,"New road jumped")
				if t%100==0:
					check(absf(bend)<0.001,"New trail misses post")
				previous = bend
	check(min_radius<2.5 and max_radius>20 and total>100,"Outcrops lack variation")
	var a := Vector2i(1,0)
	var b := Vector2i(2,0)
	var walls := {a:{"traversal":{"policy":"mountain-passes-v1","obstacles":["north","east","south"]}},
		b:{"traversal":{"policy":"mountain-passes-v1","obstacles":["west"]}}}
	check(Chunk.Passes.exits(a,walls)=="W" and Chunk.Passes.sealed(b,a,walls),"West-only approach")
	var regions := Chunk.Terrain.Regions.new()
	var samples := 0
	for x in range(1450,1751):
		var at := Vector2i(x,400)
		var block := Chunk.Passes.Discovery.coordinate(Vector3.ZERO,at)
		var left := Chunk.Passes.Discovery.region(Vector3.LEFT,at)
		var right := Chunk.Passes.Discovery.region(Vector3.RIGHT,at)
		if left==right:
			continue
		var start := Vector2i((Vector2(at)/32).floor())*32
		var base := Vector2(start-block*800-Vector2i(400,400))
		regions.prepare(start,walls[block],walls)
		var ridge := Chunk.Passes.new("test",base,true,block)
		ridge.borders(base,block,regions,walls)
		check(ridge.obstructed(base+Vector2(at-start)),"Missing visible Voronoi wall")
		samples += 1
	check(samples==2,"Wrong edge tested")
	walls[b].traversal.policy = "mountain-passes-v2"
	check(Chunk.Passes.sealed(a,b,walls),"Missing shared v1/v2 ridge")
	walls[b].traversal.obstacles.clear()
	check(not Chunk.Passes.sealed(a,b,walls) and not Chunk.Passes.sealed(b,a,walls),"Mixed generation bypass blocked")
	walls[b].traversal.policy = "open-ground-v1"
	check(not Chunk.Passes.sealed(a,b,walls),"Closed old trail")
	chunk.free()
	if not failed:
		print("PASS: 32 winding layouts, quest landings, varied peaks, west-only pass and shared wall")


func _salvage() -> void:
	var data := Journey.new()
	var hide := {"Wolf pelt":2}
	check(data.inventory.exchange({},hide),"Missing wolf trophy")
	Stock.fill(data.inventory.pack)
	data.consume("Wolf pelt")
	check(data.bag.get("Wolf pelt")==2 and data.bag.Fangs==0,"Lost a trophy with no free cell")
	data.inventory.discard(1)
	data.consume("Wolf pelt")
	check(data.bag.get("Wolf pelt")==1 and data.bag.Fangs==1,"Wrong trophy salvage amount")
	data.consume("Wolf pelt")
	check(not data.bag.has("Wolf pelt") and data.bag.Fangs==2,"Failed to stack salvaged fangs")


func _patterns() -> void:
	var book := Journey.Patterns
	var data := Journey.new()
	data.open("user://test-expeditions/patterns",1,true)
	check(data.book.learned.is_empty() and data.book.fields().is_empty(),"Starting recipes")
	data.inventory.exchange({},{"Herbs":1,"Flax":1})
	data.craft(1)
	check(data.bag.Herbs==1 and data.bag.Flax==1 and not data.bag.get("Bandage"),"Crafted before discovery")
	var blade := Inventory.new(true)
	blade.held().grade = 2
	blade.exchange({},Inventory.Crystals.COST[0])
	Inventory.Crystals.change(blade,0)
	check(not blade.held().has("sockets") and blade.totals().Iron==1,"Crafted unknown crystal")
	data.collect("test/cache",{"Coins":1})
	data.collect("test/cache",{"Coins":1})
	data.reward("test/foe",{},5)
	check(data.bag.Coins==1 and data.book.learned.is_empty(),"Free recipe or repeat chest")
	data.buy_plan(1)
	check(data.bag.Coins==1 and data.book.learned.is_empty(),"Unaffordable plan")
	data.inventory.exchange({},{"Coins":10})
	data.buy_plan(1)
	data.buy_plan(1)
	data.buy_plan(301)
	check(data.bag.Coins==11-Journey.plan_price(1) and data.book.learned.size()==1,"Duplicate charge or invalid plan")
	for id in book.END:
		check((Journey.plan_price(id)>0)==book.valid_id(id),"Missing shop price for "+str(id))
	var names := {}
	var costs := {}
	for id in range(book.FIRST,book.END):
		var slot := book.slot_of(id)
		var cost := book.cost(id)
		var title := book.title(id)
		check(not names.has(title) and not costs.has(str(cost)),"Repeated armor "+title)
		names[title] = true
		costs[str(cost)] = true
		var low := book.stats(id,0)
		var high := book.stats(id,7)
		check(low.count(0)==5-book.COUNT[id%8],"Wrong number of bonuses")
		for stat in 5:
			check(high[stat]==low[stat]*2,"Invalid quality scaling")
			if id%8==7:
				check(low[stat]>=20,"Weak Eternal armor")
		check(data.inventory.exchange({},cost),"Unobtainable ingredient "+title)
		if not data.book.learned.has(id):
			var before := data.bag
			data.tailor(slot,id,true)
			check(before==data.bag,"Paid for unknown pattern")
		data.discover(id,false)
		var previous := data.equipment(2+slot)
		data.tailor(slot,id,true)
		if previous:
			var stored := data.inventory.pack.find(previous)
			check(stored>=0,"Craft replacement destroyed the previous piece")
			if stored>=0:
				data.inventory.discard(stored)
		check(data.equipped_name(slot)==title,"Did not equip "+title)
		check(data.book.fitted[str(slot)][0]==id,"Lost pattern")
	check(data.max_health()>=500 and data.max_stamina()>=400 and data.power()>=108 and data.defense()>=100 and data.pace()>=2,"Inactive gear stats")
	check(data.health==data.max_health() and data.stamina==data.max_stamina(),"Gear resource limits")
	var restored := Journey.new()
	check(data.save() and restored.open(data.folder,1) and restored.book.totals==data.book.totals and restored.book.fitted==data.book.fitted,"Gear rerolled on reload")
	check(not Journey.Patterns.new().restore({"known":[400],"gear":{"0":[400,8]}}),"Invalid quality accepted")
	restored.restart_life()
	check(restored.book.fitted.is_empty() and restored.max_health()==100 and restored.defense()==0 and restored.book.learned==data.book.learned,"Death changed knowledge or kept armor")
	if not failed:
		print("PASS: 320 distinct armor crafts, recipe locks, five bonuses, save, death and invalid quality")


func _equipment() -> void:
	var data := Journey.new()
	data.open("user://test-expeditions/gear",1,true)
	var inv := data.inventory
	var sword := Inventory.roll("hand",3,true)
	var shield := {"kind":"Shield","defense":11}
	inv.exchange({}, {}, sword)
	inv.exchange({}, {}, shield)
	for item in [sword,shield]:
		data.equip_cell(inv.pack.find(item)+8)
	check(inv.held()==sword and inv.shield==shield and inv.pack.count(null)==64,"Hands filled bag")
	var worn := []
	for i in 5:
		var id := 0 if i==1 else Journey.Patterns.FIRST+i*64+7
		data.discover(id,false)
		inv.exchange({},data.ARMOR[i][2] if id==0 else Journey.Patterns.cost(id))
		data.tailor(i,id)
		if i==1:
			inv.exchange({},{"Coins":20,"Fangs":2})
			data.trade("smith",4)
		worn.append(data.equipment(i+2))
	var stats := data.book.totals.duplicate()
	check(inv.pack.count(null)==64 and worn[1].reinforced,"Worn armor filled bag")
	for i in 5:
		data.take_off(i+2)
	check(inv.pack.count(null)==50 and data.armor_defense()==0,"Armor occupied wrong footprint or gave stored bonus")
	inv.organize(false)
	for item in worn:
		inv.transfer(inv.pack.find(item)+1,false)
	check(inv.vault.count(null)==82 and data.save(),"Stored armor footprint")
	var loadout := Journey.new()
	check(loadout.open(data.folder,1) and loadout.inventory.held()==sword and loadout.inventory.shield==shield,"Hand save lost stats")
	loadout.restart_life()
	inv = loadout.inventory
	check(not inv.weapon and not inv.shield and inv.vault.count(null)==82,"Death kept hands or lost banked gear")
	for item in worn:
		inv.transfer(inv.vault.find(item)+1,true)
		loadout.equip_cell(inv.pack.find(item)+1)
	check(loadout.book.totals==stats and loadout.reinforced and inv.pack.count(null)==64,"Vault rerolled or weakened gear")
	inv.exchange({},{"Wood":1260,"Shells":20})
	Stock.fill(inv.pack)
	var before := loadout.bag
	loadout.take_off(3)
	loadout.tailor(1,0,true)
	check(loadout.reinforced and before==loadout.bag,"Failed swap consumed gear or payment")
	# Direct deposits work with a full pack. A full vault leaves gear equipped.
	var vest := loadout.equipment(3)
	loadout.take_off(3,true)
	check(not loadout.armored and inv.vault[0]==vest and inv.pack.count(null)==0,"Direct deposit used pack space")
	var hat := loadout.equipment(2)
	Stock.fill(inv.vault)
	loadout.take_off(2,true)
	check(loadout.equipment(2)==hat and loadout.book.totals==stats and inv.vault[0]==vest,"Full vault removed gear or stats")
	var legacy := Inventory.new(true)
	legacy.stow_hand(0)
	legacy.exchange({},{},shield)
	legacy.exchange({},{},{"kind":"Shield","defense":2})
	var old := {"version":9,"pack":Inventory.snapshot(legacy.pack),"vault":Inventory.snapshot(legacy.vault),"equipped":0}
	check(inv.restore(old) and inv.held().kind=="Sword" and inv.shield==shield and inv.pack.count(null)==56,"Old equipment migration")
	var full := Inventory.new(true)
	full.cycle()
	Stock.fill(full.pack)
	var original := full.pack.duplicate(true)
	check(not full.cycle() and full.pack==original and full.held().kind=="Axe","Lost larger weapon during swap")
	if not failed:
		print("PASS: seven equipment slots, armor footprints, v9 migration, full-bag swaps, vault and death")


func _bridges() -> void:
	var tile := Chunk.new()
	tile.paint = ShaderMaterial.new()
	tile.paint.shader = preload("res://assets/paint.gdshader")
	tile.area = Vector2i(-1,-1)
	var pool := Vector2(-45,-44)
	var lane := Chunk.pool_span(pool,"E0")
	tile.changes = {tile.pool_key(pool):{"E0":true},tile.bridge_key(400):true}
	for base in [Vector2(-80,-48),Vector2(-48,-48)]:
		tile.base = base
		tile.refresh_bridges()
		check(tile.decks.has(lane) and tile.timber.mesh.get_surface_count()==1,"Missing pond mesh across negative chunk seam")
		check(not tile.water(pool) and tile.water(pool+Vector2.DOWN*2),"Pond deck bounds")
	for y in [399,-401]:
		tile.area.y = -1 if y==399 else 0
		tile.base = Vector2(16,368 if y==399 else -400)
		tile.refresh_bridges()
		var p := Vector2(19,y+1)
		check(tile.on_bridge(p) and is_equal_approx(Chunk.rise(tile.decks[0],p),Chunk.rise(Chunk.river_span(400),Vector2(19,400))),"River arch seam")
	tile.free()


func _relief() -> void:
	var tile := Chunk.new()
	var recipe := {"coordinate":{"x":0,"y":0},"terrain":{"biome":0.0,"radius":1600,
		"sites":[{"x":400,"y":400,"elevation":2.0,"biome":"meadow"}]}}
	var fields := []
	for key in [Vector2i(12,12),Vector2i(13,12),Vector2i(24,12),Vector2i(25,12)]:
		var field := Chunk.Terrain.new(key,recipe)
		var base := Vector2(posmod(key.x*32,800)-400,-16)
		tile.passes = Chunk.Passes.new(str(key.x/25),base,true)
		var surface := field.mesh(tile.road,tile.passes,3)
		fields.append(field)
		var arrays := surface.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0,indices.size(),51):
			var q := (v[indices[i]]+v[indices[i+1]]+v[indices[i+2]])/3.
			check(absf(q.y-field.at(q.x,-q.z).w)<.0001,"Feet miss a rendered triangle")
		if key.x==12:
			var road := tile.road(-10.,true)
			var center := field.at(16+road,6).w
			var shoulder := field.at(20+road,6).w
			check(is_equal_approx(shoulder-center,.16),"Wrong road depth")
			check(is_equal_approx(field.at(10,22.4).w,center),"Town lane is floating")
			var last := center
			for j in 40:
				var h := field.at(16+road+j*.1,6).w
				check(h>=last-.0001 and h-last<.017,"Cliff on path")
				last = h
	for i in [0,2]:
		for j in 129:
			var y := j*.25
			check(is_equal_approx(fields[i].at(32,y).w,fields[i+1].at(0,y).w),"Split seam at "+str(y))
	tile.free()
	if not failed: print("PASS: 16 cm road, town lane, triangle grounding, chunk and sector height seams")


func _surfaces() -> void:
	var regions := Chunk.Terrain.Regions.new()
	for color in regions.colors:
		var variants := {}
		for i in 3:
			var crown := regions.canopy(color,i)
			var difference := absf(wrapf(crown.h-color.h,-0.5,0.5))
			check(difference>0.035 and difference<0.1,"Unrelated canopy hue")
			variants[crown.to_html()] = true
		check(variants.size()==3,"Repeated canopy")
	var tile := Chunk.new()
	tile.passes = Chunk.Passes.new("hot",Vector2.ZERO)
	var recipe := {"coordinate":{"x":0,"y":0},"terrain":{"biome":5.0,"radius":900,
		"sites":[{"x":400,"y":400,"elevation":0,"biome":"meadow"}]}}
	tile.field = Chunk.Terrain.new(Vector2i(16,16),recipe)
	tile.base = Vector2(112,112)
	var hot := 0
	for x in 32:
		for y in 32:
			var p := Vector2(x+0.3,y+0.72)
			if tile.footing(p).y>0:
				hot+=1
				check(not tile.water(p+tile.base),"Hot water")
	check(hot>100 and hot<640,"Missing cool or hot areas")
	for t in range(-400,401):
		var pos := Vector2(t,tile.road(t,false))
		check(tile.footing(pos.posmod(32)).x==0,"Unexpected ice")
		check(tile.heat(pos,1.0,tile._path(pos))<0,"Hot path")
		check(tile.heat(Vector2(t%25,9),1.0,9)<0,"Hot town")
	var actor := preload("res://scripts/player.gd").new()
	actor.journey = Journey.new()
	for i in 59:
		actor.terrain_tick(1.0/60,Vector2.DOWN)
	check(actor.journey.health==100,"Heat warning too short")
	actor.terrain_tick(1.0/60,Vector2.DOWN)
	check(actor.journey.health==88 and actor.burning,"First heat tick")
	for i in 45:
		actor.terrain_tick(1.0/60,Vector2.DOWN)
	check(actor.journey.health==76,"Heat repeat timing")
	actor.terrain_tick(0.2,Vector2.ZERO)
	check(not actor.burning and actor.heat_time==0,"Heat followed player")
	recipe.terrain.biome = 3.0
	tile.field = Chunk.Terrain.new(Vector2i(16,16),recipe)
	var ice := tile.footing(Vector2(14,18))
	check(ice==Vector2.RIGHT,"Ice surface mask")
	actor.terrain_tick(0.1,ice)
	var run := Vector3.RIGHT*actor.SPEED
	for i in 30:
		actor.ground_velocity(run,1.0/60)
	check(actor.ground_velocity(-run,0.1).x>0,"Instant reversal on ice")
	check(actor.ground_velocity(Vector3.ZERO,0.1).x>0,"Instant stop on ice")
	check(actor.ground_velocity(Vector3.ZERO,0.6).is_zero_approx(),"Unbounded slide")
	actor.terrain_tick(0.01,Vector2.ZERO)
	check(actor.ground_velocity(run,0.01)==run and actor.ground_velocity(-run,0.01)==-run,"Slippery grass")
	actor.free()
	tile.free()
	print("PASS: all 64 canopy palettes, safe and hot lava, heat timing, ice steering and braking")
