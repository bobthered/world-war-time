extends SceneTree
## No server or save access. Exercises the same decoder, moves, collision and
## damage paths as gameplay, one species at a time on an empty test plane.
const World := preload("res://scripts/world.gd")
const Content := World.Cache.Content
const Player := preload("res://scripts/player.gd")
var arena := PlaneWorld.new()
var identities := {}
var shapes := {}
var motions := {}
var failed := false


class PlaneWorld extends Node3D:
	var player := Player.new()
	var respawn := false
	var climate := ""
	var edge := INF

	func height_at(_p: Vector3) -> float:
		return 0.0

	func habitat_at(p: Vector3) -> String:
		return climate if p.x <= edge else "outside"

	func clear_path(_a: Vector3, _b: Vector3) -> bool:
		return true


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func asset(id: String) -> Variant:
	var bytes := FileAccess.get_file_as_bytes("res://../backend/content/"+id+"-1"+Content.INDEX[id][2])
	var result: Variant = Content.decode(id,bytes)
	if bytes:
		bytes[bytes.size()/2] ^= 1
		check(Content.decode(id,bytes)==null,"Accepted damaged "+id)
	return result


func run() -> void:
	root.add_child(arena)
	arena.player.process_mode = Node.PROCESS_MODE_DISABLED
	arena.player.journey = World.Journey.new()
	for part in ["LeftBoot","RightBoot","Cloak"]:
		if not arena.player.has_node("Traveler"):
			var body := Node3D.new()
			body.name = "Traveler"
			arena.player.add_child(body)
		var limb := Node3D.new()
		limb.name = part
		arena.player.get_node("Traveler").add_child(limb)
	arena.add_child(arena.player)
	var book: Dictionary = asset("bestiary")
	check(Content.valid_book(book),"Invalid catalog")
	var corrupt := book.duplicate(true)
	corrupt.meadow[0].sequence[0] = "unregistered"
	check(not Content.valid_book(corrupt),"Unreviewed move accepted")
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://assets/paint.gdshader")
	for family: String in Content.Regions.TYPES:
		arena.climate = family
		var pack: Dictionary = asset("fauna-"+family)
		var content := {"bestiary":book,"fauna-"+family:pack}
		for i in 32:
			var profile := World.Chunk.species_at(content,family,i)
			var model: Mesh = profile.mesh
			var points: PackedVector3Array = model.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var geometry := points.to_byte_array()
			var ctx := HashingContext.new()
			ctx.start(HashingContext.HASH_SHA256)
			ctx.update(geometry)
			var fingerprint := ctx.finish().hex_encode()
			check(not shapes.has(fingerprint),"Duplicate mesh "+profile.name)
			shapes[fingerprint] = true
			check(profile.model.begins_with(family+"-") and not identities.has(profile.name),"Wrong biome or duplicate name")
			identities[profile.name] = true
			var enemy := World.Beetle.new()
			enemy.setup("test",Vector3.ZERO,paint,1,profile.fanged,profile)
			arena.add_child(enemy)
			await physics_frame
			test_cycle(enemy,profile)
			test_signature(enemy,profile)
			enemy.free()
			if failed:
				quit(1)
				return
		print("PASS: ",family," (32 unique meshes, complete chains, shapes, hits, evasions and effects)")
	check(shapes.size()==256 and identities.size()==256 and motions.size()==256,"Incomplete roster")
	print("Checked ",motions.size()," distinct signature footprints and timings")
	arena.queue_free()
	await process_frame
	quit(1 if failed else 0)


func test_cycle(enemy: World.Beetle, profile: Dictionary) -> void:
	arena.player.position = Vector3.RIGHT*1.7
	arena.player.invulnerable = 100
	arena.edge = INF
	var sequence := []
	for frame in 500:
		enemy.tick(1.0/60.0,arena)
		if enemy.index == sequence.size() and enemy.windup > 0:
			sequence.append(enemy.move)
		if enemy.opening():
			break
	check(sequence == profile.sequence and enemy.opening(),"Broken chain "+profile.name+" "+str(sequence))
	check(enemy.signature.discs.is_empty(),"Left warnings after opening")
	# The other side of a boundary cannot attract or admit this species.
	enemy.position = Vector3.ZERO
	enemy.cooldown = 0
	arena.edge = 0.0
	enemy.tick(1.0/60.0,arena)
	check(not enemy.alerted and enemy.position.x <= 0,"Enemy crossed biome boundary")
	arena.edge = INF


func test_signature(enemy: World.Beetle, profile: Dictionary) -> void:
	var player := arena.player
	enemy.position = Vector3.ZERO
	enemy.health = 20
	enemy.index = 1
	enemy._windup(Vector3.RIGHT*4.0,arena)
	var ability := enemy.signature
	var shape := []
	for disc in ability.discs:
		shape.append([disc.node.position,disc.radius,disc.delay])
	check(ability.discs.size()>0 and enemy.windup>=0.55,"Missing warning for "+profile.name)
	check(not motions.has(str(shape)),"Duplicate attack geometry "+profile.name)
	motions[str(shape)] = true
	var first: Dictionary = ability.discs[0]
	# Stay just off the exact origin for point-blank attacks so the
	# direction of a pull or shove is measurable.
	player.position = first.node.position + Vector3.RIGHT*0.2
	player.journey.stamina = 100
	player.journey.health = 100
	player.invulnerable = 10
	player.snared = 0
	player.frost = 0
	player.scorched = 0
	player.guard_delay = 0
	ability.tick(1,enemy,arena)
	check(player.journey.health==100 and not enemy.landed,"Evade failed")
	enemy._windup(Vector3.RIGHT*4.0,arena)
	player.invulnerable = 0
	ability.tick(1,enemy,arena)
	check(player.journey.health==100-enemy.attack and enemy.landed,"Expected hit from "+profile.name)
	match profile.effect:
		"rebloom": check(enemy.health>20,"No enemy heal")
		"snare": check(player.snared>0,"No root")
		"gust": check(player.impulse.length()>18,"No knockback")
		"chill": check(player.frost>0,"No chill")
		"siphon": check(player.journey.stamina==73,"No drain")
		"ignition": check(player.scorched>0,"No fire")
		"gravity": check(player.impulse.dot(player.position)<0,"No pull")
		"rupture": check(player.guard_delay>1,"No guard disruption")
	enemy.parried()
	check(ability.discs.is_empty(),"Parry left active hitboxes")
