extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var suite=preload("res://tests/vehicle_suite.gd").new()
	await suite.run(root)
	quit(1 if suite.fails else 0)
