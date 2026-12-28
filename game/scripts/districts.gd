extends RefCounted
## Frontier v7 fixed footprints. These are also checked when loading an offline save.
const People := preload("res://scripts/people.gd")
const LOTS := [[-15,10],[-24,10],[-15,20],[-24,20],[-33,10],[-33,20],[-7,16],[-7,26],[-24,30],[-34,30]]
const PLANS := {
	"farm":[0,2,6], "fishery":[6,7], "mine":[4,1,0,6], "fort":[0,1,4,5,9,8,2],
	"market":[0,1,4,5,9,8,7,6,2], "abbey":[3,5,8,1,2], "refuge":[0,1,2,3,4,5],
	"outlaws":[4,3,8], "ghost":[0,5,7,8], "college":[0,1,4,5,3,2]
}
const STOPS := [[-48,8],[8,48],[-8,-48],[48,-8],[-110,8],[8,-110],[110,8],[-8,110],
	[-218,8],[8,218],[218,-8],[-8,-218],[-311,-8],[-8,311],[311,8],[8,-311]]
const SERVICES := {
	"farm":["Granary","Flax",4], "fishery":["Smokehouse","Salt",5], "mine":["Foundry","Iron",5],
	"fort":["Armory","Repair kit",2], "market":["Exchange","Coins",60], "abbey":["Hospice","Tonic",3],
	"refuge":["Relief tent","Bandage",3], "outlaws":["Black market","Sunstones",1],
	"ghost":["Lost reliquary","Moonstone",2], "college":["Archive","Quartz",4]
}
const SITES := {
	"herd":["Wild pasture","canvas","Ram fleece"], "hunters":["Hunter’s blind","canvas","Wolf pelt"],
	"oasis":["Oasis","dial","Tonic"], "lost":["Frozen traveler","canvas","Quartz"],
	"ferry":["Ferry landing","wagon","River perch"], "kiln":["Glass furnace","bell","Sunstones"],
	"library":["Sunken library","lintel","Lamp wick"], "quarry":["Old mine","lintel","Iron"],
	"camp":["Wayfarers","canvas","Berries"], "caravan":["Stranded trader","wagon","Coins"],
	"battlefield":["Broken standard","bell","Iron"], "grave":["Unmarked grave","dial","Flax"],
	"observatory":["Star clock","dial","Quartz"], "wreck":["Wrecked wagon","wagon","Repair kit"],
	"shrine":["Healing spring","lintel","Tonic"], "vault":["Sealed treasury","lintel","Moonstone"],
	"habitat0":["Shepherd’s fold","canvas","Flax"], "habitat1":["Hidden glade","dial","Resin"],
	"habitat2":["Buried temple","lintel","Sunstones"], "habitat3":["Frozen chapel","bell","Quartz"],
	"habitat4":["Keeper’s causeway","wagon","Salt"], "habitat5":["Basalt forge","bell","Iron"],
	"habitat6":["Secret chamber","lintel","Moonstone"], "habitat7":["Mining tunnel","lintel","Iron"]
}


static func validate(r: Dictionary) -> bool:
	var seen := {}
	var town := ""
	var coord: Variant = r.get("coordinate")
	if not coord is Dictionary or not coord.has_all(["x","y"]):
		return false
	var home: bool = coord.x == 0 and coord.y == 0
	var lots := []
	var stops := {}
	for f in r.features:
		if not f is Dictionary or not f.get("key") is String or seen.has(f.key) or not f.has_all(["kind","x","y"]):
			return false
		seen[f.key] = true
		var point := []
		match f.kind:
			"district":
				if town or not PLANS.has(f.key):
					return false
				town = f.key
				point = [-14,30]
			"cottage":
				var i := str(f.key).trim_prefix("house-").to_int()
				if i<0 or i>=LOTS.size() or f.key!="house-%d"%i:
					return false
				lots.append(i)
				point = LOTS[i]
			"discovery":
				var kind := str(f.key).get_slice("-",0)
				var i := str(f.key).get_slice("-",1).to_int()
				if not SITES.has(kind) or stops.has(i) or i<0 or i>=STOPS.size() or f.key!=kind+"-%d"%i:
					return false
				stops[i] = true
				point = STOPS[i]
			_:
				var row: Array = {"mira":["merchant",-5,0],"fang":["wolf",-28,-6],
					"sunstone":["relic",11,25],"bank":["bank",6,-3]}.get(f.key,[])
				if not row or row[0]!=f.kind:
					return false
				point = row.slice(1)
		if f.x!=400+point[0] or f.y!=400+point[1]:
			return false
	if stops.size()!=STOPS.size() or (home and (town!="farm" or not seen.has("caravan-0"))):
		return false
	if seen.has("bank")!=(home or town in ["market","fort","college"]):
		return false
	if town:
		return lots==PLANS[town] and seen.has_all(["mira","fang"]) and r.get("npcs")==People.ROLES and r.get("quests")==["wolf-bounty","satchel","patrol","lamp-wick"]
	return not lots and not seen.has("mira") and not seen.has("fang") and r.get("npcs")==["scout"] and r.get("quests")==[]


static func marker(c, p: Vector2, mesh: String, title: String, key: String, kind: String) -> Node3D:
	var obj: Node3D = c._downloaded(c.fauna.hours[mesh],p-c.base)
	c._interactive(obj,title,key)
	obj.set_meta("hours",kind)
	c._glow(obj,Vector3.UP*2.5)
	return obj


static func traveler(c, p: Vector2, title: String, kind: String, face: int) -> void:
	if not c._owns(p):
		return
	var npc := Node3D.new()
	npc.add_child(People.part("Face%02d"%face,c.paint))
	var v: Vector2 = p-c.base
	npc.position = Vector3(v.x,c.field.at(v.x,v.y).w,-v.y)
	npc.rotation.y = PI/4
	c.add_child(npc)
	c._interactive(npc,title,"hours/"+kind)
	npc.set_meta("hours",kind)
	var tag := Label3D.new()
	tag.text = title
	tag.modulate = Color("8dfbf3")
	tag.pixel_size = .055
	tag.font_size = 16
	tag.position.y = 2.9
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	npc.add_child(tag)


static func populate(c, features: Array) -> void:
	var state: Dictionary = c.changes
	var act := int(state.get("hours/act",1))
	var rescued := state.has("hours/rescue")
	for f in features:
		var p := Vector2(f.x-400,f.y-400)
		if f.kind=="district" and c._owns(p):
			marker(c,p,"bell",SERVICES[f.key][0],c.settlement+"/guild",f.key)
		if f.kind!="discovery" or not c._owns(p):
			continue
		var kind := str(f.key).get_slice("-",0)
		var key: String = c.settlement+"/site/"+f.key
		# A split cell can put this lot on the minor side of its biome.
		var family: String = c.field.regions.habitat(p-c.base)
		if kind.begins_with("habitat"):
			kind = "habitat%d"%c.Terrain.Regions.TYPES.find(family)
		elif kind in ["herd","hunters","oasis","lost","ferry","kiln","library","quarry"]:
			kind = ["herd","hunters","oasis","lost","ferry","kiln","library","quarry"][c.Terrain.Regions.TYPES.find(family)]
		var row: Array = SITES[kind]
		if c.area==Vector2i.ZERO and f.key=="caravan-0":
			if rescued:
				continue
			key = "hours/rescue"
		if state.has(key):
			continue
		var prop := marker(c,p,row[1],row[0],key,kind)
		if kind in ["caravan","battlefield","vault","habitat1","habitat6"] and not state.has(key+"/guard"):
			c._enemy(p-c.base+Vector2(2,1),key+"/guard",2)
		if kind=="herd":
			for i in 3:
				c._enemy(p-c.base+Vector2(-3+i*3,3),key+"/ram%d"%i,1)
		if kind=="oasis":
			c._prop(c.CYPRESS,p-c.base+Vector2(-2,0),.83,.4)
			c._prop(c.CYPRESS,p-c.base+Vector2(2,0),.69,-.4)
		if kind=="grave":
			prop.scale *= .68
		elif kind=="camp":
			c._prop(preload("res://assets/lantern.glb"),p-c.base+Vector2(2,1),.7,0)
		elif kind=="wreck":
			prop.rotation.z = .72
	var home: bool = c.area==Vector2i.ZERO
	if home:
		if rescued and c._owns(Vector2(-13,4)):
			c._downloaded(c.fauna.hours.wagon,Vector2(-13,4)-c.base)
		if state.has("hours/trader"):
			traveler(c,Vector2(-20,5),"Rill • Trade","trader",23)
		if act>=2 and c._owns(Vector2(8,-9)):
			marker(c,Vector2(8,-9),"bell","Dawn forge","hours/forge","forge")
		if state.get("hours/ash")=="shelter" and state.has("hours/convoy"):
			for p in [Vector2(-26,-6),Vector2(-32,-6)]:
				if c._owns(p):
					c._downloaded(c.fauna.hours.canvas,p-c.base)
			traveler(c,Vector2(-28,-3),"Iven","refugee",20)
		if act>=3 and c._owns(Vector2(10,5)):
			c._downloaded(c.fauna.hours.canvas,Vector2(10,5)-c.base)
		if act>3:
			traveler(c,Vector2(5,8),"Corporal Fen","veteran",25)
		if state.get("hours/ending")=="friends" and c._owns(Vector2(-19,4)):
			c._downloaded(c.fauna.hours.dial,Vector2(-19,4)-c.base)
	if rescued and state.get("hours/ending")!="restore":
		var camp := Vector2i(3,0) if act==3 else (Vector2i(3,4) if act==4 else Vector2i.ZERO)
		if c.area==camp:
			traveler(c,Vector2(-10,4),"Tess","tess",17)
	if act==2 and c.area==Vector2i(1,0) and not state.has("hours/convoy") and c._owns(Vector2(48,8)):
		var pursue: bool = state.get("hours/ash")=="pursue"
		marker(c,Vector2(48,8),"canvas" if pursue else "wagon","Officer’s tent" if pursue else "Relief cart","hours/convoy","convoy")
		for i in (1 if pursue else 2):
			c._enemy(Vector2(50,8+3*i)-c.base,"hours/escort%d"%i,4 if pursue else i)
	if act==3 and c.area==Vector2i(3,0) and not state.has("hours/sabotage") and c._owns(Vector2(-48,-7)):
		marker(c,Vector2(-48,-7),"dial","Cut the signal","hours/sabotage","sabotage")


## Cosmetic, nonblocking accents follow local habitat, including mixed sectors.
static func scenery(c) -> void:
	var mid := Vector2(16,16)
	var v: Vector2 = c.base+mid
	var family: String = c.field.regions.habitat(mid)
	if family=="desert" and v.length()>38:
		var dune := SphereMesh.new()
		dune.radius = 1.0
		dune.height = 2.0
		dune.radial_segments = 12
		dune.rings = 4
		for off in [Vector2(6,9),Vector2(22,19)]:
			var p: Vector2 = c.base+off
			if c._path(p)>9 and not c._wet(p,9,2):
				var ridge = c._gate_piece(c,dune,Vector3(off.x,c.field.at(off.x,off.y).w-.16,-off.y),c.field.surface(off).lightened(.12))
				ridge.scale = Vector3(6,.6,2.3)
	elif family=="marsh" and c.base.x<8 and c.base.x+32>8:
		for i in range(32,66):
			var at := Vector2(8,i)
			if not c._owns(at):
				continue
			var p: Vector2 = at-c.base
			var plank := BoxMesh.new()
			plank.size = Vector3(3.7,.09,.94)
			c._gate_piece(c,plank,Vector3(p.x,c.field.at(p.x,p.y).w+.04,-p.y),Color("ae8156" if i%2 else "84604c"))
	if c.district=="farm" and c.base.y<=17 and c.base.y+32>10 and c.base.x<=-22 and c.base.x+32>-32:
		for x in range(-32,-20,2):
			for y in range(10,18):
				var at := Vector2(x,y)
				if c._owns(at):
					var local: Vector2 = at-c.base
					var stalk := BoxMesh.new()
					stalk.size = Vector3(.45,.68,.75)
					c._gate_piece(c,stalk,Vector3(local.x,c.field.at(local.x,local.y).w+.31,-local.y),Color("d7b450" if y%2 else "efce59"))
