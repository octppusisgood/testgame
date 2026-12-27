extends SceneTree
## Run with --script res://tests/catalog_ui.gd -- --content-demo
var app
var errors=0
func _initialize(): call_deferred("run")
func check(value,label):
	if not value:
		push_error(label)
		errors+=1
func snap(label):
	app.step()
	app.view.queue_redraw()
	app.queue_redraw()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://catalog_"+label+".png")
func run():
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.test_root="user://catalog_ui/cases/"
	app.load_sample("guns")
	var w=app.sim
	var d=w.s.field
	app.Cases.camp(w)
	app.Cases.structure(w,23,Vector2(188,-260))
	app.Cases.place(w,Vector2(-23,171))
	w.field.power_grid(0.)
	w.crowd.units.clear()
	w.field.arm()
	app.action("sector",1)
	await snap("arms")
	app.click_at(Vector2(946,244))
	check(d.weapon==9,"second page weapon")
	app.action("tab",1)
	app.field_ui.turn_page(1)
	await snap("mod")
	app.click_at(Vector2(924,263))
	await snap("brake")
	app.click_at(Vector2(924,335))
	check(d.mods[9][4] and d.scopes[9]==5,"mod + scope")
	app.action("tab",0)
	app.action("sector",1)
	app.action("slot_page",1)
	await snap("slots")
	app.click_at(Vector2(930,130))
	await snap("select")
	app.click_at(Vector2(1067,252))
	check(d.weapon==10 and d.slots[2]==10,"third slot")
	app.go("pack")
	app.field_ui.turn_page(1)
	await snap("pack")
	app.click_at(Vector2(1086,195))
	check(d.worn.get("feet","")=="boots","boots equipped")
	await snap("worn")
	app.go("garage")
	app.action("sector",1)
	await snap("garage")
	app.click_at(Vector2(1100,360))
	check(d.warehouse[4]==1,"deposit")
	await snap("deposit")
	app.click_at(Vector2(1190,360))
	check(d.warehouse[4]==0 and w.actor().bag[4]==6,"withdraw")
	app.action("extract")
	app.action("sector",1)
	d.forced_signal=1.
	await snap("pad")
	app.click_at(Vector2(1211,192))
	check(app.cargo[4]==1,"pad add")
	app.go("play")
	for i in [9,10,11]:
		w.field.equip(i)
		d.types[i]=3 if i!=11 else 0
		w.s.cd=0.
		w.field.shot(Vector2(300,0),false)
		await snap("gun"+str(i))
		app.step(40)
	app.open_lab()
	for layout in [0,1,2,3]:
		app.action("bench_layout",layout)
		app.action("bench_page",1)
		if layout==0: app.action("bench_type",3)
		for tick in 22: app.shooting.tick()
		check(app.shooting.sheet==1,"range pagination "+str(layout))
		await snap("range"+str(layout))
	app.close_lab()
	app.load_sample("shop")
	app.action("sector",1)
	await snap("store")
	app.click_at(Vector2(175,220))
	check(app.db.data.stock[4]==6,"shop buy")
	app.action("nextcity")
	app.action("items_page",1)
	await snap("prepare")
	app.click_at(Vector2(714,369))
	check(app.cargo[4]==1,"prepare add")
	print("CATALOG_UI failures ",errors)
	quit(errors)

