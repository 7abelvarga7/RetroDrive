extends RefCounted
const Board := preload("res://racing/board.gd")
const Geo := preload("res://art/geometry.gd")
const Fleet := preload("res://art/fleet.gd")
const Car := preload("res://simulation/car.gd")
const FILE := "user://workshop.cfg"
const DEFAULT := [0,0,0,0,0,0,0,0,0,0,0]
const LOW := [0,0,-3,-3,-3,-3,0,0,0,0,0]
const HIGH := [6,6,6,5,5,5,24,8,3,3,7]
const EN := ["POWER","GEARING","BRAKES","GRIP","STEERING","DAMPERS","PAINT","RIMS","REAR WING","BODY KIT","ACCENT"]
const HU := ["MOTOR","ÁTTÉTEL","FÉKEK","TAPADÁS","KORMÁNY","RUGÓZÁS","FÉNYEZÉS","FELNI","SZÁRNY","KAROSSZÉRIA","DÍSZÍTÉS"]
var config := ConfigFile.new()
var active := false
var kind := ""
var draft := PackedInt32Array()
var selection := 0
var failed := false
var screen: SubViewport
var car: MeshInstance3D
var details: MeshInstance3D
var zoom: Camera3D
var phase := 0.0
var first := true
var orbit_delay := 0.0
var recommendation := 0
const SETUPS := [[4,3,3,3,1,2],[5,5,3,2,0,3],[3,1,2,4,1,-1],[3,1,3,4,2,0],[4,2,5,4,2,2]]
const PACKAGE := [["BALANCED","VEGYES"],["HIGH SPEED","TEMPÓ"],["ROUGH ROAD","TEREP"],["LOW GRIP","CSÚSZÓS"],["HILLCLIMB","HEGYI"]]

func recommend(road: Board.Route) -> int:
	if not road.competition: return 0
	if road.surfaces.has(road.Book.SNOW) or road.surfaces.has(road.Book.WET): return 3
	if road.index in road.Book.OFF_ROAD or not road.conditions.ramps.is_empty(): return 2
	if road.high-road.low>130: return 4
	return 1 if road.index in [3,10,17,20,23,25] else 0
var preview_bank: Fleet

func setup(g: Node) -> void:
	if not g.testing and FileAccess.file_exists(FILE): config.load(FILE)

func profile(id: String) -> PackedInt32Array:
	var values: Variant = config.get_value("cars",id,PackedInt32Array())
	if not values is PackedInt32Array or values.size()!=DEFAULT.size(): return PackedInt32Array(DEFAULT)
	var copy := PackedInt32Array(DEFAULT)
	for i in copy.size(): copy[i] = clampi(values[i],LOW[i],HIGH[i])
	return copy

func tag(id: String) -> String:
	var values := profile(id)
	var key := str(hash(values.slice(0,6)))
	return key+"w"+str(values[8]) if values[8] else key

func accepts(vehicle: Car) -> bool:
	return vehicle and not vehicle.wreck and vehicle.category in ["car","exotic","truck"]

func _stats(d: PackedInt32Array) -> Dictionary:
	return {"engine":(1+d[0]*0.092)/(1+d[1]*0.029),"gears":1.0+d[1]*0.063+d[0]*0.018,
		"brakes":1.0+d[2]*0.087,"grip":1.0+d[3]*0.106,"steer":1.0+d[4]*0.063,
		"damper":1.0+d[5]*0.086,"roll":1.0-d[5]*0.108,"wing":d[8]}

func _paint(d: PackedInt32Array,base: int) -> int:
	if d[6]==0 and d[7]==0: return base
	return 64+d[7]*64+(31+d[6] if d[6] else base%32)

func _trim(d: PackedInt32Array,id: String,mat: Material) -> ArrayMesh:
	if not d[8] and not d[9]: return null
	var spec: Array = Fleet.SPECS[id]
	var w: float = spec[0]
	var l: float = spec[1]
	var h: float = spec[2]
	var g := Geo.new()
	var ink := Color("24243a")
	var color := Color(Fleet.FINISH[d[10]])
	var tall := h>1.8
	if id=="formula":
		# Extend the existing Vortex endplates; a road-car spoiler would
		# sit inside the rear wing and clip the exposed wheels.
		if d[8]:
			var y := 1.03+0.075*d[8]
			for side: int in [-1,1]:
				g.box(Vector3(side*0.88,(y+1.01)/2,-2.36),Vector3(0.046,y-0.91,0.46),color)
			g.box(Vector3(0,y,-2.39),Vector3(1.76,0.058,0.13+0.045*d[8]),color,Basis(Vector3.RIGHT,0.14))
		for j in d[9]:
			for side: int in [-1,1]:
				g.box(Vector3(0.66*side,0.63+0.05*j,0.26-0.19*j),Vector3(0.32,0.06,0.14),color,Basis(Vector3.RIGHT,-0.23))
		return g.build(mat)
	if d[8]:
		var y := (h if tall else minf(h*0.56,0.94))+0.12*d[8]
		var rear := -l*0.412
		var span := w*(0.66+d[8]*0.098)
		for s: float in [-1,1]:
			g.box(Vector3(s*w*0.29,y-0.25,rear),Vector3(0.06,0.48,0.105),ink)
			if d[8]>1: g.box(Vector3(s*span*0.5,y,rear),Vector3(0.052,0.20,0.32),color)
		g.box(Vector3(0,y,rear),Vector3(span,0.075,0.14+d[8]*0.06),ink,Basis(Vector3.RIGHT,-0.13))
		g.box(Vector3(0,y+0.034,rear-0.086-d[8]*0.03),Vector3(span,0.052,0.044),color)
	if d[9]:
		var low := 0.23 if not tall else 0.34
		for s: float in [-1,1]:
			var x := s*w*0.484
			g.box(Vector3(x,low+0.08,0),Vector3(0.12,0.17,l*0.40),ink)
			g.box(Vector3(x,low,0),Vector3(0.136,0.056,l*0.414),color)
			if d[9]==3:
				for k in 3:
					g.box(Vector3(x,low+0.23,-l*0.14+0.14*k),Vector3(0.086,0.25,0.064),color,Basis(Vector3.RIGHT,0.4))
		if d[9]>=2:
			g.box(Vector3(0,low+0.068,l*0.484),Vector3(w*1.04,0.16,0.26),ink)
			g.box(Vector3(0,low,l*0.51),Vector3(w*1.05,0.044,0.13),color)
			g.box(Vector3(0,low+0.05,-l*0.49),Vector3(w*0.82,0.158,0.22),ink)
			for i in 5: g.box(Vector3((i-2)*w*0.15,low,-l*0.49),Vector3(0.038,0.19,0.31),color)
	return g.build(mat)

func equip(vehicle: Car) -> void:
	if (not accepts(vehicle) and not (vehicle.circuit and vehicle.kind=="buggy")) or vehicle.shore_setup: return
	var d := profile(vehicle.kind)
	if not config.has_section_key("cars",vehicle.kind) and vehicle.finish<0 and not vehicle.trim: return
	vehicle.tune = _stats(d)
	vehicle.finish = _paint(d,vehicle.tint) if d[6] or d[7] else -1
	vehicle.mesh = vehicle.fleet.model(vehicle.kind,vehicle.finish_id(),vehicle.lost)
	if vehicle.trim:
		vehicle.trim.free()
		vehicle.trim = null
	var kit := _trim(d,vehicle.kind,vehicle.fleet.material)
	if kit:
		vehicle.trim = MeshInstance3D.new()
		vehicle.trim.mesh = kit
		vehicle.trim.layers = vehicle.layers
		vehicle.add_child(vehicle.trim)

func respray(vehicle: Car,g: Node) -> void:
	var d := profile(vehicle.kind)
	d[6] = 0
	config.set_value("cars",vehicle.kind,d)
	if not g.testing: failed = config.save(FILE)!=OK
	equip(vehicle)

func open(g: Node) -> void:
	if g.race.active:
		if g.race.state!=g.race.HUB: return
		kind = g.race.GARAGE[g.race.model]
	else:
		if not accepts(g.riding) or g.motor_pool.shop or g.hud.map.large or g.sandbox.menu or g.life.phone or g.combat.wheel or g.campaign.planning or g.outcome!="": return
		kind = g.riding.kind
	active = true
	failed = false
	draft = profile(kind)
	selection = 0
	phase = -0.78
	orbit_delay = 0.0
	recommendation = recommend(g.race.route) if g.race.active else 0
	g.audio.motor(false,0)
	g.view.release()
	if DisplayServer.get_name()!="headless":
		if first: _studio(g)
		screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_refresh(g)

func _studio(g: Node) -> void:
	first = false
	preview_bank = Fleet.new()
	preview_bank.catalog = g.fleet.catalog
	screen = SubViewport.new()
	screen.size = Vector2i(584,304)
	screen.transparent_bg = true
	screen.own_world_3d = true
	g.hud.add_child(screen)
	zoom = Camera3D.new()
	screen.add_child(zoom)
	zoom.position = Vector3(0,5.3,10)
	zoom.look_at(Vector3.ZERO)
	zoom.projection = Camera3D.PROJECTION_ORTHOGONAL
	var sun := DirectionalLight3D.new()
	screen.add_child(sun)
	sun.rotation_degrees = Vector3(-50,30,0)
	sun.light_energy = 1.18
	car = MeshInstance3D.new()
	details = MeshInstance3D.new()
	screen.add_child(car)
	car.add_child(details)

func _refresh(g: Node) -> void:
	if not screen: return
	var base: int = 1 if g.race.active else g.riding.tint
	# Browsing every combination must not pin hundreds of bodies in the live cache.
	preview_bank.cache.clear()
	car.mesh = preview_bank.model(kind,_paint(draft,base))
	var shape: AABB = car.mesh.get_aabb()
	car.position.y = -shape.get_center().y
	zoom.size = maxf(shape.size.z*0.68,shape.size.y*1.35+shape.size.z*0.45)
	details.mesh = _trim(draft,kind,preview_bank.material)
	car.rotation.y = phase

func tick(dt: float,axis := 0.0) -> void:
	if not screen: return
	if absf(axis)>0.15:
		orbit_delay = 2.4
		phase += dt*axis*3.8
	elif orbit_delay>0: orbit_delay -= dt
	else: phase += dt*0.57
	car.rotation.y = phase

func input(g: Node,event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var p: Vector2 = g.pixels.get_mouse_position()/g.view.factor
		var button := InputEventKey.new()
		if Rect2(22,69,261,231).has_point(p):
			selection = floori((p.y-69)/21)
			button.keycode = KEY_LEFT if p.x<155 or event.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_WHEEL_DOWN] else KEY_RIGHT
		elif Rect2(301,68,316,162).has_point(p):
			button.keycode = KEY_Q if p.x<459 else KEY_E
		elif g.race.active and Rect2(302,276,315,27).has_point(p): button.keycode = KEY_T
		elif Rect2(150,314,340,33).has_point(p):
			button.keycode = KEY_ENTER if p.x<265 else (KEY_R if p.x<369 else KEY_ESCAPE)
		if button.keycode:
			button.pressed = true
			input(g,button)
		return
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_ENTER,KEY_ESCAPE,KEY_F8:
			if event.keycode==KEY_ENTER:
				config.set_value("cars",kind,draft.duplicate())
				if not g.testing and config.save(FILE)!=OK:
					failed = true
					return
				if g.race.active: g.race._best()
				if g.riding and g.riding.kind==kind:
					if g.view.mounted: g.view._restore()
					equip(g.riding)
					g.view.mounted = 0
					if g.view.active: g.follow(0)
			active = false
			if screen: screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
			g.view.sync_mouse(g)
			return
		KEY_Q,KEY_E:
			phase += 0.47 if event.keycode==KEY_E else -0.47
			orbit_delay = 2.4
			if car: car.rotation.y = phase
			return
		KEY_T:
			if not g.race.active: return
			for i in 6: draft[i] = SETUPS[recommendation][i]
		KEY_UP,KEY_W: selection = posmod(selection-1,draft.size())
		KEY_DOWN,KEY_S: selection = posmod(selection+1,draft.size())
		KEY_X,KEY_R: draft = PackedInt32Array(DEFAULT)
		KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D:
			var by := 1 if event.keycode in [KEY_RIGHT,KEY_D] else -1
			var i := selection
			draft[i] = LOW[i]+posmod(draft[i]-LOW[i]+by,HIGH[i]-LOW[i]+1)
		_: return
	g.audio.play("ui",-22)
	_refresh(g)

func draw(h: Control) -> void:
	var g: Node = h.game
	var pad: bool = g.pad.active
	var hu := Board.Language.selected==1
	var accent := Board.MINT
	h.draw_rect(Rect2(0,0,640,360),Board.DARK)
	h.draw_rect(Rect2(22,18,4,30),Board.PINK)
	h.font.text(h,Vector2(36,31),"L /  MOTORS",Board.WHITE,2)
	var heading: String = g.race.title() if g.race.active else Board.words("GARAGE","GARÁZS")
	h.font.text(h,Vector2(453,30),heading+"   /   "+("LB  RB" if pad else "Q  E"),accent,1,true)
	h.draw_line(Vector2(22,58),Vector2(618,58),Board.PANEL,2)
	for i in draft.size():
		var y := 79+i*21
		var c := Board.WHITE
		if i==selection:
			h.draw_rect(Rect2(22,y-9,261,19),accent)
			c = Board.DARK
		h.font.text(h,Vector2(31,y),HU[i] if hu else EN[i],c)
		var value := str(draft[i])
		if i<=5:
			if draft[i]>0: value = "+"+value
			for b in range(LOW[i],HIGH[i]+1):
				h.draw_rect(Rect2(122+(b-LOW[i])*7,y-3,5,7),c if b<=draft[i] else Color("4a5a71"))
		elif i==6 or i==7 or i==10:
			var sample: Color = g.fleet.paint(kind,_paint(draft,1 if g.race.active else g.riding.tint))
			if i==7: sample = Color(Fleet.FINISH[draft[i]-1]) if draft[i] else Fleet.CHROME
			if i==10: sample = Color(Fleet.FINISH[draft[i]])
			h.draw_rect(Rect2(122,y-5,65,11),sample)
		if i>5 and i!=10 and draft[i]==0: value = Board.words("STOCK","GYÁRI")
		h.font.text(h,Vector2(238,y),"< "+value+" >",c,1,true)
	h.draw_rect(Rect2(300,68,318,162),Board.PANEL)
	for j in 8: h.draw_line(Vector2(302,171+j*j),Vector2(616,171+j*j),Color("373454"),1)
	h.draw_circle(Vector2(459,171),52,Color("3d365c"))
	if screen: h.draw_texture_rect(screen.get_texture(),Rect2(313,72,292,152),false)
	h.font.text(h,Vector2(459,82),kind.to_upper().replace("_"," "),Board.GOLD,1,true)
	var stats := _stats(draft)
	var limit := float(Fleet.SPECS[kind][3])*float(stats.gears)*3.6
	if g.race.active:
		limit *= 1.46
		if g.race.choice==17 and kind=="muscle": limit *= 1.65
	var values := [Board.words("GEAR LIMIT","ÁTTÉTEL"),Board.words("TORQUE","NYOMATÉK"),Board.words("GRIP","TAPADÁS"),Board.words("BRAKES","FÉKEK")]
	var numbers := [limit,stats.engine*100,stats.grip*100,stats.brakes*100]
	for i in 4:
		var x := 341+i*79
		h.font.text(h,Vector2(x,241),values[i],accent,1,true)
		h.font.text(h,Vector2(x,259),str(roundi(numbers[i]))+(" KM/H" if i==0 else "%"),Board.WHITE,1,true)
	if g.race.active:
		h.draw_rect(Rect2(302,276,315,23),Board.PANEL)
		var button := "Y" if pad else "T"
		h.font.text(h,Vector2(459,283),button+Board.words("   APPLY SETUP   /   ","   BEÁLLÍTÁS   /   ")+PACKAGE[recommendation][int(hu)],Board.GOLD,1,true)
	h.draw_line(Vector2(22,306),Vector2(618,306),Board.PANEL,2)
	var hint := Board.words("A  SAVE    X  RESET    B  CANCEL","A  MENTÉS    X  GYÁRI    B  MÉGSE") if pad else Board.words("ENTER  SAVE    R  RESET    ESC  CANCEL","ENTER  MENTÉS    R  GYÁRI    ESC  MÉGSE")
	if failed: hint = Board.words("SAVE FAILED","SIKERTELEN MENTÉS")
	h.font.text(h,Vector2(320,329),hint,Board.GOLD,1,true)
