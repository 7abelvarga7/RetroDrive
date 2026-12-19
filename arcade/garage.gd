extends RefCounted
const Shore := preload("res://simulation/afterburn/shore.gd")
const Catalog := Shore.Catalog
const Art := preload("res://arcade/shore_art.gd")
const ROWS := [
	["VEHICLE","JÁRMŰ"],["HANDLING","VEZETÉS"],["CAMERA","KAMERA"],
	["PAINT","FÉNYEZÉS"],["ACCENT","BETÉT"],["RIMS","FELNI"],["RIDER","UTAS"],["FUR","BUNDA"],
	["ENGINE","MOTOR"],["GEARING","ÁTTÉTEL"],["BRAKES","FÉK"],["LOCK","KORMÁNYZÁS"],
	["RESPONSE","REAKCIÓ"],["GRIP","TAPADÁS"],["DOWNFORCE","LESZORÍTÁS"],["AERIAL","LÉGI FORGÁS"]]
const BASES := [Color("4ff8d8"),Color("ffbf43"),Color("5fcfff"),Color("9477ff"),Color("ff6431"),Color("fff3dc")]
# The street and Grand Prix use the road builds. A previously saved
# street chassis must never silently switch the arena to road gravity.
var stadium := false
const ARENA := "arena_v4"
var live := Shore.new()
var selection := 0
var loan: Node
var road_menu := false
var no_space := false
var view: SubViewport
var display: MeshInstance3D
var angle := -0.65
var active_rows := []
var model: int:
	get: return live.values[Shore.CAR]

var slot := 0

func _arena() -> String:
	return ARENA+"_"+str(slot) if slot else ARENA

func load_from(cfg: ConfigFile,in_arena := false) -> void:
	stadium = in_arena
	if stadium and slot and not cfg.has_section(_arena()) and cfg.has_section(ARENA):
		for k in cfg.get_section_keys(ARENA): cfg.set_value(_arena(),k,cfg.get_value(ARENA,k))
	var index: Variant = cfg.get_value(_arena(),"current",0) if stadium else cfg.get_value("shore","current",cfg.get_value("setup","body",3))
	select(cfg,clampi(index,0,29) if index is int else (0 if stadium else 3))

func select(cfg: ConfigFile,index: int) -> void:
	var stock := Shore.INITIAL.duplicate()
	stock[0] = index
	var data: Variant = cfg.get_value("shore",Catalog.CARS[index][0],stock)
	if not Shore.valid(data) or data[0]!=index: data = stock
	if stadium:
		# Carry over the old colours, rims, rider and optional tuning values.
		var saved: Variant = cfg.get_value(_arena(),Catalog.CARS[index][0],[])
		if Shore.valid(saved) and saved[0]==index:
			data = saved
		else:
			data = data.duplicate()
			data[Shore.DRIVE] = 0
			data[Shore.CAMERA] = 0
	live = Shore.new(data)
	rows()

func rows() -> void:
	active_rows = [0,1,2,3]
	if model>=3: active_rows.append_array([4,5])
	if Catalog.small(model): active_rows.append_array([6,7])
	if live.values[Shore.DRIVE]: active_rows.append_array(range(8,16))
	if not selection in active_rows: selection = 0

func store_setup(cfg: ConfigFile) -> void:
	var section := _arena() if stadium else "shore"
	cfg.set_value(section,"current",model)
	cfg.set_value(section,live.spec[Catalog.ID],live.values.duplicate())

func open(g: Node) -> void:
	selection = 0
	no_space = false
	view = SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(572,358)
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	# The root SubViewportContainer would draw this again over the menu.
	view.handle_input_locally = false
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	g.hud.add_child(view)
	var camera := Camera3D.new()
	camera.set_perspective(33,0.07,24)
	view.add_child(camera)
	camera.position = Vector3(0,3.8,9.3)
	camera.look_at(Vector3(0,0.69,0))
	camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48,-34,0)
	light.light_energy = 1.15
	view.add_child(light)
	var floor_mesh := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.height = 0.12
	disc.top_radius = 3.04
	disc.bottom_radius = 3.12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("373657")
	disc.material = mat
	floor_mesh.mesh = disc
	floor_mesh.position.y = -0.061
	view.add_child(floor_mesh)
	display = MeshInstance3D.new()
	view.add_child(display)
	angle = -0.65
	refresh(g)

func refresh(g: Node) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/toon.gdshader")
	mat.set_shader_parameter("night",0.18)
	display.mesh = Art.model(g.fleet,mat,live,BASES[int(g.arcade.controls.options.paint)])
	display.material_override = mat
	display.rotation.y = angle
	display.scale = Vector3.ONE*(1.46 if Catalog.hull(model)==0 else 1.0)

func close() -> void:
	if not view: return
	if DisplayServer.get_name()=="headless":
		for n: MeshInstance3D in view.find_children("*","MeshInstance3D",true,false):
			var hold := n.mesh
			if hold: n.mesh = null
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.queue_free()
	view = null
	display = null

func tick(g: Node,dt: float) -> void:
	var orbit: float = g.pad.stick(true).x
	angle += dt*(orbit*3.4 if absf(orbit)>0.1 else 0.31)
	display.rotation.y = angle

func key(g: Node,k: Key) -> void:
	var a: RefCounted = g.arcade
	var test := k==KEY_F4 and street_ok(g)
	if test and not free_drive(g):
		no_space = true
		return
	if test or k in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_F8,KEY_BACKSPACE]:
		close()
		a.state = a.HUB
		a._save(g)
		if road_menu or test:
			if test:
				g.home.detach()
				a.was_paused = false
			road_menu = false
			a.leave(g)
			if g.race.active:
				g.race.shore_build = live
				g.race._preview()
			elif not test and g.riding and g.riding==loan and g.riding.velocity.length()<1.0:
				equip(g,loan,live)
		else: a.preview()
		return
	if k in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
		var move := -1 if k in [KEY_UP,KEY_W] else 1
		selection = active_rows[posmod(active_rows.find(selection)+move,active_rows.size())]
	elif k==KEY_R:
		var data := Shore.INITIAL.duplicate()
		data[0] = model
		if stadium:
			data[Shore.DRIVE] = 0
			data[Shore.CAMERA] = 0
		live = Shore.new(data)
		rows()
		refresh(g)
		store_setup(a.config)
	elif k in [KEY_Q,KEY_E,KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
		var delta := -1 if k in [KEY_Q,KEY_LEFT,KEY_A] else 1
		if selection==0 or k in [KEY_Q,KEY_E]:
			selection = 0
			select(a.config,posmod(model+delta,Catalog.CARS.size()))
			a.body = Catalog.hull(model)
		else:
			var data := live.values.duplicate()
			if selection>=Shore.POWER: data[selection] = clampi(data[selection]+delta,-5,5)
			else: data[selection] = posmod(data[selection]+delta,Shore.LIMITS[selection]+1)
			live = Shore.new(data)
			rows()
		store_setup(a.config)
		if selection<=Shore.FUR: refresh(g)
	else: return
	a.audio.play("ui",-23)

func mouse(g: Node,p: Vector2,id: int) -> void:
	if id==MOUSE_BUTTON_WHEEL_UP: key(g,KEY_UP)
	elif id==MOUSE_BUTTON_WHEEL_DOWN: key(g,KEY_DOWN)
	elif id==MOUSE_BUTTON_LEFT:
		if p.y>=313: key(g,KEY_F4 if p.x>=300 and p.x<425 and street_ok(g) else KEY_ENTER)
		elif p.x<303 and p.y>=58 and p.y<314:
			var idx := int((p.y-58)/16)
			if idx<active_rows.size():
				selection = active_rows[idx]
				if p.x>=148: key(g,KEY_LEFT if p.x<226 else KEY_RIGHT)
		elif p.x>=309: key(g,KEY_Q if p.x<460 else KEY_E)

func draw(h: Control,b: RefCounted,pad: bool) -> void:
	var data := live.values
	b.rect(h,0,0,640,360,b.INK)
	b.rect(h,19,17,602,3,b.MINT)
	b.label(h,29,30,"SHORE DRIVE",b.PAPER,2)
	b.label(h,195,34,b.t("GARAGE","GARÁZS")+"    /    30",b.MINT)
	b.label(h,495,34,("X" if pad else "R")+"   "+b.t("RESET CAR","ALAPHELYZET"),b.GOLD)
	b.rect(h,23,55,274,260,b.PANEL)
	for j in active_rows.size():
		var i: int = active_rows[j]
		var y := 58+j*16
		var active := i==selection
		var ink: Color = b.INK if active else b.PAPER
		if active: b.rect(h,24,y,272,16,b.MINT)
		b.label(h,33,y+4,ROWS[i][b.hu],ink if active else b.SOFT)
		var value := ""
		match i:
			Shore.CAR: value = "%02d / 30"%(model+1)
			Shore.DRIVE,Shore.CAMERA: value = "SHORE" if data[i] else "PRECISION"
			Shore.PET: value = Catalog.RIDERS[data[i]][1].to_upper()
			Shore.COLOR,Shore.RIM,Shore.FUR,Shore.ACCENT:
				if data[i]: b.rect(h,194,y+4,63,8,Color(Shore.PALETTE[data[i]]))
				else: value = b.t("FACTORY","GYÁRI")
			_: value = "%+d%%"%(5*data[i])
		b.label(h,225,y+4,value,ink,1,true)
		if active:
			b.label(h,155,y+4,"<",ink)
			b.label(h,284,y+4,">",ink)
	var label: String = live.spec[Catalog.TITLE].to_upper()
	b.label(h,463,60,label,b.GOLD,2,true)
	for j in 17:
		b.rect(h,320,81+j*8,286,5,b.PANEL.lerp(Color("683a61"),j/22.0))
	if view: h.draw_texture_rect(view.get_texture(),Rect2(320,78,286,179),false)
	if data[Shore.DRIVE]:
		var meters := [live.acceleration/50,live.cruise/46,live.grip/3.5]
		for i in 3:
			var y := 260+i*17
			b.label(h,320,y,ROWS[[8,9,13][i]][b.hu],b.SOFT)
			b.rect(h,419,y,128,6,b.PANEL)
			b.rect(h,419,y,128*clampf(meters[i],0,1),6,b.MINT)
		b.label(h,554,260,"%.1f M/S2"%live.acceleration,b.PAPER)
		b.label(h,554,277,"%d KM/H"%roundi(live.cruise*3.6),b.PAPER)
		b.label(h,554,294,"%.2f"%live.grip,b.PAPER)
	else:
		b.label(h,463,270,b.t("FIXED COMPETITION HANDLING","RÖGZÍTETT VERSENYBEÁLLÍTÁS"),b.GOLD,1,true)
	b.label(h,30,328,("LB / RB" if pad else "Q / E")+"  "+b.t("CAR","AUTÓ")+"     "+("DPAD" if pad else b.t("ARROWS","NYILAK"))+"  "+b.t("TUNE","HANGOLÁS"),b.SOFT)
	if street_ok(h.game):
		var message: String = b.t("NO SPACE","NINCS HELY") if no_space else ("Y" if pad else "F4")+"  "+b.t("TEST DRIVE","PRÓBAKÖR")
		b.label(h,307,328,message,b.GOLD)
	b.label(h,431,328,("A / B" if pad else "ENTER / ESC")+"   "+b.t("SAVE AND BACK","MENTÉS ÉS VISSZA"),b.MINT)

# Only loan cars and the isolated race grid take this equipment. Story vehicles,
# saved workshop builds and the ambient fleet keep their own kind and geometry.
func equip(g: Node,car: Node,build: Shore) -> void:
	var model_mesh := Art.model(g.fleet,g.fleet.material,build,BASES[int(g.arcade.controls.options.paint)])
	car.shore_setup = build
	if car.wheel_paint:
		car.set_surface_override_material(0,null)
		car.wheel_paint = null
	car.mesh = model_mesh
	var size := model_mesh.get_aabb().size
	car.radius = clampf(size.x*0.49,0.65,1.10)
	car.half_axis = maxf(0.25,0.5*size.z-car.radius)
	var base := 36.0 if Catalog.small(build.values[0]) else 40.0
	car.speed_limit = base
	car.tune.clear()
	if build.values[Shore.DRIVE]:
		car.speed_limit = clampf(build.cruise*1.27,26,54)
		car.tune = {"engine":clampf(build.acceleration/22,0.72,1.96),"brakes":clampf(build.brake/29,0.74,2.1),
			"grip":clampf(build.grip/1.8,0.58,1.75),"steer":clampf(build.low/0.524,0.75,1.4),
			"response":build.response*2.15}
	car.sync()

func street_ok(g: Node) -> bool:
	return g.family and not g.race.active and not g.stream.aboard and not g.on_flyover and not g.sandbox.swim and g.life.inside=="" and not g.riding and g.motor_pool.air_time<=0

func _clear(g: Node,p: Vector2) -> bool:
	if not g.Island.land(p) or g.island.resolve(p,2.62,g.pos)!=p: return false
	for car in g.cars:
		if is_instance_valid(car) and car!=loan and p.distance_squared_to(car.pos)<pow(3.0+car.half_axis+car.radius,2): return false
	for person in g.traffic.walkers:
		if p.distance_squared_to(person.pos)<9: return false
	return true

func free_drive(g: Node) -> bool:
	if not street_ok(g): return false
	for ring in [4.5,7.5,10.5]:
		for i in 12:
			var dir := Vector2.from_angle(i*TAU/12)
			var p: Vector2 = g.pos+dir*ring
			if not _clear(g,p): continue
			if not is_instance_valid(loan) or not g.cars.has(loan):
				loan = g.spawn("rally",p,0.0,2)
			loan.pos = p
			loan.heading = atan2(dir.x,dir.y)
			loan.last_heading = loan.heading
			loan.velocity = Vector2.ZERO
			loan.steering_input = 0
			loan.slide_weight = 0
			loan.lock_angle = 0
			loan.travel = 0
			equip(g,loan,live)
			g._board(loan)
			return true
	return false
