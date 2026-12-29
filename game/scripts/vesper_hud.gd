extends Control
## Project world effects through the snapped camera, then draw the HUD above them.
const INK := Color("0e1025")
const GOLD := Color("ffcc79")
const MINT := Color("72ffdc")
const IVORY := Color("fff3d6")
const PINK := Color("ff346b")
@onready var w = get_parent().get_parent()
var disc := GradientTexture2D.new()


func init() -> void:
	disc.width = 96
	disc.height = 96
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(.5,.5)
	disc.fill_to = Vector2(.99,.5)
	disc.gradient = Gradient.new()
	disc.gradient.offsets = PackedFloat32Array([0.,.19,.49,1.])
	disc.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.5),Color(1,1,1,.16),Color(1,1,1,0)])
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func project(p: Vector2,h := 0.) -> Vector2:
	return w.camera.unproject_position(w.point(p,h))-get_parent().offset


func glow(p: Vector2,r: float,c: Color,strong := 1.) -> void:
	if w.bloom>0:
		draw_texture_rect(disc,Rect2(p-Vector2.ONE*r,Vector2.ONE*2*r),false,Color(c,strong*w.bloom))


func text(x: float,y: float,msg: String,tint := IVORY,size := 13,center := true) -> void:
	var font := ThemeDB.fallback_font
	var p := Vector2(x,y)
	if center:
		p.x -= roundf(font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5)
	draw_string_outline(font,p,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size,3,INK)
	draw_string(font,p,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tint)


func kite(p: Vector2,size: Vector2,c: Color) -> void:
	var a := Vector2(size.x,0)
	var b := Vector2(0,size.y)
	draw_colored_polygon(PackedVector2Array([p-a,p-b,p+a,p+b]),c)


func ellipse(at: Vector2,r: float,c: Color,fill := .0,width := 1.) -> void:
	var pts := PackedVector2Array()
	for j in 40:
		pts.append(project(at+Vector2.from_angle(j*TAU/40.)*r,.035))
	if fill>0:
		draw_colored_polygon(pts,Color(c,fill))
	pts.append(pts[0])
	draw_polyline(pts,c,width)


func nature() -> void:
	var t: float = w.time
	# Two low banks of mist move independently of the camera.
	for i in 7:
		var at := Vector2(-13.+i*4.6+sin(.23*t+i)*1.4,(-8. if i%2==0 else 10.6)+sin(i*3.7+t*.31))
		var p := project(at,.27)
		draw_texture_rect(disc,Rect2(p-Vector2(147,31),Vector2(294,62)),false,
			Color(.43,.58,.96,.165+.045*sin(t*.6+i)))
	for light in w.terrain.lights:
		var p := project(light[0],light[1])
		glow(p,light[3]*(1.+sin(t*4.+p.x)*.1),light[2],.39)
	var view := Rect2(-get_parent().offset,get_viewport_rect().size).grow(12)
	for i in (61 if OS.has_feature("web") else 87):
		var phase := t+i*1.71
		var x := fposmod(i*21.283,49.)-24.5
		var y := fposmod(i*10.964,48.)-24.
		var at := Vector2(x+sin(phase*.45),y+cos(phase*.75))
		var p := project(at,.59+.39*sin(phase))
		if i<13:
			p = project(at+Vector2(sin(phase)*1.2,0.),6.-fposmod(t+i*1.03,6.))
		if not view.has_point(p):
			continue
		if i<13:
			kite(p,Vector2(2.4,absf(sin(phase*3.))*3.+.2),Color("ec7068"))
		elif i<41:
			var v := sin(phase*1.56)*.45+.48
			glow(p,9.,Color("9cff85"),v)
			draw_circle(p,.68+v*.66,Color(1.,1.,.57,v))
		else:
			draw_circle(p,.86,Color(.81,1.,1.,.58))
	for i in 4:
		var f := fposmod(t*.36+.24*i,1.)
		ellipse(w.WATER+Vector2.from_angle(19.*i)*2.5,.21+f*.9,Color(.28,1.,.96,(1.-f)*.45))
	# Two moths circle over the pond.
	for i in 2:
		var p := project(w.WATER+Vector2(-2.7+sin(t),-2.1+i+cos(t*1.16)),.8+sin(t*1.66+i)*.46)
		for sign_x in [-1.,1.]:
			draw_line(p,p+Vector2(sign_x*4.,3.*sin(17.*t+i)),MINT,2.)


func warn(foe) -> void:
	var c: Color = foe.tint
	var a := project(foe.at)
	var b := project(foe.aim)
	if foe.mode=="wave":
		ellipse(foe.at,4.6,Color(GOLD,.33),0.,19.)
		ellipse(foe.at,4.6,GOLD,0.,2.)
		ellipse(foe.at,4.6*(1.-foe.time/.74),IVORY)
	elif foe.index in [0,1]:
		if foe.index==1:
			draw_line(a,b,Color(c,.27),2.*1.45*w.camera.pixels_per_metre)
		for angle in ([-.25,0.,.25] if foe.index==0 else [0.]):
			var path: Vector2 = foe.aim-foe.at
			if foe.index==0: path = path.normalized()*maxf(path.length(),7.)
			var end := project(foe.at+path.rotated(angle))
			draw_line(a,end,c,1.5)
			kite(end,Vector2(4,7),IVORY)
	else:
		var r := 1.95 if foe.index==2 else 3.42
		ellipse(foe.aim,r,c,.19,2.)
		ellipse(foe.aim,r*(1.-foe.time/(.48 if foe.index==2 else 1.03)),IVORY)


func impact(hit: Array) -> void:
	var p := project(hit[0],.9 if hit[2]>.4 else .06)
	var t: float = hit[3]/.38
	var c: Color = hit[1]
	var force: float = hit[2]
	if force>.45:
		glow(p,115.*force*(1.-t*.5),c,1.-t)
		if t<.61:
			var size := 42.*force*(1.-t/.65)
			var points := PackedVector2Array()
			for i in 20:
				points.append(p+Vector2.from_angle(i*PI*.1+hit[4])*(size*(.32 if i%2 else 1.+.5*sin(i*31.))))
			draw_colored_polygon(points,Color(c,.81))
			for i in points.size(): points[i] = p.lerp(points[i],.69)
			draw_colored_polygon(points,IVORY)
		ellipse(hit[0],(.32+t*2.)*force,Color(c,1.-t))
	for i in (17 if force>.5 else 4):
		var d := Vector2.from_angle(i*2.4+hit[4])
		var end := p+d*force*(14.+(i*41%73))*sqrt(t)+Vector2.DOWN*(t*t*42.-t*38.)
		draw_line(end-d*(1.-t)*14.*force,end,Color(IVORY if i%3==0 else c,1.-t),2.)


func arc() -> void:
	var p = w.hero
	if p.swing_time<=0:
		return
	var t: float = 1.-p.swing_time/p.swing_length
	if t<.06 or t>.97: return
	var tint := MINT if p.swing_weapon==0 else Color("ff8238")
	if p.combo==3: tint = PINK
	var base := atan2(p.direction.x,p.direction.z)
	var prev := Vector2.ZERO
	for j in 25:
		var f := j/24.
		var theta: float = base+p.blade_angle(p.combo,t-(.32 if p.combo==3 else .23)*(1.-f))
		var r: float = p.attack_reach
		var h := 1.3-t*.95
		if p.combo==2:
			theta = base
			h = .96
			r *= f*sin(PI*t)
		var end: Vector2 = w.camera.unproject_position(p.position+Vector3(sin(theta)*r,h,cos(theta)*r))-get_parent().offset
		if j>0:
			draw_line(prev,end,Color(tint,f*.46),15.*f+.4)
			draw_line(prev,end,Color(tint,f),8.*f+.4)
			draw_line(prev,end,Color(IVORY,f),2.5*f+.4)
		if j%4==0:
			glow(end,28.,tint,f*.52)
		prev = end


func gauge(p: Vector2,f: float,c: Color) -> void:
	draw_rect(Rect2(p,Vector2(117,10)),INK)
	draw_rect(Rect2(p+Vector2(1,1),Vector2(115,8)),Color("392541"))
	draw_rect(Rect2(p+Vector2(1,1),Vector2(115*f,8)),c.darkened(.32))
	draw_rect(Rect2(p+Vector2(1,1),Vector2(115*f,5)),c)
	draw_rect(Rect2(p+Vector2(1,1),Vector2(115*f,1)),c.lightened(.48))
	kite(p+Vector2(117,5),Vector2(5,5),GOLD)


func button(i: int) -> Rect2:
	return Rect2(174,135+45*i,292,40)


func panel() -> void:
	draw_rect(Rect2(-get_parent().offset,get_viewport_rect().size),Color("070719ac"))
	var count: int = w.menu_rows().size()
	draw_rect(Rect2(143,65,354,93+45*count),Color("100f25fa"))
	draw_rect(Rect2(143,65,354,93+45*count),GOLD,false)
	text(320,108,w.finished if w.finished else "Vesper Hollow",GOLD,23)
	for i in count:
		var box := button(i)
		draw_rect(box,Color("21434b") if i==w.selection else Color("24213b"))
		draw_rect(box,MINT if i==w.selection else Color("4a4166"),false)
		text(320,box.position.y+26,w.menu_rows()[i],IVORY,16)


func dash_trail() -> void:
	var marks: Array = w.hero.footfalls
	for i in range(1,marks.size()):
		var fade := clampf(1.-float(marks[i][1])/.23,0.,1.)
		var a: Vector2 = w.camera.unproject_position(marks[i-1][0]+Vector3.UP*.46)-get_parent().offset
		var b: Vector2 = w.camera.unproject_position(marks[i][0]+Vector3.UP*.46)-get_parent().offset
		var perp := (b-a).normalized().orthogonal()
		var width := fade*(.15+.85*i/marks.size())
		draw_line(a,b,Color("a2095c",fade*.55),width*17.+.2)
		draw_line(a,b,Color("fc3830",fade),width*9.+.2)
		draw_line(a,b,Color("fff175",fade),width*4.+.2)
		for sign_x in [-1.,1.]:
			var off: Vector2 = perp*(8.+sin(i*.72)*3.)*sign_x
			draw_line(a+off*.87,b+off,Color(IVORY,fade*.8),1.)
		glow(a,18.,Color("ff6934"),fade*.51)


func _draw() -> void:
	if not is_node_ready(): return
	nature()
	dash_trail()
	var hero := project(w.here(),1.)
	var overlap := false
	for foe in w.foes:
		if foe.hp==0: continue
		var feet := project(foe.at)
		if absf(feet.x-hero.x)<25.*foe.radius and feet.y>hero.y-9. and feet.y<hero.y+64.*foe.radius:
			overlap = true
		if foe.mode in ["wind","wave"] or (foe.mode=="rush" and foe.index>=2):
			if foe.mode=="rush":
				ellipse(foe.aim,3.42 if foe.index==3 else 1.95,foe.tint,.16,2.)
			else:
				warn(foe)
		var p := project(foe.at,foe.body.position.y+[1.27,1.13,1.49,1.52][foe.index]*foe.SCALE[foe.index])
		glow(p,24.,foe.tint,.13 if foe.mode!="wind" else .82)
		if foe.hp<foe.maximum or foe.mode=="recover":
			var at := project(foe.at)+Vector2(-21,9)
			draw_rect(Rect2(at,Vector2(42,5)),INK)
			draw_rect(Rect2(at+Vector2.ONE,Vector2(40.*foe.hp/foe.maximum,3)),MINT if foe.mode=="recover" else PINK)
		if foe.index==3 and w.started:
			text(320,28,foe.NAMES[3],GOLD,14)
			draw_rect(Rect2(231,35,178,7),INK)
			draw_rect(Rect2(232,36,176.*foe.hp/foe.maximum,5),PINK)
			kite(Vector2(230,38),Vector2(5,6),GOLD)
			kite(Vector2(410,38),Vector2(5,6),GOLD)
	for b in w.bolts:
		var p := project(b[0],.91)
		draw_line(project(b[0]-b[1]*.22,.91),p,PINK,3.)
		glow(p,23.,PINK)
		kite(p,Vector2(6,8),IVORY)
	arc()
	for hit in w.bursts: impact(hit)
	if overlap and not w.finished:
		var marker := hero+Vector2.UP*25
		kite(marker,Vector2(6,9),INK)
		kite(marker,Vector2(4,7),GOLD)
		kite(marker,Vector2(2,4),IVORY)
	if not w.finished:
		var pos := Vector2(34,33)
		gauge(Vector2(43,19),float(w.data.health)/w.data.max_health(),Color("fd4269"))
		gauge(Vector2(43,33),w.data.stamina/w.data.max_stamina(),MINT)
		kite(pos,Vector2(24,27),INK)
		kite(pos,Vector2(20,23),GOLD)
		kite(pos,Vector2(18,21),INK)
		for s in [-1,1]:
			draw_line(pos+Vector2(-7,10*s),pos+Vector2(7,10*s),GOLD,2.)
			draw_line(pos+Vector2(-7,10*s),pos+Vector2(7,-10*s),MINT,2.)
		kite(pos,Vector2(3,5),IVORY)
		text(83,56,"Tide blade" if w.data.weapon==0 else "Ember axe",GOLD,12)
		for i in 2:
			var pip := Vector2(134+i*16,52)
			kite(pip,Vector2(8,6),INK)
			kite(pip,Vector2(6,4),GOLD if i<w.hero.charges else Color("5c3c57"))
		draw_rect(w.MENU,Color("100e23db"))
		draw_rect(w.MENU,Color("ab8863"),false)
		for y in [26,31,36]:
			draw_rect(Rect2(542,y,12,2),GOLD)
		text(586,36,"Menu",GOLD,15)
		if w.note_time>0: text(320,419,w.note,GOLD,15)
		elif w.hero.link_ready(): text(320,419,"Thrust   /   NOW" if w.hero.combo==1 else "Spin   /   NOW",MINT,15)
		elif w.hero.guarding: text(320,419,"Parry" if w.hero.parry_time>0 else "Guard",GOLD)
		if not w.started:
			text(320,441,"V E S P E R   H O L L O W",GOLD,16)
			text(320,462,"Defeat the four guardians",IVORY,13)
		text(598,462,"%d FPS"%Engine.get_frames_per_second(),MINT,12)
	if w.paused or (w.finished and w.delay<=0): panel()
