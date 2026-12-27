extends "res://check.gd"
## The local game still uses its existing update, controls and save path.
## In a network world the room owns the clock and the save transaction.
const Session=preload("res://coop/session.gd")
const Office=preload("res://coop/office.gd")
const Lobby=preload("res://coop/lobby.gd")
const SquadInput=preload("res://coop/inputs.gd")
var link
var lobby
var focus_lost:=false
var online_root:="user://coop"
var remembered_focus:=true
var in_room:=false
var testing_online:=false
var forced_cmd:Dictionary={}
var exercise
var dossier=preload("res://ui/operatives.gd").new()

func _ready():
	var args:=OS.get_cmdline_user_args()
	var audit:bool=args.size()>=4 and args[0]=="--verify-five" and get_parent()==get_tree().root
	if audit:
		online_root="user://coop_audit/"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
		profile_root=online_root.path_join("solo")
	dossier.attach(self)
	super._ready()
	if not is_instance_valid(view) or not memo:return
	if audit:
		add_child(load("res://tests/audit_online.gd").new())
		return
	if "--sense-demo" in args and page in ["home","desk"]:
		sense_lab()
		return
	if "--squad-range" in args and page in ["desk","home"]:
		open_lab()
		action("bench_team")
		return
	if "--operators" in args and page in ["home","desk"]:
		if page=="desk":go("home")
		dossier.open()
	if "--coop" in args and page in ["home","desk"] and not (capture or preview or bench_mode):open_network()

func sense_lab():
	if exercise or in_room or page not in ["home","desk"]:return
	if page=="desk":go("home")
	exercise=preload("res://senses/trial.gd").new()
	exercise.begin(self,selected_agent,0)

func home():
	super.home()
	var enlisted:Dictionary=selected_agent
	var suspended:bool=not db.data.active.is_empty()
	if suspended:enlisted=db.data.active.state.players[1]
	var callout:Dictionary=Agents.read(Agents.tag(enlisted))
	var c:=Color(callout.color)
	var block:=Rect2(515,508,533,91)
	var hot:=block.has_point(get_local_mouse_position())
	rect(515,508,533,91,Color("163b46ef") if hot else Color("081b28ed"))
	buttons.append([block,"operators",0])
	var portrait:Texture2D=agent_photo(enlisted)
	preload("res://hero/identity.gd").portrait(self,portrait,Agents.IDS.find(callout.id),Rect2(515,508,104,91),true)
	rect(515,508,4,91,c)
	txt(640,544,callout.call+"    /    "+callout.role,21,c,true)
	txt(640,575,("当前战局  ·  " if suspended else "出战  ·  ")+(callout.suit if Agents.outfit(enlisted) else callout.outfit)+"  ·  "+callout.weapon.name,15,PALE)
	txt(892,552,"选择干员  H  →" if not suspended else "下局选人  H  →",17,MINT,true)
	if hot:draw_rect(block,c,false,1.5)
	btn(680,612,155,53,"F12   警戒试验","lab_start")
	btn(845,612,203,53,"F11   联机   /   1–5 人","net_home",0,true)

var cover_photo:Texture2D
var cover_path:=""
func agent_photo(who:Dictionary)->Texture2D:
	var path:=Agents.path(Agents.tag(who),Agents.outfit(who))
	if not cover_photo or path!=cover_path:
		cover_path=path
		cover_photo=load(path)
	return cover_photo

func transfer_menu():
	super.transfer_menu()
	if page=="prepare":
		var p:=Agents.read(Agents.tag(selected_agent))
		btn(552,79,335,45,"H    "+p.call+"   ·   "+p.role+"   /   "+p.weapon.name+"     换干员","operators")

func desk():
	super.desk()
	if not view.visible and not batch_active:btn(626,644,170,36,"F11   联机合作","net_home")

func setup_party():
	if link:return
	link=Session.new()
	link.preference=selected_agent.duplicate()
	link.office=Office.new()
	link.office.setup(link,sim.cfg,online_root)
	link.opened.connect(field_ready)
	link.ended.connect(lost_room)
	link.returned.connect(room_ready)
	link.outcome.connect(field_over)
	link.changed.connect(roster)
	lobby=Lobby.new()
	lobby.attach(self,link)

func open_network():
	if page not in ["home","desk"] or view.visible or batch_active:return
	if page=="desk":go("home")
	setup_party()
	link.preference=selected_agent.duplicate()
	in_room=true
	remembered_focus=pause_on_focus_loss
	pause_on_focus_loss=false
	link.office.list_records(link)
	link.phase="offline"
	change("radio")
	lobby.reset()
	lobby.warning=link.office.error

func back_to_home():
	if link and link.peer:close_party();return
	in_room=false
	pause_on_focus_loss=remembered_focus
	field_ui.hide_map()
	view.hide()
	buttons.clear()
	load_mode(mode)
	if lobby:lobby.reset()
	queue_redraw()

func field_ready(world):
	if page=="operatives":dossier.dispose()
	var previous_page:String=page
	var rejoining:bool=sim.party!=null and live_play()
	var previous_slot:int=edit_slot
	var previous_cargo:Array=cargo
	var old_chat:bool=lobby.chat
	sim=world
	sim.party.names=link.names
	sim.party.focus(sim.party.view_id)
	running=""
	fast=1
	tab=0
	edit_slot=sim.s.field.active_slot
	slot_page=edit_slot/2
	orders_qty=1
	cargo=sim.Catalog.goods(sim.cfg)
	transfer_page=0
	qa_help=0.
	field_ui.hide_map()
	field_ui.zones.clear()
	field_ui.clear_motion()
	open_city()
	sim.pick_enemy=sim.party.pick
	buttons.clear()
	view.allies.animate(view)
	if rejoining and sim.party.alive(link.party_id):
		if previous_page=="pad":cargo=previous_cargo
		if previous_page in field_ui.HOT_PAGES:go(previous_page)
		if previous_slot>=0 and previous_slot<sim.s.field.slots.size():
			edit_slot=previous_slot
			slot_page=int(edit_slot/2)
		field_ui.toast("已同步战局")
	else:field_ui.toast("已接入队伍    /    F11 小队    Enter 通信")
	lobby.reset()
	if old_chat:lobby.type_chat(true)
	play_frame_pending=true
	queue_redraw()

func room_ready():
	if page=="operatives":dossier.dispose()
	var just_finished:bool=link.phase=="room" and not link.last_result.is_empty()
	audio.silence()
	field_ui.hide_map()
	view.hide()
	view.allies.reset()
	sim=World.new()
	view.game=null
	change("radio")
	lobby.reset()
	if just_finished:
		var last:Dictionary=link.last_result
		lobby.tip("上局   "+OUTCOMES.get(last.outcome,"已结束")+"    ·    "+("带出  "+goods_summary(last.cargo) if last.cargo.max()>0 else "未带出物资"))

func roster():
	if not lobby:return
	if link.phase=="room" and page=="radio" and not lobby.speech.visible and not lobby.warehouse:lobby.change_form()
	queue_redraw()

func field_over():
	audio.silence()
	field_ui.hide_map()
	view.hide()
	view.allies.reset()
	change("radio")
	lobby.reset()

func lost_room(reason:String):
	if not in_room:return
	link.office.list_records(link)
	room_ready()
	link.world=null
	lobby.warning=reason

func online_save()->bool:
	if not link or not link.server or not link.world:return false
	var ok:bool=link.persist()
	if ok:
		lobby.tip("联机战局已保存")
		field_ui.toast("联机战局已保存")
	else:
		lobby.tip(link.reason)
		field_ui.toast(link.reason)
	queue_redraw()
	return ok

func close_party():
	if link.phase in ["run","result"] and link.server:
		if (link.phase=="run" or link.save_failed) and not online_save():return
	link.stop("",true)

func team_panel(show_panel:bool):
	if show_panel:
		go("play")
		lobby.type_chat(false)
	lobby.panel=show_panel
	lobby.confirming=false
	jump=false
	hold_fire=true
	buttons.clear()
	queue_redraw()

func _notification(what):
	if not in_room:return
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		focus_lost=true
		hold_fire=true
		jump=false
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:focus_lost=false
	elif what==NOTIFICATION_WM_CLOSE_REQUEST and link:
		var current:bool=link.phase in ["run","result"]
		if current and link.server and (link.phase=="run" or link.save_failed) and not online_save():return
		if link.peer:link.stop("",true)
		shutdown_game()

func end_run():
	if exercise:
		change("trial_end")
		call_deferred("finish_training")
		return
	super.end_run()

func finish_training():
	if exercise:exercise.finish(self)

func save(manual:=false)->bool:
	if exercise:return true
	if in_room or sim.party:return false
	return super.save(manual)

func _input(event):
	if page=="operatives":
		dossier.input(event)
		return
	if page in ["home","prepare"] and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_H:
		dossier.open()
		return
	if not in_room and page in ["home","desk"] and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F12:
		sense_lab()
		return
	if exercise and event is InputEventKey and event.pressed and not event.echo:
		if sim.s.field.get("perception_trial",false) and page=="play" and exercise.key(self,event.keycode):return
		match event.keycode:
			KEY_F1:finish_training();return
			KEY_F2:exercise.reset(self);return
			KEY_F5,KEY_F9:sim.info("此处不读写存档    ·    F1 返回");return
			KEY_ESCAPE:
				if page=="play" and view.placing<0 and target_cmd=="":finish_training();return
	if not in_room:
		if page in ["home","desk"] and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F11:
			open_network()
			return
		super._input(event)
		return
	if page=="radio":
		lobby.input(event)
		return
	if link.phase!="run":return
	var press:bool=event is InputEventKey and event.pressed and not event.echo
	var watch:bool=not sim.party.alive(link.party_id)
	if lobby.chat:
		if press and event.keycode==KEY_ESCAPE:
			lobby.type_chat(false)
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed and not lobby.speech.get_rect().has_point(make_input_local(event).position):
			lobby.type_chat(false)
		return
	if press:
		var k:int=event.keycode
		if k in [KEY_ENTER,KEY_KP_ENTER]:
			if page!="play":go("play")
			lobby.type_chat(true)
			get_viewport().set_input_as_handled()
			return
		if k==KEY_F11:
			team_panel(not lobby.panel)
			return
		if k==KEY_ESCAPE and lobby.panel:
			team_panel(false)
			return
		if k==KEY_F5:
			if link.server:online_save()
			else:field_ui.toast("联机存档由房主保存")
			return
		if k in [KEY_F1,KEY_F2,KEY_F9]:
			field_ui.toast("联机战场不开放测试工具")
			return
		if watch and k==KEY_TAB:
			sim.party.spectate()
			return
		if k==KEY_ESCAPE and page=="play" and view.placing<0 and target_cmd=="":
			team_panel(true)
			return
		if (watch or lobby.panel) and k not in [KEY_F3,KEY_F4,KEY_F6,KEY_M]:return
		if watch and k in a_bound_keys():return
		if live_play() and SquadInput.keypress(self,k):return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if lobby.click(make_input_local(event).position):
			hold_fire=true
			return
	if (lobby.panel or watch) and event is InputEventMouse:return
	super._input(event)

func a_bound_keys()->Array:
	return binds.values()

func route_pointer(event,pos:Vector2):
	if not in_room:super.route_pointer(event,pos);return
	if not link or link.phase!="run" or lobby.panel or lobby.chat or not sim.party.alive(link.party_id):return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if page=="map" and field_ui.MAP_RECT.has_point(pos):
			hold_fire=true
			var old=sim.s.field.mark
			field_ui.map_click(pos)
			if sim.s.field.mark!=null and sim.s.field.mark!=old:
				SquadInput.send(self,"ping",0,0,sim.s.field.mark)
				sim.s.field.mark=old
			return
		if not field_ui.over(pos) and SquadInput.field_click(self,pos):return
	super.route_pointer(event,pos)

func action(key:String,n:=0):
	if key=="lab_start":sense_lab();return
	if exercise:
		if key=="lab_sense" and sim.s.field.get("perception_trial",false):
			exercise.press(self,n)
			return
		match key:
			"home","abandon","desk","trial_back":finish_training();return
			"trial_reset":exercise.reset(self);return
			"save","manual","lab","tools","net_home","extract","launch","confirm":
				sim.info("试训中    ·    F1 返回名册    F2 重置练习")
				return
	if key in ["operators","net_operators"]:dossier.open();return
	if page=="operatives":
		if key.begins_with("agent_"):dossier.press(key.trim_prefix("agent_"),n)
		return
	if key=="net_home":open_network();return
	if key=="hand_lamp" or key=="cast_stone":
		if page!="play":return
		var p:Vector2=sim.s.player+sim.ground_at(sim.s.field.aim)
		if not in_room:
			if key=="hand_lamp":sim.senses.toggle(sim)
			else:sim.senses.lure(sim,p)
		elif link.phase=="run" and sim.party.alive(link.party_id) and not (lobby.chat or lobby.panel):
			SquadInput.send(self,"light" if key=="hand_lamp" else "lure",0,0,p)
		return
	if key=="agent_cast":
		if page=="play":
			if not in_room:sim.Duty.activate(sim)
			elif link.phase=="run" and sim.party.alive(link.party_id) and not (lobby.chat or lobby.panel):SquadInput.send(self,"duty")
		return
	if not in_room:super.action(key,n);return
	if key.begins_with("net_"):lobby.command(key.trim_prefix("net_"),n);return
	if link.phase!="run" or not sim.party.alive(link.party_id) or lobby.panel or lobby.chat:return
	if not SquadInput.action(self,key,n):super.action(key,n)
	else:
		buttons.clear()
		queue_redraw()

func _process(dt):
	if page=="operatives":dossier.tick(dt)
	if in_room and link:
		if link.peer:link.poll()
		if page=="radio":queue_redraw()
	super._process(dt)

func _physics_process(dt):
	if not in_room:
		super._physics_process(dt)
		if exercise and live_play():exercise.advance(self)
		return
	if not link or link.phase!="run":return
	# Poll first so a 60 Hz display need not wait another frame for an input.
	link.poll()
	if link.phase!="run":return
	field_ui.tick(dt)
	update_inspection()
	var follow:bool=sim.s.field.riding>=0
	var origin:Vector2=sim.screen(Vector2.ZERO)
	if not follow:sim.look=sim.look.lerp(Vector2.ZERO,1.-exp(-14.*dt))
	var command:Dictionary={}
	var playing:bool=sim.party.alive(link.party_id)
	if testing_online:command=forced_cmd
	elif not (lobby.panel or lobby.chat or focus_lost) and playing:
		command=controls()
		if command.get("fire",false) and view.reticle:
			var target:Dictionary=view.reticle.pick(field_ui.pointer())
			if not target.is_empty():
				command.pick=target.unit.uid
				command.offset=target.offset
	else:
		jump=false
		hold_fire=true
		view.pointer_ui=true
	var last_view:int=sim.party.view_id
	link.step(command)
	if not in_room or link.phase!="run":return
	if sim.party.view_id!=last_view:
		go("play")
		lobby.reset()
		view.ink.reset()
		view.allies.reset()
		view.update_rig()
		follow=false
		sim.look=Vector2.ZERO
	if follow and sim.s.field.riding>=0:
		var travel:Vector2=origin-sim.screen(Vector2.ZERO)
		sim.look=(sim.look-travel).limit_length(170.)*exp(-dt*18.)
	if playing and page=="pad" and not sim.s.pad.is_empty() and sim.s.pad.left>=sim.cfg.extraction-.2:go("play")
	view.animate(dt,false)
	play_frame_pending=true

func _draw():
	if page=="operatives":
		dossier.draw()
		return
	if in_room and page=="radio":
		lobby.draw()
		return
	super._draw()
	if in_room and link.phase=="run" and live_play():lobby.hud()
