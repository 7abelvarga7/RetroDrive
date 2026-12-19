extends RefCounted
const Controls := preload("res://simulation/afterburn/controls.gd")
const Profile := preload("res://simulation/afterburn/profile.gd")
const LABELS := [
	["STEERING","KORMÁNYZÁS"],["AIR CONTROL","LÉGI IRÁNYÍTÁS"],["PRECISION DEADZONE","PRECISION HOLTZÓNA"],["PRECISION DODGE","PRECISION SZALTÓ"],
	["SHORE DEADZONE","SHORE HOLTZÓNA"],["SHORE DODGE","SHORE SZALTÓ"],
	["FIELD OF VIEW","LÁTÓSZÖG"],["DISTANCE","TÁVOLSÁG"],["HEIGHT","MAGASSÁG"],["PITCH","DŐLÉSSZÖG"],
	["STIFFNESS","MEREVSÉG"],["ORBIT SPEED","FORGÁSI SEBESSÉG"],["TRANSITION","ÁTMENET"],
	["INVERT CAMERA Y","KAMERA Y MEGFORDÍTÁSA"],["INVERT AIR PITCH","LÉGI DŐLÉS MEGFORDÍTÁSA"],["VIBRATION","REZGÉS"],
	["STABLE HORIZON","STABIL HORIZONT"],["CAMERA SHAKE","KAMERARÁZÁS"],["SPEED ZOOM","SEBESSÉGFÜGGŐ LÁTÓSZÖG"],["PAINT","FÉNYEZÉS"],["LOOK DEADZONE","NÉZET HOLTZÓNA"],
	["SHOT GUIDE","LÖVÉS ELŐNÉZETE"],
	["JUMP / DODGE","UGRÁS / SZALTÓ"],["BOOST","TURBÓ"],["SLIDE / AIR ROLL","CSÚSZÁS / ORSÓ"],["ROLL LEFT","ORSÓ BALRA"],["ROLL RIGHT","ORSÓ JOBBRA"],
	["BALL CAMERA","LABDAKAMERA"],["REAR VIEW","HÁTRANÉZÉS"],["RESET CAR","AUTÓ VISSZA"],["RESET BALL","LABDA VISSZA"],
	["NEXT BALL","KÖVETKEZŐ LABDA"],["LOB","EMELÉS"],["GAS / NOSE DOWN","GÁZ / ORR LE"],["BRAKE / NOSE UP","FÉK / ORR FEL"],["LEFT","BALRA"],["RIGHT","JOBBRA"]]
const PAD := ["A","B","X","LB","RB","Y","DOWN","R3","UP","LEFT","RIGHT"]
const PAINT := ["58f7da","ffcf60","498aff","9477ff","ff6431","dfedff"]

func shortcut(c: Controls,action: int,pad: bool) -> String:
	if not pad or action>=c.pad.size(): return OS.get_keycode_string(c.keys[action]).to_upper().left(10)
	return PAD[Controls.PAD.find(c.pad[action])]

func settings(h: Control,b: RefCounted,c: Controls,pad: bool) -> void:
	b.rect(h,0,0,640,360,b.INK)
	b.rect(h,28,21,6,27,b.MINT)
	b.label(h,46,26,b.t("PIT SETUP","BEÁLLÍTÁSOK"),b.PAPER,2)
	b.label(h,397,31,("Y" if pad else "F2")+b.t("  CALIBRATE PAD","  KONTROLLER BEÁLLÍTÁSA"),b.GOLD)
	var n := Controls.PREFS.size()
	var top := clampi(c.row-5,0,LABELS.size()-11)
	for j in 11:
		var i := top+j
		var y := 62+j*22
		var on := i==c.row
		var color: Color = b.INK if on else b.PAPER
		b.rect(h,28,y,584,20,b.MINT if on else b.PANEL)
		b.label(h,43,y+6,"%02d   "%(i+1)+LABELS[i][b.hu],color)
		if i<n:
			var name: String = Controls.PREFS.keys()[i]
			var v: float = c.options[name]
			var spec: Array = Controls.PREFS[name]
			if name=="paint":
				for k in 6:
					if k==int(v): b.rect(h,377+k*33,y+2,29,16,b.INK)
					b.rect(h,379+k*33,y+4,25,12,Color(PAINT[k]))
			elif spec[1]==0 and spec[2]==1:
				b.label(h,549,y+6,b.t("ON","BE") if v else b.t("OFF","KI"),color)
			else:
				b.rect(h,376,y+8,137,4,b.INK)
				b.rect(h,376,y+8,137*inverse_lerp(spec[1],spec[2],v),4,b.GOLD)
				b.label(h,534,y+6,"%.2f"%v,color)
		elif on and c.waiting:
			b.label(h,356,y+6,b.t("PRESS A KEY OR BUTTON","NYOMJ LE EGY GOMBOT"),color)
		else:
			b.label(h,378,y+6,shortcut(c,i-n,false),color)
			if i-n<c.pad.size(): b.label(h,526,y+6,shortcut(c,i-n,true),color)
	b.rect(h,616,62+top*240.0/LABELS.size(),3,240.0*11/LABELS.size(),b.GOLD)
	var nav: String = ("LB/RB" if pad else "Q/E")+b.t("  BINDINGS    ","  GOMBOK    ")+("A" if pad else "ENTER")+b.t("  CHANGE    ","  MÓDOSÍTÁS    ")+("B" if pad else "ESC")+b.t("  SAVE AND BACK","  MENTÉS ÉS VISSZA")
	if c.waiting: nav = "ESC / START   "+b.t("CANCEL","MÉGSE")
	b.label(h,320,321,nav,b.PAPER,1,true)

func _line(h: Control,cam: Camera3D,p: Vector3,q: Vector3,tint: Color) -> void:
	if cam.is_position_behind(p) or cam.is_position_behind(q): return
	var scale: float = h.game.view.factor
	h.draw_line(cam.unproject_position(p)/scale,cam.unproject_position(q)/scale,tint,1)

func inspect(h: Control,b: RefCounted,a: RefCounted) -> void:
	var cam: Camera3D = a.arena.cam
	var c = a.run.player
	var w = c.wheels
	var tape = a.training
	var points := PackedVector3Array()
	for i in 8:
		var sides := Vector3(1 if i&1 else -1,1 if i&2 else -1,1 if i&4 else -1)
		points.append(c.box_center()+c.frame*(c.half*sides))
		for bit in [1,2,4]:
			if i&bit: _line(h,cam,points[i],points[i^bit],b.MINT)
	for i in w.points.size():
		if w.mask & (1<<i): _line(h,cam,w.points[i],w.points[i]+w.normals[i]*0.88,b.ROSE)
	if not cam.is_position_behind(c.p): h.draw_circle(cam.unproject_position(c.p)/h.game.view.factor,2,b.GOLD)
	_line(h,cam,c.p,c.p+c.v*0.25,b.GOLD)
	var ball = a.run.ball()
	if ball and ball.live:
		var last: Vector3 = ball.p
		for i in range(1,31):
			var t := i*0.04
			var p: Vector3 = ball.p+ball.v*t+Vector3.DOWN*0.5*ball.GRAVITY[ball.kind]*t*t
			if p.y<ball.radius or absf(p.x)>a.run.width-ball.radius or absf(p.z)>a.run.depth: break
			_line(h,cam,last,p,b.SOFT)
			last = p
	var rows := [
		"V%d   %d  /  %d HZ"%[Profile.REV,a.tick_index,120],
		"%.2f M/S   W %02d   %.2f S"%[c.v.length()/Profile.S,w.mask,c.dodge],
		"CPU %d   CAST %d   VIS %d US"%[tape.solver_us,a.run.world.elapsed,tape.render_us],
		"P50/95/99  "+tape.report(),
		"DROP %d   LIMIT %d"%[tape.dropped,ball.exhausted if ball else 0],
		"F6 REC   F7 PLAY   F8 STEP" if a.choice==0 else "F5   HUD",
		"%s %d/%d   %.4f M   %d"%[tape.status,tape.cursor,tape.samples.size(),tape.error/Profile.S,tape.mismatch]]
	b.rect(h,10,57,217,96,Color("141429df"))
	for j in rows.size(): b.label(h,17,64+j*12,rows[j],b.GOLD if j==6 else b.PAPER)
