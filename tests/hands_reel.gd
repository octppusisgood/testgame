extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var path=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	var app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.profile_root="user://hands_preview/"+str(OS.get_process_id())
	app.load_mode("normal")
	app.action("enter")
	app.action("new")
	app.go("play")
	var w=app.sim
	var s=w.s
	var d=s.field
	w.crowd.units.clear()
	d.freeze=true
	w.note_time=0.
	var rig=app.view.rig
	app.point(Vector2(900,425))
	for frame in 5: await RenderingServer.frame_post_draw
	for j in 246:
		app.pressed_keys=[]
		if j==18 or j==223: app.press_key(KEY_3)
		if j>=43 and j<69: app.pressed_keys=[KEY_W,KEY_D]
		if j>=69 and j<99: app.pressed_keys=[KEY_W,KEY_D,KEY_SHIFT]
		if j==88: app.press_key(KEY_SPACE)
		if j>=125 and j<162: app.pressed_mouse=[MOUSE_BUTTON_LEFT]
		else: app.pressed_mouse=[]
		var angle=lerpf(.43,0.,smoothstep(35.,70.,j))+lerpf(0.,-2.45,smoothstep(171.,209.,j))
		app.point(Vector2(640,390)-w.aim_offset+Vector2.from_angle(angle)*Vector2(260.,130.))
		if j==117:
			w.rift.spawn(w,s.player+w.ground(Vector2(59.,0.)),1,false)
		app.step(2)
		app.queue_redraw()
		app.view.queue_redraw()
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		if j in [0,36,140,230]: img.save_png(path+str(j)+".png")
		var card=Image.create_empty(1840,720,false,Image.FORMAT_RGBA8)
		card.fill(Color("253644"))
		card.blit_rect(img,Rect2i(0,0,1280,720),Vector2i.ZERO)
		card.fill_rect(Rect2i(1280,419,560,301),Color("324652"))
		for k in 13:
			for yy in range(-20+k,21-k):
				var dx=floori(sqrt(1.-pow(float(yy)/(21-k),2))*(124-k*4))
				card.fill_rect(Rect2i(1560-dx,594+yy,dx*2,1),Color("243944").darkened(.017*k))
		var actor=rig.get_texture().get_image()
		actor.convert(Image.FORMAT_RGBA8)
		card.blend_rect(actor,Rect2i(104,0,560,720),Vector2i(1280,-roundi(s.height*.92)))
		card.convert(Image.FORMAT_RGB8)
		card.save_jpg(path+("%03d"%j)+".jpg",.95)
	print("end ",s.kills," gun ",d.weapon," ammo ",s.ammo)
	quit()
