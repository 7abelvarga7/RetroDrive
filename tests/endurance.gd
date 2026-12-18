extends "res://tests/driving_suite.gd"

func _initialize() -> void:
	run.call_deferred()

# Run the full distance at three difficulty levels with a six-car field.
func run() -> void:
	preload("res://tests/grandprix.gd").new().verify(self,true)
	print("Endurance: %d checks, %d failed" % [count,errors])
	quit(1 if errors else 0)
