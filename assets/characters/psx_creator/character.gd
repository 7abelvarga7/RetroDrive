extends Node3D
## A character put together from the pack: a body (props/man_1.tscn to props/woman_4.tscn) wearing
## pieces, one a slot, each in its own colour. A piece's skinned mesh goes onto the body's
## Skeleton3D, where its skin binds by bone name: the pieces made for a body share its skeleton, so
## they move as it does, whatever it plays. A look is a Dictionary, for a save:
##   {"body": "woman_2", "pieces": [["woman_hoodie", "5e3a6a"], ["woman_jeans", "2e5a8a"]]}
## Each prop's "wear" in props.json says what it is: a body's {body, skin}; a piece's {slot, body,
## kind, tint (its default), tints (its swatches)}; a ready-made character's, the look it was made as.
## Tints go on as a copy of the pack's material in that colour (the pieces are painted near-white);
## `changed` is emitted after, for PSX Look's `convert` to be run on the character again.

signal changed

const DIR := "res://assets/characters/psx_creator/"
const SLOTS := ["hair", "beard", "hat", "glasses", "mask", "top", "jacket", "gloves", "bottom", "shoes", "bag"]

static var _wear := {}  # props.json's "wear", by prop name, in its order

var body_name := ""
var body: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var worn := {}  # slot -> {"name", "tint": Color, "mesh": MeshInstance3D}
var playing := "idle"
static var _tinted := {}  # the material in each colour


## Every prop's "wear" (empty for one without), by name.
static func wear_of(name: String) -> Dictionary:
	if _wear.is_empty():
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "props.json"))
		for p in data["props"]:
			_wear[p["name"]] = p.get("wear", {})
	return _wear.get(name, {})


## The props whose wear `test` passes, in props.json's order.
static func names(test: Callable) -> Array:
	wear_of("")
	return _wear.keys().filter(func(n): return not _wear[n].is_empty() and test.call(_wear[n]))


## The body kind ("man" or "woman") of a body, a piece or a ready-made character.
static func kind_of(name: String) -> String:
	var w := wear_of(name)
	if w.has("skin") or w.has("slot"):
		return w["body"]
	return kind_of(w["body"]) if w.has("pieces") else ""


func dress(look: Dictionary) -> void:
	var b: String = look["body"]
	if wear_of(b).is_empty():  # a body the pack hasn't (a sampler's): its first of that kind
		var like := names(func(w): return w.has("skin") and w["body"] == b.get_slice("_", 0))
		b = like[0] if not like.is_empty() else names(func(w): return w.has("skin"))[0]
	set_body(b, false)
	for p in look.get("pieces", []):
		if not wear_of(p[0]).is_empty():  # a sampler's look may name pieces it hasn't
			put_on(p[0], Color(p[1]))
	changed.emit()


func look() -> Dictionary:
	var pieces := []
	for slot in SLOTS:
		if worn.has(slot):
			pieces.append([worn[slot]["name"], (worn[slot]["tint"] as Color).to_html(false)])
	return {"body": body_name, "pieces": pieces}


## Another body; with `keep`, what it wore goes on it (the other body's same piece, if it has one).
func set_body(name: String, keep := true) -> void:
	var was: Array = look()["pieces"] if keep else []
	worn.clear()
	if body:
		remove_child(body)
		body.queue_free()
	body_name = name
	body = load(DIR + "props/%s.tscn" % name).instantiate()
	add_child(body)
	skeleton = body.find_child("Skeleton3D", true, false)
	player = body.find_child("AnimationPlayer", true, false)
	play(playing)
	var kind := kind_of(name)
	for p in was:
		var w := wear_of(p[0])
		var same: String = kind + "_" + w["kind"]
		if not wear_of(same).is_empty():
			put_on(same, Color(p[1]))
	if keep:
		changed.emit()


## A piece on, in `tint` (its own default if none), in place of what its slot had.
func put_on(piece: String, tint = null) -> void:
	var w := wear_of(piece)
	if w.get("body", "") != kind_of(body_name):
		push_warning("%s is not made for %s" % [piece, body_name])
		return
	take_off(w["slot"])
	var scene: Node = load(DIR + "props/%s.tscn" % piece).instantiate()
	var c: Color = tint if tint != null else Color(w["tint"])
	worn[w["slot"]] = {"name": piece, "tint": c, "mesh": attach(scene, skeleton, c)}
	scene.free()
	changed.emit()


func take_off(slot: String) -> void:
	if worn.has(slot):
		worn[slot]["mesh"].queue_free()
		worn.erase(slot)


func recolour(slot: String, tint: Color) -> void:
	paint(worn[slot]["mesh"], tint)
	worn[slot]["tint"] = tint
	changed.emit()


## The skinned mesh of a piece's scene (`from`) moved onto a body's `skeleton`, in `tint`.
static func attach(from: Node, skeleton: Skeleton3D, tint: Color) -> MeshInstance3D:
	var mesh: MeshInstance3D = from.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.owner = null
	mesh.get_parent().remove_child(mesh)
	skeleton.add_child(mesh)
	mesh.skeleton = NodePath("..")
	paint(mesh, tint)
	return mesh


## The pack's material on `mesh` in `tint`, one copy a colour.
static func paint(mesh: MeshInstance3D, tint: Color) -> void:
	var key := tint.to_html(false)
	if not _tinted.has(key):
		var m: BaseMaterial3D = mesh.mesh.surface_get_material(0).duplicate()
		m.albedo_color = tint
		_tinted[key] = m
	mesh.material_override = _tinted[key]


func play(anim: String) -> void:
	playing = anim
	if player and player.has_animation(anim):
		player.play(anim, 0.15)
