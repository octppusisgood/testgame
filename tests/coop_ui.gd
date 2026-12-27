extends SceneTree
const Game=preload("res://coop/game.gd")
const Session=preload("res://coop/session.gd")
const Orders=preload("res://coop/orders.gd")
var app
var guests:=[]
var count:=0
var errors:=0
var base:=""
var t0:=0
var folder:=""
func _initialize():
	Engine.max_fps=72
	if not OS.get_cmdline_user_args().is_empty():base=OS.get_cmdline_user_args()[0].get_basename()
	folder="user://coop_ui_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
	call_deferred("demo")
func check(ok:bool,why:String):
	count+=1
	if not ok:
		errors+=1
		push_error(why)
func snap(tag:=""):
	app.queue_redraw()
	if app.view.visible:app.view.queue_redraw()
	await RenderingServer.frame_post_draw
	if base!="" and tag!="":
		root.get_texture().get_image().save_png(base+("_"+tag if tag!="game" else "")+".png")
func _process(_dt):
	for guest in guests:guest.poll()
	return false
func _physics_process(_dt):
	for guest in guests:
		if guest.phase=="run":
			var ct:int=guest.world.s.tick
			var dir=Vector2.from_angle(guest.party_id*PI*.5)
			guest.step({"aim":dir*166.,"move":dir if ct<21 else Vector2.ZERO,"fire":ct>=15 and ct<100})
	return false
func hit(key:String,n:=-99):
	for row in app.buttons:
		if row[1]==key and (row[2]==n or n==-99):
			var click:=InputEventMouseButton.new()
			click.position=row[0].get_center()
			click.pressed=true
			click.button_index=MOUSE_BUTTON_LEFT
			app._input(click)
			click.pressed=false
			app._input(click)
			await snap()
			check(true,key)
			return
	check(false,"missing "+key+" "+str(n)+" on "+app.page)
func key(code:int):
	var input:=InputEventKey.new()
	input.keycode=code
	input.pressed=true
	app._input(input)
	input.pressed=false
	app._input(input)
	await snap()
func demo():
	app=Game.new()
	app.profile_root=folder.path_join("profiles")
	app.online_root=folder.path_join("coop")
	root.add_child(app)
	app.pause_on_focus_loss=false
	await snap("main")
	await hit("net_home")
	if not app.lobby:quit(4);return
	app.lobby.nick.text="南风"
	app.lobby.addresses=["192.168.1.23"]
	app.link.local_only=true
	app.lobby.port.text=str(randi_range(31300,44440))
	app.lobby.code.text="4186"
	await snap("setup")
	await hit("net_tab",1)
	app.lobby.ip.text="127.0.0.1"
	await snap("join")
	await hit("net_tab",0)
	await hit("net_go")
	var host=app.link
	check(host.phase=="room","host")
	for name in ["冰河","萤火","风铃","守夜人"]:
		var guest=Session.new()
		guests.append(guest)
		guest.join("127.0.0.1",name,host.port,"4186")
	for frame in 81:
		await process_frame
		if host.count()==5 and guests.all(func(g):return g.phase=="room"):break
	check(host.count()==5,"five attending")
	for guest in guests:guest.ready(true)
	guests[1].say("我先去找补给。")
	host.say("营地见，留意西桥。")
	for i in 38:
		await process_frame
		if host.can_start() and host.messages.size()==2:break
	await snap("room")
	await hit("net_stock")
	await snap("stock")
	await hit("net_stock")
	await hit("net_begin")
	if host.phase!="run":quit(2);return
	check(app.page=="play","play")
	app.testing_online=true
	app.forced_cmd={"aim":Vector2(226,-52),"fire":true}
	for i in 100:
		await process_frame
		if host.world.s.tick>=49:break
	await snap("game")
	check(app.view.allies.rigs.size()==4,"4 rendered avatars")
	await key(KEY_F11)
	await snap("panel")
	await hit("net_panel")
	app.testing_online=false
	await key(KEY_K)
	await snap("arms")
	await key(KEY_ESCAPE)
	await key(KEY_TAB)
	await snap("map")
	await key(KEY_ESCAPE)
	await key(KEY_ENTER)
	check(app.lobby.chat,"in chat")
	app.lobby.submit_message("准备进攻。")
	await key(KEY_4)
	await key(KEY_Q)
	for i in 20:await process_frame
	check(app.sim.s.field.weapon==0,"switching")
	await key(KEY_F5)
	check(host.office.stamp>0 and not host.save_failed,"save")
	await key(KEY_F11)
	await hit("net_confirm")
	await hit("net_leave")
	check(app.page=="radio" and host.phase=="offline","exit")
	await snap("resume")
	await hit("net_go")
	check(host.resuming and host.room.size()==5,"reopening")
	for i in 5:await process_frame
	for guest in guests:
		guest.join("127.0.0.1",guest.nickname,host.port,"4186")
	for i in 60:
		await process_frame
		if host.count()==5 and guests.all(func(g):return g.phase=="room"):break
	for guest in guests:guest.ready(true)
	for i in 40:
		await process_frame
		if host.can_start():break
	await snap()
	await hit("net_begin")
	if host.phase!="run":quit(3);return
	check(host.world.s.tick>=49 and host.count()==5,"resume")
	for i in 18:await process_frame
	host.world.s.portal.hp=0
	for i in 20:
		await process_frame
		if guests.all(func(g):return g.phase=="result"):break
	check(host.phase=="result" and guests.all(func(g):return g.phase=="result"),"victory")
	await snap("outcome")
	await hit("net_next")
	check(host.phase=="room" and not host.resuming,"lobby again")
	await hit("net_leave")
	for g in guests:
		if g.peer:g.stop()
	await hit("net_back")
	check(app.page=="home","solo safe")
	print("COOP UI ",count," checks ",errors," failures")
	quit(int(errors>0))
