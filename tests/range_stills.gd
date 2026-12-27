extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var app=preload("res://check.gd").new()
	app.profile_root="user://r2_screens"
	root.add_child(app)
	app.view.muted=true
	app.set_physics_process(false)
	app.open_lab()
	for k in 3:
		app.action("bench_layout",k)
		for j in 150:
			app.shooting.tick()
			app.queue_redraw()
			if j in [13,15,20,34,46,59,104,137]:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("user://lab%d_%d.png"%[k,j])
			elif j%10==0: await process_frame
		for lane in app.shooting.lanes:
			if lane.is_visible_in_tree(): print(lane.id," fired ",lane.fire_count," contacts ",lane.hit_count)
	app.action("bench_layout",3)
	for k in 7:
		app.action("bench_gait",k)
		app.action("bench_turn",1 if k>0 else 0)
		for j in 16: app.shooting.tick()
		app.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://lab3_%d.png"%k)
	app.close_lab()
	quit()
