extends RefCounted
# The same viewport, world and camera serve both projections. Never move
# the simulation actor or change a vehicle's gameplay visibility to look out.
const Cockpit := preload("res://art/cockpit.gd")
const OUTSIDE := 19
const NEAR := 0.08
const FAR := 128.0
const TRACK_FAR := 276.0
var active := false
var mode := 0
var boom := 0.0
var chase_speed := 0.0
var filtered_y := INF
var factor := 1.0
var requested := false
var yaw := 0.0
var pitch := 0.0
var relative_yaw := 0.0
var look_delay := 0.0
var look_rate := Vector2.ZERO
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
	look_rate = Vector2.ZERO
	motion = Vector2.ZERO
	if captured:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		captured = false

func free_look(g: Node) -> bool:
	return active and focused and not (g.home.active or g.arcade.active or g.atelier.active or g.race.menu() or g.settings.active or g.settings.running or g.hud.map.large or g.life.phone or g.campaign.planning or g.sandbox.menu or g.combat.wheel or g.motor_pool.shop or g.outcome!="" or g.missions.message!="" or (g.story and g.story.choosing))

func sync_mouse(g: Node) -> void:
	if not free_look(g):
		release()
	elif not captured and DisplayServer.get_name()!="headless" and not g.testing:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		captured = true

func toggle(g: Node) -> void:
	_select(g,0 if requested else 1)

func cycle(g: Node) -> void:
	_select(g,(mode+1)%4)

func _select(g: Node,next: int) -> void:
	_restore()
	_show_actor(g,true)
	cabin.hide()
	mounted = 0
	boom = 0
	filtered_y = INF
	look_rate = Vector2.ZERO
	mode = next
	requested = mode!=0
	if requested: active = false
	sync_mode(g)

func _resolution(g: Node,on: bool) -> void:
	# Keep the canvas in logical 640 x 360 coordinates. Render one
	# perspective sample per display pixel on full HD screens.
	var next := 1.0
	if on:
		var screen: Vector2i = g.get_window().size
		next = 3.0 if screen.x>=1920 and screen.y>=1080 and DisplayServer.get_name()!="headless" else 2.0
	if factor==next: return
	factor = next
	g.pixels.size = Vector2i(Vector2(640,360)*factor)
	g.pixels.msaa_3d = Viewport.MSAA_2X if on else Viewport.MSAA_4X
	g.pixels.canvas_transform = Transform2D.IDENTITY.scaled(Vector2.ONE*factor)
	g.size = Vector2(g.pixels.size)
	g.scale = Vector2.ONE/factor
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if on else CanvasItem.TEXTURE_FILTER_NEAREST

func sight_range(g: Node) -> void:
	var depth := TRACK_FAR if g.race.site and g.race.route.competition else FAR
	if active: g.camera.far = depth
	g.ink.set_shader_parameter("far_plane",depth)

func sync_mode(g: Node) -> void:
	# The customs preview must show the outside of the car.
	var on: bool = requested and not g.motor_pool.shop
	_resolution(g,on)
	if active!=on:
		active = on
		motion = Vector2.ZERO
		g.daylight.skybox.filter = on
		g.camera.set_cull_mask_value(18,on)
		g.ink.set_shader_parameter("perspective",on)
		g.camera.set_cull_mask_value(OUTSIDE,not on)
		if on:
			g.camera.set_perspective(67,NEAR,FAR)
			sight_range(g)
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
		boom = 0
		filtered_y = INF
		chase_speed = 0
		_restore()
		mounted = id
		look_rate = Vector2.ZERO
		relative_yaw = 0
		grade = 0
		lean = 0
		look_delay = 0
		pitch = -0.085
		cabin.visible = vehicle!=null and mode==1
		if vehicle and mode==1:
			_mask(vehicle)
			for item in vehicle.find_children("*","MeshInstance3D",true,false):
				_mask(item)
			cabin.prepare(g)
		elif vehicle:
			yaw = vehicle.rotation.y+PI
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
	# Ease fine adjustments but let a full throw turn to the rear in
	# under a second. Only the right stick controls camera orientation.
	var response := stick*(0.42+0.58*stick.length())
	var target := response*Vector2(3.96 if mounted else 3.2,2.04)
	look_rate = look_rate.lerp(target,1.0-exp(-dt*(23.0 if stick!=Vector2.ZERO else 36.0)))
	if look_rate.length_squared()<0.00001: look_rate = Vector2.ZERO
	var delta := motion*0.0026+look_rate*dt
	motion = Vector2.ZERO
	if mounted:
		relative_yaw = wrapf(relative_yaw-delta.x,-PI,PI)
		pitch = clampf(pitch-delta.y,-0.98,0.92)
		if delta.length_squared()>0:
			look_delay = 1.35
		else:
			look_delay = maxf(0,look_delay-dt)
			# Preserve a manual rearward view while backing up. Recenter
			# only when driving forward, not on reverse or sideways speed.
			if look_delay<=0 and g.riding and g.riding.velocity.dot(g.riding.forward())>4.0:
				var weight := 1.0-exp(-dt*3.1)
				relative_yaw = lerp_angle(relative_yaw,0,weight)
				pitch = lerpf(pitch,-0.085,weight)
	else:
		yaw = wrapf(yaw-delta.x,-PI,PI)
		pitch = clampf(pitch-delta.y,-1.31,1.25)
		if mode==1 or room: g.facing = forward()

func follow(g: Node,dt: float) -> void:
	_mount(g)
	if mode>=2 and not room:
		_chase(g,dt)
		return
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
			base = car.heading+PI if g.tour_drive.driving(g) else car.rotation.y+PI
			var w := 1.0-exp(-dt*12.0)
			grade = lerpf(grade,clampf(-car.rotation.x,-0.34,0.34),w)
			lean = lerpf(lean,clampf(-car.rotation.z*0.09,-0.066,0.066),w)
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
		at = g.player.position+Vector3.UP*(eye+0.004*sway*sin(stride*2))
		at += Vector3(cos(yaw),0,-sin(yaw))*(0.003*sway*sin(stride))
		if g.sandbox.swim: at = Vector3(g.pos.x,0.12,g.pos.y)
	# Low-pass road seams, but never drag the camera between teleports.
	if not is_finite(filtered_y) or absf(filtered_y-at.y)>0.42 or dt<=0:
		filtered_y = at.y
	filtered_y = lerpf(filtered_y,at.y,1.0-exp(-dt*23))
	at.y = filtered_y
	if mounted: cabin.position = at
	g.focus = at
	g.camera.position = at
	g.camera.rotation = Vector3(pitch+grade,yaw,lean)
	g.island.vegetation.set_eye(true,at)
	g.ink.set_shader_parameter("haze",Vector3(g.daylight.night,g.daylight.sunset,g.weather.rain))

# Sweep a short boom through the same streamed collision grid as the car.
# Obstructions shorten it immediately. Clearing a wall eases the lens out.
func _chase(g: Node,dt: float) -> void:
	_show_actor(g,true)
	var wide := mode==3
	var target: Vector3 = g.player.position+Vector3.UP*1.25
	var desired := 5.2 if wide else 2.95
	var chase: bool = mounted and g.riding and not g.stream.aboard and not g.riding.flying and g.riding.category!="boat"
	if chase:
		var profile: RefCounted = g.riding.shore_setup if g.riding.shore_setup else g.arcade.garage.live
		chase = profile.values[profile.CAMERA]==1
	var offset := 0.0
	var lead := 0.0
	var weight := 1.0 if boom==0 or dt==0 else 1.0-exp(-dt*4.0)
	var fov := 67.0
	if mounted:
		var vehicle: Node3D = g.stream.rail if g.stream.aboard else g.riding
		var distance := 4.5 if g.stream.aboard else clampf(g.riding.half_axis,0.65,4.2)
		target = vehicle.position+Vector3.UP*(1.15+distance*0.23)
		desired = distance+(8.4 if wide else 4.75)
		var road_yaw: float = vehicle.heading if g.tour_drive.driving(g) else vehicle.rotation.y
		var heading := road_yaw+PI+relative_yaw
		if g.riding and not g.stream.aboard and not g.riding.flying:
			var velocity: Vector2 = g.riding.velocity
			var speed: float = velocity.dot(g.riding.forward())

			chase_speed = lerpf(chase_speed,smoothstep(7,42,speed),weight)
			desired += chase_speed*(1.35 if wide else 0.86)
			target.y += chase_speed*0.32
			# Keep the road ahead in view during a slide. Manual look wins.
			if chase:
				var compact: bool = g.riding.shore_setup and g.riding.shore_setup.Catalog.small(g.riding.shore_setup.values[0])
				var board: bool = compact and g.riding.shore_setup.values[0]==8
				var range_m := 5.7 if board else (6.5 if compact else 7.5)
				var height := 2.55 if board else (2.95 if compact else 3.60)
				var extra := maxf(distance-1.6,0.0)
				var trail := range_m+extra+chase_speed*1.25+(2.6 if wide else 0.0)
				height += 0.28*chase_speed+(1.45 if wide else 0.0)
				offset = atan2(height,trail)
				desired = Vector2(trail,height).length()
				target = vehicle.position+Vector3.UP*(0.90+extra*0.36)
				lead = 2.0+1.55*chase_speed
				fov = lerpf(65,73,chase_speed)
			elif speed>5 and look_delay<=0:
				var slip := wrapf(atan2(velocity.x,velocity.y)-road_yaw,-PI,PI)
				heading += clampf(slip,-0.65,0.65)*smoothstep(5,16,speed)*0.43
		yaw = lerp_angle(yaw,heading,1.0 if boom==0 or dt==0 else 1.0-exp(-dt*(18.0 if look_delay>0 else (7.0 if chase else 9.5))))
	var tilt := clampf(pitch- (0.23 if wide else 0.145),-1.08,0.24)
	g.camera.fov = lerpf(g.camera.fov,fov,weight)
	if chase: tilt = clampf(pitch+0.085-offset,-1.15,0.28)
	if g.race.site and g.riding and g.riding.dynamics:
		var d: RefCounted = g.riding.dynamics
		var facing := Vector2(sin(yaw),cos(yaw))
		# Track the hill under the car without following every suspension
		# movement over a kerb, or pointing at the sky during a jump.
		var grade_target: float = atan(d.road.grade(d.progress+4.0))*d.road.dir(d.progress).dot(g.riding.forward())
		grade = lerpf(grade,grade_target,1.0 if dt<=0 else 1.0-exp(-dt*7))
		tilt -= grade*facing.dot(g.riding.forward())
		if d.road.tunnels[d.road.station(d.progress)]: tilt = maxf(tilt,-0.5)
	var back := Basis.from_euler(Vector3(tilt,yaw,0)).z
	var allowed := desired
	for i in range(1,ceili(desired/0.32)+1):
		var length := minf(i*0.32,desired)
		var probe := target+back*length
		var p := Vector2(probe.x,probe.z)
		var blocked := false
		if g.race.site:
			blocked = g.race.site.blocks(p,0.26)
			if g.riding and g.riding.dynamics:
				var road: RefCounted = g.race.route
				var station: float = road.project(p,g.riding.dynamics.progress)
				var x: float = road.side(station).dot(p-road.at(station))
				var above: float = probe.y-road.road(station,x)
				var tunnel: bool = road.tunnels[road.station(station)]!=0
				if above<0.32 or (tunnel and above>7.5): blocked = true
				if absf(x)>road.rail(station,x)-0.18 and (tunnel or above<1.24): blocked = true
		else:
			if not g.layers.roof.is_finite() and probe.y<g.Terrain.floor_level(p)+0.4:
				blocked = true
			if g.Terrain.frontier.bore(p) and probe.y>g.Terrain.floor_level(p)+5.0:
				blocked = true
			if g.island.motorpark and g.island.motorpark.blocks(p,0.26): blocked = true
			for r: Rect2 in g.island.cells.get(Vector2i((p/16).floor()),[]):
				if r.grow(0.26).has_point(p):
					blocked = true
					break
			if g.island.vegetation.resolve(p,0.28,p+Vector2.ONE)!=p: blocked = true
		if blocked:
			allowed = maxf(0.35,length-0.42)
			break
	if boom<=0 or dt<=0 or allowed<boom: boom = allowed
	else: boom = lerpf(boom,allowed,1.0-exp(-dt*(7.0 if chase else 5.2)))
	# Keep the rear window below the sight line when backed against a wall.
	var lift := maxf(0.0,1.0-boom/3.5) if mounted else 0.0
	g.focus = target
	g.camera.position = target+back*boom+Vector3.UP*lift
	if chase:
		var aim := target-Basis(Vector3.UP,yaw).z*lead*smoothstep(0.7,desired,boom)
		g.camera.look_at(aim,Vector3.UP)
	else: g.camera.rotation = Vector3(tilt-lift*0.48,yaw,0)
	g.island.vegetation.set_eye(true,g.camera.position)
	g.ink.set_shader_parameter("haze",Vector3(g.daylight.night,g.daylight.sunset,g.weather.rain))
