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

func configuring() -> bool:
	return step>=0

func connect_pad(device: int) -> void:
	var real := Input.get_connected_joypads().has(device)
	var label := Input.get_joy_guid(device)+" / "+Input.get_joy_name(device) if real else "simulated"
	product = Input.get_joy_name(device).to_upper().left(30) if real else "GAMESIR NOVA LITE"
	identity = label.sha256_text()
	var cfg := ConfigFile.new()
	bindings = {}
	if cfg.load(path)==OK:
		var data: Variant = cfg.get_value(identity,"layout",{})
		if data is Dictionary and data.size()==PROMPTS.size():
			for k: Variant in data:
				if not k is int or k<0 or k>=PROMPTS.size(): return
				if not data[k] is Vector3 or not data[k].is_finite(): return
			bindings = data
	# Some raw six-axis pads expose Z/Rz at -1 when idle and Rx/Ry
	# at centre. Never infer this layout from the product name alone.
	preset = "CUSTOM" if not bindings.is_empty() else "NOVA LITE / XINPUT"
	if bindings.is_empty() and real and not Input.is_joy_known(device):
		if Input.get_joy_axis(device,JOY_AXIS_RIGHT_X)<-0.94 and Input.get_joy_axis(device,JOY_AXIS_TRIGGER_RIGHT)<-0.94:
			preset = "SPLIT TRIGGERS"
			bindings = {4:Vector3(2,-1,1),5:Vector3(5,-1,1),6:Vector3(3,0,1),7:Vector3(4,0,1)}

func start() -> void:
	source = -1
	step = 0
	waiting = -1
	draft = {}
	failed = false

func cancel() -> void:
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
	cancel()

# Each entry records the source index, rest value and positive direction.
# A negative index encodes a digital button, including digital triggers.
func capture(device: int,axis: bool,index: int,value: float,raw: Dictionary) -> void:
	if source<0:
		if axis or value==0: return
		source = device
		neutral = raw.duplicate()
		if Input.get_connected_joypads().has(device):
			for i in JOY_AXIS_MAX:
				neutral[i] = Input.get_joy_axis(device,i as JoyAxis)
	if device!=source: return
	var rest: float = neutral.get(index,0.0) if axis else 0.0
	if waiting>=0:
		if axis==pending_button or waiting!=index or absf(value-rest)>0.22: return
		waiting = -1
		step += 1
		if step==PROMPTS.size():
			bindings = draft
			preset = "CUSTOM"
			var cfg := ConfigFile.new()
			cfg.load(path)
			cfg.set_value(identity,"layout",bindings)
			failed = cfg.save(path)!=OK
		return
	if step==PROMPTS.size():
		if not axis and value>0 and bindings[2].x==-1-index: cancel()
		return
	if (step<4 and axis) or (step>=6 and not axis): return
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
	var done := step==PROMPTS.size()
	hud.font.text(hud,Vector2(320,106),"USB / DONGLE   GREEN LED   VIEW + MENU TO SWITCH",hud.GOLD,1,true)
	for i in PROMPTS.size():
		hud.draw_rect(Rect2(161+i*32,130,29,4),Color("61e0c3") if i<step else (hud.GOLD if i==step else Color("4a4663")))
	if done:
		hud.font.text(hud,Vector2(320,159),"SESSION ONLY" if failed else "CONTROLS SAVED",hud.CREAM,2,true)
		hud.font.text(hud,Vector2(320,209),"PRESS A TO RETURN",hud.GOLD,1,true)
	else:
		var action: String = "RELEASE" if waiting>=0 else PROMPTS[step]
		hud.font.text(hud,Vector2(320,159),action,hud.CREAM,2,true)
		hud.font.text(hud,Vector2(320,205),"ONE CONTROL AT A TIME",hud.GOLD,1,true)
	var pad: RefCounted = hud.game.pad
	var preview := {}
	for axis: int in pad.raw_axes: motion(axis,pad.raw_axes[axis],preview)
	for i in 2:
		var x := 147+246*i
		var center := Vector2(x+48,254)
		hud.draw_circle(center,23,Color("14142c"))
		var pos := Vector2(preview.get(i*2,0),preview.get(i*2+1,0)).limit_length(1)
		hud.draw_circle(center+pos*18,4,Color("5af4d6"))
		var pedal: float = preview.get(4+i,pad.axes.get(4+i,0))
		hud.font.text(hud,Vector2(x+48,285),("RT " if i else "LT ")+str(roundi(100*pedal))+"%",hud.CREAM,1,true)
	hud.font.text(hud,Vector2(320,247),button_test,hud.GOLD,2,true)
	hud.font.text(hud,Vector2(320,270),"STICKS / TRIGGERS",hud.CREAM,1,true)
	hud.font.text(hud,Vector2(320,308),"START / ESC  BACK     F3  NOVA LITE DEFAULTS",hud.CREAM,1,true)
