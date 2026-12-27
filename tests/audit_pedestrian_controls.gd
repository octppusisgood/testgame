extends "res://tests/audit_base.gd"
## Full check.gd input path in the isolated QA profile. Paint the actual buttons
## in the headless renderer, then click their hit target at canvas coordinates.
const Driver=preload("res://tests/field_driver.gd")
var total:=0
var failed:=0
var app

func check(ok:bool,label:String):
	total+=1
	if not ok:
		failed+=1
		printerr("FAILED ",label)

func paint():
	app.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame

func button(action:String,n:=0)->Rect2:
	for item in app.buttons:
		if item[1]==action and item[2]==n: return item[0]
	return Rect2()

func click(action:String,n:=0):
	var rect:=button(action,n)
	check(rect.has_area(),"button %s(%d) available on %s"%[action,n,app.page])
	if rect.has_area(): app.click_at(rect.get_center())
	await paint()

func _initialize(): call_deferred("run")

func run():
	app=Driver.new()
	root.add_child(app)
	app.load_sample("base")
	var ui=app.field_ui
	var w=app.sim
	var d:Dictionary=w.s.field
	d.members.clear()
	d.cars.clear()
	d.mark=null
	w.blocks.clear()
	w.s.buildings.clear()
	w.s.nests.clear()
	w.crowd.units.clear()
	w.s.player=Vector2(0,300)
	for j in 3: w.field.recruit(Vector2(-390,260+j*55))
	app.press_key(KEY_TAB)
	await paint()
	check(app.page=="map" and not button("dispatch_crew").has_area(),"dispatch locked without selection")
	var dest:=Vector2(380,300)
	app.click_at(ui.MAP_CENTER+w.iso(dest)*ui.MAP_SCALE)
	check(d.mark!=null and d.mark.distance_to(dest)<1.,"map pin")
	var member_dot:Vector2=app.map_point(d.members[0].p,ui.MAP_CENTER,ui.MAP_SCALE)
	app.pressed_keys=[KEY_CTRL]
	app.click_at(member_dot)
	check(app.chosen_crew==[0] and d.mark.distance_to(dest)<1.,"modifier selects nearest live member and preserves mark")
	app.click_at(member_dot)
	check(app.chosen_crew.is_empty(),"modifier toggles selected member")
	app.click_at(ui.MAP_CENTER+Vector2(64,0))
	check(app.chosen_crew.is_empty() and d.mark.distance_to(dest)<1.,"selection miss preserves mark")
	app.pressed_keys=[]
	await paint()
	var anchor:Vector2=ui.map_project(dest)
	var player:Vector2=w.s.player
	var view:Vector2=w.look
	var ammo_count=w.s.ammo
	for j in 4: app.click_at(anchor,MOUSE_BUTTON_WHEEL_UP)
	check(ui.map_zoom==4 and ui.map_world_at(anchor).distance_to(dest)<1.,"cursor anchored wheel zoom")
	await paint()
	var target:Vector2=ui.map_project(d.members[0].p)
	app.pressed_keys=[KEY_CTRL]
	app.click_at(target)
	check(app.chosen_crew==[0],"select after zoom")
	app.click_at(target)
	app.pressed_keys=[]
	var delta:=Vector2(23,-13)
	app.mouse(MOUSE_BUTTON_RIGHT,true,anchor)
	app.point(anchor+delta)
	app.step()
	check(ui.map_drag and not w.s.aiming and w.s.ammo==ammo_count,"pan does not aim or fire")
	app.mouse(MOUSE_BUTTON_RIGHT,false,anchor+delta)
	check(not ui.map_drag and ui.map_world_at(anchor+delta).distance_to(dest)<1.,"drag inverse projection")
	app.click_at(anchor+delta)
	check(d.mark.distance_to(dest)<1. and w.s.player==player and w.look.distance_to(view)<.1,"precise pin, camera remains independent")
	for j in 9: app.click_at(anchor,MOUSE_BUTTON_WHEEL_UP)
	check(ui.map_k<=8.*ui.MAP_SCALE and ui.map_world_at(anchor).is_finite(),"zoom clamped")
	app.click_at(anchor,MOUSE_BUTTON_MIDDLE)
	check(ui.map_zoom==0 and ui.map_origin==ui.MAP_CENTER and d.mark.distance_to(dest)<1.,"middle click restores full map and keeps mark")
	await paint()
	await click("pin_crew")
	check(app.page=="crew" and not ui.map_view.visible,"enter member selection")
	await click("member",0)
	await click("member",1)
	await click("back_map")
	check(app.page=="map" and app.chosen_crew==[0,1] and d.mark.distance_to(dest)<1.,"carry selection and pin")
	w.blocks.append(Rect2(-180,130,120,350))
	await click("dispatch_crew")
	check(d.members[0].job==6 and d.members[1].job==6 and d.members[0].dest.distance_to(dest)<1.,"assign order from map")
	check(w.civilians.paths.remaining(d.members[0]).size()>=4,"turns available to render")
	check(d.members[0].dest.distance_to(d.members[1].dest)>=42.,"formation slots")
	var old:Vector2=d.members[0].p
	app.step(30)
	check(d.members[0].p!=old and app.page=="map","simulation continues in map")
	await click("clear_pin")
	check(d.mark==null and not button("dispatch_crew").has_area(),"clear pin disables dispatch")
	check(d.members[0].job==6,"clear pin does not cancel an order")
	w.civilians.hit(w,d.members[2],999.)
	app.click_at(app.map_point(d.members[2].p,ui.MAP_CENTER,ui.MAP_SCALE)+Vector2(3,-1))
	check(d.mark==d.members[2].p and app.chosen_crew==[0,1],"click near rescue cross snaps to actor")
	await paint()
	await click("clear_pin")
	await click("pin_crew")
	check(app.chosen_crew==[0,1],"map returns to same selection")
	await click("pin_casualty",2)
	check(app.page=="map" and d.mark==d.members[2].p,"casualty location from live roster")
	await click("pin_crew")
	w.s.time+=16.
	await paint()
	check(not button("pin_casualty",2).has_area(),"expired casualty no longer clickable")
	await click("job_act",6)
	check(app.page=="play" and app.target_cmd=="order","ground order")
	var at:=Vector2(840,390)
	app.click_at(at)
	check(d.members[0].dest.distance_to(d.members[1].dest)>=42. and app.target_cmd=="","field order uses formation")
	w.blocks.clear()
	d.members.clear()
	w.s.player=Vector2(-340,600)
	w.field.add_car(0,Vector2(0,300))
	w.field.recruit(d.cars[0].p)
	var driver:Dictionary=d.members[0]
	driver.job=9
	driver.seat=0
	app.go("map")
	app.chosen_crew=[0]
	d.mark=Vector2(405,300)
	await paint()
	await click("dispatch_crew")
	app.step(8)
	await paint()
	var route:PackedVector2Array=ui.map_driver_path(driver)
	check(route.size()>=2 and route[0]==d.cars[0].p and route[-1]==d.mark,"driver overlay follows actual planned car path")
	check(driver.job==9 and driver.seat==0 and d.cars[0].p.x>0.,"driver keeps vehicle while dispatched")
	driver.dest=Vector2(410,309)
	check(ui.map_driver_path(driver).is_empty(),"old driving route hidden after goal change")
	app.queue_free()
	print("MAP COMMANDS ",total-failed,"/",total)
	quit(1 if failed else 0)
