extends SceneTree
## Scripted attack showcase. Test-only loadout, enemies and inputs.
func _initialize(): call_deferred("run")
func run():
	var path=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	var app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.profile_root="user://reel57/"+str(OS.get_process_id())
	app.load_mode("normal")
	app.action("enter")
	app.action("new")
	app.go("play")
	var w=app.sim
	var s=w.s
	var d=s.field
	s.tick=254
	s.time=s.tick/60.
	w.note_time=0.
	app.point(Vector2(942,360))
	app.step()
	app.press_key(KEY_E)
	for frame in 4: await RenderingServer.frame_post_draw
	for j in 360:
		app.pressed_keys=[]
		if j<23: app.pressed_keys=[KEY_W,KEY_D,KEY_SHIFT]
		if j>=26 and j<53: app.pressed_keys=[KEY_S,KEY_A]
		if j==23: app.press_key(KEY_SPACE)
		if j==65:
			for i in 5:
				var loc=w.walkable(s.player+Vector2(1,-1).normalized()*(188.+i*91.)+Vector2.ONE*float(i%3-1)*38.,26.)
				w.rift.spawn(w,loc,i%3,true)
		if j>=78 and j<136: app.pressed_keys=[KEY_F]
		if j>=136 and j<161: app.pressed_keys=[KEY_A]
		if j==196: app.press_key(KEY_R)
		if j==223:
			for i in 8:
				var loc=w.walkable(s.player+Vector2(1,-1).normalized()*(452.+i*41.)+Vector2.ONE*(i%4-2)*30.,25.)
				w.rift.spawn(w,loc,i%4,true)
		if j==233: w.field.grenade(s.player+w.ground(Vector2(362,0)))
		if j in [265,311]:
			var id=2 if j==265 else 4
			d.guns.append(id)
			d.clip[id]=6
			w.field.equip(id)
		var target=s.player+w.ground(Vector2(355,7))
		var closest=590.
		for u in w.crowd.units:
			if u.hp>0 and u.p.distance_to(s.player)<closest:
				closest=u.p.distance_to(s.player)
				target=u.p
		if j>=65:
			app.point(w.screen(target)-w.aim_offset)
		var fire=(j>=140 and j<191) or j in [274,295,323,350]
		app.pressed_mouse=[MOUSE_BUTTON_LEFT] if fire else []
		app.step(2)
		app.queue_redraw()
		app.view.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(path+("%03d"%j)+".jpg",.97)
	print("REEL ",s.kills," HP ",s.hp)
	quit()

