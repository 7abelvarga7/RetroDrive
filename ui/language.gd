extends RefCounted

const Hungarian := preload("res://ui/hungarian.gd")
const NAMES := ["English", "Magyar"]
static var selected := 0
static var settings_path := "user://language.cfg"

static func load_setting() -> void:
	var config := ConfigFile.new()
	selected = 0
	if config.load(settings_path) == OK:
		selected = 1 if config.get_value("display", "language", "en") == "hu" else 0

static func cycle(step: int) -> void:
	selected = posmod(selected + step, NAMES.size())
	var config := ConfigFile.new()
	config.set_value("display", "language", "hu" if selected == 1 else "en")
	if config.save(settings_path) != OK:
		push_warning("Could not save the language preference.")

static func get_text(source: String) -> String:
	return Hungarian.TEXT.get(source, source) if selected == 1 else source
