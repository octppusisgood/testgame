extends SceneTree
# Freeze simulation and compare the same facade with and without drops.
var app
var errors:=0
func _initialize(): call_deferred("run")
func capture()->Image:
	app.queue_redraw()
	app.view.queue_redraw()
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func changed(a:Image,b:Image,center:Vector2)->int:
	var n=0
	for y in range(int(center.y)-35,int(center.y)+14):
		for x in range(int(center.x)-38,int(center.x)+38):
			var d=a.get_pixel(x,y)-b.get_pixel(x,y)
			if absf(d.b)+absf(d.g)+absf(d.r)>.2: n+=1
	return n

func run():
	var path=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.profile_root="user://occlusion_preview/"+str(OS.get_process_id())
	app.load_mode("normal")
	app.action("enter")
	app.action("new")
	app.go("play")
	var w=app.sim
	var s=w.s
	w.crowd.units.clear()
	s.field.freeze=true
	w.note_time=0.
	s.time=1.
	s.tick=60
	var e=w.scenery[2]
	var corner=Vector2.ONE*(e.bounds.size.x*.5+35.)
	var rear=e.p-corner
	var front=e.p+corner
	s.player=e.p+w.ground(Vector2(-299.,5.))
	for i in 6: await capture()
	var hp=e.house.hp
	for test in 4:
		s.drops.clear()
		w.energy.reset()
		if test==2:
			for i in 101: w.rift.spawn(w,Vector2(-2500,-2500),0,false)
		if test==3: e.house.hp=0.
		var empty=await capture()
		for pos in [rear,front]:
			var d={"p":pos,"xp":6,"born":0.,"phase":2}
			if test==1: d.magnet=.93
			w.energy.add(s,d)
		var filled=await capture()
		var offset=Vector2(0,27 if test==1 else 0)
		var back=changed(empty,filled,w.screen(rear)-offset)
		var fore=changed(empty,filled,w.screen(front)-offset)
		print("OCCLUSION ",test," behind=",back," front=",fore)
		if (back>5 if test<3 else back<20) or fore<20: errors+=1
		filled.save_png(path+str(test)+".png")
	e.house.hp=hp
	print("OCCLUSION failures ",errors)
	quit(errors)

