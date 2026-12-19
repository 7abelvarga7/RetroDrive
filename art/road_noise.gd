extends Node
# Independent rolling, wind and rumble-strip layers. The three short PCM
# loops are built once. They share the vehicle mute and pause path.
const Car := preload("res://simulation/car.gd")
const Book := preload("res://racing/roadbook.gd")
const HZ := 16000
const AIR := 0
const STONES := 1
const RIBS := 2
var voices: Array[AudioStreamPlayer] = []

func _loop(layer: int) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1529+layer
	var low := 0.0
	var mid := 0.0
	var envelope := 0.0
	var data := PackedByteArray()
	data.resize(HZ*2)
	for i in HZ:
		var noise := rng.randf_range(-1,1)
		low += 0.035*(noise-low)
		mid += 0.29*(noise-mid)
		var sample := 1.65*low+0.12*mid
		if layer==STONES:
			if rng.randf()<0.012: envelope = rng.randf_range(0.18,0.84)
			sample = (mid-low)*0.46+(noise-mid)*envelope
			envelope *= 0.89
		elif layer==RIBS:
			var phase := i*TAU/HZ
			sample = (0.53*sin(phase*83)+0.22*sin(phase*139)+0.21*mid)*(0.58+0.4*cos(phase*14))
		var gate := smoothstep(0,90,mini(i,HZ-1-i))
		data.encode_s16(i*2,roundi(clampf(sample*gate,-1,1)*32760))
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = HZ
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = HZ
	wave.data = data
	return wave

func _mix(layer: int,amount: float,pitch: float,dt: float) -> void:
	var sound := voices[layer]
	var goal := clampf(amount,0,1)*0.12
	var volume := lerpf(db_to_linear(sound.volume_db),goal,1-exp(-dt*13))
	sound.volume_db = linear_to_db(maxf(volume,0.0001))
	sound.pitch_scale = clampf(pitch,0.52,1.9)
	if volume>0.0007:
		if not sound.playing: sound.play()
	elif sound.playing: sound.stop()

func silence() -> void:
	for voice in voices:
		voice.stop()
		voice.volume_db = -80

func update(c: Car,dt: float) -> void:
	var d := c.dynamics
	if not d:
		if not voices.is_empty() and voices.any(func(v: AudioStreamPlayer) -> bool: return v.playing): silence()
		return
	if voices.is_empty():
		for layer in 3:
			var voice := AudioStreamPlayer.new()
			voice.stream = _loop(layer)
			voice.volume_db = -80
			add_child(voice)
			voices.append(voice)
	var speed := c.velocity.length()
	var roll := smoothstep(2,27,speed) if d.contact else 0.0
	var air := (c.velocity-d.wind).length()
	var exposed := 0.24 if d.road.tunnels[d.road.station(d.progress)] else 1.0
	_mix(AIR,smoothstep(8,78,air)*exposed*(1-0.44*d.draft),0.73+air/106,dt)
	var deep := d.deposit[d.deposit.max_axis_index()]
	var grit := maxf(d.off_track,0.34+0.54*deep if d.loose else 0)
	if d.surface==Book.WET: grit = 0.23+deep*0.52
	_mix(STONES,grit*roll,0.78+speed*0.014 if d.surface!=Book.WET else 1.72,dt)
	_mix(RIBS,maxf(d.kerb*0.66,d.off_track*0.33)*roll,0.62+speed/56,dt)
