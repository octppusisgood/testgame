extends SceneTree
func _initialize():call_deferred("run")
func run():
	var path=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	var app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.profile_root="user://void_capture/"+str(OS.get_process_id())
	app.load_mode("normal")
	app.action("enter")
	app.action("new")
	var w=app.sim
	w.field.arm()
	w.field.equip(3)
	w.s.field.pause_spawn=true
	w.s.field.endless=true
	w.s.field.safe=true
	w.crowd.units.clear()
	w.s.tick=280
	w.s.time=280./60.
	w.field.collect({"xp":822})
	w.note_time=0.
	app.point(Vector2(1000,341))
	app.go("arms")
	app.tab=1
	for mode in ["actual","preview","play","arms","melee","grenade"]:
		if mode=="preview":
			app.click_at(Vector2(269,317))
			print("PREVIEW ",app.void_preview," actual ",w.field.phase(3))
		elif mode=="play":
			app.go("play")
			app.pressed_mouse=[MOUSE_BUTTON_LEFT]
		elif mode=="arms":
			app.pressed_mouse.clear()
			app.go("arms")
			app.tab=0
		elif mode in ["melee","grenade"]:
			w.field.equip(8 if mode=="melee" else 6)
			app.go("arms")
			app.tab=1
			app.void_preview=4
		app.point(Vector2(1010,350) if mode=="play" else Vector2(751,380))
		app.step(2)
		app.view.animate(.016)
		app.view.queue_redraw()
		app.queue_redraw()
		for j in 4:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path+mode+".png")
	quit()

