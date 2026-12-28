extends RefCounted
## Movement history deliberately excludes inventory, quest state and enemy HP.
const SPELLS := ["Rewind    /    3 seconds of movement and health", "Echo    /    Replay recent strikes",
	"Time Stop    /    Freeze ordinary enemies for 4 s","Acceleration    /    Double speed for 6 s",
	"Decay    /    Break seals and expose nearby foes","Restoration    /    Mend your weapon and heal",
	"Time Shift    /    Cross a fracture, ignore hazards for 8 s"]
const COST := [45,35,50,30,40,45,50]
const UNLOCK := [1,2,3,3,4,4,5]
const KEY := "hours/charge"
var history := []
var strikes := []
var pending := []
var elapsed := 0.0
var sample := 0.0
var stop := 0.0
var haste := 0.0
var phase := 0.0


func charge(w) -> int:
	return clampi(int(w.journey.changes.get(KEY,100)),0,100)


func add(w, amount: int) -> void:
	w.journey.changes[KEY] = mini(100,charge(w)+amount)


func menu(panel) -> void:
	var w = panel.w
	var rows := []
	for i in SPELLS.size():
		if w.journey.story.tier>=UNLOCK[i]:
			rows.append("%d    %s   ·   %d"%[i+1,SPELLS[i],COST[i]])
	rows.append("Back")
	panel.page("Chronos     /     %d of 100"%charge(w),"Recharge at shrines or by parrying and defeating enemies.",rows,"cast")


func record(w, damage: int, target: Vector3) -> void:
	strikes.append([elapsed,w.player.position,target,damage])


func shift(delta: Vector3) -> void:
	for frame in history:
		frame[1] += delta
	for hit in strikes+pending:
		hit[1] += delta
		hit[2] += delta


func cast(w, i: int) -> void:
	var p = w.player
	var j = w.journey
	if w.respawn or j.health<=0 or i<0 or i>=SPELLS.size() or j.story.tier<UNLOCK[i]:
		return
	if charge(w)<COST[i]:
		w.hud.notify("Chronos depleted. Rest at a lantern.")
		return
	match i:
		0:
			if history.size()<4:
				w.hud.notify("No memory to rewind yet.")
				return
			var frame: Array = history.front()
			if not w.arena and (not w.chunks.has(w._key(frame[1],w.origin)) or w._water(frame[1])):
				w.hud.notify("That memory is out of reach.")
				return
			p.stop_action()
			p.position = frame[1]
			j.health = mini(j.max_health(),frame[2])
			history.clear()
			w._moved(p.position)
			w.get_node("Camera").snap_to_target()
		1:
			if not strikes or pending:
				w.hud.notify("Land a strike first. Only one echo can play.")
				return
			var delay: float = elapsed-strikes.front()[0]+.15
			pending = strikes.duplicate(true)
			for hit in pending:
				hit[0] += delay
			strikes.clear()
		2: stop = 4
		3: haste = 6
		4,6:
			for node in w.get_tree().get_nodes_in_group("interactions"):
				if node.get_meta("hours","") in ["vault","habitat6"] and p.position.distance_to(node.global_position)<7:
					j.changes[node.get_meta("id")+"/open"] = true
			if i==4:
				for foe in w.get_tree().get_nodes_in_group("enemies"):
					if not foe.warden and p.position.distance_to(foe.global_position)<7:
						foe._expose(2.5)
			else:
				phase = 8
				p.invulnerable = 8
		5:
			j.heal(ceili(j.max_health()*.4))
			if j.weapon>=0:
				var held: Dictionary = j.inventory.held()
				held.durability = j.Inventory.DURABILITY[held.kind]
	add(w,-COST[i])
	w.sound.effect("hit",1.4)
	w._feedback(SPELLS[i].get_slice("    /",0)+"    •    %d Chronos"%charge(w))


func tick(w, delta: float) -> void:
	elapsed += delta
	stop = maxf(0,stop-delta)
	haste = maxf(0,haste-delta)
	phase = maxf(0,phase-delta)
	w.player.time_speed = 2.0 if haste>0 else 1.0
	sample -= delta
	if sample<=0:
		history.append([elapsed,w.player.position,w.journey.health])
		sample = .095
		while history.front()[0]<elapsed-3:
			history.pop_front()
		while strikes and strikes.front()[0]<elapsed-3:
			strikes.pop_front()
	while pending and pending.front()[0]<=elapsed:
		var hit: Array = pending.pop_front()
		var image: Node3D = w.player.model.duplicate()
		image.visible = true
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("7bffefaa")
		for part in image.find_children("*","MeshInstance3D",true,false):
			part.material_override = mat
		w.add_child(image)
		image.position = hit[1]
		var tween := image.create_tween()
		tween.tween_property(image,"position",hit[2],.26)
		tween.tween_callback(image.queue_free)
		for foe in w.get_tree().get_nodes_in_group("enemies"):
			if not foe.get_parent().is_queued_for_deletion() and foe.health>0 and foe.global_position.distance_to(hit[2])<2.4 and w.clear_path(hit[1],foe.global_position):
				if foe.damage(maxi(1,int(hit[3]*.65)),foe.global_position-hit[1]):
					w._defeat(foe)
				break
