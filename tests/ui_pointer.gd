extends SceneTree
## Exercise live, drawn hit targets via viewport input, including letterboxed / scaled windows.
var app
var ui
var total=0
var failed=0
var frames=0
func _initialize():
	call_deferred("run")
func check(condition:bool,title:String):
	total+=1
	if not condition:
		push_error("UI hit test "+title)
		failed+=1
func paint():
	app.step()
	app.queue_redraw()
	app.view.queue_redraw()
	await RenderingServer.frame_post_draw
	frames+=1
	var rects=[]
	for button in app.buttons:
		var rect:Rect2=button[0]
		check(Rect2(0,0,1280,720).encloses(rect) and ui.over(rect.get_center()),app.page+" "+button[1]+" bounds")
		for old in rects:
			if old[0].intersects(rect):
				check(false,app.page+" "+old[1]+" overlaps "+button[1])
		rects.append(button)
func push(at:Vector2,button=MOUSE_BUTTON_LEFT,down=true):
	var ev=InputEventMouseButton.new()
	ev.position=root.get_final_transform()*at
	ev.button_index=button
	ev.pressed=down
	root.push_input(ev,false)
func click(at:Vector2,button=MOUSE_BUTTON_LEFT):
	push(at,button)
	push(at,button,false)
func press(cmd,n=0):
	for item in app.buttons:
		if item[1]==cmd and item[2]==n:
			click(item[0].get_center())
			return
	check(false,"missing "+cmd+" "+str(n)+" on "+app.page)
func run():
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	ui=app.field_ui
	app.load_sample("base")
	app.virtual_aim=false
	app.set_process_input(true)
	ui.pointer_override=null
	app.sim.s.field.free=false
	await paint()
	await paint()
	press("dock_open",0)
	check(app.page=="build","open from bottom")
	if app.page!="build": finish();return
	await paint()
	var reachable={}
	for pos in 6:
		for button in app.buttons:
			if button[1]=="plan": reachable[button[2]]=true
		if pos<5:
			press("scroll_by",1)
			await paint()
	check(reachable.size()==24 and ui.offset==15,"reach all items with right arrow")
	click(Vector2(591,651),MOUSE_BUTTON_WHEEL_UP)
	check(ui.offset==13,"wheel changes visible items")
	push(ui.thumb().get_center())
	var ev=InputEventMouseMotion.new()
	ev.position=root.get_final_transform()*Vector2(190,221)
	root.push_input(ev,false)
	push(Vector2(190,221),MOUSE_BUTTON_LEFT,false)
	check(ui.offset==0 and not ui.scrolling,"drag track with release outside")
	await paint()
	press("plan",0)
	check(app.view.placing==0,"select core card")
	await paint()
	click(Vector2(640,390))
	check(app.sim.core().is_empty(),"red placement forbidden")
	click(Vector2(778,353))
	check(not app.sim.core().is_empty() and app.view.placing<0,"place core")
	ui.set_offset(15)
	await paint()
	check(ui.detail_item in ui.section().slice(ui.offset,ui.offset+ui.VISIBLE),"details follow visible item after placing and scrolling")
	ui.set_offset(0)
	for j in ui.SECTIONS:
		await paint()
		press("build_tab",j)
		check(app.tab==j,"category "+str(j))
	await paint()
	press("maint",1)
	await paint()
	press("dock_open",1)
	check(app.page=="camp","camp in ribbon")
	await paint()
	press("camp_plan",9)
	check(app.page=="build" and app.view.placing==9,"quick plan activates wall")
	await paint()
	click(Vector2(817,441),MOUSE_BUTTON_RIGHT)
	check(app.page=="build" and app.view.placing==-1,"cancel without closing")
	press("play")
	await paint()
	for j in range(2,10):
		press("dock_open",j)
		await paint()
		check(app.page==ui.HUD_PAGES[j],"dock "+str(j))
		press("play")
		await paint()
		check(app.page=="play","close "+str(j))
	press("toggle_map")
	await paint()
	check(app.page=="map","map from radar")
	var pt=Vector2(745,-930)
	click(ui.MAP_CENTER+app.sim.iso(pt)*ui.MAP_SCALE)
	check(app.sim.s.field.mark!=null and app.sim.s.field.mark.distance_to(pt)<1.,"mark in reduced map")
	press("city")
	await paint()
	press("tab",1)
	await paint()
	press("play")
	await paint()
	press("compact")
	await paint()
	check(ui.collapsed and not ui.over(Vector2(648,669)),"compact via pointer")
	press("compact")
	check(not ui.collapsed,"expand via pointer")
	for id in ["craft","search","squad","mut","skills","cancel","cars","power","artillery","fortify","mod","guns","bag","fuel","short","loadout"]:
		app.load_sample(id)
		match id:
			"search": app.go("house")
			"loadout": app.go("crew")
			"cancel": app.action("extract")
			"fuel": app.go("garage")
			"bag": app.go("pack")
		await paint()
		match id:
			"craft":
				press("order_make",2)
				app.step(12) # One 5 Hz production tick.
				await paint()
				check(app.sim.s.field.orders.size()==1 and app.sim.s.field.orders[0].elapsed>0.,"live production")
				press("skip_order")
				check(app.sim.s.field.orders.is_empty(),"click cancel order")
			"guns":
				press("arm_slot",1)
				await paint()
				press("assign",3)
				check(app.sim.s.field.weapon==3,"equip slot")
			"skills":
				press("roll",0)
				await paint()
				check(app.sim.actor().options.size()==3,"roll")
				press("apply",0)
				check(app.sim.actor().options.is_empty(),"apply")
			"search":
				press("house_act",1)
				check(app.sim.s.field.inside>=0,"enter building")
			"loadout":
				press("member")
				await paint()
				press("give_eq",3)
				await paint()
				check(app.sim.s.field.members[0].hp>0,"confirm member release inline")
				press("give_eq",3)
				check(app.sim.s.field.members[0].hp<=0,"release after confirm")
			"cancel":
				press("cancel")
				check(app.sim.s.pad.is_empty(),"cancel pad")
			"fuel":
				press("car",0)
				check(app.sim.s.field.riding>=0,"enter car")
	app.press_key(KEY_F1)
	app.queue_redraw()
	await RenderingServer.frame_post_draw
	check(app.page=="desk","test desk")
	press("drive_demo")
	check(app.page=="play" and app.sim.s.field.riding>=0 and app.profile_root.contains("drive_demo/"),"open separate driving demo")
	await paint()
	app.press_key(KEY_V)
	check(app.sim.s.field.riding==-1,"test drive exit")
	finish()
func finish():
	print("UI viewport ",root.size," rendered ",frames," checks ",total," failures ",failed)
	quit(1 if failed else 0)
