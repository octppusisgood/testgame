extends SceneTree
func _initialize():
	root.add_child(preload("res://tests/audit_crew_drive.gd").new())
