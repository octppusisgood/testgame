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
	if label!="" and not OS.get_cmdline_user_args().is_empty():
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_basename()+"_"+label+".png")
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
	d.free=false
	d.parts=9
	d.armor=0.
	w.s.hp=22.
	var a=w.actor()
	var items=c.index.items
	a.bag.fill(0)
	d.warehouse.fill(0)
	for item in ["gauze","salve","field_meal","gel","fabric","resin","powder","metal_scrap","helmet","weave","wood","wire","board","alcohol"]:a.bag[items[item]]=2
	app.Cases.stations(w)
	app.Cases.structure(w,3,Vector2(100,80))
	f.power_grid(0.)
	app.go("pack")
	app.stock_only=true
	await snap()
	await hit("stock_group",1)
	await hit("use",items.salve)
	app.point(Vector2(932,187))
	await snap("heal")
	check(a.bag[items.salve]==1 and not button("use",items.gauze).has_area(),"cooldown")
	await hit("stock_group",2)
	check(app.field_ui.item_ids().has(items.fabric),"materials")
	app.point(Vector2(946,315))
	await snap("materials")
	await hit("recipe_material",items.metal_scrap)
	check(app.page=="industry" and button("order_make",c.index.recipes.make_alloy).has_area(),"source to recipe")
	app.point(button("order_make",c.index.recipes.make_alloy).get_center())
	await snap("recipe")
	await hit("order_make",c.index.recipes.make_alloy)
	check(d.orders.size()==1,"queued")
	await hit("recipe_filter")
	await hit("recipe_page",1)
	app.point(Vector2(972,238))
	await snap("order")
	await hit("recipe_filter")
	check(app.recipe_filter==c.plans[0][0] and app.recipe_page==0,"workstation filter")
	app.go("garage")
	await snap()
	await hit("deposit_all")
	await snap("storage")
	check(d.warehouse[items.fabric]==2 and a.bag[items.wood]==2,"bulk")
	app.go("pack")
	await snap()
	await hit("stock_group",1)
	await hit("stock_group",2)
	await hit("stock_group",3)
	await hit("use",items.helmet)
	await hit("recycle",items.helmet)
	await snap("gear")
	check(a.bag[items.helmet]==1,"confirm dismantle")
	await hit("recycle",items.helmet)
	check(a.bag[items.helmet]==0 and not d.worn.is_empty(),"spare only")
	app.go("arms")
	app.tab=0
	var night=c.index.weapons.night_array
	var base=c.index.weapons.tide_pin
	for j in [night,base]:d.guns.erase(j)
	d.parts=50
	for j in c.arm_inputs[night]:a.bag[j]=c.arm_inputs[night][j]
	app.action("sector",int(night/9))
	await snap()
	app.point(button("assign",night).get_center())
	await snap("weapon")
	await hit("assign",night)
	check(night not in d.guns and d.parts==50,"confirm exotic")
	await hit("assign",night)
	check(d.weapon==night and d.parts==50-c.guns[night].cost,"parts + components")
	app.action("sector",int(base/9))
	await snap()
	await hit("assign",base)
	check(d.weapon==base and d.parts==50-c.guns[night].cost-c.guns[base].cost,"simple craft")
	print("SUPPLY_UI ",total-errors,"/",total)
	app.free()
	quit(int(errors>0))
