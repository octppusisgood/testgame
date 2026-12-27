extends SceneTree
## Paired render and simulation timings. No profile or desktop input needed.
class TimedView extends "res://painter.gd":
	var usec=0
	var enemy_usec=0
	var skip_enemies=false
	func _draw():
		var start=Time.get_ticks_usec()
		super._draw()
		usec+=Time.get_ticks_usec()-start
	func draw_enemy(e,p):
		if skip_enemies: return
		var start=Time.get_ticks_usec()
		super.draw_enemy(e,p)
		enemy_usec+=Time.get_ticks_usec()-start

var scene
var view
func _initialize():
	call_deferred("run")

func run():
	scene=preload("res://tests/field_driver.gd").new()
	scene.view.free()
	view=TimedView.new()
	scene.view=view
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.view.muted=true
	await process_frame
	scene.load_sample("swarm")
	scene.fps_on=false
	var w=scene.sim
	w.s.field.pause_spawn=true
	w.s.field.safe=true
	w.s.field.endless=true
	w.s.field.freeze=false
	var original=w.crowd.units
	var count=100
	for key in ["idle","frozen","ground_off","skip_foes","sim_move","sim_no_ui","sim_no_view","more"]:
		if key=="more":
			scene.Cases.group(w,500)
			view.visible=true
		w.crowd.units=[] if key=="idle" else original
		view.ground_layer.visible=key!="ground_off"
		view.skip_enemies=key=="skip_foes"
		view.visible=key!="sim_no_view"
		for j in 6: view.queue_redraw();await process_frame
		view.usec=0
		view.enemy_usec=0
		var tm=Time.get_ticks_usec()
		var sim_time=0.
		var slowest=0.
		for j in count:
			var start=Time.get_ticks_usec()
			if key.begins_with("sim") or key=="more":
				w.advance(1./60.,{"move":Vector2.from_angle(j*.025),"aim":Vector2(-210,-72),"fire":true})
			var sim_cost=Time.get_ticks_usec()-start
			slowest=maxf(slowest,sim_cost)
			sim_time+=sim_cost
			view.queue_redraw()
			if not key=="sim_no_ui": scene.queue_redraw()
			await process_frame
		print("PROFILE %s count %d avg %.2fms render %.2f actors %.2f sim %.2f peak_sim %.2f draws %d"%[key,w.crowd.units.size(),(Time.get_ticks_usec()-tm)/1e3/count,view.usec/1e3/count,view.enemy_usec/1e3/count,sim_time/1e3/count,slowest/1e3,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit()
