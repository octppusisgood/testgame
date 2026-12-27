extends SceneTree
# Test-only street setup, real steering and damage.
func _initialize(): call_deferred("run")
func run():
	var path=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	var app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.profile_root="user://traffic_reel/"+str(OS.get_process_id())
	app.load_mode("normal")
	app.action("enter")
	app.action("new")
	app.go("play")
	var w=app.sim
	var s=w.s
	var d=s.field
	w.crowd.units.clear()
	w.testing=true
	var start=Vector2(-1960.,300.)
	s.player=start
	w.field.add_car(5,start)
	var car=d.cars.back()
	car.dir=Vector2.RIGHT.rotated(-.8)
	print("free ",w.Driving.fits(w,car,start,car.dir))
	w.field.board(d.cars.size()-1)
	w.gesture("ready",.01)
	var half=w.Driving.size(car.model)
	for i in [-1.,1.]:
		w.field.recruit(start+(Vector2(half.x-6.,half.y+20.)*i).rotated(-.8))
	for p in [Vector2(245,9),Vector2(415,-25)]:
		w.field.recruit(start+p)
	for m in d.members:
		m.job=0
		m.cd=90.
	w.note_time=0.
	app.point(Vector2(992,448))
	for frame in 4: await RenderingServer.frame_post_draw
	for j in 219:
		app.pressed_keys=[]
		if j>=9 and j<29: app.pressed_keys=[KEY_D]
		if j>=32 and j<198: app.pressed_keys=[KEY_W]
		if j==73:
			for i in 7:
				w.rift.spawn(w,start+Vector2(865.+110.*i,17.*(i%3-1)),i%3,false)
				w.crowd.units.back().alert=100.
		app.step(2)
		w.note_time=0.
		app.queue_redraw()
		app.view.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(path+("%03d"%j)+".jpg",.95)
	print("end ",car.p," kills ",s.kills," crew ",d.members.map(func(m):return [m.hp,m.p]))
	quit()
