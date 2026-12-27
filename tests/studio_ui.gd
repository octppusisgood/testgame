extends SceneTree
## Full Windows UI path, frame-verified with the R5.3 shipping catalogue.
## --script res://tests/studio_ui.gd [-- --shots]. Uses isolated QA slots.
var app
var total=0
var errors=0
func _initialize(): call_deferred("run")
func check(condition,label):
	total+=1
	if not condition:
		errors+=1
		push_error(label)
func snap(label=""):
	app.step()
	app.view.queue_redraw()
	app.queue_redraw()
	await RenderingServer.frame_post_draw
	if label!="" and "--shots" in OS.get_cmdline_user_args():
		root.get_texture().get_image().save_png("user://studio_"+label+".png")
func button(cmd:String,id:int=-1)->Rect2:
	for data in app.buttons:
		if cmd==data[1] and (id<0 or id==data[2]): return data[0]
	return Rect2()
func hit(cmd:String,id:int=-1):
	var rect=button(cmd,id)
	check(rect.has_area(),"missing "+cmd+" "+str(id)+" / "+app.page+" sector "+str(app.sector_id))
	if rect.has_area(): app.click_at(rect.get_center())
	await snap()
func run():
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.test_root="user://studio_qa/"+str(OS.get_process_id())+"/"
	app.load_sample("guns")
	var w=app.sim
	var d=w.s.field
	var c=w.cfg
	var f=w.field
	app.Cases.camp(w)
	app.Cases.structure(w,23,Vector2(188,-260))
	app.Cases.place(w,Vector2(-23,171))
	w.crowd.units.clear()
	f.power_grid(0.)
	f.arm()
	var id=c.index.weapons.get("thorn_crown",-1)
	if id<0:
		push_error("Use the R5.3 expansion for this test")
		quit(2)
		return
	app.go("arms")
	app.action("sector",int(id/9))
	await snap()
	await hit("assign",id)
	check(d.weapon==id and f.skin(id)==14,"new weapon selected")
	await snap("arms")
	await hit("tab",1)
	await hit("sector",1)
	await hit("mod",5)
	check(d.mods[id][4],"muzzle installed")
	await hit("mod",6)
	check(not d.mods[id][4] and d.mods[id][5],"muzzle replaced")
	await hit("scope",6)
	check(d.scopes[id]==6,"new optic attached")
	app.point(Vector2(935,263))
	await snap("mods")
	await hit("sector",2)
	var amount=w.s.ammo+f.reserve()
	await hit("mod",9)
	check(w.s.ammo==f.mag() and amount==w.s.ammo+f.reserve(),"short magazine conserves bullets")
	await hit("mod",10)
	check(not d.mods[id][8] and d.mods[id][9] and f.mag()>w.s.ammo,"drum fitted")
	for t in c.ammo.size():
		if t>0: await hit("ammo_type")
		check(d.types[id]==t,"switch ammo "+str(t))
		w.s.ammo=f.mag()
		d.rounds.clear()
		w.s["reload"]=0.
		w.s.cd=0.
		f.shot(Vector2(392,0),false)
		await snap()
	await hit("tab",0)
	await hit("slot_page",1)
	check(app.edit_slot==2 and app.slot_page==1,"select additional slot")
	app.action("sector",3)
	await snap()
	await hit("assign",c.index.weapons.night_array)
	check(d.slots[2]==d.weapon and d.weapon==c.index.weapons.night_array,"third slot assignment")
	app.go("play")
	app.point(Vector2(1080,286))
	app.pressed_mouse=[MOUSE_BUTTON_LEFT]
	app.hold_fire=false
	app.step(11)
	w.s.cd=0.
	await snap("fire")
	app.pressed_mouse=[]
	app.go("pack")
	app.stock_only=false
	app.action("sector",10)
	await snap()
	await hit("use",c.index.items.vest)
	check(d.worn.get("chest")=="vest","chest equipped")
	app.action("sector",11)
	await snap()
	await hit("use",c.index.items.heavy_vest)
	check(d.worn.get("chest")=="heavy_vest" and w.actor().bag[c.index.items.vest]==1,"gear replacement")
	await snap("gear")
	w.actor().bag=w.Catalog.goods(c)
	var idx=c.index.items.mint
	w.actor().bag[idx]=4
	await hit("stock_only")
	check(app.stock_only and app.field_ui.item_ids()==[idx,c.index.items.heavy_vest],"filter preserves worn items")
	w.s.stamina=1.
	await hit("use",idx)
	check(w.actor().bag[idx]==3 and w.s.stamina>10.,"consumption with noncontiguous IDs")
	await snap("held")
	app.go("garage")
	await snap()
	await hit("move_item",idx)
	check(d.warehouse[idx]==1,"deposit")
	await hit("move_item",idx+c.items.size())
	check(d.warehouse[idx]==0 and w.actor().bag[idx]==3,"withdraw")
	d.forced_signal=1.
	app.action("extract")
	await snap()
	await hit("plus",idx)
	check(app.cargo[idx]==1,"extract filtered item")
	await snap("pad")
	app.go("industry")
	app.Cases.stations(w)
	f.power_grid(0.)
	await snap()
	await hit("recipe_page",1)
	await snap("recipe")
	app.go("play")
	app.open_lab()
	for layout in [0,1,2,3]:
		app.action("bench_layout",layout)
		for sheet in app.shooting.pages:
			app.shooting.sheet=sheet
			app.shooting.restart()
			for frame in 21: app.shooting.tick()
			check(app.shooting.active_count>0,"range page "+str(sheet))
			await snap("range"+str(layout) if sheet==2 else "")
	app.close_lab()
	app.load_sample("shop")
	app.action("sector",int(idx/4))
	await snap("shop")
	await hit("catalog_buy",idx)
	check(app.db.data.stock[idx]==c.stack[idx],"shop actual price and stack")
	app.action("nextcity")
	app.action("items_page",int(idx/4))
	await snap("prepare")
	app.load_sample("guns")
	w=app.sim
	w.crowd.units.clear()
	app.Cases.camp(w)
	app.studio_mode_preview("driver")
	await snap("assign")
	check(app.page=="crew" and app.chosen_crew==[0],"driver tutorial prepares a single member")
	var driver=w.s.field.members[0]
	var vehicle=w.s.field.cars.back()
	var arrival=w.s.field.mark
	await hit("job_act",9)
	check(driver.job==6 and driver.has("pending_car"),"driver walks to the requested car")
	app.step(45)
	app.point(Vector2(800,390))
	await snap("boarding")
	app.press_key(KEY_TAB)
	await snap("route_walk")
	check(app.page=="map" and app.chosen_crew==[0],"map keeps selection")
	app.step(255)
	app.point(Vector2(840,380))
	await snap("route_drive")
	for j in 4: app.click_at(app.field_ui.MAP_CENTER+Vector2(0,10),MOUSE_BUTTON_WHEEL_UP)
	app.point(Vector2(833,389))
	await snap("route_zoom")
	check(app.field_ui.map_zoom==4,"zoomed close-up of the route")
	check(driver.job==9 and driver.dest==arrival and driver.p==vehicle.p and vehicle.fuel<80.,"driver boards for trip to map pin")
	check(app.field_ui.map_driver_path(driver).size()>=2,"driving path visible in map overlay")
	for i in 1200:
		app.step()
		if driver.p.distance_to(arrival)<2.: break
	check(driver.p.distance_to(arrival)<2. and vehicle.hp>0.,"driver arrives across river")
	print("STUDIO_UI ",total-errors,"/",total)
	quit(1 if errors else 0)

