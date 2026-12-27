extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var path=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	var app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.profile_root="user://pull_preview/"+str(OS.get_process_id())
	app.load_mode("normal")
	app.action("enter")
	app.action("new")
	app.go("play")
	var w=app.sim
	var s=w.s
	w.crowd.units.clear()
	s.field.freeze=true
	w.note_time=0.
	s.player=Vector2(826,300)
	app.point(Vector2(1000,430))
	for frame in 5: await RenderingServer.frame_post_draw
	var peak=0
	var leaks=0
	var scan_peak=0
	var count=0
	for j in 382:
		if j in [0,45,70,112]:
			for i in 12:
				var end=s.player+Vector2((1 if i%2 else -1)*(375.+i*17.),sin(i*2.3+j)*140.)
				if not w.pedestrian_blocked(end): w.energy.spill(s,end,0)
		if j in [0,112]: w.energy.spill(s,s.player+Vector2(270,80),0)
		if j in [30,138,244,339]: app.press_key(KEY_4)
		if j==137: count=s.drops.size()
		if j==235 and s.drops.size()!=count: leaks+=1
		app.step(2)
		app.queue_redraw()
		app.view.queue_redraw()
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		peak=maxi(peak,app.view.wisp_count)
		if w.energy.sense_left(s)>0: scan_peak=maxi(scan_peak,app.view.wisp_count)
		elif w.energy.pull_left(s)==0: leaks+=app.view.wisp_count
		if j in [35,132,161,249,334,345]: img.save_png(path+str(j)+".png")
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(path+("%03d"%j)+".jpg",.97)
	print("PULL peak=",peak," sensing=",scan_peak," stationary=",count," leaks=",leaks," dropped=",s.orb_serial," remaining=",s.drops.size())
	quit(0 if peak==6 and scan_peak>=2 and leaks==0 and count>s.drops.size() else 1)
