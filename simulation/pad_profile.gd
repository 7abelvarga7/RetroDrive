extends RefCounted
# Map the events Godot actually delivers. The same pad can expose different
# button numbers and even a shared trigger axis over USB and Bluetooth.
const FACE := [JOY_BUTTON_Y,JOY_BUTTON_X,JOY_BUTTON_A,JOY_BUTTON_B]
const AXIS := [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT,JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y,JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]
const PROMPTS := ["PRESS Y","PRESS X","PRESS A","PRESS B","SQUEEZE LT","SQUEEZE RT",
	"RIGHT STICK RIGHT","RIGHT STICK DOWN","LEFT STICK RIGHT","LEFT STICK DOWN"]
var path := "user://controller.cfg"
var identity := ""
var product := "GAMESIR NOVA LITE"
var button_test := ""
var preset := "NOVA LITE / XINPUT"
const PEDAL_DEAD := 0.045
const STEER_DEAD := 0.105
const LOOK_DEAD := 0.19
const BUTTONS := ["A","B","X","Y","VIEW","HOME","START","L3","R3","LB","RB","UP","DOWN","LEFT","RIGHT"]
var bindings := {}
var draft := {}
var neutral := {}
var step := -1
var source := -1
var waiting := -1
var pending_button := false
var failed := false
var pedals_only := false
var owner := -1
var last_axis := -1

func configuring() -> bool:
	return step>=0

func connect_pad(device: int) -> void:
	owner = device
	var real := Input.get_connected_joypads().has(device)
	var label := Input.get_joy_guid(device)+" / "+Input.get_joy_name(device) if real else "simulated"
	product = Input.get_joy_name(device).to_upper().left(30) if real else "GAMESIR NOVA LITE"
	identity = label.sha256_text()
	var cfg := ConfigFile.new()
	bindings = {}
	preset = "NOVA LITE / XINPUT"
	if cfg.load(path)==OK:
		var data: Variant = cfg.get_value(identity,"layout",{})
		if data is Dictionary and _valid_layout(data):
			bindings = data
			preset = "CUSTOM"
			return
	_auto_layout()

func _valid_layout(data: Dictionary) -> bool:
	# A pedal repair can be saved on its own or over a complete calibration.
	if data.size() not in [4,PROMPTS.size()]: return false
	for i in data.size():
		var entry: Variant = data.get(i+4 if data.size()==4 else i)
		if not entry is Vector3 or not entry.is_finite(): return false
	return true

func _auto_layout() -> void:
	if not Input.get_connected_joypads().has(owner) or Input.is_joy_known(owner): return
	var guid := Input.get_joy_guid(owner).to_upper()
	if "XINPUT" in guid or "XINPUT" in product: return
	var z := Input.get_joy_axis(owner,JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(owner,JOY_AXIS_TRIGGER_LEFT)
	var rz := Input.get_joy_axis(owner,JOY_AXIS_TRIGGER_RIGHT)
	# Raw HID can order axes X,Y,Z,Rx,Ry,Rz. Signed resting triggers
	# distinguish this from a normal XInput right stick held hard left.
	if z< -0.94 and rz< -0.94:
		preset = "SPLIT TRIGGERS"
		bindings = {4:Vector3(2,-1,1),5:Vector3(5,-1,1),6:Vector3(3,0,1),7:Vector3(4,0.5 if absf(ry-0.5)<0.08 else 0,1)}
	# Windows XUSB under DirectInput combines both pedals on Z. Only use
	# this inference for unmapped XUSB devices, never generic virtual pads.
	elif OS.get_name()=="Windows" and "XUSB" in product and absf(rz)<0.01:
		preset = "SHARED TRIGGERS"
		bindings = {4:Vector3(2,0,1),5:Vector3(2,0,-1),6:Vector3(3,0,1),7:Vector3(4,0,1)}

func start_pedals() -> void:
	start()
	pedals_only = true
	step = 4

func start() -> void:
	pedals_only = false
	last_axis = -1
	source = -1
	step = 0
	waiting = -1
	draft = {}
	failed = false

func cancel() -> void:
	pedals_only = false
	step = -1
	waiting = -1
	draft = {}

func restore_default() -> void:
	if not identity.is_empty():
		var cfg := ConfigFile.new()
		if cfg.load(path)==OK and cfg.has_section(identity):
			cfg.erase_section(identity)
			cfg.save(path)
	bindings = {}
	preset = "NOVA LITE / XINPUT"
	_auto_layout()
	cancel()

# Each entry records the source index, rest value and positive direction.
# A negative index encodes a digital button, including digital triggers.
func capture(device: int,axis: bool,index: int,value: float,raw: Dictionary) -> void:
	if axis: last_axis = index
	if source<0:
		if axis or value==0: return
		if pedals_only and logical_button(index,{},true)!=JOY_BUTTON_A: return
		source = device
		neutral = raw.duplicate()
		if Input.get_connected_joypads().has(device):
			for i in JOY_AXIS_MAX:
				neutral[i] = Input.get_joy_axis(device,i as JoyAxis)
		if pedals_only:
			# The first press identifies the device and records released
			# pedal values. Never bind this button as a digital brake.
			for k: int in bindings:
				if k<4 or k>=8: draft[k] = bindings[k]
			return
	if device!=source: return
	var rest: float = neutral.get(index,0.0) if axis else 0.0
	if waiting>=0:
		if axis==pending_button or waiting!=index or absf(value-rest)>0.22: return
		waiting = -1
		step += 1
		if step==(8 if pedals_only else PROMPTS.size()):
			bindings = draft
			preset = "CUSTOM"
			var cfg := ConfigFile.new()
			cfg.load(path)
			cfg.set_value(identity,"layout",bindings)
			failed = cfg.save(path)!=OK
			if pedals_only and not failed: cancel()
		return
	if step==(8 if pedals_only else PROMPTS.size()):
		if not axis and value>0 and logical_button(index,{},true)==JOY_BUTTON_A: cancel()
		return
	if (step<4 and axis) or (step>=6 and not axis): return
	if pedals_only and not bindings.has(0):
		if axis and index<2 or not axis and index in FACE: return
	# A raw stick on a trigger channel may report 0..1, centred at 0.5.
	var short_range := absf(rest-0.5)<0.16
	if absf(value-rest)<(0.34 if short_range else 0.68): return
	var id := index if axis else -1-index
	var sign_value := signf(value-rest)
	for k: int in draft:
		var other: Vector3 = draft[k]
		if other.x!=id: continue
		if step==5 and k==4 and axis and other.z!=sign_value: continue
		return
	draft[step] = Vector3(id,rest,sign_value)
	waiting = index
	pending_button = not axis

func logical_button(index: int,axes: Dictionary,down: bool) -> int:
	if bindings.is_empty(): return index
	for k: int in bindings:
		if bindings[k].x!=-1-index: continue
		if k<4: return FACE[k]
		axes[AXIS[k-4]] = float(down)
		return -1
	# The original physical button may now perform a different action.
	if index in FACE and bindings.has(0): return -1
	return index

func motion(index: int,value: float,axes: Dictionary) -> void:
	if bindings.is_empty():
		# Godot Xbox axes are already normalized. LT and RT are unsigned.
		axes[index] = clampf(value,0,1) if index in [4,5] else clampf(value,-1,1)
		return
	if not bindings.has(0) and index<2: axes[index] = value
	for k: int in bindings:
		var spec: Vector3 = bindings[k]
		if k<4 or spec.x!=index: continue
		var amount := (value-spec.y)*spec.z
		if k<6:
			var end := 1.0 if spec.z>0 else (0.0 if spec.y>0.34 else -1.0)
			amount = clampf(amount/maxf(0.1,absf(end-spec.y)),0,1)
		elif absf(spec.y-0.5)<0.16: amount *= 2.0
		axes[AXIS[k-4]] = clampf(amount,-1,1)

func draw(hud: Control) -> void:
	hud.draw_rect(Rect2(0,0,640,360),Color("151029df"))
	hud.panel(Rect2(112,29,416,302),Color("24213d"))
	hud.font.text(hud,Vector2(320,48),preset,hud.GOLD,2,true)
	hud.font.text(hud,Vector2(320,76),product,hud.CREAM,1,true)
	var done := step==(8 if pedals_only else PROMPTS.size())
	hud.font.text(hud,Vector2(320,106),"USB / DONGLE   GREEN LED   VIEW + MENU TO SWITCH",hud.GOLD,1,true)
	var slots := 4 if pedals_only else PROMPTS.size()
	var width := 320.0/slots
	for i in slots:
		var slot := i+4 if pedals_only else i
		hud.draw_rect(Rect2(161+i*width,130,width-3,4),Color("61e0c3") if slot<step else (hud.GOLD if slot==step else Color("4a4663")))
	if done:
		hud.font.text(hud,Vector2(320,159),"SESSION ONLY" if failed else "CONTROLS SAVED",hud.CREAM,2,true)
		hud.font.text(hud,Vector2(320,209),"PRESS A TO RETURN",hud.GOLD,1,true)
	else:
		var action: String = "RELEASE" if waiting>=0 else PROMPTS[step]
		var tip := "ONE CONTROL AT A TIME"
		if pedals_only and source<0:
			action = "RELEASE STICKS AND TRIGGERS"
			tip = "PRESS A TO RECORD THE REST POSITION"
		elif not pedals_only and step==0:
			tip = "F4 / RB  FIX TRIGGERS AND CAMERA ONLY"
		hud.font.text(hud,Vector2(320,159),action,hud.CREAM,2,true)
		hud.font.text(hud,Vector2(320,197),tip,hud.GOLD,1,true)
	var pad: RefCounted = hud.game.pad
	var preview := {}
	var physical := PackedStringArray()
	for i in 6:
		physical.append("%d %+.2f"%[i,pad.raw_axes.get(i,0.0)])
	hud.font.text(hud,Vector2(320,218),"AXES  "+"  ".join(physical),hud.CREAM,1,true)
	for axis: int in pad.raw_axes: motion(axis,pad.raw_axes[axis],preview)
	for i in 2:
		var x := 147+246*i
		var center := Vector2(x+48,254)
		hud.draw_circle(center,23,Color("14142c"))
		var pos := Vector2(preview.get(i*2,0),preview.get(i*2+1,0)).limit_length(1)
		hud.draw_circle(center+pos*18,4,Color("5af4d6"))
		var pedal: float = preview.get(4+i,pad.axes.get(4+i,0))
		hud.font.text(hud,Vector2(x+48,285),("RT " if i else "LT ")+str(roundi(100*pedal))+"%",hud.CREAM,1,true)
	var reading := ("AXIS %d"%last_axis) if waiting>=0 and not pending_button else button_test
	hud.font.text(hud,Vector2(320,247),reading,hud.GOLD,2,true)
	hud.font.text(hud,Vector2(320,270),"STICKS / TRIGGERS",hud.CREAM,1,true)
	hud.font.text(hud,Vector2(320,308),"START / ESC  BACK     F3  NOVA LITE DEFAULTS",hud.CREAM,1,true)
