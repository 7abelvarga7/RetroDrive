extends SceneTree
const Game := preload("res://main.gd")
var count := 0
var errors := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		push_error(label)
		errors += 1

func press(world: Game,key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	world._input(event)

func pad_button(g: Game,button: JoyButton,down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 6
	e.button_index = button
	e.pressed = down
	g._input(e)

func tap(g: Game,button: JoyButton) -> void:
	pad_button(g,button,true)
	pad_button(g,button,false)

func pad_axis(g: Game,axis: JoyAxis,value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 6
	e.axis = axis
	e.axis_value = value
	g._input(e)
