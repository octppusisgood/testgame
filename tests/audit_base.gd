extends Node
var root:Window
func _ready():
	root=get_tree().root
	call_deferred("_initialize")
func quit(code=0):
	print("AUDIT_RESULT ",code)
	get_tree().quit(code)
