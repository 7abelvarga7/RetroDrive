extends RefCounted
# The same viewport, world and camera serve both projections. Never move
# the simulation actor or change a vehicle's gameplay visibility to look out.
const Cockpit := preload("res://art/cockpit.gd")
const OUTSIDE := 19
const NEAR := 0.08
const FAR := 128.0
var active := false
var requested := false
var yaw := 0.0
var pitch := 0.0
var relative_yaw := 0.0
var look_delay := 0.0
var motion := Vector2.ZERO
var eye := 1.55
var stride := 0.0
var sway := 0.0
var grade := 0.0
var lean := 0.0
var mounted := 0
var room := false
var hidden: Dictionary = {}
var cabin := Cockpit.new()
var captured := false
var focused := true

func setup(g: Node) -> void:
	g.scene.add_child(cabin)
	cabin.hide()
	g.get_window().focus_exited.connect(_blur)
	g.get_window().focus_entered.connect(_focus)

func _blur() -> void:
	focused = false
	release()

func _focus() -> void:
	focused = true

func release() -> void:
	motion = Vector2.ZERO
	if captured:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		captured = false

func free_look(g: Node) -> bool:
	return active and focused and not (g.race.menu() or g.settings.active or g.settings.running or g.hud.map.large or g.life.phone or g.campaign.planning or g.sandbox.menu or g.combat.wheel or g.motor_pool.shop or g.outcome!="" or g.missions.message!="" or (g.story and g.story.choosing))

func sync_mouse(g: Node) -> void:
	if not free_look(g):
		release()
	elif not captured and DisplayServer.get_name()!="headless" and not g.testing:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		captured = true

func toggle(g: Node) -> void:
	requested = not requested
	sync_mode(g)

func sync_mode(g: Node) -> void:
	# The customs preview must show the outside of the car.
	var on: bool = requested and not g.motor_pool.shop
	if active!=on:
		active = on
		motion = Vector2.ZERO
		g.ink.set_shader_parameter("perspective",on)
		g.camera.set_cull_mask_value(OUTSIDE,not on)
		if on:
			g.camera.set_perspective(67,NEAR,FAR)
			var f: Vector2 = g.facing
			yaw = atan2(-f.x,-f.y) if not f.is_zero_approx() else 0.0
			pitch = -0.095
			eye = 1.26 if g.sandbox.crouch else 1.55
			sway = 0.0
			stride = 0.0
			room = false
		else:
			_restore()
			mounted = 0
			cabin.hide()
			_show_actor(g,true)
			g.camera.set_orthogonal(360/g.layers.zoom,0.1,720 if g.layers.tall else 180)
			g.camera.rotation = Vector3(deg_to_rad(g.PITCH),PI/4,0)
			g.layers.project(g)
			g.island.vegetation.set_eye(false,Vector3.ZERO)
			g.focus = g.ground(g.pos)
			if g.riding: g.focus = g.riding.position
			elif g.stream.aboard: g.focus = g.stream.rail.position
			elif g.layers.roof.is_finite(): g.focus.y = g.regions.TERRACE
			elif g.on_flyover: g.focus.y = g.Terrain.flyover(g.pos)
		g.life.enclosure.visible = on
		g.follow(0)
		g.hud.queue_redraw()
	sync_mouse(g)

func _show_actor(g: Node,show: bool) -> void:
	var body := g.player.get_node_or_null("Civilian") as Node3D
	if body: body.visible = show

func _mask(mesh: VisualInstance3D) -> void:
	hidden[mesh] = mesh.layers
	mesh.layers = 1 << (OUTSIDE-1)

func _restore() -> void:
	for mesh: Variant in hidden:
		if is_instance_valid(mesh): mesh.layers = hidden[mesh]
	hidden.clear()

func _mount(g: Node) -> void:
	var vehicle: MeshInstance3D = g.stream.rail if g.stream.aboard else g.riding
	var id := vehicle.get_instance_id() if vehicle else 0
	if id!=mounted:
		_restore()
		mounted = id
		relative_yaw = 0
		grade = 0
		lean = 0
		look_delay = 0
		pitch = -0.085
		cabin.visible = vehicle!=null
		if vehicle:
			_mask(vehicle)
			for item in vehicle.find_children("*","MeshInstance3D",true,false):
				_mask(item)
			cabin.prepare(g)
		else:
			g.facing = forward()
	if room!=(g.life.inside!=""):
		room = not room
		yaw = 0 if room else PI
		pitch = -0.1
		g.facing = forward()

func forward() -> Vector2:
	return Vector2(-sin(yaw),-cos(yaw))

func walk(input: Vector2) -> Vector2:
	return input.limit_length().rotated(-yaw if active else -PI/4)

func look(g: Node,dt: float) -> void:
	_mount(g)
	var stick: Vector2 = g.pad.stick(true)
	# The vertical axis still controls aircraft lift.
	if g.riding and g.riding.flying: stick.y = 0
	var delta := motion*0.0026+stick*Vector2(2.95,2.12)*dt*(0.36+0.64*stick.length())
	motion = Vector2.ZERO
	if mounted:
		relative_yaw = clampf(relative_yaw-delta.x,-2.5,2.5)
		pitch = clampf(pitch-delta.y,-0.78,0.69)
		if delta.length_squared()>0:
			look_delay = 0.72
		else:
			look_delay = maxf(0,look_delay-dt)
			if look_delay<=0 and g.riding and g.riding.velocity.length_squared()>4:
				var weight := 1.0-exp(-dt*4.8)
				relative_yaw = lerpf(relative_yaw,0,weight)
				pitch = lerpf(pitch,-0.085,weight)
	else:
		yaw = wrapf(yaw-delta.x,-PI,PI)
		pitch = clampf(pitch-delta.y,-1.31,1.25)
		g.facing = forward()

func follow(g: Node,dt: float) -> void:
	_mount(g)
	_show_actor(g,false)
	var at: Vector3
	if mounted:
		var base: float
		if g.stream.aboard:
			var train: MeshInstance3D = g.stream.rail
			base = train.rotation.y+PI
			at = train.transform*Vector3(0,0.32,5.32)
		else:
			var car: Node3D = g.riding
			base = car.rotation.y+PI
			var w := 1.0-exp(-dt*12.0)
			grade = lerpf(grade,clampf(-car.rotation.x,-0.34,0.34),w)
			lean = lerpf(lean,clampf(-car.rotation.z*0.36,-0.066,0.066),w)
			at = car.transform*cabin.seat
		yaw = base+relative_yaw
		cabin.transform = Transform3D(Basis.from_euler(Vector3(grade,base,lean)),at)
		cabin.tick(g,dt)
	else:
		var height := 1.49 if g.life.current==1 else 1.55
		if g.sandbox.crouch: height -= 0.27
		if g.knocked_down>0: height = 0.47
		if g.sandbox.swim: height = 1.14
		eye = move_toward(eye,height,dt*3.8)
		var speed: float = g._motion(false).length() if g.knocked_down<=0 and not g.sandbox.swim and g.motor_pool.air_time<=0 else 0.0
		sway = move_toward(sway,speed,dt*7.0)
		stride = fmod(stride+dt*speed*(12.4 if g.running() else 8.8),TAU)
		at = g.player.position+Vector3.UP*(eye+0.014*sway*sin(stride*2))
		at += Vector3(cos(yaw),0,-sin(yaw))*(0.011*sway*sin(stride))
		if g.sandbox.swim: at = Vector3(g.pos.x,0.12,g.pos.y)
	g.focus = at
	g.camera.position = at
	g.camera.rotation = Vector3(pitch+grade,yaw,lean)
	g.island.vegetation.set_eye(true,at)
	g.ink.set_shader_parameter("haze",Vector3(g.daylight.night,g.daylight.sunset,g.weather.rain))
