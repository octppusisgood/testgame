extends SceneTree
var app
var count=0
var sheet=Image.create_empty(1200,1244,false,Image.FORMAT_RGBA8)
var side_count=0
func _initialize():
	call_deferred("run")
func go_to_case(id):
	for g in app.Cases.LIST.size():
		for j in 6:
			if app.Cases.LIST[g][j][0]==id:
				app.group_id=g
				app.pick=j
				app.start_case()
				app.qa_help=0.
				app.just_saved=0.
				app.sim.note_time=0.
				return
	assert(false,"Unknown case "+id)
func snap(id,pos=Vector2(772,317)):
	app.field_ui.pointer_override=pos
	app._physics_process(1./60.)
	app.view.queue_redraw()
	app.queue_redraw()
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	image.save_png("user://ui_"+id+".png")
	count+=1
	if app.page not in ["play","build","camp","pause"]:
		var cell=Rect2i(869*image.get_width()/1280,11*image.get_height()/720,400*image.get_width()/1280,622*image.get_height()/720)
		var piece=image.get_region(cell)
		if piece.get_width()!=400: piece.resize(400,622)
		sheet.blit_rect(piece,Rect2i(0,0,400,622),Vector2i(side_count%3*400,int((side_count%6)/3)*622))
		sheet.save_png("user://ui_inspect_%d.png"%int(side_count/6))
		side_count+=1
		if side_count%6==0: sheet.fill(Color.TRANSPARENT)
func run():
	app=preload("res://check.gd").new()
	app.test_root="user://interface_checks/cases/"
	app.profile_root="user://interface_checks/profiles"
	app.pause_on_focus_loss=false
	root.add_child(app)
	app.set_physics_process(false)
	app.view.muted=true
	await RenderingServer.frame_post_draw
	go_to_case("base")
	app.sim.s.field.free=false
	app.sim.actor().bag[1]=160
	await snap("field")
	app.action("compact")
	await snap("compact")
	app.change("pause")
	await snap("pause")
	app.change("play")
	app.action("compact")
	app.go("build")
	await snap("build")
	app.action("plan",0)
	await snap("place",Vector2(778,353))
	await snap("denied",Vector2(857,232))
	app.action("build_tab",3)
	await snap("defense",Vector2(620,625))
	app.go("pack")
	await snap("pack")
	app.go("arms")
	await snap("arms")
	app.action("tab",1)
	await snap("mods")
	if not OS.get_cmdline_user_args().has("--short"):
		go_to_case("snap")
		app.go("build")
		app.action("plan",9)
		var anchor=app.sim.s.buildings[1].p
		await snap("wall",app.sim.screen(anchor+Vector2(96,0)))
		app.action("build_tab",2)
		await snap("maint",Vector2(547,651))
		app.go("camp")
		await snap("camp")
		app.go("map")
		await snap("map")
		app.go("city")
		await snap("city")
		app.action("tab",1)
		await snap("radio")
		go_to_case("skills")
		await snap("skill")
		app.action("roll",0)
		await snap("roll")
		app.go("mut")
		await snap("mut")
		go_to_case("cars")
		await snap("cars")
		go_to_case("fuel")
		app.go("garage")
		await snap("garage")
		go_to_case("craft")
		await snap("craft")
		app.go("crew")
		app.action("member",0)
		await snap("crew")
		go_to_case("extract")
		app.action("extract")
		app.action("plus",1)
		await snap("pad")
		go_to_case("cancel")
		app.action("extract")
		await snap("pad_active")
		go_to_case("search")
		app.go("house")
		await snap("house")
		go_to_case("swarm")
		await snap("swarm")
		app.go("pack")
		await snap("swarm_pack")
	print("UI pictures ",count)
	quit()
