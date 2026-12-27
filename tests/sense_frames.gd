extends SceneTree
## Screen/viewport inspection for world light and the diegetic cues.
const Game=preload("res://coop/game.gd")
var app
var base:=""
var failures:=0
func _initialize():
	Engine.max_fps=72
	if not OS.get_cmdline_user_args().is_empty():base=OS.get_cmdline_user_args()[0].get_basename()
	call_deferred("run")

func snap(tag:String):
	var w=app.sim
	var s:Dictionary=w.s
	s.tick+=1
	w.senses.frame(w)
	app.view.animate(0.)
	var light=app.view.lighting
	for i in 5:
		app.queue_redraw()
		app.view.queue_redraw()
		await RenderingServer.frame_post_draw
	if base!="":
		root.get_texture().get_image().save_png(base+"_"+tag+".png")
		if light.shown:light.lightmap.get_texture().get_image().save_png(base+"_"+tag+"map.png")
	print("FRAME ",tag," fans=",light.fans.last_fans," clips=",light.fans.shadow_tests," roads=",w.senses.lights.roads.size()," tower=",w.senses.lights.beacons.size()," at=",w.senses.player_by_id[1].glow)
	if light.shown and light.fans.last_fans==0:failures+=1

func run():
	app=Game.new()
	app.profile_root="user://test_senses_"+str(Time.get_ticks_usec())+"/profiles"
	root.add_child(app)
	app.pause_on_focus_loss=false
	app.view.muted=true
	app.set_physics_process(false)
	app.go("home")
	var w=app.sim
	w.start(651,[0,1,2],[90,15,4,2])
	var s:Dictionary=w.s
	app.open_city()
	w.crowd.units.clear()
	s.player=Vector2(0,300)
	s.field.weather=0
	s.face=-PI*.23
	s.time=w.cfg.day*.31
	w.senses.personal(w.actor()).torch=false
	await snap("day")
	s.time=w.cfg.day*.595
	await snap("dusk")
	s.time=w.cfg.day*.76
	await snap("night")
	w.senses.toggle(w)
	await snap("hand")
	s.field.weather=2
	w.fx.emit("explosion",s.player+Vector2(-172,126),Vector2(130,1))
	w.fx.emit("shot",s.player,Vector2.RIGHT)
	await snap("rain")
	s.time+=1.5
	s.field.weather=0
	w.senses.toggle(w)
	for i in s.field.cars.size():
		var car:Dictionary=s.field.cars[i]
		if car.fly or car.hp<=0:continue
		s.field.riding=i
		s.player=car.p
		break
	await snap("car")
	s.field.riding=-1
	s.player=Vector2(0,300)
	for i in [0,11,10]:
		var spec:Array=w.cfg.builds[i]
		s.buildings.append({"kind":spec[0],"cost":int(spec[2]),"p":s.player+[Vector2(-151.,-20.),Vector2(-112.,97.),Vector2(55.,-65.)][s.buildings.size()],"hp":float(spec[3]),"max":float(spec[3]),"cd":0.,"id":s.next_id})
		s.next_id+=1
	s.field.fuel=120.
	w.field.power_grid(0.)
	await snap("camp")
	s.field.weather=0
	w.senses.personal(w.actor()).torch=false
	s.time+=1.
	for j in w.City.BRIDGES.size():
		s.player=Vector2(w.City.MID,w.City.BRIDGES[j][0])
		await snap("bridge"+str(j))
		if not app.view.district.rails.has(j):failures+=1
	print("BRIDGES built=",app.view.district.rails.size()," failures=",failures)
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)
