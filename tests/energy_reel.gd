extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var path=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	var app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.profile_root="user://energy_preview/"+str(OS.get_process_id())
	app.load_mode("normal")
	app.action("enter")
	app.action("new")
	app.go("play")
	var w=app.sim
	var s=w.s
	w.crowd.units.clear()
	s.field.freeze=true
	w.note_time=0.
	app.point(Vector2(1000,355))
	for frame in 5: await RenderingServer.frame_post_draw
	s.player=Vector2(433,300)
	var origin=s.player
	print("origin ",origin)
	for j in 204:
		var move=Vector2(1,.5) if j>26 and j<132 else Vector2.ZERO
		if j==0:
			for i in 68:
				var spot=origin+Vector2(363.+(i%17)*34.+sin(i*2.14)*28.,124.*sin(i*1.45))
				if not w.pedestrian_blocked(spot): w.energy.spill(s,spot,0)
		if j==134:
			for i in 22:
				var where=s.player+Vector2.from_angle(i*2.4)*(170.+i*6.)
				if not w.pedestrian_blocked(where):
					w.rift.spawn(w,where,i%6,false)
					w.crowd.hit(w.crowd.units.back(),9999.,w)
			w.crowd.units.clear()
		for step in 2: w.advance(1./60.,{"move":move,"aim":Vector2(290.,110.)})
		app.queue_redraw()
		app.view.queue_redraw()
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		if j in [25,65,99,140,150,168]: img.save_png(path+str(j)+".png")
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(path+("%03d"%j)+".jpg",.96)
	print("end ",s.player," dropped ",s.orb_serial," remaining ",s.drops.size())
	quit()

