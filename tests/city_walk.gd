extends SceneTree
var app
var w
var fails:=0
func _initialize():
	call_deferred("run")

func check(good:bool,what:String):
	if not good: fails+=1; push_error(what)

func frame(key:String):
	app.view.queue_redraw()
	app.queue_redraw()
	for i in 2: await RenderingServer.frame_post_draw
	if key!="":
		check(root.get_texture().get_image().save_png("user://city_"+key+".png")==OK,"save "+key)

func run():
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.set_process(false)
	await RenderingServer.frame_post_draw
	app.action("city_demo")
	w=app.sim
	var f=w.field
	var t=app.tour
	var d=w.s.field
	check(d.get("city_demo",false),"start")
	app.point(Vector2(784,263))
	app.step(3)
	app.field_ui.toast("")
	await frame("walk")
	app.press_key(KEY_F10)
	var data={}
	for i in range(6):
		if i: app.press_key(KEY_F5)
		app.step(2)
		var h=w.scenery[2].house
		var stage=5 if h.claimed else t.Damage.state(h)
		check(i==stage,"health "+str(i))
		check(w.blocked(h.p)==(i!=4),"collision "+str(i))
		# Keep the shot through the hospital clear of the parked ambulance.
		check(w.clear_line(h.p-Vector2(0,255),h.p+Vector2(0,192))==(i==4),"ray "+str(i))
		check(not w.clear_line(h.p-Vector2(338,0),h.p+Vector2(192,0)),"ambulance still shields "+str(i))
		app.field_ui.toast("")
		if i==4: app.step(73)
		await frame("state"+str(i))
		data[i]=w.snapshot() if w.has_method("snapshot") else {}
		print(i," ",h.title," ",stage," ",h.hp)
	f.damage_house(w.scenery[2].house,670.)
	check(w.core().hp==330. and w.scenery[2].house.claimed,"claimed hit")
	await frame("held")
	f.damage_house(w.scenery[2].house,340.)
	check(w.core().is_empty() and not w.blocked(w.scenery[2].p),"claimed collapse")
	for i in w.scenery.size():
		t.building_index=i
		t.visit_house(app,0)
		check(not w.blocked(w.s.player),"arrival "+str(i))
		var id=t.closest(w)
		check(id==i,"tour ID "+str(i)+" selects "+str(id))
		if id!=i: continue
		var h=w.scenery[i].house
		for state in [0,1,2,3,4,5,0]:
			t.change_state(app,state)
			check(w.blocked(h.p)==(state!=4),"building %d at %d"%[i,state])
			check(h.claimed==(state==5),"ownership")
			check(t.Damage.state(h)==(state if state!=5 else 0),"stage %d %d"%[i,state])
	for i in t.STOPS.size():
		t.visit(app,i)
		app.step(1)
		var at=Vector2(t.STOPS[i][1],t.STOPS[i][2])
		check(w.s.player.distance_to(at)<10 and not w.blocked(w.s.player),"stop "+str(i))
		app.field_ui.toast("")
		await frame("tour"+str(i))
	print("TOUR ",t.STOPS.size()," presets, ",w.scenery.size()," buildings x 6 states. Failures ",fails)
	app.queue_free()
	await process_frame
	quit(fails)
