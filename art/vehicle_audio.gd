extends Node

const BANK := "res://assets/audio/vehicles/Vehicles_Engines_SFX_FREE_Lite_34/OGG/"
const GROUPS := {
	"Engines":["idle_loop","truck_idle","gear_shift","start_up","shut_off","accelerate","rev","turbo_blowoff"],
	"Horns_Doors":["horn","truck_horn","door_close"],
	"Motorbike_Racing":["motorbike_rev","drive_by","race_pass"],
	"Tires_Crashes":["air_brake","car_crash","tire_skid"]
}
const Car := preload("res://simulation/car.gd")
var clips := {}
var audible := DisplayServer.get_name()!="headless" and not "Dummy" in OS.get_cmdline_args()
var engine := AudioStreamPlayer.new()
var tires := AudioStreamPlayer.new()
var surface_audio := preload("res://art/road_noise.gd").new()
var events: Array[AudioStreamPlayer] = []
var roadside: Array[AudioStreamPlayer3D] = []
var event_index := 0
var vehicle := 0
var pitch := 1.0
var gear := 1
var RPM := 800.0
var last_speed := 0.0
var startup := 0.0
var shift_lock := 0.0
var horn_lock := 0.0
var crash_lock := 0.0
var traffic_lock := 0.0
var pass_lock := 0.0
var idle := "idle_loop"
var heavy := false
var bike := false
var cylinders := 4
var previous_load := 0.0

func _ready() -> void:
	for group: String in GROUPS:
		for key: String in GROUPS[group]:
			var pair := []
			for variant in [1,2]:
				var clip := load(BANK+"%s/%s/%s_0%d.ogg"%[group,key,key,variant]) as AudioStreamOggVorbis
				clip.loop = key in ["idle_loop","truck_idle","motorbike_rev"]
				pair.append(clip)
			clips[key] = pair
	add_child(engine)
	add_child(tires)
	add_child(surface_audio)
	for i in 6:
		var channel := AudioStreamPlayer.new()
		add_child(channel)
		events.append(channel)

func event(key: String,db: float,ratio := 1.0) -> void:
	var channel := events[event_index]
	channel.stream = clips[key][event_index%2]
	channel.volume_db = db
	channel.pitch_scale = ratio
	if audible: channel.play()
	event_index = (event_index+1)%events.size()

func silence() -> void:
	engine.stop()
	tires.stop()
	surface_audio.silence()
	for voice: AudioStreamPlayer3D in roadside:
		if is_instance_valid(voice): voice.stop()

func change(car: Car) -> void:
	silence()
	if vehicle:
		event("shut_off",-18,pitch)
		if not bike: event("door_close",-12)
	vehicle = 0
	if not car: return
	vehicle = car.get_instance_id()
	heavy = car.category=="truck" and car.kind not in ["surf","patrol4"] or car.kind in ["van","tow","swat","ambulance","garbage","firetruck"]
	bike = car.category in ["bike","quad"]
	cylinders = int(car.fleet.registry[car.kind].get("cylinders",8 if car.category=="exotic" else (6 if car.kind in ["taxi","pickup","suv","cruiser"] else 4)))
	idle = "truck_idle" if heavy else ("motorbike_rev" if bike else "idle_loop")
	pitch = 0.83 if heavy else float({0:1.32,1:0.85,4:1.07,6:0.95,8:0.76}.get(cylinders,1.0))
	gear = 1
	last_speed = car.velocity.length()
	RPM = 800.0
	shift_lock = 0.4
	previous_load = 0
	startup = 1.25
	engine.stream = clips[idle][1 if cylinders in [6,8] else 0]
	engine.pitch_scale = pitch
	engine.volume_db = -48
	if not bike: event("door_close",-11)
	if cylinders: event("start_up",-17,pitch)

func crash(speed: float) -> void:
	if crash_lock>0: return
	crash_lock = 0.22
	event("car_crash",lerpf(-24,-6,clampf(speed/27,0,1)),1.1-clampf(speed/90,0,0.34))

func honk(game: Node) -> void:
	if horn_lock>0 or not game.riding or game.riding.flying or game.riding.category=="boat": return
	horn_lock = 1.8 if heavy else 0.85
	event("truck_horn" if heavy else "horn",-14)
	for npc: Dictionary in game.traffic.walkers:
		var offset: Vector2 = npc.pos-game.pos
		if offset.length_squared()<95 and npc.down<=0 and not npc.get("off_shift",false):
			if game.riding.upper_deck!=npc.get("upper",false) and game.Terrain.flyover(npc.pos)>1.6: continue
			if game.riding.velocity.length_squared()<9 and int(npc.sprite.get_meta("variant",0))%3==0:
				npc.greeting = 1.12
				continue
			npc.fear = 0.79
			npc.escape = offset.normalized()

func update(game: Node,dt: float,throttle: float) -> void:
	crash_lock = maxf(0,crash_lock-dt)
	horn_lock = maxf(0,horn_lock-dt)
	if audible: _traffic(game,dt)
	var car: Car = game.riding
	if car and (car.wreck or car.flying or car.category=="boat"): car = null
	var current := car.get_instance_id() if car else 0
	if current!=vehicle: change(car)
	if not car: return
	if audible: surface_audio.update(car,dt)
	var speed := car.velocity.length()
	var load_factor := absf(throttle)
	var wheel_speed := absf(car.forward().dot(car.velocity))
	var gearing := float(car.tune.get("gears",1.0))*(1.46 if car.circuit else 1.0)
	var span := maxf(3.0,car.speed_limit*gearing*(1.25 if car.mods.has("ENGINE") else 1.0)/5)
	var reverse := car.forward().dot(car.velocity)< -0.5
	var target := 1 if reverse else clampi(1+int(wheel_speed/span),1,5)
	if throttle*car.velocity.dot(car.forward())< -0.3: load_factor = 0
	shift_lock = maxf(0,shift_lock-dt)
	if car.dynamics:
		target = car.dynamics.box.select(car.forward().dot(car.velocity)) if not car.dynamics.box.shift else car.dynamics.box.gear
		if target!=gear and cylinders and not reverse: event("gear_shift",-14,pitch)
		gear = target
	elif cylinders and target!=gear and shift_lock<=0 and (target>gear or wheel_speed<(gear-1.14)*span):
		gear = target
		shift_lock = 0.31
		if not reverse: event("gear_shift",-14,pitch)
	var rev := clampf(wheel_speed/(span*5),0,1)
	if cylinders:
		if reverse: rev = clampf(rev*1.88,0,1)
		elif gear==1: rev = minf(wheel_speed/span,1)
		else: rev = 0.52+0.48*clampf(wheel_speed/span-(gear-1),0,1)
	if car.dynamics:
		rev = car.dynamics.box.rpm
		load_factor *= 1.0-0.66*sin(PI*car.dynamics.box.shift/car.dynamics.box.duration)
	var desired := 780+rev*(3150 if heavy else 4890)+860*load_factor
	RPM = lerpf(RPM,desired,1-exp(-dt*6.8))
	startup = maxf(0,startup-dt)
	if audible and not engine.playing: engine.play()
	engine.pitch_scale = pitch*clampf(0.79+RPM/5500.0,0.78,2.05)
	var gain := -25.0+rev*4+load_factor*3-minf(1,startup)*18
	if not cylinders: gain -= 12
	engine.volume_db = move_toward(engine.volume_db,gain,dt*36)
	if heavy and last_speed>1.0 and speed<=1.0: event("air_brake",-12)
	if previous_load>0.7 and load_factor<0.2 and car.mods.has("TURBO") and speed>14: event("turbo_blowoff",-13)
	if shift_lock>0.1: engine.pitch_scale *= 1.0-0.12*sin(PI*minf(1.0,shift_lock/0.31))
	if previous_load<0.15 and load_factor>0.8 and startup<=0 and not bike and cylinders:
		if speed<1.8: event("rev",-25,pitch)
		elif speed<8: event("accelerate",-24,pitch)
	previous_load = load_factor
	last_speed = speed
	var slip := absf(car.velocity.cross(car.forward()))
	var skid := clampf(maxf(slip-1.8,(speed-5)*0.55 if game.braking() else 0)/7.5,0,1)
	if car.dynamics:
		var road := car.dynamics
		skid = maxf(skid,road.slip*0.68*smoothstep(5,16,speed))
		if not road.contact: skid = 0
		elif road.surface!=road.Book.TARMAC: skid *= 0.39
	if audible and skid>0 and not tires.playing:
		tires.stream = clips.tire_skid[gear%2]
		tires.volume_db = -36
		tires.play()
	tires.pitch_scale = 0.88+skid*0.31
	tires.volume_db = move_toward(tires.volume_db,-42+skid*28,dt*96)
	if skid<=0 and tires.volume_db<=-41: tires.stop()

func _traffic(game: Node,dt: float) -> void:
	pass_lock -= dt
	traffic_lock -= dt
	if roadside.is_empty():
		for i in 2:
			var voice := AudioStreamPlayer3D.new()
			voice.max_distance = 33
			voice.unit_size = 6
			voice.max_db = -22
			game.camera.add_child(voice)
			roadside.append(voice)
	for voice: AudioStreamPlayer3D in roadside:
		if voice.playing:
			var source: Variant = voice.get_meta("source").get_ref()
			if not is_instance_valid(source):
				voice.stop()
				continue
			var delta: Vector2 = source.pos-game.pos
			# Put the listener at street level despite the high orthographic camera.
			var view := delta.rotated(PI/4)
			voice.position = Vector3(view.x,view.y*0.56,-3-absf(view.y)*0.75)
	if pass_lock>0 and traffic_lock>0: return
	for car: Car in game.cars:
		if car.pilot.is_empty() or car.pos.distance_squared_to(game.pos)>350: continue
		if car.pilot not in ["traffic","coast","line","response"]: continue
		var approach: Vector2 = game.pos-car.pos
		if pass_lock<=0 and car.velocity.length()>6 and car.velocity.dot(approach)>3 and absf(car.forward().cross(approach))<8:
			_play_at(roadside[0],car,"drive_by" if car.velocity.length()<14 else "race_pass",-24)
			pass_lock = 3.8
		if traffic_lock<=0 and car.blocked_time>2.8:
			_play_at(roadside[1],car,"truck_horn" if car.category=="truck" else "horn",-24)
			traffic_lock = 9.5

func _play_at(voice: AudioStreamPlayer3D,car: Car,key: String,db: float) -> void:
	voice.set_meta("source",weakref(car))
	voice.volume_db = db
	voice.stream = clips[key][car.tint%2]
	voice.play()
