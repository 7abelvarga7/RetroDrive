extends RefCounted
const Route := preload("res://racing/courses.gd")
const D := Route.Design
const Language := preload("res://ui/language.gd")
const Atlas := preload("res://racing/track_map.gd")
const PAD := Atlas.PAD
var atlas := Atlas.new()
var drag_from := -1
var moved := false
var mouse := Vector2.ZERO
var hovering := false
var redos: Array[PackedInt32Array] = []
var road: Route
const INK := Color("18172e")
const MINT := Color("5ee3cc")
const PINK := Color("fa6598")
const WHITE := Color("fff3dc")
const GOLD := Color("ffbf52")
const BLUE := Color("282544")
const LABELS := [["SLOT","HELY"],["BIOME","KÖRNYEZET"],["HILLS","DOMBORZAT"],["RAMPS","RÁMPÁK"],["SCENERY","TÁJVÁLTOZAT"],["DIRECTION","IRÁNY"],
	["EDIT PINS","PONTOK SZERKESZTÉSE"],["LOAD TEMPLATE","SABLON BETÖLTÉSE"],["CLEAR PINS","PONTOK TÖRLÉSE"],["SAVE CIRCUIT","PÁLYA MENTÉSE"]]
const ERRORS := [["READY","KÉSZ"],["AT LEAST FOUR PINS","LEGALÁBB NÉGY PONT"],["32 PINS MAX","LEGFELJEBB 32 PONT"],
	["DUPLICATE PIN","ISMÉTLŐDŐ PONT"],["TURN TOO SHARP","TÚL ÉLES KANYAR"],["LINES CROSS OR TOO CLOSE","KERESZTEZŐ VAGY KÖZELI SZAKASZ"],
	["LOOP TOO SHORT","TÚL RÖVID KÖR"],["LOOP TOO LONG","TÚL HOSSZÚ KÖR"],["SAVE FAILED","SIKERTELEN MENTÉS"]]
const HEIGHTS := [["FLAT","SÍK"],["ROLLING","DOMBOS"],["RIDGE","GERINC"],["ALPINE","ALPESI"]]
var slot := 0
var design := D.new()
var selection := 1
var editing := false
var cursor := 0
var grabbed := -1
var problem := 0
var history: Array[PackedInt32Array] = []
var plans := {}
var undo_log := {}
var slots := {}
var warning := false
var previous := PackedInt32Array()
var line := PackedVector2Array()
var markers := PackedVector2Array()
var summary := ""

# Show exactly where the racing line rounds each pin, including the safe
# launch sites selected by the profile generator. Rebuild only on edits.
func _preview() -> void:
	var packed := design.pack()
	if previous==packed and atlas.road: return
	previous = packed
	road = Route.new()
	road.construct(design)
	atlas.bake(design,road)
	line.clear()
	markers.clear()
	line = atlas.trail.duplicate()
	line.append(line[0])
	for k: int in road.conditions.ramps: markers.append(Atlas.ORIGIN+(atlas.frame*road.points[k])*Atlas.STEP)
	summary = "%.2f KM  +%d M  %d "%[road.total/1000,road.climb,markers.size()]

func open(cfg: ConfigFile,selected: int) -> void:
	plans.clear()
	undo_log.clear()
	slots.clear()
	var empty := -1
	for i in D.SLOTS:
		var plan := D.new()
		if plan.unpack(cfg.get_value("builder",str(i),PackedInt32Array())): slots[i] = true
		elif empty<0: empty = i
	_load(cfg,selected if selected>=0 else maxi(0,empty))

func _load(cfg: ConfigFile,id: int) -> void:
	slot = id
	if not plans.has(id):
		var plan := D.new()
		if not plan.unpack(cfg.get_value("builder",str(id),PackedInt32Array())): plan.preset(id%D.THEMES.size())
		plans[id] = plan
		undo_log[id] = [] as Array[PackedInt32Array]
	design = plans[id]
	history = undo_log[id]
	_reset()

func _reset() -> void:
	drag_from = -1
	moved = false
	hovering = false
	redos.clear()
	atlas.zoom = 1.0
	atlas.offset = Vector2.ZERO
	editing = false
	grabbed = -1
	cursor = design.pins[0] if not design.pins.is_empty() else 0
	problem = D.error(design.pins)
	warning = false

func _remember() -> void:
	redos.clear()
	if history.size()>=48: history.pop_front()
	history.append(design.pins.duplicate())

func _drop() -> void:
	grabbed = -1
	drag_from = -1
	moved = false
	problem = D.error(design.pins)

func _undo() -> void:
	if grabbed>=0: _drop()
	elif history.size():
		redos.append(design.pins.duplicate())
		design.pins = history.pop_back()
	problem = D.error(design.pins)
	warning = false

func _pin() -> void:
	var pins := design.pins
	if grabbed>=0:
		if pins.has(cursor) and pins[grabbed]!=cursor:
			problem = 3
			return
		_remember()
		design.pins[grabbed] = cursor
		grabbed = -1
	elif pins.has(cursor):
		grabbed = pins.find(cursor)
		return
	elif pins.size()>=D.MAX_PINS:
		problem = 2
		return
	else:
		_remember()
		# Clicking on a segment splits it; empty cells extend the route.
		var insert := pins.size()
		for i in pins.size():
			var a := D.cell(pins[i-1])
			var b := D.cell(pins[i])
			if pins.size()>2 and D.cell(cursor).distance_to(Geometry2D.get_closest_point_to_segment(D.cell(cursor),a,b))<0.44:
				insert = i if i else pins.size()
				break
		design.pins.insert(insert,cursor)
	problem = D.error(design.pins)
	warning = false

func _save(g: Node,r: RefCounted) -> void:
	if grabbed>=0: _pin()
	problem = D.error(design.pins)
	if problem or grabbed>=0: return
	var old: Variant = r.config.get_value("builder",str(slot),PackedInt32Array())
	if not old is PackedInt32Array: old = PackedInt32Array()
	var packed := design.pack()
	if not old.is_empty() and packed!=old and not warning:
		warning = true
		return
	r.config.set_value("builder",str(slot),packed)
	r._persist(g)
	if r.save_error:
		if not old.is_empty(): r.config.set_value("builder",str(slot),old)
		else: r.config.erase_section_key("builder",str(slot))
		problem = 8
		return
	r.choice = r.user_start+slot
	r.model = r.GARAGE.find(Route.Book.GRID[D.THEMES[design.theme]])
	r._preview()
	r.selection = 7
	r.state = r.HUB

func key(g: Node,r: RefCounted,k: int) -> void:
	if k in [KEY_T,KEY_F4]:
		if grabbed>=0: _pin()
		if not D.error(design.pins) and grabbed<0:
			_preview()
			r.test_draft(g,road,atlas.station(atlas.pin(cursor))*road.step if editing else 0.0)
		return
	if k in [KEY_EQUAL,KEY_PLUS,KEY_MINUS,KEY_0,KEY_Z]:
		if k==KEY_Z: atlas.change_zoom(atlas.pin(cursor),1.6 if atlas.zoom<2.8 else 0.2)
		else: atlas.change_zoom(atlas.pin(cursor),0.2 if k==KEY_0 else (0.67 if k==KEY_MINUS else 1.5))
		return
	if k==KEY_C:
		if redos.size():
			_drop()
			history.append(design.pins.duplicate())
			design.pins = redos.pop_back()
			problem = D.error(design.pins)
		return
	if k in [KEY_SPACE,KEY_Y] or (not editing and k==KEY_ENTER and selection==9):
		_save(g,r)
		return
	warning = false
	if k==KEY_ESCAPE:
		if grabbed>=0: _drop()
		elif editing: editing = false
		else: r.state = r.HUB
	elif k==KEY_TAB:
		editing = not editing
		_drop()
		if editing: atlas.follow(cursor)
	elif k in [KEY_BACKSPACE,KEY_X]: _undo()
	elif editing:
		match k:
			KEY_LEFT,KEY_A: cursor = cursor/D.COLS*D.COLS+posmod(cursor%D.COLS-1,D.COLS)
			KEY_RIGHT,KEY_D: cursor = cursor/D.COLS*D.COLS+(cursor+1)%D.COLS
			KEY_UP,KEY_W: cursor = posmod(cursor-D.COLS,D.ROWS*D.COLS)
			KEY_DOWN,KEY_S: cursor = (cursor+D.COLS)%(D.ROWS*D.COLS)
			KEY_ENTER: _pin()
			KEY_DELETE:
				var pos := grabbed if grabbed>=0 else design.pins.find(cursor)
				if pos>=0:
					_remember()
					design.pins.remove_at(pos)
					_drop()
		atlas.follow(cursor)
	elif k in [KEY_UP,KEY_DOWN,KEY_W,KEY_S]:
		selection = posmod(selection+(-1 if k in [KEY_UP,KEY_W] else 1),LABELS.size())
	elif k in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D,KEY_ENTER]:
		var delta := -1 if k in [KEY_LEFT,KEY_A] else 1
		match selection:
			0: _load(r.config,posmod(slot+delta,D.SLOTS))
			1:
				var untouched := not slots.has(slot) and design.pins==PackedInt32Array(D.SHAPES[design.theme])
				design.theme = posmod(design.theme+delta,D.THEMES.size())
				if untouched:
					design.pins = PackedInt32Array(D.SHAPES[design.theme])
					_reset()
				design.ramps = design.theme in [1,2,3,6]
			2: design.relief = posmod(design.relief+delta,HEIGHTS.size())
			3: design.ramps = not design.ramps
			4: design.seed_id = posmod(design.seed_id+delta,16)
			5: design.reversed = not design.reversed
			6: editing = true
			7,8:
				if k!=KEY_ENTER: return
				_remember()
				design.pins = PackedInt32Array(D.SHAPES[design.theme]) if selection==7 else PackedInt32Array()
				_reset()
				editing = true

func pointer(g: Node,r: RefCounted,event: InputEvent,p: Vector2) -> void:
	hovering = PAD.has_point(p)
	if event is InputEventMouseMotion:
		if event.button_mask&MOUSE_BUTTON_MASK_MIDDLE and hovering:
			atlas.pan(p-mouse)
		mouse = p
		if hovering:
			var v := atlas.cell(p).round()
			cursor = int(v.x+v.y*D.COLS)
			if drag_from>=0 and cursor!=drag_from: moved = true
		return
	if not event is InputEventMouseButton: return
	if not event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT and drag_from>=0 and hovering:
			var v := atlas.cell(p).round()
			cursor = int(v.x+v.y*D.COLS)
			if cursor!=drag_from: moved = true
		if event.button_index==MOUSE_BUTTON_LEFT and drag_from>=0:
			if not hovering: _drop()
			elif moved: _pin()
			drag_from = -1
		return
	mouse = p
	if event.button_index==MOUSE_BUTTON_RIGHT:
		_undo()
		drag_from = -1
	elif hovering and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		atlas.change_zoom(p,1.4 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.4)
	elif event.button_index==MOUSE_BUTTON_LEFT:
		warning = warning and Rect2(418,270,202,24).has_point(p)
		if hovering:
			editing = true
			var v := atlas.cell(p).round()
			cursor = int(v.x+v.y*D.COLS)
			if design.pins.has(cursor) and grabbed<0:
				drag_from = cursor
				moved = false
			_pin()
		elif Rect2(418,54,202,240).has_point(p):
			editing = false
			_drop()
			selection = floori((p.y-54)/24)
			key(g,r,KEY_ENTER if selection>=6 else (KEY_LEFT if p.x<515 else KEY_RIGHT))
		elif Rect2(418,298,202,23).has_point(p): key(g,r,KEY_T)
		elif Rect2(14,323,396,36).has_point(p):
			if p.x<100: _undo()
			elif p.x<180: key(g,r,KEY_C)
			elif p.x<264: key(g,r,KEY_DELETE)
			else: atlas.change_zoom(PAD.get_center(),0.25)

func input(g: Node,r: RefCounted,event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		hovering = false
		key(g,r,event.keycode)
	elif event is InputEventMouseButton or event is InputEventMouseMotion:
		pointer(g,r,event,g.pixels.get_mouse_position()/g.view.factor)

func _segment(h: Control,a: Vector2,b: Vector2,col: Color,dashed := false) -> void:
	var visible := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a,b]),PackedVector2Array([
		PAD.position,Vector2(PAD.end.x,PAD.position.y),PAD.end,Vector2(PAD.position.x,PAD.end.y)]))
	if visible.is_empty(): return
	var strip: PackedVector2Array = visible[0]
	if strip.size()<2: return
	if dashed: h.draw_dashed_line(strip[0],strip[-1],col,2,4)
	else: h.draw_line(strip[0],strip[-1],col,2)

func draw(h: Control,pad: bool) -> void:
	var lang := Language.selected
	var hu := lang==1
	var f: RefCounted = h.font
	var pins := design.pins
	var here := atlas.pin(cursor)
	h.draw_rect(Rect2(0,0,640,360),INK)
	f.text(h,Vector2(15,10),"PÁLYAÉPÍTŐ" if hu else "CIRCUIT BUILDER",MINT,2)
	var tool := ""
	if editing or hovering:
		if grabbed>=0: tool = "ELHELYEZÉS" if hu else "PLACE PIN"
		elif pins.has(cursor): tool = "MOZGATÁS" if hu else "MOVE PIN"
		else: tool = "ÚJ PONT" if hu else "ADD PIN"
		f.text(h,Vector2(268,11),tool,PINK if grabbed>=0 else WHITE,1,true)
	if not problem:
		_preview()
		f.text(h,Vector2(16,31),summary+("RÁMPA" if hu else "RAMPS"),GOLD)
		atlas.station(mouse if hovering else (here if editing else atlas.at(line[0])))
	else:
		atlas.bake(design,null)
		f.text(h,Vector2(16,31),ERRORS[problem][lang],PINK)
	atlas.draw(h)
	if grabbed<0 and not problem: atlas.labels(h,lang,here if editing or hovering else Vector2.INF)
	var scale_m := 500 if atlas.zoom<1.6 else 200
	var span := roundf(scale_m*Atlas.STEP*atlas.zoom/D.UNIT)
	f.text(h,Vector2(257,32),"%d M"%scale_m,WHITE)
	h.draw_rect(Rect2(293,35,span,2),WHITE)
	for x in [293,293+span]: h.draw_rect(Rect2(x,32,1,5),WHITE)
	h.draw_rect(PAD,MINT if editing else BLUE,false,2)
	if editing or hovering:
		for i in D.COLS*D.ROWS:
			var p := atlas.pin(i)
			if PAD.grow(-2).has_point(p): h.draw_rect(Rect2(p,Vector2.ONE*1.4),Color("fff3dc99"))
	if problem:
		for i in pins.size():
			var p := atlas.pin(pins[i])
			if i or pins.size()>2: _segment(h,atlas.pin(pins[i-1]),p,INK,i==0)
	if grabbed>=0 and grabbed<pins.size():
		atlas.drag(design,grabbed,cursor)
		if atlas.issue:
			for n: int in [grabbed-1,(grabbed+1)%pins.size()]:
				_segment(h,here,atlas.pin(pins[n]),PINK)
		else: atlas.trace(h)
	elif (editing or hovering) and pins.size() and not pins.has(cursor):
		var split := -1
		var point := D.cell(cursor)
		if pins.size()>2:
			for i in pins.size():
				if point.distance_to(Geometry2D.get_closest_point_to_segment(point,D.cell(pins[i-1]),D.cell(pins[i])))<0.44:
					split = i
					f.text(h,Vector2(320,11),"FELEZÉS" if hu else "SPLIT",MINT,1,true)
					break
		_segment(h,atlas.pin(pins[split-1 if split>=0 else -1]),here,WHITE,true)
		if split>=0 or pins.size()>1: _segment(h,here,atlas.pin(pins[maxi(0,split)]),WHITE,true)
	for i in pins.size():
		var p := atlas.pin(pins[i])
		if not PAD.grow(-6).has_point(p): continue
		var on := i==grabbed or ((editing or hovering) and cursor==pins[i])
		h.draw_circle(p,6 if on else 4.5,INK)
		h.draw_circle(p,4 if on else 3,PINK if on else (MINT if editing else Atlas.PAPER))
		h.draw_circle(p,1.5,INK)
	if (editing or hovering) and PAD.grow(-6).has_point(here):
		h.draw_rect(Rect2(here-Vector2.ONE*6,Vector2.ONE*12),PINK if grabbed>=0 else WHITE,false,2)
	var fields := ["%02d  "%(slot+1)+(("MENTETT" if hu else "SAVED") if slots.has(slot) else ("ÚJ" if hu else "NEW")),
		D.LABELS[design.theme][lang],HEIGHTS[design.relief][lang],(("BE" if hu else "ON") if design.ramps else ("KI" if hu else "OFF")),
		"%02d / 16"%(design.seed_id+1),("FORDÍTVA" if hu else "REVERSE") if design.reversed else ("ELŐRE" if hu else "FORWARD")]
	for i in LABELS.size():
		var y := 54+i*24
		var active := i==selection and not editing
		var shade := MINT if active else (Color("3a3759") if i>=6 else BLUE)
		if i==9 and not active: shade = Color("225b5f")
		h.draw_rect(Rect2(418,y,202,22),shade)
		var label: String = LABELS[i][lang]
		if i==9: label += "      "+("Y" if pad else "SPACE")
		f.text(h,Vector2(425,y+7),label,INK if active else WHITE)
		if i<6: f.text(h,Vector2(557,y+7),"< "+fields[i]+" >",INK if active else GOLD,1,true)
	h.draw_rect(Rect2(418,298,202,22),BLUE if problem else GOLD)
	f.text(h,Vector2(519,305),("L3" if pad else "T")+("   PRÓBAKÖR" if hu else "   TEST DRIVE"),WHITE if problem else INK,1,true)
	var status := "%02d/32   "%pins.size()
	if not problem:
		var j := atlas.nearest
		var district := road.districts.at(j*road.step)
		status += "%s   %s   %+.1f%%   %d M"%[road.districts.NAMES[district][lang],Route.Book.SURFACE[road.surfaces[j]][lang],road.grade(j*road.step)*100,roundi(road.levels[j])]
		if road.tunnels[j]: status += "  ALAGÚT" if hu else "  TUNNEL"
	else: status += ERRORS[problem][lang]
	if grabbed>=0 and atlas.issue: status = ERRORS[atlas.issue][lang]
	if warning: status = "FELÜLÍRÁS? MENTS ÚJRA" if hu else "OVERWRITE? SAVE AGAIN"
	f.text(h,Vector2(17,305),status,PINK if problem or warning or (grabbed>=0 and atlas.issue) else WHITE)
	f.text(h,Vector2(600,23),"%.1fX"%atlas.zoom,WHITE,1,true)
	var tools := "X VISSZA    VIEW ISMÉT    RB TÖRLÉS    R3 NAGYÍTÁS    LB PONTOK    B KI" if hu else "X UNDO    VIEW REDO    RB DELETE    R3 ZOOM    LB EDIT    A MOVE    B BACK"
	if not pad:
		tools = "VISSZA        ISMÉT        TÖRLÉS       TELJES TÉRKÉP" if hu else "UNDO          REDO          DELETE        FIT MAP"
	f.text(h,Vector2(20,334),tools,MINT)
	if not pad:
		f.text(h,Vector2(519,334),"HÚZÁS / GÖRGŐ / KÖZÉPSŐ GOMB" if hu else "DRAG / WHEEL ZOOM / MIDDLE PAN",WHITE,1,true)
