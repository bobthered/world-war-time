extends Control
## A personal timeline. Only local journey changes can alter these scenes.
const Districts := preload("res://scripts/districts.gd")
const Titles := ["I    The silent bell","II    Kingdom of ash","III    The missing regiment","IV    The Architect"]
const Threads := [
	"Tess took the west road with the last ceasefire order. The Bell Hound has stolen the third peal. Without it, both armies attack at dawn.",
	"The third bell rang. A moment later, the orchard burned. Someone has trapped a whole kingdom in that second.",
	"The Regent kept burning the names of our missing veterans. The lift will not stop taking them until we cut the signal.",
	"Fen turned the key. The Architect made the loop to keep the fallen alive. Tess died in the first battle. What will you give up for peace?"
]
const FATES := {
	"restore":"The last bell fades. The armies lay down their weapons. In a world where the dead stay dead, you carry Tess’s letter home.",
	"friends":"You break the dial. Tess takes your hand as the lost come home. The clocks stay broken. Out past the lamps, other wars still burn."
}
const GOLD := Color("ffcb70")
const PALE := Color("fff1d7")
const MINT := Color("78eed3")
const CLOCK := Rect2(9,438,152,33)
var w
var title := ""
var detail := ""
var options := []
var action := ""
var cursor := 0
var subject := ""
var clock := preload("res://scripts/chronos.gd").new()
var weather := preload("res://scripts/field_events.gd").new()


func setup(world) -> void:
	w = world
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func chapter() -> String:
	var tier: int = w.journey.story.tier
	return Titles[tier-1] if tier<=4 else "Aftermath    /    Fracture %d"%(tier-4)


func thread() -> String:
	var j = w.journey
	var tier: int = j.story.tier
	if tier>4:
		var boss: Dictionary = w.cache.bosses.get(tier,{})
		if tier>5 and boss:
			return boss.lore
		return FATES.get(j.changes.get("hours/ending",""),"The Architect has fallen.")+" Each fracture leads to another war."
	if tier==1 and j.bounty(w.cache.world_id+":0,0")==3 and j.changes.has("hours/rescue"):
		return "The key fits the lock beneath the northeast rocks. Follow the bell keeper’s trail into the Sunken Belfry."
	if tier==1 and j.changes.has("hours/rescue"):
		return "Tess is safe. The Hound obeys the collar on the road wolf. Claim Mira’s bounty and descend beneath the bell tower."
	if tier==2 and not j.changes.has("hours/convoy"):
		return "The orchard road has fallen. Reach the convoy east of the shrine at Orchard End before the fire spreads."
	if tier==2 and j.changes.get("hours/ash")=="pursue":
		return "You caught the commander. His maps reveal a dry channel through the orchard. The families could not wait for you."
	if tier==3 and j.changes.has("hours/sabotage"):
		return "The signal is dead. Fen signed every dispatch. Free his men from the Last Lift and find out why he betrayed them."
	return Threads[tier-1]


func goal() -> Dictionary:
	var j = w.journey
	if not j.changes.has("hours/rescue"):
		return w._goal("Save Tess",Vector2i.ZERO,Vector2(-48,8),"Take the west road. Kill the beast by the red wagon, then check the wagon for survivors.")
	if j.story.tier==2 and not j.changes.has("hours/convoy"):
		var chase: bool = j.changes.get("hours/ash")=="pursue"
		return w._goal("Officer’s tent" if chase else "Relief cart",Vector2i(1,0),Vector2(48,8),
			"Eliminate the officer’s guard and seize his maps." if chase else "Break the siege. Save the two families and send their cart home.")
	if j.story.tier==3 and not j.changes.has("hours/sabotage"):
		return w._goal("Sabotage",Vector2i(3,0),Vector2(-48,-7),"Find Tess by the orchard shrine. Cut the signal west of the shrine to release the veterans.")
	return {}


func page(heading: String, text: String, choices := ["Continue"], kind := "") -> void:
	title = heading
	detail = text
	options = choices
	cursor = 0
	action = kind
	show()
	w._status()
	queue_redraw()


func resume() -> void:
	if not w.cache.campaign or visible:
		return
	var state: Dictionary = w.journey.changes
	if not state.has("hours/intro"):
		page("I     The silent bell",Threads[0]+"  Look for a red wagon west of the lantern. You have one gift. Open Chronos to rewind a wound before it kills you.",["Find Tess"],"intro")
	elif state.has("hours/decision"):
		after(int(state["hours/decision"]))


func after(tier: int) -> void:
	match tier:
		1:
			page("II     Kingdom of ash","Tess holds up a singed white flag. “The Regent is burning the orchard again. There’s room on the cart for the families or we can catch the officer who lit it.” The forge at home has reopened. Echo is yours.",["Escort the families to Lantern Vale","Pursue the officer for his plans"],"ash")
		2:
			page("III     The missing regiment","A boy steps from the ashes wearing your father’s uniform. “They turn us back a year every time the lift descends.” Tess heads for the orchard shrine. Destroy the signal west of it. Time Stop and Acceleration unlocked.",["Follow the missing soldiers"],"watch")
		3:
			page("IV     The Architect","Fen admits he sent his own men below. “My daughter was killed before the truce. Every turn bought her another year.” He hands you the key to the well. Tess waits at the lift shrine. Decay and Restoration unlocked.",["Find the maker of the dial"],"dial")
		4:
			page("The price of noon","The Architect falls. There is one turn left in the dial. Finish the truce and everyone who lived on borrowed time will disappear. Shatter it and they stay, but the fractures never close.",["Restore time and let Tess go","Break the dial and keep your friends"],"ending")
		_:
			page("A quiet hour","One more fracture closes. You hear another army on the other side of the glass. Return through the arch to follow the next signal.",["Return to the arch"],"fracture")


func price(row: Array) -> int:
	var stock = w.journey.Inventory
	var rank: int = stock.FORAGE.find(row[1])
	var unit: int = stock.Market.material_price(rank,true) if rank>=0 else stock.VALUES.get(row[1],1)
	return (unit+1)*row[2]


func choose(index: int) -> void:
	if index<0 or index>=options.size():
		return
	var j = w.journey
	var state: Dictionary = j.changes
	var choice := action
	hide()
	w._status()
	match choice:
		"intro": state["hours/intro"] = true
		"ash": state["hours/ash"] = "shelter" if index==0 else "pursue"
		"ending": state["hours/ending"] = "restore" if index==0 else "friends"
		"cast":
			if index<options.size()-1:
				clock.cast(w,index)
			return
		"rill":
			if index==0:
				if j.inventory.exchange({"Wood":2,"Coins":15},{"Sunstones":1}):
					w._feedback("Received one sunstone.")
				else:
					w.hud.notify("Bring two wood, 15 coins and room in your bag.")
			return
		"trade":
			if index==0:
				var row: Array = Districts.SERVICES[subject]
				if j.inventory.exchange({"Coins":price(row)},{row[1]:row[2]}):
					w._feedback("Purchased %s"%row[1])
				else:
					w.hud.notify("Need %d coins and space in your bag."%price(row))
			return
		_:
			if choice.is_empty():
				return
	state.erase("hours/decision")
	w._save()
	if choice=="ending":
		page("Epilogue     /     "+("The truce" if index==0 else "Borrowed time"),FATES[state["hours/ending"]]+"  Time Shift unlocked.")


func handle(key: Key) -> void:
	match key:
		KEY_UP, KEY_W: cursor = posmod(cursor-1,options.size())
		KEY_DOWN, KEY_S: cursor = (cursor+1)%options.size()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J: choose(cursor)
		KEY_ESCAPE, KEY_BACKSPACE, KEY_Z:
			if action in ["cast","trade","rill",""]:
				choose(options.size()-1)
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7: choose(key-KEY_1)
	queue_redraw()


func _button(i: int) -> Rect2:
	return Rect2(74,420-(options.size()-i)*39,492,35)


func tap(point: Vector2) -> void:
	for i in options.size():
		if _button(i).has_point(point):
			choose(i)
			return


func _draw() -> void:
	draw_rect(Rect2(-get_parent().offset,get_viewport_rect().size),Color("060717aa"))
	var y := 39 if action=="cast" else 94
	draw_rect(Rect2(53,y,534,438-y),Color("11152dfc"))
	draw_rect(Rect2(53,y,534,3),GOLD)
	draw_string(ThemeDB.fallback_font,Vector2(75,y+35),title,HORIZONTAL_ALIGNMENT_LEFT,494,21,GOLD)
	draw_multiline_string(ThemeDB.fallback_font,Vector2(75,y+65),detail,HORIZONTAL_ALIGNMENT_LEFT,488,15,-1,PALE,TextServer.AUTOWRAP_WORD_SMART)
	for i in options.size():
		var rect := _button(i)
		draw_rect(rect,Color("354264") if cursor==i else Color("20233e"))
		draw_string(ThemeDB.fallback_font,rect.position+Vector2(13,23),options[i],HORIZONTAL_ALIGNMENT_LEFT,468,14,MINT if cursor==i else PALE)


func mark(node: Node3D) -> void:
	var j = w.journey
	var event: String = node.get_meta("hours")
	if not Districts.SITES.has(event) and not Districts.SERVICES.has(event):
		return
	var id: String = node.get_meta("id")
	if not j.changes.has("hours/map"):
		j.changes["hours/map"] = {}
	var sites: Dictionary = j.changes["hours/map"]
	if sites.has(id):
		return
	var point: Vector3 = node.global_position
	var at: Vector2i = w.origin+Vector2i(roundi(point.x),roundi(-point.z))
	if j.chart.revealed(at):
		sites[id] = [at.x,at.y,node.get_meta("action")]


func use(node: Node3D, id: String) -> void:
	var event: String = node.get_meta("hours")
	var j = w.journey
	var state: Dictionary = j.changes
	if event=="tess" and j.story.tier==3 and not state.has("hours/sabotage"):
		page("Tess    /    An intercepted signal","“See the blue dial west of here? I heard Fen give the order. Break the dial before you follow the rails north.”")
		return
	if event=="tess" and j.story.tier==4:
		page("Tess    /    A borrowed life","“Fen showed me the roll of the dead. My name was the first one on it. I’m afraid of what happens if you set the clocks right.”")
		return
	if event=="tess" and j.story.tier>=5:
		page("Tess    /    Borrowed time","“Every morning I check to see if you can still see me. I’m glad you can. I saved you a seat.”")
		return
	if event in ["tess","refugee","veteran"]:
		page(node.get_meta("action"),thread() if event=="tess" else ("We slept under canvas while the Regent burned our homes. At least we slept." if event=="refugee" else "My soldiers still salute when the lift bell rings. I wish they wouldn’t."))
		return
	if event=="trader":
		page("Rill    /    The trade road","I can spare a sunstone if you can spare wood for a wheel.",["Trade 2 wood and 15 coins for a sunstone","Leave"],"rill")
		return
	if event=="forge":
		var weapon: Dictionary = j.inventory.held()
		if j.weapon>=0 and weapon.durability>=j.Inventory.DURABILITY[weapon.kind]:
			w.hud.notify("Your weapon is already fully repaired.")
			return
		if j.weapon<0 or not j.pay({"Iron":1}):
			w.hud.notify("Equip a weapon and bring one iron.")
			return
		j.inventory.held().durability = j.Inventory.DURABILITY[weapon.kind]
		w._feedback("The Dawn forge restored your "+weapon.kind)
		return
	if event=="convoy":
		for foe in w.get_tree().get_nodes_in_group("enemies"):
			if foe.id.begins_with("hours/escort") and foe.health>0:
				w.hud.notify("Drive the attackers away first.")
				return
		state[id] = true
		node.queue_free()
		w._feedback("The road is clear")
		page("Orchard End",thread() if state.get("hours/ash")=="pursue" else "The cart pulls away. The youngest passenger presses a scorched flag into your hand. “Iven says we can stay at the farm. Tell him we got out.”")
		return
	if event=="sabotage":
		state[id] = true
		node.queue_free()
		w._feedback("Signal severed")
		page("Orders signed by Fen",thread())
		return
	if Districts.SERVICES.has(event):
		subject = event
		var row: Array = Districts.SERVICES[event]
		if not state.has(id):
			w._feedback(j.reward(id,{row[1]:row[2]},16))
		else:
			if event in ["market","ghost"]:
				page(row[0],"You have collected this district’s charter. Look for another settlement to claim its specialty.")
			else:
				page(row[0],"The guild keeps supplies here for travelers.",["Buy %d %s   /   %d coins"%[row[2],row[1],price(row)],"Leave"],"trade")
		return
	if state.has(id):
		return
	if event=="herd" and not state.has(id+"/ram0"):
		w.hud.notify("Hunt the lead animal to claim the fleece.")
		return
	if event=="lost" and j.bag.Bandage<1:
		w.hud.notify("Bring a bandage to warm the traveler.")
		return
	if event=="library" and j.hour<18 and j.hour>=6:
		w.hud.notify("The ink appears only at night.")
		return
	if event=="grave" and j.hour>=6 and j.hour<18:
		w.hud.notify("Return at night to read the names.")
		return
	if event=="wreck" and j.bag.Wood<1:
		w.hud.notify("Bring one wood to lever the chest free.")
		return
	if event=="habitat2" and weather.mist.a>0:
		w.hud.notify("Wait for the storm to uncover the temple.")
		return
	for enemy in w.get_tree().get_nodes_in_group("enemies"):
		if enemy.id==id+"/guard" and enemy.health>0:
			w.hud.notify("Defeat the guardian first.")
			return
	var row: Array = Districts.SITES[event]
	if event in ["habitat6","vault"] and not state.has(id+"/open"):
		w.hud.notify("Use Decay or Time Shift near the seal.")
		return
	var goods := {row[2]:12 if event=="caravan" else 2}
	var message: String
	if event in ["wreck","lost","kiln","ferry","hunters"]:
		var needs: Dictionary = {"wreck":{"Wood":1},"lost":{"Bandage":1},"kiln":{"Quartz":2},"ferry":{"Coins":3},"hunters":{"Fangs":2}}[event]
		if not j.inventory.exchange(needs,goods):
			w.hud.notify("Need %d %s and space in your bag."%[needs.values()[0],needs.keys()[0]])
			return
		state[id] = true
		message = j.experience(goods,20)
	elif id=="hours/rescue":
		# Story progress must never depend on finding an empty inventory cell.
		message = j.reward(id,{},20)
		if not j.inventory.exchange({},goods):
			var due: Dictionary = state.get("shrine/loot",{})
			due.Coins = int(due.get("Coins",0))+12
			state["shrine/loot"] = due
	else:
		message = j.reward(id,goods,20)
	if not state.has(id):
		w.hud.notify(message)
		return
	if event in ["camp","shrine","habitat2","oasis"]:
		j.heal(35)
		clock.add(w,25)
	node.queue_free()
	w.interaction = null
	w._feedback(message)
	if id=="hours/rescue":
		# The road and town can coexist in the render window.
		for chunk in w.chunks.values():
			if chunk.area==Vector2i.ZERO:
				Districts.traveler(chunk,Vector2(-10,4),"Tess","tess",17)
				if chunk._owns(Vector2(-13,4)):
					chunk._downloaded(chunk.fauna.hours.wagon,Vector2(-13,4)-chunk.base)
		page("Tess    /    The courier","“I thought that animal was my dog. Then I saw its second shadow. Mira put a bounty on the wolf wearing the keeper’s collar. Meet me back by the lantern.”",["Take the bounty from Mira"])
	elif event=="caravan":
		if not state.has("hours/trader"):
			for chunk in w.chunks.values():
				if chunk.area==Vector2i.ZERO:
					Districts.traveler(chunk,Vector2(-20,5),"Rill • Trade","trader",23)
			state["hours/trader"] = true
			w._save()
		page("The trade road","You lift the wheel out of the rut. The caravan master gives you a purse. Look for her trading post at the farm in Lantern Vale.")
	elif event in ["battlefield","grave","observatory"]:
		page(row[0],thread())
