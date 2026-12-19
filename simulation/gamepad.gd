extends RefCounted
# Godot maps supported controllers to the same physical button layout.
const ZONE := 0.19
const ARROWS := {JOY_BUTTON_DPAD_UP:KEY_UP, JOY_BUTTON_DPAD_DOWN:KEY_DOWN,
	JOY_BUTTON_DPAD_LEFT:KEY_LEFT, JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT}
var layout := preload("res://simulation/pad_profile.gd").new()
var raw_axes := {}
var last_input_ms := -10000
var last_board_device := -1
var last_board_time := -1000
var device := -1
var active := false
var held := {}
var muted := {}
var has_pedals := false

func _release_zone(index: int) -> float:
	if index in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]: return layout.PEDAL_DEAD
	if index in [JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y]: return layout.LOOK_DEAD
	return layout.STEER_DEAD

func quarantine() -> void:
	held.clear()
	# A return through HQ can cross two menus before the next hardware
	# event. Preserve any held input already waiting for a release.
	for i: int in axes:
		if absf(axes[i])>_release_zone(i): muted[i] = axes[i]
	axes.clear()
	grace = 0
	repeat_key = KEY_NONE

var axes := {}
var cursor := Vector2(276,153)
var repeat_key := KEY_NONE
var delay := 0.0
var wheel := false
var block_rt := false
var grace := 0.0
var sampled := {}
var last_axes := {}

func reset(g: Node,switching := false) -> void:
	g.tour_drive.keys.clear()
	if switching and g.arcade.active and active: g.arcade.controls.clear()
	if wheel: g.combat.wheel = false
	wheel = false
	active = false
	device = -1
	has_pedals = false
	held.clear()
	if not switching:
		sampled.clear()
		last_axes.clear()
	grace = 0
	raw_axes.clear()
	muted.clear()
	axes.clear()
	block_rt = false
	repeat_key = KEY_NONE

func finish_setup() -> void:
	# The next hardware poll must use the new mapping even when a trigger
	# has not moved since the last calibration prompt.
	has_pedals = not layout.bindings.is_empty() or "NOVA LITE" in layout.product or "XBOX" in layout.product
	held.clear()
	axes.clear()
	muted.clear()
	raw_axes.clear()
	block_rt = false
	repeat_key = KEY_NONE
	grace = 0

func button(id: int) -> bool:
	return active and held.has(id)

func stick(right := false,steering := false) -> Vector2:
	if not active: return Vector2.ZERO
	var x := JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X
	var v := Vector2(axes.get(x,0.0),axes.get(x+1,0.0))
	var dead := layout.LOOK_DEAD if right else (layout.STEER_DEAD if steering else ZONE)
	return v.normalized()*clampf((v.length()-dead)/(1.0-dead),0,1)

func trigger(right: bool) -> float:
	if not active or (right and block_rt): return 0
	var value: float = axes.get(JOY_AXIS_TRIGGER_RIGHT if right else JOY_AXIS_TRIGGER_LEFT,0.0)
	return clampf((value-layout.PEDAL_DEAD)/(1.0-layout.PEDAL_DEAD),0,1)

func movement(driving: bool) -> Vector2:
	var v := stick(false,driving)
	if driving:
		var brake := trigger(false)
		var pedal := brake-trigger(true)
		# On the Nova, coasting through a turn must never engage reverse
		# just because the thumb moved diagonally. Keep the vertical fallback
		# for unrecognised pads until they actually report a pedal.
		var steer: float = axes.get(JOY_AXIS_LEFT_X,0.0)
		v.x = signf(steer)*clampf((absf(steer)-layout.STEER_DEAD)/(1.0-layout.STEER_DEAD),0,1)
		if button(JOY_BUTTON_RIGHT_SHOULDER): pedal = -1
		if brake>0: pedal = brake
		if has_pedals or absf(pedal)>0.001 or absf(v.y)<0.32: v.y = pedal
	return v

func pointer(g: Node) -> Vector2:
	if g.view.active and not g.combat.wheel: return Vector2(320,180)
	if not active: return g.pixels.get_mouse_position()/g.view.factor
	if g.combat.wheel: return Vector2(320,180)+stick(true)*105
	var dir := stick(true).normalized()
	if dir==Vector2.ZERO: dir = g.facing.rotated(PI/4)
	var origin: Vector2 = g.camera.unproject_position(g.ground(g.pos)+Vector3.UP*1.02)
	return origin+dir*Vector2(130,75)

func _send(g: Node,key: Key,down := true) -> void:
	if key==KEY_NONE: return
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = down
	g.route_input(event)
	# Don't carry a held accelerator into a different context.
	if key in [KEY_E,KEY_ENTER,KEY_ESCAPE,KEY_M,KEY_TAB,KEY_I,KEY_P]:
		block_rt = axes.get(JOY_AXIS_TRIGGER_RIGHT,0.0)>0.07

func _menu(g: Node) -> bool:
	return g.home.active or g.arcade.menu() or g.atelier.active or g.race.menu() or g.settings.active or g.life.phone or g.campaign.planning or g.sandbox.menu or g.motor_pool.shop

func handle(g: Node,event: InputEvent) -> void:
	var motion := event is InputEventJoypadMotion
	var id: int = event.axis if motion else event.button_index
	var value: float = event.axis_value if motion else float(event.pressed)
	if layout.configuring() and layout.source>=0 and event.device!=layout.source: return
	if motion:
		var dead := layout.PEDAL_DEAD if id in [4,5] else (layout.LOOK_DEAD if id in [2,3] else ZONE)
		if id==JOY_AXIS_LEFT_X and g.riding: dead = layout.STEER_DEAD
		if absf(value)<=dead and (not active or event.device!=device): return
	elif event.pressed and sampled.get(Vector2i(event.device,id),false):
		# A press observed by polling may also arrive as a queued event,
		# even after the first press has opened or closed a menu.
		return
	elif not event.pressed and event.device!=device:
		sampled.erase(Vector2i(event.device,id))
		return
	var now_ms := Time.get_ticks_msec()
	if event.device!=device:
		# Steam and the USB receiver can both report a single physical pad.
		# Ignore mirrored buttons and sensor jitter, before resetting the owner.
		if active and not layout.configuring() and now_ms-last_input_ms<135:
			if not motion or absf(value)<0.40 or absf(value-raw_axes.get(id,0.0))<0.08:
				if not motion: sampled[Vector2i(event.device,id)] = event.pressed
				return
		if active and motion and (not held.is_empty() or stick().length()>0.15 or trigger(true)>0.1): return
		reset(g,true)
		layout.connect_pad(event.device)
		has_pedals = not layout.bindings.is_empty() or "NOVA LITE" in layout.product or "XBOX" in layout.product
	device = event.device
	active = true
	if motion:
		raw_axes[id] = value
		if absf(value)>0.26: last_input_ms = now_ms
	else:
		last_input_ms = now_ms
		sampled[Vector2i(device,id)] = event.pressed
		if event.pressed: layout.button_test = layout.BUTTONS[id] if id<layout.BUTTONS.size() else str(id)
	if layout.configuring():
		if not motion and event.pressed and id==JOY_BUTTON_START: layout.cancel()
		elif not motion and event.pressed and id==JOY_BUTTON_RIGHT_SHOULDER and layout.step==0 and layout.source<0:
			layout.start_pedals()
		else: layout.capture(device,motion,id,value,raw_axes)
		if not layout.configuring(): finish_setup()
		return
	if motion:
		var mapped := {}
		layout.motion(id,value,mapped)
		for index: int in mapped:
			var amount: float = mapped[index]
			if index in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT] and amount>layout.PEDAL_DEAD:
				has_pedals = true
			if muted.has(index):
				if absf(amount)<=_release_zone(index) or amount*muted[index]<0: muted.erase(index)
				else:
					muted[index] = amount
					amount = 0
			axes[index] = amount
			if g.arcade.state==g.arcade.PLAY and not g.arcade.training.playing:
				g.arcade.controls.motion(g.arcade.tick_index,index,amount)
		if g.arcade.active and absf(value)>0.26: g.arcade.pad_hints = true
		if axes.get(JOY_AXIS_TRIGGER_RIGHT,0.0)<=0.07: block_rt = false
		return
	var pedals := {}
	id = layout.logical_button(id,pedals,event.pressed)
	if id<0:
		for index: int in pedals:
			has_pedals = true
			axes[index] = pedals[index]
			muted.erase(index)
			if g.arcade.state==g.arcade.PLAY and not g.arcade.training.playing:
				g.arcade.controls.motion(g.arcade.tick_index,index,pedals[index])
		if axes.get(JOY_AXIS_TRIGGER_RIGHT,0.0)<=0.07: block_rt = false
		return
	if not event.pressed:
		held.erase(id)
		if g.tour_drive.pad(g,id,false): return
		if g.arcade.active: g.arcade.button(g,id,false)
		if id==JOY_BUTTON_LEFT_SHOULDER and wheel:
			_send(g,KEY_TAB,false)
			g.combat.wheel = false
			wheel = false
		return
	if held.has(id): return
	if g.home.active:
		held[id] = true
		g.home.button(g,id)
		return
	if g.settings.active and id==JOY_BUTTON_RIGHT_STICK and g.settings.report.is_empty():
		held[id] = true
		_send(g,KEY_F12)
		return
	if g.arcade.active:
		held[id] = true
		g.arcade.button(g,id)
		return
	if g.settings.active and id==JOY_BUTTON_LEFT_STICK and g.settings.report.is_empty():
		held[id] = true
		_send(g,KEY_F1)
		return
	if g.settings.active and id==JOY_BUTTON_BACK and g.settings.report.is_empty():
		held[id] = true
		_send(g,KEY_F10)
		return
	if g.settings.active and id==JOY_BUTTON_RIGHT_SHOULDER and g.settings.report.is_empty():
		layout.start()
		return
	if g.atelier.active:
		held[id] = true
		if ARROWS.has(id): _send(g,ARROWS[id])
		elif id==JOY_BUTTON_A: _send(g,KEY_ENTER)
		elif id in [JOY_BUTTON_B,JOY_BUTTON_START]: _send(g,KEY_ESCAPE)
		elif id==JOY_BUTTON_X: _send(g,KEY_R)
		elif id==JOY_BUTTON_Y: _send(g,KEY_T)
		elif id==JOY_BUTTON_LEFT_SHOULDER: _send(g,KEY_Q)
		elif id==JOY_BUTTON_RIGHT_SHOULDER: _send(g,KEY_E)
		return
	if (id==JOY_BUTTON_X and g.race.state==g.race.HUB) or (id==JOY_BUTTON_LEFT_SHOULDER and g.settings.active):
		held[id] = true
		_send(g,KEY_F8)
		return
	if g.race.active:
		held[id] = true
		if ARROWS.has(id): _send(g,ARROWS[id])
		elif id==JOY_BUTTON_A and g.race.menu(): _send(g,KEY_ENTER)
		elif id in [JOY_BUTTON_B,JOY_BUTTON_START]: _send(g,KEY_ESCAPE)
		elif id==JOY_BUTTON_X: _send(g,KEY_X)
		elif id==JOY_BUTTON_Y and g.home.stage>=0 and g.race.state==g.race.FINISH: _send(g,KEY_N)
		elif id==JOY_BUTTON_Y: _send(g,KEY_Y)
		elif id==JOY_BUTTON_RIGHT_STICK and g.race.state==g.race.BUILD: _send(g,KEY_Z)
		elif id==JOY_BUTTON_LEFT_STICK and g.race.state==g.race.HUB: _send(g,KEY_F1)
		elif id==JOY_BUTTON_LEFT_STICK: _send(g,KEY_F4)
		elif id==JOY_BUTTON_LEFT_SHOULDER and g.race.state==g.race.BUILD: _send(g,KEY_TAB)
		elif id==JOY_BUTTON_RIGHT_SHOULDER and g.race.state==g.race.BUILD: _send(g,KEY_DELETE)
		elif id==JOY_BUTTON_BACK and g.race.state==g.race.BUILD: _send(g,KEY_C)
		elif id==JOY_BUTTON_BACK and g.race.state==g.race.HUB: _send(g,KEY_F2)
		elif id==JOY_BUTTON_RIGHT_STICK and g.race.state==g.race.HUB: _send(g,KEY_F3)
		elif g.race.state==g.race.HUB and g.race.selection==3 and id in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
			_send(g,KEY_Q if id==JOY_BUTTON_LEFT_SHOULDER else KEY_E)
		elif id==JOY_BUTTON_LEFT_SHOULDER and g.race.state==g.race.HUB: _send(g,KEY_PAGEDOWN)
		elif id==JOY_BUTTON_RIGHT_SHOULDER and g.race.state==g.race.HUB: _send(g,KEY_G)
		return
	if g.combat.wheel:
		if id==JOY_BUTTON_RIGHT_SHOULDER: _send(g,KEY_Q)
		return
	if _menu(g):
		if ARROWS.has(id): _send(g,ARROWS[id])
		elif id==JOY_BUTTON_A: _send(g,KEY_ENTER)
		elif id in [JOY_BUTTON_B,JOY_BUTTON_START]: _send(g,KEY_ESCAPE)
		elif id==JOY_BUTTON_X and g.settings.active: _send(g,KEY_F6)
		elif id==JOY_BUTTON_X and g.sandbox.menu: _send(g,KEY_T)
		elif id==JOY_BUTTON_Y and g.settings.active: _send(g,KEY_F7)
		return
	if g.outcome!="" or g.missions.message!="":
		if id in [JOY_BUTTON_A,JOY_BUTTON_Y]: _send(g,KEY_ENTER)
		elif id==JOY_BUTTON_START and g.outcome=="": _send(g,KEY_ESCAPE)
		return
	if g.story and g.story.choosing:
		var ledger: bool = g.story.beat==g.story.Beat.LEDGER_CHOICE
		if id==JOY_BUTTON_A: _send(g,KEY_1 if ledger else KEY_A)
		if id==JOY_BUTTON_B: _send(g,KEY_2 if ledger else KEY_B)
		return
	if g.hud.map.large:
		var map: Control = g.hud.map
		match id:
			JOY_BUTTON_BACK,JOY_BUTTON_B,JOY_BUTTON_START: _send(g,KEY_M)
			JOY_BUTTON_A: map.navigate(cursor,MOUSE_BUTTON_LEFT)
			JOY_BUTTON_X: map.navigate(cursor,MOUSE_BUTTON_RIGHT)
			JOY_BUTTON_Y: _send(g,KEY_SPACE)
			JOY_BUTTON_LEFT_SHOULDER: map.navigate(cursor,MOUSE_BUTTON_WHEEL_DOWN)
			JOY_BUTTON_RIGHT_SHOULDER: map.navigate(cursor,MOUSE_BUTTON_WHEEL_UP)
			JOY_BUTTON_DPAD_UP: _send(g,KEY_F)
			JOY_BUTTON_DPAD_DOWN: _send(g,KEY_V)
			JOY_BUTTON_RIGHT_STICK: cursor = map.local(g.pos).clamp(Vector2(6,6),map.size-Vector2(6,6))
		return
	held[id] = true
	if g.tour_drive.pad(g,id,true): return
	match id:
		JOY_BUTTON_START: _send(g,KEY_ESCAPE)
		JOY_BUTTON_BACK:
			cursor = Vector2(276,153)
			_send(g,KEY_M)
		JOY_BUTTON_DPAD_UP: _send(g,KEY_P)
		JOY_BUTTON_DPAD_DOWN: _send(g,KEY_I)
		JOY_BUTTON_DPAD_LEFT:
			if g.life.inside!="": _send(g,KEY_V)
			elif not g.family and not g.riding and g.nearest(): _send(g,KEY_E)
			else: _send(g,KEY_H)
		JOY_BUTTON_DPAD_RIGHT: _send(g,KEY_B if g.sandbox.prison else KEY_G)
		JOY_BUTTON_RIGHT_STICK: _send(g,KEY_J)
		JOY_BUTTON_LEFT_STICK: _send(g,KEY_F4)
		JOY_BUTTON_RIGHT_SHOULDER:
			if not g.riding: _send(g,KEY_C)
		JOY_BUTTON_A:
			if g.riding: _send(g,KEY_SPACE)
		JOY_BUTTON_Y:
			# A physical pad and a virtual duplicate can deliver the same
			# press twice, boarding and immediately leaving the vehicle.
			var now := Time.get_ticks_msec()
			if last_board_device!=device and now-last_board_time<140: return
			last_board_device = device
			last_board_time = now
			if not g.riding and not g.stream.aboard and g.life.inside=="" and not g.sandbox.prison:
				if g.nearest(1.0):
					_send(g,KEY_F)
					return
				if not g.family and not g.missions.near(g) and g.life.entrance(g)!="":
					_send(g,KEY_H)
					return
			_send(g,KEY_E)
		JOY_BUTTON_X: _send(g,KEY_F)
		JOY_BUTTON_LEFT_SHOULDER:
			_send(g,KEY_TAB)
			wheel = g.combat.wheel

# Reconcile events with actual hardware. A stationary trigger may never
# produce another motion event after focus, reconnect or a menu transition.
func _poll(g: Node) -> void:
	if not g.view.focused: return
	for joy in Input.get_connected_joypads():
		for i in (JOY_BUTTON_MAX if layout.configuring() else 32):
			var down := Input.is_joy_button_pressed(joy,i)
			if sampled.get(Vector2i(joy,i),false)==down: continue
			var e := InputEventJoypadButton.new()
			e.device = joy
			e.button_index = i as JoyButton
			e.pressed = down
			handle(g,e)
		for i in JOY_AXIS_MAX:
			var value := Input.get_joy_axis(joy,i as JoyAxis)
			var key := Vector2i(joy,i)
			if device!=joy and absf(value-last_axes.get(key,0.0))<0.035: continue
			last_axes[key] = value
			if device==joy and is_equal_approx(value,raw_axes.get(i,0.0)): continue
			var e := InputEventJoypadMotion.new()
			e.device = joy
			e.axis = i as JoyAxis
			e.axis_value = value
			handle(g,e)

func tick(g: Node,dt: float) -> void:
	_poll(g)
	if not active or layout.configuring(): return
	# Briefly debounce a held trigger on entry. On foot keep the release
	# requirement so exiting a car cannot trigger an unintended action.
	var waiting_pedal := block_rt or muted.has(JOY_AXIS_TRIGGER_LEFT) or muted.has(JOY_AXIS_TRIGGER_RIGHT)
	if waiting_pedal and (g.riding or g.arcade.active) and not (_menu(g) or g.hud.map.large or g.missions.message!=""):
		grace += dt
		if grace>=0.18:
			block_rt = false
			# Restore steady pedals after a transition, even without an axis
			# event. Sticks still need to return to centre before steering.
			for i in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
				if muted.has(i):
					axes[i] = muted[i]
					muted.erase(i)
	else: grace = 0
	var v := stick()
	if g.arcade.active and g.arcade.controls.waiting: return
	if _menu(g):
		var key := KEY_NONE
		if v.length()>0.5:
			if absf(v.x)>absf(v.y): key = KEY_LEFT if v.x<0 else KEY_RIGHT
			else: key = KEY_UP if v.y<0 else KEY_DOWN
		delay -= dt
		if key!=KEY_NONE and (key!=repeat_key or delay<=0):
			_send(g,key)
			delay = 0.31 if key!=repeat_key else 0.12
		repeat_key = key
	else:
		repeat_key = KEY_NONE
		if g.hud.map.large:
			var proposed := cursor+v*dt*232
			cursor = proposed.clamp(Vector2(5,5),g.hud.map.size-Vector2(5,5))
			g.hud.map.scroll_map(cursor-proposed-stick(true)*dt*280)
