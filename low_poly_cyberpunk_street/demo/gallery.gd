extends Node
## The pack's gallery: each prop on its own or all of them laid out, turned with the mouse, its
## animations on buttons.
## Keys: left / right, 1 to 3 for the animations, A for all, H (or Help) for the guide: a panel over
## everything with the level's story and steps (`_instructions`), the made ones struck through and the
## next lit, then the keys, scrolling where it runs long, with Back, and Out and Sparkle on foot (a
## browser letting the mouse go on Esc brings it up); walking in says the story. A pack with a level
## (props.json's "layout") opens on it (a kit's first prop is a floor tile), shows it on L and
## walks it on W: WASD and the mouse, Shift to run, E to
## open what is in front, F for the torch, Esc to stop; everything E does something to glints
## (sparkle.gd), T turning the glints off and on. A pack
## of machines (a prop's "use" in props.json, run by its scene's machine.gd) is used with E on foot:
## what the dot is on, taking what it needs from what you carry; the layout's "machines" wire the
## level's ones together (an id, the ids it needs), its lights can need one, and its "puzzle" is
## the uses that get its door open ("uses"), the story round them ("goal") and what each asks of the
## walker ("steps", a line a use, one line for a run of uses one step; worded from the machines
## without), the Help's instructions and the hint after each step alike. A pack of pickups (a prop's "pickup", run by its scene's
## pickup.gd) has them taken, saved at or opened the same way, an item held up in inspect.gd as it
## is taken, and a prop's own on I. The layout's "running" names the pieces whose loop plays in the
## level (trees swaying, a fire), its "open" the machines that start used (a house's room doors); its "fog" and "ambient", if any, set the dark's for walking it, its
## "sun" ({at: [pitch, yaw] degrees, color, energy}) a key light over it (a star's, in space), its
## "sky" ([top, horizon, land] hex) and "haze" ([from, to] m) an outdoor one's day round it (its land
## at "land_at" m, 5 cm under 0 unless set below its ground's dips and its water's waves), its
## "far" how far the walker sees (60 m unless), its "glow" the bloom round what's lit on foot (a
## neon street's), its "frame" ([low, high] corners) the box the level's view frames, where its
## far pieces (a planet) would make it a speck, and its "look" (a capture's camera) a first view of it
## lit as walked, in place of the plan from above. A machine whose prop has a `fly` in its "game" (a ship) is flown once a use leaves it live: the mouse steers, W and S
## thrust, A and D strafe, Space and Ctrl climb and sink, Shift boosts, a chase camera `behind` and
## `above` it, within a third of "far" of the start; `speed`, `boost`, and its sphere's `radius` at
## `centre` (the prop's space) for what it bumps.

const FLOOR := Color(0.13, 0.12, 0.11)
const WALL := Color(0.2, 0.19, 0.17)
const GAP := 0.05
const WRAP := 24.0  # the widest line of the all-props view
const EYE := 1.6
const SPARKLE := preload("../sparkle.gd")
const STEP := 0.3  # the highest edge the walker steps up
const CUT := 2.9  # the level's view leaves out what stands or hangs this high: an upper storey, the ceilings' lamps
const HUNG := 3.95  # and what hangs lower on rods from a ceiling, not seen: a sign

## Hides the panel and stops the camera turning on its own, for the store captures.
@export var still := false
## Opens on the first prop. Off for the captures of a set: Godot 4.7 errors on a converted prop's
## scene put up again in the frame after its first instance went.
@export var start := true

var dir: String
var props: Array
var level: Dictionary
var walker: CharacterBody3D
var eye := 0.0  # the camera's height on foot: eased after the body up or down a stair's riser
var ship: Node3D  # the machine flown, while it is
var fly := {}  # its prop's game.fly
var flight := Vector3.ZERO  # its velocity
var roll := 0.0
var daylit := false  # a level's sky is up (_sky)
var deep := 0.0  # how far the shown set's or level's farthest piece reaches (a sky round it), in the view
var machines := {}  # the level's, by id
var items: Array = []  # carried
var done: Array = []  # the puzzle's uses, whether each is made, on foot
var inspect: CanvasLayer  # a pickups pack's, for what is taken
var prompt := Label.new()
var hud := CanvasLayer.new()
var carried_label := Label.new()
var note := Label.new()
var note_left := 0.0
var said_on := -1  # the frame the note was last set
var help := PanelContainer.new()  # the guide, on Help or H
var help_text := RichTextLabel.new()
var help_scroll := ScrollContainer.new()
var out_button := Button.new()
var sparkle_button := Button.new()
var guide_area := CenterContainer.new()  # where the guide sits, centred
var captured := false  # the mouse held on foot, last frame
var held_at := 0  # when the browser last locked the mouse, in ms
var put_away_at := 0  # when the inspect view last closed, in ms: its Esc lets the browser's mouse go too
const GUIDE_WIDTH := 680.0
const GUIDE_FRAME := 100.0  # the panel round its text: margins, border and buttons
const WALK_KEYS := "WASD and the mouse to walk, E to use or take, F for the torch, Shift to run, Esc to leave, H for help"
const FLY_KEYS := "Mouse to steer, W and S thrust, A and D strafe, Space and Ctrl up and down, Shift to boost, Esc to leave, H for help"
var walk_keys := WALK_KEYS  # less its E with nothing to use
var sparkles := true  # the level's glints on what E does something to, T off and on
var glints: Array = []  # theirs, and the pickups' (which glint themselves)
var torch: SpotLight3D
var sun := DirectionalLight3D.new()
var rim := DirectionalLight3D.new()
var index := 0
var all_view := false
var world := Node3D.new()
var shown := Node3D.new()
var cam := Camera3D.new()
var wall := MeshInstance3D.new()
var ground := MeshInstance3D.new()
var env := Environment.new()
var yaw := 0.5
var pitch := -0.4
var rise := 0.2  # how far below its target the camera may go
var dist := 1.0
var target := Vector3.ZERO
var idle := 0.0
var ui := CanvasLayer.new()
var icon := TextureRect.new()
var title := Label.new()
var info := Label.new()
var anim_bar := HBoxContainer.new()


func _ready() -> void:
	dir = (get_script() as Script).resource_path.get_base_dir().get_base_dir()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/props.json"))
	props = data["props"]
	level = data.get("layout", {})
	add_child(world)
	_stage()
	world.add_child(shown)
	world.add_child(cam)
	cam.current = true
	cam.fov = 40
	_ui()
	if props.any(func(p): return p.has("pickup")):
		inspect = load(dir + "/inspect.gd").new()
		inspect.closed.connect(_inspected)
		add_child(inspect)
	if start:  # a pack with a level opens on it: a kit's first prop is a floor tile
		if level.is_empty() or still:
			show_prop(0)
		elif level.has("look"):
			show_level(false)
			var c: Array = level["look"]
			look(Vector3(c[0][0], c[0][1], c[0][2]), c[1], c[2], c[3])
		else:
			show_level()


func _stage() -> void:
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.04, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.62)
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color(0.04, 0.04, 0.05)
	env.fog_density = 0.04
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	world.add_child(sun)
	rim.rotation_degrees = Vector3(-25, 150, 0)
	rim.light_color = Color(0.5, 0.6, 0.9)
	rim.light_energy = 0.4
	world.add_child(rim)
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	ground.mesh = plane
	ground.position.y = -0.003  # under a floor piece, not through it
	ground.material_override = _flat(FLOOR)
	world.add_child(ground)
	var quad := QuadMesh.new()
	quad.size = Vector2(40, 6)
	wall.mesh = quad
	wall.position = Vector3(0, 3, -0.002)
	wall.material_override = _flat(WALL)
	world.add_child(wall)


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.metallic_specular = 0.0
	return m


func _ui() -> void:
	add_child(ui)
	var top := VBoxContainer.new()
	top.position = Vector2(20, 16)
	ui.add_child(top)
	icon.custom_minimum_size = Vector2(96, 96)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top.add_child(icon)
	for l in [title, info]:
		l.add_theme_color_override("font_shadow_color", Color.BLACK)
		l.add_theme_constant_override("shadow_offset_x", 2)
		l.add_theme_constant_override("shadow_offset_y", 2)
		top.add_child(l)
	title.add_theme_font_size_override("font_size", 26)
	info.add_theme_font_size_override("font_size", 15)
	info.modulate = Color(0.85, 0.82, 0.75)
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.position.y -= 16
	ui.add_child(bar)
	_button(bar, "<", func() -> void: show_prop(index - 1))
	_button(bar, ">", func() -> void: show_prop(index + 1))
	bar.add_child(anim_bar)
	_button(bar, "All", toggle_all)
	if not level.is_empty():
		_button(bar, "Level", show_level)
		_button(bar, "Walk", walk.bind(true))
	_button(bar, "Help", func() -> void: show_help(not help.visible))
	var hint := Label.new()
	hint.text = "drag to turn, wheel to zoom"
	hint.add_theme_font_size_override("font_size", 13)
	hint.modulate = Color(1, 1, 1, 0.5)
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.position += Vector2(-16, 16)
	ui.add_child(hint)
	var over := CanvasLayer.new()  # over the HUD and the bar
	over.layer = 3
	add_child(over)
	guide_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	guide_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.add_child(guide_area)
	var card := StyleBoxFlat.new()  # dark enough to read over a lit level, its edge seen on the dark studio
	card.bg_color = Color(0.03, 0.03, 0.04, 0.88)
	card.border_color = Color(1, 1, 1, 0.18)
	card.set_border_width_all(1)
	card.set_corner_radius_all(6)
	card.set_content_margin_all(24)
	help.add_theme_stylebox_override("panel", card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	help.add_child(box)
	help_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(help_scroll)
	help_text.custom_minimum_size.x = GUIDE_WIDTH
	help_text.bbcode_enabled = true
	help_text.fit_content = true
	help_text.scroll_active = false
	help_text.mouse_filter = Control.MOUSE_FILTER_PASS
	help_scroll.add_child(help_text)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	box.add_child(buttons)
	_button(buttons, "Back (H)", show_help.bind(false))
	out_button.text = "Out (Esc)"
	out_button.focus_mode = Control.FOCUS_NONE
	out_button.pressed.connect(_out)
	buttons.add_child(out_button)
	sparkle_button.text = "Sparkle (T)"
	sparkle_button.toggle_mode = true
	sparkle_button.button_pressed = sparkles
	sparkle_button.focus_mode = Control.FOCUS_NONE
	sparkle_button.toggled.connect(set_sparkles)
	buttons.add_child(sparkle_button)
	help.hide()
	guide_area.add_child(help)
	ui.visible = not still
	add_child(hud)
	hud.hide()
	carried_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	carried_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	carried_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	carried_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	carried_label.position += Vector2(-24, -20)
	carried_label.add_theme_font_size_override("font_size", 24)
	# across the middle eight tenths, wrapped and growing up: a puzzle's goal outruns the screen
	note.anchor_left = 0.1
	note.anchor_right = 0.9
	note.anchor_top = 1.0
	note.anchor_bottom = 1.0
	note.offset_top = -90
	note.offset_bottom = -90
	note.grow_vertical = Control.GROW_DIRECTION_BEGIN
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var dot := ColorRect.new()
	dot.name = "Dot"
	dot.color = Color(1, 1, 1, 0.7)
	dot.size = Vector2(4, 4)
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.position -= Vector2(2, 2)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE  # a lock clicked on it held the pointer there: it ate the look
	var keys := Label.new()
	keys.name = "Keys"
	keys.position = Vector2(20, 16)
	keys.modulate = Color(1, 1, 1, 0.5)
	keys.visible = not still
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.position.y += 40
	prompt.modulate = Color(1, 1, 1, 0.8)
	for c in [carried_label, note, keys, prompt]:
		c.add_theme_color_override("font_shadow_color", Color.BLACK)
		c.add_theme_constant_override("shadow_offset_x", 2)
		c.add_theme_constant_override("shadow_offset_y", 2)
	for c in [carried_label, note, dot, keys, prompt]:
		hud.add_child(c)


func _button(box: Container, text: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.x = 44
	b.pressed.connect(pressed)
	box.add_child(b)
	return b


## Shows the prop at `i` (wrapping round) alone, framed.
func show_prop(i: int) -> void:
	index = posmod(i, props.size())
	all_view = false
	_clear()
	_dark(false)
	env.glow_enabled = false
	var p: Dictionary = props[index]
	var held: bool = p["place"] == "hand"
	var lift := Vector3(0, 0.2 - p["min"][2], 0) if held else Vector3.ZERO  # upright in the air, room below for a magazine to drop
	_place(p, lift)
	var framed: Array = p.get("frame", [p["min"], p["max"]])
	var lo := _gd(framed[0]) + lift
	var hi := _gd(framed[1]) + lift
	var box := AABB(lo, Vector3.ZERO).expand(hi)
	ground.position.y = minf(-0.003, lo.y - 0.003)  # under what goes below the floor too (a channel)
	target = box.get_center()
	dist = maxf(0.12, box.size.length() * 0.5 / sin(deg_to_rad(cam.fov * 0.5)) * 1.15)
	var hung: bool = lo.y > 1.5 and p["place"] != "wall"  # a ceiling and what hangs from it: seen from below
	pitch = 0.35 if hung else (-0.75 if box.size.y < 0.1 else -0.3)
	rise = 0.8 if hung else 0.2
	yaw = 0.5
	wall.visible = p["place"] == "wall" or held
	if held:  # from the right, its side filling the view, before the wall and lit from over the
		# camera's shoulder
		pitch = -0.12
		yaw = -1.35
		cam.fov = 20  # long, so a weapon's near and far ends are drawn to one scale
		var t := tan(deg_to_rad(cam.fov * 0.5))
		dist = maxf(box.size.z / cam.get_viewport().get_visible_rect().size.aspect(), box.size.y) * 0.5 / t * 1.2
		var back := Basis.from_euler(Vector3(0, yaw, 0))
		wall.basis = back
		wall.position = Vector3(target.x, 3, target.z) - back.z * maxf(0.3, box.size.z * 0.6)
		sun.rotation = Vector3(-0.6, yaw + 0.6, 0)
	env.fog_density = 0.04 * minf(1.0, 6.0 / dist)  # as thick at any distance: a crane or a ship framed from far off isn't lost in it
	var icon_path := "%s/icons/%s.png" % [dir, p["name"]]
	icon.texture = load(icon_path) if ResourceLoader.exists(icon_path) else null
	icon.visible = icon.texture != null
	title.text = p["title"]
	info.text = "%s  |  %d / %d  |  %d triangles  |  %s m\n%s" % [
		p["group"].capitalize(), index + 1, props.size(), p["tris"], _size(p["size"]), p["note"]]
	for b in anim_bar.get_children():
		b.queue_free()
	for a in p["anims"]:
		_button(anim_bar, a["name"], func() -> void: play(a["name"]))
	if p.has("pickup") and inspect:
		_button(anim_bar, "Inspect", inspect_shown)
		info.text += ("  |  " if p["note"] else "") + "I to inspect"


## The shown prop held up in the inspect view.
func inspect_shown() -> void:
	if inspect and not all_view and shown.get_child_count() > 0:
		inspect.open(shown.get_child(0))


## The first placed `name` (or, if none is, the prop on its own) held up in the inspect view; with
## `reveal`, its reveal played through: for a capture.
func inspect_prop(name: String, reveal := false) -> void:
	var node: Node3D
	for n in shown.get_children():
		if n.has_meta("prop") and n.get_meta("prop")["name"] == name:
			node = n
			break
	if not node:
		var names: Array = props.map(func(p): return p["name"])
		node = _place(props[names.find(name)], Vector3(0, -100, 0))
	inspect.open(node)
	if reveal:
		inspect.reveal_now()


func _inspected() -> void:
	put_away_at = Time.get_ticks_msec()
	if walker and not still:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Every prop at once: the wall props on the wall, the floor props before it and the small
## items and held ones in front, a cluster per group.
func show_all() -> void:
	all_view = true
	_clear()
	_dark(false)
	for b in anim_bar.get_children():
		b.queue_free()
	var rows := {"wall": [], "floor": [], "item": []}
	for p in props:
		rows["item" if p["place"] == "hand" else p["place"]].append(p)
	var wall_width := _row(rows["wall"], 0.0, 0.18, true).x
	var floor_size := _row(rows["floor"], 0.3, 0.25)
	var groups: Array = []
	var by_group := {}
	for p in rows["item"]:
		if p["group"] not in by_group:
			by_group[p["group"]] = []
			groups.append(p["group"])
		by_group[p["group"]].append(p)
	var clusters: Array = []
	for g in groups:
		clusters.append(_cluster(by_group[g]))
	var per_row := maxi(1, ceili(clusters.size() / 2.0))  # a sampler may hold no hand-held items
	var z := 0.3 + floor_size.y + 0.6
	var width := maxf(wall_width, floor_size.x)
	for r in range(0, clusters.size(), per_row):
		var line := clusters.slice(r, r + per_row)
		var line_width := 0.0
		var depth := 0.0
		for c in line:
			line_width += c.get_meta("size").x + 0.25
			depth = maxf(depth, c.get_meta("size").y)
		width = maxf(width, line_width)
		var x := -line_width * 0.5
		for c in line:
			c.position = Vector3(x, 0, z)
			x += c.get_meta("size").x + 0.25
		z += depth + 0.35
	wall.visible = true
	(ground.mesh as PlaneMesh).size = Vector2(maxf(40, width + 4), maxf(40, 2 * z + 4))
	target = Vector3(0, 0.45, z * 0.45)
	dist = maxf(5.2, maxf(width, z) * 0.75)
	env.fog_density = 0.04 * minf(1.0, 6.0 / dist)  # a wide set (a meadow's hills and barn) not lost in the dark of it
	pitch = -0.42
	yaw = 0.0
	icon.hide()
	title.text = "All %d props" % props.size()
	info.text = "%d triangles in all" % props.reduce(func(s, p): return s + p["tris"], 0)


func toggle_all() -> void:
	if all_view:
		show_prop(index)
	else:
		show_all()


## Props laid out as given: [name, [x, y, z] in metres, turn in degrees, and a pose if any: [clip, seconds]], for a composed shot.
func show_set(items: Array) -> void:
	all_view = true
	_clear()
	_dark(false)
	var named := {}
	for p in props:
		named[p["name"]] = p
	for it in items:
		var p: Dictionary = named[it[0]]
		var n := _place(p, Vector3(it[1][0], it[1][1], it[1][2]))
		n.rotation_degrees.y = it[2] if it.size() > 2 else 0.0
		deep = maxf(deep, n.position.length() + Vector3(p["size"][0], p["size"][1], p["size"][2]).length() / 2)
		ground.position.y = minf(ground.position.y, it[1][1] + p["min"][2] - 0.003)
		if p["place"] == "hand":
			_lay(n, p)
		if it.size() > 3:  # held there
			var player := n.find_child("AnimationPlayer", true, false) as AnimationPlayer
			player.play(it[3][0])
			player.seek(it[3][1], true)
			player.pause()
	wall.visible = true


## The level: its pieces where the layout puts them ([name, [x, y, z] in Blender's metres, turn in
## degrees]) and its lights, in the dark; as a plan, lit enough to read from above and without its
## upper storey.
func show_level(plan := true) -> void:
	all_view = true
	_clear()
	_dark(true)
	for b in anim_bar.get_children():
		b.queue_free()
	var named := {}
	for p in props:
		named[p["name"]] = p
	var framed: Array = level.get("view", level.get("frame", []))  # "view" moves the plan's camera alone, the play test's navigation still baked from all of it
	var box := AABB(_gd(framed[0]), Vector3.ZERO).expand(_gd(framed[1])) if framed else AABB()
	var placed: Array = []
	for it in level["pieces"]:
		var n := _place(named[it[0]], _gd(it[1]))
		n.rotation_degrees.y = it[2]
		var size: Array = named[it[0]]["size"]
		deep = maxf(deep, n.position.length() + Vector3(size[0], size[1], size[2]).length() / 2)
		var foot: float = named[it[0]]["min"][2]
		n.visible = not plan or it[1][2] + foot < CUT and not (foot > 1.5 and foot + size[2] > HUNG)
		if not framed:
			box = box.expand(n.position)
		placed.append(n)
		if it[0] in level.get("running", []):  # its loop plays, each from its own point in it
			var a: Dictionary = named[it[0]]["anims"].filter(func(x): return x["loop"])[0]
			var player := n.find_child("AnimationPlayer", true, false) as AnimationPlayer
			player.play(a["name"])
			player.seek(fposmod(n.position.x * 0.37 + n.position.z * 0.61, 1.0) * a["seconds"], true)
	machines = {}
	items = []
	for m in level.get("machines", []):
		machines[m["id"]] = placed[m["piece"]]
	for m in level.get("machines", []):
		machines[m["id"]].wire(m.get("needs", []).map(func(id): return machines[id]))
		machines[m["id"]].refused.connect(_refused)
		machines[m["id"]].picked.connect(_picked)
		machines[m["id"]].used.connect(_ticked.bind(m["id"]))
	for id in level.get("open", []):  # used once as it's laid out, ending where its use does
		machines[id].use(items, "")
		for i in 3:
			machines[id].settle()
	for n in placed:
		if n.has_signal("saved"):  # a pickup
			if not n.refused.is_connected(_refused):
				n.refused.connect(_refused)
				n.picked.connect(_picked)
			n.saved.connect(_saved.bind(n))
	_glint(placed)
	var shadowed: Array = []
	for l in level.get("lights", []):
		var o := OmniLight3D.new()
		o.position = _gd(l["at"])
		o.light_color = Color(l["color"][0], l["color"][1], l["color"][2])
		o.light_energy = l["energy"]
		o.omni_range = l["range"]
		# a level's walls don't stop a light otherwise; not on Compatibility (the web player), whose
		# shadowed omni lights wash a room out white (Hospital, Godot 4.7; halving them matches Forward+ in
		# Interiors, not in Hospital), so there _mask_lights keeps them in their rooms instead;
		# Compatibility is the renderer with no RenderingDevice (get_current_rendering_method is 4.4+)
		o.shadow_enabled = l.get("shadow", false) and RenderingServer.get_rendering_device() != null
		if l.get("shadow", false):
			shadowed.append(o)
		o.set_meta("energy", o.light_energy)
		o.set_meta("flicker", l.get("flicker", false))
		shown.add_child(o)
		if l.has("needs"):  # on while its machine is live
			var m: Node = machines[l["needs"]]
			o.visible = m.live
			m.live_changed.connect(o.set_visible)
	if RenderingServer.get_rendering_device() == null:
		_mask_lights(shadowed)
	if level.has("sun"):  # a key light of its own (a star's, out in space): [pitch, yaw] in degrees, colour, energy
		sun.visible = true
		sun.rotation_degrees = Vector3(level["sun"]["at"][0], level["sun"]["at"][1], 0)
		sun.light_color = Color(level["sun"]["color"][0], level["sun"]["color"][1], level["sun"]["color"][2])
		sun.light_energy = level["sun"]["energy"]
	if plan:
		env.ambient_light_energy = 0.5
		env.fog_density = minf(0.01, level.get("fog", 0.01))  # a level clear of it (space) stays so
	else:  # an outdoor level may set its own, its far side in view
		env.ambient_light_energy = level.get("ambient", env.ambient_light_energy)
		env.fog_density = level.get("fog", env.fog_density)
	if level.has("sky"):
		_sky(plan)
	env.glow_enabled = level.has("glow") and not plan
	if env.glow_enabled:
		env.glow_intensity = level["glow"]
		env.glow_hdr_threshold = 0.3  # a saturated neon tube is dim by luminance
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
		for i in 7:  # the wider levels, a halo round a sign rather than a rim
			env.set_glow_level(i, 1.0 if i in [2, 3, 4] else 0.0)
	target = box.get_center()
	dist = box.size.length() * 0.75
	pitch = -1.0
	yaw = 0.3
	icon.hide()
	title.text = "The demo level"
	info.text = "%d pieces, %d lights. Walk (W) to go in" % [level["pieces"].size(), level.get("lights", []).size()]


## Each of the first 18 `lights` lighting only the meshes a ray from it reaches: its own render layer
## (3 to 20) on them and its cull mask that layer. Any more stay unmasked.
func _mask_lights(lights: Array) -> void:
	if lights.is_empty():
		return
	await get_tree().physics_frame  # the pieces' bodies into the space
	await get_tree().physics_frame
	var space := shown.get_world_3d().direct_space_state
	var meshes := shown.find_children("*", "MeshInstance3D", true, false)
	for k in mini(lights.size(), 18):
		if not is_instance_valid(lights[k]):  # another level shown meanwhile
			return
		var o: OmniLight3D = lights[k]
		var bit := 1 << (k + 2)
		for mi in meshes:
			if is_instance_valid(mi) and _reaches(space, o, mi):
				mi.layers |= bit
		o.light_cull_mask = bit


## Whether a ray from `o` reaches `mi` (its box's centre or a point near a corner) within its range,
## past nothing but `mi`'s own piece.
func _reaches(space: PhysicsDirectSpaceState3D, o: OmniLight3D, mi: MeshInstance3D) -> bool:
	var box := mi.global_transform * mi.get_aabb()
	var at := o.global_position
	if at.clamp(box.position, box.end).distance_to(at) > o.omni_range:
		return false
	if box.grow(0.05).has_point(at):
		return true
	var piece := _piece(mi)
	var c := box.get_center()
	for i in 9:
		var to := c if i == 0 else c.lerp(box.get_endpoint(i - 1), 0.85)
		var q := PhysicsRayQueryParameters3D.create(at, to)
		if walker:
			q.exclude = [walker.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit["position"].distance_to(to) < 0.05 or _piece(hit["collider"]) == piece:
			return true
	return false


## The level piece `n` is in: the node under `shown` it is, or is in.
func _piece(n: Node) -> Node:
	while n and n.get_parent() != shown:
		n = n.get_parent()
	return n


## Into the level on foot at the layout's `start` ([x, y, z, turn]), or back out to the view.
func walk(on: bool) -> void:
	if on == (walker != null) or level.is_empty():
		return
	if on:
		show_level(false)
		_on_foot(_gd(level["start"]), deg_to_rad(level["start"][3]) + PI)
		walk_keys = WALK_KEYS if not machines.is_empty() else WALK_KEYS.replace(", E to use or take", "")
		if not glints.is_empty():
			walk_keys = walk_keys.replace(", Esc to leave", ", T for the sparkles, Esc to leave")
		hud.show()
		hud.get_node("Keys").text = walk_keys
		hud.get_node("Keys").visible = not still
		carried_label.text = ""
		done = []
		done.resize(level.get("puzzle", {}).get("uses", []).size())
		done.fill(false)
		if level.has("puzzle"):
			_say(level["puzzle"].get("goal", ""), 8.0)
	else:
		_off_foot()
		show_level()


func _on_foot(at: Vector3, turn: float) -> void:
	walker = CharacterBody3D.new()
	var body := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.2
	capsule.height = 1.75
	body.shape = capsule
	body.position.y = capsule.height / 2
	walker.add_child(body)
	walker.floor_snap_length = STEP
	walker.position = at
	eye = at.y + EYE
	yaw = turn
	pitch = 0.0
	world.add_child(walker)
	torch = SpotLight3D.new()
	torch.spot_range = 14.0
	torch.spot_angle = 24.0
	torch.light_energy = 2.0
	# held at the eye, its shadows fall out of sight; on Compatibility (the web player) they drew
	# bands across what it lit that moved with the view (Hospital), so it casts none there
	torch.shadow_enabled = RenderingServer.get_rendering_device() != null
	torch.visible = false
	cam.add_child(torch)
	if not still:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.hide()
	help.hide()


func _off_foot() -> void:
	ship = null
	hud.hide()
	walker.queue_free()
	walker = null
	torch.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.visible = not still


## The level's puzzle solved, as its "uses" say ([machine id, part] each, an item's id to pick it
## up), everything moved to where it ends: for a capture. `live` leaves the last use playing, to
## film what it sets off.
func solve(live := false) -> void:
	var uses: Array = level["puzzle"]["uses"]
	for k in uses.size():
		var use: Array = uses[k] if uses[k] is Array else [uses[k], ""]
		machines[use[0]].use(items, use[1])
		if live and k == uses.size() - 1:
			return
		for i in 3:  # a slot's item, a lever's clip, the door they open
			for m in machines.values():
				m.settle()


func _refused(why: String) -> void:
	match why:
		"power":
			_say("No power")
		"locked":
			_say("Locked")
		"code":
			_say("Wrong code")
		_:
			_say("It needs the %s" % _title(why).to_lower())


## A use of the puzzle's ticked off when it did its job (`made`: a key taken, not a panel's first
## switch) and is one of the step under way's, and the next step said as the instructions word it,
## under what the use itself says.
func _ticked(part: String, id: String) -> void:
	if done.is_empty() or machines[id].get("made") == false:  # a pickup (pickup.gd) has no `made`: its use is its taking
		return
	var uses: Array = level["puzzle"]["uses"]
	var at := _step_at()
	var of := _step_of()
	var whole: bool = machines[id].get("kind") in ["keypad", "panel"]  # set right at last: each of its keys' uses made
	var k := -1
	for u in uses.size():
		if done[u] or of[u] != at:
			continue
		if whole and (uses[u] is Array and uses[u][0] == id or uses[u] is String and uses[u] == id):
			done[u] = true
			k = u
		elif uses[u] is Array and uses[u] == [id, part]:
			k = u
			break
		elif k < 0 and uses[u] is String and uses[u] == id:
			k = u
	if k < 0:
		return
	done[k] = true
	var said := note.text + "\n" if said_on == Engine.get_process_frames() else ""  # by the use itself
	if not done.has(false):
		_say(said + "All done", 4.0)
	elif _step_at() != at:
		_say(said + "Next: " + _steps()[_step_at()][0], 4.0)


## Whether machine `id` waits for an earlier step: the puzzle uses it only in steps after the one
## under way, so a step can't be made before the one before it.
func _waits(id: String) -> bool:
	if done.is_empty():
		return false
	var uses: Array = level["puzzle"]["uses"]
	var of := _step_of()
	var at := _step_at()
	var later := false
	for u in uses.size():
		if (uses[u][0] if uses[u] is Array else uses[u]) == id:
			if of[u] <= at:
				return false
			later = true
	return later


## Each of the puzzle's uses' step, by its place in `_steps`.
func _step_of() -> Array:
	var out: Array = []
	var k := 0
	for step in _steps():
		for n in step[1]:
			out.append(k)
		k += 1
	return out


## The puzzle's steps in order, each [what to do, how many of its uses]: its `steps` (a line a use, a
## run of the same line one step), or else each run of uses on one machine, worded by `_step`.
func _steps() -> Array:
	var puzzle: Dictionary = level.get("puzzle", {})
	var lines: Array = puzzle.get("steps", [])
	var uses: Array = puzzle.get("uses", [])
	var out: Array = []
	var last := ""
	for k in uses.size():
		var id: String = uses[k][0] if uses[k] is Array else uses[k]
		var line: String = lines[k] if lines else id
		if line == last:
			out[-1][1] += 1
		else:
			out.append([line if lines else _step(id), 1])
		last = line
	return out


func _step(id: String) -> String:
	var m: Node = machines.get(id)
	if not m:
		return id.capitalize()
	var title: String = m.get_meta("prop")["title"].to_lower()
	match m.kind:
		"item":
			return "Find the %s" % _title(m.item).to_lower()
		"keypad":
			return "Enter the code at the %s" % title
		"panel":
			return "Set the %s" % title
		"slot":
			return "Fit the %s in the %s" % [_title(m.takes).to_lower(), title]
	return "Use the %s%s" % [title, ", with the %s" % _title(m.takes).to_lower() if m.takes else ""]


## The step the walker is on: the first with a use not made.
func _step_at() -> int:
	var at := done.find(false)
	return _steps().size() if at < 0 else _step_of()[at]


## The level's instructions as the guide's BBCode: its puzzle's goal, then its steps numbered; with
## `progress`, those made so far struck through and the next one lit, in no words.
func _instructions(progress := false) -> String:
	if not level.has("puzzle"):
		return ""
	var at := _step_at() if progress else -1
	var steps := _steps()
	var lines: Array = []
	for k in steps.size():
		var line := "%d. %s" % [k + 1, _plain(steps[k][0])]
		lines.append("[s][color=#8c8c8c]%s[/color][/s]" % line if k < at else "[b][color=#ffd25a]%s[/color][/b]" % line if k == at else line)
	return (_plain(level["puzzle"].get("goal", "")) + "\n\n" + "\n".join(lines)).strip_edges()


## Text shown as it is in the guide's BBCode.
func _plain(text: String) -> String:
	return text.replace("[", "[lb]")


func _picked(item: String) -> void:
	_say("Picked up the %s" % _title(item).to_lower())
	carried_label.text = _carried()


func _saved(at: Node) -> void:
	_say("The game is saved" + (" (%d %s left)" % [items.count(at.takes), _title(at.takes).to_lower()] if at.takes else ""))
	carried_label.text = _carried()


## What is carried, a line each, with how many where more than one.
func _carried() -> String:
	var lines: Array = []
	for it in items:
		var line: String = _title(it) + ("  x%d" % items.count(it) if items.count(it) > 1 else "")
		if line not in lines:
			lines.append(line)
	return "\n".join(lines)


func _title(item: String) -> String:
	for p in props:
		if p.get("use", {}).get("kind", "") == "item" and p["use"].get("item", "") == item:  # not a machine giving it
			return p["title"]
		if p.get("pickup", {}).get("item", "") == item:
			return p["pickup"].get("title", p["title"])
	return item.capitalize()


func _say(text: String, seconds := 2.5) -> void:
	note.text = text
	note_left = seconds
	said_on = Engine.get_process_frames()


## The guide shown or put away, the mouse let go on foot to read it and click its buttons. It sits
## between the view's title and its bar (on foot, under the keys), its text scrolling past that.
func show_help(on: bool) -> void:
	if still:
		return
	if on:
		help_text.text = _guide()
		help_text.size.x = GUIDE_WIDTH
		guide_area.offset_top = 56.0 if walker else maxf(88.0, info.get_global_rect().end.y + 12.0)  # under the title and its lines
		guide_area.offset_bottom = -16.0 if walker else -64.0
		var room := get_viewport().get_visible_rect().size.y - guide_area.offset_top + guide_area.offset_bottom - GUIDE_FRAME
		help_scroll.custom_minimum_size.y = minf(help_text.get_content_height(), room)
		help_scroll.scroll_vertical = 0
		out_button.visible = walker != null
		sparkle_button.visible = walker != null and not glints.is_empty()
	help.visible = on
	if walker:  # `captured` is left to _process: a browser locks the mouse frames after it is asked, and
		# marked held now, the frames between read as the mouse let go and opened the guide again (H)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


## Off foot, from the guide's Out or Esc: out of the level.
func _out() -> void:
	show_help(false)
	walk(false)


## On foot the level's instructions, made ones marked, and the keys; in the view a level's
## instructions and the view's keys.
func _guide() -> String:
	var keys: String = hud.get_node("Keys").text
	if walker:
		return (_instructions(true) + "\n\n" + _plain(keys + ".")).strip_edges()
	var lines := ["< and > or the arrow keys for the props, A for all of them"]
	if props.any(func(p): return not p["anims"].is_empty()):
		lines.append("1 to 3 for a prop's animations")
	if inspect:
		lines.append("I to hold it up")
	if not level.is_empty():
		lines.append("L for the level, W to walk it")
	lines.append("Drag to turn, wheel to zoom, H for this again")
	var told := _instructions()
	return (told + "\n\n" if told else "") + _plain("\n".join(lines))


## Uses the machine the dot is on; or opens (or shuts) the thing that moves the dot is on, or else
## the one in front whose moving parts are nearest: a door plays its animation to the half, where it
## stands open, and on from there to shut; a loop starts or stops.
func use() -> void:
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 2.2)
	ray.exclude = [walker.get_rid()]
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	var node: Node = hit.get("collider")
	while node and not node.has_meta("prop"):
		node = node.get_parent()
	var near := _reached() if node and node.has_method("use") else null
	if near and _closer(near, node, hit["position"]):  # a lantern on a building's wall, an altar on its floor
		node = near
	if node and node.has_method("use"):
		var id = machines.find_key(node)
		if id != null and _waits(id):
			_say("First: " + _steps()[_step_at()][0])
			return
		if node.kind in ["keypad", "panel"] and node._key(String(hit["collider"].get_parent().name)).is_empty():
			ray.exclude += [hit["collider"].get_rid()]  # a key on a console's face, inside its body's box: reached through it
			var inner := world.get_world_3d().direct_space_state.intersect_ray(ray)
			if inner and node.is_ancestor_of(inner["collider"]):
				hit = inner
		if node.use(items, String(hit["collider"].get_parent().name)) and inspect and node.has_signal("saved") \
				and node.kind == "item":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			inspect.open(node)
		carried_label.text = _carried()
		if node.live and node.get_meta("prop").get("game", {}).has("fly"):
			_board(node)
		return
	var best: Node3D = node as Node3D if node and not node.get_meta("prop")["anims"].is_empty() else _reached()
	if not best:
		return
	var a: Dictionary = best.get_meta("prop")["anims"][0]
	var player := best.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if a["loop"]:
		if player.is_playing():
			player.stop()
		else:
			player.play(a["name"])
	elif player.is_playing():
		return
	elif best.get_meta("open", false):
		player.play(a["name"])
		best.set_meta("open", false)
	else:
		player.play(a["name"])
		player.seek(0.0, true)
		best.set_meta("stop", a["seconds"] / 2.0)
		best.set_meta("open", true)


## The moving thing that isn't a machine nearest the walker's feet within 2 m, ahead of it or under
## it: what E opens or stops where the dot is on none.
func _reached() -> Node3D:
	var fwd := -cam.global_basis.z
	fwd = Vector3(fwd.x, 0, fwd.z).normalized()
	var best: Node3D = null
	var near := 2.0
	for n in shown.get_children():
		if not n.has_meta("prop") or n.get_meta("prop")["anims"].is_empty() or n.has_method("use"):
			continue
		for at in _moving(n):
			var to: Vector3 = at - walker.global_position
			to.y = 0
			if to.length() < near and (to.length() < 0.6 or to.normalized().dot(fwd) > 0.4):
				best = n
				near = to.length()
	return best


## Whether `a`'s moving parts are nearer the dot's `at` than machine `m`'s: the dot on a building's
## wall or floor by a lantern or an altar is on them, not on the doors across the room.
func _closer(a: Node3D, m: Node3D, at: Vector3) -> bool:
	if m.get_meta("prop")["anims"].is_empty():
		return false
	var d := func(n: Node3D) -> float:
		return _moving(n).map(func(p: Vector3) -> float: return p.distance_to(at)).min()
	return d.call(a) < d.call(m)


## A glint on each of the level's pieces E does something to: a machine (not a gauge, nor one that
## comes on with its power; over what its clip moves), a pickup (its own), a piece whose animation
## opens it (over its moving parts).
func _glint(placed: Array) -> void:
	glints = []
	for n: Node3D in placed:
		if n.has_signal("saved"):
			glints.append(n)
			n.glint = sparkles
			continue
		var parts: Array[NodePath] = []
		if n.has_method("use"):
			if n.kind == "gauge" or n.kind == "powered" and not n.get("_needs").is_empty():
				continue
			if n.clip:  # over what its use moves: a container's doors, not its middle
				for part in _moved(n, n.clip):
					parts.append(n.get_path_to(part))
			if parts.is_empty():  # else over what it lights: a lantern's panes, not its post's middle
				for name in n.lit:
					if n._parts.has(name):
						parts.append(n.get_path_to(n._parts[name]))
		elif n.get_meta("prop")["anims"].any(func(a): return not a["loop"]):
			for part in _moved(n):
				parts.append(n.get_path_to(part))
		else:
			continue
		var glint: Node3D = SPARKLE.new()
		glint.name = "Sparkle"
		glint.parts = parts
		glint.shown = sparkles
		n.add_child(glint)
		glints.append(glint)


## The level's glints on or off (T on foot).
func set_sparkles(on: bool) -> void:
	sparkles = on
	sparkle_button.set_pressed_no_signal(on)
	for g in glints:
		if not is_instance_valid(g):
			continue
		if g.has_signal("saved"):
			if not g.live:
				g.glint = on
		else:
			g.shown = on
	_say("Sparkles " + ("on" if on else "off"), 2.0)


## Where a prop's first animation moves its parts: their pivots, or its own place if none is found. A
## barn's doors are metres from its middle.
func _moving(n: Node3D) -> Array:
	var out := _moved(n).map(func(part): return part.global_position)
	return out if out else [n.global_position]


## The parts a prop's animation `clip` moves, else its first's.
func _moved(n: Node3D, clip := "") -> Array:
	var player := n.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var anim := player.get_animation(clip if clip else n.get_meta("prop")["anims"][0]["name"]) if player and (not clip or player.has_animation(clip)) else null
	var out := []
	for t in anim.get_track_count() if anim else 0:
		var part := player.get_node(player.root_node).get_node_or_null(NodePath(anim.track_get_path(t).get_concatenated_names())) as Node3D
		if part:
			out.append(part)
	return out


## Into the ship's seat: the walker becomes its sphere, turned with it and weightless, the ship's
## own colliders no bar to it.
func _board(node: Node3D) -> void:
	ship = node
	fly = node.get_meta("prop")["game"]["fly"]
	var body := walker.get_child(0) as CollisionShape3D
	var ball := SphereShape3D.new()
	ball.radius = fly.get("radius", 1.5)
	body.shape = ball
	body.position = _gd(fly.get("centre", [0.0, 0.0, 1.5]))
	walker.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	for c in ship.find_children("*", "CollisionObject3D", true, false):
		walker.add_collision_exception_with(c)
	walker.global_transform = ship.global_transform
	yaw = ship.global_rotation.y - PI / 2  # its nose (+X) on the camera's forward
	pitch = 0.0
	roll = 0.0
	flight = Vector3.ZERO
	torch.visible = false
	hud.get_node("Keys").text = FLY_KEYS
	_say((note.text + "\n" if said_on == Engine.get_process_frames() else "") + FLY_KEYS, 6.0)


## A frame of flight: thrust eased in, a bank as it strafes, kept within a third of "far" of the start.
func _fly(delta: float) -> void:
	var steer := Basis.from_euler(Vector3(pitch, yaw, 0))
	var push := Vector3(_key(KEY_D, KEY_RIGHT) - _key(KEY_A, KEY_LEFT), _key(KEY_SPACE, KEY_SPACE) - _key(KEY_CTRL, KEY_C),
			_key(KEY_S, KEY_DOWN) - _key(KEY_W, KEY_UP))
	var top: float = fly.get("boost", 30.0) if Input.is_physical_key_pressed(KEY_SHIFT) else fly.get("speed", 14.0)
	flight = flight.lerp(steer * push.limit_length(1.0) * top, minf(1.0, delta * 1.5))
	roll = lerpf(roll, -push.x * 0.5, minf(1.0, delta * 3.0))
	walker.basis = Basis.from_euler(Vector3(pitch, yaw, roll)) * Basis(Vector3.UP, PI / 2)
	walker.velocity = flight
	walker.move_and_slide()
	flight = walker.velocity
	var home := _gd(level["start"])
	walker.position = home + (walker.position - home).limit_length(level.get("far", 60.0) / 3.0)
	ship.global_transform = walker.global_transform


## What E would do to the pickup the dot is on, if it is on one.
func _prompt() -> String:
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 2.2)
	ray.exclude = [walker.get_rid()]
	var node: Node = world.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")
	while node and not node.has_meta("prop"):
		node = node.get_parent()
	if not node or not node.has_signal("saved") or not node.visible:
		return ""
	match node.kind:
		"save":
			return "E  Save" + (" (an %s)" % _title(node.takes).to_lower() if node.takes else "")
		"storage":
			return "E  Shut it" if node.live else "E  Open it"
	return "E  Take the %s" % (node.title if node.title else node.get_meta("prop")["title"]).to_lower()


## An outdoor level's day, its "sky" ([top, horizon, land] hex): the sky over it, its ground run on in
## the land's colour so its edge never shows, and on foot its "haze" ([from, to] m) closing in to the
## horizon's colour (within its "far"); from high up (the plan), clear.
func _sky(plan: bool) -> void:
	var s: Array = level["sky"]
	var m := ProceduralSkyMaterial.new()
	m.sky_top_color = Color(s[0])
	m.sky_horizon_color = Color(s[1])
	m.ground_horizon_color = Color(s[1])
	# hazed, the sky below the horizon is the haze's colour: in the land's, it stood as a strip over the hazed ground's edge
	m.ground_bottom_color = Color(s[2] if plan or not level.has("haze") else s[1])
	m.sun_angle_max = 0.0  # no sun's disc
	env.sky = Sky.new()
	env.sky.sky_material = m
	env.background_mode = Environment.BG_SKY
	env.fog_light_color = Color(s[1])
	env.fog_sky_affect = 0.0
	if plan:
		env.fog_density = 0.0
	elif level.has("haze"):
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_density = 1.0
		env.fog_depth_begin = level["haze"][0]
		env.fog_depth_end = level["haze"][1]
	(ground.mesh as PlaneMesh).size = Vector2(600, 600)
	ground.position.y = level.get("land_at", -0.05)  # under the level's own ground, not fighting it
	(ground.material_override as StandardMaterial3D).albedo_color = Color(s[2])
	ground.visible = true
	daylit = true


func _dark(on: bool) -> void:
	if daylit:  # a level's day (_sky) undone; only then, so a studio's own sky over a prop stays
		daylit = false
		env.background_mode = Environment.BG_COLOR
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_light_color = Color(0.04, 0.04, 0.05)
		env.fog_sky_affect = 1.0
		(ground.mesh as PlaneMesh).size = Vector2(40, 40)
		(ground.material_override as StandardMaterial3D).albedo_color = FLOOR
	sun.visible = not on
	rim.visible = not on
	ground.visible = not on
	wall.visible = not on
	env.ambient_light_energy = 0.12 if on else 0.7
	env.fog_density = 0.07 if on else 0.04
	cam.fov = 62 if on else 40  # wide, in the rooms
	rise = 0.2


func _physics_process(delta: float) -> void:
	if not walker:
		return
	if ship:
		_fly(delta)
		return
	var move := Vector3(_key(KEY_D, KEY_RIGHT) - _key(KEY_A, KEY_LEFT), 0, _key(KEY_S, KEY_DOWN) - _key(KEY_W, KEY_UP))
	if inspect and inspect.showing or help.visible:
		move = Vector3.ZERO
	var speed := 4.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 2.2
	move = Basis(Vector3.UP, yaw) * move.limit_length(1.0) * speed
	walker.velocity = Vector3(move.x, walker.velocity.y - 9.8 * delta, move.z)
	if walker.is_on_floor():
		walker.velocity.y = 0.0
		var step := Vector3(move.x, 0, move.z) * delta
		var hit := walker.move_and_collide(step, true, 0.001, false, 4)
		# up a stair: an edge touched no higher than STEP, too steep to walk up, and the way over it
		# clear from just above it (a wall touched beside it isn't such an edge)
		for i in hit.get_collision_count() if hit else 0:
			var edge := hit.get_position(i).y - walker.global_position.y
			if hit.get_angle(i) > walker.floor_max_angle and edge < STEP:
				var over := (-hit.get_normal(i) * Vector3(1, 0, 1)).normalized() * maxf(step.length(), 0.01)
				if not walker.test_move(walker.global_transform.translated(Vector3(0, edge + 0.02, 0)), over):
					walker.position.y += edge + 0.02
					break
	walker.move_and_slide()
	# a capsule on a floor within the safe margin of a box's corner beside it can't move any way at
	# all, and the slide reports only the floor (a doorway's jamb, about one exit in four)
	if walker.is_on_floor() and move != Vector3.ZERO and walker.get_last_motion().length() < 0.0001:
		walker.position.y += 0.001
	if walker.position.y < -20:
		walker.position = _gd(level["start"])


func _key(a: Key, b: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0


## Frames the view: target point, distance, yaw and pitch in radians.
func look(at: Vector3, distance: float, turn: float, tilt: float) -> void:
	target = at
	dist = distance
	yaw = turn
	pitch = tilt


func play(anim: String) -> void:
	for p in shown.get_children():
		var player := p.find_child("AnimationPlayer") as AnimationPlayer
		if player and player.has_animation(anim):
			if p.get_meta("prop", {}).has("rig"):  # a creature eases into its next clip
				player.play(anim, 0.15)
			else:
				player.stop()
				player.play(anim)


func _place(p: Dictionary, at: Vector3, parent: Node3D = shown) -> Node3D:
	var node: Node3D = load("%s/props/%s.tscn" % [dir, p["name"]]).instantiate()
	node.position = at
	node.set_meta("prop", p)
	parent.add_child(node)
	return node


## A held prop laid on its left side, on what `node` stands on.
func _lay(node: Node3D, p: Dictionary) -> void:
	node.rotation.z = -PI / 2
	node.position.y += p["max"][0]


## Props side by side from `back`, in lines no wider than WRAP: the floor's one behind the other,
## the wall's (`on_wall`) in two, one over the other. Returns the lines' width and depth.
func _row(list: Array, back: float, gap: float, on_wall := false) -> Vector2:
	var total := -gap
	var widest := 0.0
	for p in list:
		total += p["size"][0] + gap
		widest = maxf(widest, p["size"][0])
	var wrap := maxf(WRAP, total / 2.0 + widest + gap) if on_wall else WRAP
	var lines: Array = [[]]
	var width := -gap
	for p in list:
		if width + gap + p["size"][0] > wrap and not lines[-1].is_empty():
			lines.append([])
			width = -gap
		lines[-1].append(p)
		width += p["size"][0] + gap
	var size := Vector2.ZERO
	var z := back
	for k in lines.size():
		var line: Array = lines[k]
		width = -gap
		var depth := 0.0
		for p in line:
			width += p["size"][0] + gap
			depth = maxf(depth, p["size"][1])
		var x := -width * 0.5
		for p in line:
			var at := Vector3(x - p["min"][0], k * 3.0, 0.0) if on_wall else Vector3(x - p["min"][0], 0, z + p["max"][1])
			_place(p, at)
			x += p["size"][0] + gap
		size.x = maxf(size.x, width)
		z += depth + 0.3
	size.y = z - back - 0.3
	return size


## A group's items packed in rows under 0.6 m.
func _cluster(list: Array) -> Node3D:
	var c := Node3D.new()
	shown.add_child(c)
	var x := 0.0
	var z := 0.0
	var depth := 0.0
	var width := 0.0
	for p in list:
		var held: bool = p["place"] == "hand"  # laid down, the muzzle to the right
		var foot := Vector2(p["size"][1], p["size"][2]) if held else Vector2(p["size"][0], p["size"][1])
		if x > 0 and x + foot.x > 0.6:
			x = 0.0
			z += depth + GAP
			depth = 0.0
		if held:
			var n := _place(p, Vector3(x + p["max"][1], 0, z + p["max"][2]), c)
			n.rotation.y = PI / 2
			_lay(n, p)
		else:
			_place(p, Vector3(x - p["min"][0], 0, z + p["max"][1]), c)
		x += foot.x + GAP
		width = maxf(width, x - GAP)
		depth = maxf(depth, foot.y)
	c.set_meta("size", Vector2(width, z + depth))
	return c


func _clear() -> void:
	deep = 0.0
	ground.position.y = -0.003
	wall.transform = Transform3D(Basis.IDENTITY, Vector3(0, 3, -0.002))
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_color = Color(1.0, 0.9, 0.75)  # as a level's own sun left it
	sun.light_energy = 1.0
	for n in shown.get_children():
		shown.remove_child(n)
		n.queue_free()


func _gd(a: Array) -> Vector3:
	return Vector3(a[0], a[2], -a[1])


func _size(s: Array) -> String:
	return "%.2f x %.2f x %.2f" % [s[0], s[2], s[1]]


func _process(delta: float) -> void:
	for n in shown.get_children():
		if n.has_meta("stop"):
			var player := n.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if player.current_animation_position >= n.get_meta("stop"):
				player.pause()
				n.remove_meta("stop")
		elif n is OmniLight3D and n.get_meta("flicker", false) and not still:
			n.light_energy = n.get_meta("energy") * (0.15 if randf() < 0.06 else 1.0)
	if walker:
		pitch = clampf(pitch, -1.4, 1.4)
		var want := walker.position.y + EYE
		if still or absf(want - eye) > STEP + 0.05 or walker.velocity.y < -2.0:  # a fall, a jump, a capture's dolly
			eye = want
		else:
			eye = lerpf(eye, want, 1.0 - exp(-14.0 * delta))
		cam.position = Vector3(walker.position.x, eye, walker.position.z)
		cam.rotation = Vector3(pitch, yaw, 0)
		cam.near = 0.05
		cam.far = level.get("far", 60.0)
		if ship:  # the chase camera, behind and above it
			var centre := walker.global_transform * (walker.get_child(0) as Node3D).position
			cam.position = centre + Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(0, fly.get("above", 3.0), fly.get("behind", 10.0))
			cam.rotation = Vector3(pitch - 0.12, yaw, 0)
			cam.near = 0.1
		if OS.has_feature("web") and not still:  # the browser lets the mouse go on Esc: the guide, with Back and Out
			var held := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			if held and not captured:
				held_at = Time.get_ticks_msec()
			if captured and not held and not help.visible and not (inspect and inspect.showing) \
					and Time.get_ticks_msec() - put_away_at > 500:
				show_help(true)
			captured = held
		note_left -= delta
		note.visible = note_left > 0 and not help.visible  # the guide says it
		prompt.text = _prompt() if inspect and not inspect.showing else ""
		return
	idle += delta
	if not still and idle > 3.0:
		yaw += delta * 0.25
	pitch = clampf(pitch, -1.45, rise)
	var b := Basis.from_euler(Vector3(pitch, yaw, 0))
	cam.position = target + b * Vector3(0, 0, dist)
	cam.look_at(target)
	cam.near = dist * 0.02
	cam.far = maxf(dist * 20 + 20, deep * 1.05)


func _unhandled_input(event: InputEvent) -> void:
	if help.visible:  # H or a click off it puts it away, Esc on foot goes out; nothing else goes through
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and walker:
			_out()
		elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_H, KEY_ESCAPE] \
				or event is InputEventMouseButton and event.pressed:
			show_help(false)
		return
	if walker:
		if event is InputEventMouseMotion:
			# Only a held mouse looks: a loose cursor crossing the page (the lock not granted yet, or let
			# go) turned the view. A browser's lock also reports a jump on locking and the odd one after;
			# a browser sends one motion a frame, so what a hand can do in one grows with the frame's time
			# (12000 px/s: a 180-degree flick in 65 ms).
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or Time.get_ticks_msec() - held_at < 100 \
					or event.relative.length() > maxf(400.0, 12000.0 * get_process_delta_time()):
				return
			yaw -= event.relative.x * 0.004
			pitch -= event.relative.y * 0.004
		elif event is InputEventMouseButton:
			if event.pressed:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # again, after the browser let it go
		elif event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_ESCAPE:
					_out()
				KEY_E:
					if not ship:
						use()
				KEY_F:
					torch.visible = not torch.visible
				KEY_T:
					set_sparkles(not sparkles)
				KEY_H:
					show_help(true)
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x * 0.008
		pitch -= event.relative.y * 0.008
		idle = 0.0
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist *= 0.9
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist *= 1.1
		idle = 0.0
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT:
				show_prop(index - 1)
			KEY_RIGHT:
				show_prop(index + 1)
			KEY_A:
				toggle_all()
			KEY_L:
				if not level.is_empty():
					show_level()
			KEY_W:
				walk(true)
			KEY_I:
				inspect_shown()
			KEY_H:
				show_help(true)
			KEY_1, KEY_2, KEY_3:
				var anims: Array = props[index]["anims"]
				var k: int = event.keycode - KEY_1
				if not all_view and k < anims.size():
					play(anims[k]["name"])
