extends SceneTree
## Exercise the same picker, inputs, actual projectile effects and archive
## boundaries as a player switching between a trial and an existing save.
const Game=preload("res://coop/game.gd")
const Team=preload("res://hero/roster.gd")
const Shots=preload("res://ballistics.gd")
var app
var base:=""
var checks:=0
var errors:=0
func _initialize():
	Engine.max_fps=72
	if not OS.get_cmdline_user_args().is_empty():base=OS.get_cmdline_user_args()[0].get_basename()
	call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		push_error("Drill: "+label)
func snap(key:String):
	if base.is_empty():return
	for j in 4:
		app.queue_redraw()
		if app.view.visible:app.view.queue_redraw()
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(base+"_"+key+".png")
func keypress(code:int):
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	app._input(e)
	e.pressed=false
	app._input(e)

func target(w,u:Dictionary,count:=1):
	var s:Dictionary=w.s
	s.field.rounds.clear()
	w.field.shot(w.iso(u.p-s.player),false)
	var q:Dictionary=s.field.rounds[0]
	for k in count:Shots.damage(w,q,u,s.player.distance_to(u.p))
	s.field.rounds.clear()

func run():
	app=Game.new()
	app.profile_root="user://test_agent_drill_"+str(Time.get_ticks_usec())+"/profiles"
	root.add_child(app)
	app.pause_on_focus_loss=false
	app.view.muted=true
	app.set_physics_process(false)
	app.go("home")
	app.action("enter")
	var real=app.db
	var outside=app.sim
	var picks=app.chosen.duplicate()
	var cargo=app.cargo.duplicate()
	var pref=app.selected_agent.duplicate()
	app.dossier.open()
	for j in 6:
		var id:String=Team.IDS[j]
		keypress(KEY_1+j)
		app.dossier.press("look",1)
		app.dossier.press("stage",(j+1)%5)
		keypress(KEY_P)
		var w=app.sim
		var s:Dictionary=w.s
		check(app.exercise!=null and app.live_play() and app.db!=real and app.db._folder.is_empty(),"disposable scene "+id)
		if app.exercise==null:quit(3);return
		check(Team.tag(w.actor())==id and w.actor().agent_suit and w.field.gun().owner==id,"issued "+id)
		check(w.field.phase(s.field.weapon)==(j+1)%5,"imprint "+id)
		check(s.field.safe and s.field.freeze and w.crowd.units.size()==6,"safe start "+id)
		app._physics_process(1./60.)
		s.face=-PI*.25
		await snap(id)
		if j==2:
			keypress(KEY_P)
			check(app.page=="pause","pause")
			await snap("pause")
			keypress(KEY_P)
			check(app.page=="play","continue")
		keypress(KEY_5)
		check(w.actor().duty.cast>=0.,id+" cast "+w.note)
		match id:
			"sparrow":
				s.player+=Vector2(62,0)
				s.time+=.5
				keypress(KEY_5)
			"flare":target(w,w.crowd.units[2])
			"rue":
				keypress(KEY_Z)
				for frame in 128:app._physics_process(1./60.)
				check(s.field.members[0].hp>35,"ally healed")
			"ratchet":
				keypress(KEY_Z)
				check(s.field.cars.back().hp>35. and w.actor().duty.stock==0,"repair consumes spare parts")
				s.face=-PI*.25
				w.field.shot(w.iso(w.crowd.units[2].p-s.player),false)
			"polaris":
				keypress(KEY_Z)
				w.field.shot(w.iso(w.crowd.units[2].p-s.player),false)
				for frame in 35:app._physics_process(1./60.)
			"echo":
				keypress(KEY_Z)
				keypress(KEY_TAB)
		app._physics_process(1./60.)
		check(app.exercise.passed,"%s checked action hp=%s kills=%s status=%s"%[id,s.hp,s.kills,w.note])
		await snap(id+"_done")
		app.save(true)
		keypress(KEY_F5)
		keypress(KEY_F2)
		check(app.live_play() and w!=app.sim and not app.exercise.passed and app.sim.actor().duty.ready==0.,id+" reset")
		keypress(KEY_F1)
		check(app.page=="operatives" and app.dossier.row.id==id and app.dossier.ops and app.exercise==null,id+" return")
		check(real==app.db and outside==app.sim and picks==app.chosen and cargo==app.cargo and pref==app.selected_agent,id+" original state intact")
	keypress(KEY_ESCAPE)
	check(app.page=="prepare","prepared page returned")
	app.action("new")
	check(app.live_play(),"start original")
	app.action("home")
	var file=app.db._folder.path_join("campaign.dat")
	var before=FileAccess.get_sha256(file)
	var record=app.db.data.duplicate(true)
	keypress(KEY_H)
	keypress(KEY_3)
	app.dossier.press("kind",3)
	app.dossier.press("stage",4)
	keypress(KEY_P)
	check(app.exercise!=null and app.sim.actor().agent_id=="rue" and app.sim.field.phase(app.sim.s.field.weapon)==4,"suspended trial")
	app.sim.s.tick=1799
	app._physics_process(1./60.)
	keypress(KEY_F5)
	keypress(KEY_ESCAPE)
	check(app.page=="operatives" and app.dossier.kind==3 and app.dossier.stage==4,"resume same gun display")
	keypress(KEY_ENTER)
	check(app.page=="home" and before!="" and before==FileAccess.get_sha256(file) and record==app.db.data,"suspended active slot untouched")
	app.action("enter")
	check(app.live_play() and Team.tag(app.sim.actor())==Team.tag(pref) and app.sim.field.gun().owner==Team.tag(pref),"resume old actor")
	print("OPERATIVE_TRIAL ",checks," checks ",errors," errors")
	quit(int(errors>0))

