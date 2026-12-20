extends RefCounted
# Stay in the normal traffic, streaming and collision pipeline. The arena
# chassis owns handling and aerial movement at 120 Hz.
const Flow := preload("res://racing/flow.gd")
const Controls := preload("res://simulation/afterburn/controls.gd")
const Rocket := preload("res://arcade/chassis.gd")
const Tour := preload("res://arcade/tour.gd")
const Kit := Flow.Kit
static var pending := -1
static var resume_story := false
var temporary := false
var stop := -1
var from_road := false
var owner := -1
var car: Node
var rocket: Rocket
var keys := Controls.new()
var flow := Flow.new()
var jet: MeshInstance3D
var ticks := 0
var remaining := 0.0
var recovery := Vector2.ZERO
var recovery_yaw := 0.0
var valid_ground := 0.0
var hint := 0.0

func driving(g: Node) -> bool:
	return stop>=0 and is_instance_valid(car) and g.riding==car and not g.race.active and not g.arcade.active and not g.home.active

func ready(g: Node) -> bool:
	return driving(g) and not (g.settings.active or g.hud.map.large or g.atelier.active or g.settings.running or g.pad.layout.configuring())

func site(g: Node,i: int) -> int:
	return g.home._site(Tour.ORDER[i])

func near(g: Node) -> bool:
	return stop>=0 and g.pos.distance_to(Tour.destination(site(g,stop)))<62

func request(g: Node,i: int) -> void:
	if i==Tour.FINAL and not g.arcade.tour.unlocked(): i = g.arcade.tour.next_stop()
	if not g.family:
		if g.story and g.progress.enabled and g.outcome.is_empty():
			g.story.save()
			if g.story.alert=="CHECKPOINT WRITE FAILED":
				g.home._close(g)
				return
		pending = i
		g.get_tree().reload_current_scene.call_deferred()
		return
	if g.home.active: g.home._close(g)
	travel(g,i)

func travel(g: Node,i: int) -> void:
	if not g.family or i<0 or i>Tour.FINAL: return
	if i==Tour.FINAL and not g.arcade.tour.unlocked(): return
	g.arcade.tour.sync_driver(g)
	g.home.slot = g.arcade.tour.slot
	g.home.pace = g.arcade.storage.number(g.arcade.config,"world","pace"+str(g.home.slot),3,1,7)
	g.home.hu = g.Language.selected
	var id := site(g,i)
	var at := Tour.destination(id)
	var forward := Vector2.RIGHT
	if Tour.SITES[id]>=10:
		var city: int = Tour.SITES[id]-10
		forward = at.direction_to(Tour.Route.pin(city,1))
	else: forward = Tour.road(id).dir(0) if id!=Tour.JETS else Vector2.RIGHT
	var spawn := at-forward*(12.0 if Tour.SITES[id]>=10 else 23.0)
	if g.riding and g.riding!=car: g.leave()
	g.hud.map.resize_map(false)
	g.settings.active = false
	g.stream.aboard = false
	g.on_flyover = false
	g.hot.clear()
	flow.clear()
	stop = i
	g.home.selection = i
	g.home.pinned = i
	g.life.gps = at
	g.pos = spawn
	g.stream.focus(spawn,true)
	g.stream.update(g,0.0)
	if not is_instance_valid(car) or not g.cars.has(car):
		car = g.spawn("rally",spawn,0,2)
		car.protected_ride = true
		g.arcade.garage.loan = car
		jet = MeshInstance3D.new()
		car.add_child(jet)
	car.heading = atan2(forward.x,forward.y)
	car.pos = spawn
	car.upper_deck = false
	car.altitude = 0
	car.velocity = Vector2.ZERO
	if g.riding!=car: g._board(car)
	else: rebuild(g)
	g.view._select(g,2)
	g.follow(0)
	g.pad.quarantine()
	g.guard_street_input()
	hint = 6.0

func rebuild(g: Node) -> void:
	var garage: RefCounted = g.arcade.garage
	owner = g.arcade.tour.slot
	garage.slot = owner
	flow.selected = g.arcade.storage.number(g.arcade.config,"ball",str(owner),0,0,4)
	garage.load_from(g.arcade.config,true)
	var setup: Rocket.Shore = garage.live
	garage.equip(g,car,setup)
	garage.load_from(g.arcade.config)
	rocket = Rocket.new(setup.Catalog.hull(setup.values[0]))
	rocket.install(setup.values)
	rocket.spawn(Vector3.ZERO,car.heading-PI)
	rocket.v = Vector3(car.velocity.x,0,car.velocity.y)
	rocket.fuel = 75
	car.altitude = 0
	remaining = 0
	valid_ground = 0
	recovery = car.pos
	recovery_yaw = car.heading
	var color: Color = Kit.ICE if g.arcade.tour.has(Tour.FINAL) else Tour.HUES[mini(2,stop/8)]
	jet.mesh = Kit.jets(g.street_material,color)
	jet.position = Vector3(0,rocket.half.y,-rocket.half.z)/rocket.shell_scale
	jet.hide()
	keys.load_prefs(g.arcade.config)
	keys.clear()
	car.sync()

func recover(g: Node) -> void:
	g.hot.clear()
	flow.clear()
	var energy := rocket.fuel
	rocket.spawn(Vector3.ZERO,recovery_yaw-PI)
	rocket.fuel = maxf(energy,35)
	car.velocity = Vector2.ZERO
	car.altitude = 0
	car.pos = recovery
	car.heading = recovery_yaw
	car.sync()
	g.pos = recovery
	g.view.boom = 0
	keys.clear()

func release() -> void:
	keys.clear()
	if is_instance_valid(jet): jet.hide()
	if is_instance_valid(car):
		car.altitude = 0
		car.scale = Vector3.ONE
		car.tilt = 0
		car.pitch = 0
		car.sync()
	flow.clear()

func launch(g: Node) -> void:
	if not near(g) or not rocket.grounded: return
	keys.clear()
	flow.clear()
	g.hot.clear()
	g.home.open(g)
	g.home.book = true
	g.home._select(stop)
	from_road = true
	g.home.start(g)

func key(g: Node,k: Key,down: bool) -> bool:
	if not ready(g): return false
	if down:
		match k:
			KEY_ENTER,KEY_KP_ENTER: launch(g); return true
			KEY_COMMA,KEY_BRACKETLEFT,KEY_PERIOD,KEY_BRACKETRIGHT:
				var by := -1 if k in [KEY_COMMA,KEY_BRACKETLEFT] else 1
				travel(g,posmod(stop+by,25 if g.arcade.tour.unlocked() else 24))
				return true
			KEY_F5: travel(g,stop); return true
			KEY_T:
				g.arcade.choose_ball(g,flow.selected+1)
				flow.selected = g.arcade.kind
				flow.serve(g)
				hint = 3.0
				return true
			KEY_F8:
				if rocket.grounded:
					g.home.open(g)
					g.home._launch(g,g.home.BUILD)
				return true
			KEY_F:
				if rocket.grounded: g.leave()
				return true
	return push(g,keys.key_action(k),down,k) or k==KEY_E

func push(g: Node,action: int,down: bool,source: int) -> bool:
	if action==Controls.CAR_RESET:
		if down: recover(g)
		return true
	if action in [Controls.JUMP,Controls.BOOST,Controls.SLIDE,Controls.LEFT_ROLL,Controls.RIGHT_ROLL] or action>=Controls.FORWARD:
		keys.enqueue(action,down,ticks,g.pad.axes,source)
		return true
	return false

func pad(g: Node,id: int,down: bool) -> bool:
	if not ready(g): return false
	if id==JOY_BUTTON_Y: return key(g,KEY_F,down)
	if id==JOY_BUTTON_DPAD_UP: return key(g,KEY_ENTER,down)
	if id==JOY_BUTTON_DPAD_DOWN: return key(g,KEY_F5,down)
	if id==JOY_BUTTON_DPAD_LEFT: return key(g,KEY_T,down)
	if id==JOY_BUTTON_DPAD_RIGHT: return key(g,KEY_BRACKETRIGHT,down)
	return push(g,keys.pad.find(id),down,-id-1)

func drive(g: Node,dt: float) -> void:
	var c := rocket
	remaining += dt
	hint = maxf(0,hint-dt)
	var base: Vector2 = car.pos
	c.p.x = 0
	c.p.z = 0
	c.v.x = car.velocity.x
	c.v.z = car.velocity.y
	var count := mini(12,floori((remaining+0.0000001)/Rocket.Profile.STEP))
	remaining = maxf(0,remaining-count*Rocket.Profile.STEP)
	for i in count:
		var data := keys.consume(ticks,g.pad.axes,c.shore!=null)
		keys.apply(c,data,true)
		ticks += 1
		c.step(Rocket.Profile.STEP,100,100,38)
		flow.shot(g,c,Rocket.Profile.STEP,base)
		if c.grounded and not c.boosting:
			var drift := c.sliding and absf(c.v.dot(c.frame.x))>2 and c.v.length()>7
			c.fuel = minf(100,c.fuel+(19 if drift else 6)*Rocket.Profile.STEP)
	car.velocity = Vector2(c.v.x,c.v.z)
	car.altitude = maxf(0,c.p.y-c.half.y)
	car.lock_angle = c.steer*0.49
	var face := c.face()
	if c.grounded or (c.flip<=0 and c.frame.y.y>0.15 and absf(face.y)<0.92):
		car.heading = atan2(face.x,face.z)
	car.brakes = c.slide or c.gas*c.face().dot(c.v)<-0.5
	if c.pressed: g.audio.play("ring",-20,1.26)
	if c.landed>5.0: g.audio.play("impact",-22)
	if c.grounded and g.Island.land(car.pos) and g.island.resolve(car.pos,car.radius,car.pos)==car.pos:
		valid_ground += dt
		if valid_ground>0.64:
			valid_ground = 0
			recovery = car.pos
			recovery_yaw = car.heading
	else: valid_ground = 0

func present(g: Node,dt: float) -> void:
	var c := rocket
	if not c.grounded:
		car.position += (Vector3.UP-c.frame.y)*c.half.y
		car.basis = c.frame*Basis(Vector3.UP,PI)
	car.basis = car.basis.orthonormalized()*Basis.from_scale(c.shell_scale)
	if car.wheel_paint:
		car.wheel_paint.set_shader_parameter("suspension",true)
		car.wheel_paint.set_shader_parameter("spin_angles",c.wheels.angles)
		car.wheel_paint.set_shader_parameter("compression",c.wheels.compression/c.shell_scale.y)
		car.wheel_paint.set_shader_parameter("locks",c.wheels.lock)
		car.wheel_paint.set_shader_parameter("braking",car.brakes)
	jet.visible = c.boosting
	if c.boosting: jet.scale.z = 1.4+0.15*sin(40*g.clock)
	flow.tick(g,c,dt)
	if flow.ball and keys.options.guide:
		var pos: Vector2 = car.pos-flow.origin
		flow.guide.project(c,flow.ball,750,750,52,Vector3(pos.x,c.p.y,pos.y))
	else: flow.guide.path.clear()
	g.audio.arena_motor(c,dt)

func draw(h: Control) -> void:
	var g: Node = h.game
	var pad_mode: bool = g.pad.active
	var title: String = g.home._name(Tour.ORDER[stop])
	var hu: int = g.Language.selected
	h.panel(Rect2(10,9,231,20),h.INK)
	h.font.text(h,Vector2(17,15),"%02d/25   "%(stop+1)+title,Kit.MINT)
	flow.draw(h,hu)
	if hint>0 or flow.ball:
		h.panel(Rect2(10,55,176,19),h.INK)
		var orb := flow.selected
		var text: String = ("LEFT  " if pad_mode else "T  ")+Flow.Orb.NAMES[orb]+"  /  "+Flow.Orb.TRAIT[orb][hu]
		h.font.text(h,Vector2(17,61),text,Flow.Orb.TINT[orb])
	var speed := "%d KM/H"%roundi(car.velocity.length()*3.6)
	h.panel(Rect2(499,9,131,45),h.INK)
	h.font.text(h,Vector2(564,15),speed,h.CREAM,2,true)
	h.panel(Rect2(508,40,90,6),Color("373657"))
	h.panel(Rect2(508,40,rocket.fuel*0.90,6),Kit.GOLD)
	h.font.text(h,Vector2(604,39),"%03d"%roundi(rocket.fuel),Kit.GOLD)
	var msg := ("A  JUMP    B  BOOST    X  SLIDE    Y  EXIT" if pad_mode else "SPACE  JUMP    SHIFT  BOOST    CTRL  SLIDE    F  EXIT")
	if hu: msg = "A  UGRÁS    B  TURBÓ    X  CSÚSZÁS    Y  KI" if pad_mode else "SPACE  UGRÁS    SHIFT  TURBÓ    CTRL  CSÚSZÁS    F  KI"
	if near(g):
		msg = ("DPAD UP" if pad_mode else "ENTER")+"  "+title+"    "+("DPAD RIGHT" if pad_mode else "< >")+g.home.t("  TRAVEL","  UTAZÁS")
	elif hint>0:
		msg = ("DPAD DOWN" if pad_mode else "F5")+g.home.t("  RETURN TO GATE    ","  VISSZA A KAPUHOZ    ")+("R3" if pad_mode else "R")+g.home.t("  RESET","  VISSZA")
	h.panel(Rect2(140,328,360,22),h.INK)
	h.font.text(h,Vector2(320,335),msg,h.CREAM,1,true)
