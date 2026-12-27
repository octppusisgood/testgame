extends "res://tests/audit_base.gd"
var app
var failures=0
var checks=0
func _initialize():
	call_deferred("run")

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func press(code):
	var ev=InputEventKey.new()
	ev.keycode=code
	ev.pressed=true
	app._input(ev)

func run():
	app=preload("res://main.gd").new()
	app.profile_root="user://session_checks/"+str(Time.get_ticks_usec())
	root.add_child(app)
	app.set_physics_process(false)
	app.view.muted=true
	check(app.page=="home","boot")
	check(app.view.use_rig and app.view.rig!=null,"default articulated character")
	press(KEY_ENTER)
	check(app.page=="prepare","prepare")
	press(KEY_ENTER)
	check(app.page=="play","play")
	press(KEY_F6)
	check(not app.view.use_rig and app.view.sheets.size()==6,"2D fallback")
	press(KEY_F6)
	check(app.view.use_rig,"switch back to 3D")
	press(KEY_E)
	check(app.sim.actor().bag[0]==90,"loot")
	press(KEY_X)
	app.action("place",0)
	check(app.view.placing==0,"placement")
	check(app.sim.build(0,Vector2(-130,300)),"built")
	press(KEY_ESCAPE)
	press(KEY_F5)
	press(KEY_ESCAPE)
	check(app.page=="pause","pause")
	app.action("home")
	check(app.page=="home" and app.db.data.active.state.buildings.size()==1,"suspend")
	app.action("enter")
	check(app.sim.core().hp>0,"resume")
	press(KEY_T)
	app.action("plus",1)
	app.action("launch")
	check(not app.sim.s.pad.is_empty(),"pad")
	for i in 1810: app._physics_process(1.0/60)
	check(app.page=="result" and app.db.data.pending.outcome=="extract","result")
	app.action("settle")
	check(app.db.data.stock==app.sim.Catalog.goods(app.sim.cfg,[0,1]),"storage")
	app.action("mode",1)
	check(app.db.data.stock==app.sim.Catalog.goods(app.sim.cfg) and app.db.data.unlocked.size()==4,"hardcore isolation")
	press(KEY_ENTER)
	press(KEY_ENTER)
	app.sim.s.hp=0
	app._physics_process(1.0/60)
	check(app.page=="fallen" and app.db.data.active.is_empty() and app.db.data.pending.outcome=="dead","death sealed before fall")
	for j in 90:app._physics_process(1./60.)
	check(app.page=="result" and app.db.data.active.is_empty(),"defeat")
	app.action("settle")
	app.action("mode",0)
	check(app.db.data.stock==app.sim.Catalog.goods(app.sim.cfg,[0,1]) and 5 in app.db.data.unlocked,"return")
	press(KEY_ENTER)
	app.action("plus",1)
	press(KEY_ENTER)
	check(app.sim.actor().bag[1]==1 and app.db.data.stock[1]==0,"transfer")
	app.sim.s.player=app.sim.gate+Vector2(0,355)
	app.sim.actor().bag[0]+=180
	# The airfield is a defended late-game target. Exercise the full portal
	# with a legal upgraded loadout, live guards and continuous lateral fire.
	app.sim.s.field.armor=100.
	app.sim.s.field.level[app.sim.s.field.weapon]=5
	for i in 780:
		var tangent=app.sim.iso((app.sim.s.player-app.sim.gate).rotated(PI*.54)).normalized()
		app.sim.advance(1.0/60,{"move":tangent,"fire":true,"aim":app.sim.iso(app.sim.gate-app.sim.s.player)-app.sim.aim_offset})
	check(app.sim.s.outcome=="gate" and app.sim.s.portal.hp<=0 and app.sim.core().is_empty(),"airfield assault")
	app.end_run()
	app.action("settle")
	check(app.db.data.awards==1,"win")
	print("session checks ",checks," errors ",failures)
	quit(failures)
