extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var path=OS.get_cmdline_user_args()[0]
	var app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.profile_root="user://front24_capture/"+str(OS.get_process_id())
	app.load_mode("normal")
	app.action("enter")
	app.action("new")
	app.point(Vector2(871,364))
	var w=app.sim
	var s=w.s
	var d=s.field
	s.tick=299
	s.time=299./60.
	w.note_time=0.
	for pg in ["play","map"]:
		app.go(pg)
		app.step(1)
		app.view.animate(.016)
		app.view.queue_redraw()
		app.queue_redraw()
		for frame in 6: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path.replace(".png",pg+".png"))
	app.go("play")
	var board=Image.create_empty(900,555,false,Image.FORMAT_RGBA8)
	for j in 9:
		s.time+=.52
		s.tick+=31
		s.face=w.ground(Vector2(1,.15)).angle()
		var id=[1,2,4,8,8,8,6,7,5][j]
		if not id in d.guns: d.guns.append(id)
		w.field.equip(id)
		d.swap_at=-1000.
		d.cast_at=-1000.
		d.melee=0.
		app.view.ink.reset()
		d.rounds.clear()
		d.blasts.clear()
		s.ammo=10
		w.field.shot(Vector2(256,17),id==8)
		var age=.09 if id==8 else (.109 if id==6 else .026)
		s.time+=age
		d.melee=maxf(0.,d.melee-age)
		for b in d.blasts: b.left-=age
		app.view.animate(.016)
		app.queue_redraw()
		for frame in 5: await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		board.blit_rect(img,Rect2i(531,246,300,185),Vector2i(j%3*300,int(j/3)*185))
	board.resize(1350,833,Image.INTERPOLATE_LANCZOS)
	board.save_png(path.replace(".png","ink.png"))
	quit()

