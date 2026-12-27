extends SceneTree
const Driver=preload("res://tests/field_driver.gd")
const World=preload("res://world.gd")
var errors=0
var checks=0
func check(ok:bool,description:String):
	checks+=1
	if ok: return
	errors+=1
	printerr("HANDS ",description)
func _initialize(): call_deferred("run")
func run():
	var app=Driver.new()
	root.add_child(app)
	app.profile_root="user://hands_test/"+str(OS.get_process_id())
	app.load_mode("normal")
	app.action("enter")
	app.action("new")
	var w=app.sim
	var s=w.s
	var d=s.field
	w.crowd.units.clear()
	var initial=[d.weapon,s.ammo,d.clip.duplicate(),d.mods.duplicate(true)]
	app.point(Vector2(825,359))
	app.press_key(KEY_3)
	app.step(18)
	check(d.unarmed,"toggle")
	check(not w.field.special() and not w.field.swap_ammo(),"no weapon abilities")
	app.pressed_keys=[KEY_R]
	app.step(3)
	check(s["reload"]==0.,"reload blocked")
	app.pressed_keys=[]
	var dir=w.ground(Vector2.RIGHT).normalized()
	w.rift.spawn(w,s.player+dir*56.,0,false)
	var u=w.crowd.units.back()
	var hp=u.hp
	d.freeze=true
	app.pressed_mouse=[MOUSE_BUTTON_LEFT]
	app.step()
	app.pressed_mouse=[]
	check(d.fist_pending and u.hp==hp and d.rounds.is_empty(),"windup")
	var snap=w.snapshot()
	var loaded=World.new()
	loaded.restore(snap)
	check(loaded.s.field.unarmed and loaded.s.field.fist_pending,"save in windup")
	for tick in 20: loaded.advance(1./60.,{})
	app.step(20)
	check(u.hp<hp and u.hp==loaded.crowd.units.back().hp,"one hit on load")
	var hand=d.fist_side
	var after=u.hp
	app.pressed_keys=[KEY_F]
	app.step(13)
	app.pressed_keys=[]
	check(d.fist_side==-hand and u.hp<after and d.melee==0.,"other fist")
	check([d.weapon,s.ammo,d.clip,d.mods]==initial,"ammo and equipment")
	app.step(23)
	after=u.hp
	w.blocks.append(Rect2(s.player+dir*28.-Vector2.ONE*3.,Vector2.ONE*6.))
	app.pressed_keys=[KEY_F]
	app.step(11)
	app.pressed_keys=[]
	check(u.hp==after,"cover")
	w.blocks.pop_back()
	app.step(23)
	app.pressed_keys=[KEY_F]
	app.step(1)
	app.pressed_keys=[]
	app.press_key(KEY_3)
	app.step(20)
	check(not d.unarmed and not d.fist_pending and u.hp==after,"cancel on draw")
	app.press_key(KEY_3)
	app.press_key(KEY_Q)
	check(not d.unarmed and d.weapon!=initial[0],"Q equips")
	var previous=w.snapshot()
	for key in ["unarmed","stow_at","fist_at","fist_side","fist_dir","fist_pending"]: previous.state.field.erase(key)
	loaded.restore(previous)
	check(not loaded.s.field.unarmed,"old save")
	app.press_key(KEY_3)
	app.press_key(KEY_F5)
	app.action("home")
	app.action("enter")
	check(app.sim.s.field.unarmed,"profile save")
	print("HANDS ",checks," checks ",errors," failures")
	quit(int(errors!=0))
