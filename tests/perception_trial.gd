extends SceneTree
const Game=preload("res://coop/game.gd")
const Field=preload("res://senses/field.gd")
var app
var base:=""
var errors:=0
var count:=0
func _initialize():
	Engine.max_fps=66
	if not OS.get_cmdline_user_args().is_empty():base=OS.get_cmdline_user_args()[0].get_basename()
	call_deferred("run")
func send(code:int):
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	app._input(e)
	e.pressed=false
	app._input(e)
func ok(test:bool,why:String):
	count+=1
	if not test:
		errors+=1
		push_error("TRIAL "+why)
func snap(key:String):
	if base.is_empty():return
	if app.view.visible:app.view.animate(0.)
	for i in 5:
		app.queue_redraw()
		app.view.queue_redraw()
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(base+"_"+key+".png")
func light_probe()->float:
	if base.is_empty():return 0.
	var w=app.sim
	var pixel:Vector2=(w.screen(w.s.player+Vector2(213.,0.))+app.view.kick)*.5
	var tex:Image=app.view.lighting.lightmap.get_texture().get_image()
	return tex.get_pixelv(Vector2i(pixel.round())).get_luminance()

func advance(n:int):
	for j in n:
		var w=app.sim
		w.advance(1./60.,{"aim":w.iso(Vector2(280,0))-w.aim_offset})
		app.exercise.advance(app)
func run():
	app=Game.new()
	app.profile_root="user://test_trail_"+str(Time.get_ticks_usec())+"/profiles"
	root.add_child(app)
	app.pause_on_focus_loss=false
	app.view.muted=true
	app.set_physics_process(false)
	app.go("home")
	await snap("home")
	if not base.is_empty():
		var entries:Array=app.buttons.filter(func(b):return b[1] in ["desk","net_home","lab_start"])
		ok(entries.size()==3,"three launch buttons")
		for x in entries:
			for y in entries:
				if x[1]!=y[1]:ok(not x[0].intersects(y[0]),"entry collision")
	var original=app.sim
	var profile=app.db
	var data=profile.data.duplicate(true)
	send(KEY_F12)
	ok(app.exercise!=null and app.db!=profile and app.live_play(),"start from home")
	if not app.exercise:quit(1);return
	var drill=app.exercise
	var u:Dictionary=drill.test_subject
	advance(43)
	ok(u.mind==Field.OFF and drill.hour==0 and app.sim.night(),"night undetected")
	await snap("start")
	var unlit:=light_probe()
	var old_mute:bool=app.view.muted
	send(KEY_M)
	ok(old_mute!=app.view.muted,"local audio switch")
	send(KEY_M)
	ok(old_mute==app.view.muted,"restore audio setting")
	send(KEY_6)
	advance(28)
	ok(app.sim.actor().sense.torch and u.mind==Field.HUNT,"direct sight")
	await snap("alert")
	var clear:=light_probe()
	send(KEY_6)
	advance(23)
	ok(u.mind==Field.SWEEP,"search after light out")
	await snap("search")
	send(KEY_F7)
	send(KEY_6)
	advance(41)
	ok(drill.cover_on and drill.test_subject.mind==Field.OFF,"wall")
	await snap("wall")
	if not base.is_empty():
		var blocked:=light_probe()
		print("PROBE bare=",unlit," lit=",clear," screened=",blocked)
		ok(clear>unlit+.12,"flashlight ground response")
		ok(clear>blocked+.12,"wall cuts light")
	app.sim.s.field.aim=app.sim.iso(Vector2(250.,0.))
	app.action("cast_stone")
	advance(25)
	ok(app.sim.s.sensory.stones.size()==1 and app.sim.s.sensory.stones[0].hit,"decoy")
	await snap("stone")
	send(KEY_F4)
	send(KEY_F4)
	ok(app.sim.s.field.weather==2,"rain")
	send(KEY_F3)
	ok(not app.sim.night() and app.sim.s.field.weather==2,"day")
	send(KEY_F8)
	ok(not drill.rays,"hide guides")
	send(KEY_BRACKETLEFT)
	ok(drill.index==1,"previous creature")
	send(KEY_F2)
	ok(drill.index==1 and app.sim.s.sensory.stones.is_empty(),"reset")
	if base.is_empty():
		for j in 27:
			send(KEY_BRACKETRIGHT)
			advance(3)
			ok(drill.test_subject.species==(j+2)%27 and app.sim.crowd.units.size()==1,"real subject "+str(j))
	ok(app.save(true) and app.db._folder.is_empty(),"cannot overwrite")
	send(KEY_F1)
	ok(app.exercise==null and app.page=="home" and app.sim==original and app.db==profile and profile.data==data,"clean exit")
	app.queue_free()
	await process_frame
	print("SENSE_TRIAL checks=",count," failed=",errors)
	quit(1 if errors else 0)
