extends RefCounted
## The line is temporary. Only a landed fish changes the playthrough.
const Goods := preload("res://scripts/field_goods.gd")
const WINDOW := 1.15
const REACH := 3.4
var rng := RandomNumberGenerator.new()
var angler: CharacterBody3D
var spot := Vector3.INF
var origin := Vector3.ZERO
var elapsed := 0.0
var bite := 0.0


func active() -> bool:
	return bite > 0


func hooked() -> bool:
	return active() and elapsed >= bite and elapsed < bite+WINDOW


func cancel() -> void:
	if angler:
		angler.fishing = false
		angler = null
	bite = 0
	elapsed = 0
	spot = Vector3.INF


func find_water(world) -> bool:
	spot = Vector3.INF
	var at: Vector3 = world.player.position
	# Prefer the direction the traveler faces, then search either side.
	for i in 12:
		var angle := ((i+1)/2)*(1 if i%2 else -1)*TAU/12
		var sample: Vector3 = at + world.player.direction.rotated(Vector3.UP,angle)*REACH
		if world._water(sample) and world.clear_path(at,sample):
			var chunk = world.chunks[world._key(sample,world.origin)]
			var local: Vector3 = sample-chunk.position
			sample.y = chunk.field.at(local.x,-local.z).w+0.08
			spot = sample
			return true
	return false


func action(world) -> void:
	if not world.journey.has_pole():
		cancel()
		return
	if not active():
		if spot == Vector3.INF:
			return
		angler = world.player
		angler.fishing = true
		origin = world.player.position
		var look := spot-origin
		look.y = 0
		world.player.direction = look.normalized()
		world.player.model.rotation.y = atan2(look.x,look.z)
		bite = rng.randf_range(1.6,4.0)
		elapsed = 0
		return
	var success := hooked()
	cancel()
	if not success:
		world.hud.notify("Too soon. Wait for the float to dip.")
		return
	var fish: String = Goods.FISH[Goods.Market.draw(Goods.FISH.size(),rng)]
	if world.journey.inventory.exchange({},{fish:1}):
		world.Errands.Requests.record(world.journey,["fish"])
		world._feedback("Caught a "+fish.to_lower()+"! Eat it or sell it in town.")
	else:
		world.hud.notify("Bag full. Released the "+fish.to_lower()+".")


func tick(world, delta: float) -> void:
	if not active():
		return
	if world.player.guarding or world.player.roll_time>0 or origin.distance_to(world.player.position)>0.42:
		cancel()
		world.hud.notify("Line withdrawn.")
		return
	elapsed += delta
	if elapsed >= bite + WINDOW:
		cancel()
		world.hud.notify("The fish slipped away.")


func draw(hud) -> void:
	var camera: Camera3D = hud.world.camera
	var offset: Vector2 = hud.get_parent().offset
	var hand := camera.unproject_position(origin+Vector3.UP*1.17)-offset
	var tip := camera.unproject_position(origin.lerp(spot,0.5)+Vector3.UP*2.7)-offset
	var bobber := camera.unproject_position(spot)-offset
	bobber.y += 3 if hooked() else sin(elapsed*6)
	hud.draw_line(hand,tip,hud.INK,4)
	hud.draw_line(hand,tip,hud.GOLD,2)
	hud.draw_line(tip,bobber,hud.PAPER,1)
	hud.draw_arc(bobber+Vector2.DOWN*2,6+fmod(elapsed*8,6),0,TAU,16,hud.MINT,1)
	hud.draw_circle(bobber,4,hud.INK)
	hud.draw_circle(bobber,3,hud.GOLD if hooked() else hud.RED)
	hud.draw_circle(bobber+Vector2.UP*2,2,hud.PAPER)
	if hooked():
		hud._tag(374,"Bite!   Reel now",hud.MINT)
		hud._bar(231,388,178,bite+WINDOW-elapsed,WINDOW,hud.MINT)
