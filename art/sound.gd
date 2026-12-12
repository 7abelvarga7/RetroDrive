extends Node
var sounds := {}
var players: Array[AudioStreamPlayer] = []
var channel := 0
var engine := AudioStreamPlayer.new()

func _ready() -> void:
	for key: String in ["impact","pop","boom","ring","siren","motor","skid","jingle"]:
		sounds[key] = synth(key)
	for i in 8:
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)
	engine.stream = sounds.motor
	engine.volume_db = -18
	add_child(engine)

func synth(key: String) -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_8_BITS
	sample.mix_rate = 16000
	var length: float = {"impact":0.2,"pop":0.09,"boom":0.85,"ring":0.36,"motor":0.4,"skid":0.28,"siren":0.7,"jingle":1.25}[key]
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
		if key == "motor":
			hz = 65
		if key == "skid":
			hz = 830+sin(f*23)*70
		phase += hz/16000.0
		if i%4 == 0:
			hiss = noise.randf_range(-1,1)
		var wave := signf(sin(TAU*phase))*0.32
		if key in ["impact","pop","boom","skid"]:
			wave += 0.64*hiss
		if key != "motor":
			wave *= pow(1-f,1.5)
		else:
			wave += 0.14*sin(phase*TAU*1.5)
		data.append(int(wave*112)&255)
	sample.data = data
	if key == "motor":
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

func motor(active: bool, speed: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if active and not engine.playing:
		engine.play()
	elif not active and engine.playing:
		engine.stop()
	engine.pitch_scale = 0.74+absf(speed)*0.077
