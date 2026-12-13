extends "res://addons/psx_character_creator/demo/gallery.gd"
## The pack's gallery, opening on the creator: a character (character.gd) on the turntable between
## two panels, on its left its body and skin and, slot by slot, what it wears; on its right the
## colours (a slot's name picks the slot the swatches colour), the ready-made characters' looks, a
## random one, a save and a load (user://psx_character.json); its animations below. Both fit the
## itch embed's 960x540. In the
## gallery a piece is shown worn on its body, in its own colour, and a set (the store's captures)
## puts each piece on the body placed where it stands.

const Character := preload("res://addons/psx_character_creator/character.gd")
const SAVE := "user://psx_character.json"
const FRAMES := {"hair": [1.7, 0.85], "beard": [1.7, 0.85], "hat": [1.74, 0.85], "glasses": [1.7, 0.85], "mask": [1.66, 0.85],
		"top": [1.22, 1.7], "jacket": [1.15, 2.1], "gloves": [0.9, 1.2], "bottom": [0.6, 2.2], "shoes": [0.12, 0.85],
		"bag": [1.2, 2.0]}  # a slot's view: height, distance
const ODDS := {"hair": 0.9, "beard": 0.35, "hat": 0.3, "glasses": 0.25, "mask": 0.08, "top": 1.0, "jacket": 0.5, "gloves": 0.15,
		"bottom": 1.0, "shoes": 1.0, "bag": 0.15}

var character: Node3D
var creating := false
var named := {}  # props by name
var panel := CanvasLayer.new()
var rows := {}  # slot -> its row; its "label"
var swatches := HFlowContainer.new()
var chosen := "top"  # the slot the swatches colour
var picked := Label.new()
var rng := RandomNumberGenerator.new()
var moves: Array = []  # the bodies' animations, as the buttons under the character
var followers: Array = []  # a set's pieces placed apart: [its skeleton, the nearest body's], posed as that body


func _ready() -> void:
	super._ready()
	for p in props:
		named[p["name"]] = p
	_panel()
	_button(bar, "Creator", show_creator)
	if start and not still:
		show_creator()


## The creator, on the look saved last, or the first ready-made character's.
func show_creator() -> void:
	_clear()
	_dark(false)
	creating = true
	ui.hide()
	panel.show()
	character = Character.new()
	character.changed.connect(func() -> void: _convert(character))
	shown.add_child(character)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE)) if FileAccess.file_exists(SAVE) else null
	if saved is Dictionary and not Character.wear_of(saved.get("body", "")).is_empty():
		character.dress(saved)
	else:
		character.dress(_first_look())
	wall.visible = true
	look(Vector3(0, 0.95, 0), 3.1, 0.35, -0.1)
	_refresh()


func _first_look() -> Dictionary:
	var looks := Character.names(func(w): return w.has("pieces"))
	if not looks.is_empty():
		return Character.wear_of(looks[0])
	return {"body": Character.names(func(w): return w.has("skin"))[0], "pieces": []}


func _clear() -> void:
	super._clear()
	followers.clear()
	if creating:
		creating = false
		panel.hide()
		ui.visible = not still


func _panel() -> void:
	add_child(panel)
	panel.hide()
	var col := _side(Control.PRESET_TOP_LEFT)
	var head := Label.new()
	head.text = "Character Creator"
	head.add_theme_font_size_override("font_size", 18)
	col.add_child(head)
	var bodies := HBoxContainer.new()
	col.add_child(bodies)
	_label(bodies, "Body")
	for kind in _kinds():
		_button(bodies, kind.capitalize(), func() -> void: _body(kind, _skin()))
	var skins := HBoxContainer.new()
	col.add_child(skins)
	_label(skins, "Skin")
	var tones := []  # the skin tones the pack's bodies come in (a sampler's, a few)
	for n in Character.names(func(w): return w.has("skin")):
		if Character.wear_of(n)["skin"] not in tones:
			tones.append(Character.wear_of(n)["skin"])
	tones.sort()
	for n in tones:
		var b := _button(skins, str(int(n)), func() -> void: _body(Character.kind_of(character.body_name), n))
		b.custom_minimum_size.x = 34
	col.add_child(HSeparator.new())
	for slot in Character.SLOTS:
		var row := HBoxContainer.new()
		col.add_child(row)
		var pick := _button(row, slot.capitalize(), func() -> void: _choose(slot))
		pick.custom_minimum_size.x = 76
		pick.flat = true
		var back := _button(row, "<", func() -> void: _step(slot, -1))
		var label := Label.new()
		label.custom_minimum_size.x = 150
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.clip_text = true
		row.add_child(label)
		var on := _button(row, ">", func() -> void: _step(slot, 1))
		for b in [back, on]:
			b.custom_minimum_size.x = 28
		rows[slot] = {"row": row, "label": label, "name": pick}
	col = _side(Control.PRESET_TOP_RIGHT)
	picked.add_theme_font_size_override("font_size", 12)
	picked.modulate = Color(0.85, 0.82, 0.75)
	col.add_child(picked)
	swatches.custom_minimum_size.x = 290
	col.add_child(swatches)
	col.add_child(HSeparator.new())
	var looks := HFlowContainer.new()
	looks.custom_minimum_size.x = 290
	col.add_child(looks)
	for n in Character.names(func(w): return w.has("pieces")):
		_button(looks, n.capitalize(), func() -> void: _dress(Character.wear_of(n)))
	var acts := HBoxContainer.new()
	col.add_child(acts)
	_button(acts, "Random", randomize_look)
	_button(acts, "Save", save_look)
	_button(acts, "Load", load_look)
	_button(acts, "Gallery", func() -> void: show_prop(index))
	_button(acts, "Help", show_help.bind(true))
	var anims := HBoxContainer.new()
	anims.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	anims.grow_horizontal = Control.GROW_DIRECTION_BOTH
	anims.grow_vertical = Control.GROW_DIRECTION_BEGIN
	anims.position.y -= 16
	panel.add_child(anims)
	var body: Dictionary = named[Character.names(func(w): return w.has("skin"))[0]]
	for a in body["anims"]:
		moves.append(a["name"])
		_button(anims, a["name"], func() -> void: character.play(a["name"]))


## A panel in the window's `corner`, 12 px in, its column to fill.
func _side(corner: Control.LayoutPreset) -> VBoxContainer:
	var box := PanelContainer.new()
	box.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_MINSIZE, 12)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN if corner == Control.PRESET_TOP_RIGHT else Control.GROW_DIRECTION_END
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.03, 0.04, 0.72)
	bg.set_content_margin_all(10)
	box.add_theme_stylebox_override("panel", bg)
	box.theme = Theme.new()
	box.theme.default_font_size = 14
	panel.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	box.add_child(col)
	return col


func _label(box: Container, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 76
	box.add_child(l)


func _kinds() -> Array:
	var out := []
	for n in Character.names(func(w): return w.has("skin")):
		if Character.kind_of(n) not in out:
			out.append(Character.kind_of(n))
	return out


func _skin() -> int:
	return Character.wear_of(character.body_name)["skin"]


## The body of `kind` in skin tone `skin` (or the first of that kind the pack has).
func _body(kind: String, skin: int) -> void:
	var of_kind := Character.names(func(w): return w.has("skin") and w["body"] == kind)
	var same := of_kind.filter(func(n): return Character.wear_of(n)["skin"] == skin)
	character.set_body(same[0] if not same.is_empty() else of_kind[0])
	_refresh()


func _options(slot: String) -> Array:
	var kind := Character.kind_of(character.body_name)
	return Character.names(func(w): return w.get("slot", "") == slot and w["body"] == kind)


## The next (or the previous) piece for `slot`, through none.
func _step(slot: String, by: int) -> void:
	idle = 0.0
	var options: Array = [""] + _options(slot)
	var now: String = character.worn[slot]["name"] if character.worn.has(slot) else ""
	var next: String = options[posmod(options.find(now) + by, options.size())]
	if next.is_empty():
		character.take_off(slot)
	else:
		var tint: Variant = character.worn[slot]["tint"] if character.worn.has(slot) else null
		character.put_on(next, tint)
	_choose(slot)


func _choose(slot: String) -> void:
	chosen = slot
	_refresh()


func _dress(look_: Dictionary) -> void:
	idle = 0.0
	character.dress(look_)
	_refresh()


## A random body, skin and look: each slot filled as often as `ODDS` has it, in one of its swatches.
func randomize_look() -> void:
	var bodies := Character.names(func(w): return w.has("skin"))
	var b: String = bodies[rng.randi_range(0, bodies.size() - 1)]
	var pieces := []
	var kind := Character.kind_of(b)
	for slot in Character.SLOTS:
		var options := Character.names(func(w): return w.get("slot", "") == slot and w["body"] == kind)
		if options.is_empty() or rng.randf() > ODDS[slot]:
			continue
		var p: String = options[rng.randi_range(0, options.size() - 1)]
		var tints: Array = Character.wear_of(p)["tints"]
		pieces.append([p, tints[rng.randi_range(0, tints.size() - 1)]])
	_dress({"body": b, "pieces": pieces})


func save_look() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(character.look()))
	f.close()


func load_look() -> void:
	if FileAccess.file_exists(SAVE):
		_dress(JSON.parse_string(FileAccess.get_file_as_string(SAVE)))


func _refresh() -> void:
	for slot in rows:
		var options := _options(slot)
		rows[slot]["row"].visible = not options.is_empty()
		rows[slot]["label"].text = named[character.worn[slot]["name"]]["title"].get_slice(" (", 0) if character.worn.has(slot) else "None"
		rows[slot]["name"].modulate = Color(1, 0.85, 0.45) if slot == chosen else Color.WHITE
	for s in swatches.get_children():
		s.queue_free()
	var worn: bool = character.worn.has(chosen)
	picked.text = ("%s colour" % chosen.capitalize()) if worn else "%s: none worn" % chosen.capitalize()
	if not worn:
		return
	for hex in Character.wear_of(character.worn[chosen]["name"])["tints"]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(26, 22)
		b.focus_mode = Control.FOCUS_NONE
		var st := StyleBoxFlat.new()
		st.bg_color = Color(hex)
		st.set_border_width_all(2 if Color(hex) == character.worn[chosen]["tint"] else 0)
		st.border_color = Color.WHITE
		for k in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(k, st)
		b.pressed.connect(func() -> void:
			character.recolour(chosen, Color(hex))
			_refresh())
		swatches.add_child(b)


## A piece worn on the first body it is made for, in its own colour, framed on where it goes.
func show_prop(i: int) -> void:
	super.show_prop(i)
	var w: Dictionary = props[index].get("wear", {})
	if not w.has("slot"):
		return
	var on := Character.names(func(x): return x.has("skin") and x["body"] == w["body"])
	if on.is_empty():
		return
	var b := _place(named[on[0]], Vector3.ZERO)
	Character.attach(shown.get_child(0), b.find_child("Skeleton3D", true, false), Color(w["tint"]))
	_convert(b)
	var f: Array = FRAMES[w["slot"]]
	var s: float = named[on[0]]["rig"]["max"][2] / 1.838
	look(Vector3(0, f[0] * s, 0), f[1], 0.5, -0.15)
	for a in named[on[0]]["anims"]:
		_anim_button(a["name"], func() -> void: play(a["name"]))


## The set, each piece in it on the body (or the ready-made character) placed where it is; one placed
## apart, in its colour, moves as the body nearest it: put on as that body is dressed, or off it.
func show_set(items: Array) -> void:
	super.show_set(items)
	var nodes := shown.get_children()
	for n in nodes:
		var w: Dictionary = n.get_meta("prop", {}).get("wear", {})
		if not w.has("slot"):
			continue
		var worn := false
		for b in nodes:
			if b != n and not b.get_meta("prop", {}).get("wear", {}).has("slot") and b.position.distance_to(n.position) < 0.01:
				Character.attach(n, b.find_child("Skeleton3D", true, false), Color(w["tint"]))
				_convert(b)
				worn = true
				break
		if not worn:
			Character.paint(n.find_children("*", "MeshInstance3D", true, false)[0], Color(w["tint"]))
			var near: Node3D = null
			for b in nodes:
				if not b.get_meta("prop", {}).get("wear", {}).has("slot") and b.find_child("Skeleton3D", true, false) 						and (near == null or b.position.distance_to(n.position) < near.position.distance_to(n.position)):
					near = b
			if near:
				followers.append([n.find_child("Skeleton3D", true, false), near.find_child("Skeleton3D", true, false)])


func _process(delta: float) -> void:
	super._process(delta)
	if creating:  # the wall behind the character from wherever the camera turns, beyond its fall: no corner, no wall through it
		wall.basis = Basis(Vector3.UP, yaw)
		wall.position = Vector3(0, 3, 0) - wall.basis.z * 2.4
	for f in followers:
		var to: Skeleton3D = f[0]
		var from: Skeleton3D = f[1]
		for i in to.get_bone_count():
			var j := from.find_bone(to.get_bone_name(i))
			if j >= 0:
				to.set_bone_pose_position(i, from.get_bone_pose_position(j))
				to.set_bone_pose_rotation(i, from.get_bone_pose_rotation(j))


## In the creator, the keys work its panel: up and down the slot, left and right what it wears, 1 to 9 the animations.
func _unhandled_input(event: InputEvent) -> void:
	if creating and not help.visible and event is InputEventKey and event.pressed and not event.echo:
		var slots: Array = Character.SLOTS.filter(func(s): return rows[s]["row"].visible)
		var k: int = event.keycode
		if k in [KEY_LEFT, KEY_RIGHT]:
			_step(chosen, 1 if k == KEY_RIGHT else -1)
			return
		if k in [KEY_UP, KEY_DOWN]:
			_choose(slots[posmod(slots.find(chosen) + (1 if k == KEY_DOWN else -1), slots.size())])
			return
		if k >= KEY_1 and k <= KEY_9 and k - KEY_1 < moves.size():
			character.play(moves[k - KEY_1])
			return
	super._unhandled_input(event)


func _help() -> String:
	if not creating:
		return super._help()
	var lines := ["Up and down: the slot, its name lit for the colours on the right. Left and right, or its arrows: what it wears, through none.",
			"On the right, the ready-made characters, Random, Save and Load; Gallery shows each piece on its own.",
			"1 to %d, or the buttons below: the animations. Drag to turn, wheel to zoom." % mini(moves.size(), 9)]
	if psx_screen:
		lines.append("P: PSX Look on or off.")
	return "\n\n".join(lines)
