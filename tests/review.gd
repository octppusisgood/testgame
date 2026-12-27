extends SceneTree
var app
var failures=0
var cases=0
var shots=0
func _initialize():
	call_deferred("run")
func check(ok:bool,title:String):
	if not ok:
		failures+=1
		push_error("Failed "+title)
func draw(name=""):
	app.queue_redraw()
	app.view.queue_redraw()
	await RenderingServer.frame_post_draw
	if name!="":
		shots+=1
		root.get_texture().get_image().save_png("user://screen_"+name+".png")
func run():
	app=preload("res://check.gd").new()
	app.test_root="user://regression/"
	app.profile_root="user://regression/test"
	app.pause_on_focus_loss=false
	root.add_child(app)
	app.set_physics_process(false)
	app.view.muted=true
	await draw()
	await draw("desk")
	app.action("legacy")
	await draw("legacy")
	app.finder.text="399"
	app.filter_legacy("399")
	check(app.subset.size()==1 and app.note_id()=="classic_399","classic search")
	await draw("search399")
	app.action("related",55)
	check(app.page=="desk" and app.entry()[0]=="optics","classic link")
	app.finder.text=""
	app.filter_legacy("")
	var sheet=FileAccess.open("user://功能清单.csv",FileAccess.WRITE)
	sheet.store_string("\ufeff")
	sheet.store_csv_line(["编号","分组","场景","操作步骤","预期现象","验收结论","备注","场景 ID"])
	for g in app.Cases.GROUPS.size():
		for k in 6:
			app.go("desk")
			app.action("group",g)
			app.action("case",k)
			var id=app.entry()[0]
			var item=app.entry()
			sheet.store_csv_line([str(cases+1),app.Cases.GROUPS[g],item[1],item[2],item[3],"未测","",id])
			app.action("start_case")
			check(app.running==id and app.page!="error",id)
			if app.page=="store":
				await draw(id)
				app.action("nextcity")
				await draw("prepare")
				app.action("new")
			if app.page!="play": await draw(id)
			check(app.view.visible,id+" running")
			app.go("play")
			for n in 13: app._physics_process(1./60)
			await draw(id+"_play" if id in ["cars","swarm","tiers","boss","hide","walk","power","gunsentry","guns","loot","ammo","bag","frag","dodge","search","mod"] else "")
			if id in ["search","evict"]:
				var h=app.sim.s.field.houses[0]
				h.citizens=0
				app.sim.field.house_action(0,4)
				await draw(id+"_claimed")
			if id=="save":
				for section in app.PANELS.keys():
					if section=="store":continue
					app.go(section)
					await draw(section)
					if section=="mut":
						for t in 7:
							app.tab=t
							await draw()
					if section in ["tools","build","garage"]:
						for t in range(1,2 if section=="garage" else 3):
							app.tab=t
							await draw(section+str(t))
				for p in ["pack","map","camp","pause","pad","skill"]:
					app.change(p)
					await draw(p)
			cases+=1
			print("opened ",id)
	sheet.close()
	print("review cases ",cases," screenshots ",shots," failures ",failures)
	quit(failures)
