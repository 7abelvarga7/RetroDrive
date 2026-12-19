extends Node
var sounds := {}
var players: Array[AudioStreamPlayer] = []
var channel := 0
var road := preload("res://art/vehicle_audio.gd").new()
var engine := AudioStreamPlayer.new()
var turbine := AudioStreamPlayer.new()
var arena_gear := 0
var arena_rev := 0.0
var boost_mix := 0.0
var radio := AudioStreamPlayer.new()
var station := 0
var ticker := -1
var profile := "motor"
const MOTORS := {"motor":65,"bike":125,"truck":45,"boat":80,"heli":25,"plane":95,"jet":285}
const LENGTH := {"glass":0.48,"scrape":0.29,"impact":0.2,"pop":0.09,"boom":0.85,"ring":0.36,"skid":0.28,"siren":0.7,"jingle":1.25,
	"spray":0.74,"geyser":2.2,"splash":0.21,"hydraulic":0.33,"phone":0.19,"ui":0.065}
const NEWS := ["TALK 88  /  NOW CHARGING FOR THE FREEWAY","WEATHER  /  SUNNY WITH A CHANCE OF TOLLS","DOT'S  /  THE HOLE IN YOUR BAGEL IS FREE","TRAFFIC  /  THE TRAIN IS WINNING"]


func _ready() -> void:
	add_child(road)
	add_child(turbine)
	add_child(radio)
	radio.volume_db = -17
	if DisplayServer.get_name()=="headless":
		add_child(engine)
		return
	for key: String in LENGTH.keys()+MOTORS.keys():
		sounds[key] = synth(key)
	for i in 8:
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)
	turbine.stream = sounds.jet
	turbine.volume_db = -55
	engine.stream = sounds.motor
	engine.volume_db = -18
	add_child(engine)

func synth(key: String) -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_8_BITS
	sample.mix_rate = 16000
	var length: float = LENGTH.get(key,0.4)
	var is_engine := MOTORS.has(key)
	var data := PackedByteArray()
	var noise := RandomNumberGenerator.new()
	noise.seed = 34
	var phase := 0.0
	var hiss := 0.0
	for i in int(16000*length):
		var t := i/16000.0
		var f := t/length
		var hz := 122.0*(1-f)
		if key == "jingle":
			hz = [784,659,523,587,659,523][mini(5,int(f*6))]+sin(t*27)*13
		if key == "ring":
			hz = [523,659,784][mini(2,int(f*3))]
		if key == "siren":
			hz = 550+sin(f*TAU)*151
		if is_engine: hz = MOTORS[key]
		if key=="hydraulic": hz = 140+350*f
		if key=="phone": hz = 830 if f<0.45 else 1245
		if key=="ui": hz = 960-160*f
		if key == "skid":
			hz = 830+sin(f*23)*70
		phase += hz/16000.0
		if i%4 == 0:
			hiss = noise.randf_range(-1,1)
		var wave := signf(sin(TAU*phase))*0.32
		if key in ["impact","pop","boom","skid"]:
			wave += 0.64*hiss
		if key in ["spray","geyser","splash"]:
			wave = hiss*(0.51+0.16*sin(f*18))+sin(t*TAU*(410-125*f))*0.08
		if key=="glass":
			# A short burst followed by staggered, inharmonic tinkles.
			wave = noise.randf_range(-0.43,0.43)*exp(-t*20)
			for j in 7:
				var age := t-j*(0.013+0.003*j)
				if age>0:
					wave += 0.18*sin(age*TAU*(3810-j*332))*exp(-age*(19+j))
		elif key=="scrape":
			wave = 0.43*hiss+0.23*sin(phase*TAU*2.1)+0.16*noise.randf_range(-1,1)
		if not is_engine:
			wave *= pow(1-f,1.5)
		else:
			wave += 0.14*sin(phase*TAU*1.5)
			if key=="heli": wave *= 0.38+0.62*absf(sin(t*TAU*5))
			if key in ["boat","jet"]: wave = wave*0.64+hiss*0.18
			if key=="truck": wave += 0.15*sin(phase*PI)
		data.append(int(wave*112)&255)
	sample.data = data
	if is_engine:
		sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sample.loop_end = data.size()
	return sample

func play(key: String, db := -8.0, pitch_scale := 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var player := players[channel]
	player.stream = sounds[key]
	player.volume_db = db
	player.pitch_scale = pitch_scale
	player.play()
	channel = (channel+1)%players.size()

func update_vehicle(game: Node,dt: float,pedal: float) -> void:
	if game.outcome!="":
		motor(false,0)
		return
	road.update(game,dt,pedal)
	var car: Node = game.riding
	if car and (car.flying or car.category=="boat"):
		motor(true,car.velocity.length(),"jet" if car.kind=="jet" else car.category)
	elif engine.playing: engine.stop()

func collision(speed: float) -> void:
	if road.crash_lock>0: return
	road.crash(speed)
	if speed>=13: play("glass",lerpf(-23,-13,clampf((speed-13)/15,0,1)),0.95+minf(0.22,speed*0.006))

# The continuous engine layer survives taps of boost. Gear hysteresis keeps
# a small throttle adjustment from repeatedly triggering a shift.
func arena_motor(car: RefCounted,dt: float) -> void:
	var road_speed: float = absf(car.v.dot(car.face()))
	var compact: bool = car.setup and car.Shore.Catalog.small(car.setup.values[0])
	var limit: float = car.shore.cruise if car.shore else car.Profile.CRUISE
	var bands := road_speed/maxf(8,limit*0.94)*(1 if compact else 5)
	var before := arena_gear
	if compact: arena_gear = 0
	elif car.grounded:
		if bands>arena_gear+1.08: arena_gear = mini(4,floori(bands))
		elif bands<arena_gear-0.19: arena_gear = clampi(floori(bands+0.19),0,4)
	var load := 1.0 if car.boosting else absf(car.gas)
	var target := clampf((bands-arena_gear)*0.76+load*(0.32 if car.grounded else 0.78),0,1)
	if before!=arena_gear: arena_rev *= 0.68
	arena_rev = lerpf(arena_rev,target,1.0-exp(-dt*12.0))
	boost_mix = move_toward(boost_mix,float(car.boosting),dt*(9 if car.boosting else 4))
	if DisplayServer.get_name()=="headless": return
	motor(true,arena_rev*23.0,"bike" if compact else ("truck" if car.body==2 else "motor"))
	engine.volume_db = -25+5*load+arena_rev*2
	if boost_mix>0.001:
		turbine.volume_db = linear_to_db(boost_mix)-24.0
		turbine.pitch_scale = 0.78+0.53*minf(1,car.v.length()/car.MAX_SPEED)
		if not turbine.playing: turbine.play()
	elif turbine.playing: turbine.stop()

func motor(active: bool, speed: float,kind := "motor") -> void:
	if not active:
		road.silence()
		arena_gear = 0
		arena_rev = 0
		boost_mix = 0
		if turbine.playing: turbine.stop()
		engine.volume_db = -18
	if DisplayServer.get_name() == "headless":
		return
	if active and profile!=kind:
		profile = kind
		engine.stream = sounds.get(kind,sounds.motor)
	if active and not engine.playing:
		engine.play()
	elif not active and engine.playing:
		engine.stop()
	engine.pitch_scale = minf(2.6,0.74+absf(speed)*(0.024 if kind in ["plane","jet","heli"] else 0.063))

func program(channel_id: int) -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.mix_rate = 12000
	sample.format = AudioStreamWAV.FORMAT_8_BITS
	var data := PackedByteArray()
	var beat := 1500 if channel_id!=2 else 1350
	data.resize(64*beat)
	var notes := [0,7,12,15,10,7,14,12]
	var bass := [110.0,82.41,98.0,73.42]
	var noise := RandomNumberGenerator.new()
	noise.seed = channel_id
	for i in data.size():
		var tick := i/beat
		var t := float(i%beat)/12000
		var env := 1.0-float(i%beat)/beat
		var root: float = bass[tick/16]
		var hz := root*pow(2.0,notes[tick%8]/12.0)
		var voice := sin(t*TAU*hz)
		var wave := 0.19*sin(t*TAU*root)*env
		if channel_id==1:
			wave += (0.23*voice+0.14*sin(t*TAU*hz*2.01))*env
		elif channel_id==2:
			wave += clampf((sin(t*TAU*root*2)+sin(t*TAU*root*3))*0.3,-0.32,0.32)*env
		elif tick%7<5:
			wave = (0.3*voice+0.13*sin(t*TAU*(500+tick%5*97)))*sin(PI*env)
		if channel_id!=3:
			if tick%4==0: wave += 0.45*sin(t*TAU*(115-550*t))*env*env
			if tick%2==0: wave += noise.randf_range(-1,1)*pow(env,6)*(0.35 if tick%8==4 else 0.12)
		data[i] = clampi(int(wave*116),-127,127)&255
	sample.data = data
	sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sample.loop_end = data.size()
	return sample

func tune(g: Node) -> void:
	if station!=g.life.station:
		station = g.life.station
		ticker = -1
		radio.stop()
		if station!=0 and DisplayServer.get_name()!="headless":
			if not sounds.has(station): sounds[station] = program(station)
			radio.stream = sounds[station]
			radio.play()
	if station==3 and int(g.clock/6)!=ticker:
		ticker = int(g.clock/6)
		g.life.captions = NEWS[ticker%NEWS.size()]
