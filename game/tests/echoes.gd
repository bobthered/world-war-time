extends SceneTree
const Journey := preload("res://scripts/journey.gd")
const Fallen := preload("res://scripts/fallen.gd")
var errors := 0

class Duel extends Node3D:
	var player := preload("res://scripts/player.gd").new()
	var respawn := false
	var blocked := false
	var obstacle := false
	func height_at(_p): return 0.
	func in_town(_p): return false
	func clear_path(_a,_b): return not blocked and (not obstacle or absf(_b.x)>.5)


func check(condition: bool, message: String) -> void:
	if not condition:
		errors += 1
		push_error(message)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var d := Journey.new()
	var folder := "user://tests/echoes-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(folder)
	check(d.open(folder,1),"Open")
	check(d.echoes.payout(1)==1 and not d.buy_echo(0),"Missing death minimum or free upgrade")
	d.experience({},5000)
	d.inventory = Journey.Inventory.new(true)
	d.inventory.shield = {"kind":"Shield","defense":6}
	d.armored = true
	d.learn(0,0)
	d.learn(0,1)
	var power := d.power()
	var level := d.level
	var key := Vector2i(-3,9)
	var at := Vector3(4.25,0,-9.5)
	check(d.echoes.payout(3)==25,"Boss payout")
	check(d.echoes.record(d,key,at,"")==21,"Death payout")
	d.restart_life()
	for i in 3:
		check(d.buy_echo(0),"Attack rank")
	check(d.echoes.balance==15,"Increasing prices")
	for i in range(1,7):
		check(d.buy_echo(i),"Separate price")
	check(d.echoes.balance==9 and d.max_health()==105 and d.max_stamina()==105,"Independent caps")
	for i in 4:
		d.experience({},5)
	check(d.xp==21 and d.echoes.earned_xp==20,"Fractional XP carry")
	check(d.echoes.trophies(.01)==2 and d.echoes.trophies(.2)==1,"Luck")
	d.health = 0
	check(not d.second_wind(.5) and d.second_wind(.01) and d.health==27,"Rescue")
	check(d.save(),"Save")
	var next := Journey.new()
	check(next.open(folder,1) and next.echoes.balance==9 and next.echoes.ranks[0]==3,"Reload")
	next.health = 0
	check(not next.second_wind(0.),"Repeated rescue")
	next.restart_life()
	check(next.max_health()==105 and not next.echoes.rescued,"Death retention")
	var other := Journey.new()
	check(other.open(folder,2) and other.echoes.fallen.is_empty() and other.echoes.balance==0,"Slot isolation")
	other.echoes.balance = 5050
	for rank in 100:
		check(other.buy_echo(Journey.Echoes.HP),"Rank %d"%[rank+1])
	check(other.max_health()==600 and other.echoes.balance==0 and not other.buy_echo(Journey.Echoes.HP),"High rank cost")
	other.echoes.record(other,key,at,"")
	other.restart_life()
	other.echoes.record(other,key,at,"")
	other.restart_life()
	check(other.save(),"Repeated deaths save")
	var repeated := Journey.new()
	check(repeated.open(folder,2) and repeated.echoes.fallen.size()==2 and repeated.max_health()==600,"Stacked duels or high ranks lost")
	check(repeated.echoes.balance==2,"Two zero-XP deaths must pay twice")
	# Simulate a v11 save with three deaths, two wins, one outstanding duel
	# and the one previously earned Echo spent on Attack.
	var legacy := Journey.new()
	check(legacy.open(folder,3),"Legacy setup")
	for i in 3:
		legacy.echoes.record(legacy,key,at,"")
		legacy.restart_life()
	legacy.echoes.fallen.erase("fallen/1")
	legacy.echoes.fallen.erase("fallen/2")
	legacy.echoes.balance = 1
	check(legacy.buy_echo(0) and legacy.save(),"Legacy purchase")
	var path := legacy._path(3,legacy.revision%2)
	var payload := FileAccess.get_file_as_string(path).substr(65).replace('"version":12','"version":11')
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(payload.sha256_text()+"\n"+payload)
	file.close()
	var migrated := Journey.new()
	check(migrated.open(folder,3) and migrated.echoes.balance==4,"Expected two missed deaths and two Fallen credits")
	check(migrated.save(),"Migration save")
	var again := Journey.new()
	check(again.open(folder,3) and again.echoes.balance==4 and again.echoes.ranks[0]==1,"Duplicate migration or lost rank")
	var duel := Duel.new()
	root.add_child(duel)
	var target = duel.player
	var figure := preload("res://assets/traveler.glb").instantiate()
	figure.set_script(preload("res://scripts/knight.gd"))
	figure.name = "Traveler"
	target.add_child(figure)
	duel.add_child(target)
	target.set_physics_process(false)
	target.journey = Journey.new()
	target.position = Vector3(0,0,2)
	var foe := Fallen.new()
	var entry: Dictionary = next.echoes.fallen["fallen/1"]
	check(entry.point==[4.25,-9.5] and Vector2i(entry.chunk[0],entry.chunk[1])==key,"Death position")
	foe.summon("fallen/1",entry,Vector3.ZERO,ShaderMaterial.new())
	duel.add_child(foe)
	check(foe.max_hp==100 and foe.loadout.echoes.ranks[0]==0,"Death build changed after purchase")
	check(foe.level==level and foe.attack==power and foe.loadout.armored and foe.loadout.defense()==11,"Cloned stats")
	check(foe.body.sword.visible and foe.body.get_node("Vest").visible and foe.body.get_node("Shield").visible,"Cloned gear")
	check(foe.loadout.training.learned(1),"Cloned skill")
	duel.obstacle = true
	var steer := foe._steer(duel,Vector3.BACK*6)
	check(absf(steer.x)>1 and steer.z>0,"No steering around obstacle")
	duel.obstacle = false
	foe.rest = 0
	foe.tick(.02,duel)
	check(foe.windup>0 and target.journey.health==100,"Telegraph")
	target.guarding = true
	target.direction = Vector3.FORWARD
	target.parry_time = .2
	for i in 45:
		foe.tick(1./60,duel)
	check(foe.stagger>0 and foe.opening() and target.journey.health==100,"Parry interrupts")
	foe.position = Vector3.ZERO
	foe.stagger = 0
	foe.cooldown = 0
	foe.retreat = 0
	target.guarding = false
	target.invulnerable = 0
	foe._prepare(1,Vector3.BACK,false)
	duel.blocked = true
	for i in 44:
		foe.tick(1./60,duel)
	check(target.journey.health==100,"Through wall")
	duel.blocked = false
	foe.position = Vector3.ZERO
	foe._prepare(1,Vector3.BACK,false)
	for i in 44:
		foe.tick(1./60,duel)
	check(target.journey.health<100 and foe.follow==2,"Combo")
	foe.position = Vector3.ZERO
	foe._prepare(2,Vector3.BACK,false)
	for i in 20:
		foe.tick(1./60,duel)
	target.position = Vector3.RIGHT*3
	target.invulnerable = 0
	var hp: int = target.journey.health
	for i in 25:
		foe.tick(1./60,duel)
	check(target.journey.health==hp,"Locked thrust tracked sidestep")
	foe.guard = 0
	foe.dodge = 0
	foe.reflex = 0
	foe.rest = .5
	foe.retreat = 0
	foe.energy = 100
	foe.loadout.inventory.shield = {}
	target.swing_time = .3
	target.attack_reach = 4.
	for i in 8:
		foe._decide(1./60,target,Vector3.BACK,2.,true)
	check(foe.dodge>0 and not foe.reachable(),"No timed evasive response")
	foe.dodge = 0
	foe.facing = Vector3.BACK
	foe.loadout.inventory.shield = {"kind":"Shield","defense":6}
	foe.guard = .3
	var life := foe.health
	foe.damage(50,Vector3.FORWARD)
	check(foe.health==life and foe.follow==2,"No block into counter")
	foe.reflex = 0
	foe.pressure = 2.
	target.swing_time = 0.
	foe._decide(.02,target,Vector3.BACK,2.,true)
	check(foe.guard>0 or foe.dodge>0,"No response to repeated hits")
	foe.guard = 0
	foe.dodge = 0
	check(foe.damage(10000,Vector3.LEFT) and not foe.is_in_group("enemies"),"Duel finish")
	duel.player.free()
	duel.free()
	print("Echo ledger, save, rescue, fallen equipment, parry, cover, combo and sidestep errors: ",errors)
	quit(1 if errors else 0)
