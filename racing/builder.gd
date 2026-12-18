extends RefCounted
const Route := preload("res://racing/courses.gd")
const D := Route.Design
const Language := preload("res://ui/language.gd")
const ORIGIN := Vector2(32,71)
const STEP := 19
const PAD := Rect2(19,54,388,243)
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
var colors := PackedColorArray()
var markers := PackedVector2Array()
var summary := ""

# Show exactly where the racing line rounds each pin, including the safe
# launch sites selected by the profile generator. Rebuild only on edits.
func _preview() -> void:
	var packed := design.pack()
	if previous==packed: return
	previous = packed
	var road := Route.new()
	road.construct(design)
	var frame := design.grid_frame()
	line.clear()
	markers.clear()
	colors.clear()
	for i in range(0,road.points.size(),5):
		line.append(ORIGIN+(frame*road.points[i])*STEP)
		var kind := road.surfaces[i]
		var color := MINT if kind==Route.Book.TARMAC else Color(Route.Book.ROAD[kind]).lightened(0.35)
		colors.append(GOLD if road.tunnels[i] else color)
	line.append(line[0])
	colors.append(colors[0])
	for k: int in road.conditions.ramps: markers.append(ORIGIN+(frame*road.points[k])*STEP)
	summary = "%.2f KM   +%d M   %d "%[road.total/1000,road.climb,markers.size()]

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
	editing = false
	grabbed = -1
	cursor = design.pins[0] if not design.pins.is_empty() else 0
	problem = D.error(design.pins)
	warning = false

func _remember() -> void:
	if history.size()>=48: history.pop_front()
	history.append(design.pins.duplicate())

func _undo() -> void:
	if grabbed>=0: grabbed = -1
	elif history.size(): design.pins = history.pop_back()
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
	if k in [KEY_SPACE,KEY_Y] or (not editing and k==KEY_ENTER and selection==9):
		_save(g,r)
		return
	warning = false
	if k==KEY_ESCAPE:
		if grabbed>=0: grabbed = -1
		elif editing: editing = false
		else: r.state = r.HUB
	elif k==KEY_TAB:
		editing = not editing
		grabbed = -1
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
					problem = D.error(design.pins)
					grabbed = -1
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

func input(g: Node,r: RefCounted,event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		key(g,r,event.keycode)
	elif event is InputEventMouseButton and event.pressed:
		var p: Vector2 = g.pixels.get_mouse_position()/g.view.factor
		if event.button_index==MOUSE_BUTTON_RIGHT:
			_undo()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if PAD.has_point(p):
				editing = true
				var v := ((p-ORIGIN)/STEP).round().clamp(Vector2.ZERO,Vector2(D.COLS-1,D.ROWS-1))
				cursor = int(v.x+v.y*D.COLS)
				_pin()
			elif Rect2(418,54,202,240).has_point(p):
				editing = false
				grabbed = -1
				selection = floori((p.y-54)/24)
				key(g,r,KEY_ENTER if selection>=6 else (KEY_LEFT if p.x<515 else KEY_RIGHT))

func draw(h: Control,pad: bool) -> void:
	var lang := Language.selected
	var hu := lang==1
	var f: RefCounted = h.font
	var id: int = D.THEMES[design.theme]
	var accent := Color(Route.ACCENT[id])
	h.draw_rect(Rect2(0,0,640,360),INK)
	f.text(h,Vector2(20,18),"PÁLYAÉPÍTŐ" if hu else "CIRCUIT BUILDER",MINT,2)
	if not problem:
		_preview()
		f.text(h,Vector2(466,24),summary+("RÁMPA" if hu else "RAMPS")+"    /    180 M",accent,1,true)
	else: f.text(h,Vector2(507,24),D.LABELS[design.theme][lang]+"   /   180 M",accent,1,true)
	h.draw_rect(PAD,BLUE.lerp(Color(Route.GROUND[id]),0.19))
	h.draw_rect(PAD,MINT if editing else BLUE,false,2)
	for i in D.COLS*D.ROWS:
		var p := ORIGIN+D.cell(i)*STEP
		h.draw_rect(Rect2(p-Vector2.ONE,Vector2(2,2)),Color("7c7d91"))
	var pins := design.pins
	if not problem and line.size()>1:
		h.draw_polyline(line,INK,7)
		h.draw_polyline_colors(line,colors,4)
		h.draw_circle(line[0],5,GOLD)
		for p in markers: h.draw_circle(p,2.4,PINK)
	for i in pins.size():
		var a := ORIGIN+D.cell(pins[i-1])*STEP
		var b := ORIGIN+D.cell(pins[i])*STEP
		if problem:
			if i: h.draw_line(a,b,accent,3)
			elif pins.size()>2: h.draw_dashed_line(a,b,PINK,2,5)
		else: h.draw_line(a,b,Color("fff3dc56"),1)
		if a.distance_to(b)>27:
			var dir := a.direction_to(b)*(-1 if design.reversed else 1)
			var m := (a+b)*0.5
			for side: int in [-1,1]: h.draw_line(m+dir*4,m-dir*3+dir.orthogonal()*side*4,WHITE,1.5)
	for i in pins.size():
		var p := ORIGIN+D.cell(pins[i])*STEP
		h.draw_circle(p,6,INK)
		h.draw_circle(p,4,accent)
	if editing:
		var pt := ORIGIN+D.cell(cursor)*STEP
		if grabbed>=0:
			for n: int in [grabbed-1,(grabbed+1)%pins.size()]:
				h.draw_line(pt,ORIGIN+D.cell(pins[n])*STEP,PINK,2)
		h.draw_rect(Rect2(pt-Vector2.ONE*8,Vector2.ONE*16),PINK if grabbed>=0 else WHITE,false,2)
	var fields := ["%02d  "%(slot+1)+(("MENTETT" if hu else "SAVED") if slots.has(slot) else ("ÚJ" if hu else "NEW")),
		D.LABELS[design.theme][lang],HEIGHTS[design.relief][lang],(("BE" if hu else "ON") if design.ramps else ("KI" if hu else "OFF")),
		"%02d / 16"%(design.seed_id+1),("FORDÍTVA" if hu else "REVERSE") if design.reversed else ("ELŐRE" if hu else "FORWARD")]
	for i in LABELS.size():
		var y := 54+i*24
		var active := i==selection and not editing
		var shade := MINT if active else (Color("3a3759") if i>=6 else BLUE)
		h.draw_rect(Rect2(418,y,202,22),shade)
		f.text(h,Vector2(425,y+7),LABELS[i][lang],INK if active else WHITE)
		if i<6: f.text(h,Vector2(557,y+7),"< "+fields[i]+" >",INK if active else GOLD,1,true)
	var status: String = ERRORS[problem][lang]
	if warning: status = "FELÜLÍRÁS? MENTS ÚJRA" if hu else "OVERWRITE? SAVE AGAIN"
	f.text(h,Vector2(215,307),"%02d / 32    "%pins.size()+status,PINK if problem or warning else MINT,1,true)
	f.text(h,Vector2(518,307),("Y" if pad else "SPACE")+("  MENTÉS" if hu else "  SAVE"),GOLD,1,true)
	var hints := ["LB","A","X","RB","B"] if pad else ["TAB","ENTER","BACKSPACE","DEL","ESC"]
	var guide := "%s  RÁCS     %s  PONT / MOZGATÁS     %s  VISSZA     %s  TÖRLÉS     %s  KI" if hu else "%s  GRID     %s  PIN / MOVE     %s  UNDO     %s  REMOVE     %s  BACK"
	f.text(h,Vector2(320,335),guide%hints,WHITE,1,true)
