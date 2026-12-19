extends RefCounted
const Profile := preload("res://simulation/afterburn/profile.gd")
const KEYS := [KEY_SPACE,KEY_SHIFT,KEY_CTRL,KEY_Q,KEY_E,KEY_TAB,KEY_V,KEY_R,KEY_F,KEY_T,KEY_G,KEY_W,KEY_S,KEY_A,KEY_D]
const PAD := [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_X,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_Y,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_RIGHT_STICK,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]
enum {JUMP,BOOST,SLIDE,LEFT_ROLL,RIGHT_ROLL,CAM,REAR,CAR_RESET,BALL_RESET,CYCLE,LOB,FORWARD,REVERSE,LEFT,RIGHT,PEDAL_UP,PEDAL_DOWN}
const ALIASES := {KEY_UP:PEDAL_UP,KEY_DOWN:PEDAL_DOWN,KEY_LEFT:LEFT,KEY_RIGHT:RIGHT,KEY_C:RIGHT_ROLL}
const BINDINGS_VERSION := 3
const PREFS := {
	"steer":[1.4,0.5,2.5,0.05],"air":[1.4,0.5,2.5,0.05],"dead":[0.07,0.0,0.35,0.01],"dodge":[0.7,0.2,0.95,0.05],
	"shore_dead":[0.15,0,0.35,0.01],"shore_dodge":[sqrt(0.13),0.2,0.95,0.01],
	"fov":[110,80,120,1],"distance":[2.7,1.8,5.0,0.1],"height":[1.0,0.5,2.5,0.05],"pitch":[-4,-20,6,1],
	"stiffness":[0.45,0.05,1,0.05],"swivel":[5,1,10,0.5],"transition":[1.3,0.5,3.0,0.1],
	"invert":[0,0,1,1],"invert_air":[0,0,1,1],"vibrate":[0,0,1,1],"horizon":[1,0,1,1],
	"shake":[0,0,1,1],"speed_fov":[0,0,1,1],"paint":[0,0,5,1],"look_dead":[0.19,0.06,0.45,0.01],
	"guide":[1,0,1,1]}
var options := {}
var keys := KEYS.duplicate()
var pad := PAD.duplicate()
var waiting := false
var row := 0
var held := 0
var sources := {}
var pending: Array[Dictionary] = []
var orbit := Vector2.ZERO
var mouse_time := 0.0
var disabled_axes := {}
var last_edges: Array = []
var raw_events: Array[Dictionary] = []

func _init() -> void:
	load_prefs(ConfigFile.new())

func load_prefs(config: ConfigFile) -> void:
	for name: String in PREFS:
		var spec: Array = PREFS[name]
		var value: Variant = config.get_value("precision",name,spec[0])
		options[name] = clampf(value,spec[1],spec[2]) if (value is float or value is int) and is_finite(value) else float(spec[0])
	if not config.has_section_key("precision","shore_dead") and not is_equal_approx(options.dead,0.07):
		options.shore_dead = options.dead
	for mapping: String in ["keys","pad"]:
		var stored: Variant = config.get_value("precision",mapping,[])
		var defaults := KEYS if mapping=="keys" else PAD
		if not stored is Array or stored.size()!=defaults.size(): continue
		var valid := true
		for k in stored:
			if not k is int or stored.count(k)!=1 or k<0 or (mapping=="pad" and not PAD.has(k)): valid = false
		if valid:
			var copy: Array = stored.duplicate()
			# Migrate the old defaults only. Preserve custom key swaps.
			if config.get_value("precision","version",0)!=BINDINGS_VERSION:
				if mapping=="keys" and copy[REAR]==KEY_C and not copy.has(KEY_V):
					copy[REAR] = KEY_V
				elif mapping=="pad" and copy.slice(REAR,CYCLE)==[JOY_BUTTON_RIGHT_STICK,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
					for i in range(REAR,CYCLE): copy[i] = PAD[i]
			if mapping=="keys": keys = copy
			else: pad = copy

func save(config: ConfigFile) -> void:
	config.set_value("precision","version",BINDINGS_VERSION)
	for name: String in options: config.set_value("precision",name,options[name])
	config.set_value("precision","keys",keys.duplicate())
	config.set_value("precision","pad",pad.duplicate())

func bind(index: int,code: int,controller: bool) -> void:
	var mapping := pad if controller else keys
	if index<0 or index>=mapping.size(): return
	if controller and not PAD.has(code): return
	if not controller and code in [KEY_NONE,KEY_P,KEY_ESCAPE,KEY_BACKSPACE,KEY_ENTER,KEY_F1,KEY_F2,KEY_F3,KEY_F11,KEY_F10,KEY_F5,KEY_F6,KEY_F7,KEY_F8,KEY_F9]: return
	var other := mapping.find(code)
	if other>=0: mapping[other] = mapping[index]
	mapping[index] = code
	waiting = false

func clear(axes := {}) -> void:
	held = 0
	sources.clear()
	pending.clear()
	last_edges.clear()
	raw_events.clear()
	mouse_time = 0
	orbit = Vector2.ZERO
	disabled_axes.clear()
	for k in axes:
		# Drivers hold RT through countdowns. The menu quarantine handles
		# transitions to the street, so never require a second squeeze here.
		if k in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]: continue
		if absf(axes[k])>release_zone(k): disabled_axes[k] = true

func release_zone(id: int) -> float:
	if id in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]: return 0.05
	if id in [JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y]: return options.look_dead
	return maxf(0.01,minf(options.dead,options.shore_dead))

func radial(raw: Vector2) -> Vector2:
	var length := raw.length()
	if length<=options.dead: return Vector2.ZERO
	return raw.normalized()*clampf((length-options.dead)/(1.0-options.dead),0,1)

func axis(axes: Dictionary,id: int) -> float:
	var value: float = axes.get(id,0.0)
	if disabled_axes.has(id):
		if absf(value)>release_zone(id): return 0
		disabled_axes.erase(id)
	return value

func stick(axes: Dictionary) -> Vector2:
	return radial(Vector2(axis(axes,JOY_AXIS_LEFT_X),axis(axes,JOY_AXIS_LEFT_Y)))

func motion(tick: int,id: int,value: float) -> void:
	raw_events.append({"tick":tick,"axis":id,"value":value})

func key_action(code: int) -> int:
	var action := keys.find(code)
	return ALIASES.get(code,-1) if action<0 else action

func enqueue(action: int,pressed: bool,tick: int,axes: Dictionary,source := 0) -> void:
	if action<0: return
	# Physical devices and keyboard aliases can hold a single action together.
	var bit := 1<<action
	var prior: int = sources.get(source,0)
	if pressed==bool(prior & bit): return
	sources[source] = (prior | bit) if pressed else (prior & ~bit)
	for id in sources:
		if id!=source and sources[id] & bit: return
	var dir := Vector2(axis(axes,JOY_AXIS_LEFT_X),axis(axes,JOY_AXIS_LEFT_Y))
	pending.append({"tick":tick,"action":action,"down":pressed,"dir":dir})

func down(action: int) -> bool:
	return (held & (1<<action))!=0

func strength(value: float,dead: float) -> float:
	if absf(value)<=dead+0.000001: return 0
	return signf(value)*clampf((absf(value)-dead)/(1.0-dead),0,1)

func direction(raw: Vector2,shore: bool) -> Vector2:
	var keyboard := Vector2(int(down(RIGHT))-int(down(LEFT)),int(down(REVERSE))-int(down(FORWARD)))
	if not shore:
		# Keyboard throttle is independent of steering. A diagonal must
		# retain full lock, including below 1.4 steering sensitivity.
		return keyboard if not keyboard.is_zero_approx() else radial(raw)
	var dead: float = options.shore_dead
	# Independent action strengths preserve simultaneous full steer and pitch.
	return Vector2(keyboard.x if keyboard.x else strength(raw.x,dead),
		keyboard.y if keyboard.y else strength(raw.y,dead))

func consume(tick: int,axes: Dictionary,shore := false,chase := false) -> Dictionary:
	last_edges = []
	while not raw_events.is_empty() and raw_events.front().tick<=tick:
		last_edges.append(raw_events.pop_front())
	var jumps := Vector2.INF
	var actions := 0
	while not pending.is_empty() and pending.front().tick<=tick:
		var e: Dictionary = pending.pop_front()
		if e.down==down(e.action): continue
		last_edges.append(e)
		if e.down:
			held |= 1<<e.action
			actions |= 1<<e.action
			if e.action==JUMP: jumps = direction(e.dir,shore)
		else: held &= ~(1<<e.action)
	var raw := direction(Vector2(axis(axes,JOY_AXIS_LEFT_X),axis(axes,JOY_AXIS_LEFT_Y)),shore)
	var rt := axis(axes,JOY_AXIS_TRIGGER_RIGHT)
	var lt := axis(axes,JOY_AXIS_TRIGGER_LEFT)
	rt = strength(maxf(0,rt),0.05)
	lt = strength(maxf(0,lt),0.05)
	if down(FORWARD) or down(PEDAL_UP): rt = 1.0
	if down(REVERSE) or down(PEDAL_DOWN): lt = 1.0
	var gas := -lt if lt>0.0 and not down(FORWARD) else clampf(rt-lt,-1,1)
	var look := Vector2(axis(axes,JOY_AXIS_RIGHT_X),axis(axes,JOY_AXIS_RIGHT_Y))
	# Camera drift and steering have independent thresholds. Suppress
	# noise on each axis, including horizontal leakage on vertical look.
	var dead: float = options.look_dead
	if chase:
		if absf(look.x)<dead: look.x = 0
		if absf(look.y)<dead: look.y = 0
	else: look = Vector2(strength(look.x,dead),strength(look.y,dead))
	if mouse_time>0:
		look = orbit
		mouse_time -= Profile.STEP
	else: orbit = Vector2.ZERO
	if options.invert: look.y *= -1
	return {"tick":tick,"held":held,"pressed":actions,"jump":jumps,"gas":gas,"raw":raw,"look":look,"edges":last_edges}

func apply(c: RefCounted,data: Dictionary,allow_jump: bool) -> void:
	var mask: int = data.held
	c.stick = (data.raw*float(options.steer if c.grounded else options.air)).clamp(Vector2(-1,-1),Vector2.ONE)
	if c.shore:
		var sensitivity := float(options.steer if c.grounded else options.air)/1.4
		c.stick = (data.raw*sensitivity).clamp(Vector2(-1,-1),Vector2.ONE)
	if c.grounded and not c.shore and not (mask & (1<<SLIDE)):
		# Give short taps and small stick corrections more precision.
		if mask & ((1<<LEFT)|(1<<RIGHT)):
			var old: float = c.steer if c.steer*c.stick.x>0 else 0.0
			c.stick.x = move_toward(old,c.stick.x,0.19)
		else:
			c.stick.x *= lerpf(0.66,1.0,smoothstep(0.0,0.9,absf(c.stick.x)))
	if not c.grounded and options.invert_air: c.stick.y *= -1
	c.gas = data.gas
	c.roll = int(bool(mask & (1<<RIGHT_ROLL)))-int(bool(mask & (1<<LEFT_ROLL)))
	c.slide_lock = bool(mask & ((1<<LEFT_ROLL)|(1<<RIGHT_ROLL)))
	c.jump = bool(mask & (1<<JUMP))
	c.boost = bool((mask|data.pressed) & (1<<BOOST))
	c.slide = bool(mask & (1<<SLIDE))
	c.threshold = options.shore_dodge if c.shore else options.dodge
	if allow_jump and data.jump!=Vector2.INF:
		var dir: Vector2 = data.jump
		if options.invert_air and not c.grounded: dir.y *= -1
		c.jump_tap(dir)
