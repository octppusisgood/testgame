extends SceneTree
const Game=preload("res://coop/game.gd")
const R=preload("res://hero/roster.gd")
var app
var base:=""
var checks:=0
var errors:=0
var index:=0
func _initialize():
	Engine.max_fps=80
	if not OS.get_cmdline_user_args().is_empty():base=OS.get_cmdline_user_args()[0].get_basename()
	call_deferred("run")

func check(ok:bool,why:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(why)
func snap(key:="",frames:=2):
	for i in frames:
		app.queue_redraw()
		if app.view.visible:app.view.queue_redraw()
		await RenderingServer.frame_post_draw
	if not base.is_empty() and key!="":root.get_texture().get_image().save_png(base+"_"+key+".png")
func press(code:int):
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	app._input(e)
	e.pressed=false
	app._input(e)
	await snap()
func tap(id:String,value:=-1):
	for button in app.buttons:
		if button[1]==id and (value==-1 or button[2]==value):
			var e:=InputEventMouseButton.new()
			e.position=button[0].get_center()
			e.button_index=MOUSE_BUTTON_LEFT
			e.pressed=true
			app._input(e)
			e.pressed=false
			app._input(e)
			await snap()
			check(true,"")
			return
	check(false,id+"/"+str(value)+" missing from "+app.page)

func run():
	var folder="user://agent_ui_"+str(Time.get_ticks_usec())
	app=Game.new()
	app.profile_root=folder+"/profiles"
	app.online_root=folder+"/coop"
	root.add_child(app)
	app.pause_on_focus_loss=false
	app.selected_agent=R.chosen("sparrow",false)
	app.go("home")
	await snap("home")
	await tap("operators")
	check(app.page=="operatives","entry")
	await snap("main")
	await tap("agent_look",1)
	await tap("agent_pick",3)
	await snap("suit")
	await tap("agent_record",1)
	await snap("bio")
	await tap("agent_record",2)
	await snap("squad")
	await tap("agent_partner")
	check(app.dossier.row.id=="polaris" and app.dossier.detail==2,"partner link")
	await tap("agent_partner")
	check(app.dossier.row.id=="ratchet","return pairing")
	await tap("agent_record",0)
	await tap("agent_kind",1)
	await snap("rig")
	for j in 6:
		await tap("agent_pick",j)
		check(app.dossier.actor and app.dossier.actor.operator_id==R.IDS[j],"change rig")
		if j==4:await snap("captain")
		await tap("agent_stance",j%4)
	await tap("agent_kind",2)
	await snap("face")
	await tap("agent_kind",3)
	await tap("agent_stage",4)
	await snap("gun")
	await press(KEY_TAB)
	await press(KEY_3)
	await snap("medic")
	await press(KEY_ENTER)
	check(app.page=="prepare" and app.selected_agent.agent_id=="rue","apply")
	await snap("start")
	await press(KEY_H)
	await tap("agent_pick",5)
	await tap("agent_look",1)
	await tap("agent_ok")
	await tap("new")
	check(app.page=="play","start")
	if app.page!="play":quit(3);return
	check(app.sim.actor().agent_id=="echo" and app.sim.actor().agent_suit,"field agent")
	check(app.sim.field.gun().key=="fa_echo","assigned weapon")
	await snap("game",8)
	await press(KEY_F6)
	check(not app.view.use_rig and app.view.flat.key.ends_with("flat_echo_ops.meshbin") and app.view.sheets.size()==6,"field 2D selected")
	await snap("game_flat")
	await press(KEY_F6)
	check(app.view.use_rig and app.view.rig.operator_id=="echo" and app.view.rig.uniform and app.view.flat.frames.is_empty(),"field 3D and release")
	await press(KEY_5)
	check(app.sim.actor().duty.ready>app.sim.s.time,"special action")
	await snap("cast",16)
	await press(KEY_TAB)
	await snap("map")
	await press(KEY_TAB)
	await press(KEY_K)
	await snap("kit")
	await tap("tab",1)
	check(app.tab==1 and app.sim.field.is_tool(app.sim.s.field.slots[app.edit_slot]),"tool instructions")
	await snap("arms")
	await press(KEY_K)
	app.action("home")
	await snap("save")
	await press(KEY_H)
	await tap("agent_pick",1)
	await tap("agent_ok")
	await tap("enter")
	check(app.page=="play" and app.sim.actor().agent_id=="echo" and app.sim.actor().agent_suit,"continued same run")
	check(app.sim.actor().duty.ready>app.sim.s.time,"cooldown")
	app.action("home")
	await snap()
	await tap("net_home")
	app.link.local_only=true
	app.lobby.addresses=["192.168.1.23"]
	app.lobby.port.text=str(randi_range(31111,44770))
	app.lobby.nick.text="作战组"
	await snap("net")
	await tap("net_operators")
	await tap("agent_pick",4)
	await tap("agent_ok")
	await tap("net_go")
	check(app.link.phase=="room" and app.link.room[1].agent_id=="polaris","host preference")
	await tap("net_operators")
	await tap("agent_pick",1)
	await tap("agent_ok")
	await snap("room")
	await tap("net_begin")
	check(app.link.phase=="run" and app.sim.actor().agent_id=="flare","change in lobby")
	await snap("multi",6)
	app.close_party()
	await snap()
	print("AGENT_UI ",checks," checks ",errors," errors")
	quit(1 if errors else 0)

