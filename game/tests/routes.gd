extends SceneTree
const Passes := preload("res://scripts/passes.gd")


func _initialize() -> void:
	for i in 64:
		var hub := Vector2((i%7)-3,(i%5)-2)*32
		if i==0:
			hub = Vector2.ZERO
		var sector := Vector2i.ZERO if hub==Vector2.ZERO else Vector2i(i,1)
		var chunks := {}
		for dim in 2:
			for side in [-1,1]:
				var stops := 0
				var blocked := false
				var axis := hub[dim]
				while absf(axis)<=400:
					var p := Vector2.ZERO
					p[dim] = axis
					var path := tile(chunks,p,i,sector,hub)
					var hit := path.obstructed(p)
					if hit and not blocked and absf(axis)>150:
						stops += 1
					blocked = hit
					p[1-dim] = path.turn(axis,dim==1,0)
					if tile(chunks,p,i,sector,hub).obstructed(p,1.0):
						push_error("Road blocked at %s seed %d hub %s"%[p,i,hub])
						quit(1)
						return
					if absf(axis)==400 and absf(p[1-dim])>.001 or axis==hub[dim] and p!=hub:
						push_error("Disconnected landing %s"%p)
						quit(1)
						return
					axis += side*.5
				if stops<2:
					push_error("Too few obstacles %d at %s %s seed %d"%[stops,dim,side,i])
					quit(1)
					return
	print("PASS: 256 road approaches, solid shortcuts, shrine links and clear crossings")
	quit()


func tile(chunks: Dictionary,p: Vector2,i: int,sector: Vector2i,hub: Vector2) -> Passes:
	var base := ((p+Vector2.ONE*400)/32).floor()*32-Vector2.ONE*400
	if not chunks.has(base):
		chunks[base] = Passes.new(str(i),base,true,sector,true,hub)
	return chunks[base]
