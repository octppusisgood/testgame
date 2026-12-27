extends SceneTree
var app
var frames=0

func _initialize():
	call_deferred("start")
func start():
	app=preload("res://check.gd").new()
	app.profile_root="user://trailer"
	root.add_child(app)
	app.set_physics_process(false)
	app.set_process(false)
	app.open_lab()

func _process(_dt):
	if not app: return false
	var lab=app.shooting
	match frames:
		0: app.action("bench_layout",0)
		300:
			app.action("bench_move")
			app.action("bench_speed",2)
		450:
			app.action("bench_move")
			app.action("bench_speed",1)
			app.action("bench_layout",1)
		750: app.action("bench_layout",2)
		1050: return true
	lab.advance()
	app.queue_redraw()
	frames+=1
	return false
