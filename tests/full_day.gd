extends SceneTree
func _initialize():
	root.add_child(preload("res://tests/audit_full_day.gd").new())
