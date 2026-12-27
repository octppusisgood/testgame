extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var path=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	var app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.profile_root="user://camp_reel/"+str(OS.get_process_id())
	app.load_mode("normal")
	app.action("enter")
	app.action("new")
	app.go("play")
	var w=app.sim
	var s=w.s
	w.crowd.units.clear()
	s.field.freeze=true
	s.field.pause_spawn=true
	s.field.fuel=95.
	s.field.energy=75.
	s.field.radius=670.
	s.field.cars.clear()
	s.buildings.clear()
	s.boxes.clear()
	s.player=Vector2(-465,-1470)
	s.time=25.
	s.tick=1500
	w.note_time=0.
	s.camp_level=4
	var plots=[[0,-184,-58],[13,-366,-20],[11,-327,66],[12,-159,94],[4,128,-131],[18,-51,-134],[21,122,-23],[7,330,-92],[10,232,24],[6,424,133],[9,359,158],[9,298,127],[2,341,50],[8,429,4],[22,199,124],[1,-44,111],[1,17,142]]
	for spec in plots:
		var p=s.player+w.ground(Vector2(spec[1],spec[2]))
		app.Cases.structure(w,spec[0],p-Vector2(-130,300))
	w.field.power_grid(0.)
	app.point(Vector2(890,396))
	for i in 4:await RenderingServer.frame_post_draw
	for i in 156:
		for b in s.buildings:
			if b.kind=="hmg":b.staffed=true
			if b.kind in ["gun","hmg","cannon"] and (i+b.id*4)%24==10:
				w.defense_shots[b.id]=[s.time,Vector2.from_angle(.43*sin(i/23.+b.id))]
		s.tick+=2
		s.time=s.tick/60.
		s.face=.3+.81*sin(i/45.)
		if i==108:app.go("build")
		app.view.field_page=app.page
		app.view.animate(1./30.)
		app.queue_redraw()
		app.view.queue_redraw()
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		if i in [4,52,118]:img.save_png(path+str(i)+".png")
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(path+("%03d"%i)+".jpg",.962)
	quit()

